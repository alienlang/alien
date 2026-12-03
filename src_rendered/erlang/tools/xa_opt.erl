% [Alien pure view (erlang) | 635 fns, 0 structs | 67 effectful]
% effects: sys-exec=26
-module(alien_mod).
-export([xao_write_stdout/1, xao_write_stderr/1, xao_err/1, xao_rev_append/2, xao_append_fast/2, xao_proper_list_all_p/2, xao_proper_list_len_loop/2, xao_proper_list_len/1, xao_non_nil_sym_p/1, xao_all_symbols_p/1, xao_all_non_nil_syms_p/1, xao_fn_hdr_valid_p/1, xao_fn_hdr_name/1, xao_fn_hdr_tparams/1, xao_add_uniq_elem/2, xao_add_uniq_sym/2, xao_fixnum_fits/1, xao_ms_since/1, xao_format_ms/1, xao_parse_uint_loop/4, xao_parse_uint/1, xao_last_slash/2, xao_dirname/1, xao_path_join/2, xao_regular_file_p/1, xao_try_stat/1, xao_mod_file_probe/1, xao_mod_file_p/1, xao_dir_p/1, xao_has_bad_path_ctrl_loop/3, xao_has_bad_path_ctrl_p/1, xao_validate_lib_dirs/1, xao_executable_p/1, xao_push_vec_elems/3, xao_ast_size_spine/3, xao_ast_size_loop/2, xao_ast_size/1, xao_prog_ast_size_loop/2, xao_prog_ast_size/1, xao_fl_enc/1, xao_fl_form_p/1, xao_f64_pfx_p/2, xao_str_has_f64_pfx_loop/3, xao_str_has_f64_pfx_p/1, xao_esc_sym/1, xao_unesc_sym/1, xao_fl_lit/2, xao_needs_dec_vec_p/3, xao_needs_dec_loop/2, xao_fl_dec_list/3, xao_fl_dec_vec/4, xao_fl_dec_m_core/2, xao_fl_dec_m/2, xao_fl_dec/1, xao_tok_delim_p/1, xao_skip_comment/3, xao_tok_end/3, xao_str_end/3, xao_bar_end/3, xao_rewrite_atom/1, xao_fixup_flush/5, xao_fixup_loop/5, xao_format_out/1, xao_needs_enc_vec_p/3, xao_needs_enc_loop/2, xao_enc_list/2, xao_enc_vec/3, xao_enc_core/1, xao_enc_with_hint/2, xao_enc/1, xao_proper_list_p/1, xao_improper_push/3, xao_improper_push_vec/4, xao_code_spine_ok_p/1, xao_macro_params_ok_p/1, xao_improper_push_clauses/3, xao_improper_qq/4, xao_improper_loop/2, xao_improper_walk/4, xao_improper_code_m/2, xao_improper_code/1, xao_lc_first/1, xao_parse_lisp/1, xao_thread_bad_head_p/1, xao_check_thread_list/2, xao_check_thread_qq_vec/5, xao_check_thread_qq_list/3, xao_check_thread_qq/3, xao_check_thread_steps/2, xao_check_thread_bnds/2, xao_check_thread_cond/2, xao_check_thread_case/2, xao_check_thread_match/2, xao_check_thread_recv/2, xao_check_thread_expr/2, xao_check_thread_params/2, xao_check_thread_def_rest_with/3, xao_check_thread_top/2, xao_improper_msg/1, xao_reader_macro_p/2, xao_parse_program_raw/1, xao_macro_reserved_p/1, xao_check_res/3, xao_parse_program/1, xao_pure_op_p/1, xao_sym_bang_p/1, xao_int_type_p/1, xao_list_type_p/1, xao_bind_var_sym/1, xao_bind_var_type/1, xao_param_sym/1, xao_param_type/1, xao_shadow_add_params/2, xao_shadow_add_syms/2, xao_intvars_del_syms/2, xao_intvars_del_params/2, xao_collect_match_pat_vars/2, xao_collect_match_subpat_vars/2, xao_collect_match_pat_vars_list/2, xao_collect_setq_vars_loop/2, xao_push_vec_or_pair/2, xao_collect_setq_vars/2, xao_collect_setq_vars_list/2, xao_builtin_type_name_p/1, xao_type_fbip_base_p/1, xao_builtin_type_ctor_p/1, xao_push_targs_tag/3, xao_type_expr_loop/3, xao_type_expr_p_with/3, xao_ret_mentions_result_loop/1, xao_ret_mentions_result_p/1, xao_ret_pred_head_p/1, xao_type_hdr_name/1, xao_type_hdr_tparams/1, xao_split_ret_refinement_with/2, xao_split_ret_base_type_with/2, xao_split_ret_base_type/1, xao_user_struct_ret_p_with/2, xao_user_struct_ret_p/1, xao_prefix_has_ensures_p/1, xao_def_root_class/3, xao_opt_root_body/9, xao_prefix_ret_type/1, xao_split_param_info/4, xao_defun_head_p/1, xao_split_contracts_loop/2, xao_cap_name_valid_p/1, xao_valid_cap_sym_p/1, xao_valid_cap_list_p/1, xao_valid_cap_spec_p/1, xao_cap_slot_p/1, xao_split_def_parts/1, xao_hdr_like_p/1, xao_def_body_keep_header/3, xao_push_bind_vals_sh/3, xao_extend_bind_shadow/2, xao_push_letstar_sh/4, xao_push_exprs_sh/3, xao_push_cond_clauses_sh/3, xao_push_case_clauses_sh/3, xao_nonzero_int_lit_p/1, xao_valid_let_binds_p/1, xao_valid_cond_clauses_p/1, xao_valid_case_clauses_p/1, xao_split_match_clause/1, xao_valid_match_clauses_p/1, xao_push_match_clauses_sh/3, xao_pure_expr_loop/2, xao_pure_expr_sh_p/3, xao_pure_expr_with_p/2, xao_pure_expr_p/1, xao_scan_defuns_impure_pass_mod/4, xao_scan_defuns_impure_pass/3, xao_find_impure_defuns_loop/3, xao_find_impure_defuns/1, xao_compile_pat_args/3, xao_compile_pat/2, xao_pat_var_seq_loop/2, xao_pat_var_seq/1, xao_pat_size_loop/2, xao_pat_size/1, xao_uniq_syms_loop/2, xao_all_in_list_p/2, xao_make_law_ex/9, xao_total_reqs_for_vars/2, xao_make_law/5, xao_law_name/1, xao_law_bidi/1, xao_law_vars/1, xao_law_lhs/1, xao_law_rhs/1, xao_law_fwd_pure/1, xao_law_bwd_pure/1, xao_law_lhs_sz/1, xao_law_rhs_sz/1, xao_law_fwd_reqs/1, xao_law_bwd_reqs/1, xao_dir_safe_p/2, xao_build_law_map_loop/2, xao_build_law_map/1, xao_parse_law_form/1, xao_ls_pow2/1, xao_ls_fix_wrap/1, xao_ls_fix_op_p/1, xao_ls_eval_args/3, xao_ls_fold/3, xao_ls_apply/2, xao_ls_eval/2, xao_ls_unsupported_args/1, xao_ls_unsupported/1, xao_ls_special/1, xao_ls_sample/2, xao_ls_assign/3, xao_ls_trial/2, xao_law_sanity_loop/3, xao_law_sanity/1, xao_law_unchecked_note/1, xao_parse_law_forms_loop/3, xao_parse_law_forms/1, xao_load_laws_file/1, xao_const_fold_op_p/1, xao_fold_fixnum_result/1, xao_eval_const_fold/3, xao_eval_generic_fold/3, xao_match_sexp_list/3, xao_match_sexp/3, xao_subst_sexp_list/3, xao_subst_sexp/2, xao_int_lit_p/1, xao_var_is_fix_p/2, xao_var_is_int_p/2, xao_var_is_list_p/2, xao_last_elem/1, xao_fix_op_p/1, xao_int_ret1_op_p/1, xao_int_expr_list_p/3, xao_int_result_p/3, xao_fix_result_p/3, xao_total_fix_list_p/3, xao_total_fix_p/3, xao_total_int_list_p/3, xao_total_int_p/3, xao_list_result_p/3, xao_total_pred1_op_p/1, xao_total_cmp_int_op_p/1, xao_total_cmp_fix_op_p/1, xao_total_expr_list_p/3, xao_total_expr_p/3, xao_expr_satisfies_req_p/4, xao_pat_uses_shadow_list_p/2, xao_pat_uses_shadow_p/2, xao_check_env_pure/4, xao_check_env_reqs/4, xao_type_narrowing_law_p/1, xao_branch_class/3, xao_if_branches_same_class_p/4, xao_trivial_term_p/3, xao_if_drop_ok_p/4, xao_root_narrow_ok_p/6, xao_law_type_ok_k_p/6, xao_verify_root_step/8, xao_verify_root_step_k/9, xao_find_single_diff_loop/3, xao_find_single_bind_diff/3, xao_bind_update_intvars_into/4, xao_bind_update_intvars/3, xao_let_update_envs/5, xao_letstar_step_envs/4, xao_find_single_diff_prefix/4, xao_find_single_bind_diff_iv/4, xao_find_letstar_bind_diff/6, xao_letstar_final_envs/4, xao_binds_rhs_setq_syms/2, xao_verify_one_step_ctx/8, xao_verify_one_step/6, xao_verify_chain_loop/7, xao_verify_chain_loop_k/8, xao_verify_rewrite_ctx/7, xao_verify_rewrite_with/5, xao_verify_rewrite/4, xao_eg_empty/0, xao_eg_next/1, xao_eg_uf/1, xao_eg_raw/1, xao_eg_hcons/1, xao_eg_classes/1, xao_eg_pedges/1, xao_eg_reduced/1, xao_eg_opnids/1, xao_nd_enode/1, xao_nd_expr/1, xao_nd_size/1, xao_nd_pure/1, xao_find/2, xao_list_len_eq_fast/2, xao_canon_args_same_p/2, xao_canon_args_loop/3, xao_canon_enode/2, xao_build_expr_args/5, xao_enode_to_ndata/4, xao_add_opnid/3, xao_add_opnid_lin/3, xao_intern_fresh/5, xao_intern_existing/5, xao_intern_raw/4, xao_special_opaque_head_p/1, xao_add_expr_list/5, xao_add_expr/4, xao_union_roots/4, xao_union/4, xao_flatten_uf_loop/3, xao_maybe_queue_merge/4, xao_rebuild_scan_loop/6, xao_apply_cong_merges/2, xao_build_classes_loop/5, xao_rebuild/1, xao_ematch_pvar/3, xao_ematch_plit/4, xao_ematch_arg_envs/5, xao_ematch_args/4, xao_ematch_app_nids/7, xao_ematch_pat/4, xao_rhs_resolve_args/4, xao_rhs_resolve/3, xao_queue_envs/11, xao_ematch_root_nids/13, xao_ematch_rule_dir/4, xao_comm_swap_p/2, xao_rule_tier/3, xao_dir_literal_keys/2, xao_all_match_literals_p/2, xao_make_dir_rule/9, xao_index_add_dr/4, xao_reverse_map_lists/3, xao_add_cf_ops/1, xao_build_law_index_loop/6, xao_build_law_index/1, xao_ensure_law_index/1, xao_merge_two_dr/3, xao_merge_dr_lists/2, xao_collect_active_dr_lists/4, xao_match_active_drs/7, xao_collect_matches_indexed/3, xao_nd_size_eval/1, xao_scan_min_nid/4, xao_pick_min_nid/2, xao_concretize_env_loop/4, xao_check_cenv_pure/5, xao_check_cenv_reqs/5, xao_cenv_exprs/4, xao_match_type_ok_p/7, xao_intern_subst_list/6, xao_intern_subst/5, xao_mark_reduced/2, xao_apply_one_match/7, xao_apply_matches_loop/8, xao_find_num_nid/2, xao_try_fold_nid/6, xao_try_fold_nid_g/7, xao_fold_op_nids/7, xao_const_fold_ops_loop/6, xao_const_fold_pass/4, xao_root_fold_pass/5, xao_root_fold_ops/7, xao_root_fold_nids/8, xao_root_const_opt_loop/3, xao_root_optimal_p/2, xao_sat_loop/10, xao_op_cost/1, xao_cost_relax_all/14, xao_cost_relax_sparse/14, xao_compute_costs/1, xao_cost_best_nid/2, xao_extract_args_loop/7, xao_extract_best/6, xao_flip_dir/1, xao_add_adj/5, xao_add_adj_lin/5, xao_build_adj_loop/2, xao_trace_bfs/3, xao_bfs_step/8, xao_bfs_path/3, xao_exprs_of_nids/3, xao_lift_arg_steps/5, xao_expand_cong_args/8, xao_expand_one_edge/5, xao_expand_path/5, xao_explain_nodes/5, xao_find_loop_tail/2, xao_prune_steps/2, xao_explain/3, xao_filter_unshadowed_laws_loop/3, xao_filter_unshadowed_laws/2, xao_expr_has_relevant_op_loop/3, xao_lambda_paths_loop/2, xao_push_path_items/3, xao_lambda_moved_p/2, xao_vec_like_head_p/1, xao_tag_lit_p/1, xao_vec_tags_loop/2, xao_count_keys/2, xao_vec_tag_created_p/2, xao_some_key_grew_p/3, xao_keep_vec_tag/3, xao_egraph_optimize_single/7, xao_egraph_optimize_single_k/8, xao_bcerts_pcerts/2, xao_drop_setq_iv/3, xao_drop_setq_iv_list/3, xao_opt_expr_list/12, xao_opt_bindings/12, xao_opt_letstar_bindings/13, xao_cond_marker_p/1, xao_when_kw_p/1, xao_guardless_body_fix/2, xao_opt_cond_clauses/12, xao_opt_case_clauses/12, xao_opt_match_clauses/12, xao_opt_recv_clauses/12, xao_classify_expr_loop/4, xao_optimize_expr_rec/8, xao_optimize_expr_rec_k/9, xao_optimize_expr/4, xao_put_sym_both/2, xao_shadow_struct_fields/3, xao_shadow_data_var_fields/3, xao_shadow_data_variants/2, xao_known_field_type_p/1, xao_tparams_set/2, xao_extract_struct_fields_with/2, xao_extract_struct_fields/1, xao_collect_top_shadow/2, xao_shadow_prefix_all/3, xao_shadow_merge_loop/3, xao_shadow_merge/2, xao_defun_certifiable_p/9, xao_collect_mod_body_exps/3, xao_put_sym_both_shared/2, xao_append_syms_to_map/2, xao_collect_mod_exports_with_imps/2, xao_has_top_module_p/2, xao_collect_ext_mod_exports/3, xao_collect_mod_exports/2, xao_mod_seg_start_p/1, xao_mod_seg_char_p/1, xao_valid_mod_seg_loop/3, xao_valid_mod_seg_p/1, xao_valid_mod_name_loop/5, xao_valid_mod_name_p/1, xao_split_mod_segs_loop/5, xao_mod_name_to_relpath/1, xao_all_syms_no_slash_p/1, xao_parse_import_opts_strict/4, xao_apply_import_shadow/3, xao_apply_imports_in_body/3, xao_any_custom_name_p/2, xao_certs_use_custom_p/2, xao_cert_shadow_keys/0, xao_narrow_cert_shadow_loop/3, xao_narrow_cert_shadow/1, xao_opt_one_defun_form/8, xao_opt_one_top_form/10, xao_opt_one_form_task/8, xao_opt_program_seq_loop_m/15, xao_opt_program_seq_loop/14, xao_pair_forms_with_shadow/4, xao_opt_pforms_seq_loop/13, xao_opt_program_chunk/8, xao_form_opt_weight/1, xao_weigh_items_loop/4, xao_unwrap_wforms_loop/2, xao_take_weight_chunk/4, xao_split_4_chunks_by/2, xao_split_4_chunks/1, xao_pmap_chunks/2, xao_merge_chunk_results/1, xao_has_top_import_p/1, xao_opt_forms_chunk_uniform/9, xao_split_4_chunks_plain/1, xao_opt_program_loop_ex/10, xao_opt_program_loop/8, xao_optimize_program_cert_with_shadow_ex/7, xao_optimize_program_cert_with_shadow/6, xao_optimize_program_cert_ex/5, xao_optimize_program_cert/4, xao_optimize_program/4, xao_str_contains_p/2, xao_str_starts_with_p/2, xao_join/2, xao_lean_keyword_p/1, xao_lean_ident_char_p/1, xao_lean_san_char/1, xao_lean_san_loop/5, xao_lean_ident/1, xao_lean_law_ident/1, xao_lean_int/1, xao_lean_esc_loop/5, xao_lean_str/1, xao_add_uniq_str/2, xao_collect_steps_rules/3, xao_pcert_list_collect_rules/3, xao_bcerts_collect_rules/3, xao_pcert_collect_rules/3, xao_collect_crecs_rules/3, xao_builtin_law_names_map_loop/2, xao_builtin_law_names_map/0, xao_cert_op_info/1, xao_cert_expr_list_ok_p/3, xao_cert_let_binds_ok_p/6, xao_cert_expr_ok_p/3, xao_cert_steps_ok_p/4, xao_cert_arg_pcerts_ok_p/6, xao_cert_bcerts_ok_p/7, xao_cert_pcert_ok_p/6, xao_pred_is_total_p/1, xao_pred_is_int_p/1, xao_pred_is_tint_p/1, xao_pred_is_fix_p/1, xao_pred_is_list_p/1, xao_pred_join/3, xao_cert_all_total_p/3, xao_cert_infer_pred/3, xao_cert_pred_lean_name/1, xao_emit_cert_args/4, xao_emit_cert_list_elems/3, xao_emit_cert_letstar/4, xao_emit_cert_let/5, xao_emit_cert_expr/3, xao_emit_cert_root_step/3, xao_find_diff_idx_loop/3, xao_emit_cert_args_with_hole/7, xao_emit_cert_list_with_hole/6, xao_emit_cert_ctx_hole/5, xao_emit_cert_one_step/9, xao_emit_cert_step_chain_loop/8, xao_emit_cert_step_chain/6, xao_replace_nth_loop/5, xao_emit_cert_app_args/12, xao_cert_closure_lemma/2, xao_cert_let_guard_tactic/3, xao_cert_promote_let_pred/1, xao_emit_cert_letstar_proof/10, xao_emit_cert_let_proof/14, xao_emit_cert_proof/9, xao_build_param_cert_envs/6, xao_pick_unique_thm_name_loop/3, xao_emit_defun_cert_body/10, xao_emit_defun_cert/4, xao_emit_defun_certs_loop/5, xao_lean_str_list/2, xao_emit_lean_proof_text_core/2, xao_emit_lean_proof_text/2, xao_st_report/3, xao_st_check_opt/4, xao_st_test_custom_laws/2, xao_st_test_tampered/1, xao_resolve_compiler/0, xao_st_e2e_parity/2, xao_st_check_prog/4, xao_st_check_text/4, xao_st_test_float_literals/1, xao_st_test_soundness/1, xao_st_test_macro_guard_and_laws/1, xao_st_test_emit_lean_proof/1, xao_st_test_sprint234/1, xao_st_test_parallel_parity/1, xao_st_test_encoding/1, xao_rc_snippets/0, xao_rc_same/2, xao_rc_check/1, xao_rc_check_all/2, xao_rc_corpus_path/0, xao_st_test_reader_parity/1, xao_st_test_r5_r4_soundness/2, xao_st_test_w2c/2, xao_st_test_n07_import_soundness/2, xao_st_check_guarded/6, xao_st_kept_guarded/4, xao_st_test_syntax_slots/2, xao_st_test_macro_guard_2/2, xao_st_test_redteam_fixes/2, xao_st_test_r2_fixes/2, xao_st_test_r3_root/2, xao_st_probe_lean/0, xao_st_rules_file/0, xao_st_lean_kernel_check/2, xao_st_lean_kernel_check_named/3, xao_st_test_opt_e2e_lean/2, xao_st_e2e_pair/5, xao_st_e2e_pairs/4, xao_st_test_opt_e2e/2, xao_run_self_test_in/1, xao_self_test_dir_ok_p/1, xao_run_self_test_in_guarded/1, xao_run_self_test/0, xao_print_help/0, xao_law_definition/1, xao_print_builtin_laws_loop/2, xao_list_builtin_laws/1, xao_default_opts/0, xao_take_str/4, xao_take_lib_dir/3, xao_take_uint/4, xao_parse_args_loop/2, xao_mg_add_macro/4, xao_mg_collect/4, xao_mg_collect_in_file_mod/4, xao_mg_imports/2, xao_mg_in_file_module_p/2, xao_str_has_slash/1, xao_str_has_slash_loop/2, xao_mg_find_mod_in_roots/3, xao_mg_find_mod_file/3, xao_mg_import_loop/9, xao_mg_walk/2, xao_mg_push_elems/2, xao_opt_module_form_p/1, xao_mg_guarded_def_p/2, xao_mg_protect_loop/4, xao_mg_restore_loop/4, xao_mg_decl_head_p/1, xao_mg_mentions_p/2, xao_mg_add_atoms/2, xao_mg_scan_toplevel/3, xao_count_defuns/2, xao_mg_resolve/3, xao_guard_keep_all/1, xao_optimize_program_guarded_res/6, xao_optimize_program_guarded_ex/7, xao_optimize_program_guarded/6, xao_law_notes_loop/2, xao_format_stats/8, xao_parse_program_file/2, xao_run_optimize_file/1, xa_cli_main/0, al_toplevel/0]).
-export_type([xao_str_list/0, xao_sym_list/0, xao_int_list/0, xao_req_list/0, xao_str_set/0, xao_uniq_str_set/0, xao_sym_set/0, xao_uniq_sym_set/0, xao_shadow_set/0, xao_uniq_shadow_set/0, xao_int_set/0, xao_uniq_int_set/0, xao_int_map/0, xao_uniq_int_map/0, xao_sym_int_map/0, xao_uniq_sym_int_map/0, xao_sym_str_map/0, xao_sym_any_map/0, xao_law_map/0, xao_uniq_law_map/0, xao_raw_table/0, xao_hcons_map/0, xao_uniq_hcons_map/0, xao_class_map/0, xao_uniq_class_map/0, xao_opnids_map/0, xao_uniq_opnids_map/0, xao_op_rules_map/0, xao_sparse_costs/0, xao_uniq_sparse_costs/0, xao_adj_map/0, xao_uniq_adj_map/0, xao_bfs_par_map/0, xao_uniq_bfs_par_map/0, xao_mod_exports/0, xao_opts_map/0]).

%% List of strings.
-type xao_str_list() :: list(string()).

%% List of symbols.
-type xao_sym_list() :: list(atom()).

%% List of integer e-node / e-class IDs.
-type xao_int_list() :: list(integer()).

%% List of rewrite guard requirements ((var . kind) pairs).
-type xao_req_list() :: list({atom(), atom()}).

%% Set of string keys (type parameter scopes, seen theorem/binder names, visited module paths).
-type xao_str_set() :: #{string() => boolean()}.

%% Unique linear builder for string sets.
-type xao_uniq_str_set() :: #{string() => boolean()}.

%% Set of symbol keys (built-in law names, relevant ops, impure functions, macro names).
-type xao_sym_set() :: #{atom() => boolean()}.

%% Unique linear builder for symbol sets.
-type xao_uniq_sym_set() :: #{atom() => boolean()}.

%% Lexical/top-level shadow set holding symbols including `t` (statically `bool`).
-type xao_shadow_set() :: #{any() => boolean()}.

%% Unique linear builder for lexical/top-level shadow sets.
-type xao_uniq_shadow_set() :: #{any() => boolean()}.

%% Set of integer node/class IDs (reduced markers, visited extraction classes).
-type xao_int_set() :: #{integer() => boolean()}.

%% Unique linear builder for integer ID sets.
-type xao_uniq_int_set() :: #{integer() => boolean()}.

%% Union-find parent table mapping e-node/e-class IDs to parent IDs.
-type xao_int_map() :: #{integer() => integer()}.

%% Unique linear builder for union-find parent tables.
-type xao_uniq_int_map() :: #{integer() => integer()}.

%% Substitution environment mapping pattern variable symbols to e-class/e-node IDs.
-type xao_sym_int_map() :: #{atom() => integer()}.

%% Unique linear builder for pattern-variable-to-ID environments.
-type xao_uniq_sym_int_map() :: #{atom() => integer()}.

%% Symbol-keyed map to strings (Lean 4 certificate variable-to-term environment).
-type xao_sym_str_map() :: #{atom() => string()}.

%% Symbol-keyed map to arbitrary values (known int/fix/list var info, sexp substitution envs, pred envs).
-type xao_sym_any_map() :: #{atom() => any()}.

%% Name-indexed map of compiled rewrite law vectors.
-type xao_law_map() :: #{atom() => list()}.

%% Unique linear builder for name-indexed law maps.
-type xao_uniq_law_map() :: #{atom() => list()}.

%% E-graph raw node table mapping e-node IDs to node-data vectors.
-type xao_raw_table() :: #{integer() => list()}.

%% E-graph hash-cons table mapping canonical e-nodes to canonical e-node IDs.
-type xao_hcons_map() :: #{any() => integer()}.

%% Unique linear builder for e-graph hash-cons tables.
-type xao_uniq_hcons_map() :: #{any() => integer()}.

%% E-graph class membership table mapping root class IDs to member node ID lists.
-type xao_class_map() :: #{integer() => xao_int_list()}.

%% Unique linear builder for e-graph class membership tables.
-type xao_uniq_class_map() :: #{integer() => xao_int_list()}.

%% Operator index mapping operator symbols to lists of canonical e-node IDs.
-type xao_opnids_map() :: #{atom() => xao_int_list()}.

%% Unique linear builder for operator-to-node-ID indices.
-type xao_uniq_opnids_map() :: #{atom() => xao_int_list()}.

%% Operator index mapping operator symbols to lists of directed rewrite rule vectors.
-type xao_op_rules_map() :: #{atom() => list(list())}.

%% Sparse extraction costs for graphs too large for the packed table.
-type xao_sparse_costs() :: #{integer() => {integer(), integer()}}.

%% Unique builder preserves the same cost and node tie-breaks beyond the packed capacity.
-type xao_uniq_sparse_costs() :: #{integer() => {integer(), integer()}}.

%% Proof-graph adjacency table mapping e-node IDs to incident edge records.
-type xao_adj_map() :: #{integer() => list(list())}.

%% Unique linear builder for proof-graph adjacency tables.
-type xao_uniq_adj_map() :: #{integer() => list(list())}.

%% BFS parent table mapping visited e-node IDs to (parent-nid . (fwd-p . edge)) records.
-type xao_bfs_par_map() :: #{integer() => {integer(), {boolean(), list()}}}.

%% Unique linear builder for BFS parent tables.
-type xao_uniq_bfs_par_map() :: #{integer() => {integer(), {boolean(), list()}}}.

%% Module export table mapping lowercased module names to exported shadow symbol sets.
-type xao_mod_exports() :: #{string() => xao_shadow_set()}.

%% CLI options map keyed by option name strings.
-type xao_opts_map() :: #{string() => any()}.

%% Hygienic Result short-circuiting binders for (cons t val) / (cons nil err).
% @macro
xao_let_ok(Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case (Body =:= nil orelse Body =:= []) of
                true -> nil;
                false ->
                    case al_null(al_cdr(Body)) of
                        true -> al_car(Body);
                        false -> ([progn] ++ Body)
                    end
            end;
        false ->
            B = al_car(Bnds),
            ['let', [['res#', al_nth(1, B)]], ['if', [null, [car, 'res#']], 'res#', ['let', [[al_car(B), [cdr, 'res#']]], (['xao-let-ok'] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Hygienic Result short-circuiting binder that invokes a custom error handler on failure.
% @macro
xao_let_ok_or(ErrFn, Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case (Body =:= nil orelse Body =:= []) of
                true -> nil;
                false ->
                    case al_null(al_cdr(Body)) of
                        true -> al_car(Body);
                        false -> ([progn] ++ Body)
                    end
            end;
        false ->
            B = al_car(Bnds),
            ['let', [['res#', al_nth(1, B)]], ['if', [null, [car, 'res#']], [ErrFn, [cdr, 'res#']], ['let', [[al_car(B), [cdr, 'res#']]], (['xao-let-ok-or'] ++ [ErrFn] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Checked fixnum binary constant-folding helper (single-eval, zero capture).
% @macro
xao_fold_fx_bin(Op, A, B) ->
    ['let', [['a#', A], ['b#', B]], ['if', ['and', ['xao-fixnum-fits', 'a#'], ['xao-fixnum-fits', 'b#']], ['xao-fold-fixnum-result', [Op, 'a#', 'b#']], [cons, nil, nil]]].

%% Concise law builder: quotes name, vars, lhs, rhs, fwd-pure, bwd-pure.
% @macro
xao_def_law(Name, IsBidi, Vars, Lhs, Rhs, Opts) ->
    Fp = al_list_head_or(Opts, nil),
    Bp = case ((is_list(Opts) andalso Opts =/= []) andalso al_pairp(al_cdr(Opts))) of
        true -> al_car(al_cdr(Opts));
        false -> nil
    end,
    Fr = case ((is_list(Opts) andalso Opts =/= []) andalso
        al_pairp(al_cdr(Opts)) andalso
        al_pairp(al_cdr(al_cdr(Opts)))) of
        true -> al_nth(2, Opts);
        false -> nil
    end,
    Br = case ((is_list(Opts) andalso Opts =/= []) andalso
        al_pairp(al_cdr(Opts)) andalso
        al_pairp(al_cdr(al_cdr(Opts))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Opts))))) of
        true -> al_nth(3, Opts);
        false -> nil
    end,
    ['xao-make-law-ex', [quote, Name], IsBidi, [quote, Vars], [quote, Lhs], [quote, Rhs], [quote, Fp], [quote, Bp], Fr, Br].

%% Eager self-test runner (runs every form without short-circuiting) + kept check.
% @macro
xao_all_pass(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> ['not', nil];
        false ->
            case al_null(al_cdr(Forms)) of
                true -> al_car(Forms);
                false -> ['let', [['ok#', al_car(Forms)], ['rest#', (['xao-all-pass'] ++ al_cdr(Forms))]], ['and', 'ok#', 'rest#']]
            end
    end.

%% Self-test helper asserting that an expression survives optimization unchanged.
% @macro
xao_st_kept(Name, Expr, Laws) ->
    ['let', [['e#', Expr]], ['xao-st-check-opt', Name, 'e#', 'e#', Laws]].

%% Discovered pure macro (via alien-fmt --discover-macros)
%% Check that a form is a proper list of an exact length.
% @macro
xao_list_len_eq(Xs, N) ->
    ['fx=', ['xao-proper-list-len', Xs], N].

%% Write text to stdout without duplicating a trailing newline.
% !caps: !io
% -spec xao_write_stdout(string()) -> any().
xao_write_stdout(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(S, -1) =:= 10) of
            true -> print(al_sub(S, 0, al_wrap((N - 1))));
            false -> print(S)
        end
    end.

%% Write text to stderr, falling back to stdout if /dev/stderr is absent.
% !caps: (!io !fs)
% -spec xao_write_stderr(string()) -> any().
xao_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (not al_null(sys_stat("/dev/stderr"))) of
            true -> case (al_at(S, -1) =:= 10) of
                true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
                false -> print_err(S)
            end;
            false -> xao_write_stdout(S)
        end
    end.

%% Report a fatal xa_opt CLI error to stderr and return exit code 1.
% !caps: (!io !fs)
% -spec xao_err(string()) -> integer().
xao_err(Msg) ->
    xao_write_stderr(("xa_opt: error: " ++ Msg ++ "\n")),
    1.

%% Tail-recursively prepend reversed list elements onto a tail (proper list or dotted atom) without stack growth.
xao_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xao_rev_append(al_cdr(Rxs), al_cons(al_car(Rxs), Tail))
    end.

%% Concatenate two proper lists in O(n) via tail-recursive reverse-append.
% -spec xao_append_fast(list(A), list(A)) -> list(A).
xao_append_fast(Xs, Ys) ->
    xao_rev_append(lists:reverse(Xs), Ys).

%% Check that a value is a proper list whose every element satisfies a checked predicate.
% -spec xao_proper_list_all_p(any(), fun((any()) -> boolean())) -> boolean().
xao_proper_list_all_p(Xs, Pred) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(Pred(al_car(Xs)))) of
            true -> xao_proper_list_all_p(al_cdr(Xs), Pred);
            false -> nil
        end
    end.

%% Tail-recursive proper-list length counter returning -1 on dotted lists.
% -spec xao_proper_list_len_loop(any(), integer()) -> integer().
xao_proper_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xao_proper_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)));
            false -> -1
        end
    end.

%% Return the length of a proper list, or -1 if the value is improper/dotted.
% -spec xao_proper_list_len(any()) -> integer().
xao_proper_list_len(Xs) ->
    xao_proper_list_len_loop(Xs, 0).

%% Return true if a value is a non-nil symbol.
% -spec xao_non_nil_sym_p(any()) -> boolean().
xao_non_nil_sym_p(X) ->
    (is_atom(X) andalso (not (X =:= nil orelse X =:= []))).

%% Verify that every element of a proper list is a symbol (used for law variable lists).
% -spec xao_all_symbols_p(any()) -> boolean().
xao_all_symbols_p(Xs) ->
    xao_proper_list_all_p(Xs, symbolp).

%% Verify that every element of a proper list is a non-nil symbol (for function and type parameter headers).
% -spec xao_all_non_nil_syms_p(any()) -> boolean().
xao_all_non_nil_syms_p(Xs) ->
    xao_proper_list_all_p(Xs, fun xao_non_nil_sym_p/1).

%% Validate a def/def-/defun/defun-local header: a non-nil symbol or a proper list (name tp1 ...) of non-nil symbols.
xao_fn_hdr_valid_p(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> true;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
            al_truthy(xao_proper_list_p(Hdr)) andalso
            is_atom(al_car(Hdr)) andalso
            (not al_null(al_car(Hdr))) andalso
            al_pairp(al_cdr(Hdr)) andalso
            al_truthy(xao_all_non_nil_syms_p(al_cdr(Hdr)))) of
            true -> true;
            false -> nil
        end
    end.

%% Extract the function name symbol from a plain or parameterized (name tp1 ...) function header, or nil if invalid.
xao_fn_hdr_name(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> Hdr;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
            al_truthy(xao_proper_list_p(Hdr)) andalso
            is_atom(al_car(Hdr)) andalso
            (not al_null(al_car(Hdr))) andalso
            al_pairp(al_cdr(Hdr)) andalso
            al_truthy(xao_all_non_nil_syms_p(al_cdr(Hdr)))) of
            true -> al_car(Hdr);
            false -> nil
        end
    end.

%% Extract the explicit type parameter list from a parameterized (name tp1 ...) function header, or nil.
xao_fn_hdr_tparams(Hdr) ->
    case ((is_list(Hdr) andalso Hdr =/= []) andalso
        al_truthy(xao_proper_list_p(Hdr)) andalso
        is_atom(al_car(Hdr)) andalso
        (not al_null(al_car(Hdr))) andalso
        al_pairp(al_cdr(Hdr)) andalso
        al_truthy(xao_all_non_nil_syms_p(al_cdr(Hdr)))) of
        true -> al_cdr(Hdr);
        false -> nil
    end.

%% Prepend an element onto a list only if not already present (preserving membership uniqueness).
% -spec xao_add_uniq_elem(A, list(A)) -> list(A).
xao_add_uniq_elem(X, Xs) ->
    case al_truthy(member(X, Xs)) of
        true -> Xs;
        false -> al_cons(X, Xs)
    end.

%% Prepend a symbol onto a list only if not already present.
% -spec xao_add_uniq_sym(atom(), xao_sym_list()) -> xao_sym_list().
xao_add_uniq_sym(S, Xs) ->
    xao_add_uniq_elem(S, Xs).

%% Check whether an integer falls within Alien's signed 61-bit tagged fixnum range.
xao_fixnum_fits(N) ->
    (is_number(N) andalso (N >= -1152921504606846976) andalso (N =< 1152921504606846975)).

%% Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
% !caps: !io
xao_ms_since(T0) ->
    Dt = (sys_time_ns() - T0),
    case (Dt < 0) of
        true -> 0;
        false -> al_div(Dt, 1000000)
    end.

%% Format a nanosecond duration as milliseconds with one decimal place.
xao_format_ms(DtNs) ->
    SafeDt = case (DtNs < 0) of
        true -> 0;
        false -> DtNs
    end,
    Tenths = al_div((SafeDt + 50000), 100000),
    Whole = al_div(Tenths, 10),
    Frac = al_mod(Tenths, 10),
    (al_str(Whole) ++ "." ++ al_str(Frac)).

%% Accumulate an unsigned decimal integer from ASCII digit bytes, returning nil on invalid bytes.
xao_parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xao_parse_uint_loop(S, al_wrap((I + 1)), N, ((Acc * 10) + al_wrap((C - 48))));
                false -> nil
            end
    end.

%% Parse a non-empty unsigned decimal string for CLI integer flags (--iters, --node-cap).
xao_parse_uint(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> xao_parse_uint_loop(S, 0, N, 0)
    end.

%% Find the index of the final '/' byte in a path string, or -1 if none.
xao_last_slash(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 47) of
            true -> I;
            false -> xao_last_slash(S, al_wrap((I - 1)))
        end
    end.

%% Return the parent directory of a file path (used to locate sibling imported modules).
xao_dirname(Path) ->
    N = al_len(Path),
    Idx = xao_last_slash(Path, al_wrap((N - 1))),
    case (Idx < 0) of
        true -> ".";
        false -> case (Idx =:= 0) of
            true -> "/";
            false -> al_sub(Path, 0, Idx)
        end
    end.

%% Join a directory path and filename with a single slash separator.
xao_path_join(Dir, Name) ->
    N = al_len(Dir),
    case (N =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, -1) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Return true if path exists and is not a directory according to sys-stat.
% !caps: !fs-ro
xao_regular_file_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_truthy(al_nth(3, St)))).

%% Stat a path safely under xa-try, returning #(ok stat) on success or #(err msg) on I/O errors (EACCES/ELOOP).
% !caps: (!fs-ro !try)
% -spec xao_try_stat(string()) -> any().
xao_try_stat(Path) ->
    al_try(fun() -> sys_stat(Path) end).

%% Probe whether path is an existing regular file, returning t, nil, or 'err on a stat I/O failure.
% !caps: (!fs-ro !try)
% -spec xao_mod_file_probe(string()) -> any().
xao_mod_file_probe(Path) ->
    R = xao_try_stat(Path),
    case (not (al_at(R, 0) =:= ok)) of
        true -> err;
        false ->
            St = al_at(R, 1),
            ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 32768))
    end.

%% Return true if path exists and is a regular file (S_IFREG) according to sys-stat.
% !caps: (!fs-ro !try)
% -spec xao_mod_file_p(string()) -> boolean().
xao_mod_file_p(Path) ->
    (xao_mod_file_probe(Path) =:= true).

%% Return true if path exists and is a directory according to sys-stat, failing closed on stat I/O errors.
% !caps: (!fs-ro !try)
% -spec xao_dir_p(string()) -> boolean().
xao_dir_p(Path) ->
    R = xao_try_stat(Path),
    case (not (al_at(R, 0) =:= ok)) of
        true -> nil;
        false ->
            St = al_at(R, 1),
            ((not (St =:= nil orelse St =:= [])) andalso (not al_null(al_nth(3, St))))
    end.

%% Byte-scan loop checking for ASCII control bytes (< 32 or 127) in CLI paths.
% -spec xao_has_bad_path_ctrl_loop(string(), integer(), integer()) -> boolean().
xao_has_bad_path_ctrl_loop(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case ((C < 32) orelse (C =:= 127)) of
                true -> true;
                false -> xao_has_bad_path_ctrl_loop(S, al_wrap((I + 1)), N)
            end
    end.

%% Return true if a CLI path contains ASCII control bytes.
% -spec xao_has_bad_path_ctrl_p(string()) -> boolean().
xao_has_bad_path_ctrl_p(S) ->
    xao_has_bad_path_ctrl_loop(S, 0, al_len(S)).

%% Validate every --lib-dir entry is non-empty, control-char-free, and an existing directory; return nil or an error message.
% !caps: (!fs-ro !try)
% -spec xao_validate_lib_dirs(xao_str_list()) -> any().
xao_validate_lib_dirs(Dirs) ->
    case (Dirs =:= nil orelse Dirs =:= []) of
        true -> nil;
        false ->
            Ld = al_car(Dirs),
            case ((al_len(Ld) =:= 0) orelse al_truthy(xao_has_bad_path_ctrl_p(Ld))) of
                true -> ("--lib-dir is invalid: " ++ Ld);
                false -> case (not al_truthy(xao_dir_p(Ld))) of
                    true -> ("--lib-dir is not an existing directory: " ++ Ld);
                    false -> xao_validate_lib_dirs(al_cdr(Dirs))
                end
            end
    end.

%% Return true if path is a regular file with at least one execute permission bit set.
% !caps: !fs-ro
xao_executable_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        (not ((al_nth(2, St) band 73) =:= 0))).

%% Push vector elements in reverse index order onto an explicit traversal stack.
% -spec xao_push_vec_elems(list(A), integer(), list(A)) -> list(A).
xao_push_vec_elems(V, Idx, Stk) ->
    case (Idx < 0) of
        true -> Stk;
        false -> xao_push_vec_elems(V, al_wrap((Idx - 1)), al_cons(al_at(V, Idx), Stk))
    end.

%% Count atom children directly and queue only nested lists, treating a dotted tail as another atom.
% -spec xao_ast_size_spine(any(), any(), integer()) -> integer().
xao_ast_size_spine(Xs, Stk, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xao_ast_size_loop(Stk, Acc);
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> xao_ast_size_loop(Stk, al_wrap((Acc + 1)));
            false -> E = al_car(Xs),
            case ((is_list(E) andalso E =/= []) andalso (not (al_car(E) =:= quote))) of
                true -> xao_ast_size_spine(al_cdr(Xs), al_cons(E, Stk), Acc);
                false -> xao_ast_size_spine(al_cdr(Xs), Stk, al_wrap((Acc + 1)))
            end
        end
    end.

%% Count queued, unquoted lists without allocating worklist cells for their atoms.
% -spec xao_ast_size_loop(any(), integer()) -> integer().
xao_ast_size_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> xao_ast_size_spine(al_car(Stk), al_cdr(Stk), Acc)
    end.

%% Compute the AST node count of a single expression for cost and stats reporting.
% -spec xao_ast_size(any()) -> integer().
xao_ast_size(Expr) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso (not (al_car(Expr) =:= quote))) of
        true -> xao_ast_size_spine(Expr, nil, 0);
        false -> 1
    end.

%% Sum AST node counts across a list of top-level forms.
xao_prog_ast_size_loop(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false -> xao_prog_ast_size_loop(al_cdr(Forms), al_wrap((Acc + xao_ast_size(al_car(Forms)))))
    end.

%% Compute total AST node count across an entire program for --stats.
xao_prog_ast_size(Forms) ->
    xao_prog_ast_size_loop(Forms, 0).

%% f64 literals. The e-graph hash-conses leaves with `equal`, which identifies 0.0 with -0.0 (and never matches NaN), so
%% a raw f64 atom would let two different literals share one e-class. Literals are therefore carried through the
%% optimizer as the pure private call (%f64 "<canonical text>") -- distinct text, distinct leaf -- and turned back into
%% f64 atoms by xao-fl-dec before anything is printed. No built-in law rewrites an f64 expression: every arithmetic law
%% demands a proven fixnum/integer operand, and the folder only folds integer literals.
xao_fl_enc(S) ->
    ['%f64', al_str(al_f64(S))].

%% Recognize the internal (%f64 "<text>") wrapper used to keep float leaves distinct in the e-graph.
xao_fl_form_p(X) ->
    ((is_list(X) andalso X =/= []) andalso
        (al_car(X) =:= '%f64') andalso
        al_pairp(al_cdr(X)) andalso
        is_list(al_car(al_cdr(X))) andalso
        al_null(al_cdr(al_cdr(X)))).

%% The encoding must be unforgeable: user symbols whose name starts with "%f64" are escaped by inserting a "~" after that
%% prefix ("%f64" -> "%f64~", "%f64~" -> "%f64~~", "%f64x" -> "%f64~x"), so the bare symbol %f64 (and the print-time
%% sentinels %f64pinf / %f64ninf) can only ever come from the encoder itself. Escaping is injective and undone on decode.
xao_f64_pfx_p(N, K) ->
    (is_list(N) andalso
        (al_len(N) >= K) andalso
        (al_at(N, 0) =:= 37) andalso
        (al_at(N, 1) =:= 102) andalso
        (al_at(N, 2) =:= 54) andalso
        (al_at(N, 3) =:= 52) andalso
        ((K =:= 4) orelse (al_at(N, 4) =:= 126))).

%% Fast byte-scan helper looking for any `%f64` substring starting at `i` via `bytes-find-byte` on `'%'`.
xao_str_has_f64_pfx_loop(S, I, N) ->
    case (al_wrap((I + 4)) > N) of
        true -> nil;
        false ->
            Hit = bytes_find_byte(S, I, 37),
            case ((Hit < 0) orelse (al_wrap((Hit + 4)) > N)) of
                true -> nil;
                false -> case ((al_at(S, al_wrap((Hit + 1))) =:= 102) andalso
                    (al_at(S, al_wrap((Hit + 2))) =:= 54) andalso
                    (al_at(S, al_wrap((Hit + 3))) =:= 52)) of
                    true -> true;
                    false -> xao_str_has_f64_pfx_loop(S, al_wrap((Hit + 1)), N)
                end
            end
    end.

%% Quick pre-check for whether serialized text contains `%f64` so the print-mode float fixup pass can be skipped when absent.
xao_str_has_f64_pfx_p(S) ->
    xao_str_has_f64_pfx_loop(S, 0, al_len(S)).

%% Escape user symbols starting with "%f64" by inserting '~' so the internal float wrapper is unforgeable.
xao_esc_sym(X) ->
    N = al_str(X),
    case al_truthy(xao_f64_pfx_p(N, 4)) of
        true -> al_sym(("%f64~" ++ al_sub(N, 4, al_len(N))));
        false -> X
    end.

%% Undo the "%f64~" escape on user symbols when decoding ASTs back to external form.
xao_unesc_sym(X) ->
    N = al_str(X),
    case al_truthy(xao_f64_pfx_p(N, 5)) of
        true -> al_sym(("%f64" ++ al_sub(N, 5, al_len(N))));
        false -> X
    end.

%% Decoders. mode 1 ("compare"): real f64 atoms (inf included), symbols unescaped -- equals the compiler reader's output.
%% mode 0 ("print"): +-inf become the symbols %f64pinf / %f64ninf and escaped symbols stay escaped; xao-format-out then
%% prints and rewrites those tokens to the literals 1e999 / -1e999 (format-program would print a bare, unreadable inf).
xao_fl_lit(Text, Mode) ->
    case ((Mode =:= 0) andalso (Text =:= "inf")) of
        true -> '%f64pinf';
        false -> case ((Mode =:= 0) andalso (Text =:= "-inf")) of
            true -> '%f64ninf';
            false -> al_f64(Text)
        end
    end.

%% Check whether any element of a vector AST node requires float-wrapper decoding or `%f64~` symbol unescaping.
xao_needs_dec_vec_p(V, I, Mode) ->
    case (I < 0) of
        true -> nil;
        false -> case al_truthy(xao_needs_dec_loop([al_at(V, I)], Mode)) of
            true -> true;
            false -> xao_needs_dec_vec_p(V, al_wrap((I - 1)), Mode)
        end
    end.

%% Worklist scan checking whether an AST contains any `%f64` float wrapper (or escaped `%f64~` symbol in compare mode) so unchanged trees avoid rebuilding.
xao_needs_dec_loop(Stk, Mode) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_truthy(xao_fl_form_p(X)) of
                true -> true;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xao_needs_dec_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Mode);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> case al_truthy(xao_needs_dec_vec_p(X, al_wrap((al_len(X) - 1)), Mode)) of
                            true -> true;
                            false -> xao_needs_dec_loop(Rem, Mode)
                        end;
                        false -> case ((Mode =:= 1) andalso is_atom(X) andalso al_truthy(xao_f64_pfx_p(al_str(X), 5))) of
                            true -> true;
                            false -> xao_needs_dec_loop(Rem, Mode)
                        end
                    end
                end
            end
    end.

%% Decode (%f64 ...) wrappers and escaped symbols across a proper or dotted list.
xao_fl_dec_list(X, Acc, Mode) ->
    case al_truthy(xao_fl_form_p(X)) of
        true -> xao_rev_append(Acc, xao_fl_lit(al_car(al_cdr(X)), Mode));
        false -> case (is_list(X) andalso X =/= []) of
            true -> xao_fl_dec_list(al_cdr(X), al_cons(xao_fl_dec_m_core(al_car(X), Mode), Acc), Mode);
            false -> xao_rev_append(Acc, xao_fl_dec_m_core(X, Mode))
        end
    end.

%% Decode (%f64 ...) wrappers and escaped symbols across every element of a vector literal.
xao_fl_dec_vec(V, I, Acc, Mode) ->
    case (I < 0) of
        true -> al_apply(vec, Acc);
        false -> xao_fl_dec_vec(V, al_wrap((I - 1)), al_cons(xao_fl_dec_m_core(al_at(V, I), Mode), Acc), Mode)
    end.

%% Recursively decode `(%f64 <text>)` wrappers back into `f64` literals (or print sentinels) and unescape `%f64~` symbols in compare mode.
xao_fl_dec_m_core(X, Mode) ->
    case al_truthy(xao_fl_form_p(X)) of
        true -> xao_fl_lit(al_car(al_cdr(X)), Mode);
        false -> case (is_list(X) andalso X =/= []) of
            true -> xao_fl_dec_list(X, nil, Mode);
            false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                true -> xao_fl_dec_vec(X, al_wrap((al_len(X) - 1)), nil, Mode);
                false -> case ((Mode =:= 1) andalso is_atom(X)) of
                    true -> xao_unesc_sym(X);
                    false -> X
                end
            end
        end
    end.

%% Recursively decode internal float wrappers and symbol escapes in compare (1) or print (0) mode.
xao_fl_dec_m(X, Mode) ->
    case al_truthy(xao_needs_dec_loop([X], Mode)) of
        true -> xao_fl_dec_m_core(X, Mode);
        false -> X
    end.

%% Decode an optimizer AST back into compiler-equivalent S-expressions with real f64 atoms.
xao_fl_dec(X) ->
    xao_fl_dec_m(X, 1).

%% ---- print-back: format-program on the print-mode tree, then a string/|sym|-aware token rewrite ----
%% Return true if a byte delimits S-expression atoms during print-back token fixup.
xao_tok_delim_p(C) ->
    ((C =:= 32) orelse
        (C =:= 9) orelse
        (C =:= 10) orelse
        (C =:= 13) orelse
        (C =:= 40) orelse
        (C =:= 41) orelse
        (C =:= 59) orelse
        (C =:= 34) orelse
        (C =:= 39) orelse
        (C =:= 44) orelse
        (C =:= 96)).

%% Advance past a line comment up to the terminating newline or end of text.
% -spec xao_skip_comment(string(), integer(), integer()) -> integer().
xao_skip_comment(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case (al_at(S, I) =:= 10) of
            true -> I;
            false -> xao_skip_comment(S, al_wrap((I + 1)), N)
        end
    end.

%% Scan forward to the next delimiter byte to isolate one printed atom token.
xao_tok_end(S, I, N) ->
    case ((I < N) andalso (not al_truthy(xao_tok_delim_p(al_at(S, I))))) of
        true -> xao_tok_end(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Scan past a double-quoted string literal (honoring backslash escapes) during print-back fixup.
xao_str_end(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case (al_at(S, I) =:= 92) of
            true -> xao_str_end(S, al_wrap((I + 2)), N);
            false -> case (al_at(S, I) =:= 34) of
                true -> al_wrap((I + 1));
                false -> xao_str_end(S, al_wrap((I + 1)), N)
            end
        end
    end.

%% Scan past a |...| bar-quoted symbol (honoring backslash escapes), returning -1 if unterminated.
xao_bar_end(S, I, N) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(S, I) =:= 92) of
            true -> xao_bar_end(S, al_wrap((I + 2)), N);
            false -> case (al_at(S, I) =:= 124) of
                true -> al_wrap((I + 1));
                false -> xao_bar_end(S, al_wrap((I + 1)), N)
            end
        end
    end.

%% Rewrite print-mode inf sentinels to readable 1e999/-1e999 literals and unescape %f64~ atoms.
xao_rewrite_atom(Tok) ->
    case (Tok =:= "%f64pinf") of
        true -> "1e999";
        false -> case (Tok =:= "%f64ninf") of
            true -> "-1e999";
            false -> case al_truthy(xao_f64_pfx_p(Tok, 5)) of
                true -> ("%f64" ++ al_sub(Tok, 5, al_len(Tok)));
                false -> Tok
            end
        end
    end.

%% Append the pending unmodified source slice followed by a rewritten token into the string-builder accumulator.
xao_fixup_flush(S, Start, End, Repl, Acc) ->
    Acc1 = case (End > Start) of
        true -> al_cons(al_sub(S, Start, End), Acc);
        false -> Acc
    end,
    al_cons(Repl, Acc1).

%% String- and |sym|-aware post-pass rewriting print-mode float sentinels without altering literal text.
xao_fixup_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true ->
            case ((Acc =:= nil orelse Acc =:= []) andalso (Start =:= 0)) of
                true -> S;
                false ->
                    Acc1 = case (Start < N) of
                        true -> al_cons(al_sub(S, Start, N), Acc);
                        false -> Acc
                    end,
                    bytes_concat(lists:reverse(Acc1))
            end;
        false ->
            C = al_at(S, I),
            case (C =:= 34) of
                true -> xao_fixup_loop(S, xao_str_end(S, al_wrap((I + 1)), N), N, Start, Acc);
                false -> case (C =:= 59) of
                    true -> xao_fixup_loop(S, xao_skip_comment(S, al_wrap((I + 1)), N), N, Start, Acc);
                    false -> case (C =:= 124) of
                        true -> E = xao_bar_end(S, al_wrap((I + 1)), N),
                        case (E < 0) of
                            true -> xao_fixup_loop(S, N, N, Start, Acc);
                            false -> case ((al_wrap((E - I)) >= 7) andalso
                                (al_at(S, al_wrap((I + 1))) =:= 37) andalso
                                (al_at(S, al_wrap((I + 2))) =:= 102) andalso
                                (al_at(S, al_wrap((I + 3))) =:= 54) andalso
                                (al_at(S, al_wrap((I + 4))) =:= 52) andalso
                                (al_at(S, al_wrap((I + 5))) =:= 126)) of
                                true -> Repl = ("|%f64" ++ al_sub(S, al_wrap((I + 6)), al_wrap((E - 1))) ++ "|"),
                                xao_fixup_loop(S, E, N, E, xao_fixup_flush(S, Start, I, Repl, Acc));
                                false -> xao_fixup_loop(S, E, N, Start, Acc)
                            end
                        end;
                        false -> case al_truthy(xao_tok_delim_p(C)) of
                            true -> xao_fixup_loop(S, al_wrap((I + 1)), N, Start, Acc);
                            false -> case (C =:= 37) of
                                true -> E_1 = xao_tok_end(S, I, N),
                                Tok = al_sub(S, I, E_1),
                                Rtok = xao_rewrite_atom(Tok),
                                case (Rtok =:= Tok) of
                                    true -> xao_fixup_loop(S, E_1, N, Start, Acc);
                                    false -> xao_fixup_loop(S, E_1, N, E_1, xao_fixup_flush(S, Start, I, Rtok, Acc))
                                end;
                                false -> xao_fixup_loop(S, xao_tok_end(S, I, N), N, Start, Acc)
                            end
                        end
                    end
                end
            end
    end.

%% Render optimized AST forms to readable Alien source with exact f64 and escaped-symbol round-tripping.
xao_format_out(Forms) ->
    Txt = format_program(xao_fl_dec_m(Forms, 0)),
    case al_truthy(xao_str_has_f64_pfx_p(Txt)) of
        true -> xao_fixup_loop(Txt, 0, al_len(Txt), 0, nil);
        false -> Txt
    end.

%% Reader: the compiler's own builtin parse-lisp (authoritative: |...| symbols, strings, comments, #( ), quotes, dots and
%% f64 literals all tokenize exactly as the compiler does). f64 atoms are then carried as (%f64 "text") leaves (see above).
xao_needs_enc_vec_p(V, I, CheckSym) ->
    case (I < 0) of
        true -> nil;
        false -> case al_truthy(xao_needs_enc_loop([al_at(V, I)], CheckSym)) of
            true -> true;
            false -> xao_needs_enc_vec_p(V, al_wrap((I - 1)), CheckSym)
        end
    end.

%% Worklist scan checking whether an AST contains any `f64` value (or `%f64`-prefixed symbol when `check-sym` is set) so float-free trees skip encoding.
xao_needs_enc_loop(Stk, CheckSym) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_list(X) andalso X =/= []) of
                true -> xao_needs_enc_loop([al_car(X) | al_cons(al_cdr(X), Rem)], CheckSym);
                false -> case is_float(X) of
                    true -> true;
                    false -> case (al_truthy(CheckSym) andalso is_atom(X)) of
                        true -> case al_truthy(xao_f64_pfx_p(al_str(X), 4)) of
                            true -> true;
                            false -> xao_needs_enc_loop(Rem, CheckSym)
                        end;
                        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                            true -> case al_truthy(xao_needs_enc_vec_p(X, al_wrap((al_len(X) - 1)), CheckSym)) of
                                true -> true;
                                false -> xao_needs_enc_loop(Rem, CheckSym)
                            end;
                            false -> xao_needs_enc_loop(Rem, CheckSym)
                        end
                    end
                end
            end
    end.

%% Encode raw f64 atoms and %f64-prefixed symbols across proper and dotted lists after parsing.
xao_enc_list(X, Acc) ->
    case (is_list(X) andalso X =/= []) of
        true -> xao_enc_list(al_cdr(X), al_cons(xao_enc_core(al_car(X)), Acc));
        false ->
            xao_rev_append(
                Acc,
                case is_float(X) of
                    true -> xao_fl_enc(X);
                    false -> xao_enc_core(X)
                end
            )
    end.

%% Encode raw f64 atoms and %f64-prefixed symbols across every element of a parsed vector.
xao_enc_vec(V, I, Acc) ->
    case (I < 0) of
        true -> al_apply(vec, Acc);
        false -> xao_enc_vec(V, al_wrap((I - 1)), al_cons(xao_enc_core(al_at(V, I)), Acc))
    end.

%% Recursively wrap `f64` literals as `(%f64 <text>)` and escape `%f64`-prefixed user symbols so floats stay exact and unforgeable in the e-graph.
xao_enc_core(X) ->
    case (is_list(X) andalso X =/= []) of
        true -> xao_enc_list(X, nil);
        false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
            true -> xao_enc_vec(X, al_wrap((al_len(X) - 1)), nil);
            false -> case is_float(X) of
                true -> ['%f64', al_str(X)];
                false -> case is_atom(X) of
                    true -> xao_esc_sym(X);
                    false -> X
                end
            end
        end
    end.

%% Encode an AST for e-graph rewriting only when a fast pre-scan finds floats or (if `check-sym`) `%f64`-prefixed symbols.
xao_enc_with_hint(X, CheckSym) ->
    case al_truthy(xao_needs_enc_loop([X], CheckSym)) of
        true -> xao_enc_core(X);
        false -> X
    end.

%% Walk parsed S-expressions to wrap f64 atoms in (%f64 text) and escape colliding %f64 symbols.
xao_enc(X) ->
    xao_enc_with_hint(X, true).

%% Unquoted dotted code (a . b) is not a program the optimizer can walk: return the first offending form, else nil.
xao_proper_list_p(L) ->
    case (L =:= nil orelse L =:= []) of
        true -> true;
        false -> case (is_list(L) andalso L =/= []) of
            true -> xao_proper_list_p(al_cdr(L));
            false -> nil
        end
    end.

%% Push the elements of a list onto the improper-check worklist as (form . qq-depth) items.
% -spec xao_improper_push(any(), integer(), any()) -> any().
xao_improper_push(Xs, D, Stk) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xao_improper_push(al_cdr(Xs), D, al_cons(al_cons(al_car(Xs), D), Stk));
        false -> Stk
    end.

%% Push the elements of a vector (quasiquote templates evaluate unquotes inside #(...)) at qq depth d.
% -spec xao_improper_push_vec(any(), integer(), integer(), any()) -> any().
xao_improper_push_vec(V, I, D, Stk) ->
    case (I < 0) of
        true -> Stk;
        false -> xao_improper_push_vec(V, al_wrap((I - 1)), D, al_cons(al_cons(al_at(V, I), D), Stk))
    end.

%% True when a code list spine is proper and does not end in an encoded dotted float tail (the reader's (a . 1.5)).
% -spec xao_code_spine_ok_p(any()) -> boolean().
xao_code_spine_ok_p(L) ->
    case (L =:= nil orelse L =:= []) of
        true -> true;
        false -> case (not (is_list(L) andalso L =/= [])) of
            true -> nil;
            false -> case al_truthy(xao_fl_form_p(L)) of
                true -> nil;
                false -> xao_code_spine_ok_p(al_cdr(L))
            end
        end
    end.

%% Accept a defmacro parameter list that is proper or ends in a dotted rest symbol `(a . rest)`, as the compiler does
%% (an encoded dotted float tail `(a . 1.5)` is not a rest symbol).
xao_macro_params_ok_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_truthy(xao_fl_form_p(Ps)) of
            true -> nil;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> xao_macro_params_ok_p(al_cdr(Ps));
                false -> (is_atom(Ps) andalso (not (Ps =:= true)))
            end
        end
    end.

%% Push case/match/recv-match clauses as code while skipping their data slots (case keys, match patterns); a
%% recv-match `((:after ms) ...)` head is code. Returns the new worklist, or (nil . clause) for a malformed clause.
% -spec xao_improper_push_clauses(any(), atom(), any()) -> any().
xao_improper_push_clauses(Cls, Kind, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> al_cons(true, Stk);
        false -> case (not al_pairp(al_car(Cls))) of
            true -> xao_improper_push_clauses(al_cdr(Cls), Kind, Stk);
            false -> Cl = al_car(Cls),
            AfterP = ((Kind =:= 'recv-match') andalso
                al_pairp(al_car(Cl)) andalso
                is_atom(al_car(al_car(Cl))) andalso
                (string:lowercase(al_str(al_car(al_car(Cl)))) =:= ":after")),
            case (not al_truthy(xao_code_spine_ok_p(Cl))) of
                true -> al_cons(nil, Cl);
                false ->
                    xao_improper_push_clauses(
                        al_cdr(Cls),
                        Kind,
                        xao_improper_push(
                            case al_truthy(AfterP) of
                                true -> Cl;
                                false -> al_cdr(Cl)
                            end,
                            0,
                            Stk
                        )
                    )
            end
        end
    end.

%% Check one quasiquote template node at depth d >= 1: dotted data is fine, (unquote x) at depth 1 is code again.
% -spec xao_improper_qq(any(), integer(), any(), any()) -> any().
xao_improper_qq(X, D, Rest, Macros) ->
    Hd = al_car(X),
    case (Hd =:= quasiquote) of
        true -> case al_truthy(xao_code_spine_ok_p(al_cdr(X))) of
            true -> xao_improper_loop(xao_improper_push(al_cdr(X), al_wrap((D + 1)), Rest), Macros);
            false -> X
        end;
        false -> case ((Hd =:= unquote) orelse (Hd =:= 'unquote-splicing')) of
            true -> case al_truthy(xao_code_spine_ok_p(al_cdr(X))) of
                true -> xao_improper_loop(xao_improper_push(al_cdr(X), al_wrap((D - 1)), Rest), Macros);
                false -> X
            end;
            false -> xao_improper_loop([al_cons(al_car(X), D) | al_cons(al_cons(al_cdr(X), D), Rest)], Macros)
        end
    end.

%% Iterative worklist of (form . qq-depth) items: depth 0 is code where dotted lists are rejected, depth > 0 is
%% quasiquote template data (dotted allowed). Data slots are skipped: quote, case keys, match patterns, defmacro rest
%% params and the arguments of calls headed by a name in `macros`.
% -spec xao_improper_loop(any(), any()) -> any().
xao_improper_loop(Stack, Macros) ->
    case (Stack =:= nil orelse Stack =:= []) of
        true -> nil;
        false ->
            It = al_car(Stack),
            X = al_car(It),
            D = al_cdr(It),
            Rest = al_cdr(Stack),
            case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                true -> xao_improper_loop(
                    case (D > 0) of
                        true -> xao_improper_push_vec(X, al_wrap((al_len(X) - 1)), D, Rest);
                        false -> Rest
                    end,
                    Macros
                );
                false -> case (not (is_list(X) andalso X =/= [])) of
                    true -> xao_improper_loop(Rest, Macros);
                    false -> case al_truthy(xao_fl_form_p(X)) of
                        true -> xao_improper_loop(Rest, Macros);
                        false -> case (D > 0) of
                            true -> xao_improper_qq(X, D, Rest, Macros);
                            false -> case (al_car(X) =:= quote) of
                                true -> case al_truthy(xao_code_spine_ok_p(al_cdr(X))) of
                                    true -> xao_improper_loop(Rest, Macros);
                                    false -> X
                                end;
                                false -> case (al_car(X) =:= quasiquote) of
                                    true -> xao_improper_qq(X, 0, Rest, Macros);
                                    false -> case ((al_car(X) =:= defmacro) andalso
                                        al_truthy(xao_code_spine_ok_p(X)) andalso
                                        al_pairp(al_cdr(X)) andalso
                                        al_pairp(al_cdr(al_cdr(X)))) of
                                        true -> case al_truthy(xao_macro_params_ok_p(al_nth(2, X))) of
                                            true -> xao_improper_loop(xao_improper_push(al_cdr(al_cdr(al_cdr(X))), 0, Rest), Macros);
                                            false -> al_nth(2, X)
                                        end;
                                        false -> case ((al_car(X) =:= 'case') orelse (al_car(X) =:= match) orelse (al_car(X) =:= 'recv-match')) of
                                            true -> case (not al_truthy(xao_code_spine_ok_p(X))) of
                                                true -> X;
                                                false ->
                                                    Recv = (al_car(X) =:= 'recv-match'),
                                                    Stk1 = case ((not al_truthy(Recv)) andalso al_pairp(al_cdr(X))) of
                                                        true -> al_cons(al_cons(al_car(al_cdr(X)), 0), Rest);
                                                        false -> Rest
                                                    end,
                                                    Pc = xao_improper_push_clauses(
                                                        case al_truthy(Recv) of
                                                            true -> al_cdr(X);
                                                            false -> case al_pairp(al_cdr(X)) of
                                                                true -> al_cdr(al_cdr(X));
                                                                false -> nil
                                                            end
                                                        end,
                                                        al_car(X),
                                                        Stk1
                                                    ),
                                                    case al_truthy(al_car(Pc)) of
                                                        true -> xao_improper_loop(al_cdr(Pc), Macros);
                                                        false -> al_cdr(Pc)
                                                    end
                                            end;
                                            false -> case (is_atom(al_car(X)) andalso al_truthy(xao_reader_macro_p(al_car(X), Macros))) of
                                                true -> case al_truthy(xao_code_spine_ok_p(X)) of
                                                    true -> xao_improper_loop(Rest, Macros);
                                                    false -> X
                                                end;
                                                false -> xao_improper_walk(X, Rest, X, Macros)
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

%% Traverse one code list spine looking for a non-nil dotted tail outside quote.
% -spec xao_improper_walk(any(), any(), any(), any()) -> any().
xao_improper_walk(L, Rest, Whole, Macros) ->
    case (is_list(L) andalso L =/= []) of
        true -> case al_truthy(xao_fl_form_p(L)) of
            true -> Whole;
            false -> xao_improper_walk(al_cdr(L), al_cons(al_cons(al_car(L), 0), Rest), Whole, Macros)
        end;
        false -> case (L =:= nil orelse L =:= []) of
            true -> xao_improper_loop(Rest, Macros);
            false -> Whole
        end
    end.

%% Return the first improper (dotted) code form in a program treating calls to `macros` as data, or nil if none.
% -spec xao_improper_code_m(list(any()), any()) -> any().
xao_improper_code_m(Forms, Macros) ->
    xao_improper_loop(xao_improper_push(Forms, 0, nil), Macros).

%% Return the first unquoted improper (dotted) code form in a program (no macro knowledge), or nil if none.
xao_improper_code(Forms) ->
    xao_improper_code_m(Forms, #{}).

%% the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
xao_lc_first(Msg) ->
    case (is_list(Msg) andalso (al_len(Msg) > 0)) of
        true -> (string:lowercase(al_sub(Msg, 0, 1)) ++ al_sub(Msg, 1, al_len(Msg)));
        false -> Msg
    end.

%% Parse Alien source via pure builtin try-parse-lisp and encode f64 leaves for the e-graph.
% -spec xao_parse_lisp(string()) -> {boolean(), any()}.
xao_parse_lisp(Src) ->
    R = al_try_parse_lisp(Src),
    case (al_at(R, 0) =:= ok) of
        true -> al_cons(true, xao_enc_with_hint(al_at(R, 1), (bytes_find_byte(Src, 0, 37) >= 0)));
        false -> al_cons(nil, xao_lc_first(al_at(R, 1)))
    end.

%% Thread-last (->>) step heads the compiler's xa-mac-thread-bad-head-p rejects (One Reader parity; a bound `t` is a
%% valid step, only `nil` is refused separately).
% -spec xao_thread_bad_head_p(string()) -> boolean().
xao_thread_bad_head_p(Hn) ->
    ((Hn =:= "quote") orelse
        (Hn =:= "__xa_vec_lit") orelse
        (Hn =:= "if") orelse
        (Hn =:= "cond") orelse
        (Hn =:= "case") orelse
        (Hn =:= "match") orelse
        (Hn =:= "recv-match") orelse
        (Hn =:= "let") orelse
        (Hn =:= "let*") orelse
        (Hn =:= "par-let") orelse
        (Hn =:= "mv-let") orelse
        (Hn =:= "bind") orelse
        (Hn =:= "lambda") orelse
        (Hn =:= "progn") orelse
        (Hn =:= "and") orelse
        (Hn =:= "or") orelse
        (Hn =:= "def") orelse
        (Hn =:= "defun") orelse
        (Hn =:= "def-") orelse
        (Hn =:= "defun-local") orelse
        (Hn =:= "struct") orelse
        (Hn =:= "defstruct") orelse
        (Hn =:= "data") orelse
        (Hn =:= "module") orelse
        (Hn =:= "import") orelse
        (Hn =:= "export") orelse
        (Hn =:= "setq") orelse
        (Hn =:= "defvar") orelse
        (Hn =:= "while") orelse
        (Hn =:= "with-arena") orelse
        (Hn =:= "catch-return") orelse
        (Hn =:= "return-val") orelse
        (Hn =:= "values") orelse
        (Hn =:= "future") orelse
        (Hn =:= "map") orelse
        (Hn =:= "->>") orelse
        (Hn =:= "quasiquote") orelse
        (Hn =:= "unquote") orelse
        (Hn =:= "unquote-splicing") orelse
        (Hn =:= "defmacro")).

%% Validate ->> steps across a list of expressions, returning the first error string or nil.
% -spec xao_check_thread_list(any(), any()) -> any().
xao_check_thread_list(Xs, Macros) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Err = xao_check_thread_expr(al_car(Xs), Macros),
            case (Err =:= nil orelse Err =:= []) of
                true -> xao_check_thread_list(al_cdr(Xs), Macros);
                false -> Err
            end
    end.

%% Validate ->> steps inside unquoted expressions nested within a quasiquoted vector literal.
% -spec xao_check_thread_qq_vec(any(), integer(), integer(), integer(), any()) -> any().
xao_check_thread_qq_vec(V, I, N, Depth, Macros) ->
    case (I >= N) of
        true -> nil;
        false ->
            Err = xao_check_thread_qq(al_at(V, I), Depth, Macros),
            case (Err =:= nil orelse Err =:= []) of
                true -> xao_check_thread_qq_vec(V, al_wrap((I + 1)), N, Depth, Macros);
                false -> Err
            end
    end.

%% Validate ->> steps inside unquoted expressions nested within a quasiquoted list.
% -spec xao_check_thread_qq_list(any(), integer(), any()) -> any().
xao_check_thread_qq_list(Xs, Depth, Macros) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Err = xao_check_thread_qq(al_car(Xs), Depth, Macros),
            case (Err =:= nil orelse Err =:= []) of
                true -> xao_check_thread_qq_list(al_cdr(Xs), Depth, Macros);
                false -> Err
            end
    end.

%% Track quasiquote nesting depth and validate ->> forms only when unquoted back to depth 0.
% -spec xao_check_thread_qq(any(), integer(), any()) -> any().
xao_check_thread_qq(E, Depth, Macros) ->
    case (is_tuple(E) andalso element(1, E) =:= al_vec) of
        true -> xao_check_thread_qq_vec(E, 0, al_len(E), Depth, Macros);
        false -> case (not (is_list(E) andalso E =/= [])) of
            true -> nil;
            false -> case al_truthy(xao_fl_form_p(E)) of
                true -> nil;
                false -> case (is_atom(al_car(E)) andalso (al_car(E) =:= quasiquote)) of
                    true -> case al_truthy(xao_proper_list_p(al_cdr(E))) of
                        true -> xao_check_thread_qq_list(al_cdr(E), al_wrap((Depth + 1)), Macros);
                        false -> nil
                    end;
                    false -> case (is_atom(al_car(E)) andalso ((al_car(E) =:= unquote) orelse (al_car(E) =:= 'unquote-splicing'))) of
                        true -> case al_truthy(xao_proper_list_p(al_cdr(E))) of
                            true ->
                                case (Depth =< 1) of
                                    true -> xao_check_thread_list(al_cdr(E), Macros);
                                    false -> xao_check_thread_qq_list(al_cdr(E), al_wrap((Depth - 1)), Macros)
                                end;
                            false -> nil
                        end;
                        false -> Err = xao_check_thread_qq(al_car(E), Depth, Macros),
                        case (Err =:= nil orelse Err =:= []) of
                            true -> xao_check_thread_qq(al_cdr(E), Depth, Macros);
                            false -> Err
                        end
                    end
                end
            end
        end
    end.

%% Validate every pipeline step of a ->> form against forbidden heads and malformed step shapes. The compiler never
%% macro-expands a step head, so step arguments are code even when the head names a macro.
% -spec xao_check_thread_steps(any(), any()) -> any().
xao_check_thread_steps(Steps, Macros) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> nil;
        false ->
            St = al_car(Steps),
            case is_atom(St) of
                true -> case ((St =:= nil orelse St =:= []) orelse
                    al_truthy(xao_thread_bad_head_p(string:lowercase(al_str(St))))) of
                    true -> ("Invalid ->> step: " ++ format_sexp(xao_fl_dec(St)));
                    false -> xao_check_thread_steps(al_cdr(Steps), Macros)
                end;
                false -> case ((is_list(St) andalso St =/= []) andalso
                    (not al_truthy(xao_fl_form_p(St))) andalso
                    al_truthy(xao_proper_list_p(St))) of
                    true -> Shd = al_car(St),
                    case (((is_list(Shd) andalso Shd =/= []) andalso (not al_truthy(xao_fl_form_p(Shd)))) orelse
                        (is_atom(Shd) andalso
                            (not (Shd =:= nil orelse Shd =:= [])) andalso
                            (not al_truthy(xao_thread_bad_head_p(string:lowercase(al_str(Shd))))))) of
                        true ->
                            Err = xao_check_thread_list(St, Macros),
                            case (Err =:= nil orelse Err =:= []) of
                                true -> xao_check_thread_steps(al_cdr(Steps), Macros);
                                false -> Err
                            end;
                        false -> ("Invalid ->> step: " ++ format_sexp(xao_fl_dec(St)))
                    end;
                    false -> ("Invalid ->> step: " ++ format_sexp(xao_fl_dec(St)))
                end
            end
    end.

%% Validate ->> steps in the RHS expressions of let/let*/par-let bindings.
% -spec xao_check_thread_bnds(any(), any()) -> any().
xao_check_thread_bnds(Bnds, Macros) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> nil;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso
                al_truthy(xao_proper_list_p(B)) andalso
                (xao_proper_list_len(B) =:= 2)) of
                true ->
                    Err = xao_check_thread_expr(al_car(al_cdr(B)), Macros),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> xao_check_thread_bnds(al_cdr(Bnds), Macros);
                        false -> Err
                    end;
                false -> xao_check_thread_bnds(al_cdr(Bnds), Macros)
            end
    end.

%% Validate ->> steps across all clauses of a cond form.
% -spec xao_check_thread_cond(any(), any()) -> any().
xao_check_thread_cond(Cls, Macros) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl))) of
                true ->
                    Err = xao_check_thread_list(Cl, Macros),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> xao_check_thread_cond(al_cdr(Cls), Macros);
                        false -> Err
                    end;
                false -> xao_check_thread_cond(al_cdr(Cls), Macros)
            end
    end.

%% Validate ->> steps across case branch bodies while skipping match key lists.
% -spec xao_check_thread_case(any(), any()) -> any().
xao_check_thread_case(Cls, Macros) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl))) of
                true ->
                    Err = xao_check_thread_list(al_cdr(Cl), Macros),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> xao_check_thread_case(al_cdr(Cls), Macros);
                        false -> Err
                    end;
                false -> xao_check_thread_case(al_cdr(Cls), Macros)
            end
    end.

%% Validate ->> steps across match :when guards and clause bodies while skipping patterns.
% -spec xao_check_thread_match(any(), any()) -> any().
xao_check_thread_match(Cls, Macros) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true ->
                    Rest = al_cdr(Cl),
                    case (is_atom(al_car(Rest)) andalso
                        (string:lowercase(al_str(al_car(Rest))) =:= ":when") andalso
                        al_pairp(al_cdr(Rest)) andalso
                        al_pairp(al_cdr(al_cdr(Rest)))) of
                        true ->
                            Err = xao_check_thread_expr(al_car(al_cdr(Rest)), Macros),
                            case (Err =:= nil orelse Err =:= []) of
                                true ->
                                    Err2 = xao_check_thread_list(al_cdr(al_cdr(Rest)), Macros),
                                    case (Err2 =:= nil orelse Err2 =:= []) of
                                        true -> xao_check_thread_match(al_cdr(Cls), Macros);
                                        false -> Err2
                                    end;
                                false -> Err
                            end;
                        false ->
                            Err_1 = xao_check_thread_list(Rest, Macros),
                            case (Err_1 =:= nil orelse Err_1 =:= []) of
                                true -> xao_check_thread_match(al_cdr(Cls), Macros);
                                false -> Err_1
                            end
                    end;
                false -> xao_check_thread_match(al_cdr(Cls), Macros)
            end
    end.

%% Validate ->> steps across recv-match timeout expressions, :when guards, and branch bodies.
% -spec xao_check_thread_recv(any(), any()) -> any().
xao_check_thread_recv(Cls, Macros) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl)))) of
                true -> xao_check_thread_recv(al_cdr(Cls), Macros);
                false -> case (al_pairp(al_car(Cl)) andalso
                    is_atom(al_car(al_car(Cl))) andalso
                    al_truthy(begin
                        Kw = string:lowercase(al_str(al_car(al_car(Cl)))),
                        ((Kw =:= ":after") orelse (Kw =:= ":timeout"))
                    end)) of
                    true -> Err = case al_pairp(al_cdr(al_car(Cl))) of
                        true -> xao_check_thread_expr(al_car(al_cdr(al_car(Cl))), Macros);
                        false -> nil
                    end,
                    case (Err =:= nil orelse Err =:= []) of
                        true ->
                            Err2 = xao_check_thread_list(al_cdr(Cl), Macros),
                            case (Err2 =:= nil orelse Err2 =:= []) of
                                true -> xao_check_thread_recv(al_cdr(Cls), Macros);
                                false -> Err2
                            end;
                        false -> Err
                    end;
                    false -> Err_1 = xao_check_thread_match([Cl], Macros),
                    case (Err_1 =:= nil orelse Err_1 =:= []) of
                        true -> xao_check_thread_recv(al_cdr(Cls), Macros);
                        false -> Err_1
                    end
                end
            end
    end.

%% Validate ->> forms recursively within an expression, respecting quoting and special binding forms; the
%% arguments of a known macro call are unevaluated syntax handed to the macro, so they are never checked.
% -spec xao_check_thread_expr(any(), any()) -> any().
xao_check_thread_expr(Expr, Macros) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> nil;
        false -> case al_truthy(xao_fl_form_p(Expr)) of
            true -> nil;
            false -> case (not al_truthy(xao_proper_list_p(Expr))) of
                true -> nil;
                false -> Hd = al_car(Expr),
                Args = al_cdr(Expr),
                case (not is_atom(Hd)) of
                    true -> xao_check_thread_list(Expr, Macros);
                    false -> case al_truthy(xao_reader_macro_p(Hd, Macros)) of
                        true -> nil;
                        false -> Hn = string:lowercase(al_str(Hd)),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> nil;
                            false -> case (Hn =:= "quasiquote") of
                                true -> case (is_list(Args) andalso Args =/= []) of
                                    true -> xao_check_thread_qq(al_car(Args), 1, Macros);
                                    false -> nil
                                end;
                                false -> case (Hn =:= "->>") of
                                    true -> case (Args =:= nil orelse Args =:= []) of
                                        true -> "Syntax error: ->> requires at least 1 argument";
                                        false ->
                                            Err = xao_check_thread_expr(al_car(Args), Macros),
                                            case (Err =:= nil orelse Err =:= []) of
                                                true -> xao_check_thread_steps(al_cdr(Args), Macros);
                                                false -> Err
                                            end
                                    end;
                                    false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                        (is_list(Args) andalso Args =/= []) andalso
                                        al_truthy(xao_proper_list_p(al_car(Args)))) of
                                        true -> Err_1 = xao_check_thread_bnds(al_car(Args), Macros),
                                        case (Err_1 =:= nil orelse Err_1 =:= []) of
                                            true -> xao_check_thread_list(al_cdr(Args), Macros);
                                            false -> Err_1
                                        end;
                                        false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                            (is_list(Args) andalso Args =/= []) andalso
                                            al_pairp(al_cdr(Args))) of
                                            true -> Err_2 = xao_check_thread_expr(al_car(al_cdr(Args)), Macros),
                                            case (Err_2 =:= nil orelse Err_2 =:= []) of
                                                true -> xao_check_thread_list(al_cdr(al_cdr(Args)), Macros);
                                                false -> Err_2
                                            end;
                                            false -> case ((Hn =:= "lambda") andalso (is_list(Args) andalso Args =/= [])) of
                                                true -> xao_check_thread_list(al_cdr(Args), Macros);
                                                false -> case (Hn =:= "cond") of
                                                    true -> xao_check_thread_cond(Args, Macros);
                                                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                                        true -> Err_3 = xao_check_thread_expr(al_car(Args), Macros),
                                                        case (Err_3 =:= nil orelse Err_3 =:= []) of
                                                            true -> xao_check_thread_case(al_cdr(Args), Macros);
                                                            false -> Err_3
                                                        end;
                                                        false -> case ((Hn =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                                            true -> Err_4 = xao_check_thread_expr(al_car(Args), Macros),
                                                            case (Err_4 =:= nil orelse Err_4 =:= []) of
                                                                true -> xao_check_thread_match(al_cdr(Args), Macros);
                                                                false -> Err_4
                                                            end;
                                                            false -> case (Hn =:= "recv-match") of
                                                                true -> xao_check_thread_recv(Args, Macros);
                                                                false -> xao_check_thread_list(Args, Macros)
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Validate ->> steps inside inline parameter refinement predicates.
% -spec xao_check_thread_params(any(), any()) -> any().
xao_check_thread_params(Ps, Macros) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso
                al_truthy(xao_proper_list_p(P)) andalso
                (xao_proper_list_len(P) =:= 3)) of
                true ->
                    Err = xao_check_thread_expr(al_nth(2, P), Macros),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> xao_check_thread_params(al_cdr(Ps), Macros);
                        false -> Err
                    end;
                false -> xao_check_thread_params(al_cdr(Ps), Macros)
            end
    end.

%% Validate ->> steps in a defun tail: at most one `-> ret` (its refinement predicate checked) and one capability slot
%% are skipped exactly like xao-split-def-parts, then the whole remaining tail (contracts and body) is code.
% -spec xao_check_thread_def_rest_with(any(), any(), any()) -> any().
xao_check_thread_def_rest_with(Rest, Tpset, Macros) ->
    HasRet = ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (string:lowercase(al_str(al_car(Rest))) =:= "->") andalso
        al_pairp(al_cdr(Rest)) andalso
        al_pairp(al_cdr(al_cdr(Rest)))),
    Pred = case al_truthy(HasRet) of
        true -> al_cdr(xao_split_ret_refinement_with(al_car(al_cdr(Rest)), Tpset));
        false -> nil
    end,
    Err0 = case (Pred =:= nil orelse Pred =:= []) of
        true -> nil;
        false -> xao_check_thread_expr(Pred, Macros)
    end,
    Rem0 = case al_truthy(HasRet) of
        true -> al_cdr(al_cdr(Rest));
        false -> Rest
    end,
    Rem1 = case ((is_list(Rem0) andalso Rem0 =/= []) andalso
        al_pairp(al_cdr(Rem0)) andalso
        al_truthy(xao_cap_slot_p(al_car(Rem0)))) of
        true -> al_cdr(Rem0);
        false -> Rem0
    end,
    case (Err0 =:= nil orelse Err0 =:= []) of
        true -> xao_check_thread_list(Rem1, Macros);
        false -> Err0
    end.

%% Validate ->> steps across all top-level and module forms, skipping type/struct/data/import/export declarations
%% and the unevaluated arguments of calls to the known macros in `macros`.
% -spec xao_check_thread_top(any(), any()) -> any().
xao_check_thread_top(Forms, Macros) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F = al_car(Forms),
            Err = case ((not (is_list(F) andalso F =/= [])) orelse
                (not al_truthy(xao_proper_list_p(F))) orelse
                (not is_atom(al_car(F)))) of
                true -> xao_check_thread_expr(F, Macros);
                false -> Hn = string:lowercase(al_str(al_car(F))),
                case ((Hn =:= "struct") orelse
                    (Hn =:= "defstruct") orelse
                    (Hn =:= "data") orelse
                    (Hn =:= "type") orelse
                    (Hn =:= "import") orelse
                    (Hn =:= "export")) of
                    true -> nil;
                    false -> case ((Hn =:= "module") andalso al_pairp(al_cdr(F))) of
                        true -> xao_check_thread_top(al_cdr(al_cdr(F)), Macros);
                        false -> case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                            (xao_proper_list_len(F) >= 4) andalso
                            al_truthy(xao_fn_hdr_valid_p(al_car(al_cdr(F)))) andalso
                            al_truthy(xao_proper_list_p(al_nth(2, F)))) of
                            true -> Tpset = xao_tparams_set(xao_fn_hdr_tparams(al_car(al_cdr(F))), #{}),
                            Pe = xao_check_thread_params(al_nth(2, F), Macros),
                            case (Pe =:= nil orelse Pe =:= []) of
                                true -> xao_check_thread_def_rest_with(al_cdr(al_cdr(al_cdr(F))), Tpset, Macros);
                                false -> Pe
                            end;
                            false -> case ((Hn =:= "defmacro") andalso (xao_proper_list_len(F) >= 4)) of
                                true -> xao_check_thread_list(al_cdr(al_cdr(al_cdr(F))), Macros);
                                false -> case (((Hn =:= "law") orelse (Hn =:= "bidi-law") orelse (Hn =:= "verify-theorem")) andalso
                                    (xao_proper_list_len(F) >= 5)) of
                                    true -> xao_check_thread_list(al_cdr(al_cdr(al_cdr(F))), Macros);
                                    false -> case ((Hn =:= "defvar") andalso (xao_proper_list_len(F) =:= 3)) of
                                        true -> xao_check_thread_expr(al_nth(2, F), Macros);
                                        false -> xao_check_thread_expr(F, Macros)
                                    end
                                end
                            end
                        end
                    end
                end
            end,
            case (Err =:= nil orelse Err =:= []) of
                true -> xao_check_thread_top(al_cdr(Forms), Macros);
                false -> Err
            end
    end.

%% Clean error message for the first improper (dotted) code form found by xao-improper-code-m.
% -spec xao_improper_msg(any()) -> string().
xao_improper_msg(Bad) ->
    case ((is_list(Bad) andalso Bad =/= []) andalso (al_car(Bad) =:= quote)) of
        true -> "malformed quote: improper argument list";
        false -> ("improper (dotted) list outside quote: " ++ format_sexp(xao_fl_dec(Bad)))
    end.

%% The lenient reader treats every non-reserved symbol in the input as a possible macro head.
%% Check that case on demand rather than collecting, sorting and filtering the whole symbol set.
% -spec xao_reader_macro_p(any(), any()) -> boolean().
xao_reader_macro_p(Hd, Macros) ->
    case (Macros =:= nil orelse Macros =:= []) of
        true -> ((not (Hd =:= nil orelse Hd =:= [])) andalso (not al_truthy(xao_macro_reserved_p(Hd))));
        false -> maps:is_key(Hd, Macros)
    end.

%% Reader core: builtin parse plus a first, lenient dotted-code check (any non-reserved head may be a macro, so only
%% special-form structure is checked), enough for import resolution to walk the forms safely.
% -spec xao_parse_program_raw(string()) -> {boolean(), any()}.
xao_parse_program_raw(Src) ->
    R = xao_parse_lisp(Src),
    case al_null(al_car(R)) of
        true -> R;
        false ->
            Bad = xao_improper_code_m(al_cdr(R), nil),
            case (Bad =:= nil orelse Bad =:= []) of
                true -> R;
                false -> al_cons(nil, xao_improper_msg(Bad))
            end
    end.

%% Names the compiler refuses as defmacro names (xa-umac-reserved-p), so a call headed by one is never a macro call.
% -spec xao_macro_reserved_p(any()) -> boolean().
xao_macro_reserved_p(S) ->
    Hn = string:lowercase(al_str(S)),
    N = al_len(Hn),
    ((Hn =:= "nil") orelse
        (Hn =:= "t") orelse
        (Hn =:= "quote") orelse
        (Hn =:= "quasiquote") orelse
        (Hn =:= "unquote") orelse
        (Hn =:= "unquote-splicing") orelse
        (Hn =:= "if") orelse
        (Hn =:= "cond") orelse
        (Hn =:= "case") orelse
        (Hn =:= "match") orelse
        (Hn =:= "recv-match") orelse
        (Hn =:= "let") orelse
        (Hn =:= "let*") orelse
        (Hn =:= "par-let") orelse
        (Hn =:= "mv-let") orelse
        (Hn =:= "bind") orelse
        (Hn =:= "lambda") orelse
        (Hn =:= "progn") orelse
        (Hn =:= "and") orelse
        (Hn =:= "or") orelse
        (Hn =:= "def") orelse
        (Hn =:= "defun") orelse
        (Hn =:= "def-") orelse
        (Hn =:= "defun-local") orelse
        (Hn =:= "defmacro") orelse
        (Hn =:= "struct") orelse
        (Hn =:= "defstruct") orelse
        (Hn =:= "data") orelse
        (Hn =:= "module") orelse
        (Hn =:= "import") orelse
        (Hn =:= "export") orelse
        (Hn =:= "law") orelse
        (Hn =:= "bidi-law") orelse
        (Hn =:= "verify-theorem") orelse
        (Hn =:= "requires") orelse
        (Hn =:= "ensures") orelse
        (Hn =:= "decreases") orelse
        (Hn =:= "setq") orelse
        (Hn =:= "defvar") orelse
        (Hn =:= "while") orelse
        (Hn =:= "with-arena") orelse
        (Hn =:= "catch-return") orelse
        (Hn =:= "return-val") orelse
        (Hn =:= "values") orelse
        (Hn =:= "future") orelse
        (Hn =:= "map") orelse
        (Hn =:= "->>") orelse
        ((N >= 5) andalso (al_sub(Hn, 0, 5) =:= "__xa_")) orelse
        ((N >= 6) andalso (al_sub(Hn, 0, 6) =:= "__xam_")) orelse
        ((N >= 7) andalso (al_sub(Hn, 0, 7) =:= "xa-std-"))).

%% Post-resolution source checks (dotted code, then ->> shapes) outside macro-call arguments; returns an error or nil.
%% When the guard keeps the program verbatim (unresolved import, external or local strict mode) any non-reserved head
%% may be an unseen macro, so only special-form structure is checked.
% -spec xao_check_res(list(any()), string(), list()) -> any().
xao_check_res(Forms, Src, Res) ->
    Sc = xao_mg_scan_toplevel(Forms, nil, al_at(Res, 0)),
    Fc = case al_at(Res, 1) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_at(Res, 4) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    al_car(Sc)
            end
    end,
    Macros = case al_truthy(Fc) of
        true -> nil;
        false -> al_cdr(Sc)
    end,
    Bad = case al_truthy(Fc) of
        true -> nil;
        false -> xao_improper_code_m(Forms, Macros)
    end,
    case (not (Bad =:= nil orelse Bad =:= [])) of
        true -> xao_improper_msg(Bad);
        false -> case (not (al_truthy(xao_str_contains_p(Src, ">>")) orelse al_truthy(xao_str_contains_p(Src, "|")))) of
            true -> nil;
            false -> xao_check_thread_top(Forms, Macros)
        end
    end.

%% Program reader: like xao-parse-lisp, but unquoted dotted code and malformed ->> are clean errors. File-system
%% free: in-file macros are known and any import counts as unresolved (the CLI uses xao-parse-program-file).
% -spec xao_parse_program(string()) -> {boolean(), any()}.
xao_parse_program(Src) ->
    R = xao_parse_program_raw(Src),
    case al_null(al_car(R)) of
        true -> R;
        false ->
            Forms = al_cdr(R),
            Res = al_vec([
                xao_mg_collect(Forms, nil, nil, #{}),
                (not al_null(xao_mg_imports(Forms, nil))),
                nil,
                nil,
                nil
            ]),
            Err = xao_check_res(Forms, Src, Res),
            case (Err =:= nil orelse Err =:= []) of
                true -> R;
                false -> al_cons(nil, Err)
            end
    end.

%% Conservative pure (non-effectful) allowlist: ops with no side effects,
%% I/O, actor, JIT, or mutation. Totality / trap-freedom is tracked separately
%% by xao-total-expr-p so partial pure ops (car, f32-vec-ref, *-get-or,
%% list-head-or, try-parse-lisp, etc.) are never dropped or reordered across traps.
xao_pure_op_p(Sym) ->
    case Sym of
        '+' -> true;
        '-' -> true;
        '*' -> true;
        'fx+' -> true;
        'fx-' -> true;
        'fx*' -> true;
        fxand -> true;
        fxor -> true;
        fxxor -> true;
        fxshl -> true;
        fxshr -> true;
        'fx<' -> true;
        'fx>' -> true;
        'fx<=' -> true;
        'fx>=' -> true;
        'fx=' -> true;
        '<' -> true;
        '>' -> true;
        '<=' -> true;
        '>=' -> true;
        '=' -> true;
        eq -> true;
        equal -> true;
        'not' -> true;
        null -> true;
        pairp -> true;
        numberp -> true;
        stringp -> true;
        symbolp -> true;
        vecp -> true;
        mapp -> true;
        cons -> true;
        list -> true;
        vec -> true;
        car -> true;
        cdr -> true;
        len -> true;
        length -> true;
        'string-length' -> true;
        'vec-len' -> true;
        'map-len' -> true;
        'map-get-or' -> true;
        'get-or' -> true;
        'vec-get-or' -> true;
        'pvec-get-or' -> true;
        'list-head-or' -> true;
        'try-parse-lisp' -> true;
        f64 -> true;
        '%f64' -> true;
        'f64+' -> true;
        'f64-' -> true;
        'f64*' -> true;
        'f64<' -> true;
        'f64>' -> true;
        'f64=' -> true;
        'f32-vec-make' -> true;
        'f32-vec-from-list' -> true;
        'f32-vecp' -> true;
        'f64-vecp' -> true;
        'f32-vec-len' -> true;
        'f32-vec-ref' -> true;
        'f32-vec-set' -> true;
        'f32-vec-dot' -> true;
        'f32-vec-add' -> true;
        'f32-vec-scale' -> true;
        'f32-vec-sum' -> true;
        'i32-vec-make' -> true;
        'i32-vec-from-list' -> true;
        'i32-vecp' -> true;
        'i32-vec-len' -> true;
        'i32-vec-ref' -> true;
        'i32-vec-set' -> true;
        'i32-vec-add' -> true;
        'i32-vec-dot' -> true;
        'i32-vec-sum' -> true;
        'u8-vec-make' -> true;
        'u8-vec-from-list' -> true;
        'u8-vecp' -> true;
        'u8-vec-len' -> true;
        'u8-vec-ref' -> true;
        'u8-vec-set' -> true;
        'u8-vec-find' -> true;
        'u8-vec-sum' -> true;
        _ -> nil
    end.

%% Return true if a symbol starts with '!' (capability tag or linear type sigil).
xao_sym_bang_p(X) ->
    case is_atom(X) of
        true ->
            begin
                S = al_str(X),
                ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33))
            end;
        false -> nil
    end.

%% Check whether a type annotation names an integer type (i64, int, or fixnum).
xao_int_type_p(Ty) ->
    case is_atom(Ty) of
        true ->
            begin
                S = string:lowercase(al_str(Ty)),
                ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum"))
            end;
        false -> nil
    end.

%% Check whether a type annotation names a list type (bare list or parameterized (list T)).
xao_list_type_p(Ty) ->
    ((is_atom(Ty) andalso (string:lowercase(al_str(Ty)) =:= "list")) orelse
        ((is_list(Ty) andalso Ty =/= []) andalso
            is_atom(al_car(Ty)) andalso
            (string:lowercase(al_str(al_car(Ty))) =:= "list"))).

%% Extract the bound variable symbol from an untyped or typed let/let* binding pair.
xao_bind_var_sym(B) ->
    case (not (is_list(B) andalso B =/= [])) of
        true -> nil;
        false -> case al_null(al_car(B)) of
            true -> '__xa_nil_sym';
            false -> case is_atom(al_car(B)) of
                true -> al_car(B);
                false -> case (al_pairp(al_car(B)) andalso al_null(al_car(al_car(B)))) of
                    true -> '__xa_nil_sym';
                    false -> case (al_pairp(al_car(B)) andalso is_atom(al_car(al_car(B)))) of
                        true -> al_car(al_car(B));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Extract the optional type annotation from a typed let/let* binding pair.
xao_bind_var_type(B) ->
    case ((is_list(B) andalso B =/= []) andalso
        al_pairp(al_car(B)) andalso
        al_pairp(al_cdr(al_car(B))) andalso
        al_null(al_cdr(al_cdr(al_car(B))))) of
        true -> al_car(al_cdr(al_car(B)));
        false -> nil
    end.

%% Extract the parameter symbol from a bare, typed, or refined function parameter spec.
xao_param_sym(P) ->
    case (P =:= nil orelse P =:= []) of
        true -> '__xa_nil_sym';
        false -> case is_atom(P) of
            true -> P;
            false -> case ((is_list(P) andalso P =/= []) andalso
                (al_null(al_car(P)) orelse is_atom(al_car(P))) andalso
                al_pairp(al_cdr(P)) andalso
                (al_null(al_cdr(al_cdr(P))) orelse
                    (al_pairp(al_cdr(al_cdr(P))) andalso al_null(al_cdr(al_cdr(al_cdr(P))))))) of
                true -> case al_null(al_car(P)) of
                    true -> '__xa_nil_sym';
                    false -> al_car(P)
                end;
                false -> nil
            end
        end
    end.

%% Extract the optional type annotation from a typed or refined function parameter spec.
xao_param_type(P) ->
    case ((is_list(P) andalso P =/= []) andalso
        (al_null(al_car(P)) orelse is_atom(al_car(P))) andalso
        al_pairp(al_cdr(P)) andalso
        (al_null(al_cdr(al_cdr(P))) orelse
            (al_pairp(al_cdr(al_cdr(P))) andalso al_null(al_cdr(al_cdr(al_cdr(P))))))) of
        true -> al_car(al_cdr(P));
        false -> nil
    end.

%% Record all parameter names from a parameter list into the lexical shadow map.
% -spec xao_shadow_add_params(list(any()), xao_shadow_set()) -> xao_shadow_set().
xao_shadow_add_params(Params, Shadow) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Shadow;
        false ->
            Ps = xao_param_sym(al_car(Params)),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> xao_shadow_add_params(al_cdr(Params), Shadow);
                false -> xao_shadow_add_params(al_cdr(Params), al_put(Shadow, Ps, true))
            end
    end.

%% Record a list of bound variable symbols (including nil sentinel) into the lexical shadow map.
% -spec xao_shadow_add_syms(list(any()), xao_shadow_set()) -> xao_shadow_set().
xao_shadow_add_syms(Syms, Shadow) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Shadow;
        false ->
            S = al_car(Syms),
            case (S =:= nil orelse S =:= []) of
                true -> xao_shadow_add_syms(al_cdr(Syms), al_put(Shadow, '__xa_nil_sym', true));
                false -> case is_atom(S) of
                    true -> xao_shadow_add_syms(al_cdr(Syms), al_put(Shadow, S, true));
                    false -> xao_shadow_add_syms(al_cdr(Syms), Shadow)
                end
            end
    end.

%% Remove shadowed or setq-mutated symbols from the known integer/list type environment.
% -spec xao_intvars_del_syms(list(any()), xao_sym_any_map()) -> xao_sym_any_map().
xao_intvars_del_syms(Syms, Iv) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Iv;
        false ->
            S = al_car(Syms),
            case is_atom(S) of
                true -> xao_intvars_del_syms(al_cdr(Syms), maps:remove(S, Iv));
                false -> xao_intvars_del_syms(al_cdr(Syms), Iv)
            end
    end.

%% Remove parameter names from the known integer/list type environment on inner binder entry.
% -spec xao_intvars_del_params(list(any()), xao_sym_any_map()) -> xao_sym_any_map().
xao_intvars_del_params(Params, Iv) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Iv;
        false ->
            Ps = xao_param_sym(al_car(Params)),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> xao_intvars_del_params(al_cdr(Params), Iv);
                false -> xao_intvars_del_params(al_cdr(Params), maps:remove(Ps, Iv))
            end
    end.

%% Collect variable symbols bound by a match/recv-match pattern, skipping wildcards and literals. A bare
%% top-level `else` clause head is the catch-all and binds nothing; an `else` nested in a pattern is a variable.
xao_collect_match_pat_vars(Pat, Acc) ->
    case (Pat =:= 'else') of
        true -> Acc;
        false -> xao_collect_match_subpat_vars(Pat, Acc)
    end.

%% Collect variable symbols bound by a (sub-)pattern, where every symbol except `_`, `nil` and `t` binds.
xao_collect_match_subpat_vars(Pat, Acc) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse
        (Pat =:= true) orelse
        is_number(Pat) orelse
        is_list(Pat)) of
        true -> Acc;
        false -> case is_atom(Pat) of
            true -> case (Pat =:= '_') of
                true -> Acc;
                false -> al_cons(Pat, Acc)
            end;
            false -> case (is_list(Pat) andalso Pat =/= []) of
                true -> case (is_atom(al_car(Pat)) andalso ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit'))) of
                    true -> Acc;
                    false -> xao_collect_match_pat_vars_list(al_cdr(Pat), Acc)
                end;
                false -> Acc
            end
        end
    end.

%% Collect bound pattern variables across a proper or dotted list of sub-patterns.
xao_collect_match_pat_vars_list(Pats, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false -> case (is_list(Pats) andalso Pats =/= []) of
            true -> xao_collect_match_pat_vars_list(al_cdr(Pats), xao_collect_match_subpat_vars(al_car(Pats), Acc));
            false -> xao_collect_match_subpat_vars(Pats, Acc)
        end
    end.

%% Iteratively scan expressions (skipping quote) for variables mutated by setq so type facts are invalidated.
xao_collect_setq_vars_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xao_collect_setq_vars_loop(Rem, Acc);
                false ->
                    Hd = al_car(E),
                    case (not is_atom(Hd)) of
                        true -> xao_collect_setq_vars_loop(xao_push_vec_or_pair(E, Rem), Acc);
                        false -> case ((Hd =:= setq) andalso al_pairp(al_cdr(E)) andalso is_atom(al_car(al_cdr(E)))) of
                            true -> xao_collect_setq_vars_loop(
                                xao_push_vec_or_pair(al_cdr(al_cdr(E)), Rem),
                                al_cons(al_car(al_cdr(E)), Acc)
                            );
                            false -> xao_collect_setq_vars_loop(xao_push_vec_or_pair(al_cdr(E), Rem), Acc)
                        end
                    end
            end
    end.

%% Push elements of a list or dotted pair onto an iterative traversal stack.
xao_push_vec_or_pair(Xs, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xao_push_vec_or_pair(al_cdr(Xs), al_cons(al_car(Xs), Stk));
            false -> al_cons(Xs, Stk)
        end
    end.

%% Collect all variable symbols targeted by setq anywhere within a single expression.
xao_collect_setq_vars(Expr, Acc) ->
    xao_collect_setq_vars_loop([Expr], Acc).

%% Collect all variable symbols targeted by setq across a sequence of expressions.
xao_collect_setq_vars_list(Exprs, Acc) ->
    xao_collect_setq_vars_loop(xao_push_vec_or_pair(Exprs, nil), Acc).

%% Recognize built-in Alien type names to distinguish them from user-defined structs.
xao_builtin_type_name_p(S) ->
    ((S =:= "any") orelse
        (S =:= "val") orelse
        (S =:= "t") orelse
        (S =:= "nil") orelse
        (S =:= "i64") orelse
        (S =:= "int") orelse
        (S =:= "fixnum") orelse
        (S =:= "f64") orelse
        (S =:= "float") orelse
        (S =:= "bool") orelse
        (S =:= "boolean") orelse
        (S =:= "str") orelse
        (S =:= "string") orelse
        (S =:= "sym") orelse
        (S =:= "symbol") orelse
        (S =:= "slice") orelse
        (S =:= "f64-vec") orelse
        (S =:= "i64-vec") orelse
        (S =:= "f32-vec") orelse
        (S =:= "i32-vec") orelse
        (S =:= "u8-vec") orelse
        (S =:= "vec") orelse
        (S =:= "vector") orelse
        (S =:= "pvec") orelse
        (S =:= "map") orelse
        (S =:= "pid") orelse
        (S =:= "pair") orelse
        (S =:= "list") orelse
        (S =:= "fn") orelse
        (S =:= "function") orelse
        (S =:= "values") orelse
        (S =:= "struct")).

%% Recognize container base types eligible for the ! uniqueness prefix.
xao_type_fbip_base_p(S) ->
    ((S =:= "vec") orelse
        (S =:= "map") orelse
        (S =:= "i64-vec") orelse
        (S =:= "f64-vec") orelse
        (S =:= "f32-vec") orelse
        (S =:= "i32-vec") orelse
        (S =:= "u8-vec")).

%% Recognize built-in parameterized type constructors (vec, !vec, list, pvec, map, !map, pair, values, fn, struct).
xao_builtin_type_ctor_p(S) ->
    ((S =:= "vec") orelse
        (S =:= "!vec") orelse
        (S =:= "list") orelse
        (S =:= "pvec") orelse
        (S =:= "map") orelse
        (S =:= "!map") orelse
        (S =:= "pair") orelse
        (S =:= "values") orelse
        (S =:= "fn") orelse
        (S =:= "struct")).

%% Push type arguments onto an explicit validation worklist tagged with inner-argument context.
% -spec xao_push_targs_tag(list(A), B, list({A, B})) -> list({A, B}).
xao_push_targs_tag(Xs, Tag, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xao_push_targs_tag(al_cdr(Xs), Tag, al_cons(al_cons(al_car(Xs), Tag), Stk))
    end.

%% Explicit-stack validator checking syntactic well-formedness and arity of surface type expressions.
xao_type_expr_loop(Stk, Tpset, AllowUser) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Item = al_car(Stk),
            Expr = al_car(Item),
            Intarg = al_cdr(Item),
            Rem = al_cdr(Stk),
            case (is_atom(Expr) andalso (not (Expr =:= nil orelse Expr =:= []))) of
                true -> S = string:lowercase(al_str(Expr)),
                case ((al_len(S) >= 1) andalso (al_at(S, 0) =:= 33)) of
                    true -> case ((Intarg =:= nil orelse Intarg =:= []) andalso
                        (al_len(S) > 1) andalso
                        al_truthy(xao_type_fbip_base_p(al_sub(S, 1, al_len(S))))) of
                        true -> xao_type_expr_loop(Rem, Tpset, AllowUser);
                        false -> nil
                    end;
                    false -> case al_truthy(xao_builtin_type_name_p(S)) of
                        true -> case ((S =:= "values") orelse (S =:= "struct") orelse (S =:= "t") orelse (S =:= "nil")) of
                            true -> nil;
                            false -> xao_type_expr_loop(Rem, Tpset, AllowUser)
                        end;
                        false -> case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(S, Tpset)) of
                            true -> xao_type_expr_loop(Rem, Tpset, AllowUser);
                            false -> case (al_truthy(AllowUser) andalso
                                (al_len(S) > 0) andalso
                                (not (S =:= "_")) andalso
                                (not (S =:= "data")) andalso
                                (not (S =:= "module")) andalso
                                (not (S =:= "import")) andalso
                                (not (S =:= "type"))) of
                                true -> xao_type_expr_loop(Rem, Tpset, AllowUser);
                                false -> nil
                            end
                        end
                    end
                end;
                false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                    al_truthy(xao_proper_list_p(Expr)) andalso
                    is_atom(al_car(Expr)) andalso
                    (not al_null(al_car(Expr)))) of
                    true -> Hd = al_car(Expr),
                    S_1 = string:lowercase(al_str(Hd)),
                    Args = al_cdr(Expr),
                    Argc = xao_proper_list_len(Args),
                    case (S_1 =:= "!vec") of
                        true -> case ((Intarg =:= nil orelse Intarg =:= []) andalso (Argc =:= 1)) of
                            true -> xao_type_expr_loop(xao_push_targs_tag(lists:reverse(Args), true, Rem), Tpset, AllowUser);
                            false -> nil
                        end;
                        false -> case (S_1 =:= "!map") of
                            true -> case ((Intarg =:= nil orelse Intarg =:= []) andalso (Argc =:= 2)) of
                                true -> xao_type_expr_loop(xao_push_targs_tag(lists:reverse(Args), true, Rem), Tpset, AllowUser);
                                false -> nil
                            end;
                            false -> case ((S_1 =:= "vec") orelse (S_1 =:= "list") orelse (S_1 =:= "pvec")) of
                                true -> case (Argc =:= 1) of
                                    true -> xao_type_expr_loop(xao_push_targs_tag(lists:reverse(Args), true, Rem), Tpset, AllowUser);
                                    false -> nil
                                end;
                                false -> case ((S_1 =:= "map") orelse (S_1 =:= "pair")) of
                                    true -> case (Argc =:= 2) of
                                        true -> xao_type_expr_loop(xao_push_targs_tag(lists:reverse(Args), true, Rem), Tpset, AllowUser);
                                        false -> nil
                                    end;
                                    false -> case (S_1 =:= "values") of
                                        true -> case (Argc >= 1) of
                                            true -> xao_type_expr_loop(xao_push_targs_tag(lists:reverse(Args), true, Rem), Tpset, AllowUser);
                                            false -> nil
                                        end;
                                        false -> case (S_1 =:= "struct") of
                                            true -> case ((Argc =:= 1) andalso is_atom(al_car(Args)) andalso (not al_null(al_car(Args)))) of
                                                true -> xao_type_expr_loop(Rem, Tpset, AllowUser);
                                                false -> nil
                                            end;
                                            false -> case (S_1 =:= "fn") of
                                                true -> case ((Argc =:= 2) andalso al_truthy(xao_proper_list_p(al_car(Args)))) of
                                                    true ->
                                                        xao_type_expr_loop(
                                                            xao_push_targs_tag(
                                                                lists:reverse(al_car(Args)),
                                                                true,
                                                                al_cons(al_cons(al_car(al_cdr(Args)), true), Rem)
                                                            ),
                                                            Tpset,
                                                            AllowUser
                                                        );
                                                    false -> nil
                                                end;
                                                false -> case (al_truthy(AllowUser) andalso
                                                    (Argc >= 1) andalso
                                                    (al_len(S_1) > 0) andalso
                                                    (not (al_at(S_1, 0) =:= 33)) andalso
                                                    (not al_truthy(xao_builtin_type_name_p(S_1))) andalso
                                                    (not (S_1 =:= "_")) andalso
                                                    (not (S_1 =:= "data")) andalso
                                                    (not (S_1 =:= "module")) andalso
                                                    (not (S_1 =:= "import")) andalso
                                                    (not (S_1 =:= "type")) andalso
                                                    (not al_truthy(xao_ret_pred_head_p(Expr))) andalso
                                                    (not al_truthy(xao_pure_op_p(Hd))) andalso
                                                    (not al_truthy(xao_special_opaque_head_p(Hd))) andalso
                                                    (not al_truthy(xao_defun_head_p(Hd))) andalso
                                                    (not (Hd =:= 'if')) andalso
                                                    (not al_truthy(xao_ret_mentions_result_p(Expr)))) of
                                                    true -> xao_type_expr_loop(xao_push_targs_tag(lists:reverse(Args), true, Rem), Tpset, AllowUser);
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

%% Check whether an expression is a well-formed built-in/parameterized type within type-parameter scope `tpset`.
xao_type_expr_p_with(Expr, Tpset, AllowUser) ->
    xao_type_expr_loop([[Expr]], Tpset, AllowUser).

%% Explicit-stack walk checking whether an expression contains an unquoted reference to `result`.
xao_ret_mentions_result_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_atom(Expr) andalso (not (Expr =:= nil orelse Expr =:= []))) of
                true -> case (string:lowercase(al_str(Expr)) =:= "result") of
                    true -> true;
                    false -> xao_ret_mentions_result_loop(Rem)
                end;
                false -> case (is_list(Expr) andalso Expr =/= []) of
                    true -> Hd = al_car(Expr),
                    case (is_atom(Hd) andalso
                        (not (Hd =:= nil orelse Hd =:= [])) andalso
                        al_truthy(begin
                            Hs = string:lowercase(al_str(Hd)),
                            ((Hs =:= "quote") orelse (Hs =:= "__xa_vec_lit") orelse (Hs =:= "%f64"))
                        end)) of
                        true -> xao_ret_mentions_result_loop(Rem);
                        false -> xao_ret_mentions_result_loop([al_car(Expr) | al_cons(al_cdr(Expr), Rem)])
                    end;
                    false -> xao_ret_mentions_result_loop(Rem)
                end
            end
    end.

%% Return true when a return-annotation subform mentions `result` unquoted (indicating a refinement predicate).
xao_ret_mentions_result_p(Expr) ->
    xao_ret_mentions_result_loop([Expr]).

%% Recognize known refinement predicate heads to distinguish refinements from nested parameterized types.
xao_ret_pred_head_p(P0) ->
    case (is_list(P0) andalso P0 =/= []) of
        true ->
            case is_atom(al_car(P0)) of
                true ->
                    case (not al_null(al_car(P0))) of
                        true ->
                            begin
                                S = string:lowercase(al_str(al_car(P0))),
                                ((S =:= "=") orelse
                                    (S =:= "<") orelse
                                    (S =:= ">") orelse
                                    (S =:= "<=") orelse
                                    (S =:= ">=") orelse
                                    (S =:= "fx=") orelse
                                    (S =:= "fx<") orelse
                                    (S =:= "fx>") orelse
                                    (S =:= "fx<=") orelse
                                    (S =:= "fx>=") orelse
                                    (S =:= "f64=") orelse
                                    (S =:= "f64<") orelse
                                    (S =:= "f64>") orelse
                                    (S =:= "and") orelse
                                    (S =:= "or") orelse
                                    (S =:= "not") orelse
                                    (S =:= "eq") orelse
                                    (S =:= "equal") orelse
                                    (S =:= "null") orelse
                                    (S =:= "pairp") orelse
                                    (S =:= "vecp") orelse
                                    (S =:= "pvecp") orelse
                                    (S =:= "mapp") orelse
                                    (S =:= "numberp") orelse
                                    (S =:= "stringp") orelse
                                    (S =:= "symbolp") orelse
                                    (S =:= "->>"))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Extract the type name symbol from a plain or generic struct/data header.
xao_type_hdr_name(Hdr) ->
    case is_atom(Hdr) of
        true -> Hdr;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso is_atom(al_car(Hdr))) of
            true -> al_car(Hdr);
            false -> nil
        end
    end.

%% Extract the list of generic type parameters from a parameterized struct/data header.
xao_type_hdr_tparams(Hdr) ->
    case ((is_list(Hdr) andalso Hdr =/= []) andalso al_truthy(xao_proper_list_p(al_cdr(Hdr)))) of
        true -> al_cdr(Hdr);
        false -> nil
    end.

%% Split a return spec into (base-type . pred-or-nil), respecting parameterized containers and in-scope type params.
xao_split_ret_refinement_with(Rawret, Tpset) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso
        al_truthy(xao_list_len_eq(Rawret, 2)) andalso
        al_pairp(al_car(al_cdr(Rawret)))) of
        true ->
            T0 = al_car(Rawret),
            P0 = al_car(al_cdr(Rawret)),
            case (is_atom(T0) andalso (not (T0 =:= nil orelse T0 =:= []))) of
                true -> Ts = string:lowercase(al_str(T0)),
                case ((Ts =:= "values") orelse (Ts =:= "fn") orelse (Ts =:= "struct")) of
                    true -> [Rawret];
                    false -> case ((Ts =:= "list") orelse (Ts =:= "vec") orelse (Ts =:= "pvec") orelse (Ts =:= "!vec")) of
                        true -> case (al_truthy(xao_ret_mentions_result_p(P0)) orelse al_truthy(xao_ret_pred_head_p(P0))) of
                            true -> al_cons(T0, P0);
                            false -> [Rawret]
                        end;
                        false -> case (al_truthy(xao_sym_bang_p(T0)) orelse
                            al_truthy(xao_builtin_type_name_p(Ts)) orelse
                            ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(Ts, Tpset))) of
                            true -> al_cons(T0, P0);
                            false -> case (al_truthy(xao_ret_mentions_result_p(P0)) orelse al_truthy(xao_ret_pred_head_p(P0))) of
                                true -> al_cons(T0, P0);
                                false -> case al_truthy(xao_type_expr_loop([al_cons(P0, true)], Tpset, true)) of
                                    true -> [Rawret];
                                    false -> al_cons(T0, P0)
                                end
                            end
                        end
                    end
                end;
                false -> al_cons(T0, P0)
            end;
        false -> [Rawret]
    end.

%% Strip a refinement predicate from a return-type spec within type-parameter scope `tpset`.
xao_split_ret_base_type_with(Rawret, Tpset) ->
    al_car(xao_split_ret_refinement_with(Rawret, Tpset)).

%% Strip a refinement predicate from a return-type spec to obtain its underlying base type.
xao_split_ret_base_type(Rawret) ->
    al_car(xao_split_ret_refinement_with(Rawret, nil)).

%% Detect user-defined struct (or unresolved type-param) return types whose i64 params may carry BigInts.
xao_user_struct_ret_p_with(RetTy, Tpset) ->
    Base = xao_split_ret_base_type_with(RetTy, Tpset),
    case (Base =:= nil orelse Base =:= []) of
        true -> nil;
        false -> case al_truthy(xao_sym_bang_p(Base)) of
            true -> nil;
            false -> case is_atom(Base) of
                true -> (not al_truthy(xao_builtin_type_name_p(string:lowercase(al_str(Base)))));
                false -> case ((is_list(Base) andalso Base =/= []) andalso is_atom(al_car(Base))) of
                    true -> Hs = string:lowercase(al_str(al_car(Base))),
                    ((Hs =:= "struct") orelse (not al_truthy(xao_builtin_type_ctor_p(Hs))));
                    false -> nil
                end
            end
        end
    end.

%% Detect user-defined struct return types without enclosing function type parameters.
xao_user_struct_ret_p(RetTy) ->
    xao_user_struct_ret_p_with(RetTy, nil).

%% True when a def header prefix carries an (ensures ...) contract.
% -spec xao_prefix_has_ensures_p(any()) -> boolean().
xao_prefix_has_ensures_p(Prefix) ->
    case (not (is_list(Prefix) andalso Prefix =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Prefix)) andalso
            is_atom(al_car(al_car(Prefix))) andalso
            (string:lowercase(al_str(al_car(al_car(Prefix)))) =:= "ensures")) of
            true -> true;
            false -> xao_prefix_has_ensures_p(al_cdr(Prefix))
        end
    end.

%% Declared return class enabling the root exception: a plain i64/int/fixnum, str/string, f64/float or sym/symbol
%% return type on a non-generic def with a single body form and no ensures clause; nil otherwise.
xao_def_root_class(Fhdr, Prefix, Body) ->
    Rt = xao_prefix_ret_type(Prefix),
    case ((Rt =:= nil orelse Rt =:= []) orelse
        (not is_atom(Rt)) orelse
        (is_list(Fhdr) andalso Fhdr =/= []) orelse
        (not al_truthy(xao_list_len_eq(Body, 1))) orelse
        al_truthy(xao_prefix_has_ensures_p(Prefix))) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(Rt)),
            case ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum")) of
                true -> i64;
                false -> case ((S =:= "str") orelse (S =:= "string")) of
                    true -> str;
                    false -> case ((S =:= "f64") orelse (S =:= "float")) of
                        true -> f64;
                        false -> case ((S =:= "sym") orelse (S =:= "symbol")) of
                            true -> sym;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Optimize a single-form def body as the return-position root with declared class root-k; same result shape as
%% xao-opt-expr-list.
xao_opt_root_body(E, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, RootK) ->
    {values, Oe, _Steps, Ok, Chg, Pcert} = xao_optimize_expr_rec_k(E, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, RootK),
    {values, [Oe], Ok, Chg, [Pcert]}.

%% Extract the declared return type after '->' from a parsed def/defun header prefix.
xao_prefix_ret_type(Prefix) ->
    case ((is_list(Prefix) andalso Prefix =/= []) andalso
        is_atom(al_car(Prefix)) andalso
        (string:lowercase(al_str(al_car(Prefix))) =:= "->") andalso
        al_pairp(al_cdr(Prefix))) of
        true -> al_car(al_cdr(Prefix));
        false -> nil
    end.

%% Extend lexical shadow and known integer-type maps from a defun's parameter list.
xao_split_param_info(Params, Shadow, Iv, AllowBig) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> {values, Shadow, Iv};
        false ->
            P = al_car(Params),
            Ps = xao_param_sym(P),
            Pt = xao_param_type(P),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> xao_split_param_info(al_cdr(Params), Shadow, Iv, AllowBig);
                false ->
                    Sh1 = al_put(Shadow, Ps, true),
                    Iv1 = case al_truthy(xao_int_type_p(Pt)) of
                        true ->
                            al_put(Iv, Ps, case al_truthy(AllowBig) of
    true -> int;
    false -> fix
end);
                        false -> maps:remove(Ps, Iv)
                    end,
                    xao_split_param_info(al_cdr(Params), Sh1, Iv1, AllowBig)
            end
    end.

%% Return true if a form head introduces a top-level function definition (defun, defun-local, def, def-).
xao_defun_head_p(Sym) ->
    ((Sym =:= defun) orelse (Sym =:= 'defun-local') orelse (Sym =:= def) orelse (Sym =:= 'def-')).

%% Separate leading (requires ...), (ensures ...), and (decreases ...) clauses from a function body.
xao_split_contracts_loop(Rem, Prefix) ->
    case ((is_list(Rem) andalso Rem =/= []) andalso
        al_pairp(al_cdr(Rem)) andalso
        al_pairp(al_car(Rem)) andalso
        is_atom(al_car(al_car(Rem)))) of
        true ->
            Hn = string:lowercase(al_str(al_car(al_car(Rem)))),
            case ((Hn =:= "requires") orelse (Hn =:= "ensures") orelse (Hn =:= "decreases")) of
                true -> xao_split_contracts_loop(al_cdr(Rem), al_cons(al_car(Rem), Prefix));
                false -> {values, lists:reverse(Prefix), Rem}
            end;
        false -> {values, lists:reverse(Prefix), Rem}
    end.

%% Check whether a lowercased capability name after '!' is a valid Alien effect capability.
xao_cap_name_valid_p(Low) ->
    ((Low =:= "io") orelse
        (Low =:= "fs-ro") orelse
        (Low =:= "fs-rw") orelse
        (Low =:= "fs") orelse
        (Low =:= "net") orelse
        (Low =:= "exec") orelse
        (Low =:= "actors") orelse
        (Low =:= "jit") orelse
        (Low =:= "try") orelse
        (Low =:= "dyn")).

%% Validate a single capability symbol such as !io, !fs-ro, or !dyn.
% -spec xao_valid_cap_sym_p(any()) -> boolean().
xao_valid_cap_sym_p(Sym) ->
    case al_truthy(xao_sym_bang_p(Sym)) of
        true ->
            begin
                Raw = al_str(Sym),
                Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                xao_cap_name_valid_p(Low)
            end;
        false -> nil
    end.

%% Validate that every element in a parenthesized capability list is a valid capability symbol.
% -spec xao_valid_cap_list_p(any()) -> boolean().
xao_valid_cap_list_p(Xs) ->
    xao_proper_list_all_p(Xs, fun xao_valid_cap_sym_p/1).

%% Recognize a valid single capability symbol or list of capability symbols in a def header.
xao_valid_cap_spec_p(C0) ->
    case xao_valid_cap_sym_p(C0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(C0) andalso C0 =/= []) of true -> xao_valid_cap_list_p(C0); false -> nil end
    end.

%% Capability slot exactly as the compiler's xa-defun-split-cap reads it: any `!` symbol or a list headed by one
%% (invalid names are its error to report, never body expressions to optimize).
% -spec xao_cap_slot_p(any()) -> boolean().
xao_cap_slot_p(C0) ->
    case xao_sym_bang_p(C0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(C0) andalso C0 =/= []) of true -> xao_sym_bang_p(al_car(C0)); false -> nil end
    end.

%% Split optional return type, capability spec, and contract clauses from a defun's executable body, mirroring the
%% compiler's xa-split-defun-sig + xa-split-defun-contracts.
xao_split_def_parts(Rest) ->
    HasRet = ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (string:lowercase(al_str(al_car(Rest))) =:= "->") andalso
        al_pairp(al_cdr(Rest)) andalso
        al_pairp(al_cdr(al_cdr(Rest)))),
    Pre0 = case al_truthy(HasRet) of
        true -> [al_car(al_cdr(Rest)), al_car(Rest)];
        false -> nil
    end,
    Rem0 = case al_truthy(HasRet) of
        true -> al_cdr(al_cdr(Rest));
        false -> Rest
    end,
    HasCap = case (is_list(Rem0) andalso Rem0 =/= []) of
        true ->
            case al_pairp(al_cdr(Rem0)) of true -> xao_cap_slot_p(al_car(Rem0)); false -> nil end;
        false -> nil
    end,
    Pre1 = case al_truthy(HasCap) of
        true -> al_cons(al_car(Rem0), Pre0);
        false -> Pre0
    end,
    Rem1 = case al_truthy(HasCap) of
        true -> al_cdr(Rem0);
        false -> Rem0
    end,
    xao_split_contracts_loop(Rem1, Pre1).

%% Def-tail item some compiler pass may read as header syntax: `->`, a capability slot, or a contract form. The module
%% rewriter (xa-mod-rw-contracts-body) peels a leading contract even when no body form follows it.
% -spec xao_hdr_like_p(any()) -> boolean().
xao_hdr_like_p(X) ->
    case (is_atom(X) andalso (al_str(X) =:= "->")) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xao_cap_slot_p(X) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (is_list(X) andalso X =/= []) of
                        true ->
                            case is_atom(al_car(X)) of
                                true ->
                                    begin
                                        Hn = string:lowercase(al_str(al_car(X))),
                                        ((Hn =:= "requires") orelse (Hn =:= "ensures") orelse (Hn =:= "decreases"))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Keep a rewritten def tail parsing as before: a first body form newly turned into header-like syntax gets the original
%% first form back, and if the compiler's header split still differs the whole original body is kept.
xao_def_body_keep_header(Prefix, Body, Obody) ->
    N0 = xao_proper_list_len(Prefix),
    Ob1 = case ((is_list(Obody) andalso Obody =/= []) andalso
        al_truthy(xao_hdr_like_p(al_car(Obody))) andalso
        (not al_truthy(xao_hdr_like_p(al_car(Body))))) of
        true -> al_cons(al_car(Body), al_cdr(Obody));
        false -> Obody
    end,
    {values, P1, _B1} = xao_split_def_parts(xao_append_fast(Prefix, Ob1)),
    case (xao_proper_list_len(P1) =:= N0) of
        true -> Ob1;
        false ->
            Ob2 = al_cons(al_car(Body), al_cdr(Obody)),
            {values, P2, _B2} = xao_split_def_parts(xao_append_fast(Prefix, Ob2)),
            case (xao_proper_list_len(P2) =:= N0) of
                true -> Ob2;
                false -> Body
            end
    end.

%% Push let/par-let binding RHS expressions with their enclosing shadow map onto the purity worklist.
xao_push_bind_vals_sh(Binds, Sh, Stk) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> Stk;
        false ->
            B = al_car(Binds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xao_push_bind_vals_sh(al_cdr(Binds), Sh, al_cons(al_cons(al_car(al_cdr(B)), Sh), Stk));
                false -> xao_push_bind_vals_sh(al_cdr(Binds), Sh, Stk)
            end
    end.

%% Add all variable names bound by a let/par-let binding list to the shadow map.
xao_extend_bind_shadow(Binds, Sh) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> Sh;
        false ->
            Vs = xao_bind_var_sym(al_car(Binds)),
            case (Vs =:= nil orelse Vs =:= []) of
                true -> xao_extend_bind_shadow(al_cdr(Binds), Sh);
                false -> xao_extend_bind_shadow(al_cdr(Binds), al_put(Sh, Vs, true))
            end
    end.

%% Push let* binding RHSes and body onto the purity worklist while incrementally updating shadowing.
xao_push_letstar_sh(Binds, Sh, Body, Stk) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> xao_push_exprs_sh(Body, Sh, Stk);
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            Stk1 = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_cons(al_cons(al_car(al_cdr(B)), Sh), Stk);
                false -> Stk
            end,
            Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                true -> Sh;
                false -> al_put(Sh, Vs, true)
            end,
            xao_push_letstar_sh(al_cdr(Binds), Sh1, Body, Stk1)
    end.

%% Push a list of expressions paired with a shared shadow map onto the purity worklist.
% -spec xao_push_exprs_sh(list(A), B, list({A, B})) -> list({A, B}).
xao_push_exprs_sh(Exprs, Sh, Stk) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> Stk;
        false -> xao_push_exprs_sh(al_cdr(Exprs), Sh, al_cons(al_cons(al_car(Exprs), Sh), Stk))
    end.

%% Push all subexpressions of cond clauses onto the purity worklist.
xao_push_cond_clauses_sh(Clauses, Sh, Stk) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl))) of
                true -> xao_push_cond_clauses_sh(al_cdr(Clauses), Sh, xao_push_exprs_sh(Cl, Sh, Stk));
                false -> xao_push_cond_clauses_sh(al_cdr(Clauses), Sh, Stk)
            end
    end.

%% Push case branch body expressions (skipping literal match keys) onto the purity worklist.
xao_push_case_clauses_sh(Clauses, Sh, Stk) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true -> xao_push_case_clauses_sh(al_cdr(Clauses), Sh, xao_push_exprs_sh(al_cdr(Cl), Sh, Stk));
                false -> xao_push_case_clauses_sh(al_cdr(Clauses), Sh, Stk)
            end
    end.

%% Return true if an expression is a non-zero integer literal (making / and mod safe from division by zero).
xao_nonzero_int_lit_p(X) ->
    (is_number(X) andalso (not is_float(X)) andalso (not (X == 0))).

%% Verify that a let/let* binding list consists solely of well-formed 2-element (var rhs) entries.
xao_valid_let_binds_p(Binds) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> true;
        false -> case (not (is_list(Binds) andalso Binds =/= [])) of
            true -> nil;
            false -> B = al_car(Binds),
            case ((is_list(B) andalso B =/= []) andalso
                al_truthy(xao_list_len_eq(B, 2)) andalso
                (not al_null(xao_bind_var_sym(B)))) of
                true -> xao_valid_let_binds_p(al_cdr(Binds));
                false -> nil
            end
        end
    end.

%% Verify that every cond clause is a non-empty proper list.
xao_valid_cond_clauses_p(Clauses) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> true;
        false -> case (not (is_list(Clauses) andalso Clauses =/= [])) of
            true -> nil;
            false -> Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl))) of
                true -> xao_valid_cond_clauses_p(al_cdr(Clauses));
                false -> nil
            end
        end
    end.

%% Verify that every case clause is a proper list with at least a key and body expression.
xao_valid_case_clauses_p(Clauses) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> true;
        false -> case (not (is_list(Clauses) andalso Clauses =/= [])) of
            true -> nil;
            false -> Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true -> xao_valid_case_clauses_p(al_cdr(Clauses));
                false -> nil
            end
        end
    end.

%% Split a match/recv-match clause into pattern, optional :when guard, and body expressions.
xao_split_match_clause(Cl) ->
    Pat = al_car(Cl),
    Crest = al_cdr(Cl),
    case ((is_list(Crest) andalso Crest =/= []) andalso
        is_atom(al_car(Crest)) andalso
        (string:lowercase(al_str(al_car(Crest))) =:= ":when") andalso
        al_pairp(al_cdr(Crest)) andalso
        al_pairp(al_cdr(al_cdr(Crest)))) of
        true -> {values, Pat, true, al_car(al_cdr(Crest)), al_cdr(al_cdr(Crest)), al_car(Crest)};
        false -> {values, Pat, nil, nil, Crest, nil}
    end.

%% Verify that every match clause is well-formed, including any :when guard and body.
xao_valid_match_clauses_p(Clauses) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> true;
        false -> case (not (is_list(Clauses) andalso Clauses =/= [])) of
            true -> nil;
            false -> Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true ->
                    Crest = al_cdr(Cl),
                    case ((is_list(Crest) andalso Crest =/= []) andalso
                        is_atom(al_car(Crest)) andalso
                        (string:lowercase(al_str(al_car(Crest))) =:= ":when")) of
                        true ->
                            case (al_pairp(al_cdr(Crest)) andalso al_pairp(al_cdr(al_cdr(Crest)))) of
                                true -> xao_valid_match_clauses_p(al_cdr(Clauses));
                                false -> nil
                            end;
                        false -> xao_valid_match_clauses_p(al_cdr(Clauses))
                    end;
                false -> nil
            end
        end
    end.

%% Push match guards and bodies onto the purity worklist with pattern-bound variables shadowed.
xao_push_match_clauses_sh(Clauses, Sh, Stk) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Clauses),
            {values, Pat, HasG, Guard, Body, _Wkw} = xao_split_match_clause(Cl),
            Pvars = xao_collect_match_pat_vars(Pat, nil),
            Csh = xao_shadow_add_syms(Pvars, Sh),
            Stk1 = xao_push_exprs_sh(Body, Csh, Stk),
            Stk2 = case al_truthy(HasG) of
                true -> al_cons(al_cons(Guard, Csh), Stk1);
                false -> Stk1
            end,
            xao_push_match_clauses_sh(al_cdr(Clauses), Sh, Stk2)
    end.

%% Iterative shadow- and impurity-aware classifier certifying expressions are non-effectful (totality is checked separately by xao-total-expr-p).
xao_pure_expr_loop(Stk, ImpureFns) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Item = al_car(Stk),
            Expr = al_car(Item),
            Sh = al_cdr(Item),
            Rem = al_cdr(Stk),
            case (not (is_list(Expr) andalso Expr =/= [])) of
                true -> xao_pure_expr_loop(Rem, ImpureFns);
                false ->
                    Hd = al_car(Expr),
                    case (not is_atom(Hd)) of
                        true -> nil;
                        false -> case ((Hd =:= quote) orelse (Hd =:= lambda)) of
                            true -> xao_pure_expr_loop(Rem, ImpureFns);
                            false -> case ((Hd =:= 'recv-match') orelse
                                (Hd =:= module) orelse
                                (Hd =:= import) orelse
                                (Hd =:= future) orelse
                                (Hd =:= '->>')) of
                                true -> nil;
                                false -> case (((Hd =:= 'let') orelse (Hd =:= 'par-let')) andalso al_pairp(al_cdr(Expr))) of
                                    true -> Binds = al_car(al_cdr(Expr)),
                                    Body = al_cdr(al_cdr(Expr)),
                                    case (al_truthy(xao_proper_list_p(Binds)) andalso
                                        al_truthy(xao_proper_list_p(Body)) andalso
                                        al_truthy(xao_valid_let_binds_p(Binds))) of
                                        true ->
                                            Bsh = xao_extend_bind_shadow(Binds, Sh),
                                            Stk1 = xao_push_exprs_sh(Body, Bsh, Rem),
                                            Stk2 = xao_push_bind_vals_sh(Binds, Sh, Stk1),
                                            xao_pure_expr_loop(Stk2, ImpureFns);
                                        false -> nil
                                    end;
                                    false -> case ((Hd =:= 'let*') andalso al_pairp(al_cdr(Expr))) of
                                        true -> Binds_1 = al_car(al_cdr(Expr)),
                                        Body_1 = al_cdr(al_cdr(Expr)),
                                        case (al_truthy(xao_proper_list_p(Binds_1)) andalso
                                            al_truthy(xao_proper_list_p(Body_1)) andalso
                                            al_truthy(xao_valid_let_binds_p(Binds_1))) of
                                            true -> xao_pure_expr_loop(xao_push_letstar_sh(Binds_1, Sh, Body_1, Rem), ImpureFns);
                                            false -> nil
                                        end;
                                        false -> case (((Hd =:= 'mv-let') orelse (Hd =:= bind)) andalso
                                            al_pairp(al_cdr(Expr)) andalso
                                            al_pairp(al_cdr(al_cdr(Expr)))) of
                                            true -> Vars = al_car(al_cdr(Expr)),
                                            Rhs = al_nth(2, Expr),
                                            Body_2 = al_cdr(al_cdr(al_cdr(Expr))),
                                            case (al_truthy(xao_proper_list_p(Vars)) andalso al_truthy(xao_proper_list_p(Body_2))) of
                                                true ->
                                                    Bsh_1 = xao_shadow_add_params(Vars, Sh),
                                                    Stk1_1 = xao_push_exprs_sh(Body_2, Bsh_1, Rem),
                                                    xao_pure_expr_loop(al_cons(al_cons(Rhs, Sh), Stk1_1), ImpureFns);
                                                false -> nil
                                            end;
                                            false -> case (Hd =:= 'cond') of
                                                true -> case (al_truthy(xao_proper_list_p(al_cdr(Expr))) andalso
                                                    al_truthy(xao_valid_cond_clauses_p(al_cdr(Expr)))) of
                                                    true -> xao_pure_expr_loop(xao_push_cond_clauses_sh(al_cdr(Expr), Sh, Rem), ImpureFns);
                                                    false -> nil
                                                end;
                                                false -> case ((Hd =:= 'case') andalso al_pairp(al_cdr(Expr))) of
                                                    true -> case (al_truthy(xao_proper_list_p(al_cdr(al_cdr(Expr)))) andalso
                                                        al_truthy(xao_valid_case_clauses_p(al_cdr(al_cdr(Expr))))) of
                                                        true ->
                                                            Scrut = al_car(al_cdr(Expr)),
                                                            Stk1_2 = xao_push_case_clauses_sh(al_cdr(al_cdr(Expr)), Sh, Rem),
                                                            xao_pure_expr_loop(al_cons(al_cons(Scrut, Sh), Stk1_2), ImpureFns);
                                                        false -> nil
                                                    end;
                                                    false -> case ((Hd =:= match) andalso al_pairp(al_cdr(Expr))) of
                                                        true -> case (al_truthy(xao_proper_list_p(al_cdr(al_cdr(Expr)))) andalso
                                                            al_truthy(xao_valid_match_clauses_p(al_cdr(al_cdr(Expr))))) of
                                                            true ->
                                                                Scrut_1 = al_car(al_cdr(Expr)),
                                                                Stk1_3 = xao_push_match_clauses_sh(al_cdr(al_cdr(Expr)), Sh, Rem),
                                                                xao_pure_expr_loop(al_cons(al_cons(Scrut_1, Sh), Stk1_3), ImpureFns);
                                                            false -> nil
                                                        end;
                                                        false -> case ((Hd =:= 'if') orelse
                                                            (Hd =:= 'and') orelse
                                                            (Hd =:= 'or') orelse
                                                            (Hd =:= progn) orelse
                                                            (Hd =:= 'with-arena')) of
                                                            true -> case al_truthy(xao_proper_list_p(al_cdr(Expr))) of
                                                                true -> xao_pure_expr_loop(xao_push_exprs_sh(al_cdr(Expr), Sh, Rem), ImpureFns);
                                                                false -> nil
                                                            end;
                                                            false -> case (maps:is_key(Hd, Sh) orelse
                                                                ((not (ImpureFns =:= nil orelse ImpureFns =:= [])) andalso maps:is_key(Hd, ImpureFns))) of
                                                                true -> nil;
                                                                false -> case (((Hd =:= '/') orelse (Hd =:= mod)) andalso
                                                                    al_truthy(xao_list_len_eq(al_cdr(Expr), 2)) andalso
                                                                    al_truthy(xao_nonzero_int_lit_p(al_nth(2, Expr)))) of
                                                                    true -> xao_pure_expr_loop(xao_push_exprs_sh(al_cdr(Expr), Sh, Rem), ImpureFns);
                                                                    false -> case al_truthy(xao_pure_op_p(Hd)) of
                                                                        true -> case al_truthy(xao_proper_list_p(al_cdr(Expr))) of
                                                                            true -> xao_pure_expr_loop(xao_push_exprs_sh(al_cdr(Expr), Sh, Rem), ImpureFns);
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
                        end
                    end
            end
    end.

%% Check expression purity under a given lexical shadow map and interprocedural impure-function set.
xao_pure_expr_sh_p(Expr, Sh, ImpureFns) ->
    xao_pure_expr_loop([al_cons(Expr, Sh)], ImpureFns).

%% Check expression purity with an empty shadow map and a given interprocedural impure-function set.
xao_pure_expr_with_p(Expr, ImpureFns) ->
    xao_pure_expr_loop([al_cons(Expr, #{})], ImpureFns).

%% Check expression purity using only built-in pure operators and empty shadowing.
xao_pure_expr_p(Expr) ->
    xao_pure_expr_loop([al_cons(Expr, #{})], nil).

%% Inter-procedural impurity fixpoint across top-level def/defun forms in a program
% -spec xao_scan_defuns_impure_pass_mod(list(any()), any(), xao_sym_set(), boolean()) -> {boolean(), xao_sym_set()}.
xao_scan_defuns_impure_pass_mod(Forms, ModPfx, Imp, Chg) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Chg, Imp);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                (xao_proper_list_len(F) >= 2) andalso
                is_atom(al_car(al_cdr(F)))) of
                true -> Mpfx = string:lowercase(al_str(al_car(al_cdr(F)))),
                Sub = xao_scan_defuns_impure_pass_mod(al_cdr(al_cdr(F)), Mpfx, Imp, Chg),
                xao_scan_defuns_impure_pass_mod(
                    al_cdr(Forms),
                    ModPfx,
                    al_cdr(Sub),
                    case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_car(Sub) end
                );
                false -> case ((is_list(F) andalso F =/= []) andalso
                    al_truthy(xao_defun_head_p(al_car(F))) andalso
                    (xao_proper_list_len(F) >= 4) andalso
                    al_truthy(xao_fn_hdr_valid_p(al_car(al_cdr(F))))) of
                    true -> Fname = xao_fn_hdr_name(al_car(al_cdr(F))),
                    Qsym = case (ModPfx =:= nil orelse ModPfx =:= []) of
                        true -> Fname;
                        false -> al_sym((ModPfx ++ "/" ++ string:lowercase(al_str(Fname))))
                    end,
                    Params = al_nth(2, F),
                    case (maps:is_key(Fname, Imp) andalso maps:is_key(Qsym, Imp)) of
                        true -> xao_scan_defuns_impure_pass_mod(al_cdr(Forms), ModPfx, Imp, Chg);
                        false ->
                            {values, _Pre, Body} = xao_split_def_parts(al_cdr(al_cdr(al_cdr(F)))),
                            Sh = case al_truthy(xao_proper_list_p(Params)) of
                                true -> xao_shadow_add_params(Params, #{});
                                false -> #{}
                            end,
                            case al_truthy(xao_pure_expr_loop(xao_push_exprs_sh(Body, Sh, nil), Imp)) of
                                true -> xao_scan_defuns_impure_pass_mod(al_cdr(Forms), ModPfx, Imp, Chg);
                                false ->
                                    xao_scan_defuns_impure_pass_mod(
                                        al_cdr(Forms),
                                        ModPfx,
                                        al_put(al_put(Imp, Fname, true), Qsym, true),
                                        true
                                    )
                            end
                    end;
                    false -> xao_scan_defuns_impure_pass_mod(al_cdr(Forms), ModPfx, Imp, Chg)
                end
            end
    end.

%% Run one top-level pass marking functions with impure bodies in the interprocedural impurity map.
% -spec xao_scan_defuns_impure_pass(list(any()), xao_sym_set(), boolean()) -> {boolean(), xao_sym_set()}.
xao_scan_defuns_impure_pass(Forms, Imp, Chg) ->
    xao_scan_defuns_impure_pass_mod(Forms, nil, Imp, Chg).

%% Iterate the interprocedural impurity scan until fixed point or pass cap.
% -spec xao_find_impure_defuns_loop(list(any()), xao_sym_set(), integer()) -> xao_sym_set().
xao_find_impure_defuns_loop(Forms, Imp, Lim) ->
    case (Lim =< 0) of
        true -> Imp;
        false ->
            Res = xao_scan_defuns_impure_pass(Forms, Imp, nil),
            case al_null(al_car(Res)) of
                true -> al_cdr(Res);
                false -> xao_find_impure_defuns_loop(Forms, al_cdr(Res), al_wrap((Lim - 1)))
            end
    end.

%% Compute the set of top-level and module-qualified functions that may have side effects.
% -spec xao_find_impure_defuns(list(any())) -> xao_sym_set().
xao_find_impure_defuns(Forms) ->
    xao_find_impure_defuns_loop(Forms, #{}, 16).

%% Recursively compile each argument pattern of an operator application pattern.
xao_compile_pat_args(Args, Vars, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_compile_pat_args(al_cdr(Args), Vars, al_cons(xao_compile_pat(al_car(Args), Vars), Acc))
    end.

%% Compile an S-expression rewrite pattern into tagged pvar, plit, and papp nodes.
xao_compile_pat(Sexp, Vars) ->
    case (is_atom(Sexp) andalso al_truthy(member(Sexp, Vars))) of
        true -> al_cons(pvar, Sexp);
        false -> case (not (is_list(Sexp) andalso Sexp =/= [])) of
            true -> al_cons(plit, Sexp);
            false -> case (is_atom(al_car(Sexp)) andalso (al_car(Sexp) =:= quote)) of
                true -> al_cons(plit, Sexp);
                false -> case (is_atom(al_car(Sexp)) andalso al_truthy(xao_proper_list_p(Sexp))) of
                    true -> [papp, al_car(Sexp), xao_compile_pat_args(al_cdr(Sexp), Vars, nil)];
                    false -> al_cons(plit, Sexp)
                end
            end
        end
    end.

%% Collect pattern variables in left-to-right pre-order to detect reordering, duplication, or drops.
xao_pat_var_seq_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(P),
            case (Tag =:= pvar) of
                true -> xao_pat_var_seq_loop(Rem, al_cons(al_cdr(P), Acc));
                false -> case (Tag =:= papp) of
                    true -> xao_pat_var_seq_loop(xao_append_fast(al_nth(2, P), Rem), Acc);
                    false -> xao_pat_var_seq_loop(Rem, Acc)
                end
            end
    end.

%% Return the ordered sequence of pattern variable occurrences in a compiled pattern.
xao_pat_var_seq(Pat) ->
    xao_pat_var_seq_loop([Pat], nil).

%% Count total nodes in a compiled pattern using an explicit stack.
xao_pat_size_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            case (al_car(P) =:= papp) of
                true -> xao_pat_size_loop(xao_append_fast(al_nth(2, P), Rem), al_wrap((Acc + 1)));
                false -> xao_pat_size_loop(Rem, al_wrap((Acc + 1)))
            end
    end.

%% Return the AST node size of a compiled pattern for tiered rewrite scheduling.
xao_pat_size(Pat) ->
    xao_pat_size_loop([Pat], 0).

%% Deduplicate a list of symbols while preserving first-occurrence order.
% -spec xao_uniq_syms_loop(xao_sym_list(), xao_sym_list()) -> xao_sym_list().
xao_uniq_syms_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_uniq_syms_loop(al_cdr(Xs), xao_add_uniq_sym(al_car(Xs), Acc))
    end.

%% Check that every required element appears in a list of available elements.
% -spec xao_all_in_list_p(list(A), list(A)) -> boolean().
xao_all_in_list_p(Need, Have) ->
    case (Need =:= nil orelse Need =:= []) of
        true -> true;
        false -> case al_truthy(member(al_car(Need), Have)) of
            true -> xao_all_in_list_p(al_cdr(Need), Have);
            false -> nil
        end
    end.

%% Construct a compiled 11-slot rewrite law vector with explicit purity and type/totality guards.
% -spec xao_make_law_ex(atom(), boolean(), xao_sym_list(), any(), any(), xao_sym_list(), xao_sym_list(), xao_req_list(), xao_req_list()) -> list().
xao_make_law_ex(Name, IsBidi, Vars, LhsSexp, RhsSexp, Fpure, Bpure, FwdReqs, BwdReqs) ->
    Plhs = xao_compile_pat(LhsSexp, Vars),
    Prhs = xao_compile_pat(RhsSexp, Vars),
    Lseq = xao_pat_var_seq(Plhs),
    Rseq = xao_pat_var_seq(Prhs),
    Luniq = xao_uniq_syms_loop(Lseq, nil),
    Runiq = xao_uniq_syms_loop(Rseq, nil),
    Allv = xao_uniq_syms_loop(xao_append_fast(Luniq, Runiq), nil),
    Lsz = xao_pat_size(Plhs),
    Rsz = xao_pat_size(Prhs),
    al_vec([Name, IsBidi, Allv, Plhs, Prhs, Fpure, Bpure, Lsz, Rsz, FwdReqs, BwdReqs]).

%% Build (var . total) guard requirements for every variable in `vars`.
% -spec xao_total_reqs_for_vars(xao_sym_list(), xao_req_list()) -> xao_req_list().
xao_total_reqs_for_vars(Vars, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_total_reqs_for_vars(al_cdr(Vars), al_cons(al_cons(al_car(Vars), total), Acc))
    end.

%% Construct a custom rewrite law vector, requiring purity and totality for any variable reordered, dropped, or duplicated.
% -spec xao_make_law(atom(), boolean(), xao_sym_list(), any(), any()) -> list().
xao_make_law(Name, IsBidi, Vars, LhsSexp, RhsSexp) ->
    Plhs = xao_compile_pat(LhsSexp, Vars),
    Prhs = xao_compile_pat(RhsSexp, Vars),
    Lseq = xao_pat_var_seq(Plhs),
    Rseq = xao_pat_var_seq(Prhs),
    Luniq = xao_uniq_syms_loop(Lseq, nil),
    Runiq = xao_uniq_syms_loop(Rseq, nil),
    Allv = xao_uniq_syms_loop(xao_append_fast(Luniq, Runiq), nil),
    SameSeq = (Lseq =:= Rseq),
    Fpure = case al_truthy(SameSeq) of
        true -> nil;
        false -> Allv
    end,
    Bpure = case al_truthy(SameSeq) of
        true -> nil;
        false -> Allv
    end,
    Treqs = case al_truthy(SameSeq) of
        true -> nil;
        false -> xao_total_reqs_for_vars(Allv, nil)
    end,
    Lsz = xao_pat_size(Plhs),
    Rsz = xao_pat_size(Prhs),
    al_vec([Name, IsBidi, Allv, Plhs, Prhs, Fpure, Bpure, Lsz, Rsz, Treqs, Treqs]).

%% Return the symbol name of a compiled rewrite law.
% -spec xao_law_name(list()) -> atom().
xao_law_name(Law) ->
    al_at(Law, 0).

%% Return true if a compiled rewrite law is bidirectional.
% -spec xao_law_bidi(list()) -> boolean().
xao_law_bidi(Law) ->
    al_at(Law, 1).

%% Return the deduplicated pattern variable list of a compiled law.
% -spec xao_law_vars(list()) -> xao_sym_list().
xao_law_vars(Law) ->
    al_at(Law, 2).

%% Return the compiled LHS pattern of a rewrite law.
% -spec xao_law_lhs(list()) -> any().
xao_law_lhs(Law) ->
    al_at(Law, 3).

%% Return the compiled RHS pattern of a rewrite law.
% -spec xao_law_rhs(list()) -> any().
xao_law_rhs(Law) ->
    al_at(Law, 4).

%% Return the list of pattern variables that must be pure for forward (LHS->RHS) application.
% -spec xao_law_fwd_pure(list()) -> xao_sym_list().
xao_law_fwd_pure(Law) ->
    al_at(Law, 5).

%% Return the list of pattern variables that must be pure for backward (RHS->LHS) application.
% -spec xao_law_bwd_pure(list()) -> xao_sym_list().
xao_law_bwd_pure(Law) ->
    al_at(Law, 6).

%% Return the compiled LHS pattern node size.
% -spec xao_law_lhs_sz(list()) -> integer().
xao_law_lhs_sz(Law) ->
    al_at(Law, 7).

%% Return the compiled RHS pattern node size.
% -spec xao_law_rhs_sz(list()) -> integer().
xao_law_rhs_sz(Law) ->
    al_at(Law, 8).

%% Return type/totality guard requirements for forward (LHS->RHS) law application.
% -spec xao_law_fwd_reqs(list()) -> xao_req_list().
xao_law_fwd_reqs(Law) ->
    case (al_len(Law) >= 11) of
        true -> al_at(Law, 9);
        false -> nil
    end.

%% Return type/totality guard requirements for backward (RHS->LHS) law application.
% -spec xao_law_bwd_reqs(list()) -> xao_req_list().
xao_law_bwd_reqs(Law) ->
    al_vec_get_or(Law, 10, nil).

%% Reject unsafe rewrite directions with bare-variable LHS or unbound RHS variables.
% -spec xao_dir_safe_p(any(), any()) -> boolean().
xao_dir_safe_p(Pat, Repl) ->
    case (al_car(Pat) =:= pvar) of
        true -> nil;
        false ->
            Lv = xao_pat_var_seq(Pat),
            Rv = xao_pat_var_seq(Repl),
            xao_all_in_list_p(Rv, Lv)
    end.

%% Insert compiled laws into a linear HAMT map keyed by law name.
% -spec xao_build_law_map_loop(list(list()), xao_uniq_law_map()) -> xao_uniq_law_map().
xao_build_law_map_loop(Laws, M) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> M;
        false ->
            Law = al_car(Laws),
            xao_build_law_map_loop(al_cdr(Laws), al_put(M, xao_law_name(Law), Law))
    end.

%% Build a name-indexed lookup map of compiled rewrite laws for the proof verifier and cert emitter.
% -spec xao_build_law_map(list(list())) -> xao_law_map().
xao_build_law_map(Laws) ->
    xao_build_law_map_loop(Laws, #{}).

%% Parse and structurally validate one custom (law ...) or (bidi-law ...) S-expression.
xao_parse_law_form(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xao_list_len_eq(Form, 5)))) of
        true -> al_cons(nil, ("invalid law form (expected 5 elements): " ++ format_sexp(Form)));
        false ->
            Hd = al_nth(0, Form),
            Name = al_nth(1, Form),
            Vars = al_nth(2, Form),
            Lhs = al_nth(3, Form),
            Rhs = al_nth(4, Form),
            case (not ((Hd =:= law) orelse (Hd =:= 'bidi-law'))) of
                true -> al_cons(nil, ("expected law or bidi-law, got: " ++ format_sexp(Hd)));
                false -> case (not is_atom(Name)) of
                    true -> al_cons(nil, ("law name must be symbol: " ++ format_sexp(Name)));
                    false -> case (not (al_truthy(xao_proper_list_p(Vars)) andalso al_truthy(xao_all_symbols_p(Vars)))) of
                        true -> al_cons(nil, ("law vars must be symbol list: " ++ format_sexp(Vars)));
                        false -> IsBidi = (Hd =:= 'bidi-law'),
                        Law = xao_make_law(Name, IsBidi, Vars, Lhs, Rhs),
                        case (not al_truthy(xao_dir_safe_p(xao_law_lhs(Law), xao_law_rhs(Law)))) of
                            true -> al_cons(nil, ("unsafe law LHS->RHS (bare var or unbound RHS var): " ++ al_str(Name)));
                            false -> case (al_truthy(IsBidi) andalso (not al_truthy(xao_dir_safe_p(xao_law_rhs(Law), xao_law_lhs(Law))))) of
                                true -> al_cons(nil, ("unsafe bidi-law RHS->LHS: " ++ al_str(Name)));
                                false -> al_cons(true, Law)
                            end
                        end
                    end
                end
            end
    end.

%% Randomised differential sanity check for USER-SUPPLIED laws.  Both sides are evaluated
%% with the runtime's integer semantics: + - * are unbounded integers, fx+ fx- fx* wrap to the signed 61-bit
%% fixnum range exactly like the native fx ops, fxand/fxor/fxxor act on 61-bit values.  Variables are sampled
%% from 0, +-1, small values, powers of two up to 2^62 (and +-1 around them), values around the fixnum limits and
%% pseudo-random 61-bit integers.  A law whose sides are evaluable and ever differ is rejected.  Laws using any
%% operator or literal we cannot evaluate here are not checked (trusted; a per-law note is printed on stderr).
%% This is a sanity filter, NOT a proof.
%% Compute 2^k as an exact integer for 61-bit fixnum wraparound and differential law sampling.
xao_ls_pow2(K) ->
    case (K =< 0) of
        true -> 1;
        false -> case (K < 60) of
            true -> al_wrap((1 bsl (K band 63)));
            false -> case (K =:= 60) of
                true -> 1152921504606846976;
                false -> case (K =:= 61) of
                    true -> 2305843009213693952;
                    false -> case (K =:= 62) of
                        true -> 4611686018427387904;
                        false -> (2 * xao_ls_pow2(al_wrap((K - 1))))
                    end
                end
            end
        end
    end.

%% Wrap an unbounded integer into Alien's signed 61-bit fixnum range for differential law testing.
xao_ls_fix_wrap(V) ->
    (al_mod((V + 1152921504606846976), 2305843009213693952) - 1152921504606846976).

%% Return true if an operator is a 61-bit wrapping/bitwise fixnum op handled by the law sanity checker.
xao_ls_fix_op_p(Op) ->
    ((Op =:= 'fx+') orelse
        (Op =:= 'fx-') orelse
        (Op =:= 'fx*') orelse
        (Op =:= fxand) orelse
        (Op =:= fxor) orelse
        (Op =:= fxxor)).

%% Evaluate all argument patterns under a sampled integer environment, short-circuiting if unevaluable.
xao_ls_eval_args(Args, Env, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R = xao_ls_eval(al_car(Args), Env),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> xao_ls_eval_args(al_cdr(Args), Env, al_cons(al_cdr(R), Acc))
            end
    end.

%% Fold variadic unbounded +, -, or * across evaluated integer arguments in the law sanity checker.
xao_ls_fold(Op, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (Op =:= '+') of
            true -> xao_ls_fold(Op, al_cdr(Xs), (Acc + al_car(Xs)));
            false -> case (Op =:= '-') of
                true -> xao_ls_fold(Op, al_cdr(Xs), (Acc - al_car(Xs)));
                false -> case (Op =:= '*') of
                    true -> xao_ls_fold(Op, al_cdr(Xs), (Acc * al_car(Xs)));
                    false -> Acc
                end
            end
        end
    end.

%% Apply exact integer or 61-bit wrapping fixnum semantics during differential custom-law testing.
xao_ls_apply(Op, Vs) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> nil;
        false -> case (((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) andalso al_null(al_cdr(Vs))) of
            true -> case (Op =:= '-') of
                true -> al_cons(true, (0 - al_car(Vs)));
                false -> al_cons(true, al_car(Vs))
            end;
            false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                true -> al_cons(true, xao_ls_fold(Op, al_cdr(Vs), al_car(Vs)));
                false -> case al_truthy(xao_ls_fix_op_p(Op)) of
                    true -> case (al_pairp(al_cdr(Vs)) andalso al_null(al_cdr(al_cdr(Vs)))) of
                        true ->
                            A = xao_ls_fix_wrap(al_car(Vs)),
                            B = xao_ls_fix_wrap(al_car(al_cdr(Vs))),
                            al_cons(true, case (Op =:= 'fx+') of
    true -> xao_ls_fix_wrap((A + B));
    false -> case (Op =:= 'fx-') of
        true -> xao_ls_fix_wrap((A - B));
        false -> case (Op =:= 'fx*') of
            true -> xao_ls_fix_wrap((A * B));
            false -> case (Op =:= fxand) of
                true -> (A band B);
                false -> case (Op =:= fxor) of
                    true -> (A bor B);
                    false -> (A bxor B)
                end
            end
        end
    end
end);
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end.

%% pat: compiled pattern; returns (cons t int) or nil when not evaluable
xao_ls_eval(Pat, Env) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> V = maps:get(al_cdr(Pat), Env, nil),
        case (V =:= nil orelse V =:= []) of
            true -> nil;
            false -> al_cons(true, al_car(V))
        end;
        false -> case (Tag =:= plit) of
            true -> case al_truthy(xao_int_lit_p(al_cdr(Pat))) of
                true -> al_cons(true, al_cdr(Pat));
                false -> nil
            end;
            false -> case (Tag =:= papp) of
                true -> Vs = xao_ls_eval_args(al_nth(2, Pat), Env, nil),
                case ((Vs =:= nil orelse Vs =:= []) andalso (not al_null(al_nth(2, Pat)))) of
                    true -> nil;
                    false -> xao_ls_apply(al_nth(1, Pat), Vs)
                end;
                false -> nil
            end
        end
    end.

%% first thing in pat the evaluator cannot handle (operator name / literal text), or nil
xao_ls_unsupported_args(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false ->
            R = xao_ls_unsupported(al_car(Args)),
            case al_truthy(R) of
                true -> R;
                false -> xao_ls_unsupported_args(al_cdr(Args))
            end
    end.

%% Return the first operator or non-integer literal in a pattern that the differential law checker cannot evaluate.
xao_ls_unsupported(Pat) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> nil;
        false -> case (Tag =:= plit) of
            true -> case al_truthy(xao_int_lit_p(al_cdr(Pat))) of
                true -> nil;
                false -> format_sexp(al_cdr(Pat))
            end;
            false -> case (Tag =:= papp) of
                true -> Op = al_nth(1, Pat),
                case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*') orelse al_truthy(xao_ls_fix_op_p(Op))) of
                    true -> xao_ls_unsupported_args(al_nth(2, Pat));
                    false -> al_str(Op)
                end;
                false -> "?"
            end
        end
    end.

%% value pool for sampling: index -> integer
xao_ls_special(K) ->
    M = al_mod(K, 12),
    case (M =:= 0) of
        true -> 0;
        false -> case (M =:= 1) of
            true -> 1;
            false -> case (M =:= 2) of
                true -> -1;
                false -> case (M =:= 3) of
                    true -> 1152921504606846975;
                    false -> case (M =:= 4) of
                        true -> -1152921504606846976;
                        false -> case (M =:= 5) of
                            true -> 1152921504606846974;
                            false -> case (M =:= 6) of
                                true -> -1152921504606846975;
                                false -> case (M =:= 7) of
                                    true -> 2305843009213693952;
                                    false -> case (M =:= 8) of
                                        true -> 4611686018427387904;
                                        false -> case (M =:= 9) of
                                            true -> 2;
                                            false -> case (M =:= 10) of
                                                true -> -2;
                                                false -> 1073741824
                                            end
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

%% Sample a single integer test value spanning small ints, fixnum boundaries, powers of two, and random 61-bit values.
xao_ls_sample(S2, S3) ->
    Kind = al_mod(al_div(S2, 16), 5),
    Sel = al_mod(al_div(S2, 4096), 4096),
    case (Kind =:= 0) of
        true -> (al_mod(Sel, 41) - 20);
        false -> case (Kind =:= 1) of
            true -> xao_ls_special(Sel);
            false -> case (Kind =:= 2) of
                true -> P = xao_ls_pow2(al_mod(Sel, 63)),
                D = (al_mod(al_div(Sel, 64), 3) - 1),
                V = (P + D),
                case (al_mod(al_div(Sel, 256), 2) =:= 0) of
                    true -> V;
                    false -> (0 - V)
                end;
                false -> case (Kind =:= 3) of
                    true -> xao_ls_fix_wrap(((S3 * 1073741824) + S2));
                    false -> (al_mod(Sel, 9) - 4)
                end
            end
        end
    end.

%% Generate a deterministic pseudo-random integer assignment for all pattern variables of a custom law.
xao_ls_assign(Vars, Seed, Env) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Env;
        false ->
            S2 = al_mod(((Seed * 1103515245) + 12345), 2147483648),
            S3 = al_mod(((S2 * 1103515245) + 12345), 2147483648),
            V = xao_ls_sample(S2, S3),
            xao_ls_assign(al_cdr(Vars), S3, al_put(Env, al_car(Vars), [V]))
    end.

%% Run one differential trial comparing LHS and RHS values of a custom law (1=eq, -1=differ, 0=unevaluable).
xao_ls_trial(Law, I) ->
    Env = xao_ls_assign(xao_law_vars(Law), (977 + (I * 7919)), #{}),
    L = xao_ls_eval(xao_law_lhs(Law), Env),
    R = xao_ls_eval(xao_law_rhs(Law), Env),
    case ((L =:= nil orelse L =:= []) orelse (R =:= nil orelse R =:= [])) of
        true -> 0;
        false -> case (al_cdr(L) == al_cdr(R)) of
            true -> 1;
            false -> -1
        end
    end.

%% returns nil when ok / not checkable, else an error string
xao_law_sanity_loop(Law, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            R = xao_ls_trial(Law, I),
            case (R =:= -1) of
                true -> ("custom law " ++ al_str(xao_law_name(Law)) ++ " rejected: its two sides differ on an integer assignment (randomised differential check)");
                false -> case (R =:= 0) of
                    true -> nil;
                    false -> xao_law_sanity_loop(Law, al_wrap((I + 1)), N)
                end
            end
    end.

%% Run 512 randomized differential integer trials to reject blatantly unsound custom rewrite laws.
xao_law_sanity(Law) ->
    xao_law_sanity_loop(Law, 0, 512).

%% stderr note for a law the check cannot evaluate (it stays trusted)
% !caps: (!io !fs)
xao_law_unchecked_note(Law) ->
    U = begin
        A = xao_ls_unsupported(xao_law_lhs(Law)),
        case al_truthy(A) of
            true -> A;
            false -> xao_ls_unsupported(xao_law_rhs(Law))
        end
    end,
    case (U =:= nil orelse U =:= []) of
        true -> nil;
        false -> xao_write_stderr(("custom law " ++ al_str(xao_law_name(Law)) ++ ": not checked (uses unsupported operator " ++ U ++ "); trusted\n"))
    end.

%% Parse custom law forms, rejecting built-in name collisions and laws failing the differential sanity check.
% -spec xao_parse_law_forms_loop(list(any()), xao_sym_set(), list(list())) -> {boolean(), any()}.
xao_parse_law_forms_loop(Forms, Bmap, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            xao_let_ok(
                (law(xao_parse_law_form(al_car(Forms))))(),
                [begin
                    Lname = xao_law_name(law),
                    case ((Lname =:= 'const-fold') orelse maps:is_key(Lname, Bmap)) of
                        true -> al_cons(nil, ("custom law name collides with built-in law: " ++ al_str(Lname)));
                        false ->
                            Bad = xao_law_sanity(law),
                            case (Bad =:= nil orelse Bad =:= []) of
                                true -> xao_parse_law_forms_loop(al_cdr(Forms), Bmap, al_cons(law, Acc));
                                false -> al_cons(nil, Bad)
                            end
                    end
                end]
            )
    end.

%% Parse and sanity-check a list of custom law forms against the built-in law name table, rejecting improper/dotted lists.
% -spec xao_parse_law_forms(list(any())) -> {boolean(), any()}.
xao_parse_law_forms(Forms) ->
    Bad = xao_improper_code(Forms),
    case (not (Bad =:= nil orelse Bad =:= [])) of
        true -> al_cons(nil, ("invalid law form (improper/dotted list not allowed): " ++ format_sexp(Bad)));
        false -> xao_parse_law_forms_loop(Forms, xao_builtin_law_names_map(), nil)
    end.

%% Read, parse, and sanity-check a custom --laws file.
% !caps: (!fs-ro !try)
% -spec xao_load_laws_file(string()) -> {boolean(), any()}.
xao_load_laws_file(Path) ->
    case (not al_truthy(xao_regular_file_p(Path))) of
        true -> al_cons(nil, ("laws file not found: " ++ Path));
        false ->
            Rd = al_try(fun() -> read_file(Path) end),
            case (not (al_at(Rd, 0) =:= ok)) of
                true -> al_cons(nil, ("cannot read file: " ++ Path));
                false ->
                    Pres = xao_parse_lisp(al_at(Rd, 1)),
                    case al_null(al_car(Pres)) of
                        true -> al_cons(nil, ("failed to parse laws file " ++ Path ++ ": " ++ al_cdr(Pres)));
                        false -> xao_parse_law_forms(al_cdr(Pres))
                    end
            end
    end.

%% Emit the name-only view from the same declarations without expanding the law forms.
% @macro
xao_law_suite_names(Laws) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> nil;
        false -> [cons, [quote, al_car(al_cdr(al_car(Laws)))], (['xao-law-suite-names'] ++ al_cdr(Laws))]
    end.

%% Preserve the original law construction while deriving the name list from the same declarations.
% @macro
xao_builtin_law_suite(Bindings, Laws) ->
    [progn, [def, 'xao-builtin-law-names', nil, (['xao-law-suite-names'] ++ Laws)], [def, 'xao-builtin-laws', nil, ['let', Bindings, ([list] ++ Laws)]]].

%% Return true if an operator supports constant folding in the e-graph and proof verifier: fixnum ops only, since the
%% compiler types generic + - * results as `any` and a folded i64 literal could expose a static type error.
xao_const_fold_op_p(Op) ->
    case Op of
        'fx+' -> true;
        'fx-' -> true;
        'fx*' -> true;
        _ -> nil
    end.

%% Folding to a boxed literal can change identity through constant pooling.
xao_fold_fixnum_result(R) ->
    case al_truthy(xao_fixnum_fits(R)) of
        true -> al_cons(true, R);
        false -> [nil]
    end.

%% Evaluate a binary fixnum-op constant fold when both operands are integers and the result fits in a tagged fixnum
%% (generic + - * never fold: see xao-const-fold-op-p).
xao_eval_const_fold(Op, A, B) ->
    case (not (al_truthy(xao_int_lit_p(A)) andalso al_truthy(xao_int_lit_p(B)))) of
        true -> [nil];
        false ->
            case Op of
                'fx+' -> xao_fold_fx_bin('+', A, B);
                'fx-' -> xao_fold_fx_bin('-', A, B);
                'fx*' -> xao_fold_fx_bin('*', A, B);
                _ -> [nil]
            end
    end.

%% Generic + - * fold for the root exception and proof emission only (the compiler types generic arithmetic as `any`,
%% so a folded fixnum literal is safe only where the declared return type is i64).
xao_eval_generic_fold(Op, A, B) ->
    case (not (al_truthy(xao_int_lit_p(A)) andalso al_truthy(xao_int_lit_p(B)))) of
        true -> [nil];
        false ->
            case Op of
                '+' -> xao_fold_fixnum_result((A + B));
                '-' -> xao_fold_fixnum_result((A - B));
                '*' -> xao_fold_fixnum_result((A * B));
                _ -> [nil]
            end
    end.

%% Match a list of compiled patterns pointwise against a list of S-expression arguments.
xao_match_sexp_list(Pats, Exprs, Env) ->
    case ((Pats =:= nil orelse Pats =:= []) andalso (Exprs =:= nil orelse Exprs =:= [])) of
        true -> al_cons(true, Env);
        false -> case ((Pats =:= nil orelse Pats =:= []) orelse (Exprs =:= nil orelse Exprs =:= [])) of
            true -> nil;
            false -> R1 = xao_match_sexp(al_car(Pats), al_car(Exprs), Env),
            case (R1 =:= nil orelse R1 =:= []) of
                true -> nil;
                false -> xao_match_sexp_list(al_cdr(Pats), al_cdr(Exprs), al_cdr(R1))
            end
        end
    end.

%% Match a compiled law pattern against a concrete S-expression for zero-trust proof step verification.
xao_match_sexp(Pat, Expr, Env) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> V = al_cdr(Pat),
        case maps:is_key(V, Env) of
            true ->
                case (maps:get(V, Env, nil) =:= Expr) of
                    true -> al_cons(true, Env);
                    false -> nil
                end;
            false -> al_cons(true, al_put(Env, V, Expr))
        end;
        false -> case (Tag =:= plit) of
            true -> case (al_cdr(Pat) =:= Expr) of
                true -> al_cons(true, Env);
                false -> nil
            end;
            false -> case (Tag =:= papp) of
                true -> case ((is_list(Expr) andalso Expr =/= []) andalso
                    is_atom(al_car(Expr)) andalso
                    (al_car(Expr) =:= al_nth(1, Pat)) andalso
                    al_truthy(xao_proper_list_p(al_cdr(Expr)))) of
                    true -> xao_match_sexp_list(al_nth(2, Pat), al_cdr(Expr), Env);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Instantiate a list of compiled argument patterns under a matched substitution environment.
xao_subst_sexp_list(Pats, Env, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            xao_let_ok(
                (v(xao_subst_sexp(al_car(Pats), Env)))(),
                [xao_subst_sexp_list(al_cdr(Pats), Env, al_cons(v, Acc))]
            )
    end.

%% Instantiate a compiled RHS pattern under a matched substitution environment to check a proof step.
xao_subst_sexp(Pat, Env) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> V = al_cdr(Pat),
        case maps:is_key(V, Env) of
            true -> al_cons(true, maps:get(V, Env, nil));
            false -> [nil]
        end;
        false -> case (Tag =:= plit) of
            true -> al_cons(true, al_cdr(Pat));
            false -> case (Tag =:= papp) of
                true -> xao_let_ok(
                    (args(xao_subst_sexp_list(al_nth(2, Pat), Env, nil)))(),
                    [[true | al_cons(al_nth(1, Pat), args)]]
                );
                false -> [nil]
            end
        end
    end.

%% Return true if an expression is an exact integer literal (excluding f64 floats).
xao_int_lit_p(Expr) ->
    (is_number(Expr) andalso (not is_float(Expr))).

%% Return true if a variable is statically known to hold a 61-bit fixnum.
% -spec xao_var_is_fix_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_fix_p(S, IntVars) ->
    K = al_map_get_or(IntVars, S, nil),
    ((K =:= fix) orelse (K =:= true)).

%% Return true if a variable is statically known to hold an exact integer (fixnum or BigInt).
% -spec xao_var_is_int_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_int_p(S, IntVars) ->
    K = al_map_get_or(IntVars, S, nil),
    ((K =:= int) orelse (K =:= fix) orelse (K =:= true)).

%% Return true if a variable is statically known to hold a proper list.
% -spec xao_var_is_list_p(atom(), xao_sym_any_map()) -> boolean().
xao_var_is_list_p(S, IntVars) ->
    (al_map_get_or(IntVars, S, nil) =:= list).

%% Return the final element of a non-empty proper list.
% -spec xao_last_elem(list(A)) -> A.
xao_last_elem(Xs) ->
    case al_null(al_cdr(Xs)) of
        true -> al_car(Xs);
        false -> xao_last_elem(al_cdr(Xs))
    end.

%% Return true if an operator is one of the 61-bit fixnum arithmetic or bitwise ops.
xao_fix_op_p(Op) ->
    case Op of
        'fx+' -> true;
        'fx-' -> true;
        'fx*' -> true;
        fxand -> true;
        fxor -> true;
        fxxor -> true;
        fxshl -> true;
        fxshr -> true;
        _ -> nil
    end.

%% Return true if a unary operator always returns an integer when it does not trap.
xao_int_ret1_op_p(Op) ->
    case Op of
        len -> true;
        length -> true;
        'string-length' -> true;
        'vec-len' -> true;
        'map-len' -> true;
        'char-code' -> true;
        _ -> nil
    end.

%% Verify that every argument expression produces an exact integer result.
xao_int_expr_list_p(Args, Shadow, IntVars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_int_result_p(al_car(Args), Shadow, IntVars)) of
            true -> xao_int_expr_list_p(al_cdr(Args), Shadow, IntVars);
            false -> nil
        end
    end.

%% Conservatively prove that an expression evaluates to an exact integer whenever it does not trap.
xao_int_result_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> xao_var_is_int_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Alen = xao_proper_list_len(al_cdr(Expr)),
                case maps:is_key(Op, Shadow) of
                    true -> nil;
                    false -> case al_truthy(xao_fix_op_p(Op)) of
                        true -> ((Alen =:= 2) orelse ((Op =:= 'fx-') andalso (Alen =:= 1)));
                        false -> case al_truthy(xao_int_ret1_op_p(Op)) of
                            true -> (Alen =:= 1);
                            false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                                true -> case ((Alen =:= 2) orelse ((Op =:= '-') andalso (Alen =:= 1))) of
                                    true ->
                                        xao_int_expr_list_p(al_cdr(Expr), Shadow, IntVars);
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Conservatively prove that an expression evaluates to a 61-bit fixnum (safe for eq identity preservation).
xao_fix_result_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> xao_fixnum_fits(Expr);
        false -> case is_atom(Expr) of
            true -> xao_var_is_fix_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Alen = xao_proper_list_len(al_cdr(Expr)),
                case (not maps:is_key(Op, Shadow)) of
                    true ->
                        case al_truthy(xao_fix_op_p(Op)) of
                            true ->
                                ((Alen =:= 2) orelse ((Op =:= 'fx-') andalso (Alen =:= 1)));
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Verify that every expression in a list is both total (trap-free) and produces a 61-bit fixnum.
xao_total_fix_list_p(Args, Shadow, IntVars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_total_fix_p(al_car(Args), Shadow, IntVars)) of
            true -> xao_total_fix_list_p(al_cdr(Args), Shadow, IntVars);
            false -> nil
        end
    end.

%% Prove that an expression evaluates without trapping to a 61-bit fixnum.
xao_total_fix_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> xao_fixnum_fits(Expr);
        false -> case is_atom(Expr) of
            true -> xao_var_is_fix_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Args = al_cdr(Expr),
                case (maps:is_key(Op, Shadow) orelse (not al_truthy(xao_fix_op_p(Op)))) of
                    true -> nil;
                    false ->
                        Alen = xao_proper_list_len(Args),
                        case ((Alen =:= 2) orelse ((Op =:= 'fx-') andalso (Alen =:= 1))) of
                            true ->
                                xao_total_fix_list_p(Args, Shadow, IntVars);
                            false -> nil
                        end
                end;
                false -> nil
            end
        end
    end.

%% Verify that every expression in a list is both total (trap-free) and produces an exact integer.
xao_total_int_list_p(Args, Shadow, IntVars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_total_int_p(al_car(Args), Shadow, IntVars)) of
            true -> xao_total_int_list_p(al_cdr(Args), Shadow, IntVars);
            false -> nil
        end
    end.

%% Prove that an expression evaluates without trapping to an exact integer.
xao_total_int_p(Expr, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(Expr)) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> xao_var_is_int_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                Args = al_cdr(Expr),
                case maps:is_key(Op, Shadow) of
                    true -> nil;
                    false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                        true -> Alen = xao_proper_list_len(Args),
                        case ((Alen =:= 2) orelse ((Op =:= '-') andalso (Alen =:= 1))) of
                            true ->
                                xao_total_int_list_p(Args, Shadow, IntVars);
                            false -> nil
                        end;
                        false -> case al_truthy(xao_fix_op_p(Op)) of
                            true -> Alen_1 = xao_proper_list_len(Args),
                            case ((Alen_1 =:= 2) orelse ((Op =:= 'fx-') andalso (Alen_1 =:= 1))) of
                                true ->
                                    xao_total_fix_list_p(Args, Shadow, IntVars);
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Conservatively prove that an expression produces a proper list whenever it does not trap.
xao_list_result_p(Expr, Shadow, IntVars) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> (not maps:is_key('__xa_nil_sym', Shadow));
        false -> case is_atom(Expr) of
            true -> xao_var_is_list_p(Expr, IntVars);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_truthy(xao_proper_list_p(Expr))) of
                true -> Op = al_car(Expr),
                case (Op =:= quote) of
                    true -> case al_truthy(xao_list_len_eq(Expr, 2)) of
                        true ->
                            xao_proper_list_p(al_car(al_cdr(Expr)));
                        false -> nil
                    end;
                    false -> case maps:is_key(Op, Shadow) of
                        true -> nil;
                        false -> case (Op =:= list) of
                            true -> true;
                            false -> case (Op =:= reverse) of
                                true -> xao_list_len_eq(al_cdr(Expr), 1);
                                false -> case (Op =:= cons) of
                                    true -> case al_truthy(xao_list_len_eq(al_cdr(Expr), 2)) of
                                        true ->
                                            xao_list_result_p(al_nth(2, Expr), Shadow, IntVars);
                                        false -> nil
                                    end;
                                    false -> case (Op =:= append) of
                                        true -> Args = al_cdr(Expr),
                                        case (Args =:= nil orelse Args =:= []) of
                                            true -> true;
                                            false -> xao_list_result_p(xao_last_elem(Args), Shadow, IntVars)
                                        end;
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
    end.

%% Return true if a unary type/boolean predicate never traps on any Alien value.
xao_total_pred1_op_p(Op) ->
    case Op of
        'not' -> true;
        null -> true;
        pairp -> true;
        numberp -> true;
        stringp -> true;
        symbolp -> true;
        vecp -> true;
        mapp -> true;
        f64p -> true;
        'f32-vecp' -> true;
        'f64-vecp' -> true;
        'i32-vecp' -> true;
        'u8-vecp' -> true;
        _ -> nil
    end.

%% Return true if an operator is a binary exact-integer comparison (<, >, <=, >=, =).
xao_total_cmp_int_op_p(Op) ->
    case Op of
        '<' -> true;
        '>' -> true;
        '<=' -> true;
        '>=' -> true;
        '=' -> true;
        _ -> nil
    end.

%% Return true if an operator is a binary fixnum comparison (fx<, fx>, fx<=, fx>=, fx=).
xao_total_cmp_fix_op_p(Op) ->
    case Op of
        'fx<' -> true;
        'fx>' -> true;
        'fx<=' -> true;
        'fx>=' -> true;
        'fx=' -> true;
        _ -> nil
    end.

%% Verify that every expression in a list is guaranteed not to trap.
xao_total_expr_list_p(Args, Shadow, IntVars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_total_expr_p(al_car(Args), Shadow, IntVars)) of
            true -> xao_total_expr_list_p(al_cdr(Args), Shadow, IntVars);
            false -> nil
        end
    end.

%% Conservatively prove that an expression terminates without trapping (safe to drop or reorder).
xao_total_expr_p(Expr, Shadow, IntVars) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> true;
        false -> case (not (is_atom(al_car(Expr)) andalso al_truthy(xao_proper_list_p(Expr)))) of
            true -> nil;
            false -> Op = al_car(Expr),
            Args = al_cdr(Expr),
            case ((Op =:= quote) orelse (Op =:= lambda)) of
                true -> true;
                false -> case (Op =:= 'if') of
                    true -> Alen = xao_proper_list_len(Args),
                    case ((Alen =:= 2) orelse (Alen =:= 3)) of
                        true ->
                            xao_total_expr_list_p(Args, Shadow, IntVars);
                        false -> nil
                    end;
                    false -> case ((Op =:= 'and') orelse (Op =:= 'or') orelse (Op =:= progn)) of
                        true -> xao_total_expr_list_p(Args, Shadow, IntVars);
                        false -> case maps:is_key(Op, Shadow) of
                            true -> nil;
                            false -> Alen_1 = xao_proper_list_len(Args),
                            case al_truthy(xao_total_pred1_op_p(Op)) of
                                true -> case (Alen_1 =:= 1) of true -> xao_total_expr_list_p(Args, Shadow, IntVars); false -> nil end;
                                false -> case ((Op =:= eq) orelse (Op =:= equal) orelse (Op =:= cons) orelse (Op =:= append)) of
                                    true -> case (Alen_1 =:= 2) of true -> xao_total_expr_list_p(Args, Shadow, IntVars); false -> nil end;
                                    false -> case (Op =:= reverse) of
                                        true -> case (Alen_1 =:= 1) of true -> xao_total_expr_list_p(Args, Shadow, IntVars); false -> nil end;
                                        false -> case ((Op =:= list) orelse (Op =:= vec)) of
                                            true -> xao_total_expr_list_p(Args, Shadow, IntVars);
                                            false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                                                true -> case ((Alen_1 =:= 2) orelse ((Op =:= '-') andalso (Alen_1 =:= 1))) of
                                                    true ->
                                                        xao_total_int_list_p(Args, Shadow, IntVars);
                                                    false -> nil
                                                end;
                                                false -> case al_truthy(xao_total_cmp_int_op_p(Op)) of
                                                    true -> case (Alen_1 =:= 2) of true -> xao_total_int_list_p(Args, Shadow, IntVars); false -> nil end;
                                                    false -> case al_truthy(xao_fix_op_p(Op)) of
                                                        true -> case ((Alen_1 =:= 2) orelse ((Op =:= 'fx-') andalso (Alen_1 =:= 1))) of
                                                            true ->
                                                                xao_total_fix_list_p(Args, Shadow, IntVars);
                                                            false -> nil
                                                        end;
                                                        false -> case al_truthy(xao_total_cmp_fix_op_p(Op)) of
                                                            true -> case (Alen_1 =:= 2) of true -> xao_total_fix_list_p(Args, Shadow, IntVars); false -> nil end;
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

%% Dispatch a law's type/totality guard kind (int, fix, total-int, total-fix, list, total) on an expression.
xao_expr_satisfies_req_p(E, Kind, Shadow, IntVars) ->
    case (Kind =:= int) of
        true -> xao_int_result_p(E, Shadow, IntVars);
        false -> case (Kind =:= fix) of
            true -> xao_fix_result_p(E, Shadow, IntVars);
            false -> case (Kind =:= 'total-int') of
                true -> xao_total_int_p(E, Shadow, IntVars);
                false -> case (Kind =:= 'total-fix') of
                    true -> xao_total_fix_p(E, Shadow, IntVars);
                    false -> case (Kind =:= list) of
                        true -> xao_list_result_p(E, Shadow, IntVars);
                        false -> case (Kind =:= total) of
                            true -> xao_total_expr_p(E, Shadow, IntVars);
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Return true if any pattern in a list references a lexically shadowed operator or literal symbol.
xao_pat_uses_shadow_list_p(Pats, Shadow) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> nil;
        false -> case al_truthy(xao_pat_uses_shadow_p(al_car(Pats), Shadow)) of
            true -> true;
            false -> xao_pat_uses_shadow_list_p(al_cdr(Pats), Shadow)
        end
    end.

%% Check whether a compiled law pattern mentions any shadowed operator, t, or nil binding.
xao_pat_uses_shadow_p(Pat, Shadow) ->
    case ((Shadow =:= nil orelse Shadow =:= []) orelse (al_len(Shadow) =:= 0)) of
        true -> nil;
        false ->
            Tag = al_car(Pat),
            case (Tag =:= papp) of
                true -> case maps:is_key(al_nth(1, Pat), Shadow) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xao_pat_uses_shadow_list_p(al_nth(2, Pat), Shadow)
                end;
                false -> case (Tag =:= plit) of
                    true -> V = al_cdr(Pat),
                    case (V =:= nil orelse V =:= []) of
                        true -> maps:is_key('__xa_nil_sym', Shadow);
                        false -> case is_atom(V) of
                            true -> maps:is_key(V, Shadow);
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end
    end.

%% Verify that every matched variable requiring purity bound a pure expression.
xao_check_env_pure(Pvars, Env, ImpureFns, Shadow) ->
    case (Pvars =:= nil orelse Pvars =:= []) of
        true -> true;
        false ->
            V = al_car(Pvars),
            case (not maps:is_key(V, Env)) of
                true -> nil;
                false -> case al_truthy(xao_pure_expr_sh_p(maps:get(V, Env, nil), Shadow, ImpureFns)) of
                    true -> xao_check_env_pure(al_cdr(Pvars), Env, ImpureFns, Shadow);
                    false -> nil
                end
            end
    end.

%% Verify that every matched variable satisfies its law's type and totality guard requirements.
xao_check_env_reqs(Reqs, Env, Shadow, IntVars) ->
    case (Reqs =:= nil orelse Reqs =:= []) of
        true -> true;
        false ->
            Rq = al_car(Reqs),
            V = al_car(Rq),
            Kind = al_cdr(Rq),
            case (not maps:is_key(V, Env)) of
                true -> nil;
                false -> case al_truthy(xao_expr_satisfies_req_p(maps:get(V, Env, nil), Kind, Shadow, IntVars)) of
                    true -> xao_check_env_reqs(al_cdr(Reqs), Env, Shadow, IntVars);
                    false -> nil
                end
            end
    end.

%% Built-in laws whose result is statically narrower than the redex: the compiler types and/or forms, car/cdr of a
%% cons, (append nil x) and generic + - * results as `any`, while the result is a typed variable or literal, so the
%% rewrite could expose a static type error in typed or dead code.
% -spec xao_type_narrowing_law_p(any()) -> boolean().
xao_type_narrowing_law_p(Rname) ->
    ((Rname =:= 'and-true') orelse
        (Rname =:= 'and-false') orelse
        (Rname =:= 'or-false') orelse
        (Rname =:= 'or-true') orelse
        (Rname =:= 'append-nil-l') orelse
        (Rname =:= 'car-cons') orelse
        (Rname =:= 'cdr-cons') orelse
        (Rname =:= 'add-zero-r') orelse
        (Rname =:= 'add-zero-l') orelse
        (Rname =:= 'sub-zero-r') orelse
        (Rname =:= 'sub-self') orelse
        (Rname =:= 'mul-one-r') orelse
        (Rname =:= 'mul-one-l') orelse
        (Rname =:= 'mul-zero-r') orelse
        (Rname =:= 'mul-zero-l') orelse
        (Rname =:= 'add-sub-cancel') orelse
        (Rname =:= 'sub-add-cancel')).

%% Static class the compiler certainly gives an if branch: fixnum literals, fixnum-kind variables (i64/int/fixnum
%% parameters, fixnum lets) and fixnum/length ops are i64, other literals have their own class; nil means unknown.
% -spec xao_branch_class(any(), any(), xao_sym_any_map()) -> any().
xao_branch_class(E, Shadow, IntVars) ->
    case al_truthy(xao_int_lit_p(E)) of
        true -> case al_truthy(xao_fixnum_fits(E)) of
            true -> i64;
            false -> bigint
        end;
        false -> case is_atom(E) of
            true -> case (al_map_get_or(IntVars, E, nil) =:= fix) of
                true -> i64;
                false -> nil
            end;
            false -> case is_number(E) of
                true -> f64;
                false -> case is_list(E) of
                    true -> str;
                    false -> case al_truthy(xao_fl_form_p(E)) of
                        true -> f64;
                        false -> case (not ((is_list(E) andalso E =/= []) andalso
                            is_atom(al_car(E)) andalso
                            al_truthy(xao_proper_list_p(E)))) of
                            true -> nil;
                            false -> case (al_car(E) =:= quote) of
                                true -> case (al_truthy(xao_list_len_eq(E, 2)) andalso
                                    is_atom(al_car(al_cdr(E))) andalso
                                    (not al_null(al_car(al_cdr(E))))) of
                                    true -> sym;
                                    false -> nil
                                end;
                                false -> case maps:is_key(al_car(E), Shadow) of
                                    true -> nil;
                                    false -> case al_truthy(xao_fix_op_p(al_car(E))) of
                                        true -> case (al_truthy(xao_list_len_eq(E, 3)) orelse
                                            ((al_car(E) =:= 'fx-') andalso al_truthy(xao_list_len_eq(E, 2)))) of
                                            true -> i64;
                                            false -> nil
                                        end;
                                        false -> case al_truthy(xao_int_ret1_op_p(al_car(E))) of
                                            true -> case al_truthy(xao_list_len_eq(E, 2)) of
                                                true -> i64;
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
    end.

%% An if-true/if-false rewrite keeps the static type only when both branches are equal or share a certain class
%% (the compiler types (if t a b) as the join of both branches, `any` when they differ).
% -spec xao_if_branches_same_class_p(any(), any(), any(), xao_sym_any_map()) -> boolean().
xao_if_branches_same_class_p(A, B, Shadow, IntVars) ->
    case (A =:= B) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Ca = xao_branch_class(A, Shadow, IntVars),
                ((not (Ca =:= nil orelse Ca =:= [])) andalso (Ca =:= xao_branch_class(B, Shadow, IntVars)))
            end
    end.

%% Literal, quoted symbol or fixnum variable: statically valid and bound, so dropping it never hides an unbound name
%% or a bad call that made the original fail to compile.
% -spec xao_trivial_term_p(any(), any(), xao_sym_any_map()) -> boolean().
xao_trivial_term_p(E, Shadow, IntVars) ->
    case (not al_null(xao_branch_class(E, Shadow, IntVars))) of
        true ->
            case (not (is_list(E) andalso E =/= [])) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xao_fl_form_p(E) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (al_car(E) =:= quote)
                    end
            end;
        false -> nil
    end.

%% if-true/if-false: the kept and dropped branches must share a certain class (the compiler joins them) and the dropped
%% branch must be trivial, or both branches equal.
% -spec xao_if_drop_ok_p(any(), any(), any(), xao_sym_any_map()) -> boolean().
xao_if_drop_ok_p(Kept, Dropped, Shadow, IntVars) ->
    case (Kept =:= Dropped) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(xao_trivial_term_p(Dropped, Shadow, IntVars)) of
                true ->
                    xao_if_branches_same_class_p(Kept, Dropped, Shadow, IntVars);
                false -> nil
            end
    end.

%% Root exception: at the root of a def body declaring a plain return type of class k, a narrowing rewrite whose result
%% certainly has class k passes the return check, and callers only see the declaration; car/cdr-cons drop trivially.
% -spec xao_root_narrow_ok_p(any(), any(), any(), any(), xao_sym_any_map(), any()) -> boolean().
xao_root_narrow_ok_p(Rname, Env, Res, Shadow, IntVars, K) ->
    case (not (K =:= nil orelse K =:= [])) of
        true ->
            case (xao_branch_class(Res, Shadow, IntVars) =:= K) of
                true ->
                    case (Rname =:= 'car-cons') of
                        true -> case maps:is_key(b, Env) of
                            true ->
                                xao_trivial_term_p(maps:get(b, Env, nil), Shadow, IntVars);
                            false -> nil
                        end;
                        false -> case (Rname =:= 'cdr-cons') of
                            true -> case maps:is_key(a, Env) of
                                true ->
                                    xao_trivial_term_p(maps:get(a, Env, nil), Shadow, IntVars);
                                false -> nil
                            end;
                            false -> true
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Static-type guard for one law instance (env maps law variables to expressions, res is the rewritten result). k is
%% nil (no exception), the declared return class at a def body root, or 'untyped (proof emission of verified steps).
% -spec xao_law_type_ok_k_p(any(), any(), any(), any(), xao_sym_any_map(), any()) -> boolean().
xao_law_type_ok_k_p(Rname, Env, Res, Shadow, IntVars, K) ->
    case (K =:= untyped) of
        true -> true;
        false -> case al_truthy(xao_type_narrowing_law_p(Rname)) of
            true -> xao_root_narrow_ok_p(Rname, Env, Res, Shadow, IntVars, K);
            false -> case (Rname =:= 'if-true') of
                true -> case maps:is_key(a, Env) of
                    true ->
                        case maps:is_key(b, Env) of
                            true ->
                                xao_if_drop_ok_p(maps:get(a, Env, nil), maps:get(b, Env, nil), Shadow, IntVars);
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> case (Rname =:= 'if-false') of
                    true -> case maps:is_key(a, Env) of
                        true ->
                            case maps:is_key(b, Env) of
                                true ->
                                    xao_if_drop_ok_p(maps:get(b, Env, nil), maps:get(a, Env, nil), Shadow, IntVars);
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> true
                end
            end
        end
    end.

%% Independently verify a single root-level rewrite step (const-fold or forward/backward law) with full guards.
xao_verify_root_step(SubFrom, SubTo, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars) ->
    xao_verify_root_step_k(SubFrom, SubTo, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, nil).

%% Root step verifier under type mode k (see xao-law-type-ok-k-p); generic + - * folds verify only when k is 'i64
%% (a fixnum result at a declared-i64 def body root) or 'untyped.
xao_verify_root_step_k(SubFrom, SubTo, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars, K) ->
    case (RuleName =:= 'const-fold') of
        true -> case ((Dir =:= fwd) andalso
            (is_list(SubFrom) andalso SubFrom =/= []) andalso
            al_truthy(xao_list_len_eq(SubFrom, 3)) andalso
            is_atom(al_car(SubFrom)) andalso
            (not maps:is_key(al_car(SubFrom), Shadow))) of
            true ->
                Ev0 = xao_eval_const_fold(al_nth(0, SubFrom), al_nth(1, SubFrom), al_nth(2, SubFrom)),
                Ev = case (al_truthy(al_car(Ev0)) orelse (not ((K =:= i64) orelse (K =:= untyped)))) of
                    true -> Ev0;
                    false -> xao_eval_generic_fold(al_nth(0, SubFrom), al_nth(1, SubFrom), al_nth(2, SubFrom))
                end,
                case al_truthy(al_car(Ev)) of
                    true ->
                        (is_number(SubTo) andalso (al_cdr(Ev) =:= SubTo));
                    false -> nil
                end;
            false -> nil
        end;
        false -> case (not maps:is_key(RuleName, LawMap)) of
            true -> nil;
            false -> Law = maps:get(RuleName, LawMap, nil),
            case (al_truthy(xao_pat_uses_shadow_p(xao_law_lhs(Law), Shadow)) orelse
                al_truthy(xao_pat_uses_shadow_p(xao_law_rhs(Law), Shadow))) of
                true -> nil;
                false -> case (Dir =:= fwd) of
                    true -> M = xao_match_sexp(xao_law_lhs(Law), SubFrom, #{}),
                    case (M =:= nil orelse M =:= []) of
                        true -> nil;
                        false ->
                            Env = al_cdr(M),
                            case (not (al_truthy(xao_check_env_pure(xao_law_fwd_pure(Law), Env, ImpureFns, Shadow)) andalso
                                al_truthy(xao_check_env_reqs(xao_law_fwd_reqs(Law), Env, Shadow, IntVars)) andalso
                                al_truthy(xao_law_type_ok_k_p(RuleName, Env, SubTo, Shadow, IntVars, K)))) of
                                true -> nil;
                                false ->
                                    Inst = xao_subst_sexp(xao_law_rhs(Law), Env),
                                    case al_truthy(al_car(Inst)) of true -> (al_cdr(Inst) =:= SubTo); false -> nil end
                            end
                    end;
                    false -> case ((Dir =:= bwd) andalso al_truthy(xao_law_bidi(Law))) of
                        true -> M_1 = xao_match_sexp(xao_law_rhs(Law), SubFrom, #{}),
                        case (M_1 =:= nil orelse M_1 =:= []) of
                            true -> nil;
                            false ->
                                Env_1 = al_cdr(M_1),
                                case (not (al_truthy(xao_check_env_pure(xao_law_bwd_pure(Law), Env_1, ImpureFns, Shadow)) andalso
                                    al_truthy(xao_check_env_reqs(xao_law_bwd_reqs(Law), Env_1, Shadow, IntVars)) andalso
                                    al_truthy(xao_law_type_ok_k_p(RuleName, Env_1, SubTo, Shadow, IntVars, K)))) of
                                    true -> nil;
                                    false ->
                                        Inst_1 = xao_subst_sexp(xao_law_lhs(Law), Env_1),
                                        case al_truthy(al_car(Inst_1)) of true -> (al_cdr(Inst_1) =:= SubTo); false -> nil end
                                end
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Find exact single differing pair in two equal-length lists; returns (nil) if 0 or >1 diffs,
%% or (cons t (cons a b)) if exactly 1 diff.
xao_find_single_diff_loop(Xs, Ys, Found) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(Xs) andalso Xs =/= [])) orelse (not (is_list(Ys) andalso Ys =/= []))) of
            true -> nil;
            false -> case (al_car(Xs) =:= al_car(Ys)) of
                true -> xao_find_single_diff_loop(al_cdr(Xs), al_cdr(Ys), Found);
                false -> case (not (Found =:= nil orelse Found =:= [])) of
                    true -> nil;
                    false -> xao_find_single_diff_loop(al_cdr(Xs), al_cdr(Ys), al_cons(al_car(Xs), al_car(Ys)))
                end
            end
        end
    end.

%% Find the unique differing binding RHS between two structurally identical let binding lists.
xao_find_single_bind_diff(B1, B2, Found) ->
    case ((B1 =:= nil orelse B1 =:= []) andalso (B2 =:= nil orelse B2 =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(B1) andalso B1 =/= [])) orelse (not (is_list(B2) andalso B2 =/= []))) of
            true -> nil;
            false -> P1 = al_car(B1),
            P2 = al_car(B2),
            case (not ((is_list(P1) andalso P1 =/= []) andalso
                (is_list(P2) andalso P2 =/= []) andalso
                al_truthy(xao_list_len_eq(P1, 2)) andalso
                al_truthy(xao_list_len_eq(P2, 2)) andalso
                (al_car(P1) =:= al_car(P2)))) of
                true -> nil;
                false -> case (al_car(al_cdr(P1)) =:= al_car(al_cdr(P2))) of
                    true -> xao_find_single_bind_diff(al_cdr(B1), al_cdr(B2), Found);
                    false -> case (not (Found =:= nil orelse Found =:= [])) of
                        true -> nil;
                        false -> xao_find_single_bind_diff(al_cdr(B1), al_cdr(B2), al_cons(al_car(al_cdr(P1)), al_car(al_cdr(P2))))
                    end
                end
            end
        end
    end.

%% Infer fix/int/list type knowledge for a binding's RHS and store it into the target type map.
xao_bind_update_intvars_into(B, Shadow, EvalIv, TargetIv) ->
    Vs = xao_bind_var_sym(B),
    case (Vs =:= nil orelse Vs =:= []) of
        true -> TargetIv;
        false ->
            HasRhs = case (is_list(B) andalso B =/= []) of true -> xao_list_len_eq(B, 2); false -> nil end,
            case (al_truthy(HasRhs) andalso al_truthy(xao_fix_result_p(al_car(al_cdr(B)), Shadow, EvalIv))) of
                true -> al_put(TargetIv, Vs, fix);
                false -> case (al_truthy(HasRhs) andalso al_truthy(xao_int_result_p(al_car(al_cdr(B)), Shadow, EvalIv))) of
                    true -> al_put(TargetIv, Vs, int);
                    false -> case (al_truthy(HasRhs) andalso al_truthy(xao_list_result_p(al_car(al_cdr(B)), Shadow, EvalIv))) of
                        true -> al_put(TargetIv, Vs, list);
                        false -> maps:remove(Vs, TargetIv)
                    end
                end
            end
    end.

%% Update an integer/list type environment in place from one let* binding.
xao_bind_update_intvars(B, Shadow, Iv) ->
    xao_bind_update_intvars_into(B, Shadow, Iv, Iv).

%% Extend shadow and type environments for a parallel let/par-let body using the outer evaluation scope.
xao_let_update_envs(Binds, Shadow, Iv, Bsh, Biv) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, Bsh, Biv};
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            case (Vs =:= nil orelse Vs =:= []) of
                true -> xao_let_update_envs(al_cdr(Binds), Shadow, Iv, Bsh, Biv);
                false ->
                    xao_let_update_envs(
                        al_cdr(Binds),
                        Shadow,
                        Iv,
                        al_put(Bsh, Vs, true),
                        xao_bind_update_intvars_into(B, Shadow, Iv, Biv)
                    )
            end
    end.

%% Advance shadow and type environments through sequential let* bindings up to a target binding.
xao_letstar_step_envs(Binds, TargetB, Shadow, Iv) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, Shadow, Iv};
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            case (B =:= TargetB) of
                true -> {values, Shadow, Iv};
                false ->
                    Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                        true -> Shadow;
                        false -> al_put(Shadow, Vs, true)
                    end,
                    Iv1 = xao_bind_update_intvars(B, Shadow, Iv),
                    xao_letstar_step_envs(al_cdr(Binds), TargetB, Sh1, Iv1)
            end
    end.

%% Find the single differing expression in two lists while invalidating type facts for preceding setq mutations.
xao_find_single_diff_prefix(Xs, Ys, Iv, Found) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(Xs) andalso Xs =/= [])) orelse (not (is_list(Ys) andalso Ys =/= []))) of
            true -> nil;
            false -> case (al_car(Xs) =:= al_car(Ys)) of
                true -> Iv1 = case (Found =:= nil orelse Found =:= []) of
                    true -> xao_intvars_del_syms(xao_collect_setq_vars(al_car(Xs), nil), Iv);
                    false -> Iv
                end,
                xao_find_single_diff_prefix(al_cdr(Xs), al_cdr(Ys), Iv1, Found);
                false -> case (not (Found =:= nil orelse Found =:= [])) of
                    true -> nil;
                    false -> xao_find_single_diff_prefix(al_cdr(Xs), al_cdr(Ys), Iv, al_vec([al_car(Xs), al_car(Ys), Iv]))
                end
            end
        end
    end.

%% Find the single differing binding RHS while invalidating type facts for earlier binding setqs.
xao_find_single_bind_diff_iv(B1, B2, Iv, Found) ->
    case ((B1 =:= nil orelse B1 =:= []) andalso (B2 =:= nil orelse B2 =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(B1) andalso B1 =/= [])) orelse (not (is_list(B2) andalso B2 =/= []))) of
            true -> nil;
            false -> P1 = al_car(B1),
            P2 = al_car(B2),
            case (not ((is_list(P1) andalso P1 =/= []) andalso
                (is_list(P2) andalso P2 =/= []) andalso
                al_truthy(xao_list_len_eq(P1, 2)) andalso
                al_truthy(xao_list_len_eq(P2, 2)) andalso
                (al_car(P1) =:= al_car(P2)))) of
                true -> nil;
                false -> case (al_car(al_cdr(P1)) =:= al_car(al_cdr(P2))) of
                    true -> Iv1 = case (Found =:= nil orelse Found =:= []) of
                        true -> xao_intvars_del_syms(xao_collect_setq_vars(al_car(al_cdr(P1)), nil), Iv);
                        false -> Iv
                    end,
                    xao_find_single_bind_diff_iv(al_cdr(B1), al_cdr(B2), Iv1, Found);
                    false -> case (not (Found =:= nil orelse Found =:= [])) of
                        true -> nil;
                        false -> xao_find_single_bind_diff_iv(
                            al_cdr(B1),
                            al_cdr(B2),
                            Iv,
                            al_vec([al_car(al_cdr(P1)), al_car(al_cdr(P2)), Iv])
                        )
                    end
                end
            end
        end
    end.

%% Find the single differing let* binding RHS while tracking sequential shadowing and setq invalidation.
xao_find_letstar_bind_diff(B1, B2, Shadow, Iv, Muts, Found) ->
    case ((B1 =:= nil orelse B1 =:= []) andalso (B2 =:= nil orelse B2 =:= [])) of
        true -> case (Found =:= nil orelse Found =:= []) of
            true -> nil;
            false -> al_cons(true, Found)
        end;
        false -> case ((not (is_list(B1) andalso B1 =/= [])) orelse (not (is_list(B2) andalso B2 =/= []))) of
            true -> nil;
            false -> P1 = al_car(B1),
            P2 = al_car(B2),
            case (not ((is_list(P1) andalso P1 =/= []) andalso
                (is_list(P2) andalso P2 =/= []) andalso
                al_truthy(xao_list_len_eq(P1, 2)) andalso
                al_truthy(xao_list_len_eq(P2, 2)) andalso
                (al_car(P1) =:= al_car(P2)))) of
                true -> nil;
                false -> case (al_car(al_cdr(P1)) =:= al_car(al_cdr(P2))) of
                    true -> Vs = xao_bind_var_sym(P1),
                    Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                        true -> Shadow;
                        false -> al_put(Shadow, Vs, true)
                    end,
                    Iv0 = xao_intvars_del_syms(xao_collect_setq_vars(al_car(al_cdr(P1)), nil), Iv),
                    Iv1 = xao_intvars_del_syms(Muts, xao_bind_update_intvars(P1, Shadow, Iv0)),
                    xao_find_letstar_bind_diff(al_cdr(B1), al_cdr(B2), Sh1, Iv1, Muts, Found);
                    false -> case (not (Found =:= nil orelse Found =:= [])) of
                        true -> nil;
                        false -> Rec = al_vec([al_car(al_cdr(P1)), al_car(al_cdr(P2)), Shadow, Iv]),
                        xao_find_letstar_bind_diff(al_cdr(B1), al_cdr(B2), Shadow, Iv, Muts, Rec)
                    end
                end
            end
        end
    end.

%% Compute the shadow and type environments active in a let* body after all sequential bindings.
xao_letstar_final_envs(Binds, Shadow, Iv, Muts) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, Shadow, Iv};
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                true -> Shadow;
                false -> al_put(Shadow, Vs, true)
            end,
            Iv0 = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xao_intvars_del_syms(xao_collect_setq_vars(al_car(al_cdr(B)), nil), Iv);
                false -> Iv
            end,
            Iv1 = xao_intvars_del_syms(Muts, xao_bind_update_intvars(B, Shadow, Iv0)),
            xao_letstar_final_envs(al_cdr(Binds), Sh1, Iv1, Muts)
    end.

%% Collect all variables mutated by setq inside the RHS expressions of a binding list.
xao_binds_rhs_setq_syms(Binds, Acc) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> Acc;
        false ->
            B = al_car(Binds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xao_binds_rhs_setq_syms(al_cdr(Binds), xao_collect_setq_vars(al_car(al_cdr(B)), Acc));
                false -> xao_binds_rhs_setq_syms(al_cdr(Binds), Acc)
            end
    end.

%% Zero-trust congruence step verifier locating the single rewritten subterm across scoping and control forms.
xao_verify_one_step_ctx(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars) ->
    case (From =:= To) of
        true -> nil;
        false -> case al_truthy(xao_verify_root_step(From, To, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars)) of
            true -> true;
            false -> case (not ((is_list(From) andalso From =/= []) andalso
                (is_list(To) andalso To =/= []) andalso
                al_truthy(xao_proper_list_p(From)) andalso
                al_truthy(xao_proper_list_p(To)) andalso
                is_atom(al_car(From)) andalso
                (al_car(From) =:= al_car(To)))) of
                true -> nil;
                false -> Hd = al_car(From),
                case (Hd =:= quote) of
                    true -> nil;
                    false -> case (Hd =:= defvar) of
                        true -> nil;
                        false -> case (Hd =:= '->>') of
                            true -> nil;
                            false -> case ((Hd =:= future) andalso
                                al_truthy(xao_list_len_eq(From, 2)) andalso
                                al_truthy(xao_list_len_eq(To, 2))) of
                                true -> xao_verify_one_step_ctx(
                                    al_car(al_cdr(From)),
                                    al_car(al_cdr(To)),
                                    RuleName,
                                    Dir,
                                    LawMap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars
                                );
                                false -> case (((Hd =:= 'let') orelse (Hd =:= 'par-let')) andalso
                                    (xao_proper_list_len(From) >= 3) andalso
                                    al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                    true -> B1 = al_car(al_cdr(From)),
                                    B2 = al_car(al_cdr(To)),
                                    Body1 = al_cdr(al_cdr(From)),
                                    Body2 = al_cdr(al_cdr(To)),
                                    case (B1 =:= B2) of
                                        true -> case (not al_truthy(xao_proper_list_p(B1))) of
                                            true -> nil;
                                            false ->
                                                Muts = xao_collect_setq_vars_list(Body1, xao_binds_rhs_setq_syms(B1, nil)),
                                                Iv0 = xao_intvars_del_syms(Muts, IntVars),
                                                {values, Bsh, Biv0} = xao_let_update_envs(B1, Shadow, Iv0, Shadow, Iv0),
                                                Biv = xao_intvars_del_syms(Muts, Biv0),
                                                D = xao_find_single_diff_prefix(Body1, Body2, Biv, nil),
                                                case (not (D =:= nil orelse D =:= [])) of
                                                    true ->
                                                        begin
                                                            Rec = al_cdr(D),
                                                            xao_verify_one_step_ctx(
                                                                al_at(Rec, 0),
                                                                al_at(Rec, 1),
                                                                RuleName,
                                                                Dir,
                                                                LawMap,
                                                                ImpureFns,
                                                                Bsh,
                                                                al_at(Rec, 2)
                                                            )
                                                        end;
                                                    false -> nil
                                                end
                                        end;
                                        false -> case (Body1 =:= Body2) of
                                            true -> Muts_1 = xao_collect_setq_vars_list(Body1, xao_binds_rhs_setq_syms(B1, nil)),
                                            Iv0_1 = xao_intvars_del_syms(Muts_1, IntVars),
                                            D_1 = xao_find_single_bind_diff_iv(B1, B2, Iv0_1, nil),
                                            case (not (D_1 =:= nil orelse D_1 =:= [])) of
                                                true ->
                                                    begin
                                                        Rec_1 = al_cdr(D_1),
                                                        xao_verify_one_step_ctx(
                                                            al_at(Rec_1, 0),
                                                            al_at(Rec_1, 1),
                                                            RuleName,
                                                            Dir,
                                                            LawMap,
                                                            ImpureFns,
                                                            Shadow,
                                                            al_at(Rec_1, 2)
                                                        )
                                                    end;
                                                false -> nil
                                            end;
                                            false -> nil
                                        end
                                    end;
                                    false -> case ((Hd =:= 'let*') andalso
                                        (xao_proper_list_len(From) >= 3) andalso
                                        al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                        true -> B1_1 = al_car(al_cdr(From)),
                                        B2_1 = al_car(al_cdr(To)),
                                        Body1_1 = al_cdr(al_cdr(From)),
                                        Body2_1 = al_cdr(al_cdr(To)),
                                        case (B1_1 =:= B2_1) of
                                            true -> case (not al_truthy(xao_proper_list_p(B1_1))) of
                                                true -> nil;
                                                false ->
                                                    Muts_2 = xao_collect_setq_vars_list(Body1_1, xao_binds_rhs_setq_syms(B1_1, nil)),
                                                    Iv0_2 = xao_intvars_del_syms(Muts_2, IntVars),
                                                    {values, Bsh_1, Biv_1} = xao_letstar_final_envs(B1_1, Shadow, Iv0_2, Muts_2),
                                                    D_2 = xao_find_single_diff_prefix(Body1_1, Body2_1, Biv_1, nil),
                                                    case (not (D_2 =:= nil orelse D_2 =:= [])) of
                                                        true ->
                                                            begin
                                                                Rec_2 = al_cdr(D_2),
                                                                xao_verify_one_step_ctx(
                                                                    al_at(Rec_2, 0),
                                                                    al_at(Rec_2, 1),
                                                                    RuleName,
                                                                    Dir,
                                                                    LawMap,
                                                                    ImpureFns,
                                                                    Bsh_1,
                                                                    al_at(Rec_2, 2)
                                                                )
                                                            end;
                                                        false -> nil
                                                    end
                                            end;
                                            false -> case (Body1_1 =:= Body2_1) of
                                                true -> Muts_3 = xao_collect_setq_vars_list(Body1_1, xao_binds_rhs_setq_syms(B1_1, nil)),
                                                Iv0_3 = xao_intvars_del_syms(Muts_3, IntVars),
                                                D_3 = xao_find_letstar_bind_diff(B1_1, B2_1, Shadow, Iv0_3, Muts_3, nil),
                                                case (not (D_3 =:= nil orelse D_3 =:= [])) of
                                                    true ->
                                                        begin
                                                            Rec_3 = al_cdr(D_3),
                                                            xao_verify_one_step_ctx(
                                                                al_at(Rec_3, 0),
                                                                al_at(Rec_3, 1),
                                                                RuleName,
                                                                Dir,
                                                                LawMap,
                                                                ImpureFns,
                                                                al_at(Rec_3, 2),
                                                                al_at(Rec_3, 3)
                                                            )
                                                        end;
                                                    false -> nil
                                                end;
                                                false -> nil
                                            end
                                        end;
                                        false -> case ((Hd =:= lambda) andalso
                                            (xao_proper_list_len(From) >= 3) andalso
                                            al_truthy(xao_list_len_eq(From, xao_proper_list_len(To))) andalso
                                            (al_car(al_cdr(From)) =:= al_car(al_cdr(To))) andalso
                                            al_truthy(xao_proper_list_p(al_car(al_cdr(From))))) of
                                            true -> Psh = xao_shadow_add_params(al_car(al_cdr(From)), Shadow),
                                            Muts_4 = xao_collect_setq_vars_list(al_cdr(al_cdr(From)), nil),
                                            Piv = xao_intvars_del_syms(Muts_4, xao_intvars_del_params(al_car(al_cdr(From)), IntVars)),
                                            D_4 = xao_find_single_diff_prefix(al_cdr(al_cdr(From)), al_cdr(al_cdr(To)), Piv, nil),
                                            case (not (D_4 =:= nil orelse D_4 =:= [])) of
                                                true ->
                                                    begin
                                                        Rec_4 = al_cdr(D_4),
                                                        xao_verify_one_step_ctx(
                                                            al_at(Rec_4, 0),
                                                            al_at(Rec_4, 1),
                                                            RuleName,
                                                            Dir,
                                                            LawMap,
                                                            ImpureFns,
                                                            Psh,
                                                            al_at(Rec_4, 2)
                                                        )
                                                    end;
                                                false -> nil
                                            end;
                                            false -> case (((Hd =:= 'mv-let') orelse (Hd =:= bind)) andalso
                                                (xao_proper_list_len(From) >= 4) andalso
                                                al_truthy(xao_list_len_eq(From, xao_proper_list_len(To))) andalso
                                                (al_car(al_cdr(From)) =:= al_car(al_cdr(To))) andalso
                                                al_truthy(xao_proper_list_p(al_car(al_cdr(From))))) of
                                                true -> Rhs1 = al_nth(2, From),
                                                Rhs2 = al_nth(2, To),
                                                Body1_2 = al_cdr(al_cdr(al_cdr(From))),
                                                Body2_2 = al_cdr(al_cdr(al_cdr(To))),
                                                case (Body1_2 =:= Body2_2) of
                                                    true -> xao_verify_one_step_ctx(Rhs1, Rhs2, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars);
                                                    false -> case (Rhs1 =:= Rhs2) of
                                                        true -> Bsh_2 = xao_shadow_add_params(al_car(al_cdr(From)), Shadow),
                                                        Iv0_4 = xao_intvars_del_syms(xao_collect_setq_vars(Rhs1, nil), IntVars),
                                                        Biv_2 = xao_intvars_del_params(al_car(al_cdr(From)), Iv0_4),
                                                        D_5 = xao_find_single_diff_prefix(Body1_2, Body2_2, Biv_2, nil),
                                                        case (not (D_5 =:= nil orelse D_5 =:= [])) of
                                                            true ->
                                                                begin
                                                                    Rec_5 = al_cdr(D_5),
                                                                    xao_verify_one_step_ctx(
                                                                        al_at(Rec_5, 0),
                                                                        al_at(Rec_5, 1),
                                                                        RuleName,
                                                                        Dir,
                                                                        LawMap,
                                                                        ImpureFns,
                                                                        Bsh_2,
                                                                        al_at(Rec_5, 2)
                                                                    )
                                                                end;
                                                            false -> nil
                                                        end;
                                                        false -> nil
                                                    end
                                                end;
                                                false -> case ((Hd =:= 'case') andalso
                                                    (xao_proper_list_len(From) >= 2) andalso
                                                    al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                                    true -> S1 = al_car(al_cdr(From)),
                                                    S2 = al_car(al_cdr(To)),
                                                    Cs1 = al_cdr(al_cdr(From)),
                                                    Cs2 = al_cdr(al_cdr(To)),
                                                    case (Cs1 =:= Cs2) of
                                                        true -> xao_verify_one_step_ctx(S1, S2, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars);
                                                        false -> case (S1 =:= S2) of
                                                            true -> D_6 = xao_find_single_diff_loop(Cs1, Cs2, nil),
                                                            case (D_6 =:= nil orelse D_6 =:= []) of
                                                                true -> nil;
                                                                false ->
                                                                    C1 = al_car(al_cdr(D_6)),
                                                                    C2 = al_cdr(al_cdr(D_6)),
                                                                    case (not ((is_list(C1) andalso C1 =/= []) andalso
                                                                        (is_list(C2) andalso C2 =/= []) andalso
                                                                        al_truthy(xao_proper_list_p(C1)) andalso
                                                                        al_truthy(xao_proper_list_p(C2)) andalso
                                                                        al_pairp(al_cdr(C1)) andalso
                                                                        al_pairp(al_cdr(C2)) andalso
                                                                        (al_car(C1) =:= al_car(C2)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Iv0_5 = xao_intvars_del_syms(xao_collect_setq_vars(S1, nil), IntVars),
                                                                            Db = xao_find_single_diff_prefix(al_cdr(C1), al_cdr(C2), Iv0_5, nil),
                                                                            case (not (Db =:= nil orelse Db =:= [])) of
                                                                                true ->
                                                                                    begin
                                                                                        Rec_6 = al_cdr(Db),
                                                                                        xao_verify_one_step_ctx(
                                                                                            al_at(Rec_6, 0),
                                                                                            al_at(Rec_6, 1),
                                                                                            RuleName,
                                                                                            Dir,
                                                                                            LawMap,
                                                                                            ImpureFns,
                                                                                            Shadow,
                                                                                            al_at(Rec_6, 2)
                                                                                        )
                                                                                    end;
                                                                                false -> nil
                                                                            end
                                                                    end
                                                            end;
                                                            false -> nil
                                                        end
                                                    end;
                                                    false -> case (((Hd =:= match) orelse (Hd =:= 'recv-match')) andalso
                                                        (xao_proper_list_len(From) >= case (Hd =:= match) of
                                                            true -> 2;
                                                            false -> 1
                                                        end) andalso
                                                        al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                                        true -> IsM = (Hd =:= match),
                                                        S1_1 = case al_truthy(IsM) of
                                                            true -> al_car(al_cdr(From));
                                                            false -> nil
                                                        end,
                                                        S2_1 = case al_truthy(IsM) of
                                                            true -> al_car(al_cdr(To));
                                                            false -> nil
                                                        end,
                                                        Cs1_1 = case al_truthy(IsM) of
                                                            true -> al_cdr(al_cdr(From));
                                                            false -> al_cdr(From)
                                                        end,
                                                        Cs2_1 = case al_truthy(IsM) of
                                                            true -> al_cdr(al_cdr(To));
                                                            false -> al_cdr(To)
                                                        end,
                                                        case (al_truthy(IsM) andalso (Cs1_1 =:= Cs2_1)) of
                                                            true -> xao_verify_one_step_ctx(S1_1, S2_1, RuleName, Dir, LawMap, ImpureFns, Shadow, IntVars);
                                                            false -> case ((not al_truthy(IsM)) orelse (S1_1 =:= S2_1)) of
                                                                true -> D_7 = xao_find_single_diff_loop(Cs1_1, Cs2_1, nil),
                                                                case (D_7 =:= nil orelse D_7 =:= []) of
                                                                    true -> nil;
                                                                    false ->
                                                                        C1_1 = al_car(al_cdr(D_7)),
                                                                        C2_1 = al_cdr(al_cdr(D_7)),
                                                                        case (not ((is_list(C1_1) andalso C1_1 =/= []) andalso
                                                                            (is_list(C2_1) andalso C2_1 =/= []) andalso
                                                                            al_truthy(xao_proper_list_p(C1_1)) andalso
                                                                            al_truthy(xao_proper_list_p(C2_1)) andalso
                                                                            al_pairp(al_cdr(C1_1)) andalso
                                                                            al_pairp(al_cdr(C2_1)))) of
                                                                            true -> nil;
                                                                            false -> case ((not al_truthy(IsM)) andalso
                                                                                al_pairp(al_car(C1_1)) andalso
                                                                                al_pairp(al_car(C2_1)) andalso
                                                                                is_atom(al_car(al_car(C1_1))) andalso
                                                                                (string:lowercase(al_str(al_car(al_car(C1_1)))) =:= ":after") andalso
                                                                                (al_car(al_car(C1_1)) =:= al_car(al_car(C2_1)))) of
                                                                                true -> A1 = al_car(C1_1),
                                                                                A2 = al_car(C2_1),
                                                                                case ((al_cdr(C1_1) =:= al_cdr(C2_1)) andalso
                                                                                    al_pairp(al_cdr(A1)) andalso
                                                                                    al_pairp(al_cdr(A2)) andalso
                                                                                    (al_cdr(al_cdr(A1)) =:= al_cdr(al_cdr(A2)))) of
                                                                                    true -> xao_verify_one_step_ctx(
                                                                                        al_car(al_cdr(A1)),
                                                                                        al_car(al_cdr(A2)),
                                                                                        RuleName,
                                                                                        Dir,
                                                                                        LawMap,
                                                                                        ImpureFns,
                                                                                        Shadow,
                                                                                        IntVars
                                                                                    );
                                                                                    false -> case (A1 =:= A2) of
                                                                                        true -> Iv0_6 = xao_intvars_del_syms(xao_collect_setq_vars_list(al_cdr(A1), nil), IntVars),
                                                                                        Db_1 = xao_find_single_diff_prefix(al_cdr(C1_1), al_cdr(C2_1), Iv0_6, nil),
                                                                                        case (not (Db_1 =:= nil orelse Db_1 =:= [])) of
                                                                                            true ->
                                                                                                begin
                                                                                                    Rec_7 = al_cdr(Db_1),
                                                                                                    xao_verify_one_step_ctx(
                                                                                                        al_at(Rec_7, 0),
                                                                                                        al_at(Rec_7, 1),
                                                                                                        RuleName,
                                                                                                        Dir,
                                                                                                        LawMap,
                                                                                                        ImpureFns,
                                                                                                        Shadow,
                                                                                                        al_at(Rec_7, 2)
                                                                                                    )
                                                                                                end;
                                                                                            false -> nil
                                                                                        end;
                                                                                        false -> nil
                                                                                    end
                                                                                end;
                                                                                false -> case (not (al_car(C1_1) =:= al_car(C2_1))) of
                                                                                    true -> nil;
                                                                                    false -> Pvars = xao_collect_match_pat_vars(al_car(C1_1), nil),
                                                                                    Csh = xao_shadow_add_syms(Pvars, Shadow),
                                                                                    Iv0_7 = case al_truthy(IsM) of
                                                                                        true -> xao_intvars_del_syms(xao_collect_setq_vars(S1_1, nil), IntVars);
                                                                                        false -> IntVars
                                                                                    end,
                                                                                    Civ = xao_intvars_del_syms(Pvars, Iv0_7),
                                                                                    Db_2 = xao_find_single_diff_prefix(al_cdr(C1_1), al_cdr(C2_1), Civ, nil),
                                                                                    case (not (Db_2 =:= nil orelse Db_2 =:= [])) of
                                                                                        true ->
                                                                                            case (not (is_atom(al_car(al_at(al_cdr(Db_2), 0))) andalso
                                                                                                (string:lowercase(al_str(al_car(al_at(al_cdr(Db_2), 0)))) =:= ":when"))) of
                                                                                                true ->
                                                                                                    begin
                                                                                                        Rec_8 = al_cdr(Db_2),
                                                                                                        xao_verify_one_step_ctx(
                                                                                                            al_at(Rec_8, 0),
                                                                                                            al_at(Rec_8, 1),
                                                                                                            RuleName,
                                                                                                            Dir,
                                                                                                            LawMap,
                                                                                                            ImpureFns,
                                                                                                            Csh,
                                                                                                            al_at(Rec_8, 2)
                                                                                                        )
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                end;
                                                                false -> nil
                                                            end
                                                        end;
                                                        false -> case ((Hd =:= 'cond') andalso al_truthy(xao_list_len_eq(From, xao_proper_list_len(To)))) of
                                                            true -> D_8 = xao_find_single_diff_prefix(al_cdr(From), al_cdr(To), IntVars, nil),
                                                            case (D_8 =:= nil orelse D_8 =:= []) of
                                                                true -> nil;
                                                                false ->
                                                                    Drec = al_cdr(D_8),
                                                                    C1_2 = al_at(Drec, 0),
                                                                    C2_2 = al_at(Drec, 1),
                                                                    Iv0_8 = al_at(Drec, 2),
                                                                    case (not ((is_list(C1_2) andalso C1_2 =/= []) andalso
                                                                        (is_list(C2_2) andalso C2_2 =/= []) andalso
                                                                        al_truthy(xao_proper_list_p(C1_2)) andalso
                                                                        al_truthy(xao_proper_list_p(C2_2)) andalso
                                                                        al_truthy(xao_list_len_eq(C1_2, xao_proper_list_len(C2_2))))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Dc = xao_find_single_diff_prefix(C1_2, C2_2, Iv0_8, nil),
                                                                            case (Dc =:= nil orelse Dc =:= []) of
                                                                                true -> nil;
                                                                                false ->
                                                                                    Crec = al_cdr(Dc),
                                                                                    case ((al_at(Crec, 0) =:= al_car(C1_2)) andalso
                                                                                        ((al_car(C1_2) =:= 'else') orelse (al_car(C1_2) =:= true))) of
                                                                                        true -> nil;
                                                                                        false ->
                                                                                            xao_verify_one_step_ctx(
                                                                                                al_at(Crec, 0),
                                                                                                al_at(Crec, 1),
                                                                                                RuleName,
                                                                                                Dir,
                                                                                                LawMap,
                                                                                                ImpureFns,
                                                                                                Shadow,
                                                                                                al_at(Crec, 2)
                                                                                            )
                                                                                    end
                                                                            end
                                                                    end
                                                            end;
                                                            false -> case (Hd =:= while) of
                                                                true -> IvW = xao_intvars_del_syms(xao_collect_setq_vars_list(al_cdr(From), nil), IntVars),
                                                                D_9 = xao_find_single_diff_loop(al_cdr(From), al_cdr(To), nil),
                                                                case (not (D_9 =:= nil orelse D_9 =:= [])) of
                                                                    true ->
                                                                        xao_verify_one_step_ctx(
                                                                            al_car(al_cdr(D_9)),
                                                                            al_cdr(al_cdr(D_9)),
                                                                            RuleName,
                                                                            Dir,
                                                                            LawMap,
                                                                            ImpureFns,
                                                                            Shadow,
                                                                            IvW
                                                                        );
                                                                    false -> nil
                                                                end;
                                                                false -> case ((Hd =:= setq) andalso
                                                                    al_truthy(xao_list_len_eq(From, 3)) andalso
                                                                    al_truthy(xao_list_len_eq(To, 3)) andalso
                                                                    (al_car(al_cdr(From)) =:= al_car(al_cdr(To)))) of
                                                                    true -> xao_verify_one_step_ctx(
                                                                        al_nth(2, From),
                                                                        al_nth(2, To),
                                                                        RuleName,
                                                                        Dir,
                                                                        LawMap,
                                                                        ImpureFns,
                                                                        Shadow,
                                                                        IntVars
                                                                    );
                                                                    false -> D_10 = xao_find_single_diff_prefix(al_cdr(From), al_cdr(To), IntVars, nil),
                                                                    case (not (D_10 =:= nil orelse D_10 =:= [])) of
                                                                        true ->
                                                                            begin
                                                                                Rec_9 = al_cdr(D_10),
                                                                                xao_verify_one_step_ctx(
                                                                                    al_at(Rec_9, 0),
                                                                                    al_at(Rec_9, 1),
                                                                                    RuleName,
                                                                                    Dir,
                                                                                    LawMap,
                                                                                    ImpureFns,
                                                                                    Shadow,
                                                                                    al_at(Rec_9, 2)
                                                                                )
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
                        end
                    end
                end
            end
        end
    end.

%% Verify a single equational rewrite step under empty lexical shadow and type environments.
xao_verify_one_step(From, To, RuleName, Dir, LawMap, ImpureFns) ->
    xao_verify_one_step_ctx(From, To, RuleName, Dir, LawMap, ImpureFns, #{}, #{}).

%% Replay and verify a sequential chain of proof steps from source expression to target expression.
xao_verify_chain_loop(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars) ->
    xao_verify_chain_loop_k(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars, nil).

%% Chain verifier for a def body root of declared class k: a step is accepted by the ordinary verifier, or (k set) as a
%% narrowing step on the whole expression under the root exception; nothing below the root may narrow.
xao_verify_chain_loop_k(Cur, Target, Steps, LawMap, ImpureFns, Shadow, IntVars, K) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> (Cur =:= Target);
        false ->
            St = al_car(Steps),
            Sfrom = al_nth(0, St),
            Sto = al_nth(1, St),
            Srule = al_nth(2, St),
            Sdir = al_nth(3, St),
            case (not (Cur =:= Sfrom)) of
                true -> nil;
                false -> case (not (al_truthy(xao_verify_one_step_ctx(Sfrom, Sto, Srule, Sdir, LawMap, ImpureFns, Shadow, IntVars)) orelse
                    ((not (K =:= nil orelse K =:= [])) andalso
                        al_truthy(xao_verify_root_step_k(Sfrom, Sto, Srule, Sdir, LawMap, ImpureFns, Shadow, IntVars, K))))) of
                    true -> nil;
                    false -> xao_verify_chain_loop_k(Sto, Target, al_cdr(Steps), LawMap, ImpureFns, Shadow, IntVars, K)
                end
            end
    end.

%% Independently verify an entire e-graph proof certificate under a lexical shadow and type context.
xao_verify_rewrite_ctx(OrigExpr, OptExpr, ProofSteps, Laws, ImpureFns, Shadow, IntVars) ->
    case (ProofSteps =:= nil orelse ProofSteps =:= []) of
        true -> (OrigExpr =:= OptExpr);
        false ->
            LawMap = xao_build_law_map(Laws),
            xao_verify_chain_loop(OrigExpr, OptExpr, ProofSteps, LawMap, ImpureFns, Shadow, IntVars)
    end.

%% Independently verify an equational proof certificate with an interprocedural impure-function map.
xao_verify_rewrite_with(OrigExpr, OptExpr, ProofSteps, Laws, ImpureFns) ->
    xao_verify_rewrite_ctx(OrigExpr, OptExpr, ProofSteps, Laws, ImpureFns, #{}, #{}).

%% Independently verify an equational proof certificate under default empty environments.
xao_verify_rewrite(OrigExpr, OptExpr, ProofSteps, Laws) ->
    xao_verify_rewrite_ctx(OrigExpr, OptExpr, ProofSteps, Laws, nil, #{}, #{}).

%% Construct an empty 8-slot HAMT-backed e-graph state vector.
xao_eg_empty() ->
    al_vec([0, #{}, #{}, #{}, #{}, nil, #{}, #{}]).

%% Return the next fresh e-node ID counter from an e-graph.
% -spec xao_eg_next(list()) -> integer().
xao_eg_next(Eg) ->
    al_at(Eg, 0).

%% Return the union-find parent HAMT from an e-graph.
% -spec xao_eg_uf(list()) -> xao_int_map().
xao_eg_uf(Eg) ->
    al_at(Eg, 1).

%% Return the node-ID to node-data HAMT from an e-graph.
% -spec xao_eg_raw(list()) -> xao_raw_table().
xao_eg_raw(Eg) ->
    al_at(Eg, 2).

%% Return the canonical e-node hash-consing HAMT from an e-graph.
% -spec xao_eg_hcons(list()) -> xao_hcons_map().
xao_eg_hcons(Eg) ->
    al_at(Eg, 3).

%% Return the root class-ID to member node-ID list HAMT from an e-graph.
% -spec xao_eg_classes(list()) -> xao_class_map().
xao_eg_classes(Eg) ->
    al_at(Eg, 4).

%% Return the accumulated proof-edge list recording every union and congruence merge.
% -spec xao_eg_pedges(list()) -> list(list()).
xao_eg_pedges(Eg) ->
    al_at(Eg, 5).

%% Return the HAMT of node IDs marked reduced by directional rewrites (for extraction tie-breaking).
% -spec xao_eg_reduced(list()) -> xao_int_set().
xao_eg_reduced(Eg) ->
    al_at(Eg, 6).

%% Return the operator-indexed HAMT mapping op symbols to canonical node IDs for fast e-matching.
% -spec xao_eg_opnids(list()) -> xao_opnids_map().
xao_eg_opnids(Eg) ->
    al_at(Eg, 7).

%% Return the (leaf ...) or (app op args) e-node shape from a node-data record.
% -spec xao_nd_enode(list()) -> any().
xao_nd_enode(Nd) ->
    al_at(Nd, 0).

%% Return the concrete representative S-expression stored in a node-data record.
% -spec xao_nd_expr(list()) -> any().
xao_nd_expr(Nd) ->
    al_at(Nd, 1).

%% Return the cached AST size stored in a node-data record.
% -spec xao_nd_size(list()) -> integer().
xao_nd_size(Nd) ->
    al_at(Nd, 2).

%% Return the cached purity flag stored in a node-data record.
% -spec xao_nd_pure(list()) -> any().
xao_nd_pure(Nd) ->
    al_at(Nd, 3).

%% Follow union-find parent links in the HAMT to find an e-class's canonical root ID.
% -spec xao_find(integer(), xao_int_map()) -> integer().
xao_find(Cid, Uf) ->
    Par = maps:get(Cid, Uf, nil),
    case (Par =:= nil orelse Par =:= []) of
        true -> Cid;
        false -> xao_find(Par, Uf)
    end.

%% Inline fast-path exact list-length check for arities 0..3 (falling back to `xao-list-len-eq`) used heavily during e-matching.
% -spec xao_list_len_eq_fast(any(), integer()) -> boolean().
xao_list_len_eq_fast(Xs, N) ->
    case (N =:= 2) of
        true -> ((is_list(Xs) andalso Xs =/= []) andalso
            al_pairp(al_cdr(Xs)) andalso
            al_null(al_cdr(al_cdr(Xs))));
        false -> case (N =:= 1) of
            true -> ((is_list(Xs) andalso Xs =/= []) andalso al_null(al_cdr(Xs)));
            false -> case (N =:= 3) of
                true -> ((is_list(Xs) andalso Xs =/= []) andalso
                    al_pairp(al_cdr(Xs)) andalso
                    al_pairp(al_cdr(al_cdr(Xs))) andalso
                    al_null(al_cdr(al_cdr(al_cdr(Xs)))));
                false -> case (N =:= 0) of
                    true -> (Xs =:= nil orelse Xs =:= []);
                    false -> xao_list_len_eq(Xs, N)
                end
            end
        end
    end.

%% Return true when every e-class ID in `args` is already a union-find root, letting e-node canonicalization skip list allocation.
% -spec xao_canon_args_same_p(xao_int_list(), xao_int_map()) -> boolean().
xao_canon_args_same_p(Args, Uf) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case (not maps:is_key(al_car(Args), Uf)) of
            true -> xao_canon_args_same_p(al_cdr(Args), Uf);
            false -> nil
        end
    end.

%% Canonicalize a list of child e-node IDs via union-find lookup.
% -spec xao_canon_args_loop(xao_int_list(), xao_int_map(), xao_int_list()) -> xao_int_list().
xao_canon_args_loop(Args, Uf, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_canon_args_loop(al_cdr(Args), Uf, al_cons(xao_find(al_car(Args), Uf), Acc))
    end.

%% Canonicalize an e-node's child IDs for hash-cons lookup.
% -spec xao_canon_enode(any(), xao_int_map()) -> any().
xao_canon_enode(Enode, Uf) ->
    case (al_car(Enode) =:= leaf) of
        true -> Enode;
        false ->
            Args = al_car(al_cdr(al_cdr(Enode))),
            case ((al_len(Uf) =:= 0) orelse al_truthy(xao_canon_args_same_p(Args, Uf))) of
                true -> Enode;
                false -> [app, al_car(al_cdr(Enode)), xao_canon_args_loop(Args, Uf, nil)]
            end
    end.

%% Reconstruct argument expressions, total AST size, and combined purity from child node IDs.
% -spec xao_build_expr_args(xao_int_list(), xao_raw_table(), list(any()), integer(), any()) -> {values, list(any()), integer(), any()}.
xao_build_expr_args(Cids, Rawtbl, AccExprs, AccSz, AllPure) ->
    case (Cids =:= nil orelse Cids =:= []) of
        true -> {values, lists:reverse(AccExprs), AccSz, AllPure};
        false ->
            Nd = maps:get(al_car(Cids), Rawtbl, nil),
            Nsz = xao_nd_size(Nd),
            Np = xao_nd_pure(Nd),
            NextSz = case ((AccSz < 0) orelse (Nsz < 0)) of
                true -> -1;
                false -> al_wrap((AccSz + Nsz))
            end,
            NextP = case ((AllPure =:= nil orelse AllPure =:= []) orelse (Np =:= nil orelse Np =:= [])) of
                true -> nil;
                false -> case ((AllPure =:= lazy) orelse (Np =:= lazy)) of
                    true -> lazy;
                    false -> true
                end
            end,
            xao_build_expr_args(al_cdr(Cids), Rawtbl, al_cons(xao_nd_expr(Nd), AccExprs), NextSz, NextP)
    end.

%% Build a node-data vector (enode, concrete expr, AST size, purity) for a newly interned e-node.
% -spec xao_enode_to_ndata(any(), xao_raw_table(), any(), xao_shadow_set()) -> list().
xao_enode_to_ndata(Enode, Rawtbl, ImpureFns, Shadow) ->
    case (al_car(Enode) =:= leaf) of
        true ->
            V = al_cdr(Enode),
            case (not (is_list(V) andalso V =/= [])) of
                true -> al_vec([Enode, V, 1, true]);
                false -> al_vec([Enode, V, -1, lazy])
            end;
        false ->
            Op = al_nth(1, Enode),
            Cids = al_nth(2, Enode),
            {values, Aexprs, Asz, Apure} = xao_build_expr_args(Cids, Rawtbl, nil, 1, true),
            Expr = al_cons(Op, Aexprs),
            OpPure = case (not (Apure =:= nil orelse Apure =:= [])) of
                true ->
                    case (not maps:is_key(Op, Shadow)) of
                        true ->
                            case (not ((not (ImpureFns =:= nil orelse ImpureFns =:= [])) andalso maps:is_key(Op, ImpureFns))) of
                                true ->
                                    case xao_pure_op_p(Op) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case ((Op =:= '/') orelse (Op =:= mod)) of
                                                true ->
                                                    case al_truthy(xao_list_len_eq_fast(Aexprs, 2)) of
                                                        true ->
                                                            xao_nonzero_int_lit_p(al_car(al_cdr(Aexprs)));
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Pure = case al_truthy(OpPure) of
                true -> Apure;
                false -> nil
            end,
            al_vec([Enode, Expr, Asz, Pure])
    end.

%% Register a newly interned operator application node ID in the op-indexed HAMT.
% -spec xao_add_opnid(atom(), integer(), xao_opnids_map()) -> xao_opnids_map().
xao_add_opnid(Op, Nid, OpNids) ->
    Old = al_map_get_or(OpNids, Op, nil),
    al_put(OpNids, Op, al_cons(Nid, Old)).

%% Linear-map variant registering an operator node ID during congruence-closure rebuild.
% -spec xao_add_opnid_lin(atom(), integer(), xao_uniq_opnids_map()) -> xao_uniq_opnids_map().
xao_add_opnid_lin(Op, Nid, OpNids) ->
    Old = al_map_get_or(OpNids, Op, nil),
    al_put(OpNids, Op, al_cons(Nid, Old)).

%% Allocate a new e-node ID and singleton e-class when hash-consing finds no canonical match.
% -spec xao_intern_fresh(any(), any(), list(), any(), xao_shadow_set()) -> {values, integer(), list()}.
xao_intern_fresh(Enode, Cn, Eg, ImpureFns, Shadow) ->
    Nid = xao_eg_next(Eg),
    Nd = xao_enode_to_ndata(Enode, xao_eg_raw(Eg), ImpureFns, Shadow),
    Nraw = al_put(xao_eg_raw(Eg), Nid, Nd),
    Nhc = al_put(xao_eg_hcons(Eg), Cn, Nid),
    Ncls = al_put(xao_eg_classes(Eg), Nid, [Nid]),
    Nop = case (al_car(Enode) =:= app) of
        true -> xao_add_opnid(al_nth(1, Enode), Nid, xao_eg_opnids(Eg));
        false -> xao_eg_opnids(Eg)
    end,
    Neg = al_vec([
        al_wrap((Nid + 1)),
        xao_eg_uf(Eg),
        Nraw,
        Nhc,
        Ncls,
        xao_eg_pedges(Eg),
        xao_eg_reduced(Eg),
        Nop
    ]),
    {values, Nid, Neg}.

%% Reuse an existing hash-consed node ID, or link a congruent concrete term with a 'cong proof edge.
% -spec xao_intern_existing(any(), integer(), list(), any(), xao_shadow_set()) -> {values, integer(), list()}.
xao_intern_existing(Enode, Oldnid, Eg, ImpureFns, Shadow) ->
    case (al_car(Enode) =:= leaf) of
        true -> {values, Oldnid, Eg};
        false ->
            Rawtbl = xao_eg_raw(Eg),
            Oldnd = maps:get(Oldnid, Rawtbl, nil),
            case (xao_nd_enode(Oldnd) =:= Enode) of
                true -> {values, Oldnid, Eg};
                false ->
                    Nd = xao_enode_to_ndata(Enode, Rawtbl, ImpureFns, Shadow),
                    case (xao_nd_expr(Oldnd) =:= xao_nd_expr(Nd)) of
                        true -> {values, Oldnid, Eg};
                        false ->
                            Nid = xao_eg_next(Eg),
                            Uf = xao_eg_uf(Eg),
                            Root = xao_find(Oldnid, Uf),
                            Nuf = al_put(Uf, Nid, Root),
                            Nraw = al_put(Rawtbl, Nid, Nd),
                            Edge = al_vec([Nid, Oldnid, cong, nil, nil]),
                            Npf = al_cons(Edge, xao_eg_pedges(Eg)),
                            Neg = al_vec([
                                al_wrap((Nid + 1)),
                                Nuf,
                                Nraw,
                                xao_eg_hcons(Eg),
                                xao_eg_classes(Eg),
                                Npf,
                                xao_eg_reduced(Eg),
                                xao_eg_opnids(Eg)
                            ]),
                            {values, Nid, Neg}
                    end
            end
    end.

%% Hash-cons an e-node into the e-graph, recording a congruence proof edge when shapes differ.
% -spec xao_intern_raw(any(), list(), any(), xao_shadow_set()) -> {values, integer(), list()}.
xao_intern_raw(Enode, Eg, ImpureFns, Shadow) ->
    Cn = xao_canon_enode(Enode, xao_eg_uf(Eg)),
    Hit = al_map_get_or(xao_eg_hcons(Eg), Cn, -1),
    case (Hit >= 0) of
        true -> xao_intern_existing(Enode, Hit, Eg, ImpureFns, Shadow);
        false -> xao_intern_fresh(Enode, Cn, Eg, ImpureFns, Shadow)
    end.

%% Recognize scoping, control, quoting, and mutation forms kept as opaque leaves inside the e-graph.
xao_special_opaque_head_p(Sym) ->
    case Sym of
        quote -> true;
        quasiquote -> true;
        unquote -> true;
        'unquote-splicing' -> true;
        'let' -> true;
        'par-let' -> true;
        'let*' -> true;
        '->>' -> true;
        future -> true;
        lambda -> true;
        'mv-let' -> true;
        bind -> true;
        match -> true;
        'recv-match' -> true;
        'with-arena' -> true;
        module -> true;
        import -> true;
        'cond' -> true;
        'case' -> true;
        progn -> true;
        while -> true;
        'catch-return' -> true;
        'return-val' -> true;
        setq -> true;
        defvar -> true;
        _ -> nil
    end.

%% Recursively intern a list of argument expressions into the e-graph.
xao_add_expr_list(Args, Eg, ImpureFns, Shadow, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, lists:reverse(Acc), Eg};
        false ->
            {values, Cid, Eg1} = xao_add_expr(al_car(Args), Eg, ImpureFns, Shadow),
            xao_add_expr_list(al_cdr(Args), Eg1, ImpureFns, Shadow, al_cons(Cid, Acc))
    end.

%% Lower a concrete S-expression bottom-up into e-nodes, stopping at opaque or shadowed heads.
xao_add_expr(Expr, Eg, ImpureFns, Shadow) ->
    case ((not (is_list(Expr) andalso Expr =/= [])) orelse
        (not is_atom(al_car(Expr))) orelse
        (not al_truthy(xao_proper_list_p(Expr))) orelse
        al_truthy(xao_special_opaque_head_p(al_car(Expr))) orelse
        maps:is_key(al_car(Expr), Shadow)) of
        true -> xao_intern_raw(al_cons(leaf, Expr), Eg, ImpureFns, Shadow);
        false ->
            Op = al_car(Expr),
            Args = al_cdr(Expr),
            {values, Cids, Eg1} = xao_add_expr_list(Args, Eg, ImpureFns, Shadow, nil),
            xao_intern_raw([app, Op, Cids], Eg1, ImpureFns, Shadow)
    end.

%% Link distinct, already resolved roots without repeating union-find lookups. Keep the lowest root ID.
% -spec xao_union_roots(integer(), integer(), any(), list()) -> list().
xao_union_roots(R1, R2, Edge, Eg) ->
    Uf = xao_eg_uf(Eg),
    Nuf = case (R1 < R2) of
        true -> al_put(Uf, R2, R1);
        false -> al_put(Uf, R1, R2)
    end,
    Npf = al_cons(Edge, xao_eg_pedges(Eg)),
    al_vec([
        xao_eg_next(Eg),
        Nuf,
        xao_eg_raw(Eg),
        xao_eg_hcons(Eg),
        xao_eg_classes(Eg),
        Npf,
        xao_eg_reduced(Eg),
        xao_eg_opnids(Eg)
    ]).

%% Merge congruent nodes unless an earlier merge in the same batch already linked their roots.
% -spec xao_union(integer(), integer(), any(), list()) -> list().
xao_union(U, V, Edge, Eg) ->
    Uf = xao_eg_uf(Eg),
    R1 = xao_find(U, Uf),
    R2 = xao_find(V, Uf),
    case (R1 =:= R2) of
        true -> Eg;
        false -> xao_union_roots(R1, R2, Edge, Eg)
    end.

%% Congruence closure rebuild (HAMT-accelerated, 100% tail-recursive)
%% Compress all union-find parent pointers directly to their canonical roots after congruence closure.
% -spec xao_flatten_uf_loop(xao_int_list(), xao_int_map(), xao_uniq_int_map()) -> xao_uniq_int_map().
xao_flatten_uf_loop(Keys, Uf, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            R = xao_find(K, Uf),
            case (K =:= R) of
                true -> xao_flatten_uf_loop(al_cdr(Keys), Uf, Acc);
                false -> xao_flatten_uf_loop(al_cdr(Keys), Uf, al_put(Acc, K, R))
            end
    end.

%% Enqueue a congruence merge pair when two colliding canonical e-nodes belong to different classes.
% -spec xao_maybe_queue_merge(integer(), integer(), xao_int_map(), list({integer(), integer()})) -> list({integer(), integer()}).
xao_maybe_queue_merge(Kept, Dup, Uf, Merges) ->
    R1 = xao_find(Kept, Uf),
    R2 = xao_find(Dup, Uf),
    case (R1 =:= R2) of
        true -> Merges;
        false -> al_cons(al_cons(Kept, Dup), Merges)
    end.

%% Re-canonicalize old keys, propagating reduced flags and collecting collisions in the same order.
%% Resolving a previously resolved child is equivalent because unions only link roots.
% -spec xao_rebuild_scan_loop(list(any()), xao_hcons_map(), xao_int_map(), xao_uniq_hcons_map(), list({integer(), integer()}), xao_int_set()) -> {values, xao_hcons_map(), list({integer(), integer()}), xao_int_set()}.
xao_rebuild_scan_loop(Keys, Oldhc, Uf, Newhc, Merges, Red) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> {values, Newhc, Merges, Red};
        false ->
            K = al_car(Keys),
            Nid = maps:get(K, Oldhc, nil),
            Cn = xao_canon_enode(K, Uf),
            Hit = maps:get(Cn, Newhc, nil),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xao_rebuild_scan_loop(al_cdr(Keys), Oldhc, Uf, al_put(Newhc, Cn, Nid), Merges, Red);
                false -> case (Nid < Hit) of
                    true -> Newhc2 = al_put(Newhc, Cn, Nid),
                    Nred = case maps:is_key(Hit, Red) of
                        true -> al_put(Red, Nid, true);
                        false -> Red
                    end,
                    Nmerges = xao_maybe_queue_merge(Nid, Hit, Uf, Merges),
                    xao_rebuild_scan_loop(al_cdr(Keys), Oldhc, Uf, Newhc2, Nmerges, Nred);
                    false -> Nred_1 = case maps:is_key(Nid, Red) of
                        true -> al_put(Red, Hit, true);
                        false -> Red
                    end,
                    Nmerges_1 = xao_maybe_queue_merge(Hit, Nid, Uf, Merges),
                    xao_rebuild_scan_loop(al_cdr(Keys), Oldhc, Uf, Newhc, Nmerges_1, Nred_1)
                end
            end
    end.

%% Union every colliding node pair discovered during rebuild with an explicit 'cong proof edge.
% -spec xao_apply_cong_merges(list({integer(), integer()}), list()) -> list().
xao_apply_cong_merges(Merges, Eg) ->
    case (Merges =:= nil orelse Merges =:= []) of
        true -> Eg;
        false ->
            Mp = al_car(Merges),
            U = al_car(Mp),
            V = al_cdr(Mp),
            Edge = al_vec([U, V, cong, nil, nil]),
            Eg1 = xao_union(U, V, Edge, Eg),
            xao_apply_cong_merges(al_cdr(Merges), Eg1)
    end.

%% Rebuild class and operator buckets directly from canonical keys, keeping their member order.
% -spec xao_build_classes_loop(list(any()), xao_hcons_map(), xao_int_map(), xao_uniq_class_map(), xao_uniq_opnids_map()) -> {values, xao_class_map(), xao_opnids_map()}.
xao_build_classes_loop(Keys, Hc, Uf, Cls, Opnids) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> {values, Cls, Opnids};
        false ->
            K = al_car(Keys),
            Nid = maps:get(K, Hc, nil),
            Cid = xao_find(Nid, Uf),
            OldC = maps:get(Cid, Cls, nil),
            Ncls = al_put(Cls, Cid, al_cons(Nid, OldC)),
            Nop = case (al_car(K) =:= app) of
                true -> xao_add_opnid_lin(al_car(al_cdr(K)), Nid, Opnids);
                false -> Opnids
            end,
            xao_build_classes_loop(al_cdr(Keys), Hc, Uf, Ncls, Nop)
    end.

%% Restore e-graph hash-cons and congruence invariants iteratively until no new merges occur.
% -spec xao_rebuild(list()) -> list().
xao_rebuild(Eg) ->
    Uf = xao_eg_uf(Eg),
    Hc = xao_eg_hcons(Eg),
    Rawtbl = xao_eg_raw(Eg),
    {values, Newhc, Merges, Nred} = xao_rebuild_scan_loop(maps:keys(Hc), Hc, Uf, #{}, nil, xao_eg_reduced(Eg)),
    Eg1 = al_vec([
        xao_eg_next(Eg),
        Uf,
        Rawtbl,
        Newhc,
        xao_eg_classes(Eg),
        xao_eg_pedges(Eg),
        Nred,
        xao_eg_opnids(Eg)
    ]),
    case (not (Merges =:= nil orelse Merges =:= [])) of
        true -> xao_rebuild(xao_apply_cong_merges(Merges, Eg1));
        false ->
            Flatuf = xao_flatten_uf_loop(maps:keys(Uf), Uf, #{}),
            {values, Ncls, Nop} = xao_build_classes_loop(maps:keys(Newhc), Newhc, Flatuf, #{}, #{}),
            al_vec([xao_eg_next(Eg1), Flatuf, Rawtbl, Newhc, Ncls, xao_eg_pedges(Eg1), Nred, Nop])
    end.

%% E-matching (op-indexed via HAMT op-nids!)
%% Bind or unify a pattern variable against an e-class ID during e-matching.
% -spec xao_ematch_pvar(atom(), integer(), xao_sym_int_map()) -> list(xao_sym_int_map()).
xao_ematch_pvar(V, Cid, Env) ->
    Hit = maps:get(V, Env, nil),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> [al_put(Env, V, Cid)];
        false -> case (Hit =:= Cid) of
            true -> [Env];
            false -> nil
        end
    end.

%% Match a literal leaf pattern against an e-class via hash-cons lookup.
% -spec xao_ematch_plit(any(), integer(), xao_sym_int_map(), list()) -> list(xao_sym_int_map()).
xao_ematch_plit(Val, Cid, Env, Eg) ->
    Hit = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, Val), -1),
    case (Hit < 0) of
        true -> nil;
        false -> case (xao_find(Hit, xao_eg_uf(Eg)) =:= Cid) of
            true -> [Env];
            false -> nil
        end
    end.

%% Extend a list of partial match environments against one argument pattern and child e-class.
% -spec xao_ematch_arg_envs(any(), integer(), list(xao_sym_int_map()), list(), list(xao_sym_int_map())) -> list(xao_sym_int_map()).
xao_ematch_arg_envs(Pat, Cid, Envs, Eg, Acc) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> Acc;
        false ->
            Hits = xao_ematch_pat(Pat, Cid, al_car(Envs), Eg),
            xao_ematch_arg_envs(Pat, Cid, al_cdr(Envs), Eg, xao_rev_append(Hits, Acc))
    end.

%% E-match a sequence of argument patterns against an e-node's child e-classes.
% -spec xao_ematch_args(list(any()), xao_int_list(), list(xao_sym_int_map()), list()) -> list(xao_sym_int_map()).
xao_ematch_args(Pats, Cids, Envs, Eg) ->
    case ((Pats =:= nil orelse Pats =:= []) andalso (Cids =:= nil orelse Cids =:= [])) of
        true -> Envs;
        false -> case ((Pats =:= nil orelse Pats =:= []) orelse
            (Cids =:= nil orelse Cids =:= []) orelse
            (Envs =:= nil orelse Envs =:= [])) of
            true -> nil;
            false -> case al_null(al_cdr(Envs)) of
                true -> Pat = al_car(Pats),
                Tag = al_car(Pat),
                Env = al_car(Envs),
                Uf = xao_eg_uf(Eg),
                Rc = xao_find(al_car(Cids), Uf),
                case (Tag =:= pvar) of
                    true -> V = al_cdr(Pat),
                    Hit = maps:get(V, Env, nil),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xao_ematch_args(al_cdr(Pats), al_cdr(Cids), [al_put(Env, V, Rc)], Eg);
                        false -> case (Hit =:= Rc) of
                            true -> xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Envs, Eg);
                            false -> nil
                        end
                    end;
                    false -> case (Tag =:= plit) of
                        true -> Hit_1 = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, al_cdr(Pat)), -1),
                        case ((Hit_1 >= 0) andalso (xao_find(Hit_1, Uf) =:= Rc)) of
                            true -> xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Envs, Eg);
                            false -> nil
                        end;
                        false -> Nenvs = xao_ematch_pat(Pat, Rc, Env, Eg),
                        xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Nenvs, Eg)
                    end
                end;
                false -> Rc_1 = xao_find(al_car(Cids), xao_eg_uf(Eg)),
                Nenvs_1 = xao_ematch_arg_envs(al_car(Pats), Rc_1, Envs, Eg, nil),
                xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Nenvs_1, Eg)
            end
        end
    end.

%% Scan member e-nodes of an e-class matching a nested operator application pattern.
% -spec xao_ematch_app_nids(atom(), list(any()), integer(), xao_int_list(), xao_sym_int_map(), list(), list(xao_sym_int_map())) -> list(xao_sym_int_map()).
xao_ematch_app_nids(Op, Pargs, Parglen, Nids, Env, Eg, Acc) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Acc;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(maps:get(Nid, xao_eg_raw(Eg), nil)),
            case ((al_car(Enode) =:= app) andalso
                (al_nth(1, Enode) =:= Op) andalso
                al_truthy(xao_list_len_eq_fast(al_nth(2, Enode), Parglen))) of
                true ->
                    Hits = xao_ematch_args(Pargs, al_nth(2, Enode), [Env], Eg),
                    xao_ematch_app_nids(Op, Pargs, Parglen, al_cdr(Nids), Env, Eg, xao_rev_append(Hits, Acc));
                false -> xao_ematch_app_nids(Op, Pargs, Parglen, al_cdr(Nids), Env, Eg, Acc)
            end
    end.

%% E-match a compiled pattern node against an e-class, returning all consistent variable bindings.
% -spec xao_ematch_pat(any(), integer(), xao_sym_int_map(), list()) -> list(xao_sym_int_map()).
xao_ematch_pat(Pat, Cid, Env, Eg) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> xao_ematch_pvar(al_cdr(Pat), Cid, Env);
        false -> case (Tag =:= plit) of
            true -> xao_ematch_plit(al_cdr(Pat), Cid, Env, Eg);
            false -> case (Tag =:= papp) of
                true -> Op = al_nth(1, Pat),
                Pargs = al_nth(2, Pat),
                Nids = al_map_get_or(xao_eg_classes(Eg), Cid, nil),
                xao_ematch_app_nids(Op, Pargs, xao_proper_list_len(Pargs), Nids, Env, Eg, nil);
                false -> nil
            end
        end
    end.

%% Look up existing canonical e-class IDs for every argument of a candidate RHS pattern.
% -spec xao_rhs_resolve_args(list(any()), xao_sym_int_map(), list(), xao_int_list()) -> {boolean(), xao_int_list()}.
xao_rhs_resolve_args(Pats, Env, Eg, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            Rc = xao_rhs_resolve(al_car(Pats), Env, Eg),
            case (Rc =:= nil orelse Rc =:= []) of
                true -> [nil];
                false -> xao_rhs_resolve_args(al_cdr(Pats), Env, Eg, al_cons(Rc, Acc))
            end
    end.

%% Check whether a matched rewrite's RHS already exists in the e-graph so redundant matches are skipped.
% -spec xao_rhs_resolve(any(), xao_sym_int_map(), list()) -> any().
xao_rhs_resolve(Repl, Env, Eg) ->
    Tag = al_car(Repl),
    case (Tag =:= pvar) of
        true -> C = al_map_get_or(Env, al_cdr(Repl), -1),
        case (C < 0) of
            true -> nil;
            false -> xao_find(C, xao_eg_uf(Eg))
        end;
        false -> case (Tag =:= plit) of
            true -> Hit = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, al_cdr(Repl)), -1),
            case (Hit < 0) of
                true -> nil;
                false -> xao_find(Hit, xao_eg_uf(Eg))
            end;
            false -> case (Tag =:= papp) of
                true -> Ra = xao_rhs_resolve_args(al_nth(2, Repl), Env, Eg, nil),
                case al_null(al_car(Ra)) of
                    true -> nil;
                    false ->
                        Hit_1 = al_map_get_or(xao_eg_hcons(Eg), [app, al_nth(1, Repl), al_cdr(Ra)], -1),
                        case (Hit_1 < 0) of
                            true -> nil;
                            false -> xao_find(Hit_1, xao_eg_uf(Eg))
                        end
                end;
                false -> nil
            end
        end
    end.

%% Match record: (vec cid env pat repl rname dir is-bidi pure-vars int-reqs)
xao_queue_envs(Envs, Cid, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, Eg, Acc) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> Acc;
        false ->
            Env = al_car(Envs),
            Rcid = xao_rhs_resolve(Repl, Env, Eg),
            case ((not (Rcid =:= nil orelse Rcid =:= [])) andalso (Rcid =:= Cid)) of
                true -> xao_queue_envs(al_cdr(Envs), Cid, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, Eg, Acc);
                false ->
                    M = al_vec([Cid, Env, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs]),
                    xao_queue_envs(
                        al_cdr(Envs),
                        Cid,
                        Pat,
                        Repl,
                        Rname,
                        Dir,
                        IsBidi,
                        PureVars,
                        Reqs,
                        Eg,
                        al_cons(M, Acc)
                    )
            end
    end.

%% Run e-matching from every op-indexed root e-node matching a law's top-level operator.
xao_ematch_root_nids(Nids, Pargs, Parglen, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, EmptyEnv, Eg, Acc) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Acc;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(maps:get(Nid, xao_eg_raw(Eg), nil)),
            Args = al_car(al_cdr(al_cdr(Enode))),
            case al_truthy(xao_list_len_eq_fast(Args, Parglen)) of
                true ->
                    Cid = xao_find(Nid, xao_eg_uf(Eg)),
                    Envs = xao_ematch_args(Pargs, Args, [EmptyEnv], Eg),
                    Nacc = xao_queue_envs(Envs, Cid, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, Eg, Acc),
                    xao_ematch_root_nids(
                        al_cdr(Nids),
                        Pargs,
                        Parglen,
                        Pat,
                        Repl,
                        Rname,
                        Dir,
                        IsBidi,
                        PureVars,
                        Reqs,
                        EmptyEnv,
                        Eg,
                        Nacc
                    );
                false ->
                    xao_ematch_root_nids(
                        al_cdr(Nids),
                        Pargs,
                        Parglen,
                        Pat,
                        Repl,
                        Rname,
                        Dir,
                        IsBidi,
                        PureVars,
                        Reqs,
                        EmptyEnv,
                        Eg,
                        Acc
                    )
            end
    end.

%% Collect non-redundant matches, skipping unavailable heads or literals before scanning e-classes.
% -spec xao_ematch_rule_dir(list(), xao_sym_int_map(), list(), xao_shadow_set()) -> list(list()).
xao_ematch_rule_dir(Dr, EmptyEnv, Eg, Shadow) ->
    Pat = al_at(Dr, 2),
    Tag = al_car(Pat),
    Hc = xao_eg_hcons(Eg),
    Repl = al_at(Dr, 3),
    case (Tag =:= papp) of
        true -> Nids = maps:get(al_car(al_cdr(Pat)), xao_eg_opnids(Eg), nil),
        case ((Nids =:= nil orelse Nids =:= []) orelse
            (not al_truthy(xao_all_match_literals_p(al_at(Dr, 10), Hc))) orelse
            al_truthy(xao_pat_uses_shadow_p(Pat, Shadow)) orelse
            al_truthy(xao_pat_uses_shadow_p(Repl, Shadow))) of
            true -> nil;
            false ->
                xao_ematch_root_nids(
                    Nids,
                    al_car(al_cdr(al_cdr(Pat))),
                    al_at(Dr, 9),
                    Pat,
                    Repl,
                    al_at(Dr, 4),
                    al_at(Dr, 5),
                    al_at(Dr, 6),
                    al_at(Dr, 7),
                    al_at(Dr, 8),
                    EmptyEnv,
                    Eg,
                    nil
                )
        end;
        false -> case (Tag =:= plit) of
            true -> Hit = maps:get(al_cons(leaf, al_cdr(Pat)), Hc, nil),
            case ((Hit =:= nil orelse Hit =:= []) orelse
                al_truthy(xao_pat_uses_shadow_p(Pat, Shadow)) orelse
                al_truthy(xao_pat_uses_shadow_p(Repl, Shadow))) of
                true -> nil;
                false ->
                    Cid = xao_find(Hit, xao_eg_uf(Eg)),
                    xao_queue_envs(
                        [EmptyEnv],
                        Cid,
                        Pat,
                        Repl,
                        al_at(Dr, 4),
                        al_at(Dr, 5),
                        al_at(Dr, 6),
                        al_at(Dr, 7),
                        al_at(Dr, 8),
                        Eg,
                        nil
                    )
            end;
            false -> nil
        end
    end.

%% Detect symmetric binary commutativity laws (op x y) <-> (op y x) to avoid redundant backward matching.
% -spec xao_comm_swap_p(any(), any()) -> boolean().
xao_comm_swap_p(Lhs, Rhs) ->
    case (not ((al_car(Lhs) =:= papp) andalso
        (al_car(Rhs) =:= papp) andalso
        (al_nth(1, Lhs) =:= al_nth(1, Rhs)))) of
        true -> nil;
        false ->
            La = al_nth(2, Lhs),
            Ra = al_nth(2, Rhs),
            case al_truthy(xao_list_len_eq_fast(La, 2)) of
                true ->
                    case al_truthy(xao_list_len_eq_fast(Ra, 2)) of
                        true ->
                            ((al_car(al_nth(0, La)) =:= pvar) andalso
                                (al_car(al_nth(1, La)) =:= pvar) andalso
                                (al_nth(0, La) =:= al_nth(1, Ra)) andalso
                                (al_nth(1, La) =:= al_nth(0, Ra)));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Pre-indexed law bundle (vec 'law-idx op-rules lit-rules rel-ops law-map empty-map):
%% eliminates O(|laws|) scans per saturation iteration while preserving exact rule order.
% -spec xao_rule_tier(boolean(), integer(), integer()) -> integer().
xao_rule_tier(IsBidi, Lsz, Rsz) ->
    case (not al_truthy(IsBidi)) of
        true -> 1;
        false -> case (Rsz =< Lsz) of
            true -> 2;
            false -> 3
        end
    end.

%% Record cheap atomic literal keys that must exist before an application pattern can match.
%% Leave compound literals to the matcher so a precheck cannot force a deep structural lookup.
% -spec xao_dir_literal_keys(list(any()), list(any())) -> list(any()).
xao_dir_literal_keys(Pats, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pats),
            case al_car(P) of
                plit -> V = al_cdr(P),
                xao_dir_literal_keys(
                    al_cdr(Pats),
                    case (is_atom(V) orelse is_number(V) orelse (V =:= nil orelse V =:= []) orelse (V =:= true)) of
                        true -> al_cons(al_cons(leaf, V), Acc);
                        false -> Acc
                    end
                );
                papp -> xao_dir_literal_keys(al_cdr(Pats), xao_dir_literal_keys(al_car(al_cdr(al_cdr(P))), Acc));
                _ -> xao_dir_literal_keys(al_cdr(Pats), Acc)
            end
    end.

%% A missing literal prevents all matches; present literals still need the normal class and shadow checks.
% -spec xao_all_match_literals_p(list(any()), xao_hcons_map()) -> boolean().
xao_all_match_literals_p(Keys, Hc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case maps:is_key(al_car(Keys), Hc) of
                true ->
                    xao_all_match_literals_p(al_cdr(Keys), Hc);
                false -> nil
            end
    end.

%% Pack one directed rewrite rule with its precomputed arity and literal keys for fast dispatch.
% -spec xao_make_dir_rule(integer(), integer(), any(), any(), atom(), atom(), boolean(), xao_sym_list(), xao_req_list()) -> list().
xao_make_dir_rule(Ridx, Tier, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs) ->
    Pargs = case (al_car(Pat) =:= papp) of
        true -> al_car(al_cdr(al_cdr(Pat)));
        false -> nil
    end,
    al_vec([
        Ridx,
        Tier,
        Pat,
        Repl,
        Rname,
        Dir,
        IsBidi,
        PureVars,
        Reqs,
        xao_proper_list_len(Pargs),
        xao_dir_literal_keys(Pargs, nil)
    ]).

%% Insert a directed rule into the operator-keyed map (for `'papp` patterns) or literal-rule list (for `'plit` patterns) and mark its head op relevant.
% -spec xao_index_add_dr(list(), xao_op_rules_map(), list(list()), xao_sym_set()) -> {values, xao_op_rules_map(), list(list()), xao_sym_set()}.
xao_index_add_dr(Dr, OpRules, LitRules, RelOps) ->
    Pat = al_at(Dr, 2),
    Tag = al_car(Pat),
    case (Tag =:= papp) of
        true -> Op = al_nth(1, Pat),
        Old = al_map_get_or(OpRules, Op, nil),
        {values, al_put(OpRules, Op, al_cons(Dr, Old)), LitRules, al_put(RelOps, Op, true)};
        false -> case (Tag =:= plit) of
            true -> {values, OpRules, al_cons(Dr, LitRules), RelOps};
            false -> {values, OpRules, LitRules, RelOps}
        end
    end.

%% Reverse every bucket list in `src` into `dst` so indexed rules stay in original declaration order.
% !unique: Dst: (!map k (list v)), -> (!map k (list v))
% -spec xao_reverse_map_lists(list(K), #{K => list(V)}, #{K => list(V)}) -> #{K => list(V)}.
xao_reverse_map_lists(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            Key = al_car(Ks),
            xao_reverse_map_lists(
                al_cdr(Ks),
                Src,
                al_put(Dst, Key, lists:reverse(al_map_get_or(Src, Key, nil)))
            )
    end.

%% Seed the relevant-operator map with the constant-foldable fixnum ops (`fx+`, `fx-`, `fx*`) so pure fixnum
%% arithmetic always enters the e-graph.
% -spec xao_add_cf_ops(xao_sym_set()) -> xao_sym_set().
xao_add_cf_ops(M) ->
    al_put(al_put(al_put(M, 'fx+', true), 'fx-', true), 'fx*', true).

%% Compile parsed laws into forward and (for non-swap bidirectional laws) backward directed rules indexed by head operator and law name.
% -spec xao_build_law_index_loop(list(list()), integer(), xao_op_rules_map(), list(list()), xao_sym_set(), xao_uniq_law_map()) -> list().
xao_build_law_index_loop(Laws, Ridx, OpRules, LitRules, RelOps, LawMap) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true ->
            RevOp = xao_reverse_map_lists(maps:keys(OpRules), OpRules, #{}),
            al_vec(['law-idx', RevOp, lists:reverse(LitRules), xao_add_cf_ops(RelOps), LawMap, #{}]);
        false ->
            Law = al_car(Laws),
            Rname = xao_law_name(Law),
            IsBidi = xao_law_bidi(Law),
            Lhs = xao_law_lhs(Law),
            Rhs = xao_law_rhs(Law),
            Lsz = xao_law_lhs_sz(Law),
            Rsz = xao_law_rhs_sz(Law),
            Lm1 = al_put(LawMap, Rname, Law),
            DrFwd = xao_make_dir_rule(
                Ridx,
                xao_rule_tier(IsBidi, Lsz, Rsz),
                Lhs,
                Rhs,
                Rname,
                fwd,
                IsBidi,
                xao_law_fwd_pure(Law),
                xao_law_fwd_reqs(Law)
            ),
            {values, Or1, Lr1, Ro1} = xao_index_add_dr(DrFwd, OpRules, LitRules, RelOps),
            case (al_truthy(IsBidi) andalso (not al_truthy(xao_comm_swap_p(Lhs, Rhs)))) of
                true ->
                    DrBwd = xao_make_dir_rule(
                        al_wrap((Ridx + 1)),
                        xao_rule_tier(true, Rsz, Lsz),
                        Rhs,
                        Lhs,
                        Rname,
                        bwd,
                        true,
                        xao_law_bwd_pure(Law),
                        xao_law_bwd_reqs(Law)
                    ),
                    {values, Or2, Lr2, Ro2} = xao_index_add_dr(DrBwd, Or1, Lr1, Ro1),
                    xao_build_law_index_loop(al_cdr(Laws), al_wrap((Ridx + 2)), Or2, Lr2, Ro2, Lm1);
                false -> xao_build_law_index_loop(al_cdr(Laws), al_wrap((Ridx + 2)), Or1, Lr1, Ro1, Lm1)
            end
    end.

%% Build the `'law-idx` dispatch structure indexing all active laws by head operator, literal patterns, relevant ops, and name.
% -spec xao_build_law_index(list(list())) -> list().
xao_build_law_index(Laws) ->
    xao_build_law_index_loop(Laws, 0, #{}, nil, #{}, #{}).

%% Return `laws` unchanged if already indexed as a `'law-idx` vector, otherwise build the index on demand.
% -spec xao_ensure_law_index(any()) -> list().
xao_ensure_law_index(Laws) ->
    case ((is_tuple(Laws) andalso element(1, Laws) =:= al_vec) andalso (al_at(Laws, 0) =:= 'law-idx')) of
        true -> Laws;
        false -> xao_build_law_index(Laws)
    end.

%% Merge two rule-index-sorted directed-rule lists while preserving deterministic declaration order across operators.
% -spec xao_merge_two_dr(list(list()), list(list()), list(list())) -> list(list()).
xao_merge_two_dr(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xao_rev_append(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xao_rev_append(Acc, A);
            false -> case (al_at(al_car(A), 0) < al_at(al_car(B), 0)) of
                true -> xao_merge_two_dr(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> xao_merge_two_dr(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% K-way fold that merges active per-operator directed-rule lists into one index-ordered stream.
% -spec xao_merge_dr_lists(list(list(list())), list(list())) -> list(list()).
xao_merge_dr_lists(Lists, Acc) ->
    case (Lists =:= nil orelse Lists =:= []) of
        true -> Acc;
        false -> xao_merge_dr_lists(al_cdr(Lists), xao_merge_two_dr(Acc, al_car(Lists), nil))
    end.

%% Gather directed-rule buckets for unshadowed operators actually present in the current e-graph.
% -spec xao_collect_active_dr_lists(xao_sym_list(), xao_op_rules_map(), xao_shadow_set(), list(list(list()))) -> list(list(list())).
xao_collect_active_dr_lists(Ops, OpRules, Shadow, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Ops),
            case maps:is_key(Op, Shadow) of
                true -> xao_collect_active_dr_lists(al_cdr(Ops), OpRules, Shadow, Acc);
                false ->
                    Rs = al_map_get_or(OpRules, Op, nil),
                    case (Rs =:= nil orelse Rs =:= []) of
                        true -> xao_collect_active_dr_lists(al_cdr(Ops), OpRules, Shadow, Acc);
                        false -> xao_collect_active_dr_lists(al_cdr(Ops), OpRules, Shadow, al_cons(Rs, Acc))
                    end
            end
    end.

%% Run e-matching over the active directed rules and bucket hits into shrinking (tier 1), neutral (tier 2), and expanding (tier 3) priority queues.
xao_match_active_drs(Drs, EmptyEnv, Eg, Shadow, T1, T2, T3) ->
    case (Drs =:= nil orelse Drs =:= []) of
        true ->
            case ((T1 =:= nil orelse T1 =:= []) andalso
                (T2 =:= nil orelse T2 =:= []) andalso
                (T3 =:= nil orelse T3 =:= [])) of
                true -> nil;
                false -> xao_append_fast(lists:reverse(T1), xao_append_fast(lists:reverse(T2), lists:reverse(T3)))
            end;
        false ->
            Dr = al_car(Drs),
            Tier = al_at(Dr, 1),
            Hits = xao_ematch_rule_dir(Dr, EmptyEnv, Eg, Shadow),
            case (Hits =:= nil orelse Hits =:= []) of
                true -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, T1, T2, T3);
                false -> case (Tier =:= 1) of
                    true -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, xao_rev_append(Hits, T1), T2, T3);
                    false -> case (Tier =:= 2) of
                        true -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, T1, xao_rev_append(Hits, T2), T3);
                        false -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, T1, T2, xao_rev_append(Hits, T3))
                    end
                end
            end
    end.

%% Collect all tiered e-graph rewrite matches for the current iteration using only literal rules and unshadowed operators present in `eg`.
xao_collect_matches_indexed(LawIdx, Eg, Shadow) ->
    OpRules = al_at(LawIdx, 1),
    LitRules = al_at(LawIdx, 2),
    EmptyEnv = al_at(LawIdx, 5),
    Rlists0 = case (LitRules =:= nil orelse LitRules =:= []) of
        true -> nil;
        false -> [LitRules]
    end,
    Rlists = xao_collect_active_dr_lists(maps:keys(xao_eg_opnids(Eg)), OpRules, Shadow, Rlists0),
    case (Rlists =:= nil orelse Rlists =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Rlists)) of
            true -> xao_match_active_drs(al_car(Rlists), EmptyEnv, Eg, Shadow, nil, nil, nil);
            false -> Merged = xao_merge_dr_lists(al_cdr(Rlists), al_car(Rlists)),
            xao_match_active_drs(Merged, EmptyEnv, Eg, Shadow, nil, nil, nil)
        end
    end.

%% Concretize matched env vars -> smallest AST-size nid in each e-class
xao_nd_size_eval(Nd) ->
    Sz = xao_nd_size(Nd),
    case (Sz >= 0) of
        true -> Sz;
        false -> xao_ast_size(xao_nd_expr(Nd))
    end.

%% Select the smallest AST-size concrete node ID in an e-class (breaking ties by lower ID).
% -spec xao_scan_min_nid(xao_int_list(), integer(), integer(), xao_raw_table()) -> integer().
xao_scan_min_nid(Nids, Bnid, Bsz, Rawtbl) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Bnid;
        false ->
            N = al_car(Nids),
            Sz = xao_nd_size_eval(maps:get(N, Rawtbl, nil)),
            case ((Sz < Bsz) orelse ((Sz =:= Bsz) andalso (N < Bnid))) of
                true -> xao_scan_min_nid(al_cdr(Nids), N, Sz, Rawtbl);
                false -> xao_scan_min_nid(al_cdr(Nids), Bnid, Bsz, Rawtbl)
            end
    end.

%% Pick the minimal-AST concrete representative node ID from an e-class for proof-safe instantiation.
% -spec xao_pick_min_nid(integer(), list()) -> integer().
xao_pick_min_nid(Cid, Eg) ->
    Rcid = xao_find(Cid, xao_eg_uf(Eg)),
    Nids = al_map_get_or(xao_eg_classes(Eg), Rcid, nil),
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Rcid;
        false -> case al_null(al_cdr(Nids)) of
            true -> al_car(Nids);
            false -> Rawtbl = xao_eg_raw(Eg),
            N0 = al_car(Nids),
            xao_scan_min_nid(al_cdr(Nids), N0, xao_nd_size_eval(maps:get(N0, Rawtbl, nil)), Rawtbl)
        end
    end.

%% Map every matched pattern variable from its e-class ID to a minimal concrete node ID.
% -spec xao_concretize_env_loop(xao_sym_list(), xao_sym_int_map(), list(), xao_uniq_sym_int_map()) -> xao_uniq_sym_int_map().
xao_concretize_env_loop(Keys, Env, Eg, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            V = al_car(Keys),
            Cid = maps:get(V, Env, nil),
            Nid = xao_pick_min_nid(Cid, Eg),
            xao_concretize_env_loop(al_cdr(Keys), Env, Eg, al_put(Acc, V, Nid))
    end.

%% Verify cached purity of all concretized pattern variables required pure by a rewrite rule.
% -spec xao_check_cenv_pure(xao_sym_list(), xao_sym_int_map(), xao_raw_table(), xao_shadow_set(), any()) -> boolean().
xao_check_cenv_pure(Pvars, Cenv, Rawtbl, Shadow, ImpureFns) ->
    case (Pvars =:= nil orelse Pvars =:= []) of
        true -> true;
        false ->
            V = al_car(Pvars),
            Nid = al_map_get_or(Cenv, V, -1),
            case (Nid < 0) of
                true -> nil;
                false ->
                    Nd = maps:get(Nid, Rawtbl, nil),
                    P = xao_nd_pure(Nd),
                    case (P =:= true) of
                        true -> xao_check_cenv_pure(al_cdr(Pvars), Cenv, Rawtbl, Shadow, ImpureFns);
                        false -> case (P =:= nil orelse P =:= []) of
                            true -> nil;
                            false -> case al_truthy(xao_pure_expr_sh_p(xao_nd_expr(Nd), Shadow, ImpureFns)) of
                                true -> xao_check_cenv_pure(al_cdr(Pvars), Cenv, Rawtbl, Shadow, ImpureFns);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Verify type and totality guards on the concrete expressions chosen for a matched rewrite.
% -spec xao_check_cenv_reqs(xao_req_list(), xao_sym_int_map(), xao_raw_table(), xao_shadow_set(), xao_sym_any_map()) -> boolean().
xao_check_cenv_reqs(Reqs, Cenv, Rawtbl, Shadow, IntVars) ->
    case (Reqs =:= nil orelse Reqs =:= []) of
        true -> true;
        false ->
            Rq = al_car(Reqs),
            V = al_car(Rq),
            Kind = al_cdr(Rq),
            Nid = al_map_get_or(Cenv, V, -1),
            case (Nid < 0) of
                true -> nil;
                false ->
                    Nd = maps:get(Nid, Rawtbl, nil),
                    case (Nd =:= nil orelse Nd =:= []) of
                        true -> nil;
                        false -> case al_truthy(xao_expr_satisfies_req_p(xao_nd_expr(Nd), Kind, Shadow, IntVars)) of
                            true -> xao_check_cenv_reqs(al_cdr(Reqs), Cenv, Rawtbl, Shadow, IntVars);
                            false -> nil
                        end
                    end
            end
    end.

%% Concrete expression of every bound law variable of a concretized e-match.
% -spec xao_cenv_exprs(any(), xao_sym_int_map(), xao_raw_table(), any()) -> any().
xao_cenv_exprs(Ks, Cenv, Rawtbl, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Nd = maps:get(maps:get(al_car(Ks), Cenv, nil), Rawtbl, nil),
            xao_cenv_exprs(
                al_cdr(Ks),
                Cenv,
                Rawtbl,
                case (Nd =:= nil orelse Nd =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, al_car(Ks), xao_nd_expr(Nd))
                end
            )
    end.

%% E-graph form of xao-law-type-ok-k-p on the match's concrete expressions; k is the declared return class when the
%% matched class is the root e-class of a def body root, else nil.
% -spec xao_match_type_ok_p(any(), any(), xao_sym_int_map(), xao_raw_table(), xao_shadow_set(), xao_sym_any_map(), any()) -> boolean().
xao_match_type_ok_p(Rname, Repl, Cenv, Rawtbl, Shadow, IntVars, K) ->
    case (al_truthy(xao_type_narrowing_law_p(Rname)) andalso (K =:= nil orelse K =:= [])) of
        true -> nil;
        false -> case (al_truthy(xao_type_narrowing_law_p(Rname)) orelse
            (Rname =:= 'if-true') orelse
            (Rname =:= 'if-false')) of
            true -> Xenv = xao_cenv_exprs(maps:keys(Cenv), Cenv, Rawtbl, #{}),
            Res = xao_subst_sexp(Repl, Xenv),
            case al_truthy(al_car(Res)) of
                true ->
                    xao_law_type_ok_k_p(Rname, Xenv, al_cdr(Res), Shadow, IntVars, K);
                false -> nil
            end;
            false -> true
        end
    end.

%% Recursively intern substituted argument patterns into the e-graph.
% -spec xao_intern_subst_list(list(any()), xao_sym_int_map(), list(), any(), xao_shadow_set(), xao_int_list()) -> {values, xao_int_list(), list()}.
xao_intern_subst_list(Pats, Cenv, Eg, ImpureFns, Shadow, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> {values, lists:reverse(Acc), Eg};
        false ->
            {values, Cid, Eg1} = xao_intern_subst(al_car(Pats), Cenv, Eg, ImpureFns, Shadow),
            xao_intern_subst_list(al_cdr(Pats), Cenv, Eg1, ImpureFns, Shadow, al_cons(Cid, Acc))
    end.

%% Instantiate and intern a compiled pattern under a concrete node-ID substitution.
% -spec xao_intern_subst(any(), xao_sym_int_map(), list(), any(), xao_shadow_set()) -> {values, integer(), list()}.
xao_intern_subst(Pat, Cenv, Eg, ImpureFns, Shadow) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> {values, maps:get(al_cdr(Pat), Cenv, nil), Eg};
        false -> case (Tag =:= plit) of
            true -> xao_intern_raw(al_cons(leaf, al_cdr(Pat)), Eg, ImpureFns, Shadow);
            false -> case (Tag =:= papp) of
                true -> {values, Cids, Eg1} = xao_intern_subst_list(al_nth(2, Pat), Cenv, Eg, ImpureFns, Shadow, nil),
                xao_intern_raw([app, al_nth(1, Pat), Cids], Eg1, ImpureFns, Shadow);
                false -> {values, 0, Eg}
            end
        end
    end.

%% Tag a node's canonical hash-cons entry as reduced so extraction prefers the simplified result on cost ties.
% -spec xao_mark_reduced(integer(), list()) -> list().
xao_mark_reduced(Nid, Eg) ->
    Nd = maps:get(Nid, xao_eg_raw(Eg), nil),
    Cn = xao_canon_enode(xao_nd_enode(Nd), xao_eg_uf(Eg)),
    Target = al_map_get_or(xao_eg_hcons(Eg), Cn, Nid),
    al_vec([
        xao_eg_next(Eg),
        xao_eg_uf(Eg),
        xao_eg_raw(Eg),
        xao_eg_hcons(Eg),
        xao_eg_classes(Eg),
        xao_eg_pedges(Eg),
        al_put(xao_eg_reduced(Eg), Target, true),
        xao_eg_opnids(Eg)
    ]).

%% Guard-check, concretize, intern, and union one e-match under the node cap, recording its rule proof edge (rctx is
%% (root-nid . k) for a def body root with declared return class k, else nil).
xao_apply_one_match(M, NodeCap, Eg, ImpureFns, Shadow, IntVars, Rctx) ->
    Hardcap = al_wrap((NodeCap * 4)),
    case ((NodeCap =< 0) orelse (xao_eg_next(Eg) >= Hardcap)) of
        true -> {values, nil, Eg};
        false ->
            Cid = xao_find(al_at(M, 0), xao_eg_uf(Eg)),
            Env = al_at(M, 1),
            Pat = al_at(M, 2),
            Repl = al_at(M, 3),
            Rname = al_at(M, 4),
            Dir = al_at(M, 5),
            IsBidi = al_at(M, 6),
            Pvars = al_at(M, 7),
            Reqs = al_at(M, 8),
            Rcid = xao_rhs_resolve(Repl, Env, Eg),
            case ((not (Rcid =:= nil orelse Rcid =:= [])) andalso (Rcid =:= Cid)) of
                true -> {values, nil, Eg};
                false -> case ((Rcid =:= nil orelse Rcid =:= []) andalso (al_len(xao_eg_hcons(Eg)) >= NodeCap)) of
                    true -> {values, nil, Eg};
                    false -> Cenv = xao_concretize_env_loop(maps:keys(Env), Env, Eg, #{}),
                    case (not (al_truthy(xao_check_cenv_pure(Pvars, Cenv, xao_eg_raw(Eg), Shadow, ImpureFns)) andalso
                        al_truthy(xao_check_cenv_reqs(Reqs, Cenv, xao_eg_raw(Eg), Shadow, IntVars)) andalso
                        al_truthy(xao_match_type_ok_p(
                            Rname,
                            Repl,
                            Cenv,
                            xao_eg_raw(Eg),
                            Shadow,
                            IntVars,
                            case ((not (Rctx =:= nil orelse Rctx =:= [])) andalso
                                (Cid =:= xao_find(al_car(Rctx), xao_eg_uf(Eg)))) of
                                true -> al_cdr(Rctx);
                                false -> nil
                            end
                        )))) of
                        true -> {values, nil, Eg};
                        false ->
                            {values, Nidl, Eg1} = xao_intern_subst(Pat, Cenv, Eg, ImpureFns, Shadow),
                            {values, Nidr, Eg2} = xao_intern_subst(Repl, Cenv, Eg1, ImpureFns, Shadow),
                            Eg3 = case al_truthy(IsBidi) of
                                true -> Eg2;
                                false -> xao_mark_reduced(Nidl, Eg2)
                            end,
                            Rl = xao_find(Nidl, xao_eg_uf(Eg3)),
                            Rr = xao_find(Nidr, xao_eg_uf(Eg3)),
                            case (Rl =:= Rr) of
                                true -> {values, nil, Eg3};
                                false ->
                                    Edge = al_vec([Nidl, Nidr, rule, Rname, Dir]),
                                    {values, true, xao_union_roots(Rl, Rr, Edge, Eg3)}
                            end
                    end
                end
            end
    end.

%% Apply a batch of tiered e-matches to the e-graph and report whether any union occurred.
xao_apply_matches_loop(Matches, NodeCap, Eg, ImpureFns, Shadow, IntVars, Rctx, Chg) ->
    case (Matches =:= nil orelse Matches =:= []) of
        true -> {values, Chg, Eg};
        false ->
            {values, Schg, Eg1} = xao_apply_one_match(al_car(Matches), NodeCap, Eg, ImpureFns, Shadow, IntVars, Rctx),
            xao_apply_matches_loop(
                al_cdr(Matches),
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                IntVars,
                Rctx,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            )
    end.

%% Safe constant folding pass inside e-graph saturation
%% Find an exact integer literal leaf node inside an e-class for constant folding.
% -spec xao_find_num_nid(xao_int_list(), xao_raw_table()) -> any().
xao_find_num_nid(Nids, Rawtbl) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> nil;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(maps:get(Nid, Rawtbl, nil)),
            case ((al_car(Enode) =:= leaf) andalso al_truthy(xao_int_lit_p(al_cdr(Enode)))) of
                true -> Nid;
                false -> xao_find_num_nid(al_cdr(Nids), Rawtbl)
            end
    end.

%% Constant-fold a binary arithmetic e-node when both child classes contain exact integer literals.
% -spec xao_try_fold_nid(atom(), integer(), integer(), list(), any(), xao_shadow_set()) -> {values, boolean(), list()}.
xao_try_fold_nid(Op, Nid, NodeCap, Eg, ImpureFns, Shadow) ->
    xao_try_fold_nid_g(Op, Nid, NodeCap, Eg, ImpureFns, Shadow, nil).

%% Constant-fold one e-node; gen selects the generic + - * evaluator (root exception only) over the fixnum one.
% -spec xao_try_fold_nid_g(atom(), integer(), integer(), list(), any(), xao_shadow_set(), any()) -> {values, boolean(), list()}.
xao_try_fold_nid_g(Op, Nid, NodeCap, Eg, ImpureFns, Shadow, Gen) ->
    case ((NodeCap =< 0) orelse
        maps:is_key(Op, Shadow) orelse
        (xao_eg_next(Eg) >= al_wrap((NodeCap * 4)))) of
        true -> {values, nil, Eg};
        false ->
            Enode = xao_nd_enode(maps:get(Nid, xao_eg_raw(Eg), nil)),
            Args = al_nth(2, Enode),
            case (not al_truthy(xao_list_len_eq(Args, 2))) of
                true -> {values, nil, Eg};
                false ->
                    Uf = xao_eg_uf(Eg),
                    Cls = xao_eg_classes(Eg),
                    Rawtbl = xao_eg_raw(Eg),
                    C1 = xao_find(al_nth(0, Args), Uf),
                    C2 = xao_find(al_nth(1, Args), Uf),
                    N1 = xao_find_num_nid(al_map_get_or(Cls, C1, nil), Rawtbl),
                    N2 = xao_find_num_nid(al_map_get_or(Cls, C2, nil), Rawtbl),
                    case ((N1 =:= nil orelse N1 =:= []) orelse (N2 =:= nil orelse N2 =:= [])) of
                        true -> {values, nil, Eg};
                        false ->
                            V1 = xao_nd_expr(maps:get(N1, Rawtbl, nil)),
                            V2 = xao_nd_expr(maps:get(N2, Rawtbl, nil)),
                            Ev = case al_truthy(Gen) of
                                true -> xao_eval_generic_fold(Op, V1, V2);
                                false -> xao_eval_const_fold(Op, V1, V2)
                            end,
                            case al_null(al_car(Ev)) of
                                true -> {values, nil, Eg};
                                false ->
                                    Res = al_cdr(Ev),
                                    Rcid = xao_find(Nid, Uf),
                                    Hit = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, Res), -1),
                                    case ((Hit >= 0) andalso (xao_find(Hit, Uf) =:= Rcid)) of
                                        true -> {values, nil, Eg};
                                        false -> case ((Hit < 0) andalso (al_len(xao_eg_hcons(Eg)) >= NodeCap)) of
                                            true -> {values, nil, Eg};
                                            false -> {values, Nidl, Eg1} = xao_intern_raw([app, Op, [N1, N2]], Eg, ImpureFns, Shadow),
                                            {values, Nidr, Eg2} = xao_intern_raw(al_cons(leaf, Res), Eg1, ImpureFns, Shadow),
                                            Eg3 = xao_mark_reduced(Nidl, Eg2),
                                            Rl = xao_find(Nidl, xao_eg_uf(Eg3)),
                                            Rr = xao_find(Nidr, xao_eg_uf(Eg3)),
                                            case (Rl =:= Rr) of
                                                true -> {values, nil, Eg3};
                                                false ->
                                                    Edge = al_vec([Nidl, Nidr, 'const-fold', 'const-fold', fwd]),
                                                    {values, true, xao_union_roots(Rl, Rr, Edge, Eg3)}
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Attempt constant folding across all e-nodes indexed under one arithmetic operator.
% -spec xao_fold_op_nids(atom(), xao_int_list(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {values, boolean(), list()}.
xao_fold_op_nids(Op, Nids, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> {values, Chg, Eg};
        false ->
            {values, Schg, Eg1} = xao_try_fold_nid(Op, al_car(Nids), NodeCap, Eg, ImpureFns, Shadow),
            xao_fold_op_nids(
                Op,
                al_cdr(Nids),
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            )
    end.

%% Run constant folding across all foldable unshadowed arithmetic operators.
% -spec xao_const_fold_ops_loop(xao_sym_list(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {values, boolean(), list()}.
xao_const_fold_ops_loop(Ops, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> {values, Chg, Eg};
        false ->
            Op = al_car(Ops),
            Nids = case maps:is_key(Op, Shadow) of
                true -> nil;
                false -> al_map_get_or(xao_eg_opnids(Eg), Op, nil)
            end,
            case (Nids =:= nil orelse Nids =:= []) of
                true -> xao_const_fold_ops_loop(al_cdr(Ops), NodeCap, Eg, ImpureFns, Shadow, Chg);
                false ->
                    {values, Schg, Eg1} = xao_fold_op_nids(Op, Nids, NodeCap, Eg, ImpureFns, Shadow, nil),
                    xao_const_fold_ops_loop(
                        al_cdr(Ops),
                        NodeCap,
                        Eg1,
                        ImpureFns,
                        Shadow,
                        case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
                    )
            end
    end.

%% Execute one saturation constant-folding pass over the fixnum ops fx+, fx- and fx* (see xao-const-fold-op-p).
% -spec xao_const_fold_pass(integer(), list(), any(), xao_shadow_set()) -> {values, boolean(), list()}.
xao_const_fold_pass(NodeCap, Eg, ImpureFns, Shadow) ->
    xao_const_fold_ops_loop(['fx+', 'fx-', 'fx*'], NodeCap, Eg, ImpureFns, Shadow, nil).

%% Generic + - * folding restricted to the root e-class of a def body root whose declared return class is i64.
% -spec xao_root_fold_pass(any(), integer(), list(), any(), xao_shadow_set()) -> {values, boolean(), list()}.
xao_root_fold_pass(Rctx, NodeCap, Eg, ImpureFns, Shadow) ->
    case ((Rctx =:= nil orelse Rctx =:= []) orelse (not (al_cdr(Rctx) =:= i64))) of
        true -> {values, nil, Eg};
        false -> xao_root_fold_ops(['+', '-', '*'], al_car(Rctx), NodeCap, Eg, ImpureFns, Shadow, nil)
    end.

%% Fold the root-class nodes of each unshadowed generic op in turn.
% -spec xao_root_fold_ops(any(), integer(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {values, boolean(), list()}.
xao_root_fold_ops(Ops, RootNid, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> {values, Chg, Eg};
        false ->
            Nids = case maps:is_key(al_car(Ops), Shadow) of
                true -> nil;
                false -> al_map_get_or(xao_eg_opnids(Eg), al_car(Ops), nil)
            end,
            {values, Schg, Eg1} = xao_root_fold_nids(al_car(Ops), Nids, RootNid, NodeCap, Eg, ImpureFns, Shadow, nil),
            xao_root_fold_ops(
                al_cdr(Ops),
                RootNid,
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            )
    end.

%% Fold only those nodes of one generic op that sit in the root e-class.
% -spec xao_root_fold_nids(atom(), xao_int_list(), integer(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {values, boolean(), list()}.
xao_root_fold_nids(Op, Nids, RootNid, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> {values, Chg, Eg};
        false -> case (xao_find(al_car(Nids), xao_eg_uf(Eg)) =:= xao_find(RootNid, xao_eg_uf(Eg))) of
            true -> {values, Schg, Eg1} = xao_try_fold_nid_g(Op, al_car(Nids), NodeCap, Eg, ImpureFns, Shadow, true),
            xao_root_fold_nids(
                Op,
                al_cdr(Nids),
                RootNid,
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            );
            false -> xao_root_fold_nids(Op, al_cdr(Nids), RootNid, NodeCap, Eg, ImpureFns, Shadow, Chg)
        end
    end.

%% Check if an e-class already contains an unreduced leaf node (minimum possible cost).
% -spec xao_root_const_opt_loop(xao_int_list(), xao_raw_table(), xao_int_set()) -> boolean().
xao_root_const_opt_loop(Nids, Rawtbl, Red) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> nil;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(maps:get(Nid, Rawtbl, nil)),
            case ((al_car(Enode) =:= leaf) andalso (not maps:is_key(Nid, Red))) of
                true -> true;
                false -> xao_root_const_opt_loop(al_cdr(Nids), Rawtbl, Red)
            end
    end.

%% Short-circuit saturation early once the root e-class contains an irreducible leaf.
% -spec xao_root_optimal_p(integer(), list()) -> boolean().
xao_root_optimal_p(RootNid, Eg) ->
    Rcid = xao_find(RootNid, xao_eg_uf(Eg)),
    Nids = al_map_get_or(xao_eg_classes(Eg), Rcid, nil),
    xao_root_const_opt_loop(Nids, xao_eg_raw(Eg), xao_eg_reduced(Eg)).

%% Drive equality saturation (e-match, constant fold, apply, rebuild) until fixed point, leaf optimality, or cap; rctx
%% is (root-nid . k) for a def body root with declared return class k (root exception), else nil.
xao_sat_loop(Eg, RootNid, LawIdx, Iter, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, Rctx) ->
    case ((MaxIters =< 0) orelse (NodeCap =< 0) orelse (Iter >= MaxIters)) of
        true -> {values, Iter, Eg};
        false -> case al_truthy(xao_root_optimal_p(RootNid, Eg)) of
            true -> {values, Iter, Eg};
            false -> Matches = xao_collect_matches_indexed(LawIdx, Eg, Shadow),
            {values, Fchg0, Eg0} = xao_const_fold_pass(NodeCap, Eg, ImpureFns, Shadow),
            {values, Gchg, Eg1} = xao_root_fold_pass(Rctx, NodeCap, Eg0, ImpureFns, Shadow),
            {values, Mchg, Eg2} = xao_apply_matches_loop(Matches, NodeCap, Eg1, ImpureFns, Shadow, IntVars, Rctx, nil),
            case (not (al_truthy(Fchg0) orelse al_truthy(Gchg) orelse al_truthy(Mchg))) of
                true -> {values, Iter, Eg2};
                false ->
                    Eg3 = xao_rebuild(Eg2),
                    xao_sat_loop(
                        Eg3,
                        RootNid,
                        LawIdx,
                        al_wrap((Iter + 1)),
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        Rctx
                    )
            end
        end
    end.

%% Cost model (scaled x10 so directional reduced tie-break +1 never alters real costs):
%%   leaf/constants: 10 (1)
%%   fxshl/fxshr:    10 (1)
%%   cheap ALU ops:  20 (2) (+, -, fx+, fx-, fxand, fxor, fxxor, not, car, cdr)
%%   general calls:  30 (3)
%%   expensive ops:  40 (4) (fx*, *, /, mod, fx/, fxmod, reverse, append)
xao_op_cost(Op) ->
    case Op of
        fxshl -> 10;
        fxshr -> 10;
        '+' -> 20;
        '-' -> 20;
        'fx+' -> 20;
        'fx-' -> 20;
        fxand -> 20;
        fxor -> 20;
        fxxor -> 20;
        'not' -> 20;
        car -> 20;
        cdr -> 20;
        'fx*' -> 40;
        '*' -> 40;
        '/' -> 40;
        mod -> 40;
        'fx/' -> 40;
        fxmod -> 40;
        reverse -> 40;
        append -> 40;
        _ -> 30
    end.

%% Relax in the original class/member order, indexing each class's cost and chosen node in two packed slots.
% !unique: Costs: !i64-vec, -> !i64-vec
% -spec xao_cost_relax_all(xao_int_list(), xao_int_list(), xao_int_list(), integer(), integer(), xao_int_list(), integer(), xao_class_map(), list(integer()), xao_int_map(), xao_raw_table(), xao_int_set(), boolean(), integer()) -> list(integer()).
xao_cost_relax_all(AllCkeys, Ckeys, Nids, Cid, CurNid, CurArgs, CurAcc, Cls, Costs, Uf, Rawtbl, Red, Chg, Lim) ->
    case (not (CurArgs =:= nil orelse CurArgs =:= [])) of
        true -> Rc = xao_find(al_car(CurArgs), Uf),
        Cost = al_at(Costs, al_wrap((Rc * 2))),
        case (Cost < 0) of
            true -> xao_cost_relax_all(AllCkeys, Ckeys, Nids, Cid, 0, nil, -1, Cls, Costs, Uf, Rawtbl, Red, Chg, Lim);
            false ->
                xao_cost_relax_all(
                    AllCkeys,
                    Ckeys,
                    Nids,
                    Cid,
                    CurNid,
                    al_cdr(CurArgs),
                    al_wrap((CurAcc + Cost)),
                    Cls,
                    Costs,
                    Uf,
                    Rawtbl,
                    Red,
                    Chg,
                    Lim
                )
        end;
        false -> case (CurAcc >= 0) of
            true -> Slot = al_wrap((Cid * 2)),
            Cur = al_at(Costs, Slot),
            BestSlot = al_wrap((Slot + 1)),
            case ((Cur < 0) orelse
                (CurAcc < Cur) orelse
                ((CurAcc =:= Cur) andalso (CurNid < al_at(Costs, BestSlot)))) of
                true ->
                    C1 = al_put(Costs, Slot, CurAcc),
                    xao_cost_relax_all(
                        AllCkeys,
                        Ckeys,
                        Nids,
                        Cid,
                        0,
                        nil,
                        -1,
                        Cls,
                        al_put(C1, BestSlot, CurNid),
                        Uf,
                        Rawtbl,
                        Red,
                        true,
                        Lim
                    );
                false -> xao_cost_relax_all(AllCkeys, Ckeys, Nids, Cid, 0, nil, -1, Cls, Costs, Uf, Rawtbl, Red, Chg, Lim)
            end;
            false -> case (not (Nids =:= nil orelse Nids =:= [])) of
                true -> Nid = al_car(Nids),
                Enode = xao_nd_enode(maps:get(Nid, Rawtbl, nil)),
                Pen = case maps:is_key(Nid, Red) of
                    true -> 1;
                    false -> 0
                end,
                case (al_car(Enode) =:= leaf) of
                    true ->
                        xao_cost_relax_all(
                            AllCkeys,
                            Ckeys,
                            al_cdr(Nids),
                            Cid,
                            Nid,
                            nil,
                            al_wrap((10 + Pen)),
                            Cls,
                            Costs,
                            Uf,
                            Rawtbl,
                            Red,
                            Chg,
                            Lim
                        );
                    false ->
                        Base = al_wrap((xao_op_cost(al_car(al_cdr(Enode))) + Pen)),
                        xao_cost_relax_all(
                            AllCkeys,
                            Ckeys,
                            al_cdr(Nids),
                            Cid,
                            Nid,
                            al_car(al_cdr(al_cdr(Enode))),
                            Base,
                            Cls,
                            Costs,
                            Uf,
                            Rawtbl,
                            Red,
                            Chg,
                            Lim
                        )
                end;
                false -> case (not (Ckeys =:= nil orelse Ckeys =:= [])) of
                    true -> Ncid = al_car(Ckeys),
                    xao_cost_relax_all(
                        AllCkeys,
                        al_cdr(Ckeys),
                        maps:get(Ncid, Cls, nil),
                        Ncid,
                        0,
                        nil,
                        -1,
                        Cls,
                        Costs,
                        Uf,
                        Rawtbl,
                        Red,
                        Chg,
                        Lim
                    );
                    false -> case ((Chg =:= nil orelse Chg =:= []) orelse (Lim =< 1)) of
                        true -> Costs;
                        false -> xao_cost_relax_all(
                            AllCkeys,
                            AllCkeys,
                            nil,
                            0,
                            0,
                            nil,
                            -1,
                            Cls,
                            Costs,
                            Uf,
                            Rawtbl,
                            Red,
                            nil,
                            al_wrap((Lim - 1))
                        )
                    end
                end
            end
        end
    end.

%% Relax extraction costs for very large graphs without requiring one contiguous vector.
% -spec xao_cost_relax_sparse(xao_int_list(), xao_int_list(), xao_int_list(), integer(), integer(), xao_int_list(), integer(), xao_class_map(), xao_uniq_sparse_costs(), xao_int_map(), xao_raw_table(), xao_int_set(), boolean(), integer()) -> xao_uniq_sparse_costs().
xao_cost_relax_sparse(AllCkeys, Ckeys, Nids, Cid, CurNid, CurArgs, CurAcc, Cls, Costs, Uf, Rawtbl, Red, Chg, Lim) ->
    case (not (CurArgs =:= nil orelse CurArgs =:= [])) of
        true -> Rc = xao_find(al_car(CurArgs), Uf),
        Entry = maps:get(Rc, Costs, nil),
        case (Entry =:= nil orelse Entry =:= []) of
            true -> xao_cost_relax_sparse(AllCkeys, Ckeys, Nids, Cid, 0, nil, -1, Cls, Costs, Uf, Rawtbl, Red, Chg, Lim);
            false ->
                xao_cost_relax_sparse(
                    AllCkeys,
                    Ckeys,
                    Nids,
                    Cid,
                    CurNid,
                    al_cdr(CurArgs),
                    al_wrap((CurAcc + al_car(Entry))),
                    Cls,
                    Costs,
                    Uf,
                    Rawtbl,
                    Red,
                    Chg,
                    Lim
                )
        end;
        false -> case (CurAcc >= 0) of
            true -> Cur = maps:get(Cid, Costs, nil),
            case ((Cur =:= nil orelse Cur =:= []) orelse
                (CurAcc < al_car(Cur)) orelse
                ((CurAcc =:= al_car(Cur)) andalso (CurNid < al_cdr(Cur)))) of
                true ->
                    xao_cost_relax_sparse(
                        AllCkeys,
                        Ckeys,
                        Nids,
                        Cid,
                        0,
                        nil,
                        -1,
                        Cls,
                        al_put(Costs, Cid, al_cons(CurAcc, CurNid)),
                        Uf,
                        Rawtbl,
                        Red,
                        true,
                        Lim
                    );
                false -> xao_cost_relax_sparse(AllCkeys, Ckeys, Nids, Cid, 0, nil, -1, Cls, Costs, Uf, Rawtbl, Red, Chg, Lim)
            end;
            false -> case (not (Nids =:= nil orelse Nids =:= [])) of
                true -> Nid = al_car(Nids),
                Enode = xao_nd_enode(maps:get(Nid, Rawtbl, nil)),
                Pen = case maps:is_key(Nid, Red) of
                    true -> 1;
                    false -> 0
                end,
                case (al_car(Enode) =:= leaf) of
                    true ->
                        xao_cost_relax_sparse(
                            AllCkeys,
                            Ckeys,
                            al_cdr(Nids),
                            Cid,
                            Nid,
                            nil,
                            al_wrap((10 + Pen)),
                            Cls,
                            Costs,
                            Uf,
                            Rawtbl,
                            Red,
                            Chg,
                            Lim
                        );
                    false ->
                        Base = al_wrap((xao_op_cost(al_car(al_cdr(Enode))) + Pen)),
                        xao_cost_relax_sparse(
                            AllCkeys,
                            Ckeys,
                            al_cdr(Nids),
                            Cid,
                            Nid,
                            al_car(al_cdr(al_cdr(Enode))),
                            Base,
                            Cls,
                            Costs,
                            Uf,
                            Rawtbl,
                            Red,
                            Chg,
                            Lim
                        )
                end;
                false -> case (not (Ckeys =:= nil orelse Ckeys =:= [])) of
                    true -> Ncid = al_car(Ckeys),
                    xao_cost_relax_sparse(
                        AllCkeys,
                        al_cdr(Ckeys),
                        maps:get(Ncid, Cls, nil),
                        Ncid,
                        0,
                        nil,
                        -1,
                        Cls,
                        Costs,
                        Uf,
                        Rawtbl,
                        Red,
                        Chg,
                        Lim
                    );
                    false -> case ((Chg =:= nil orelse Chg =:= []) orelse (Lim =< 1)) of
                        true -> Costs;
                        false -> xao_cost_relax_sparse(
                            AllCkeys,
                            AllCkeys,
                            nil,
                            0,
                            0,
                            nil,
                            -1,
                            Cls,
                            Costs,
                            Uf,
                            Rawtbl,
                            Red,
                            nil,
                            al_wrap((Lim - 1))
                        )
                    end
                end
            end
        end
    end.

%% Use two packed slots per node ID for ordinary graphs; keep a sparse fallback for large inputs.
% -spec xao_compute_costs(list()) -> any().
xao_compute_costs(Eg) ->
    Cls = xao_eg_classes(Eg),
    Ckeys = maps:keys(Cls),
    Lim = al_wrap((al_len(Cls) + 2)),
    N = xao_eg_next(Eg),
    Uf = xao_eg_uf(Eg),
    Raw = xao_eg_raw(Eg),
    Red = xao_eg_reduced(Eg),
    case (N > 65536) of
        true -> xao_cost_relax_sparse(Ckeys, Ckeys, nil, 0, 0, nil, -1, Cls, #{}, Uf, Raw, Red, nil, Lim);
        false ->
            Costs = al_vec(lists:duplicate(al_wrap((N * 2)), -1)),
            xao_cost_relax_all(Ckeys, Ckeys, nil, 0, 0, nil, -1, Cls, Costs, Uf, Raw, Red, nil, Lim)
    end.

%% Read the chosen node from either representation, or -1 when no candidate resolved.
% -spec xao_cost_best_nid(any(), integer()) -> integer().
xao_cost_best_nid(Costs, Cid) ->
    case (is_tuple(Costs) andalso element(1, Costs) =:= al_vec) of
        true ->
            Slot = al_wrap((al_wrap((Cid * 2)) + 1)),
            case (Slot < al_len(Costs)) of
                true -> al_at(Costs, Slot);
                false -> -1
            end;
        false ->
            Entry = maps:get(Cid, Costs, nil),
            case (Entry =:= nil orelse Entry =:= []) of
                true -> -1;
                false -> al_cdr(Entry)
            end
    end.

%% Cycle-safe recursive extraction (interns best concrete node into eg for explanation)
%% Recursively extract optimal concrete child node IDs for an extracted operator application.
% -spec xao_extract_args_loop(xao_int_list(), any(), list(), xao_int_set(), any(), xao_shadow_set(), xao_int_list()) -> {values, xao_int_list(), list()}.
xao_extract_args_loop(Args, Costs, Eg, Vis, ImpureFns, Shadow, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, lists:reverse(Acc), Eg};
        false ->
            {values, Bcid, Eg1} = xao_extract_best(al_car(Args), Costs, Eg, Vis, ImpureFns, Shadow),
            xao_extract_args_loop(al_cdr(Args), Costs, Eg1, Vis, ImpureFns, Shadow, al_cons(Bcid, Acc))
    end.

%% Extract a cycle-safe minimum-cost concrete node from an e-class and intern it for proof explanation.
% -spec xao_extract_best(integer(), any(), list(), xao_int_set(), any(), xao_shadow_set()) -> {values, integer(), list()}.
xao_extract_best(Cid, Costs, Eg, Vis, ImpureFns, Shadow) ->
    Rcid = xao_find(Cid, xao_eg_uf(Eg)),
    Bnid = xao_cost_best_nid(Costs, Rcid),
    case ((Bnid < 0) orelse maps:is_key(Rcid, Vis)) of
        true -> {values, xao_pick_min_nid(Rcid, Eg), Eg};
        false ->
            Nd = maps:get(Bnid, xao_eg_raw(Eg), nil),
            case (Nd =:= nil orelse Nd =:= []) of
                true -> {values, xao_pick_min_nid(Rcid, Eg), Eg};
                false ->
                    Enode = xao_nd_enode(Nd),
                    case (al_car(Enode) =:= leaf) of
                        true -> {values, Bnid, Eg};
                        false ->
                            Vis2 = al_put(Vis, Rcid, true),
                            {values, Bcids, Eg1} = xao_extract_args_loop(al_nth(2, Enode), Costs, Eg, Vis2, ImpureFns, Shadow, nil),
                            xao_intern_raw([app, al_nth(1, Enode), Bcids], Eg1, ImpureFns, Shadow)
                    end
            end
    end.

%% Spanning-forest proof explanation (HAMT adjacency + BFS + general N-ary congruence lifting)
%% Invert a rule direction ('fwd <-> 'bwd) when traversing a proof edge in reverse.
% -spec xao_flip_dir(atom()) -> atom().
xao_flip_dir(Dir) ->
    case (Dir =:= fwd) of
        true -> bwd;
        false -> fwd
    end.

%% Add a directed edge entry to the proof-graph adjacency map.
% -spec xao_add_adj(integer(), integer(), boolean(), list(), xao_adj_map()) -> xao_adj_map().
xao_add_adj(U, V, FwdP, Edge, Adj) ->
    Old = al_map_get_or(Adj, U, nil),
    al_put(Adj, U, al_cons(al_vec([V, FwdP, Edge]), Old)).

%% Linear-map variant adding a directed edge entry while constructing the proof-graph adjacency table.
% -spec xao_add_adj_lin(integer(), integer(), boolean(), list(), xao_uniq_adj_map()) -> xao_uniq_adj_map().
xao_add_adj_lin(U, V, FwdP, Edge, Adj) ->
    Old = al_map_get_or(Adj, U, nil),
    al_put(Adj, U, al_cons(al_vec([V, FwdP, Edge]), Old)).

%% Build an undirected adjacency HAMT from all recorded rule, const-fold, and congruence proof edges.
% -spec xao_build_adj_loop(list(list()), xao_uniq_adj_map()) -> xao_uniq_adj_map().
xao_build_adj_loop(Pf, Adj) ->
    case (Pf =:= nil orelse Pf =:= []) of
        true -> Adj;
        false ->
            Edge = al_car(Pf),
            U = al_at(Edge, 0),
            V = al_at(Edge, 1),
            Adj1 = xao_add_adj_lin(U, V, true, Edge, Adj),
            Adj2 = xao_add_adj_lin(V, U, nil, Edge, Adj1),
            xao_build_adj_loop(al_cdr(Pf), Adj2)
    end.

%% Reconstruct the shortest proof-edge path from BFS parent pointers.
% -spec xao_trace_bfs(integer(), xao_bfs_par_map(), list({boolean(), list()})) -> list({boolean(), list()}).
xao_trace_bfs(Node, Par, Acc) ->
    Hit = maps:get(Node, Par, nil),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Acc;
        false -> xao_trace_bfs(al_car(Hit), Par, al_cons(al_cdr(Hit), Acc))
    end.

%% Two-stack BFS loop over the e-graph proof adjacency graph to find a shortest rewrite witness path from source to extracted e-node.
% -spec xao_bfs_step(list(list()), integer(), xao_int_list(), xao_int_list(), integer(), xao_adj_map(), xao_uniq_int_set(), xao_uniq_bfs_par_map()) -> list({boolean(), list()}).
xao_bfs_step(Nbrs, Cur, Qfront, Qback, Dst, Adj, Vis, Par) ->
    case (not (Nbrs =:= nil orelse Nbrs =:= [])) of
        true -> Rec = al_car(Nbrs),
        Nb = al_at(Rec, 0),
        case maps:is_key(Nb, Vis) of
            true -> xao_bfs_step(al_cdr(Nbrs), Cur, Qfront, Qback, Dst, Adj, Vis, Par);
            false ->
                Nvis = al_put(Vis, Nb, true),
                Steprec = [Cur | al_cons(al_at(Rec, 1), al_at(Rec, 2))],
                Npar = al_put(Par, Nb, Steprec),
                case (Nb =:= Dst) of
                    true -> xao_trace_bfs(Dst, Npar, nil);
                    false -> xao_bfs_step(al_cdr(Nbrs), Cur, Qfront, al_cons(Nb, Qback), Dst, Adj, Nvis, Npar)
                end
        end;
        false -> case (not (Qfront =:= nil orelse Qfront =:= [])) of
            true -> Ncur = al_car(Qfront),
            xao_bfs_step(al_map_get_or(Adj, Ncur, nil), Ncur, al_cdr(Qfront), Qback, Dst, Adj, Vis, Par);
            false -> case (not (Qback =:= nil orelse Qback =:= [])) of
                true -> Nf = lists:reverse(Qback),
                xao_bfs_step(al_map_get_or(Adj, al_car(Nf), nil), al_car(Nf), al_cdr(Nf), nil, Dst, Adj, Vis, Par);
                false -> nil
            end
        end
    end.

%% Find a shortest sequence of proof edges connecting two node IDs in the proof forest.
% -spec xao_bfs_path(integer(), integer(), xao_adj_map()) -> list({boolean(), list()}).
xao_bfs_path(Src, Dst, Adj) ->
    case (Src =:= Dst) of
        true -> nil;
        false ->
            V0 = al_put(#{}, Src, true),
            xao_bfs_step(al_map_get_or(Adj, Src, nil), Src, nil, nil, Dst, Adj, V0, #{})
    end.

%% Resolve a list of e-node IDs to their concrete S-expressions for congruence step lifting.
xao_exprs_of_nids(Nids, Rawtbl, Acc) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xao_exprs_of_nids(
                al_cdr(Nids),
                Rawtbl,
                al_cons(xao_nd_expr(maps:get(al_car(Nids), Rawtbl, nil)), Acc)
            )
    end.

%% Lift sub-expression rewrite steps into an enclosing N-ary operator application context.
xao_lift_arg_steps(Op, RevPrefix, Suffix, Steps, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            St = al_car(Steps),
            Sfrom = al_nth(0, St),
            Sto = al_nth(1, St),
            Srule = al_nth(2, St),
            Sdir = al_nth(3, St),
            Nfrom = al_cons(Op, xao_rev_append(RevPrefix, al_cons(Sfrom, Suffix))),
            Nto = al_cons(Op, xao_rev_append(RevPrefix, al_cons(Sto, Suffix))),
            xao_lift_arg_steps(Op, RevPrefix, Suffix, al_cdr(Steps), al_cons([Nfrom, Nto, Srule, Sdir], Acc))
    end.

%% Recursively explain and lift argument-by-argument differences across a congruence proof edge.
xao_expand_cong_args(Op, ARem, BRem, RevPrefix, Adj, Rawtbl, Depth, Acc) ->
    case ((ARem =:= nil orelse ARem =:= []) orelse (BRem =:= nil orelse BRem =:= [])) of
        true -> Acc;
        false ->
            Ai = al_car(ARem),
            Bi = al_car(BRem),
            TailA = al_cdr(ARem),
            TailB = al_cdr(BRem),
            Sub = xao_explain_nodes(Ai, Bi, Adj, Rawtbl, al_wrap((Depth - 1))),
            Suffix = xao_exprs_of_nids(TailA, Rawtbl, nil),
            Lifted = case (Sub =:= nil orelse Sub =:= []) of
                true -> nil;
                false -> xao_lift_arg_steps(Op, RevPrefix, Suffix, Sub, nil)
            end,
            Nacc = case (Lifted =:= nil orelse Lifted =:= []) of
                true -> Acc;
                false -> xao_append_fast(Acc, Lifted)
            end,
            Bexpr = xao_nd_expr(maps:get(Bi, Rawtbl, nil)),
            xao_expand_cong_args(Op, TailA, TailB, al_cons(Bexpr, RevPrefix), Adj, Rawtbl, Depth, Nacc)
    end.

%% Expand one proof-forest edge into concrete rewrite steps (direct rule/fold or congruence expansion).
xao_expand_one_edge(FwdP, Edge, Adj, Rawtbl, Depth) ->
    Kind = al_at(Edge, 2),
    U = al_at(Edge, 0),
    V = al_at(Edge, 1),
    case ((Kind =:= rule) orelse (Kind =:= 'const-fold')) of
        true ->
            Src = case al_truthy(FwdP) of
                true -> U;
                false -> V
            end,
            Dst = case al_truthy(FwdP) of
                true -> V;
                false -> U
            end,
            Rname = al_at(Edge, 3),
            Dir = case al_truthy(FwdP) of
                true -> al_at(Edge, 4);
                false -> xao_flip_dir(al_at(Edge, 4))
            end,
            Tu = xao_nd_expr(maps:get(Src, Rawtbl, nil)),
            Tv = xao_nd_expr(maps:get(Dst, Rawtbl, nil)),
            case (Tu =:= Tv) of
                true -> nil;
                false -> [[Tu, Tv, Rname, Dir]]
            end;
        false ->
            N1 = case al_truthy(FwdP) of
                true -> U;
                false -> V
            end,
            N2 = case al_truthy(FwdP) of
                true -> V;
                false -> U
            end,
            E1 = xao_nd_enode(maps:get(N1, Rawtbl, nil)),
            E2 = xao_nd_enode(maps:get(N2, Rawtbl, nil)),
            case ((al_car(E1) =:= app) andalso (al_car(E2) =:= app)) of
                true -> xao_expand_cong_args(al_nth(1, E1), al_nth(2, E1), al_nth(2, E2), nil, Adj, Rawtbl, Depth, nil);
                false -> nil
            end
    end.

%% Flatten a BFS path of proof edges into a linear sequence of concrete rewrite steps.
xao_expand_path(Path, Adj, Rawtbl, Depth, Acc) ->
    case (Path =:= nil orelse Path =:= []) of
        true -> Acc;
        false ->
            Rec = al_car(Path),
            Sub = xao_expand_one_edge(al_car(Rec), al_cdr(Rec), Adj, Rawtbl, Depth),
            Nacc = case (Sub =:= nil orelse Sub =:= []) of
                true -> Acc;
                false -> xao_append_fast(Acc, Sub)
            end,
            xao_expand_path(al_cdr(Path), Adj, Rawtbl, Depth, Nacc)
    end.

%% Generate an equational rewrite step sequence between two e-node IDs up to a recursion depth cap.
xao_explain_nodes(U, V, Adj, Rawtbl, Depth) ->
    case ((U =:= V) orelse (Depth =< 0)) of
        true -> nil;
        false ->
            Tu = xao_nd_expr(maps:get(U, Rawtbl, nil)),
            Tv = xao_nd_expr(maps:get(V, Rawtbl, nil)),
            case (Tu =:= Tv) of
                true -> nil;
                false ->
                    Path = xao_bfs_path(U, V, Adj),
                    xao_expand_path(Path, Adj, Rawtbl, Depth, nil)
            end
    end.

%% Locate a later proof step returning to an already-seen expression so redundant cycles can be cut.
xao_find_loop_tail(Target, Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> nil;
        false -> case (al_nth(1, al_car(Steps)) =:= Target) of
            true -> al_cons(true, al_cdr(Steps));
            false -> xao_find_loop_tail(Target, al_cdr(Steps))
        end
    end.

%% Excise redundant rewrite loops from a generated proof step chain.
xao_prune_steps(Steps, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            St = al_car(Steps),
            Loop = xao_find_loop_tail(al_nth(0, St), Steps),
            case (not (Loop =:= nil orelse Loop =:= [])) of
                true -> xao_prune_steps(al_cdr(Loop), Acc);
                false -> xao_prune_steps(al_cdr(Steps), al_cons(St, Acc))
            end
    end.

%% Extract a pruned, shortest-path equational proof certificate between original and extracted e-nodes.
xao_explain(Src, Dst, Eg) ->
    Adj = xao_build_adj_loop(xao_eg_pedges(Eg), #{}),
    Rawsteps = xao_explain_nodes(Src, Dst, Adj, xao_eg_raw(Eg), 64),
    xao_prune_steps(Rawsteps, nil).

%% Drop laws referencing any lexically shadowed symbol before proof verification.
xao_filter_unshadowed_laws_loop(Laws, Shadow, Acc) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Law = al_car(Laws),
            case (al_truthy(xao_pat_uses_shadow_p(xao_law_lhs(Law), Shadow)) orelse
                al_truthy(xao_pat_uses_shadow_p(xao_law_rhs(Law), Shadow))) of
                true -> xao_filter_unshadowed_laws_loop(al_cdr(Laws), Shadow, Acc);
                false -> xao_filter_unshadowed_laws_loop(al_cdr(Laws), Shadow, al_cons(Law, Acc))
            end
    end.

%% Filter the law list to only unshadowed laws, short-circuiting when the shadow map is empty.
xao_filter_unshadowed_laws(Laws, Shadow) ->
    case ((Shadow =:= nil orelse Shadow =:= []) orelse (al_len(Shadow) =:= 0)) of
        true -> Laws;
        false -> xao_filter_unshadowed_laws_loop(Laws, Shadow, nil)
    end.

%% Iterative pre-scan checking whether an expression calls any unshadowed law-indexed or constant-foldable operator so irrelevant expressions bypass e-graph building.
xao_expr_has_relevant_op_loop(Stk, RelOps, Shadow) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Cur = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((not (is_list(Cur) andalso Cur =/= [])) orelse
                (not is_atom(al_car(Cur))) orelse
                (not al_truthy(xao_proper_list_p(Cur))) orelse
                al_truthy(xao_special_opaque_head_p(al_car(Cur))) orelse
                maps:is_key(al_car(Cur), Shadow)) of
                true -> xao_expr_has_relevant_op_loop(Rem, RelOps, Shadow);
                false -> case maps:is_key(al_car(Cur), RelOps) of
                    true -> true;
                    false -> xao_expr_has_relevant_op_loop(xao_rev_append(al_cdr(Cur), Rem), RelOps, Shadow)
                end
            end
    end.

%% Root-to-lambda operator paths in pre-order (quoted data skipped), one reversed head list per literal lambda.
xao_lambda_paths_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            It = al_car(Stk),
            E = al_car(It),
            Path = al_cdr(It),
            Rem = al_cdr(Stk),
            case ((not (is_list(E) andalso E =/= [])) orelse al_truthy(xao_fl_form_p(E))) of
                true -> xao_lambda_paths_loop(Rem, Acc);
                false -> case ((al_car(E) =:= quote) orelse (al_car(E) =:= quasiquote)) of
                    true -> xao_lambda_paths_loop(Rem, Acc);
                    false -> P2 = al_cons(case is_atom(al_car(E)) of
    true -> al_car(E);
    false -> 'xao-call'
end, Path),
                    xao_lambda_paths_loop(
                        xao_push_path_items(E, P2, Rem),
                        case (al_car(E) =:= lambda) of
                            true -> al_cons(Path, Acc);
                            false -> Acc
                        end
                    )
                end
            end
    end.

%% Push every element of a (possibly dotted) list with the same parent path onto the lambda-path worklist.
xao_push_path_items(Xs, Path, Stk) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xao_push_path_items(al_cdr(Xs), Path, al_cons(al_cons(al_car(Xs), Path), Stk));
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Stk;
            false -> al_cons(al_cons(Xs, Path), Stk)
        end
    end.

%% A rewrite must not move, duplicate, drop or create a literal `(lambda ...)`: the compiler checks literal lambdas
%% statically in call heads, typed bindings and fn-typed arguments (and xa-try exempts them), so that can change compilation.
% -spec xao_lambda_moved_p(any(), any()) -> boolean().
xao_lambda_moved_p(Expr, Cand) ->
    (not (xao_lambda_paths_loop([[Expr]], nil) =:= xao_lambda_paths_loop([[Cand]], nil))).

%% Heads whose slot 0 the compiler reads as a constructor tag: a quoted '__pvec / '__struct_* symbol or an ADT tag
%% number there makes the call a pvec, struct or data value statically.
% -spec xao_vec_like_head_p(any()) -> boolean().
xao_vec_like_head_p(H) ->
    ((H =:= vec) orelse (H =:= '__xa_raw_f64_struct') orelse (H =:= '__xa_raw_i64_struct')).

%% Literal that may act as a constructor tag (number, string, float or quoted form); variables and calls never do.
% -spec xao_tag_lit_p(any()) -> boolean().
xao_tag_lit_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case (al_car(X) =:= quote) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xao_fl_form_p(X)
            end;
        false -> (not is_atom(X))
    end.

%% Printed keys of the literal slot-0 tags of every vec-like call (quoted data skipped), one per call.
xao_vec_tags_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((not (is_list(E) andalso E =/= [])) orelse al_truthy(xao_fl_form_p(E))) of
                true -> xao_vec_tags_loop(Rem, Acc);
                false -> case ((al_car(E) =:= quote) orelse (al_car(E) =:= quasiquote)) of
                    true -> xao_vec_tags_loop(Rem, Acc);
                    false -> xao_vec_tags_loop(
                        xao_push_vec_or_pair(E, Rem),
                        case (al_truthy(xao_vec_like_head_p(al_car(E))) andalso
                            al_pairp(al_cdr(E)) andalso
                            al_truthy(xao_tag_lit_p(al_car(al_cdr(E))))) of
                            true -> al_cons(format_sexp(al_car(al_cdr(E))), Acc);
                            false -> Acc
                        end
                    )
                end
            end
    end.

%% Count how many times each key occurs in a list of strings.
% -spec xao_count_keys(any(), #{string() => integer()}) -> any().
xao_count_keys(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xao_count_keys(al_cdr(Ks), al_put(M, al_car(Ks), al_wrap((al_map_get_or(M, al_car(Ks), 0) + 1))))
    end.

%% True when a rewrite puts a literal into the tag slot of more vec-like calls than before (F1: a folded '__pvec,
%% '__struct_* or ADT number would retype a plain (vec ...) and can break compilation).
% -spec xao_vec_tag_created_p(any(), any()) -> boolean().
xao_vec_tag_created_p(Expr, Cand) ->
    Kc = xao_vec_tags_loop([Cand], nil),
    case (not (Kc =:= nil orelse Kc =:= [])) of
        true ->
            begin
                Me = xao_count_keys(xao_vec_tags_loop([Expr], nil), #{}),
                Mc = xao_count_keys(Kc, #{}),
                xao_some_key_grew_p(maps:keys(Mc), Mc, Me)
            end;
        false -> nil
    end.

%% True when some key has a larger count in `mc` than in `me`.
% -spec xao_some_key_grew_p(any(), any(), any()) -> boolean().
xao_some_key_grew_p(Ks, Mc, Me) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (maps:get(al_car(Ks), Mc, nil) > al_map_get_or(Me, al_car(Ks), 0)) of
            true -> true;
            false -> xao_some_key_grew_p(al_cdr(Ks), Mc, Me)
        end
    end.

%% Keep a vec-like call's original slot-0 argument when its separate optimization produced a new literal (F1).
xao_keep_vec_tag(Hd, Args, Oargs) ->
    case (al_truthy(xao_vec_like_head_p(Hd)) andalso
        (is_list(Args) andalso Args =/= []) andalso
        (is_list(Oargs) andalso Oargs =/= []) andalso
        al_truthy(xao_tag_lit_p(al_car(Oargs))) andalso
        (not (al_car(Oargs) =:= al_car(Args)))) of
        true -> al_cons(al_car(Args), al_cdr(Oargs));
        false -> Oargs
    end.

%% Run proof-carrying e-graph saturation on a single expression (with opaque subforms already optimized)
%% Returns (values opt-expr steps verified-p changed-p)
xao_egraph_optimize_single(Expr, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars) ->
    xao_egraph_optimize_single_k(Expr, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, nil).

%% E-graph optimization where k (nil or the declared return class) marks expr as a def body root for the root exception.
xao_egraph_optimize_single_k(Expr, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, K) ->
    case ((not (is_list(Expr) andalso Expr =/= [])) orelse
        (not is_atom(al_car(Expr))) orelse
        (not al_truthy(xao_proper_list_p(Expr))) orelse
        al_truthy(xao_special_opaque_head_p(al_car(Expr))) orelse
        maps:is_key(al_car(Expr), Shadow)) of
        true -> {values, Expr, nil, true, nil};
        false ->
            LawIdx = xao_ensure_law_index(Laws),
            LitRules = al_at(LawIdx, 2),
            RelOps = al_at(LawIdx, 3),
            case ((LitRules =:= nil orelse LitRules =:= []) andalso
                (not al_truthy(xao_expr_has_relevant_op_loop([Expr], RelOps, Shadow)))) of
                true -> {values, Expr, nil, true, nil};
                false ->
                    Ares = begin
                        % with-arena
                        {values, RootNid, Eg1} = xao_add_expr(Expr, xao_eg_empty(), ImpureFns, Shadow),
                        {values, _Iters, Eg2} = xao_sat_loop(
                            Eg1,
                            RootNid,
                            LawIdx,
                            0,
                            MaxIters,
                            NodeCap,
                            ImpureFns,
                            Shadow,
                            IntVars,
                            case (K =:= nil orelse K =:= []) of
                                true -> nil;
                                false -> al_cons(RootNid, K)
                            end
                        ),
                        case al_null(xao_eg_pedges(Eg2)) of
                            true -> nil;
                            false ->
                                Costs = xao_compute_costs(Eg2),
                                RootCid = xao_find(RootNid, xao_eg_uf(Eg2)),
                                {values, BestNid, Eg3} = xao_extract_best(RootCid, Costs, Eg2, #{}, ImpureFns, Shadow),
                                Nd = maps:get(BestNid, xao_eg_raw(Eg3), nil),
                                case (Nd =:= nil orelse Nd =:= []) of
                                    true -> nil;
                                    false ->
                                        Cand = xao_nd_expr(Nd),
                                        case ((Cand =:= Expr) orelse
                                            al_truthy(xao_lambda_moved_p(Expr, Cand)) orelse
                                            al_truthy(xao_vec_tag_created_p(Expr, Cand))) of
                                            true -> nil;
                                            false ->
                                                Steps = xao_explain(RootNid, BestNid, Eg3),
                                                Ok = case (Steps =:= nil orelse Steps =:= []) of
                                                    true -> (Expr =:= Cand);
                                                    false -> xao_verify_chain_loop_k(Expr, Cand, Steps, al_at(LawIdx, 4), ImpureFns, Shadow, IntVars, K)
                                                end,
                                                case al_truthy(Ok) of
                                                    true -> al_vec([Cand, Steps]);
                                                    false -> 0
                                                end
                                        end
                                end
                        end
                    end,
                    case (Ares =:= nil orelse Ares =:= []) of
                        true -> {values, Expr, nil, true, nil};
                        false -> case (is_tuple(Ares) andalso element(1, Ares) =:= al_vec) of
                            true -> {values, al_at(Ares, 0), al_at(Ares, 1), true, true};
                            false -> {values, Expr, nil, nil, nil}
                        end
                    end
            end
    end.

%% Recursive bottom-up optimizer preserving quote, let/let* bindings, lambda params,
%% mv-let vars, case keys, setq target, etc., while tracking lexical shadowing, types & proof certs.
%% Extract non-nil per-binding proof certificates from a list of let/let* binding cert records.
xao_bcerts_pcerts(Bcerts, Acc) ->
    case (Bcerts =:= nil orelse Bcerts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Bc = al_car(Bcerts),
            case ((not (Bc =:= nil orelse Bc =:= [])) andalso (not al_null(al_at(Bc, 3)))) of
                true -> xao_bcerts_pcerts(al_cdr(Bcerts), al_cons(al_at(Bc, 3), Acc));
                false -> xao_bcerts_pcerts(al_cdr(Bcerts), Acc)
            end
    end.

%% Remove any variables mutated by `setq` inside `expr` from the known-integer-variable map so rewrite preconditions never assume stale types.
xao_drop_setq_iv(Expr, HasSetq, Iv) ->
    case ((HasSetq =:= nil orelse HasSetq =:= []) orelse (al_len(Iv) =:= 0)) of
        true -> Iv;
        false -> xao_intvars_del_syms(xao_collect_setq_vars(Expr, nil), Iv)
    end.

%% Remove variables mutated by `setq` across a list of expressions from the known-integer-variable map.
xao_drop_setq_iv_list(Exprs, HasSetq, Iv) ->
    case ((HasSetq =:= nil orelse HasSetq =:= []) orelse (al_len(Iv) =:= 0)) of
        true -> Iv;
        false -> xao_intvars_del_syms(xao_collect_setq_vars_list(Exprs, nil), Iv)
    end.

%% Optimize a sequence of expressions in order while invalidating type facts after any setq.
xao_opt_expr_list(Exprs, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, Acc, Certs, AllOk, AnyChg) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> {values, lists:reverse(Acc), AllOk, AnyChg, lists:reverse(Certs)};
        false ->
            {values, Oe, Steps, Ok, Chg, Pcert} = xao_optimize_expr_rec(al_car(Exprs), Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq),
            Iv1 = xao_drop_setq_iv(al_car(Exprs), HasSetq, IntVars),
            xao_opt_expr_list(
                al_cdr(Exprs),
                Laws,
                MaxIters,
                NodeCap,
                ImpureFns,
                Shadow,
                Iv1,
                HasSetq,
                al_cons(Oe, Acc),
                al_cons(Pcert, Certs),
                case al_truthy(AllOk) of true -> Ok; false -> nil end,
                case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
            )
    end.

%% Optimize parallel let/par-let binding RHS expressions and collect per-binding proof certs.
xao_opt_bindings(Binds, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, Acc, Bcerts, AllOk, AnyChg) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, lists:reverse(Acc), AllOk, AnyChg, lists:reverse(Bcerts)};
        false ->
            B = al_car(Binds),
            case ((is_list(B) andalso B =/= []) andalso al_truthy(xao_list_len_eq_fast(B, 2))) of
                true ->
                    {values, Ov, Steps, Ok, Chg, Pcert} = xao_optimize_expr_rec(
                        al_car(al_cdr(B)),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq
                    ),
                    Iv1 = xao_drop_setq_iv(al_car(al_cdr(B)), HasSetq, IntVars),
                    Bc = al_vec([xao_bind_var_sym(B), al_car(al_cdr(B)), Ov, Pcert]),
                    xao_opt_bindings(
                        al_cdr(Binds),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        Iv1,
                        HasSetq,
                        al_cons([al_car(B), Ov], Acc),
                        al_cons(Bc, Bcerts),
                        case al_truthy(AllOk) of true -> Ok; false -> nil end,
                        case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                    );
                false ->
                    xao_opt_bindings(
                        al_cdr(Binds),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        al_cons(B, Acc),
                        al_cons(nil, Bcerts),
                        AllOk,
                        AnyChg
                    )
            end
    end.

%% Optimize sequential let* binding RHSes while incrementally updating lexical shadow and type maps.
xao_opt_letstar_bindings(Binds, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, Muts, Acc, Bcerts, AllOk, AnyChg) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, lists:reverse(Acc), Shadow, IntVars, al_vec([AllOk, AnyChg, lists:reverse(Bcerts)])};
        false ->
            B = al_car(Binds),
            case ((is_list(B) andalso B =/= []) andalso al_truthy(xao_list_len_eq_fast(B, 2))) of
                true ->
                    {values, Ov, Steps, Ok, Chg, Pcert} = xao_optimize_expr_rec(
                        al_car(al_cdr(B)),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq
                    ),
                    Nb = [al_car(B), Ov],
                    Vs = xao_bind_var_sym(Nb),
                    Sh1 = case (Vs =:= nil orelse Vs =:= []) of
                        true -> Shadow;
                        false -> al_put(Shadow, Vs, true)
                    end,
                    Iv0 = xao_drop_setq_iv(al_car(al_cdr(B)), HasSetq, IntVars),
                    Iv1 = case (Muts =:= nil orelse Muts =:= []) of
                        true -> xao_bind_update_intvars(Nb, Shadow, Iv0);
                        false -> xao_intvars_del_syms(Muts, xao_bind_update_intvars(Nb, Shadow, Iv0))
                    end,
                    Bc = al_vec([Vs, al_car(al_cdr(B)), Ov, Pcert]),
                    xao_opt_letstar_bindings(
                        al_cdr(Binds),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Sh1,
                        Iv1,
                        HasSetq,
                        Muts,
                        al_cons(Nb, Acc),
                        al_cons(Bc, Bcerts),
                        case al_truthy(AllOk) of true -> Ok; false -> nil end,
                        case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                    );
                false ->
                    xao_opt_letstar_bindings(
                        al_cdr(Binds),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        Muts,
                        al_cons(B, Acc),
                        al_cons(nil, Bcerts),
                        AllOk,
                        AnyChg
                    )
            end
    end.

%% Symbols the compiler reads as a cond catch-all test (t, else, otherwise when not bound): a rewritten test must
%% never become one, since an unbound `else` is an error as an expression but a catch-all as a test.
% -spec xao_cond_marker_p(any()) -> boolean().
xao_cond_marker_p(X) ->
    case is_atom(X) of
        true ->
            begin
                S = string:lowercase(al_str(X)),
                ((S =:= "t") orelse (S =:= "else") orelse (S =:= "otherwise"))
            end;
        false -> nil
    end.

%% The match/recv-match guard marker (`:when`, compared case-insensitively like the compiler).
% -spec xao_when_kw_p(any()) -> boolean().
xao_when_kw_p(X) ->
    (is_atom(X) andalso (string:lowercase(al_str(X)) =:= ":when")).

%% Guardless clause body after optimization: a first form rewritten into the `:when` marker would be re-read as a
%% guard, so the original first form (never `:when` in a valid guardless clause) is put back.
xao_guardless_body_fix(Body, Obody) ->
    case ((is_list(Obody) andalso Obody =/= []) andalso
        al_truthy(xao_when_kw_p(al_car(Obody))) andalso
        (not al_truthy(xao_when_kw_p(al_car(Body))))) of
        true -> al_cons(al_car(Body), al_cdr(Obody));
        false -> Obody
    end.

%% Optimize cond clause tests and bodies while preserving else/t markers and tracking setq mutations.
xao_opt_cond_clauses(Clauses, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, Acc, Certs, AllOk, AnyChg) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, lists:reverse(Acc), AllOk, AnyChg, al_vec([opaque, Certs])};
        false ->
            Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl))) of
                true ->
                    Iv1 = xao_drop_setq_iv_list(Cl, HasSetq, IntVars),
                    case (al_pairp(al_cdr(Cl)) andalso ((al_car(Cl) =:= 'else') orelse (al_car(Cl) =:= true))) of
                        true ->
                            {values, Obody, Ok, Chg, Bcerts} = xao_opt_expr_list(
                                al_cdr(Cl),
                                Laws,
                                MaxIters,
                                NodeCap,
                                ImpureFns,
                                Shadow,
                                IntVars,
                                HasSetq,
                                nil,
                                nil,
                                true,
                                nil
                            ),
                            xao_opt_cond_clauses(
                                al_cdr(Clauses),
                                Laws,
                                MaxIters,
                                NodeCap,
                                ImpureFns,
                                Shadow,
                                Iv1,
                                HasSetq,
                                al_cons(al_cons(al_car(Cl), Obody), Acc),
                                xao_append_fast(Bcerts, Certs),
                                case al_truthy(AllOk) of true -> Ok; false -> nil end,
                                case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                            );
                        false ->
                            {values, Ocl0, Ok_1, Chg0, Ccerts} = xao_opt_expr_list(
                                Cl,
                                Laws,
                                MaxIters,
                                NodeCap,
                                ImpureFns,
                                Shadow,
                                IntVars,
                                HasSetq,
                                nil,
                                nil,
                                true,
                                nil
                            ),
                            Ocl = case ((not (al_car(Ocl0) =:= al_car(Cl))) andalso al_truthy(xao_cond_marker_p(al_car(Ocl0)))) of
                                true -> al_cons(al_car(Cl), al_cdr(Ocl0));
                                false -> Ocl0
                            end,
                            Chg_1 = case al_truthy(Chg0) of true -> ((Ocl =:= Ocl0) orelse (not (Ocl =:= Cl))); false -> nil end,
                            Ccerts1 = case (Ocl =:= Ocl0) of
                                true -> Ccerts;
                                false -> al_cons(nil, al_cdr(Ccerts))
                            end,
                            xao_opt_cond_clauses(
                                al_cdr(Clauses),
                                Laws,
                                MaxIters,
                                NodeCap,
                                ImpureFns,
                                Shadow,
                                Iv1,
                                HasSetq,
                                al_cons(Ocl, Acc),
                                xao_append_fast(Ccerts1, Certs),
                                case al_truthy(AllOk) of true -> Ok_1; false -> nil end,
                                case AnyChg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Chg_1 end
                            )
                    end;
                false ->
                    xao_opt_cond_clauses(
                        al_cdr(Clauses),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        al_cons(Cl, Acc),
                        Certs,
                        AllOk,
                        AnyChg
                    )
            end
    end.

%% Optimize case branch bodies while keeping literal dispatch keys untouched.
xao_opt_case_clauses(Clauses, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, Acc, Certs, AllOk, AnyChg) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, lists:reverse(Acc), AllOk, AnyChg, al_vec([opaque, Certs])};
        false ->
            Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true ->
                    {values, Obody, Ok, Chg, Bcerts} = xao_opt_expr_list(
                        al_cdr(Cl),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        nil,
                        nil,
                        true,
                        nil
                    ),
                    xao_opt_case_clauses(
                        al_cdr(Clauses),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        al_cons(al_cons(al_car(Cl), Obody), Acc),
                        xao_append_fast(Bcerts, Certs),
                        case al_truthy(AllOk) of true -> Ok; false -> nil end,
                        case AnyChg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg end
                    );
                false ->
                    xao_opt_case_clauses(
                        al_cdr(Clauses),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        al_cons(Cl, Acc),
                        Certs,
                        AllOk,
                        AnyChg
                    )
            end
    end.

%% Optimize match :when guards and bodies with pattern-bound variables shadowed.
xao_opt_match_clauses(Clauses, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, Acc, Certs, AllOk, AnyChg) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, lists:reverse(Acc), AllOk, AnyChg, al_vec([opaque, Certs])};
        false ->
            Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xao_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true ->
                    {values, Pat, HasG, Guard, Body, Wkw} = xao_split_match_clause(Cl),
                    Pvars = xao_collect_match_pat_vars(Pat, nil),
                    Csh = xao_shadow_add_syms(Pvars, Shadow),
                    Civ = xao_intvars_del_syms(Pvars, IntVars),
                    case al_truthy(HasG) of
                        true ->
                            {values, Og, _Gs, Ok1, Chg1, Gpc} = xao_optimize_expr_rec(Guard, Laws, MaxIters, NodeCap, ImpureFns, Csh, Civ, HasSetq),
                            Civ1 = xao_drop_setq_iv(Guard, HasSetq, Civ),
                            {values, Obody, Ok2, Chg2, Bcerts} = xao_opt_expr_list(Body, Laws, MaxIters, NodeCap, ImpureFns, Csh, Civ1, HasSetq, nil, nil, true, nil),
                            xao_opt_match_clauses(
                                al_cdr(Clauses),
                                Laws,
                                MaxIters,
                                NodeCap,
                                ImpureFns,
                                Shadow,
                                IntVars,
                                HasSetq,
                                al_cons([Pat | [Wkw | al_cons(Og, Obody)]], Acc),
                                xao_append_fast(al_cons(Gpc, Bcerts), Certs),
                                case al_truthy(AllOk) of
                                    true ->
                                        case al_truthy(Ok1) of true -> Ok2; false -> nil end;
                                    false -> nil
                                end,
                                case AnyChg of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        case Chg1 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Chg2 end
                                end
                            );
                        false ->
                            {values, Obody0, Ok, Chg0, Bcerts_1} = xao_opt_expr_list(Body, Laws, MaxIters, NodeCap, ImpureFns, Csh, Civ, HasSetq, nil, nil, true, nil),
                            Obody_1 = xao_guardless_body_fix(Body, Obody0),
                            Chg = case al_truthy(Chg0) of
                                true ->
                                    ((Obody_1 =:= Obody0) orelse (not (Obody_1 =:= Body)));
                                false -> nil
                            end,
                            Bcerts1 = case (Obody_1 =:= Obody0) of
                                true -> Bcerts_1;
                                false -> al_cons(nil, al_cdr(Bcerts_1))
                            end,
                            xao_opt_match_clauses(
                                al_cdr(Clauses),
                                Laws,
                                MaxIters,
                                NodeCap,
                                ImpureFns,
                                Shadow,
                                IntVars,
                                HasSetq,
                                al_cons(al_cons(Pat, Obody_1), Acc),
                                xao_append_fast(Bcerts1, Certs),
                                case al_truthy(AllOk) of true -> Ok; false -> nil end,
                                case AnyChg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Chg end
                            )
                    end;
                false ->
                    xao_opt_match_clauses(
                        al_cdr(Clauses),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        al_cons(Cl, Acc),
                        Certs,
                        AllOk,
                        AnyChg
                    )
            end
    end.

%% Optimize recv-match timeout expressions, :when guards, and branch bodies while respecting pattern bindings.
xao_opt_recv_clauses(Clauses, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, Acc, Certs, AllOk, AnyChg) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> {values, lists:reverse(Acc), AllOk, AnyChg, al_vec([opaque, Certs])};
        false ->
            Cl = al_car(Clauses),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xao_proper_list_p(Cl))) of
                true ->
                    case (al_pairp(al_car(Cl)) andalso
                        is_atom(al_car(al_car(Cl))) andalso
                        (string:lowercase(al_str(al_car(al_car(Cl)))) =:= ":after")) of
                        true -> A0 = al_car(Cl),
                        HasTo = al_pairp(al_cdr(A0)),
                        case al_truthy(HasTo) of
                            true ->
                                {values, Oto, _Ts, Ok1, Chg1, Tpc} = xao_optimize_expr_rec(
                                    al_car(al_cdr(A0)),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars,
                                    HasSetq
                                ),
                                Iv1 = xao_drop_setq_iv(al_car(al_cdr(A0)), HasSetq, IntVars),
                                {values, Obody, Ok2, Chg2, Bcerts} = xao_opt_expr_list(
                                    al_cdr(Cl),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Shadow,
                                    Iv1,
                                    HasSetq,
                                    nil,
                                    nil,
                                    true,
                                    nil
                                ),
                                Na0 = [al_car(A0) | al_cons(Oto, al_cdr(al_cdr(A0)))],
                                xao_opt_recv_clauses(
                                    al_cdr(Clauses),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars,
                                    HasSetq,
                                    al_cons(al_cons(Na0, Obody), Acc),
                                    xao_append_fast(al_cons(Tpc, Bcerts), Certs),
                                    case al_truthy(AllOk) of
                                        true ->
                                            case al_truthy(Ok1) of true -> Ok2; false -> nil end;
                                        false -> nil
                                    end,
                                    case AnyChg of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case Chg1 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Chg2 end
                                    end
                                );
                            false ->
                                {values, Obody_1, Ok, Chg, Bcerts_1} = xao_opt_expr_list(
                                    al_cdr(Cl),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars,
                                    HasSetq,
                                    nil,
                                    nil,
                                    true,
                                    nil
                                ),
                                xao_opt_recv_clauses(
                                    al_cdr(Clauses),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars,
                                    HasSetq,
                                    al_cons(al_cons(A0, Obody_1), Acc),
                                    xao_append_fast(Bcerts_1, Certs),
                                    case al_truthy(AllOk) of true -> Ok; false -> nil end,
                                    case AnyChg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Chg end
                                )
                        end;
                        false -> case al_pairp(al_cdr(Cl)) of
                            true -> {values, Pat, HasG, Guard, Body, Wkw} = xao_split_match_clause(Cl),
                            Pvars = xao_collect_match_pat_vars(Pat, nil),
                            Csh = xao_shadow_add_syms(Pvars, Shadow),
                            Civ = xao_intvars_del_syms(Pvars, IntVars),
                            case al_truthy(HasG) of
                                true ->
                                    {values, Og, _Gs, Ok1_1, Chg1_1, Gpc} = xao_optimize_expr_rec(Guard, Laws, MaxIters, NodeCap, ImpureFns, Csh, Civ, HasSetq),
                                    Civ1 = xao_drop_setq_iv(Guard, HasSetq, Civ),
                                    {values, Obody_2, Ok2_1, Chg2_1, Bcerts_2} = xao_opt_expr_list(Body, Laws, MaxIters, NodeCap, ImpureFns, Csh, Civ1, HasSetq, nil, nil, true, nil),
                                    xao_opt_recv_clauses(
                                        al_cdr(Clauses),
                                        Laws,
                                        MaxIters,
                                        NodeCap,
                                        ImpureFns,
                                        Shadow,
                                        IntVars,
                                        HasSetq,
                                        al_cons([Pat | [Wkw | al_cons(Og, Obody_2)]], Acc),
                                        xao_append_fast(al_cons(Gpc, Bcerts_2), Certs),
                                        case al_truthy(AllOk) of
                                            true ->
                                                case al_truthy(Ok1_1) of true -> Ok2_1; false -> nil end;
                                            false -> nil
                                        end,
                                        case AnyChg of
                                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                            _ ->
                                                case Chg1_1 of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> Chg2_1 end
                                        end
                                    );
                                false ->
                                    {values, Obody0, Ok_1, Chg0, Bcerts_3} = xao_opt_expr_list(Body, Laws, MaxIters, NodeCap, ImpureFns, Csh, Civ, HasSetq, nil, nil, true, nil),
                                    Obody_3 = xao_guardless_body_fix(Body, Obody0),
                                    Chg_1 = case al_truthy(Chg0) of
                                        true ->
                                            ((Obody_3 =:= Obody0) orelse (not (Obody_3 =:= Body)));
                                        false -> nil
                                    end,
                                    Bcerts1 = case (Obody_3 =:= Obody0) of
                                        true -> Bcerts_3;
                                        false -> al_cons(nil, al_cdr(Bcerts_3))
                                    end,
                                    xao_opt_recv_clauses(
                                        al_cdr(Clauses),
                                        Laws,
                                        MaxIters,
                                        NodeCap,
                                        ImpureFns,
                                        Shadow,
                                        IntVars,
                                        HasSetq,
                                        al_cons(al_cons(Pat, Obody_3), Acc),
                                        xao_append_fast(Bcerts1, Certs),
                                        case al_truthy(AllOk) of true -> Ok_1; false -> nil end,
                                        case AnyChg of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> Chg_1 end
                                    )
                            end;
                            false -> xao_opt_recv_clauses(
                                al_cdr(Clauses),
                                Laws,
                                MaxIters,
                                NodeCap,
                                ImpureFns,
                                Shadow,
                                IntVars,
                                HasSetq,
                                al_cons(Cl, Acc),
                                Certs,
                                AllOk,
                                AnyChg
                            )
                        end
                    end;
                false ->
                    xao_opt_recv_clauses(
                        al_cdr(Clauses),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        HasSetq,
                        al_cons(Cl, Acc),
                        Certs,
                        AllOk,
                        AnyChg
                    )
            end
    end.

%% Single-pass classification of a regular call's subexpressions:
%%   0 = no special/shadowed descendant AND no relevant law/const-fold op (skip completely!)
%%   1 = no special/shadowed descendant, HAS relevant op (run e-graph directly)
%%   2 = HAS special/shadowed descendant (optimize children bottom-up first)
xao_classify_expr_loop(Stk, RelOps, Shadow, HasRel) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            case al_truthy(HasRel) of
                true -> 1;
                false -> 0
            end;
        false ->
            Cur = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(Cur) andalso Cur =/= [])) of
                true -> xao_classify_expr_loop(Rem, RelOps, Shadow, HasRel);
                false ->
                    Hd = al_car(Cur),
                    case (not is_atom(Hd)) of
                        true -> 2;
                        false -> case (Hd =:= quote) of
                            true -> xao_classify_expr_loop(Rem, RelOps, Shadow, HasRel);
                            false -> case (al_truthy(xao_special_opaque_head_p(Hd)) orelse maps:is_key(Hd, Shadow)) of
                                true -> 2;
                                false -> case al_truthy(xao_proper_list_p(al_cdr(Cur))) of
                                    true -> xao_classify_expr_loop(
                                        xao_rev_append(al_cdr(Cur), Rem),
                                        RelOps,
                                        Shadow,
                                        case HasRel of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                maps:is_key(Hd, RelOps)
                                        end
                                    );
                                    false -> 2
                                end
                            end
                        end
                    end
            end
    end.

%% Bottom-up AST optimizer preserving special forms, lexical shadowing, setq invalidation, and structured proof certs.
xao_optimize_expr_rec(Expr, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq) ->
    xao_optimize_expr_rec_k(Expr, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, nil).

%% xao-optimize-expr-rec where root-k (nil or a declared return class) applies the root exception to expr itself only;
%% every nested call goes through xao-optimize-expr-rec, so no subexpression can narrow.
xao_optimize_expr_rec_k(Expr, Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq, RootK) ->
    case ((not (is_list(Expr) andalso Expr =/= [])) orelse (not al_truthy(xao_proper_list_p(Expr)))) of
        true -> {values, Expr, nil, true, nil, nil};
        false ->
            Hd = al_car(Expr),
            case (not is_atom(Hd)) of
                true -> Iv1 = xao_drop_setq_iv(Hd, HasSetq, IntVars),
                {values, Oargs, Ok2, Chg2, Acerts} = xao_opt_expr_list(
                    al_cdr(Expr),
                    Laws,
                    MaxIters,
                    NodeCap,
                    ImpureFns,
                    Shadow,
                    Iv1,
                    HasSetq,
                    nil,
                    nil,
                    true,
                    nil
                ),
                {values, case al_truthy(Chg2) of
    true -> al_cons(Hd, Oargs);
    false -> Expr
end, nil, Ok2, Chg2, case al_truthy(Chg2) of
    true -> al_vec([opaque, al_cons(nil, Acerts)]);
    false -> nil
end};
                false -> case ((Hd =:= quote) orelse
                    (Hd =:= quasiquote) orelse
                    (Hd =:= unquote) orelse
                    (Hd =:= 'unquote-splicing')) of
                    true -> {values, Expr, nil, true, nil, nil};
                    false -> case (((Hd =:= 'let') orelse (Hd =:= 'par-let')) andalso (xao_proper_list_len(Expr) >= 3)) of
                        true -> case (not al_truthy(xao_proper_list_p(al_car(al_cdr(Expr))))) of
                            true -> {values, Expr, nil, true, nil, nil};
                            false ->
                                Muts = case al_truthy(HasSetq) of
                                    true -> xao_collect_setq_vars_list(al_cdr(al_cdr(Expr)), xao_binds_rhs_setq_syms(al_car(al_cdr(Expr)), nil));
                                    false -> nil
                                end,
                                Iv0 = case (Muts =:= nil orelse Muts =:= []) of
                                    true -> IntVars;
                                    false -> xao_intvars_del_syms(Muts, IntVars)
                                end,
                                {values, Obinds, Ok1, Chg1, Bcerts} = xao_opt_bindings(
                                    al_car(al_cdr(Expr)),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Shadow,
                                    Iv0,
                                    HasSetq,
                                    nil,
                                    nil,
                                    true,
                                    nil
                                ),
                                {values, Bsh, Biv0} = xao_let_update_envs(Obinds, Shadow, Iv0, Shadow, Iv0),
                                Biv = case (Muts =:= nil orelse Muts =:= []) of
                                    true -> Biv0;
                                    false -> xao_intvars_del_syms(Muts, Biv0)
                                end,
                                {values, Obody, Ok2_1, Chg2_1, BodyCerts} = xao_opt_expr_list(
                                    al_cdr(al_cdr(Expr)),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Bsh,
                                    Biv,
                                    HasSetq,
                                    nil,
                                    nil,
                                    true,
                                    nil
                                ),
                                Anyc = case Chg1 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Chg2_1 end,
                                Pc = case (not al_truthy(Anyc)) of
                                    true -> nil;
                                    false -> case ((Hd =:= 'let') andalso
                                        al_truthy(xao_list_len_eq_fast(Obody, 1)) andalso
                                        al_truthy(xao_valid_let_binds_p(al_car(al_cdr(Expr))))) of
                                        true -> al_vec(['let', Bcerts, al_car(BodyCerts)]);
                                        false -> al_vec([opaque, xao_append_fast(xao_bcerts_pcerts(Bcerts, nil), BodyCerts)])
                                    end
                                end,
                                {values, case al_truthy(Anyc) of
    true -> [Hd | al_cons(Obinds, Obody)];
    false -> Expr
end, nil, case al_truthy(Ok1) of true -> Ok2_1; false -> nil end, Anyc, Pc}
                        end;
                        false -> case (Hd =:= 'par-let') of
                            true -> {values, Expr, nil, true, nil, nil};
                            false -> case ((Hd =:= future) andalso al_truthy(xao_list_len_eq_fast(Expr, 2))) of
                                true -> {values, Obody_1, _Fsteps, Ok, Chg, Fpc} = xao_optimize_expr_rec(
                                    al_car(al_cdr(Expr)),
                                    Laws,
                                    MaxIters,
                                    NodeCap,
                                    ImpureFns,
                                    Shadow,
                                    IntVars,
                                    HasSetq
                                ),
                                {values, case al_truthy(Chg) of
    true -> [future, Obody_1];
    false -> Expr
end, nil, Ok, Chg, case al_truthy(Chg) of
    true -> al_vec([opaque, [Fpc]]);
    false -> nil
end};
                                false -> case (Hd =:= future) of
                                    true -> {values, Expr, nil, true, nil, nil};
                                    false -> case (Hd =:= '->>') of
                                        true -> {values, Expr, nil, true, nil, nil};
                                        false -> case ((Hd =:= 'let*') andalso (xao_proper_list_len(Expr) >= 3)) of
                                            true -> case (not al_truthy(xao_proper_list_p(al_car(al_cdr(Expr))))) of
                                                true -> {values, Expr, nil, true, nil, nil};
                                                false ->
                                                    Muts_1 = case al_truthy(HasSetq) of
                                                        true -> xao_collect_setq_vars_list(al_cdr(al_cdr(Expr)), xao_binds_rhs_setq_syms(al_car(al_cdr(Expr)), nil));
                                                        false -> nil
                                                    end,
                                                    Iv0_1 = case (Muts_1 =:= nil orelse Muts_1 =:= []) of
                                                        true -> IntVars;
                                                        false -> xao_intvars_del_syms(Muts_1, IntVars)
                                                    end,
                                                    {values, Obinds_1, Bsh_1, Biv_1, Binfo} = xao_opt_letstar_bindings(
                                                        al_car(al_cdr(Expr)),
                                                        Laws,
                                                        MaxIters,
                                                        NodeCap,
                                                        ImpureFns,
                                                        Shadow,
                                                        Iv0_1,
                                                        HasSetq,
                                                        Muts_1,
                                                        nil,
                                                        nil,
                                                        true,
                                                        nil
                                                    ),
                                                    Ok1_1 = al_at(Binfo, 0),
                                                    Chg1_1 = al_at(Binfo, 1),
                                                    Bcerts_1 = al_at(Binfo, 2),
                                                    {values, Obody_2, Ok2_2, Chg2_2, BodyCerts_1} = xao_opt_expr_list(
                                                        al_cdr(al_cdr(Expr)),
                                                        Laws,
                                                        MaxIters,
                                                        NodeCap,
                                                        ImpureFns,
                                                        Bsh_1,
                                                        Biv_1,
                                                        HasSetq,
                                                        nil,
                                                        nil,
                                                        true,
                                                        nil
                                                    ),
                                                    Anyc_1 = case Chg1_1 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Chg2_2 end,
                                                    Pc_1 = case (not al_truthy(Anyc_1)) of
                                                        true -> nil;
                                                        false -> case (al_truthy(xao_list_len_eq_fast(Obody_2, 1)) andalso
                                                            al_truthy(xao_valid_let_binds_p(al_car(al_cdr(Expr))))) of
                                                            true -> al_vec(['let*', Bcerts_1, al_car(BodyCerts_1)]);
                                                            false -> al_vec([opaque, xao_append_fast(xao_bcerts_pcerts(Bcerts_1, nil), BodyCerts_1)])
                                                        end
                                                    end,
                                                    {values, case al_truthy(Anyc_1) of
    true -> ['let*' | al_cons(Obinds_1, Obody_2)];
    false -> Expr
end, nil, case al_truthy(Ok1_1) of true -> Ok2_2; false -> nil end, Anyc_1, Pc_1}
                                            end;
                                            false -> case ((Hd =:= lambda) andalso (xao_proper_list_len(Expr) >= 3)) of
                                                true -> case (not al_truthy(xao_proper_list_p(al_car(al_cdr(Expr))))) of
                                                    true -> {values, Expr, nil, true, nil, nil};
                                                    false ->
                                                        Psh = xao_shadow_add_params(al_car(al_cdr(Expr)), Shadow),
                                                        Piv0 = xao_intvars_del_params(al_car(al_cdr(Expr)), IntVars),
                                                        Piv = xao_drop_setq_iv_list(al_cdr(al_cdr(Expr)), HasSetq, Piv0),
                                                        {values, Obody_3, Ok_1, Chg_1, Certs} = xao_opt_expr_list(
                                                            al_cdr(al_cdr(Expr)),
                                                            Laws,
                                                            MaxIters,
                                                            NodeCap,
                                                            ImpureFns,
                                                            Psh,
                                                            Piv,
                                                            HasSetq,
                                                            nil,
                                                            nil,
                                                            true,
                                                            nil
                                                        ),
                                                        {values, case al_truthy(Chg_1) of
    true -> [lambda | al_cons(al_car(al_cdr(Expr)), Obody_3)];
    false -> Expr
end, nil, Ok_1, Chg_1, case al_truthy(Chg_1) of
    true -> al_vec([opaque, Certs]);
    false -> nil
end}
                                                end;
                                                false -> case (((Hd =:= 'mv-let') orelse (Hd =:= bind)) andalso (xao_proper_list_len(Expr) >= 4)) of
                                                    true -> {values, Orhs, Rsteps, Ok1_2, Chg1_2, Rpc} = xao_optimize_expr_rec(al_nth(2, Expr), Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq),
                                                    Bsh_2 = case al_truthy(xao_proper_list_p(al_car(al_cdr(Expr)))) of
                                                        true -> xao_shadow_add_params(al_car(al_cdr(Expr)), Shadow);
                                                        false -> Shadow
                                                    end,
                                                    Iv0_2 = xao_drop_setq_iv(al_nth(2, Expr), HasSetq, IntVars),
                                                    Biv_2 = case al_truthy(xao_proper_list_p(al_car(al_cdr(Expr)))) of
                                                        true -> xao_intvars_del_params(al_car(al_cdr(Expr)), Iv0_2);
                                                        false -> Iv0_2
                                                    end,
                                                    {values, Obody_4, Ok2_3, Chg2_3, Bcerts_2} = xao_opt_expr_list(
                                                        al_cdr(al_cdr(al_cdr(Expr))),
                                                        Laws,
                                                        MaxIters,
                                                        NodeCap,
                                                        ImpureFns,
                                                        Bsh_2,
                                                        Biv_2,
                                                        HasSetq,
                                                        nil,
                                                        nil,
                                                        true,
                                                        nil
                                                    ),
                                                    Anyc_2 = case Chg1_2 of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Chg2_3 end,
                                                    {values, case al_truthy(Anyc_2) of
    true -> [Hd | [al_car(al_cdr(Expr)) | al_cons(Orhs, Obody_4)]];
    false -> Expr
end, nil, case al_truthy(Ok1_2) of true -> Ok2_3; false -> nil end, Anyc_2, case al_truthy(Anyc_2) of
    true -> al_vec([opaque, al_cons(Rpc, Bcerts_2)]);
    false -> nil
end};
                                                    false -> case (Hd =:= 'cond') of
                                                        true -> {values, Ocl, Ok_2, Chg_2, Cpc} = xao_opt_cond_clauses(
                                                            al_cdr(Expr),
                                                            Laws,
                                                            MaxIters,
                                                            NodeCap,
                                                            ImpureFns,
                                                            Shadow,
                                                            IntVars,
                                                            HasSetq,
                                                            nil,
                                                            nil,
                                                            true,
                                                            nil
                                                        ),
                                                        {values, case al_truthy(Chg_2) of
    true -> al_cons('cond', Ocl);
    false -> Expr
end, nil, Ok_2, Chg_2, case al_truthy(Chg_2) of
    true -> Cpc;
    false -> nil
end};
                                                        false -> case ((Hd =:= 'case') andalso (xao_proper_list_len(Expr) >= 2)) of
                                                            true -> {values, Oscrut, Ssteps, Ok1_3, Chg1_3, Spc} = xao_optimize_expr_rec(
                                                                al_car(al_cdr(Expr)),
                                                                Laws,
                                                                MaxIters,
                                                                NodeCap,
                                                                ImpureFns,
                                                                Shadow,
                                                                IntVars,
                                                                HasSetq
                                                            ),
                                                            Civ = xao_drop_setq_iv(al_car(al_cdr(Expr)), HasSetq, IntVars),
                                                            {values, Ocl_1, Ok2_4, Chg2_4, Cpc_1} = xao_opt_case_clauses(
                                                                al_cdr(al_cdr(Expr)),
                                                                Laws,
                                                                MaxIters,
                                                                NodeCap,
                                                                ImpureFns,
                                                                Shadow,
                                                                Civ,
                                                                HasSetq,
                                                                nil,
                                                                nil,
                                                                true,
                                                                nil
                                                            ),
                                                            Anyc_3 = case Chg1_3 of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> Chg2_4 end,
                                                            {values, case al_truthy(Anyc_3) of
    true -> ['case' | al_cons(Oscrut, Ocl_1)];
    false -> Expr
end, nil, case al_truthy(Ok1_3) of true -> Ok2_4; false -> nil end, Anyc_3, case al_truthy(Anyc_3) of
    true -> al_vec([opaque, [Spc, Cpc_1]]);
    false -> nil
end};
                                                            false -> case ((Hd =:= match) andalso (xao_proper_list_len(Expr) >= 2)) of
                                                                true -> {values, Oscrut_1, Ssteps_1, Ok1_4, Chg1_4, Spc_1} = xao_optimize_expr_rec(
                                                                    al_car(al_cdr(Expr)),
                                                                    Laws,
                                                                    MaxIters,
                                                                    NodeCap,
                                                                    ImpureFns,
                                                                    Shadow,
                                                                    IntVars,
                                                                    HasSetq
                                                                ),
                                                                Iv0_3 = xao_drop_setq_iv(al_car(al_cdr(Expr)), HasSetq, IntVars),
                                                                {values, Ocl_2, Ok2_5, Chg2_5, Cpc_2} = xao_opt_match_clauses(
                                                                    al_cdr(al_cdr(Expr)),
                                                                    Laws,
                                                                    MaxIters,
                                                                    NodeCap,
                                                                    ImpureFns,
                                                                    Shadow,
                                                                    Iv0_3,
                                                                    HasSetq,
                                                                    nil,
                                                                    nil,
                                                                    true,
                                                                    nil
                                                                ),
                                                                Anyc_4 = case Chg1_4 of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> Chg2_5 end,
                                                                {values, case al_truthy(Anyc_4) of
    true -> [match | al_cons(Oscrut_1, Ocl_2)];
    false -> Expr
end, nil, case al_truthy(Ok1_4) of true -> Ok2_5; false -> nil end, Anyc_4, case al_truthy(Anyc_4) of
    true -> al_vec([opaque, [Spc_1, Cpc_2]]);
    false -> nil
end};
                                                                false -> case ((Hd =:= 'recv-match') andalso (xao_proper_list_len(Expr) >= 1)) of
                                                                    true -> {values, Ocl_3, Ok_3, Chg_3, Cpc_3} = xao_opt_recv_clauses(
                                                                        al_cdr(Expr),
                                                                        Laws,
                                                                        MaxIters,
                                                                        NodeCap,
                                                                        ImpureFns,
                                                                        Shadow,
                                                                        IntVars,
                                                                        HasSetq,
                                                                        nil,
                                                                        nil,
                                                                        true,
                                                                        nil
                                                                    ),
                                                                    {values, case al_truthy(Chg_3) of
    true -> al_cons('recv-match', Ocl_3);
    false -> Expr
end, nil, Ok_3, Chg_3, case al_truthy(Chg_3) of
    true -> Cpc_3;
    false -> nil
end};
                                                                    false -> case ((Hd =:= module) orelse (Hd =:= import)) of
                                                                        true -> {values, Expr, nil, true, nil, nil};
                                                                        false -> case (Hd =:= while) of
                                                                            true -> IvW = xao_drop_setq_iv_list(al_cdr(Expr), HasSetq, IntVars),
                                                                            {values, Oargs_1, Ok_4, Chg_4, Certs_1} = xao_opt_expr_list(
                                                                                al_cdr(Expr),
                                                                                Laws,
                                                                                MaxIters,
                                                                                NodeCap,
                                                                                ImpureFns,
                                                                                Shadow,
                                                                                IvW,
                                                                                HasSetq,
                                                                                nil,
                                                                                nil,
                                                                                true,
                                                                                nil
                                                                            ),
                                                                            {values, case al_truthy(Chg_4) of
    true -> al_cons(while, Oargs_1);
    false -> Expr
end, nil, Ok_4, Chg_4, case al_truthy(Chg_4) of
    true -> al_vec([opaque, Certs_1]);
    false -> nil
end};
                                                                            false -> case ((Hd =:= progn) orelse
                                                                                (Hd =:= 'with-arena') orelse
                                                                                (Hd =:= 'catch-return') orelse
                                                                                (Hd =:= 'return-val')) of
                                                                                true -> {values, Oargs_2, Ok_5, Chg_5, Certs_2} = xao_opt_expr_list(
                                                                                    al_cdr(Expr),
                                                                                    Laws,
                                                                                    MaxIters,
                                                                                    NodeCap,
                                                                                    ImpureFns,
                                                                                    Shadow,
                                                                                    IntVars,
                                                                                    HasSetq,
                                                                                    nil,
                                                                                    nil,
                                                                                    true,
                                                                                    nil
                                                                                ),
                                                                                {values, case al_truthy(Chg_5) of
    true -> al_cons(Hd, Oargs_2);
    false -> Expr
end, nil, Ok_5, Chg_5, case al_truthy(Chg_5) of
    true -> al_vec([opaque, Certs_2]);
    false -> nil
end};
                                                                                false -> case ((Hd =:= setq) andalso al_truthy(xao_list_len_eq_fast(Expr, 3))) of
                                                                                    true -> {values, Ov, Vsteps, Ok_6, Chg_6, Vpc} = xao_optimize_expr_rec(al_nth(2, Expr), Laws, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, HasSetq),
                                                                                    {values, case al_truthy(Chg_6) of
    true -> [setq, al_car(al_cdr(Expr)), Ov];
    false -> Expr
end, nil, Ok_6, Chg_6, case al_truthy(Chg_6) of
    true -> al_vec([opaque, [Vpc]]);
    false -> nil
end};
                                                                                    false -> case (Hd =:= defvar) of
                                                                                        true -> {values, Expr, nil, true, nil, nil};
                                                                                        false -> case maps:is_key(Hd, Shadow) of
                                                                                            true -> {values, Oargs0, Ok_7, Chg0, Certs0} = xao_opt_expr_list(
                                                                                                al_cdr(Expr),
                                                                                                Laws,
                                                                                                MaxIters,
                                                                                                NodeCap,
                                                                                                ImpureFns,
                                                                                                Shadow,
                                                                                                IntVars,
                                                                                                HasSetq,
                                                                                                nil,
                                                                                                nil,
                                                                                                true,
                                                                                                nil
                                                                                            ),
                                                                                            Oargs_3 = xao_keep_vec_tag(Hd, al_cdr(Expr), Oargs0),
                                                                                            Chg_7 = case al_truthy(Chg0) of true -> (not (Oargs_3 =:= al_cdr(Expr))); false -> nil end,
                                                                                            Certs_3 = case (Oargs_3 =:= Oargs0) of
                                                                                                true -> Certs0;
                                                                                                false -> al_cons(nil, al_cdr(Certs0))
                                                                                            end,
                                                                                            {values, case al_truthy(Chg_7) of
    true -> al_cons(Hd, Oargs_3);
    false -> Expr
end, nil, Ok_7, Chg_7, case al_truthy(Chg_7) of
    true -> al_vec([opaque, Certs_3]);
    false -> nil
end};
                                                                                            false -> LawIdx = xao_ensure_law_index(Laws),
                                                                                            LitRules = al_at(LawIdx, 2),
                                                                                            RelOps = al_at(LawIdx, 3),
                                                                                            Cls = xao_classify_expr_loop(al_cdr(Expr), RelOps, Shadow, maps:is_key(Hd, RelOps)),
                                                                                            case ((Cls =:= 0) andalso (LitRules =:= nil orelse LitRules =:= [])) of
                                                                                                true -> {values, Expr, nil, true, nil, nil};
                                                                                                false -> case (Cls =:= 2) of
                                                                                                    true -> {values, Oargs0_1, Ok1_5, Chg10, ArgCerts0} = xao_opt_expr_list(
                                                                                                        al_cdr(Expr),
                                                                                                        Laws,
                                                                                                        MaxIters,
                                                                                                        NodeCap,
                                                                                                        ImpureFns,
                                                                                                        Shadow,
                                                                                                        IntVars,
                                                                                                        HasSetq,
                                                                                                        nil,
                                                                                                        nil,
                                                                                                        true,
                                                                                                        nil
                                                                                                    ),
                                                                                                    Oargs_4 = xao_keep_vec_tag(Hd, al_cdr(Expr), Oargs0_1),
                                                                                                    Chg1_5 = case al_truthy(Chg10) of true -> (not (Oargs_4 =:= al_cdr(Expr))); false -> nil end,
                                                                                                    ArgCerts = case (Oargs_4 =:= Oargs0_1) of
                                                                                                        true -> ArgCerts0;
                                                                                                        false -> al_cons(nil, al_cdr(ArgCerts0))
                                                                                                    end,
                                                                                                    Rebuilt = case al_truthy(Chg1_5) of
                                                                                                        true -> al_cons(Hd, Oargs_4);
                                                                                                        false -> Expr
                                                                                                    end,
                                                                                                    IvOuter = xao_drop_setq_iv_list(Oargs_4, HasSetq, IntVars),
                                                                                                    {values, Opt2, Steps2, Ok2_6, Chg2_6} = xao_egraph_optimize_single_k(Rebuilt, LawIdx, MaxIters, NodeCap, ImpureFns, Shadow, IvOuter, RootK),
                                                                                                    Anyc_5 = case Chg1_5 of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> Chg2_6 end,
                                                                                                    {values, Opt2, Steps2, case al_truthy(Ok1_5) of true -> Ok2_6; false -> nil end, Anyc_5, case al_truthy(Anyc_5) of
    true -> al_vec([app, Hd, al_cdr(Expr), Oargs_4, ArgCerts, Steps2]);
    false -> nil
end};
                                                                                                    false -> {values, Opt1, Steps1, Ok1_6, Chg1_6} = xao_egraph_optimize_single_k(Expr, LawIdx, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, RootK),
                                                                                                    {values, Opt1, Steps1, Ok1_6, Chg1_6, case al_truthy(Chg1_6) of
    true -> al_vec([steps, Steps1]);
    false -> nil
end}
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Public single-expression entry returning (values opt-expr steps verified-p)
xao_optimize_expr(Expr, Laws, MaxIters, NodeCap) ->
    LawIdx = xao_ensure_law_index(Laws),
    HasSetq = (not al_null(xao_collect_setq_vars(Expr, nil))),
    {values, Opt, Steps, Ok, Chg, _Pc} = xao_optimize_expr_rec(Expr, LawIdx, MaxIters, NodeCap, nil, #{}, #{}, HasSetq),
    {values, Opt, Steps, Ok}.

%% Insert both a symbol and its lowercased form into a linear top-level shadow map.
% -spec xao_put_sym_both(xao_uniq_shadow_set(), any()) -> xao_uniq_shadow_set().
xao_put_sym_both(Acc, S) ->
    case (not is_atom(S)) of
        true -> Acc;
        false ->
            St = al_str(S),
            Low = string:lowercase(St),
            al_put(al_put(Acc, S, true), al_sym(Low), true)
    end.

%% Add auto-generated struct accessor (S-field) and updater (S-with-field) names to the top-level shadow map.
% -spec xao_shadow_struct_fields(string(), list(any()), xao_uniq_shadow_set()) -> xao_uniq_shadow_set().
xao_shadow_struct_fields(Sn, Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Acc;
        false ->
            Fld = al_car(Fields),
            Fsym = case (is_list(Fld) andalso Fld =/= []) of
                true -> al_car(Fld);
                false -> Fld
            end,
            case (not is_atom(Fsym)) of
                true -> xao_shadow_struct_fields(Sn, al_cdr(Fields), Acc);
                false ->
                    Fstr = al_str(Fsym),
                    M1 = xao_put_sym_both(Acc, al_sym((Sn ++ "-" ++ Fstr))),
                    M2 = xao_put_sym_both(M1, al_sym((Sn ++ "-with-" ++ Fstr))),
                    xao_shadow_struct_fields(Sn, al_cdr(Fields), M2)
            end
    end.

%% Add auto-generated ADT variant field accessor (V-field) names to the top-level shadow map.
% -spec xao_shadow_data_var_fields(string(), list(any()), xao_uniq_shadow_set()) -> xao_uniq_shadow_set().
xao_shadow_data_var_fields(Vn, Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Acc;
        false ->
            Fld = al_car(Fields),
            Fsym = case (is_list(Fld) andalso Fld =/= []) of
                true -> al_car(Fld);
                false -> Fld
            end,
            case (not is_atom(Fsym)) of
                true -> xao_shadow_data_var_fields(Vn, al_cdr(Fields), Acc);
                false ->
                    xao_shadow_data_var_fields(
                        Vn,
                        al_cdr(Fields),
                        xao_put_sym_both(Acc, al_sym((Vn ++ "-" ++ al_str(Fsym))))
                    )
            end
    end.

%% Add ADT variant constructors, predicates (V-p), and field accessors to the top-level shadow map.
% -spec xao_shadow_data_variants(list(any()), xao_uniq_shadow_set()) -> xao_uniq_shadow_set().
xao_shadow_data_variants(Vs, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> Acc;
        false ->
            V = al_car(Vs),
            case is_atom(V) of
                true -> Vstr = al_str(V),
                M1 = xao_put_sym_both(Acc, V),
                M2 = xao_put_sym_both(M1, al_sym((Vstr ++ "-p"))),
                xao_shadow_data_variants(al_cdr(Vs), M2);
                false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V))) of
                    true -> Vstr_1 = al_str(al_car(V)),
                    M1_1 = xao_put_sym_both(Acc, al_car(V)),
                    M2_1 = xao_put_sym_both(M1_1, al_sym((Vstr_1 ++ "-p"))),
                    M3 = case al_truthy(xao_proper_list_p(al_cdr(V))) of
                        true -> xao_shadow_data_var_fields(Vstr_1, al_cdr(V), M2_1);
                        false -> M2_1
                    end,
                    xao_shadow_data_variants(al_cdr(Vs), M3);
                    false -> xao_shadow_data_variants(al_cdr(Vs), Acc)
                end
            end
    end.

%% Recognize built-in field type annotations to disambiguate single-field vs parenthesized struct definitions.
% -spec xao_known_field_type_p(any()) -> boolean().
xao_known_field_type_p(X) ->
    case xao_int_type_p(X) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xao_list_type_p(X) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xao_sym_bang_p(X) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case case is_atom(X) of
                                true ->
                                    begin
                                        S = string:lowercase(al_str(X)),
                                        ((S =:= "f64") orelse
                                            (S =:= "float") orelse
                                            (S =:= "bool") orelse
                                            (S =:= "boolean") orelse
                                            (S =:= "str") orelse
                                            (S =:= "string") orelse
                                            (S =:= "sym") orelse
                                            (S =:= "symbol") orelse
                                            (S =:= "any") orelse
                                            (S =:= "val") orelse
                                            (S =:= "map") orelse
                                            (S =:= "vec") orelse
                                            (S =:= "vector") orelse
                                            (S =:= "pvec") orelse
                                            (S =:= "i64-vec") orelse
                                            (S =:= "f64-vec") orelse
                                            (S =:= "f32-vec") orelse
                                            (S =:= "i32-vec") orelse
                                            (S =:= "u8-vec") orelse
                                            (S =:= "pid") orelse
                                            (S =:= "slice") orelse
                                            (S =:= "pair") orelse
                                            (S =:= "fn") orelse
                                            (S =:= "function"))
                                    end;
                                false -> nil
                            end of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (is_list(X) andalso X =/= []) of
                                        true ->
                                            case al_truthy(xao_proper_list_p(X)) of
                                                true ->
                                                    (is_atom(al_car(X)) andalso (not al_null(al_car(X))));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Collect generic struct type parameter names into a lowercase set for field-list disambiguation.
% -spec xao_tparams_set(list(any()), xao_uniq_str_set()) -> xao_uniq_str_set().
xao_tparams_set(Tps, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> Acc;
        false -> case is_atom(al_car(Tps)) of
            true -> xao_tparams_set(al_cdr(Tps), al_put(Acc, string:lowercase(al_str(al_car(Tps))), true));
            false -> xao_tparams_set(al_cdr(Tps), Acc)
        end
    end.

%% Extract the field specification list from either flat or parenthesized struct/defstruct syntax.
% -spec xao_extract_struct_fields_with(any(), xao_str_set()) -> any().
xao_extract_struct_fields_with(R2, Tpset) ->
    case (R2 =:= nil orelse R2 =:= []) of
        true -> nil;
        false -> case (al_null(al_cdr(R2)) andalso al_pairp(al_car(R2))) of
            true -> F0 = al_car(R2),
            case al_pairp(al_car(F0)) of
                true -> F0;
                false -> case (al_truthy(xao_list_len_eq(F0, 2)) andalso
                    (al_truthy(xao_known_field_type_p(al_car(al_cdr(F0)))) orelse
                        (is_atom(al_car(al_cdr(F0))) andalso
                            maps:is_key(string:lowercase(al_str(al_car(al_cdr(F0)))), Tpset)))) of
                    true -> R2;
                    false -> F0
                end
            end;
            false -> R2
        end
    end.

%% Extract struct field specifications with an empty generic type-parameter set.
xao_extract_struct_fields(R2) ->
    xao_extract_struct_fields_with(R2, #{}).

%% Collect all top-level definitions (defuns, defvars, structs, ADTs, and module-qualified names) that shadow builtins.
% -spec xao_collect_top_shadow(list(any()), xao_uniq_shadow_set()) -> xao_uniq_shadow_set().
xao_collect_top_shadow(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F)))) of
                true -> xao_collect_top_shadow(al_cdr(Forms), Acc);
                false ->
                    Hd = al_car(F),
                    case (al_truthy(xao_defun_head_p(Hd)) andalso al_truthy(xao_fn_hdr_valid_p(al_car(al_cdr(F))))) of
                        true -> xao_collect_top_shadow(al_cdr(Forms), xao_put_sym_both(Acc, xao_fn_hdr_name(al_car(al_cdr(F)))));
                        false -> case ((Hd =:= defvar) andalso is_atom(al_car(al_cdr(F)))) of
                            true -> xao_collect_top_shadow(al_cdr(Forms), xao_put_sym_both(Acc, al_car(al_cdr(F))));
                            false -> case ((Hd =:= defstruct) orelse (Hd =:= struct)) of
                                true -> SnSym = xao_type_hdr_name(al_car(al_cdr(F))),
                                case (SnSym =:= nil orelse SnSym =:= []) of
                                    true -> xao_collect_top_shadow(al_cdr(Forms), Acc);
                                    false ->
                                        Sn = al_str(SnSym),
                                        Tpset = xao_tparams_set(xao_type_hdr_tparams(al_car(al_cdr(F))), #{}),
                                        Fields = xao_extract_struct_fields_with(al_cdr(al_cdr(F)), Tpset),
                                        M1 = xao_put_sym_both(Acc, SnSym),
                                        M2 = xao_put_sym_both(M1, al_sym(("make-" ++ Sn))),
                                        M3 = xao_put_sym_both(M2, al_sym((Sn ++ "-p"))),
                                        M4 = xao_shadow_struct_fields(Sn, Fields, M3),
                                        xao_collect_top_shadow(al_cdr(Forms), M4)
                                end;
                                false -> case (Hd =:= data) of
                                    true -> TnSym = xao_type_hdr_name(al_car(al_cdr(F))),
                                    case (TnSym =:= nil orelse TnSym =:= []) of
                                        true -> xao_collect_top_shadow(al_cdr(Forms), Acc);
                                        false ->
                                            Tn = al_str(TnSym),
                                            M1_1 = xao_put_sym_both(Acc, TnSym),
                                            M2_1 = xao_put_sym_both(M1_1, al_sym((Tn ++ "-p"))),
                                            M3_1 = case al_truthy(xao_proper_list_p(al_cdr(al_cdr(F)))) of
                                                true -> xao_shadow_data_variants(al_cdr(al_cdr(F)), M2_1);
                                                false -> M2_1
                                            end,
                                            xao_collect_top_shadow(al_cdr(Forms), M3_1)
                                    end;
                                    false -> case ((Hd =:= module) andalso is_atom(al_car(al_cdr(F)))) of
                                        true -> Mpfx = string:lowercase(al_str(al_car(al_cdr(F)))),
                                        Sub = xao_collect_top_shadow(al_cdr(al_cdr(F)), #{}),
                                        Acc1 = xao_shadow_prefix_all(maps:keys(Sub), Mpfx, Acc),
                                        xao_collect_top_shadow(al_cdr(Forms), Acc1);
                                        false -> xao_collect_top_shadow(al_cdr(Forms), Acc)
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Add module-qualified (mod/sym) entries for every symbol exported or defined inside a module.
% -spec xao_shadow_prefix_all(list(any()), string(), xao_uniq_shadow_set()) -> xao_uniq_shadow_set().
xao_shadow_prefix_all(Ks, Mpfx, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            S = al_car(Ks),
            Q = al_sym((Mpfx ++ "/" ++ string:lowercase(al_str(S)))),
            xao_shadow_prefix_all(al_cdr(Ks), Mpfx, al_put(Acc, Q, true))
    end.

%% Copy all entries from one map into another over an explicit key list.
% -spec xao_shadow_merge_loop(list(K), #{K => V}, #{K => V}) -> #{K => V}.
xao_shadow_merge_loop(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false -> xao_shadow_merge_loop(al_cdr(Ks), Src, al_put(Dst, al_car(Ks), maps:get(al_car(Ks), Src, nil)))
    end.

%% Merge two maps without mutating either input (entries in `b` override `a`).
% -spec xao_shadow_merge(#{K => V}, #{K => V}) -> #{K => V}.
xao_shadow_merge(A, B) ->
    xao_shadow_merge_loop(maps:keys(B), B, A).

%% Check whether a rewritten defun can emit a complete Lean 4 soundness theorem
xao_defun_certifiable_p(Params, AllowBig, OrigBody, OptBody, BodyCerts, Chg, Ok, Psh, Bmap) ->
    case ((Chg =:= nil orelse Chg =:= []) orelse
        (Ok =:= nil orelse Ok =:= []) orelse
        (not al_truthy(xao_list_len_eq(OrigBody, 1))) orelse
        (not al_truthy(xao_list_len_eq(OptBody, 1))) orelse
        (not al_truthy(xao_list_len_eq(BodyCerts, 1)))) of
        true -> nil;
        false ->
            {values, Pok, _Binders, Vmap, _Pmap} = xao_build_param_cert_envs(Params, AllowBig, #{}, nil, #{}, #{}),
            case (Pok =:= nil orelse Pok =:= []) of
                true -> nil;
                false ->
                    EOrig = al_car(OrigBody),
                    EOpt = al_car(OptBody),
                    Pc = al_car(BodyCerts),
                    case (not (EOrig =:= EOpt)) of
                        true ->
                            xao_cert_pcert_ok_p(EOrig, EOpt, Pc, Vmap, Psh, Bmap);
                        false -> nil
                    end
            end
    end.

%% Gather explicitly exported symbol names from (export ...) forms inside a module body.
% -spec xao_collect_mod_body_exps(list(any()), xao_shadow_set(), boolean()) -> {boolean(), xao_shadow_set()}.
xao_collect_mod_body_exps(Body, Exps, HasExp) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> al_cons(HasExp, Exps);
        false ->
            F = al_car(Body),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= export) andalso
                al_truthy(xao_proper_list_p(F))) of
                true -> xao_collect_mod_body_exps(al_cdr(Body), xao_append_syms_to_map(al_cdr(F), Exps), true);
                false -> xao_collect_mod_body_exps(al_cdr(Body), Exps, HasExp)
            end
    end.

%% Shared-map variant inserting both a symbol and its lowercased spelling into a shadow/export map.
% -spec xao_put_sym_both_shared(xao_shadow_set(), any()) -> xao_shadow_set().
xao_put_sym_both_shared(Acc, S) ->
    case (not is_atom(S)) of
        true -> Acc;
        false ->
            St = al_str(S),
            Low = string:lowercase(St),
            al_put(al_put(Acc, S, true), al_sym(Low), true)
    end.

%% Insert a list of symbol names (both exact and lowercased) into a shared shadow/export map.
% -spec xao_append_syms_to_map(list(any()), xao_shadow_set()) -> xao_shadow_set().
xao_append_syms_to_map(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case is_atom(al_car(Xs)) of
            true -> xao_append_syms_to_map(al_cdr(Xs), xao_put_sym_both_shared(Acc, al_car(Xs)));
            false -> xao_append_syms_to_map(al_cdr(Xs), Acc)
        end
    end.

%% Collect per-module exported symbol sets while applying imports in modules without an explicit export list.
% -spec xao_collect_mod_exports_with_imps(list(any()), xao_mod_exports()) -> xao_mod_exports().
xao_collect_mod_exports_with_imps(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                (xao_proper_list_len(F) >= 2) andalso
                is_atom(al_car(al_cdr(F)))) of
                true ->
                    Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                    Er = xao_collect_mod_body_exps(al_cdr(al_cdr(F)), #{}, nil),
                    Emap = case al_truthy(al_car(Er)) of
                        true -> al_cdr(Er);
                        false -> xao_apply_imports_in_body(al_cdr(al_cdr(F)), Acc, xao_collect_top_shadow(al_cdr(al_cdr(F)), #{}))
                    end,
                    xao_collect_mod_exports_with_imps(al_cdr(Forms), al_put(Acc, Mname, Emap));
                false -> xao_collect_mod_exports_with_imps(al_cdr(Forms), Acc)
            end
    end.

%% Return true if `forms` contains a top-level `(module <mname> ...)` matching `mname` case-insensitively.
% -spec xao_has_top_module_p(list(any()), string()) -> boolean().
xao_has_top_module_p(Forms, Mname) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso
            (al_car(al_car(Forms)) =:= module) andalso
            (xao_proper_list_len(al_car(Forms)) >= 2) andalso
            is_atom(al_car(al_cdr(al_car(Forms)))) andalso
            (string:lowercase(al_str(al_car(al_cdr(al_car(Forms))))) =:= Mname)) of
            true -> true;
            false -> xao_has_top_module_p(al_cdr(Forms), Mname)
        end
    end.

%% Merge exported symbol tables from an externally imported module file (wrapped or bare) into `mod-exps`.
% -spec xao_collect_ext_mod_exports(list(any()), string(), xao_mod_exports()) -> xao_mod_exports().
xao_collect_ext_mod_exports(ExtForms, Mname, ModExps) ->
    Me0 = xao_collect_mod_exports(ExtForms, ModExps),
    Me1 = xao_collect_mod_exports_with_imps(ExtForms, Me0),
    case al_truthy(xao_has_top_module_p(ExtForms, Mname)) of
        true -> Me1;
        false ->
            Er = xao_collect_mod_body_exps(ExtForms, #{}, nil),
            Emap = case al_truthy(al_car(Er)) of
                true -> al_cdr(Er);
                false -> xao_apply_imports_in_body(ExtForms, Me1, xao_collect_top_shadow(ExtForms, #{}))
            end,
            al_put(Me1, Mname, Emap)
    end.

%% Map each in-file module name to its exported symbol table (defaulting to all module definitions if no export form).
% -spec xao_collect_mod_exports(list(any()), xao_mod_exports()) -> xao_mod_exports().
xao_collect_mod_exports(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                (xao_proper_list_len(F) >= 2) andalso
                is_atom(al_car(al_cdr(F)))) of
                true ->
                    Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                    Er = xao_collect_mod_body_exps(al_cdr(al_cdr(F)), #{}, nil),
                    Emap = case al_truthy(al_car(Er)) of
                        true -> al_cdr(Er);
                        false -> xao_collect_top_shadow(al_cdr(al_cdr(F)), #{})
                    end,
                    xao_collect_mod_exports(al_cdr(Forms), al_put(Acc, Mname, Emap));
                false -> xao_collect_mod_exports(al_cdr(Forms), Acc)
            end
    end.

%% Check whether a byte is a valid leading character of a module or alias segment (ASCII letter or underscore).
% -spec xao_mod_seg_start_p(integer()) -> boolean().
xao_mod_seg_start_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122)) orelse (C =:= 95)).

%% Check whether a byte is valid inside a module or alias segment (alphanumeric, underscore, or hyphen).
% -spec xao_mod_seg_char_p(integer()) -> boolean().
xao_mod_seg_char_p(C) ->
    case xao_mod_seg_start_p(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (((C >= 48) andalso (C =< 57)) orelse (C =:= 45))
    end.

%% Tail-recursively validate remaining bytes of a single module alias segment.
% -spec xao_valid_mod_seg_loop(string(), integer(), integer()) -> boolean().
xao_valid_mod_seg_loop(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xao_mod_seg_char_p(al_at(S, I))) of
            true -> xao_valid_mod_seg_loop(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Validate a single module alias segment (1..64 bytes, leading letter/underscore, rest alphanumeric/_/-).
% -spec xao_valid_mod_seg_p(string()) -> boolean().
xao_valid_mod_seg_p(S) ->
    N = al_len(S),
    case (N >= 1) of
        true ->
            case (N =< 64) of
                true ->
                    case al_truthy(xao_mod_seg_start_p(al_at(S, 0))) of
                        true ->
                            xao_valid_mod_seg_loop(S, 1, N);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Tail-recursively validate 1..8 dot-separated module segments with safe identifier characters.
% -spec xao_valid_mod_name_loop(string(), integer(), integer(), integer(), integer()) -> boolean().
xao_valid_mod_name_loop(S, I, N, SegLen, SegCnt) ->
    case (I >= N) of
        true -> ((SegLen > 0) andalso (SegCnt =< 8));
        false ->
            C = al_at(S, I),
            case (C =:= 46) of
                true -> case ((SegLen =:= 0) orelse (SegCnt >= 8)) of
                    true -> nil;
                    false -> xao_valid_mod_name_loop(S, al_wrap((I + 1)), N, 0, al_wrap((SegCnt + 1)))
                end;
                false -> case (SegLen =:= 0) of
                    true -> case al_truthy(xao_mod_seg_start_p(C)) of
                        true -> xao_valid_mod_name_loop(S, al_wrap((I + 1)), N, 1, SegCnt);
                        false -> nil
                    end;
                    false -> case al_truthy(xao_mod_seg_char_p(C)) of
                        true -> xao_valid_mod_name_loop(S, al_wrap((I + 1)), N, al_wrap((SegLen + 1)), SegCnt);
                        false -> nil
                    end
                end
            end
    end.

%% Enforce Alien module name syntax (1..64 bytes, 1..8 dotted identifier segments), blocking path traversal.
% -spec xao_valid_mod_name_p(string()) -> boolean().
xao_valid_mod_name_p(S) ->
    N = al_len(S),
    case (N >= 1) of
        true ->
            case (N =< 64) of true -> xao_valid_mod_name_loop(S, 0, N, 0, 1); false -> nil end;
        false -> nil
    end.

%% Tail-recursively split a validated dotted module name on '.' into relative path segments.
% -spec xao_split_mod_segs_loop(string(), integer(), integer(), integer(), xao_str_list()) -> xao_str_list().
xao_split_mod_segs_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> lists:reverse(al_cons(al_sub(S, Start, N), Acc));
        false -> case (al_at(S, I) =:= 46) of
            true -> xao_split_mod_segs_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(al_sub(S, Start, I), Acc));
            false -> xao_split_mod_segs_loop(S, al_wrap((I + 1)), N, Start, Acc)
        end
    end.

%% Map a validated dotted module name like "sub.evil" to its relative file path "sub/evil.aln".
% -spec xao_mod_name_to_relpath(string()) -> string().
xao_mod_name_to_relpath(Name) ->
    (xao_join(xao_split_mod_segs_loop(Name, 0, al_len(Name), 0, nil), "/") ++ ".aln").

%% Return true if every element of an :only symbol list is a symbol without a '/' separator.
% -spec xao_all_syms_no_slash_p(list(any())) -> boolean().
xao_all_syms_no_slash_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_atom(al_car(Xs)) andalso (not al_truthy(xao_str_has_slash(al_str(al_car(Xs)))))) of
            true -> xao_all_syms_no_slash_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Strictly parse Alien (import mod [:as alias] [:only (...)]) options, returning #(ok-p alias has-only only-list).
% -spec xao_parse_import_opts_strict(list(any()), any(), boolean(), list(any())) -> list().
xao_parse_import_opts_strict(Opts, Alias, HasOnly, OnlyList) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> al_vec([true, Alias, HasOnly, OnlyList]);
        false ->
            K = al_car(Opts),
            case (not is_atom(K)) of
                true -> al_vec([nil, nil, nil, nil]);
                false ->
                    Ks = string:lowercase(al_str(K)),
                    case (Ks =:= ":as") of
                        true -> case ((not (Alias =:= nil orelse Alias =:= [])) orelse
                            (not al_pairp(al_cdr(Opts))) orelse
                            (not is_atom(al_car(al_cdr(Opts))))) of
                            true -> al_vec([nil, nil, nil, nil]);
                            false ->
                                Al = string:lowercase(al_str(al_car(al_cdr(Opts)))),
                                case al_truthy(xao_valid_mod_seg_p(Al)) of
                                    true -> xao_parse_import_opts_strict(al_cdr(al_cdr(Opts)), Al, HasOnly, OnlyList);
                                    false -> al_vec([nil, nil, nil, nil])
                                end
                        end;
                        false -> case (Ks =:= ":only") of
                            true -> case (al_truthy(HasOnly) orelse
                                (not al_pairp(al_cdr(Opts))) orelse
                                (not al_truthy(xao_proper_list_p(al_car(al_cdr(Opts))))) orelse
                                (not al_truthy(xao_all_syms_no_slash_p(al_car(al_cdr(Opts)))))) of
                                true -> al_vec([nil, nil, nil, nil]);
                                false -> xao_parse_import_opts_strict(al_cdr(al_cdr(Opts)), Alias, true, al_car(al_cdr(Opts)))
                            end;
                            false -> al_vec([nil, nil, nil, nil])
                        end
                    end
            end
    end.

%% Extend the lexical shadow map with any unqualified names brought into scope by an (import ...) form.
% -spec xao_apply_import_shadow(any(), xao_mod_exports(), xao_shadow_set()) -> xao_shadow_set().
xao_apply_import_shadow(ImpForm, ModExps, Shadow) ->
    case (not ((is_list(ImpForm) andalso ImpForm =/= []) andalso
        (al_car(ImpForm) =:= import) andalso
        al_pairp(al_cdr(ImpForm)) andalso
        is_atom(al_car(al_cdr(ImpForm))))) of
        true -> Shadow;
        false ->
            Mname = string:lowercase(al_str(al_car(al_cdr(ImpForm)))),
            Opts = case al_truthy(xao_proper_list_p(al_cdr(al_cdr(ImpForm)))) of
                true -> xao_parse_import_opts_strict(al_cdr(al_cdr(ImpForm)), nil, nil, nil);
                false -> al_vec([nil, nil, nil, nil])
            end,
            OptsOk = al_at(Opts, 0),
            Alias = al_at(Opts, 1),
            HasOnly = al_at(Opts, 2),
            OnlyList = al_at(Opts, 3),
            case (OptsOk =:= nil orelse OptsOk =:= []) of
                true -> Shadow;
                false -> case (not (Alias =:= nil orelse Alias =:= [])) of
                    true -> Shadow;
                    false -> case al_truthy(HasOnly) of
                        true -> xao_append_syms_to_map(OnlyList, Shadow);
                        false -> Emap = maps:get(Mname, ModExps, nil),
                        case (Emap =:= nil orelse Emap =:= []) of
                            true -> Shadow;
                            false -> xao_shadow_merge(Shadow, Emap)
                        end
                    end
                end
            end
    end.

%% Apply all (import ...) forms inside a module body to build its effective shadow map.
% -spec xao_apply_imports_in_body(list(any()), xao_mod_exports(), xao_shadow_set()) -> xao_shadow_set().
xao_apply_imports_in_body(Body, ModExps, Shadow) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> Shadow;
        false ->
            F = al_car(Body),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                true -> xao_apply_imports_in_body(al_cdr(Body), ModExps, xao_apply_import_shadow(F, ModExps, Shadow));
                false -> xao_apply_imports_in_body(al_cdr(Body), ModExps, Shadow)
            end
    end.

%% True when some used step names a law that is not a built-in (user-supplied, unchecked).
%% Verified counts carry custom-law defuns as 1000000 each; decoded in xao-optimize-program-cert-ex.
% -spec xao_any_custom_name_p(xao_str_list(), xao_sym_set()) -> boolean().
xao_any_custom_name_p(Names, Bmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false -> case (not maps:is_key(al_sym(al_car(Names)), Bmap)) of
            true -> true;
            false -> xao_any_custom_name_p(al_cdr(Names), Bmap)
        end
    end.

%% Return true if any proof certificate in a function's body used a non-built-in custom law.
% -spec xao_certs_use_custom_p(list(any()), xao_sym_set()) -> boolean().
xao_certs_use_custom_p(Certs, Bmap) ->
    {values, Lnames, _Snames} = xao_pcert_list_collect_rules(Certs, nil, nil),
    xao_any_custom_name_p(Lnames, Bmap).

%% Filter a shadow map to ONLY symbols that Lean cert validation/proof emission can ever consult
%% (the 34 ops in xao-cert-op-info plus list/let/let*/t/__xa_nil_sym and any builtin/law ops).
%% Avoids copying O(N_defuns) top-shadow entries inside every cert record across pmap-vec workers!
% -spec xao_cert_shadow_keys() -> list(any()).
xao_cert_shadow_keys() ->
    [
        '+',
        '-',
        '*',
        'fx+',
        'fx-',
        'fx*',
        fxand,
        fxor,
        fxxor,
        fxshl,
        fxshr,
        'fx<',
        'fx>',
        'fx<=',
        'fx>=',
        'fx=',
        '<',
        '>',
        '<=',
        '>=',
        '=',
        equal,
        'not',
        null,
        pairp,
        numberp,
        car,
        cdr,
        reverse,
        cons,
        append,
        'and',
        'or',
        'if',
        list,
        'let',
        'let*',
        true,
        '__xa_nil_sym',
        '/',
        mod,
        eq,
        stringp,
        symbolp,
        vecp,
        mapp,
        f64p,
        'f32-vecp',
        'f64-vecp',
        'i32-vecp',
        'u8-vecp',
        len,
        length,
        'string-length',
        'vec-len',
        'map-len',
        'char-code',
        vec,
        quote,
        lambda,
        progn
    ].

%% Retain only keys from `ks` that appear in shadow map `sh` when building a minimal certificate shadow map.
% -spec xao_narrow_cert_shadow_loop(list(any()), xao_shadow_set(), xao_uniq_shadow_set()) -> xao_uniq_shadow_set().
xao_narrow_cert_shadow_loop(Ks, Sh, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case maps:is_key(K, Sh) of
                true -> xao_narrow_cert_shadow_loop(al_cdr(Ks), Sh, al_put(Acc, K, true));
                false -> xao_narrow_cert_shadow_loop(al_cdr(Ks), Sh, Acc)
            end
    end.

%% Project a scope's shadow map onto the fixed set of certificate-relevant operator names so Lean proof certificates stay compact.
% -spec xao_narrow_cert_shadow(any()) -> xao_shadow_set().
xao_narrow_cert_shadow(Sh) ->
    case ((Sh =:= nil orelse Sh =:= []) orelse (al_len(Sh) =:= 0)) of
        true -> #{};
        false -> xao_narrow_cert_shadow_loop(xao_cert_shadow_keys(), Sh, #{})
    end.

%% Pure per-defun optimizer returning (values opt-form dcnt rcnt vcnt crecs-list)
xao_opt_one_defun_form(F, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, RequireLeanCert, Bmap) ->
    Kw = al_nth(0, F),
    Fhdr = al_nth(1, F),
    Fname = xao_fn_hdr_name(Fhdr),
    Tpset = xao_tparams_set(xao_fn_hdr_tparams(Fhdr), #{}),
    Params = al_nth(2, F),
    Rest = al_cdr(al_cdr(al_cdr(F))),
    {values, Prefix, Body} = xao_split_def_parts(Rest),
    AllowBig = xao_user_struct_ret_p_with(xao_prefix_ret_type(Prefix), Tpset),
    {values, Psh, Piv0} = xao_split_param_info(Params, TopShadow, #{}, AllowBig),
    SetqVars = xao_collect_setq_vars_list(Body, nil),
    HasSetq = (not (SetqVars =:= nil orelse SetqVars =:= [])),
    Piv = case al_truthy(HasSetq) of
        true -> xao_intvars_del_syms(SetqVars, Piv0);
        false -> Piv0
    end,
    {values, Obody0, Ok, Chg0, BodyCerts0} = begin
        RootK = xao_def_root_class(Fhdr, Prefix, Body),
        case (RootK =:= nil orelse RootK =:= []) of
            true -> xao_opt_expr_list(Body, Laws, MaxIters, NodeCap, ImpureFns, Psh, Piv, HasSetq, nil, nil, true, nil);
            false -> xao_opt_root_body(al_car(Body), Laws, MaxIters, NodeCap, ImpureFns, Psh, Piv, HasSetq, RootK)
        end
    end,
    Obody = case al_truthy(Chg0) of
        true -> xao_def_body_keep_header(Prefix, Body, Obody0);
        false -> Obody0
    end,
    Chg = case al_truthy(Chg0) of
        true ->
            ((Obody =:= Obody0) orelse (not (Obody =:= Body)));
        false -> nil
    end,
    BodyCerts = case (Obody =:= Obody0) of
        true -> BodyCerts0;
        false -> case (Obody =:= Body) of
            true -> nil;
            false -> al_cons(nil, al_cdr(BodyCerts0))
        end
    end,
    CertPsh = case (al_truthy(RequireLeanCert) andalso al_truthy(Chg)) of
        true -> xao_narrow_cert_shadow(Psh);
        false -> nil
    end,
    RevertP = case al_truthy(RequireLeanCert) of
        true ->
            case al_truthy(Chg) of
                true ->
                    (not al_truthy(xao_defun_certifiable_p(Params, AllowBig, Body, Obody, BodyCerts, Chg, Ok, CertPsh, Bmap)));
                false -> nil
            end;
        false -> nil
    end,
    UseObody = case al_truthy(RevertP) of
        true -> Body;
        false -> Obody
    end,
    UseCerts = case al_truthy(RevertP) of
        true -> nil;
        false -> BodyCerts
    end,
    UseChg = case al_truthy(RevertP) of
        true -> nil;
        false -> Chg
    end,
    UseOk = case al_truthy(RevertP) of
        true -> true;
        false -> Ok
    end,
    Nf = case (al_truthy(RevertP) orelse (Chg =:= nil orelse Chg =:= [])) of
        true -> F;
        false -> [Kw | [Fhdr | al_cons(Params, xao_append_fast(Prefix, UseObody))]]
    end,
    Nrcnt = case al_truthy(UseChg) of
        true -> 1;
        false -> 0
    end,
    CustomP = case al_truthy(UseChg) of
        true ->
            case al_truthy(UseOk) of true -> xao_certs_use_custom_p(BodyCerts, Bmap); false -> nil end;
        false -> nil
    end,
    Nvcnt = case (not (al_truthy(UseChg) andalso al_truthy(UseOk))) of
        true -> 0;
        false -> case al_truthy(CustomP) of
            true -> 1000000;
            false -> 1
        end
    end,
    Crecs = case (al_truthy(RequireLeanCert) andalso al_truthy(UseChg) andalso al_truthy(UseOk)) of
        true -> [al_vec([Fname, Params, AllowBig, Body, UseObody, UseCerts, UseChg, UseOk, CertPsh, Piv])];
        false -> nil
    end,
    {values, Nf, 1, Nrcnt, Nvcnt, Crecs}.

%% Pure per-form optimizer returning (values opt-form dcnt rcnt vcnt crecs-list)
xao_opt_one_top_form(F, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, ModExps, RequireLeanCert, Bmap, AllowPar) ->
    case al_truthy(xao_opt_module_form_p(F)) of
        true -> ModShadow0 = xao_shadow_merge(TopShadow, xao_collect_top_shadow(al_cdr(al_cdr(F)), #{})),
        ModShadow = xao_apply_imports_in_body(al_cdr(al_cdr(F)), ModExps, ModShadow0),
        {values, Mobody, Mcnts, Mcrecs} = xao_opt_program_loop_ex(
            al_cdr(al_cdr(F)),
            Laws,
            MaxIters,
            NodeCap,
            ImpureFns,
            ModShadow,
            ModExps,
            RequireLeanCert,
            Bmap,
            AllowPar
        ),
        {values, [module | al_cons(al_car(al_cdr(F)), Mobody)], al_at(Mcnts, 0), al_at(Mcnts, 1), al_at(Mcnts, 2), Mcrecs};
        false -> case ((is_list(F) andalso F =/= []) andalso
            al_truthy(xao_defun_head_p(al_car(F))) andalso
            (xao_proper_list_len(F) >= 4) andalso
            al_truthy(xao_fn_hdr_valid_p(al_car(al_cdr(F)))) andalso
            al_truthy(xao_proper_list_p(al_nth(2, F)))) of
            true -> xao_opt_one_defun_form(F, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, RequireLeanCert, Bmap);
            false -> {values, F, 0, 0, 0, nil}
        end
    end.

%% Packed single-form task wrapper returning (vec opt-form dcnt rcnt vcnt crecs-list)
xao_opt_one_form_task(F, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, RequireLeanCert, Bmap) ->
    {values, Nf, Dd, Dr, Dv, Fcrecs} = xao_opt_one_top_form(
        F,
        Laws,
        MaxIters,
        NodeCap,
        ImpureFns,
        TopShadow,
        #{},
        RequireLeanCert,
        Bmap,
        nil
    ),
    al_vec([Nf, Dd, Dr, Dv, Fcrecs]).

%% Sequential program loop returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs)
xao_opt_program_seq_loop_m(Forms, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, ModExps, RequireLeanCert, Bmap, AllowPar, Acc, Crecs, Dcnt, Rcnt, Vcnt) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, lists:reverse(Acc), al_vec([Dcnt, Rcnt, Vcnt]), lists:reverse(Crecs)};
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                true ->
                    Nshadow = xao_apply_import_shadow(F, ModExps, TopShadow),
                    xao_opt_program_seq_loop_m(
                        al_cdr(Forms),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Nshadow,
                        ModExps,
                        RequireLeanCert,
                        Bmap,
                        AllowPar,
                        al_cons(F, Acc),
                        Crecs,
                        Dcnt,
                        Rcnt,
                        Vcnt
                    );
                false ->
                    {values, Nf, Dd, Dr, Dv, Fcrecs} = xao_opt_one_top_form(
                        F,
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        TopShadow,
                        ModExps,
                        RequireLeanCert,
                        Bmap,
                        AllowPar
                    ),
                    xao_opt_program_seq_loop_m(
                        al_cdr(Forms),
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        TopShadow,
                        ModExps,
                        RequireLeanCert,
                        Bmap,
                        AllowPar,
                        al_cons(Nf, Acc),
                        case (Fcrecs =:= nil orelse Fcrecs =:= []) of
                            true -> Crecs;
                            false -> xao_rev_append(Fcrecs, Crecs)
                        end,
                        al_wrap((Dcnt + Dd)),
                        al_wrap((Rcnt + Dr)),
                        al_wrap((Vcnt + Dv))
                    )
            end
    end.

%% Sequential whole-program optimization driver collecting in-file module exports first.
xao_opt_program_seq_loop(Forms, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, RequireLeanCert, Bmap, AllowPar, Acc, Crecs, Dcnt, Rcnt, Vcnt) ->
    xao_opt_program_seq_loop_m(
        Forms,
        xao_ensure_law_index(Laws),
        MaxIters,
        NodeCap,
        ImpureFns,
        TopShadow,
        xao_collect_mod_exports(Forms, #{}),
        RequireLeanCert,
        Bmap,
        AllowPar,
        Acc,
        Crecs,
        Dcnt,
        Rcnt,
        Vcnt
    ).

%% Pre-tag each top-level form with its effective shadow map across sequential (import ...) forms
xao_pair_forms_with_shadow(Forms, Shadow, ModExps, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                true ->
                    Nshadow = xao_apply_import_shadow(F, ModExps, Shadow),
                    xao_pair_forms_with_shadow(al_cdr(Forms), Nshadow, ModExps, al_cons(al_cons(Shadow, F), Acc));
                false -> xao_pair_forms_with_shadow(al_cdr(Forms), Shadow, ModExps, al_cons(al_cons(Shadow, F), Acc))
            end
    end.

%% Optimize a chunk of shadow-tagged top-level forms sequentially and accumulate counts and proof records.
xao_opt_pforms_seq_loop(Pforms, Laws, MaxIters, NodeCap, ImpureFns, ModExps, RequireLeanCert, Bmap, Acc, Crecs, Dcnt, Rcnt, Vcnt) ->
    case (Pforms =:= nil orelse Pforms =:= []) of
        true -> {values, lists:reverse(Acc), al_vec([Dcnt, Rcnt, Vcnt]), lists:reverse(Crecs)};
        false ->
            Pf = al_car(Pforms),
            Fshadow = al_car(Pf),
            F = al_cdr(Pf),
            {values, Nf, Dd, Dr, Dv, Fcrecs} = xao_opt_one_top_form(
                F,
                Laws,
                MaxIters,
                NodeCap,
                ImpureFns,
                Fshadow,
                ModExps,
                RequireLeanCert,
                Bmap,
                nil
            ),
            xao_opt_pforms_seq_loop(
                al_cdr(Pforms),
                Laws,
                MaxIters,
                NodeCap,
                ImpureFns,
                ModExps,
                RequireLeanCert,
                Bmap,
                al_cons(Nf, Acc),
                case (Fcrecs =:= nil orelse Fcrecs =:= []) of
                    true -> Crecs;
                    false -> xao_rev_append(Fcrecs, Crecs)
                end,
                al_wrap((Dcnt + Dd)),
                al_wrap((Rcnt + Dr)),
                al_wrap((Vcnt + Dv))
            )
    end.

%% Worker entrypoint optimizing one AST-weighted chunk of top-level forms for pmap-vec parallel execution.
xao_opt_program_chunk(Pforms, Laws, MaxIters, NodeCap, ImpureFns, ModExps, RequireLeanCert, Bmap) ->
    {values, Oforms, Cnts, Crecs} = xao_opt_pforms_seq_loop(
        Pforms,
        Laws,
        MaxIters,
        NodeCap,
        ImpureFns,
        ModExps,
        RequireLeanCert,
        Bmap,
        nil,
        nil,
        0,
        0,
        0
    ),
    al_vec([Oforms, Cnts, Crecs]).

%% AST-weighted 4-chunk deterministic splitter for balanced 4-core pmap-vec dispatch
%% Estimate optimization work weight for a top-level form using its AST size (defuns and modules weighted, others 1).
% -spec xao_form_opt_weight(any()) -> integer().
xao_form_opt_weight(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        (al_truthy(xao_defun_head_p(al_car(F))) orelse (al_car(F) =:= module))) of
        true -> al_wrap((xao_ast_size(F) + 1));
        false -> 1
    end.

%% Annotate each item with its integer optimization weight using a checked weight function and sum the total weight.
% -spec xao_weigh_items_loop(list(A), fun((A) -> integer()), integer(), list({integer(), A})) -> {values, integer(), list({integer(), A})}.
xao_weigh_items_loop(Items, WeightFn, Tot, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, Tot, lists:reverse(Acc)};
        false ->
            It = al_car(Items),
            W = WeightFn(It),
            xao_weigh_items_loop(al_cdr(Items), WeightFn, al_wrap((Tot + W)), al_cons(al_cons(W, It), Acc))
    end.

%% Strip weight prefixes from a list of weighted items.
% -spec xao_unwrap_wforms_loop(list({A, B}), list(B)) -> list(B).
xao_unwrap_wforms_loop(Wforms, Acc) ->
    case (Wforms =:= nil orelse Wforms =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_unwrap_wforms_loop(al_cdr(Wforms), al_cons(al_cdr(al_car(Wforms)), Acc))
    end.

%% Greedily slice a prefix of weighted items closest to a target weight budget.
% -spec xao_take_weight_chunk(list({integer(), A}), integer(), integer(), list(A)) -> {values, list(A), list({integer(), A}), integer()}.
xao_take_weight_chunk(Wforms, Target, CurW, Acc) ->
    case (Wforms =:= nil orelse Wforms =:= []) of
        true -> {values, lists:reverse(Acc), nil, CurW};
        false ->
            Item = al_car(Wforms),
            W = al_car(Item),
            F = al_cdr(Item),
            Nw = al_wrap((CurW + W)),
            case ((not (Acc =:= nil orelse Acc =:= [])) andalso
                (Nw > Target) andalso
                (al_wrap((Nw - Target)) > al_wrap((Target - CurW)))) of
                true -> {values, lists:reverse(Acc), Wforms, CurW};
                false -> xao_take_weight_chunk(al_cdr(Wforms), Target, Nw, al_cons(F, Acc))
            end
    end.

%% Partition items into 4 weight-balanced deterministic chunks using a checked weight function.
% -spec xao_split_4_chunks_by(list(A), fun((A) -> integer())) -> list(list(A)).
xao_split_4_chunks_by(Items, WeightFn) ->
    {values, Tot, Wforms0} = xao_weigh_items_loop(Items, WeightFn, 0, nil),
    T0 = al_div(Tot, 4),
    {values, Ch0, Rem1, W0} = xao_take_weight_chunk(Wforms0, T0, 0, nil),
    Remw1 = al_wrap((Tot - W0)),
    T1 = al_div(Remw1, 3),
    {values, Ch1, Rem2, W1} = xao_take_weight_chunk(Rem1, T1, 0, nil),
    Remw2 = al_wrap((Remw1 - W1)),
    T2 = al_div(Remw2, 2),
    {values, Ch2, Rem3, _W2} = xao_take_weight_chunk(Rem2, T2, 0, nil),
    Ch3 = xao_unwrap_wforms_loop(Rem3, nil),
    al_vec([Ch0, Ch1, Ch2, Ch3]).

%% Partition shadow-tagged top-level forms into 4 AST-balanced deterministic chunks for 4-core pmap-vec optimization.
% -spec xao_split_4_chunks(list({xao_shadow_set(), any()})) -> list(list({xao_shadow_set(), any()})).
xao_split_4_chunks(Pforms) ->
    xao_split_4_chunks_by(Pforms, fun(Pf) -> xao_form_opt_weight(al_cdr(Pf)) end).

%% Run a checked worker function across a vector of work chunks in parallel via pmap-vec.
% -spec xao_pmap_chunks(fun((A) -> B), list(A)) -> list(B).
xao_pmap_chunks(Worker, Chunks) ->
    pmap_vec(Worker, Chunks).

%% Reassemble optimized forms, rewrite/verification counts, and Lean cert records from 4 parallel chunks in exact order.
% -spec xao_merge_chunk_results(list(list())) -> {values, list(any()), list(), list(list())}.
xao_merge_chunk_results(Res) ->
    R0 = al_at(Res, 0),
    R1 = al_at(Res, 1),
    R2 = al_at(Res, 2),
    R3 = al_at(Res, 3),
    C0 = al_at(R0, 1),
    C1 = al_at(R1, 1),
    C2 = al_at(R2, 1),
    C3 = al_at(R3, 1),
    Dcnt = al_wrap((al_wrap((al_at(C0, 0) + al_at(C1, 0))) + al_wrap((al_at(C2, 0) + al_at(C3, 0))))),
    Rcnt = al_wrap((al_wrap((al_at(C0, 1) + al_at(C1, 1))) + al_wrap((al_at(C2, 1) + al_at(C3, 1))))),
    Vcnt = al_wrap((al_wrap((al_at(C0, 2) + al_at(C1, 2))) + al_wrap((al_at(C2, 2) + al_at(C3, 2))))),
    Oforms = xao_append_fast(
        al_at(R0, 0),
        xao_append_fast(al_at(R1, 0), xao_append_fast(al_at(R2, 0), al_at(R3, 0)))
    ),
    Crecs = xao_append_fast(
        al_at(R0, 2),
        xao_append_fast(al_at(R1, 2), xao_append_fast(al_at(R2, 2), al_at(R3, 2)))
    ),
    {values, Oforms, al_vec([Dcnt, Rcnt, Vcnt]), Crecs}.

%% Detect whether a program contains any top-level `import` form so parallel chunking knows whether per-form import shadowing must be precomputed.
% -spec xao_has_top_import_p(list(any())) -> boolean().
xao_has_top_import_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso (al_car(al_car(Forms)) =:= import)) of
            true -> true;
            false -> xao_has_top_import_p(al_cdr(Forms))
        end
    end.

%% Optimize one chunk of top-level forms sharing a uniform `top-shadow` map (used when no top-level `import` alters shadowing mid-file).
% -spec xao_opt_forms_chunk_uniform(list(any()), any(), integer(), integer(), any(), xao_shadow_set(), xao_mod_exports(), boolean(), xao_sym_set()) -> list().
xao_opt_forms_chunk_uniform(Forms, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, ModExps, RequireLeanCert, Bmap) ->
    {values, Oforms, Cnts, Crecs} = xao_opt_program_seq_loop_m(
        Forms,
        Laws,
        MaxIters,
        NodeCap,
        ImpureFns,
        TopShadow,
        ModExps,
        RequireLeanCert,
        Bmap,
        nil,
        nil,
        nil,
        0,
        0,
        0
    ),
    al_vec([Oforms, Cnts, Crecs]).

%% Partition plain top-level forms into 4 weight-balanced chunks for parallel optimization via `pmap-vec`.
% -spec xao_split_4_chunks_plain(list(any())) -> list(list(any())).
xao_split_4_chunks_plain(Forms) ->
    xao_split_4_chunks_by(Forms, fun xao_form_opt_weight/1).

%% Whole-program optimizer returning (values opt-forms (vec dcnt rcnt vcnt) cert-recs)
% -spec xao_opt_program_loop_ex(list(any()), any(), integer(), integer(), any(), xao_shadow_set(), xao_mod_exports(), boolean(), xao_sym_set(), boolean()) -> any().
xao_opt_program_loop_ex(Forms, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, ModExps, RequireLeanCert, Bmap, AllowPar) ->
    case ((AllowPar =:= nil orelse AllowPar =:= []) orelse (xao_proper_list_len(Forms) < 8)) of
        true -> xao_opt_program_seq_loop_m(
            Forms,
            Laws,
            MaxIters,
            NodeCap,
            ImpureFns,
            TopShadow,
            ModExps,
            RequireLeanCert,
            Bmap,
            AllowPar,
            nil,
            nil,
            0,
            0,
            0
        );
        false -> case al_truthy(xao_has_top_import_p(Forms)) of
            true -> _Th1 = nil,
            _Th2 = xao_pair_forms_with_shadow(Forms, TopShadow, ModExps, _Th1),
            _Th3 = xao_split_4_chunks(_Th2),
            _Th4 = xao_pmap_chunks(
                fun(Ch) -> xao_opt_program_chunk(Ch, Laws, MaxIters, NodeCap, ImpureFns, ModExps, RequireLeanCert, Bmap) end,
                _Th3
            ),
            xao_merge_chunk_results(_Th4);
            false -> _Th1_1 = Forms,
            _Th2_1 = xao_split_4_chunks_plain(_Th1_1),
            _Th3_1 = xao_pmap_chunks(
                fun(Ch_1) -> xao_opt_forms_chunk_uniform(
                        Ch_1,
                        Laws,
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        TopShadow,
                        ModExps,
                        RequireLeanCert,
                        Bmap
                    ) end,
                _Th2_1
            ),
            xao_merge_chunk_results(_Th3_1)
        end
    end.

%% Top-level program optimization loop with module-export resolution and parallel dispatch enabled.
% -spec xao_opt_program_loop(list(any()), any(), integer(), integer(), any(), xao_shadow_set(), boolean(), xao_sym_set()) -> any().
xao_opt_program_loop(Forms, Laws, MaxIters, NodeCap, ImpureFns, TopShadow, RequireLeanCert, Bmap) ->
    xao_opt_program_loop_ex(
        Forms,
        Laws,
        MaxIters,
        NodeCap,
        ImpureFns,
        TopShadow,
        xao_collect_mod_exports(Forms, #{}),
        RequireLeanCert,
        Bmap,
        true
    ).

%% Optimize a whole program under an initial `top-shadow` map and return rewritten forms, node/rewrite statistics, and Lean certificate records.
% -spec xao_optimize_program_cert_with_shadow_ex(list(any()), any(), integer(), integer(), boolean(), xao_shadow_set(), xao_mod_exports()) -> any().
xao_optimize_program_cert_with_shadow_ex(Forms, Laws, MaxIters, NodeCap, RequireLeanCert, TopShadow, ModExps) ->
    OrigNodes = xao_prog_ast_size(Forms),
    ImpureFns = xao_find_impure_defuns(Forms),
    LawIdx = xao_ensure_law_index(Laws),
    Bmap = xao_builtin_law_names_map(),
    {values, Oforms, Cnts, Crecs} = xao_opt_program_loop_ex(
        Forms,
        LawIdx,
        MaxIters,
        NodeCap,
        ImpureFns,
        TopShadow,
        ModExps,
        RequireLeanCert,
        Bmap,
        true
    ),
    Rcnt = al_at(Cnts, 1),
    OptNodes = case (Rcnt =:= 0) of
        true -> OrigNodes;
        false -> xao_prog_ast_size(Oforms)
    end,
    {values, Oforms, al_vec([
    al_at(Cnts, 0),
    Rcnt,
    al_mod(al_at(Cnts, 2), 1000000),
    OrigNodes,
    OptNodes,
    al_div(al_at(Cnts, 2), 1000000)
]), Crecs}.

%% Optimize a whole program under a given `top-shadow` map while computing in-file module exports on demand.
% -spec xao_optimize_program_cert_with_shadow(list(any()), any(), integer(), integer(), boolean(), xao_shadow_set()) -> any().
xao_optimize_program_cert_with_shadow(Forms, Laws, MaxIters, NodeCap, RequireLeanCert, TopShadow) ->
    xao_optimize_program_cert_with_shadow_ex(
        Forms,
        Laws,
        MaxIters,
        NodeCap,
        RequireLeanCert,
        TopShadow,
        xao_collect_mod_exports(Forms, #{})
    ).

%% Run whole-program optimization with impurity/shadow analysis, decoding verified vs unverified-custom rewrite counts.
xao_optimize_program_cert_ex(Forms, Laws, MaxIters, NodeCap, RequireLeanCert) ->
    xao_optimize_program_cert_with_shadow(
        Forms,
        Laws,
        MaxIters,
        NodeCap,
        RequireLeanCert,
        xao_collect_top_shadow(Forms, #{})
    ).

%% Optimize a program while enforcing Lean 4 certificateability (reverting uncertifiable rewrites).
xao_optimize_program_cert(Forms, Laws, MaxIters, NodeCap) ->
    xao_optimize_program_cert_ex(Forms, Laws, MaxIters, NodeCap, true).

%% Optimize a program without requiring Lean 4 certificate emission, returning forms and summary counts.
xao_optimize_program(Forms, Laws, MaxIters, NodeCap) ->
    {values, Oforms, Sv, _Crecs} = xao_optimize_program_cert_ex(Forms, Laws, MaxIters, NodeCap, nil),
    {values, Oforms, al_at(Sv, 0), al_at(Sv, 1), al_at(Sv, 2), al_at(Sv, 3), al_at(Sv, 4)}.

%% Search byte strings with the native scanner rather than walking candidate offsets in Alien.
% -spec xao_str_contains_p(string(), string()) -> boolean().
xao_str_contains_p(Hay, Needle) ->
    ((al_len(Needle) =:= 0) orelse (string_find(Hay, Needle, 0) >= 0)).

%% Test a literal prefix without slicing or walking its bytes in Alien.
% -spec xao_str_starts_with_p(string(), string()) -> boolean().
xao_str_starts_with_p(S, Pfx) ->
    string_eq_at(S, 0, Pfx).

%% Concatenate certificate fragments with the native separator-aware builder.
% -spec xao_join(xao_str_list(), string()) -> string().
xao_join(Items, Sep) ->
    string_join(Items, Sep).

%% Identify Lean 4 reserved keywords and forbidden proof tokens (sorry, axiom, native_decide) for identifier escaping.
xao_lean_keyword_p(S) ->
    ((S =:= "def") orelse
        (S =:= "end") orelse
        (S =:= "if") orelse
        (S =:= "then") orelse
        (S =:= "else") orelse
        (S =:= "match") orelse
        (S =:= "with") orelse
        (S =:= "let") orelse
        (S =:= "in") orelse
        (S =:= "do") orelse
        (S =:= "fun") orelse
        (S =:= "by") orelse
        (S =:= "where") orelse
        (S =:= "import") orelse
        (S =:= "namespace") orelse
        (S =:= "theorem") orelse
        (S =:= "lemma") orelse
        (S =:= "inductive") orelse
        (S =:= "structure") orelse
        (S =:= "class") orelse
        (S =:= "instance") orelse
        (S =:= "return") orelse
        (S =:= "for") orelse
        (S =:= "partial") orelse
        (S =:= "mutual") orelse
        (S =:= "open") orelse
        (S =:= "variable") orelse
        (S =:= "section") orelse
        (S =:= "private") orelse
        (S =:= "protected") orelse
        (S =:= "abbrev") orelse
        (S =:= "axiom") orelse
        (S =:= "opaque") orelse
        (S =:= "example") orelse
        (S =:= "have") orelse
        (S =:= "show") orelse
        (S =:= "from") orelse
        (S =:= "calc") orelse
        (S =:= "try") orelse
        (S =:= "deriving") orelse
        (S =:= "extends") orelse
        (S =:= "true") orelse
        (S =:= "false") orelse
        (S =:= "type") orelse
        (S =:= "prop") orelse
        (S =:= "at") orelse
        (S =:= "of") orelse
        (S =:= "to") orelse
        (S =:= "is") orelse
        (S =:= "as") orelse
        (S =:= "noncomputable") orelse
        (S =:= "forall") orelse
        (S =:= "exists") orelse
        (S =:= "sorry") orelse
        (S =:= "admit") orelse
        (S =:= "sorryAx") orelse
        (S =:= "unsafe") orelse
        (S =:= "extern") orelse
        (S =:= "implemented_by") orelse
        (S =:= "native_decide")).

%% Check whether a byte is valid in an ASCII Lean 4 identifier (letter, digit, or underscore).
xao_lean_ident_char_p(C) ->
    (((C >= 97) andalso (C =< 122)) orelse
        ((C >= 65) andalso (C =< 90)) orelse
        ((C >= 48) andalso (C =< 57)) orelse
        (C =:= 95)).

%% Map non-identifier Alien symbol punctuation to readable, injective Lean 4 identifier suffixes.
xao_lean_san_char(C) ->
    case (C =:= 45) of
        true -> "_";
        false -> case (C =:= 63) of
            true -> "_p";
            false -> case (C =:= 33) of
                true -> "_bang";
                false -> case (C =:= 43) of
                    true -> "_plus";
                    false -> case (C =:= 42) of
                        true -> "_star";
                        false -> case (C =:= 47) of
                            true -> "_slash";
                            false -> case (C =:= 61) of
                                true -> "_eq";
                                false -> case (C =:= 60) of
                                    true -> "_lt";
                                    false -> case (C =:= 62) of
                                        true -> "_gt";
                                        false -> ("_c" ++ al_str(C) ++ "_")
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Sanitize every character of an Alien symbol into valid Lean 4 identifier syntax.
xao_lean_san_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true ->
            case ((Acc =:= nil orelse Acc =:= []) andalso (Start =:= 0)) of
                true -> S;
                false ->
                    Acc1 = case (Start < N) of
                        true -> al_cons(al_sub(S, Start, N), Acc);
                        false -> Acc
                    end,
                    bytes_concat(lists:reverse(Acc1))
            end;
        false ->
            C = al_at(S, I),
            case al_truthy(xao_lean_ident_char_p(C)) of
                true -> xao_lean_san_loop(S, al_wrap((I + 1)), N, Start, Acc);
                false ->
                    Acc1_1 = case (I > Start) of
                        true -> al_cons(al_sub(S, Start, I), Acc);
                        false -> Acc
                    end,
                    xao_lean_san_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(xao_lean_san_char(C), Acc1_1))
            end
    end.

%% Convert an Alien symbol into a hygienic Lean 4 identifier avoiding keywords and internal _lv_/_xa_ prefixes.
xao_lean_ident(Sym) ->
    Raw = case is_atom(Sym) of
        true -> al_str(Sym);
        false -> Sym
    end,
    San = xao_lean_san_loop(Raw, 0, al_len(Raw), 0, nil),
    San1 = case (al_len(San) =:= 0) of
        true -> "v_empty";
        false -> San
    end,
    C0 = al_at(San1, 0),
    San2 = case ((C0 >= 48) andalso (C0 =< 57)) of
        true -> ("v_" ++ San1);
        false -> San1
    end,
    San3 = case (al_truthy(xao_str_starts_with_p(San2, "_lv_")) orelse
        al_truthy(xao_str_starts_with_p(San2, "_hlv_")) orelse
        al_truthy(xao_str_starts_with_p(San2, "_xa_"))) of
        true -> ("u" ++ San2);
        false -> San2
    end,
    case al_truthy(xao_lean_keyword_p(San3)) of
        true -> (San3 ++ "_v");
        false -> San3
    end.

%% Sanitize a built-in law name to match its theorem name (law_<name>_sound) in alien_opt_rules.lean.
xao_lean_law_ident(Sym) ->
    S = al_str(Sym),
    xao_lean_san_loop(S, 0, al_len(S), 0, nil).

%% Format an integer literal for Lean 4, parenthesizing negative values.
xao_lean_int(N) ->
    case (N < 0) of
        true -> ("(" ++ al_str(N) ++ ")");
        false -> al_str(N)
    end.

%% Escape quotes, backslashes, and control characters for Lean 4 string literals.
xao_lean_esc_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true ->
            case ((Acc =:= nil orelse Acc =:= []) andalso (Start =:= 0)) of
                true -> S;
                false ->
                    Acc1 = case (Start < N) of
                        true -> al_cons(al_sub(S, Start, N), Acc);
                        false -> Acc
                    end,
                    bytes_concat(lists:reverse(Acc1))
            end;
        false ->
            C = al_at(S, I),
            Esc = case C of
                34 -> "\\\"";
                92 -> "\\\\";
                10 -> "\\n";
                13 -> "\\r";
                9 -> "\\t";
                _ -> nil
            end,
            case (Esc =:= nil orelse Esc =:= []) of
                true -> xao_lean_esc_loop(S, al_wrap((I + 1)), N, Start, Acc);
                false ->
                    Acc1_1 = case (I > Start) of
                        true -> al_cons(al_sub(S, Start, I), Acc);
                        false -> Acc
                    end,
                    xao_lean_esc_loop(S, al_wrap((I + 1)), N, al_wrap((I + 1)), al_cons(Esc, Acc1_1))
            end
    end.

%% Format a string as a double-quoted Lean 4 literal.
xao_lean_str(S) ->
    ("\"" ++ xao_lean_esc_loop(S, 0, al_len(S), 0, nil) ++ "\"").

%% Prepend a string to a list only if not already present (preserving manifest uniqueness).
% -spec xao_add_uniq_str(string(), xao_str_list()) -> xao_str_list().
xao_add_uniq_str(S, Xs) ->
    xao_add_uniq_elem(S, Xs).

%% Collect distinct law names and step rule names referenced in a rewrite step chain.
xao_collect_steps_rules(Steps, LawsAcc, StepsAcc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> {values, LawsAcc, StepsAcc};
        false ->
            St = al_car(Steps),
            Rname = al_nth(2, St),
            Rs = al_str(Rname),
            Sacc1 = xao_add_uniq_str(Rs, StepsAcc),
            Lacc1 = case (Rname =:= 'const-fold') of
                true -> LawsAcc;
                false -> xao_add_uniq_str(Rs, LawsAcc)
            end,
            xao_collect_steps_rules(al_cdr(Steps), Lacc1, Sacc1)
    end.

%% Collect used law and step names across a list of structured proof certificates.
xao_pcert_list_collect_rules(Pcs, LawsAcc, StepsAcc) ->
    case (Pcs =:= nil orelse Pcs =:= []) of
        true -> {values, LawsAcc, StepsAcc};
        false ->
            {values, L1, S1} = xao_pcert_collect_rules(al_car(Pcs), LawsAcc, StepsAcc),
            xao_pcert_list_collect_rules(al_cdr(Pcs), L1, S1)
    end.

%% Collect used law and step names from per-binding proof certificates.
xao_bcerts_collect_rules(Bcerts, LawsAcc, StepsAcc) ->
    case (Bcerts =:= nil orelse Bcerts =:= []) of
        true -> {values, LawsAcc, StepsAcc};
        false ->
            Bc = al_car(Bcerts),
            case (Bc =:= nil orelse Bc =:= []) of
                true -> xao_bcerts_collect_rules(al_cdr(Bcerts), LawsAcc, StepsAcc);
                false ->
                    {values, L1, S1} = xao_pcert_collect_rules(al_at(Bc, 3), LawsAcc, StepsAcc),
                    xao_bcerts_collect_rules(al_cdr(Bcerts), L1, S1)
            end
    end.

%% Recursively traverse a structured proof certificate (steps, let, let*, app, opaque) to list used rules.
xao_pcert_collect_rules(Pc, LawsAcc, StepsAcc) ->
    case (Pc =:= nil orelse Pc =:= []) of
        true -> {values, LawsAcc, StepsAcc};
        false ->
            Tag = al_at(Pc, 0),
            case (Tag =:= steps) of
                true -> xao_collect_steps_rules(al_at(Pc, 1), LawsAcc, StepsAcc);
                false -> case ((Tag =:= 'let*') orelse (Tag =:= 'let')) of
                    true -> {values, L1, S1} = xao_bcerts_collect_rules(al_at(Pc, 1), LawsAcc, StepsAcc),
                    xao_pcert_collect_rules(al_at(Pc, 2), L1, S1);
                    false -> case (Tag =:= app) of
                        true -> {values, L1_1, S1_1} = xao_pcert_list_collect_rules(al_at(Pc, 4), LawsAcc, StepsAcc),
                        xao_collect_steps_rules(al_at(Pc, 5), L1_1, S1_1);
                        false -> case (Tag =:= opaque) of
                            true -> xao_pcert_list_collect_rules(al_at(Pc, 1), LawsAcc, StepsAcc);
                            false -> {values, LawsAcc, StepsAcc}
                        end
                    end
                end
            end
    end.

%% Aggregate all law and step names used across every certified defun record for the Lean 4 manifest.
xao_collect_crecs_rules(Crecs, LawsAcc, StepsAcc) ->
    case (Crecs =:= nil orelse Crecs =:= []) of
        true -> {values, lists:reverse(LawsAcc), lists:reverse(StepsAcc)};
        false ->
            Rec = al_car(Crecs),
            {values, L1, S1} = xao_pcert_list_collect_rules(al_at(Rec, 5), LawsAcc, StepsAcc),
            xao_collect_crecs_rules(al_cdr(Crecs), L1, S1)
    end.

%% Insert the declared built-in law names into a linear lookup map.
% -spec xao_builtin_law_names_map_loop(xao_sym_list(), xao_uniq_sym_set()) -> xao_uniq_sym_set().
xao_builtin_law_names_map_loop(Names, M) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> M;
        false -> xao_builtin_law_names_map_loop(al_cdr(Names), al_put(M, al_car(Names), true))
    end.

%% Build the membership map of kernel-certified built-in law names without recompiling the law suite.
% -spec xao_builtin_law_names_map() -> xao_sym_set().
xao_builtin_law_names_map() ->
    xao_builtin_law_names_map_loop(xao_builtin_law_names(), #{}).

%% Map each Alien operator supported by AlienOptRules to its arity and Lean 4 evaluator function name.
xao_cert_op_info(Op) ->
    case Op of
        '+' -> al_cons(2, "evalAdd");
        '-' -> al_cons(2, "evalSub");
        '*' -> al_cons(2, "evalMul");
        'fx+' -> al_cons(2, "evalFxAdd");
        'fx-' -> al_cons(2, "evalFxSub");
        'fx*' -> al_cons(2, "evalFxMul");
        fxand -> al_cons(2, "evalFxAnd");
        fxor -> al_cons(2, "evalFxOr");
        fxxor -> al_cons(2, "evalFxXor");
        fxshl -> al_cons(2, "evalFxShl");
        fxshr -> al_cons(2, "evalFxShr");
        'fx<' -> al_cons(2, "evalFxLt");
        'fx>' -> al_cons(2, "evalFxGt");
        'fx<=' -> al_cons(2, "evalFxLe");
        'fx>=' -> al_cons(2, "evalFxGe");
        'fx=' -> al_cons(2, "evalFxEq");
        '<' -> al_cons(2, "evalLt");
        '>' -> al_cons(2, "evalGt");
        '<=' -> al_cons(2, "evalLe");
        '>=' -> al_cons(2, "evalGe");
        '=' -> al_cons(2, "evalNumEq");
        equal -> al_cons(2, "evalEqual");
        'not' -> al_cons(1, "evalNot");
        null -> al_cons(1, "evalNull");
        pairp -> al_cons(1, "evalPairp");
        numberp -> al_cons(1, "evalNumberp");
        car -> al_cons(1, "evalCar");
        cdr -> al_cons(1, "evalCdr");
        reverse -> al_cons(1, "evalReverse");
        cons -> al_cons(2, "evalCons");
        append -> al_cons(2, "evalAppend");
        'and' -> al_cons(2, "evalAnd");
        'or' -> al_cons(2, "evalOr");
        'if' -> al_cons(3, "evalIf");
        _ -> nil
    end.

%% Verify that every argument expression lies within the Lean 4 certificateable fragment.
xao_cert_expr_list_ok_p(Args, Vmap, Shadow) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_cert_expr_ok_p(al_car(Args), Vmap, Shadow)) of
            true -> xao_cert_expr_list_ok_p(al_cdr(Args), Vmap, Shadow);
            false -> nil
        end
    end.

%% Validate let/let* bindings for Lean 4 certificate emission while updating bound-variable and shadow maps.
xao_cert_let_binds_ok_p(Binds, Vmap, Shadow, SeqP, VmapOut, ShadowOut) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> {values, true, VmapOut, ShadowOut};
        false ->
            B = al_car(Binds),
            case (not ((is_list(B) andalso B =/= []) andalso al_truthy(xao_list_len_eq(B, 2)))) of
                true -> {values, nil, VmapOut, ShadowOut};
                false ->
                    Vs = xao_bind_var_sym(B),
                    case ((Vs =:= nil orelse Vs =:= []) orelse
                        (Vs =:= '__xa_nil_sym') orelse
                        (not al_truthy(xao_cert_expr_ok_p(al_car(al_cdr(B)), Vmap, Shadow)))) of
                        true -> {values, nil, VmapOut, ShadowOut};
                        false ->
                            Vm1 = al_put(VmapOut, Vs, true),
                            Sh1 = al_put(ShadowOut, Vs, true),
                            case al_truthy(SeqP) of
                                true -> xao_cert_let_binds_ok_p(al_cdr(Binds), Vm1, Sh1, true, Vm1, Sh1);
                                false -> xao_cert_let_binds_ok_p(al_cdr(Binds), Vmap, Shadow, nil, Vm1, Sh1)
                            end
                    end
            end
    end.

%% Check whether an expression can be faithfully translated into AlienOptRules Lean 4 terms.
xao_cert_expr_ok_p(Expr, Vmap, Shadow) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> (not maps:is_key('__xa_nil_sym', Shadow));
        false -> case (Expr =:= true) of
            true -> (not maps:is_key(true, Shadow));
            false -> case al_truthy(xao_int_lit_p(Expr)) of
                true -> true;
                false -> case is_atom(Expr) of
                    true -> maps:is_key(Expr, Vmap);
                    false -> case (not ((is_list(Expr) andalso Expr =/= []) andalso
                        al_truthy(xao_proper_list_p(Expr)) andalso
                        is_atom(al_car(Expr)))) of
                        true -> nil;
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case (((Hd =:= 'let') orelse (Hd =:= 'let*')) andalso
                            al_truthy(xao_list_len_eq(Expr, 3)) andalso
                            al_truthy(xao_proper_list_p(al_car(al_cdr(Expr))))) of
                            true -> {values, Ok, Vm2, Sh2} = xao_cert_let_binds_ok_p(al_car(al_cdr(Expr)), Vmap, Shadow, (Hd =:= 'let*'), Vmap, Shadow),
                            case al_truthy(Ok) of true -> xao_cert_expr_ok_p(al_nth(2, Expr), Vm2, Sh2); false -> nil end;
                            false -> case maps:is_key(Hd, Shadow) of
                                true -> nil;
                                false -> case (Hd =:= list) of
                                    true -> xao_cert_expr_list_ok_p(Args, Vmap, Shadow);
                                    false -> Info = xao_cert_op_info(Hd),
                                    case (not (Info =:= nil orelse Info =:= [])) of
                                        true ->
                                            case al_truthy(xao_list_len_eq(Args, al_car(Info))) of
                                                true ->
                                                    xao_cert_expr_list_ok_p(Args, Vmap, Shadow);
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
    end.

%% Verify that every step in a proof chain uses only built-in/const-fold rules and certificateable terms.
xao_cert_steps_ok_p(Steps, Vmap, Shadow, Bmap) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> true;
        false ->
            St = al_car(Steps),
            Sfrom = al_nth(0, St),
            Sto = al_nth(1, St),
            Srule = al_nth(2, St),
            case (((Srule =:= 'const-fold') orelse maps:is_key(Srule, Bmap)) andalso
                al_truthy(xao_cert_expr_ok_p(Sfrom, Vmap, Shadow)) andalso
                al_truthy(xao_cert_expr_ok_p(Sto, Vmap, Shadow))) of
                true -> xao_cert_steps_ok_p(al_cdr(Steps), Vmap, Shadow, Bmap);
                false -> nil
            end
    end.

%% Verify per-argument proof certificates for a bottom-up optimized operator application.
xao_cert_arg_pcerts_ok_p(Origs, Opts, Pcs, Vmap, Shadow, Bmap) ->
    case ((Origs =:= nil orelse Origs =:= []) andalso
        (Opts =:= nil orelse Opts =:= []) andalso
        (Pcs =:= nil orelse Pcs =:= [])) of
        true -> true;
        false -> case ((Origs =:= nil orelse Origs =:= []) orelse
            (Opts =:= nil orelse Opts =:= []) orelse
            (Pcs =:= nil orelse Pcs =:= [])) of
            true -> nil;
            false -> case al_truthy(xao_cert_pcert_ok_p(al_car(Origs), al_car(Opts), al_car(Pcs), Vmap, Shadow, Bmap)) of
                true -> xao_cert_arg_pcerts_ok_p(al_cdr(Origs), al_cdr(Opts), al_cdr(Pcs), Vmap, Shadow, Bmap);
                false -> nil
            end
        end
    end.

%% Verify binding RHS proof certificates for a let or let* form before Lean 4 emission.
xao_cert_bcerts_ok_p(Bcerts, Vmap, Shadow, SeqP, VmapOut, ShadowOut, Bmap) ->
    case (Bcerts =:= nil orelse Bcerts =:= []) of
        true -> {values, true, VmapOut, ShadowOut};
        false ->
            Bc = al_car(Bcerts),
            case (Bc =:= nil orelse Bc =:= []) of
                true -> {values, nil, VmapOut, ShadowOut};
                false ->
                    Vs = al_at(Bc, 0),
                    Ro = al_at(Bc, 1),
                    Rn = al_at(Bc, 2),
                    Rp = al_at(Bc, 3),
                    case ((Vs =:= nil orelse Vs =:= []) orelse
                        (Vs =:= '__xa_nil_sym') orelse
                        (not al_truthy(xao_cert_pcert_ok_p(Ro, Rn, Rp, Vmap, Shadow, Bmap)))) of
                        true -> {values, nil, VmapOut, ShadowOut};
                        false ->
                            Vm1 = al_put(VmapOut, Vs, true),
                            Sh1 = al_put(ShadowOut, Vs, true),
                            case al_truthy(SeqP) of
                                true -> xao_cert_bcerts_ok_p(al_cdr(Bcerts), Vm1, Sh1, true, Vm1, Sh1, Bmap);
                                false -> xao_cert_bcerts_ok_p(al_cdr(Bcerts), Vmap, Shadow, nil, Vm1, Sh1, Bmap)
                            end
                    end
            end
    end.

%% Decide whether a structured proof certificate can be emitted as a complete sorry-free Lean 4 proof.
xao_cert_pcert_ok_p(Orig, Opt, Pcert, Vmap, Shadow, Bmap) ->
    case (Pcert =:= nil orelse Pcert =:= []) of
        true -> case (Orig =:= Opt) of true -> xao_cert_expr_ok_p(Orig, Vmap, Shadow); false -> nil end;
        false ->
            Tag = al_at(Pcert, 0),
            case (Tag =:= steps) of
                true -> case al_truthy(xao_cert_expr_ok_p(Orig, Vmap, Shadow)) of
                    true ->
                        case al_truthy(xao_cert_expr_ok_p(Opt, Vmap, Shadow)) of
                            true ->
                                xao_cert_steps_ok_p(al_at(Pcert, 1), Vmap, Shadow, Bmap);
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> case ((Tag =:= 'let*') orelse (Tag =:= 'let')) of
                    true -> case (is_list(Orig) andalso Orig =/= []) of
                        true ->
                            case (is_list(Opt) andalso Opt =/= []) of
                                true ->
                                    case al_truthy(xao_list_len_eq(Orig, 3)) of
                                        true ->
                                            case al_truthy(xao_list_len_eq(Opt, 3)) of
                                                true ->
                                                    begin
                                                        {values, Ok, Vm2, Sh2} = xao_cert_bcerts_ok_p(al_at(Pcert, 1), Vmap, Shadow, (Tag =:= 'let*'), Vmap, Shadow, Bmap),
                                                        case al_truthy(Ok) of
                                                            true ->
                                                                xao_cert_pcert_ok_p(al_nth(2, Orig), al_nth(2, Opt), al_at(Pcert, 2), Vm2, Sh2, Bmap);
                                                            false -> nil
                                                        end
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> case (Tag =:= app) of
                        true -> case al_truthy(xao_cert_expr_ok_p(Orig, Vmap, Shadow)) of
                            true ->
                                case al_truthy(xao_cert_expr_ok_p(Opt, Vmap, Shadow)) of
                                    true ->
                                        case al_truthy(xao_cert_arg_pcerts_ok_p(al_at(Pcert, 2), al_at(Pcert, 3), al_at(Pcert, 4), Vmap, Shadow, Bmap)) of
                                            true ->
                                                xao_cert_steps_ok_p(al_at(Pcert, 5), Vmap, Shadow, Bmap);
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
    end.

%% Return true if an inferred Lean 4 semantic predicate guarantees trap-free totality.
xao_pred_is_total_p(Pk) ->
    ((Pk =:= tfix) orelse (Pk =:= tint) orelse (Pk =:= tlist) orelse (Pk =:= total)).

%% Return true if an inferred Lean 4 semantic predicate guarantees an integer result when ok.
xao_pred_is_int_p(Pk) ->
    ((Pk =:= tfix) orelse (Pk =:= tint) orelse (Pk =:= fix) orelse (Pk =:= int)).

%% Return true if an inferred Lean 4 semantic predicate guarantees a total integer result.
xao_pred_is_tint_p(Pk) ->
    ((Pk =:= tfix) orelse (Pk =:= tint)).

%% Return true if an inferred Lean 4 semantic predicate guarantees a 61-bit fixnum result when ok.
xao_pred_is_fix_p(Pk) ->
    ((Pk =:= tfix) orelse (Pk =:= fix)).

%% Return true if an inferred Lean 4 semantic predicate guarantees a list result when ok.
xao_pred_is_list_p(Pk) ->
    ((Pk =:= tlist) orelse (Pk =:= list)).

%% Join two branch predicates across an if-expression, preserving totality only when condition and both branches are total.
xao_pred_join(P1, P2, CTotal) ->
    case (al_truthy(CTotal) andalso (P1 =:= tfix) andalso (P2 =:= tfix)) of
        true -> tfix;
        false -> case (al_truthy(xao_pred_is_fix_p(P1)) andalso al_truthy(xao_pred_is_fix_p(P2))) of
            true -> fix;
            false -> case (al_truthy(CTotal) andalso
                al_truthy(xao_pred_is_tint_p(P1)) andalso
                al_truthy(xao_pred_is_tint_p(P2))) of
                true -> tint;
                false -> case (al_truthy(xao_pred_is_int_p(P1)) andalso al_truthy(xao_pred_is_int_p(P2))) of
                    true -> int;
                    false -> case (al_truthy(CTotal) andalso (P1 =:= tlist) andalso (P2 =:= tlist)) of
                        true -> tlist;
                        false -> case (al_truthy(xao_pred_is_list_p(P1)) andalso al_truthy(xao_pred_is_list_p(P2))) of
                            true -> list;
                            false -> case (al_truthy(CTotal) andalso
                                al_truthy(xao_pred_is_total_p(P1)) andalso
                                al_truthy(xao_pred_is_total_p(P2))) of
                                true -> total;
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Check that every argument expression infers a total Lean 4 semantic predicate.
xao_cert_all_total_p(Args, Pmap, Shadow) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(al_car(Args), Pmap, Shadow))) of
            true -> xao_cert_all_total_p(al_cdr(Args), Pmap, Shadow);
            false -> nil
        end
    end.

%% Infer the strongest AlienOptRules result predicate (tfix/fix/tint/int/tlist/list/total) for let-binding proof hygiene.
% -spec xao_cert_infer_pred(any(), xao_sym_any_map(), xao_shadow_set()) -> any().
xao_cert_infer_pred(Expr, Pmap, Shadow) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> case maps:is_key('__xa_nil_sym', Shadow) of
            true -> nil;
            false -> tlist
        end;
        false -> case (Expr =:= true) of
            true -> case maps:is_key(true, Shadow) of
                true -> nil;
                false -> total
            end;
            false -> case al_truthy(xao_int_lit_p(Expr)) of
                true -> case al_truthy(xao_fixnum_fits(Expr)) of
                    true -> tfix;
                    false -> tint
                end;
                false -> case is_atom(Expr) of
                    true -> al_map_get_or(Pmap, Expr, nil);
                    false -> case (not ((is_list(Expr) andalso Expr =/= []) andalso
                        al_truthy(xao_proper_list_p(Expr)) andalso
                        is_atom(al_car(Expr)))) of
                        true -> nil;
                        false -> Op = al_car(Expr),
                        Args = al_cdr(Expr),
                        case maps:is_key(Op, Shadow) of
                            true -> nil;
                            false -> case al_truthy(xao_fix_op_p(Op)) of
                                true -> case al_truthy(xao_list_len_eq(Args, 2)) of
                                    true ->
                                        case ((xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow) =:= tfix) andalso
                                            (xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow) =:= tfix)) of
                                            true -> tfix;
                                            false -> fix
                                        end;
                                    false -> nil
                                end;
                                false -> case ((Op =:= '+') orelse (Op =:= '-') orelse (Op =:= '*')) of
                                    true -> case al_truthy(xao_list_len_eq(Args, 2)) of
                                        true ->
                                            case (al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow))) andalso
                                                al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow)))) of
                                                true -> tint;
                                                false -> int
                                            end;
                                        false -> nil
                                    end;
                                    false -> case (Op =:= list) of
                                        true -> case al_truthy(xao_cert_all_total_p(Args, Pmap, Shadow)) of
                                            true -> tlist;
                                            false -> list
                                        end;
                                        false -> case ((Op =:= cons) andalso al_truthy(xao_list_len_eq(Args, 2))) of
                                            true -> Pa = xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow),
                                            Pd = xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow),
                                            case (al_truthy(xao_pred_is_total_p(Pa)) andalso (Pd =:= tlist)) of
                                                true -> tlist;
                                                false -> case al_truthy(xao_pred_is_list_p(Pd)) of
                                                    true -> list;
                                                    false -> case (al_truthy(xao_pred_is_total_p(Pa)) andalso al_truthy(xao_pred_is_total_p(Pd))) of
                                                        true -> total;
                                                        false -> nil
                                                    end
                                                end
                                            end;
                                            false -> case ((Op =:= reverse) andalso al_truthy(xao_list_len_eq(Args, 1))) of
                                                true -> case al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow))) of
                                                    true -> tlist;
                                                    false -> list
                                                end;
                                                false -> case ((Op =:= append) andalso al_truthy(xao_list_len_eq(Args, 2))) of
                                                    true -> Pa_1 = xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow),
                                                    Pb = xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow),
                                                    case (al_truthy(xao_pred_is_total_p(Pa_1)) andalso (Pb =:= tlist)) of
                                                        true -> tlist;
                                                        false -> case al_truthy(xao_pred_is_list_p(Pb)) of
                                                            true -> list;
                                                            false -> case (al_truthy(xao_pred_is_total_p(Pa_1)) andalso al_truthy(xao_pred_is_total_p(Pb))) of
                                                                true -> total;
                                                                false -> nil
                                                            end
                                                        end
                                                    end;
                                                    false -> case ((Op =:= 'if') andalso al_truthy(xao_list_len_eq(Args, 3))) of
                                                        true -> xao_pred_join(
                                                            xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow),
                                                            xao_cert_infer_pred(al_nth(2, Args), Pmap, Shadow),
                                                            xao_pred_is_total_p(xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow))
                                                        );
                                                        false -> case (((Op =:= 'not') orelse (Op =:= null) orelse (Op =:= pairp) orelse (Op =:= numberp)) andalso
                                                            al_truthy(xao_list_len_eq(Args, 1))) of
                                                            true -> case al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow))) of
                                                                true -> total;
                                                                false -> nil
                                                            end;
                                                            false -> case (((Op =:= 'and') orelse (Op =:= 'or') orelse (Op =:= equal)) andalso
                                                                al_truthy(xao_list_len_eq(Args, 2))) of
                                                                true -> case (al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow))) andalso
                                                                    al_truthy(xao_pred_is_total_p(xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow)))) of
                                                                    true -> total;
                                                                    false -> nil
                                                                end;
                                                                false -> case (al_truthy(xao_total_cmp_fix_op_p(Op)) andalso al_truthy(xao_list_len_eq(Args, 2))) of
                                                                    true -> case ((xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow) =:= tfix) andalso
                                                                        (xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow) =:= tfix)) of
                                                                        true -> total;
                                                                        false -> nil
                                                                    end;
                                                                    false -> case (al_truthy(xao_total_cmp_int_op_p(Op)) andalso al_truthy(xao_list_len_eq(Args, 2))) of
                                                                        true -> case (al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(al_nth(0, Args), Pmap, Shadow))) andalso
                                                                            al_truthy(xao_pred_is_tint_p(xao_cert_infer_pred(al_nth(1, Args), Pmap, Shadow)))) of
                                                                            true -> total;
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
                        end
                    end
                end
            end
        end
    end.

%% Map an internal semantic predicate tag to its Lean 4 predicate name in AlienOptRules.
xao_cert_pred_lean_name(Pk) ->
    case Pk of
        tfix -> "isTotalFixRes";
        fix -> "isFixRes";
        tint -> "isTotalIntRes";
        int -> "isIntRes";
        tlist -> "isTotalListRes";
        list -> "isListRes";
        total -> "isTotalRes";
        _ -> nil
    end.

%% Emit Lean 4 AlienOptRules evaluation terms for a list of call arguments.
% -spec xao_emit_cert_args(list(any()), xao_sym_str_map(), integer(), xao_str_list()) -> {values, xao_str_list(), integer()}.
xao_emit_cert_args(Args, Vmap, Ctr, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, lists:reverse(Acc), Ctr};
        false ->
            {values, S, C1} = xao_emit_cert_expr(al_car(Args), Vmap, Ctr),
            xao_emit_cert_args(al_cdr(Args), Vmap, C1, al_cons(S, Acc))
    end.

%% Emit nested evalCons / (.ok .nil) Lean 4 terms for a (list ...) expression.
% -spec xao_emit_cert_list_elems(list(any()), xao_sym_str_map(), integer()) -> {values, string(), integer()}.
xao_emit_cert_list_elems(Elems, Vmap, Ctr) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> {values, "(.ok .nil)", Ctr};
        false ->
            {values, Sh, C1} = xao_emit_cert_expr(al_car(Elems), Vmap, Ctr),
            {values, St, C2} = xao_emit_cert_list_elems(al_cdr(Elems), Vmap, C1),
            {values, ("(evalCons " ++ Sh ++ " " ++ St ++ ")"), C2}
    end.

%% Emit nested evalLet Lean 4 terms for sequential let* bindings with fresh _lv_ binders.
% -spec xao_emit_cert_letstar(list(any()), any(), xao_sym_str_map(), integer()) -> {values, string(), integer()}.
xao_emit_cert_letstar(Binds, Body, Vmap, Ctr) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> xao_emit_cert_expr(Body, Vmap, Ctr);
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            Lid = ("_lv_" ++ al_str(Ctr)),
            {values, Rs, C1} = xao_emit_cert_expr(al_car(al_cdr(B)), Vmap, al_wrap((Ctr + 1))),
            {values, Bs, C2} = xao_emit_cert_letstar(al_cdr(Binds), Body, al_put(Vmap, Vs, ("(.ok " ++ Lid ++ ")")), C1),
            {values, ("(evalLet " ++ Rs ++ " (fun " ++ Lid ++ " => " ++ Bs ++ "))"), C2}
    end.

%% Emit nested evalLet Lean 4 terms for parallel let bindings evaluating all RHSes in the outer env.
% -spec xao_emit_cert_let(list(any()), any(), xao_sym_str_map(), xao_sym_str_map(), integer()) -> {values, string(), integer()}.
xao_emit_cert_let(Binds, Body, EvalVmap, BodyVmap, Ctr) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> xao_emit_cert_expr(Body, BodyVmap, Ctr);
        false ->
            B = al_car(Binds),
            Vs = xao_bind_var_sym(B),
            Lid = ("_lv_" ++ al_str(Ctr)),
            {values, Rs, C1} = xao_emit_cert_expr(al_car(al_cdr(B)), EvalVmap, al_wrap((Ctr + 1))),
            {values, Bs, C2} = xao_emit_cert_let(al_cdr(Binds), Body, EvalVmap, al_put(BodyVmap, Vs, ("(.ok " ++ Lid ++ ")")), C1),
            {values, ("(evalLet " ++ Rs ++ " (fun " ++ Lid ++ " => " ++ Bs ++ "))"), C2}
    end.

%% Translate a certificateable Alien expression into its AlienOptRules Lean 4 evaluation term.
% -spec xao_emit_cert_expr(any(), xao_sym_str_map(), integer()) -> {values, string(), integer()}.
xao_emit_cert_expr(Expr, Vmap, Ctr) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> {values, "(.ok .nil)", Ctr};
        false -> case (Expr =:= true) of
            true -> {values, "(.ok .tVal)", Ctr};
            false -> case al_truthy(xao_int_lit_p(Expr)) of
                true -> case al_truthy(xao_fixnum_fits(Expr)) of
                    true -> {values, ("(.ok (ofFix " ++ xao_lean_int(Expr) ++ "))"), Ctr};
                    false -> {values, ("(.ok (ofInt " ++ xao_lean_int(Expr) ++ "))"), Ctr}
                end;
                false -> case is_atom(Expr) of
                    true -> {values, maps:get(Expr, Vmap, nil), Ctr};
                    false -> case (is_list(Expr) andalso Expr =/= []) of
                        true -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case (Hd =:= 'let*') of
                            true -> xao_emit_cert_letstar(al_car(Args), al_car(al_cdr(Args)), Vmap, Ctr);
                            false -> case (Hd =:= 'let') of
                                true -> xao_emit_cert_let(al_car(Args), al_car(al_cdr(Args)), Vmap, Vmap, Ctr);
                                false -> case (Hd =:= list) of
                                    true -> xao_emit_cert_list_elems(Args, Vmap, Ctr);
                                    false -> Info = xao_cert_op_info(Hd),
                                    {values, Astrs, C1} = xao_emit_cert_args(Args, Vmap, Ctr, nil),
                                    {values, ("(" ++ al_cdr(Info) ++ " " ++ xao_join(Astrs, " ") ++ ")"), C1}
                                end
                            end
                        end;
                        false -> {values, "(.ok .nil)", Ctr}
                    end
                end
            end
        end
    end.

%% Emit the Lean 4 tactic proving one root rewrite step (decide for const-fold, or apply law_*_sound).
% -spec xao_emit_cert_root_step(atom(), atom(), xao_law_map()) -> string().
xao_emit_cert_root_step(Srule, Sdir, LawMap) ->
    case (Srule =:= 'const-fold') of
        true -> "decide";
        false ->
            Law = maps:get(Srule, LawMap, nil),
            Thm = ("law_" ++ xao_lean_law_ident(Srule) ++ "_sound"),
            Reqs = case (Sdir =:= bwd) of
                true -> xao_law_bwd_reqs(Law);
                false -> xao_law_fwd_reqs(Law)
            end,
            Pfx = case (Sdir =:= bwd) of
                true -> "symm; apply ";
                false -> "apply "
            end,
            case (Reqs =:= nil orelse Reqs =:= []) of
                true -> (Pfx ++ Thm);
                false -> (Pfx ++ Thm ++ " <;> opt_guard")
            end
    end.

%% Return the 0-based index of the first differing element between two lists, or -1 if identical.
% -spec xao_find_diff_idx_loop(list(A), list(A), integer()) -> integer().
xao_find_diff_idx_loop(Xs, Ys, Idx) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
        true -> -1;
        false -> case (al_car(Xs) =:= al_car(Ys)) of
            true -> xao_find_diff_idx_loop(al_cdr(Xs), al_cdr(Ys), al_wrap((Idx + 1)));
            false -> Idx
        end
    end.

%% Emit Lean 4 call arguments with a single argument slot replaced by a congruence hole variable.
xao_emit_cert_args_with_hole(Args, Idx, Cur, HoleStr, Vmap, Ctr, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, lists:reverse(Acc), Ctr};
        false -> case (Cur =:= Idx) of
            true -> xao_emit_cert_args_with_hole(
                al_cdr(Args),
                Idx,
                al_wrap((Cur + 1)),
                HoleStr,
                Vmap,
                Ctr,
                al_cons(HoleStr, Acc)
            );
            false -> {values, S, C1} = xao_emit_cert_expr(al_car(Args), Vmap, Ctr),
            xao_emit_cert_args_with_hole(
                al_cdr(Args),
                Idx,
                al_wrap((Cur + 1)),
                HoleStr,
                Vmap,
                C1,
                al_cons(S, Acc)
            )
        end
    end.

%% Emit nested evalCons Lean 4 terms with one list element replaced by a congruence hole variable.
xao_emit_cert_list_with_hole(Args, Idx, Cur, HoleStr, Vmap, Ctr) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, "(.ok .nil)", Ctr};
        false -> case (Cur =:= Idx) of
            true -> {values, St, C1} = xao_emit_cert_list_with_hole(al_cdr(Args), Idx, al_wrap((Cur + 1)), HoleStr, Vmap, Ctr),
            {values, ("(evalCons " ++ HoleStr ++ " " ++ St ++ ")"), C1};
            false -> {values, Sh, C1_1} = xao_emit_cert_expr(al_car(Args), Vmap, Ctr),
            {values, St_1, C2} = xao_emit_cert_list_with_hole(al_cdr(Args), Idx, al_wrap((Cur + 1)), HoleStr, Vmap, C1_1),
            {values, ("(evalCons " ++ Sh ++ " " ++ St_1 ++ ")"), C2}
        end
    end.

%% Emit the single-hole Lean 4 context lambda body for congrArg congruence lifting.
xao_emit_cert_ctx_hole(Op, Args, Idx, Vmap, Ctr) ->
    case (Op =:= list) of
        true -> xao_emit_cert_list_with_hole(Args, Idx, 0, "_xa_hole", Vmap, Ctr);
        false ->
            Info = xao_cert_op_info(Op),
            {values, Astrs, C1} = xao_emit_cert_args_with_hole(Args, Idx, 0, "_xa_hole", Vmap, Ctr, nil),
            {values, ("(" ++ al_cdr(Info) ++ " " ++ xao_join(Astrs, " ") ++ ")"), C1}
    end.

%% Emit a Lean 4 tactic proof for one equational rewrite step, wrapping nested edits in congrArg.
xao_emit_cert_one_step(Sfrom, Sto, Srule, Sdir, Vmap, Shadow, IntVars, LawMap, Ctr) ->
    case (Sfrom =:= Sto) of
        true -> {values, "rfl", Ctr};
        false -> case al_truthy(xao_verify_root_step_k(Sfrom, Sto, Srule, Sdir, LawMap, nil, Shadow, IntVars, untyped)) of
            true -> {values, xao_emit_cert_root_step(Srule, Sdir, LawMap), Ctr};
            false -> case (not ((is_list(Sfrom) andalso Sfrom =/= []) andalso (is_list(Sto) andalso Sto =/= []))) of
                true -> {values, "rfl", Ctr};
                false -> Op = al_car(Sfrom),
                A1 = al_cdr(Sfrom),
                A2 = al_cdr(Sto),
                Didx = xao_find_diff_idx_loop(A1, A2, 0),
                case (Didx < 0) of
                    true -> {values, "rfl", Ctr};
                    false ->
                        {values, CtxS, C1} = xao_emit_cert_ctx_hole(Op, A1, Didx, Vmap, Ctr),
                        {values, SubT, C2} = xao_emit_cert_one_step(
                            al_nth(Didx, A1),
                            al_nth(Didx, A2),
                            Srule,
                            Sdir,
                            Vmap,
                            Shadow,
                            IntVars,
                            LawMap,
                            C1
                        ),
                        {values, ("exact congrArg (fun _xa_hole => " ++ CtxS ++ ") (by " ++ SubT ++ ")"), C2}
                end
            end
        end
    end.

%% Accumulate Eq.trans prefixes in order, sharing one closing parenthesis per preceding step.
% -spec xao_emit_cert_step_chain_loop(any(), any(), any(), any(), any(), any(), xao_str_list(), xao_str_list()) -> any().
xao_emit_cert_step_chain_loop(Steps, Vmap, Shadow, IntVars, LawMap, Ctr, Prefix, Suffix) ->
    St = al_car(Steps),
    From = al_car(St),
    To = al_car(al_cdr(St)),
    Rule = al_car(al_cdr(al_cdr(St))),
    Dir = al_car(al_cdr(al_cdr(al_cdr(St)))),
    case al_null(al_cdr(Steps)) of
        true ->
            {values, Last, C1} = xao_emit_cert_one_step(From, To, Rule, Dir, Vmap, Shadow, IntVars, LawMap, Ctr),
            {values, case (Prefix =:= nil orelse Prefix =:= []) of
    true -> Last;
    false -> bytes_concat(xao_rev_append(Prefix, al_cons(Last, Suffix)))
end, C1};
        false ->
            {values, MidS, C1_1} = xao_emit_cert_expr(To, Vmap, Ctr),
            {values, Proof, C2} = xao_emit_cert_one_step(From, To, Rule, Dir, Vmap, Shadow, IntVars, LawMap, C1_1),
            xao_emit_cert_step_chain_loop(
                al_cdr(Steps),
                Vmap,
                Shadow,
                IntVars,
                LawMap,
                C2,
                [") (by " | [Proof | [") (by " | [MidS | al_cons("exact Eq.trans (b := ", Prefix)]]]],
                al_cons(")", Suffix)
            )
    end.

%% Chain Lean rewrite steps in one pass without repeatedly copying the remaining proof string.
xao_emit_cert_step_chain(Steps, Vmap, Shadow, IntVars, LawMap, Ctr) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> {values, "rfl", Ctr};
        false -> xao_emit_cert_step_chain_loop(Steps, Vmap, Shadow, IntVars, LawMap, Ctr, nil, nil)
    end.

%% Replace the nth element of a list (used to step arguments one by one during app congruence proof emission).
% -spec xao_replace_nth_loop(list(A), integer(), A, integer(), list(A)) -> list(A).
xao_replace_nth_loop(Xs, Idx, Val, Cur, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xao_replace_nth_loop(
                al_cdr(Xs),
                Idx,
                Val,
                al_wrap((Cur + 1)),
                al_cons(case (Cur =:= Idx) of
                    true -> Val;
                    false -> al_car(Xs)
                end, Acc)
            )
    end.

%% Emit sequential congrArg + Eq.trans proofs for optimized call arguments followed by outer e-graph steps.
xao_emit_cert_app_args(Op, CurArgs, ArgOpts, ArgPcs, Idx, Vmap, Pmap, Shadow, IntVars, LawMap, OuterSteps, Ctr) ->
    case (ArgPcs =:= nil orelse ArgPcs =:= []) of
        true ->
            case (OuterSteps =:= nil orelse OuterSteps =:= []) of
                true -> {values, "rfl", Ctr};
                false -> xao_emit_cert_step_chain(OuterSteps, Vmap, Shadow, IntVars, LawMap, Ctr)
            end;
        false ->
            AOld = al_nth(Idx, CurArgs),
            ANew = al_car(ArgOpts),
            Apc = al_car(ArgPcs),
            case (AOld =:= ANew) of
                true ->
                    xao_emit_cert_app_args(
                        Op,
                        CurArgs,
                        al_cdr(ArgOpts),
                        al_cdr(ArgPcs),
                        al_wrap((Idx + 1)),
                        Vmap,
                        Pmap,
                        Shadow,
                        IntVars,
                        LawMap,
                        OuterSteps,
                        Ctr
                    );
                false ->
                    NextArgs = xao_replace_nth_loop(CurArgs, Idx, ANew, 0, nil),
                    {values, CtxS, C1} = xao_emit_cert_ctx_hole(Op, CurArgs, Idx, Vmap, Ctr),
                    {values, SubT, C2} = xao_emit_cert_proof(AOld, ANew, Apc, Vmap, Pmap, Shadow, IntVars, LawMap, C1),
                    StepT = ("exact congrArg (fun _xa_hole => " ++ CtxS ++ ") (by " ++ SubT ++ ")"),
                    {values, RestT, C3} = xao_emit_cert_app_args(
                        Op,
                        NextArgs,
                        al_cdr(ArgOpts),
                        al_cdr(ArgPcs),
                        al_wrap((Idx + 1)),
                        Vmap,
                        Pmap,
                        Shadow,
                        IntVars,
                        LawMap,
                        OuterSteps,
                        C2
                    ),
                    case (RestT =:= "rfl") of
                        true -> {values, StepT, C3};
                        false ->
                            {values, MidS, C4} = xao_emit_cert_expr(al_cons(Op, NextArgs), Vmap, C3),
                            {values, ("exact Eq.trans (b := " ++ MidS ++ ") (by " ++ StepT ++ ") (by " ++ RestT ++ ")"), C4}
                    end
            end
    end.

%% Unconditional AlienOptRules closure lemma for a partial fix (fx ops) or int (generic + - *) predicate, or nil.
xao_cert_closure_lemma(Pk, Op) ->
    case (Pk =:= fix) of
        true -> case Op of
            'fx+' -> "isFixRes_evalFxAdd";
            'fx-' -> "isFixRes_evalFxSub";
            'fx*' -> "isFixRes_evalFxMul";
            fxand -> "isFixRes_evalFxAnd";
            fxor -> "isFixRes_evalFxOr";
            fxxor -> "isFixRes_evalFxXor";
            fxshl -> "isFixRes_evalFxShl";
            fxshr -> "isFixRes_evalFxShr";
            _ -> nil
        end;
        false -> case (Pk =:= int) of
            true -> case Op of
                '+' -> "isIntRes_evalAdd";
                '-' -> "isIntRes_evalSub";
                '*' -> "isIntRes_evalMul";
                _ -> nil
            end;
            false -> nil
        end
    end.

%% Tactic proving a let binding's predicate on its optimized RHS: a partial fix/int predicate of a binary fx or generic
%% op uses its unconditional closure lemma directly (opt_guard's depth-first search can time out there).
% -spec xao_cert_let_guard_tactic(any(), any(), any()) -> string().
xao_cert_let_guard_tactic(Pk, Rn, Shadow) ->
    Lem = case ((is_list(Rn) andalso Rn =/= []) andalso
        is_atom(al_car(Rn)) andalso
        al_truthy(xao_list_len_eq(Rn, 3)) andalso
        (not maps:is_key(al_car(Rn), Shadow))) of
        true -> xao_cert_closure_lemma(Pk, al_car(Rn));
        false -> nil
    end,
    case (Lem =:= nil orelse Lem =:= []) of
        true -> "opt_guard";
        false -> ("exact " ++ Lem ++ " _ _")
    end.

%% Promote a binding RHS predicate to its total counterpart inside evalLet_congr_pred once evaluation succeeds.
xao_cert_promote_let_pred(Pk) ->
    case Pk of
        tfix -> tfix;
        fix -> tfix;
        tint -> tint;
        int -> tint;
        tlist -> tlist;
        list -> tlist;
        _ -> total
    end.

%% Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a sequential let* expression.
xao_emit_cert_letstar_proof(Bcerts, OrigBody, OptBody, BodyPc, Vmap, Pmap, Shadow, IntVars, LawMap, Ctr) ->
    case (Bcerts =:= nil orelse Bcerts =:= []) of
        true -> xao_emit_cert_proof(OrigBody, OptBody, BodyPc, Vmap, Pmap, Shadow, IntVars, LawMap, Ctr);
        false ->
            Bc = al_car(Bcerts),
            Vs = al_at(Bc, 0),
            Ro = al_at(Bc, 1),
            Rn = al_at(Bc, 2),
            Rp = al_at(Bc, 3),
            Lid = ("_lv_" ++ al_str(Ctr)),
            Hid = ("_hlv_" ++ al_str(Ctr)),
            {values, RhsT, C1} = xao_emit_cert_proof(Ro, Rn, Rp, Vmap, Pmap, Shadow, IntVars, LawMap, al_wrap((Ctr + 1))),
            Pk = xao_cert_infer_pred(Rn, Pmap, Shadow),
            Pname = xao_cert_pred_lean_name(Pk),
            Vm1 = al_put(Vmap, Vs, ("(.ok " ++ Lid ++ ")")),
            Pm1 = al_put(Pmap, Vs, xao_cert_promote_let_pred(Pk)),
            Sh1 = al_put(Shadow, Vs, true),
            Iv1 = xao_bind_update_intvars([Vs, Rn], Shadow, IntVars),
            {values, RestT, C2} = xao_emit_cert_letstar_proof(
                al_cdr(Bcerts),
                OrigBody,
                OptBody,
                BodyPc,
                Vm1,
                Pm1,
                Sh1,
                Iv1,
                LawMap,
                C1
            ),
            case (not (Pname =:= nil orelse Pname =:= [])) of
                true -> {values, ("exact evalLet_congr_pred (P := " ++ Pname ++ ") (by " ++ RhsT ++ ") (by " ++ xao_cert_let_guard_tactic(Pk, Rn, Shadow) ++ ") (fun " ++ Lid ++ " " ++ Hid ++ " => by " ++ RestT ++ ")"), C2};
                false -> {values, ("exact evalLet_congr (by " ++ RhsT ++ ") (fun " ++ Lid ++ " => by " ++ RestT ++ ")"), C2}
            end
    end.

%% Emit nested evalLet_congr / evalLet_congr_pred Lean 4 proofs for a parallel let expression.
xao_emit_cert_let_proof(Bcerts, OrigBody, OptBody, BodyPc, EvalVm, EvalPm, EvalSh, EvalIv, BodyVm, BodyPm, BodySh, BodyIv, LawMap, Ctr) ->
    case (Bcerts =:= nil orelse Bcerts =:= []) of
        true -> xao_emit_cert_proof(OrigBody, OptBody, BodyPc, BodyVm, BodyPm, BodySh, BodyIv, LawMap, Ctr);
        false ->
            Bc = al_car(Bcerts),
            Vs = al_at(Bc, 0),
            Ro = al_at(Bc, 1),
            Rn = al_at(Bc, 2),
            Rp = al_at(Bc, 3),
            Lid = ("_lv_" ++ al_str(Ctr)),
            Hid = ("_hlv_" ++ al_str(Ctr)),
            {values, RhsT, C1} = xao_emit_cert_proof(Ro, Rn, Rp, EvalVm, EvalPm, EvalSh, EvalIv, LawMap, al_wrap((Ctr + 1))),
            Pk = xao_cert_infer_pred(Rn, EvalPm, EvalSh),
            Pname = xao_cert_pred_lean_name(Pk),
            Bvm1 = al_put(BodyVm, Vs, ("(.ok " ++ Lid ++ ")")),
            Bpm1 = al_put(BodyPm, Vs, xao_cert_promote_let_pred(Pk)),
            Bsh1 = al_put(BodySh, Vs, true),
            Biv1 = xao_bind_update_intvars_into([Vs, Rn], EvalSh, EvalIv, BodyIv),
            {values, RestT, C2} = xao_emit_cert_let_proof(
                al_cdr(Bcerts),
                OrigBody,
                OptBody,
                BodyPc,
                EvalVm,
                EvalPm,
                EvalSh,
                EvalIv,
                Bvm1,
                Bpm1,
                Bsh1,
                Biv1,
                LawMap,
                C1
            ),
            case (not (Pname =:= nil orelse Pname =:= [])) of
                true -> {values, ("exact evalLet_congr_pred (P := " ++ Pname ++ ") (by " ++ RhsT ++ ") (by " ++ xao_cert_let_guard_tactic(Pk, Rn, EvalSh) ++ ") (fun " ++ Lid ++ " " ++ Hid ++ " => by " ++ RestT ++ ")"), C2};
                false -> {values, ("exact evalLet_congr (by " ++ RhsT ++ ") (fun " ++ Lid ++ " => by " ++ RestT ++ ")"), C2}
            end
    end.

%% Dispatch Lean 4 tactic proof generation over structured proof certificates (steps, let*, let, app).
xao_emit_cert_proof(Orig, Opt, Pcert, Vmap, Pmap, Shadow, IntVars, LawMap, Ctr) ->
    case ((Orig =:= Opt) orelse (Pcert =:= nil orelse Pcert =:= [])) of
        true -> {values, "rfl", Ctr};
        false ->
            Tag = al_at(Pcert, 0),
            case (Tag =:= steps) of
                true -> xao_emit_cert_step_chain(al_at(Pcert, 1), Vmap, Shadow, IntVars, LawMap, Ctr);
                false -> case (Tag =:= 'let*') of
                    true -> xao_emit_cert_letstar_proof(
                        al_at(Pcert, 1),
                        al_nth(2, Orig),
                        al_nth(2, Opt),
                        al_at(Pcert, 2),
                        Vmap,
                        Pmap,
                        Shadow,
                        IntVars,
                        LawMap,
                        Ctr
                    );
                    false -> case (Tag =:= 'let') of
                        true -> xao_emit_cert_let_proof(
                            al_at(Pcert, 1),
                            al_nth(2, Orig),
                            al_nth(2, Opt),
                            al_at(Pcert, 2),
                            Vmap,
                            Pmap,
                            Shadow,
                            IntVars,
                            Vmap,
                            Pmap,
                            Shadow,
                            IntVars,
                            LawMap,
                            Ctr
                        );
                        false -> case (Tag =:= app) of
                            true -> xao_emit_cert_app_args(
                                al_at(Pcert, 1),
                                al_at(Pcert, 2),
                                al_at(Pcert, 3),
                                al_at(Pcert, 4),
                                0,
                                Vmap,
                                Pmap,
                                Shadow,
                                IntVars,
                                LawMap,
                                al_at(Pcert, 5),
                                Ctr
                            );
                            false -> {values, "rfl", Ctr}
                        end
                    end
                end
            end
    end.

%% Build Lean 4 theorem parameter binders, value mappings, and initial semantic predicates for a defun.
% -spec xao_build_param_cert_envs(list(any()), boolean(), xao_str_set(), xao_str_list(), xao_sym_str_map(), xao_sym_any_map()) -> {values, boolean(), xao_str_list(), xao_sym_str_map(), xao_sym_any_map()}.
xao_build_param_cert_envs(Params, AllowBig, SeenLids, Binders, Vmap, Pmap) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> {values, true, lists:reverse(Binders), Vmap, Pmap};
        false ->
            P = al_car(Params),
            Ps = xao_param_sym(P),
            Pt = xao_param_type(P),
            case ((Ps =:= nil orelse Ps =:= []) orelse (Ps =:= '__xa_nil_sym')) of
                true -> {values, nil, nil, Vmap, Pmap};
                false ->
                    Lid = ("p_" ++ xao_lean_ident(Ps)),
                    case (maps:is_key(Lid, SeenLids) orelse maps:is_key(Ps, Vmap)) of
                        true -> {values, nil, nil, Vmap, Pmap};
                        false ->
                            IsInt = xao_int_type_p(Pt),
                            Bstr = case (al_truthy(IsInt) andalso (AllowBig =:= nil orelse AllowBig =:= [])) of
                                true -> ("(" ++ Lid ++ " : BitVec 61)");
                                false -> case al_truthy(IsInt) of
                                    true -> ("(" ++ Lid ++ " : Int)");
                                    false -> ("(" ++ Lid ++ " : OptVal)")
                                end
                            end,
                            Vexpr = case (al_truthy(IsInt) andalso (AllowBig =:= nil orelse AllowBig =:= [])) of
                                true -> ("(.ok (.fix " ++ Lid ++ "))");
                                false -> case al_truthy(IsInt) of
                                    true -> ("(.ok (ofInt " ++ Lid ++ "))");
                                    false -> ("(.ok " ++ Lid ++ ")")
                                end
                            end,
                            Pk = case (al_truthy(IsInt) andalso (AllowBig =:= nil orelse AllowBig =:= [])) of
                                true -> tfix;
                                false -> case al_truthy(IsInt) of
                                    true -> tint;
                                    false -> total
                                end
                            end,
                            xao_build_param_cert_envs(
                                al_cdr(Params),
                                AllowBig,
                                al_put(SeenLids, Lid, true),
                                al_cons(Bstr, Binders),
                                al_put(Vmap, Ps, Vexpr),
                                al_put(Pmap, Ps, Pk)
                            )
                    end
            end
    end.

%% Disambiguate colliding Lean 4 theorem names by appending a numeric suffix.
% -spec xao_pick_unique_thm_name_loop(string(), integer(), xao_str_set()) -> string().
xao_pick_unique_thm_name_loop(Base, Idx, Seen) ->
    Cand = case (Idx =:= 0) of
        true -> Base;
        false -> (Base ++ "_" ++ al_str(Idx))
    end,
    case maps:is_key(Cand, Seen) of
        true -> xao_pick_unique_thm_name_loop(Base, al_wrap((Idx + 1)), Seen);
        false -> Cand
    end.

%% Emit one Lean 4 equivalence theorem and `#print axioms` check inside a scratch arena so temporary string/proof allocations stay bounded.
% -spec xao_emit_defun_cert_body(string(), string(), any(), any(), any(), xao_sym_str_map(), xao_sym_any_map(), xao_shadow_set(), xao_sym_any_map(), xao_law_map()) -> string().
xao_emit_defun_cert_body(Tname, Bstr, EOrig, EOpt, Pc, Vmap, Pmap, Psh, Piv, LawMap) ->
    % with-arena
    {values, SOrig, _C1} = xao_emit_cert_expr(EOrig, Vmap, 0),
    {values, SOpt, _C2} = xao_emit_cert_expr(EOpt, Vmap, 0),
    {values, SProof, _C3} = xao_emit_cert_proof(EOrig, EOpt, Pc, Vmap, Pmap, Psh, Piv, LawMap, 0),
    ("theorem " ++ Tname ++ Bstr ++ " :\n" ++ "    " ++ SOrig ++ " =\n" ++ "    " ++ SOpt ++ " := by\n" ++ "  " ++ SProof ++ "\n" ++ "#print axioms " ++ Tname ++ "\n\n").

%% Emit one complete Lean 4 soundness theorem and #print axioms check for a rewritten defun.
% -spec xao_emit_defun_cert(list(), xao_law_map(), xao_sym_set(), xao_str_set()) -> {values, string(), xao_str_set()}.
xao_emit_defun_cert(Rec, LawMap, Bmap, SeenThms) ->
    Fname = al_at(Rec, 0),
    Params = al_at(Rec, 1),
    AllowBig = al_at(Rec, 2),
    OrigBody = al_at(Rec, 3),
    OptBody = al_at(Rec, 4),
    BodyCerts = al_at(Rec, 5),
    Chg = al_at(Rec, 6),
    Ok = al_at(Rec, 7),
    Psh = al_at(Rec, 8),
    Piv = al_at(Rec, 9),
    case ((Chg =:= nil orelse Chg =:= []) orelse
        (Ok =:= nil orelse Ok =:= []) orelse
        (not al_truthy(xao_list_len_eq_fast(OrigBody, 1))) orelse
        (not al_truthy(xao_list_len_eq_fast(OptBody, 1))) orelse
        (not al_truthy(xao_list_len_eq_fast(BodyCerts, 1)))) of
        true -> {values, "", SeenThms};
        false ->
            {values, Pok, Binders, Vmap, Pmap} = xao_build_param_cert_envs(Params, AllowBig, #{}, nil, #{}, #{}),
            case (Pok =:= nil orelse Pok =:= []) of
                true -> {values, "", SeenThms};
                false ->
                    EOrig = al_car(OrigBody),
                    EOpt = al_car(OptBody),
                    Pc = al_car(BodyCerts),
                    case ((EOrig =:= EOpt) orelse (not al_truthy(xao_cert_pcert_ok_p(EOrig, EOpt, Pc, Vmap, Psh, Bmap)))) of
                        true -> {values, "", SeenThms};
                        false ->
                            BaseThm = ("opt_" ++ xao_lean_ident(Fname) ++ "_sound"),
                            Tname = xao_pick_unique_thm_name_loop(BaseThm, 0, SeenThms),
                            Bstr = case (Binders =:= nil orelse Binders =:= []) of
                                true -> "";
                                false -> (" " ++ xao_join(Binders, " "))
                            end,
                            {values, xao_emit_defun_cert_body(Tname, Bstr, EOrig, EOpt, Pc, Vmap, Pmap, Psh, Piv, LawMap), al_put(SeenThms, Tname, true)}
                    end
            end
    end.

%% Emit Lean 4 soundness theorems for all certified defun records in a program.
% -spec xao_emit_defun_certs_loop(list(list()), xao_law_map(), xao_sym_set(), xao_str_set(), xao_str_list()) -> string().
xao_emit_defun_certs_loop(Crecs, LawMap, Bmap, SeenThms, Acc) ->
    case (Crecs =:= nil orelse Crecs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            {values, Txt, Seen2} = xao_emit_defun_cert(al_car(Crecs), LawMap, Bmap, SeenThms),
            xao_emit_defun_certs_loop(
                al_cdr(Crecs),
                LawMap,
                Bmap,
                Seen2,
                case (al_len(Txt) =:= 0) of
                    true -> Acc;
                    false -> al_cons(Txt, Acc)
                end
            )
    end.

%% Format a list of strings as a Lean 4 list literal for the usedLaws / usedSteps manifest.
% -spec xao_lean_str_list(xao_str_list(), xao_str_list()) -> string().
xao_lean_str_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ("[" ++ xao_join(lists:reverse(Acc), ", ") ++ "]");
        false -> xao_lean_str_list(al_cdr(Xs), al_cons(xao_lean_str(al_car(Xs)), Acc))
    end.

%% Assemble the full AlienOptCert Lean 4 certificate file with manifest decide-theorems and per-defun proofs.
xao_emit_lean_proof_text_core(Crecs, Laws) ->
    LawMap = xao_build_law_map(Laws),
    Bmap = xao_builtin_law_names_map(),
    {values, UsedLaws, UsedSteps} = xao_collect_crecs_rules(Crecs, nil, nil),
    InitSeen = al_put(al_put(#{}, "opt_cert_laws_certified", true), "opt_cert_steps_certified", true),
    ThmsTxt = xao_emit_defun_certs_loop(Crecs, LawMap, Bmap, InitSeen, nil),
    bytes_concat(
        [
            "-- Mechanically generated proof-carrying optimization certificate by alien-opt\n",
            "-- Kernel-checked in Lean 4 against AlienOptRules (complete proof, Init only).\n",
            "import alien_opt_rules\n",
            "open AlienOptRules\n\n",
            "namespace AlienOptCert\n\n",
            "def usedLaws : List String :=\n",
            "  ",
            xao_lean_str_list(UsedLaws, nil),
            "\n\n",
            "def usedSteps : List String :=\n",
            "  ",
            xao_lean_str_list(UsedSteps, nil),
            "\n\n",
            "theorem opt_cert_laws_certified : allLawsCertified usedLaws = true := by\n",
            "  decide\n",
            "#print axioms opt_cert_laws_certified\n\n",
            "theorem opt_cert_steps_certified : allStepsCertified usedSteps = true := by\n",
            "  decide\n",
            "#print axioms opt_cert_steps_certified\n\n",
            ThmsTxt,
            "end AlienOptCert\n"
        ]
    ).

%% Generate the complete Lean 4 optimization certificate inside a temporary allocation arena.
xao_emit_lean_proof_text(Crecs, Laws) ->
    xao_emit_lean_proof_text_core(Crecs, Laws).

%% Print a [PASS]/[FAIL] line for one self-test check and return its boolean outcome.
% !caps: !io
xao_st_report(Name, Ok, Detail) ->
    print(
        (case al_truthy(Ok) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ Name ++ case (al_len(Detail) =:= 0) of
            true -> "";
            false -> (" -- " ++ Detail)
        end)
    ),
    Ok.

%% Self-test assertion verifying an expression optimizes to expected output with a verified proof.
% !caps: !io
xao_st_check_opt(Name, Expr, Expected, Laws) ->
    {values, Opt, Steps, Ok} = xao_optimize_expr(Expr, Laws, 4, 250),
    Pass = case al_truthy(Ok) of true -> (Opt =:= Expected); false -> nil end,
    xao_st_report(
        Name,
        Pass,
        (format_sexp(Expr) ++ " => " ++ format_sexp(Opt) ++ " (expected " ++ format_sexp(Expected) ++ ", steps=" ++ al_str(xao_proper_list_len(Steps)) ++ ", verified=" ++ case al_truthy(Ok) of
            true -> "t";
            false -> "nil"
        end ++ ")")
    ).

%% Self-test custom --laws file loading, directional/bidi rewrites, and built-in name collision rejection.
% !caps: (!io !fs !try)
xao_st_test_custom_laws(BaseLaws, TmpDir) ->
    Lpath = xao_path_join(TmpDir, "custom-laws.aln"),
    Lsrc = ("(law double-sq (x) (+ (sq x) (sq x)) (fxshl (sq x) 1))\n" ++ "(bidi-law comb-assoc (x y z) (comb (comb x y) z) (comb x (comb y z)))\n" ++ "(law comb-zero (x) (comb x zero) x)\n"),
    write_file(Lpath, Lsrc),
    Lres = xao_load_laws_file(Lpath),
    case al_null(al_car(Lres)) of
        true -> xao_st_report("custom-laws-load", nil, al_cdr(Lres));
        false ->
            Merged = xao_append_fast(BaseLaws, al_cdr(Lres)),
            Ok1 = xao_st_check_opt("custom-law-dir", ['+', [sq, n], [sq, n]], [fxshl, [sq, n], 1], Merged),
            Ok2 = xao_st_check_opt("custom-law-bidi", [comb, [comb, a, zero], b], [comb, a, b], Merged),
            ShRes = xao_parse_law_forms([[law, 'add-zero-r', [x], ['+', x, 0], 999]]),
            CfRes = xao_parse_law_forms([[law, 'const-fold', [x], ['+', x, 0], 999]]),
            Ok3 = xao_st_report(
                "custom-law-builtin-collision-rejected",
                (al_null(al_car(ShRes)) andalso al_null(al_car(CfRes))),
                "rejected custom laws colliding with add-zero-r / const-fold"
            ),
            case al_truthy(Ok1) of
                true ->
                    case al_truthy(Ok2) of true -> Ok3; false -> nil end;
                false -> nil
            end
    end.

%% Negative self-test verifying the zero-trust proof checker rejects 5 classes of forged rewrite proofs.
% !caps: !io
xao_st_test_tampered(Laws) ->
    R1 = xao_verify_rewrite(['+', a, 0], b, [[['+', a, 0], b, 'add-zero-r', fwd]], Laws),
    R2 = xao_verify_rewrite(a, ['+', a, 0], [[a, ['+', a, 0], 'add-zero-r', bwd]], Laws),
    R3 = xao_verify_rewrite(['*', [print, 1], 0], 0, [[['*', [print, 1], 0], 0, 'mul-zero-r', fwd]], Laws),
    R4 = xao_verify_rewrite(['+', 2, 3], 6, [[['+', 2, 3], 6, 'const-fold', fwd]], Laws),
    R5 = xao_verify_rewrite(['+', ['+', a, 0], 0], a, [[['+', a, 0], a, 'add-zero-r', fwd]], Laws),
    Pass = ((R1 =:= nil orelse R1 =:= []) andalso
        (R2 =:= nil orelse R2 =:= []) andalso
        (R3 =:= nil orelse R3 =:= []) andalso
        (R4 =:= nil orelse R4 =:= []) andalso
        (R5 =:= nil orelse R5 =:= [])),
    xao_st_report(
        "tampered-proof-rejection",
        Pass,
        case al_truthy(Pass) of
            true -> "all 5 tampered proofs rejected";
            false -> "FAILURE: a tampered proof was accepted!"
        end
    ).

%% Locate the sibling alien-compiler binary via /proc/$PPID/exe (or build/ fallback) for e2e parity self-tests.
% !caps: (!fs-ro !exec)
xao_resolve_compiler() ->
    Ex = sys_exec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], ""),
    Path = al_nth(1, Ex),
    Sib = case ((al_car(Ex) =:= 0) andalso (al_len(Path) > 0) andalso (al_at(Path, 0) =:= 47)) of
        true -> xao_path_join(xao_dirname(Path), "alien-compiler");
        false -> nil
    end,
    case ((not (Sib =:= nil orelse Sib =:= [])) andalso al_truthy(xao_executable_p(Sib))) of
        true -> Sib;
        false -> case al_truthy(xao_executable_p("build/alien-compiler")) of
            true -> "build/alien-compiler";
            false -> nil
        end
    end.

%% Compile and execute original vs optimized programs with alien-compiler to confirm exact runtime and BigInt eq parity.
% !caps: (!io !fs !exec)
xao_st_e2e_parity(Laws, TmpDir) ->
    Comp = xao_resolve_compiler(),
    case (Comp =:= nil orelse Comp =:= []) of
        true -> xao_st_report("e2e-compile-parity", nil, "alien-compiler binary not found");
        false ->
            OrigSrcP = xao_path_join(TmpDir, "original.aln"),
            OptSrcP = xao_path_join(TmpDir, "optimized.aln"),
            OrigBinP = xao_path_join(TmpDir, "original.elf"),
            OptBinP = xao_path_join(TmpDir, "optimized.elf"),
            ProgTxt = ("(defun calc (a b c)\n" ++ "  (let* ((p (+ (* a b) (* a c)))\n" ++ "         (q (- (+ p b) p))\n" ++ "         (s (fx* a 8))\n" ++ "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" ++ "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" ++ "    (+ p (+ q d))))\n\n" ++ "(defun list-id (x y z)\n" ++ "  (car (cons (append (reverse (reverse (list x y z))) nil) (list 99))))\n\n" ++ "(defun keep-effect (x) !io\n" ++ "  (progn (* (print x) 0) (fx* x 4)))\n\n" ++ "(defun bigint-id-run ()\n" ++ "  (let ((x 1152921504606846976))\n" ++ "    (eq x (+ x 0))))\n\n" ++ "(defun main () !io\n" ++ "  (list (calc 5 3 7) (list-id 1 2 3) (keep-effect 9)))\n"),
            Pres = xao_parse_lisp(ProgTxt),
            case al_null(al_car(Pres)) of
                true -> xao_st_report("e2e-compile-parity", nil, al_cdr(Pres));
                false ->
                    {values, Oforms, Dcnt, Rcnt, Vcnt, Onodes, Nnodes} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
                    OptTxt = format_program(Oforms),
                    write_file(OrigSrcP, ProgTxt),
                    write_file(OptSrcP, OptTxt),
                    C1 = sys_exec(
                        [Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", OrigSrcP, "--out-elf", OrigBinP],
                        ""
                    ),
                    C2 = sys_exec(
                        [Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", OptSrcP, "--out-elf", OptBinP],
                        ""
                    ),
                    Rc1 = al_nth(0, C1),
                    Rc2 = al_nth(0, C2),
                    case ((not (Rc1 =:= 0)) orelse (not (Rc2 =:= 0))) of
                        true ->
                            xao_st_report(
                                "e2e-compile-parity",
                                nil,
                                ("compile failed rc1=" ++ al_str(Rc1) ++ " rc2=" ++ al_str(Rc2))
                            );
                        false ->
                            R1 = sys_exec([OrigBinP, "--call", "main"], ""),
                            R2 = sys_exec([OptBinP, "--call", "main"], ""),
                            Big1 = sys_exec([OrigBinP, "--call", "bigint-id-run"], ""),
                            Big2 = sys_exec([OptBinP, "--call", "bigint-id-run"], ""),
                            Rrc1 = al_nth(0, R1),
                            Rrc2 = al_nth(0, R2),
                            Out1 = al_nth(1, R1),
                            Out2 = al_nth(1, R2),
                            Pass = ((Rrc1 =:= 0) andalso
                                (Rrc2 =:= 0) andalso
                                (Out1 =:= Out2) andalso
                                (al_car(Big1) =:= 0) andalso
                                (al_car(Big2) =:= 0) andalso
                                (al_nth(1, Big1) =:= "nil\n") andalso
                                (Big1 =:= Big2) andalso
                                (Rcnt =:= 2) andalso
                                (Vcnt =:= 2) andalso
                                (Nnodes < Onodes)),
                            xao_st_report(
                                "e2e-compile-parity",
                                Pass,
                                ("defuns=" ++ al_str(Dcnt) ++ " rewritten=" ++ al_str(Rcnt) ++ " verified=" ++ al_str(Vcnt) ++ " nodes=" ++ al_str(Onodes) ++ "->" ++ al_str(Nnodes) ++ " parity=" ++ case (Out1 =:= Out2) of
                                    true -> "EXACT";
                                    false -> "MISMATCH"
                                end)
                            )
                    end
            end
    end.

%% Self-test assertion checking whole-program AST optimization equality and 100% proof verification.
% !caps: !io
xao_st_check_prog(Name, Src, ExpectedForms, Laws) ->
    Pres = xao_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, Dcnt, Rcnt, Vcnt, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
            Pass = ((Oforms =:= ExpectedForms) andalso (Rcnt =:= Vcnt)),
            xao_st_report(
                Name,
                Pass,
                (format_program(Oforms) ++ " (expected " ++ format_program(ExpectedForms) ++ ")")
            )
    end.

%% Self-test assertion checking whole-program optimization and print-back text formatting.
% !caps: !io
xao_st_check_text(Name, Src, ExpectedText, Laws) ->
    Pres = xao_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, Dcnt, Rcnt, Vcnt, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
            Out = xao_format_out(Oforms),
            Pass = ((Out =:= ExpectedText) andalso (Rcnt =:= Vcnt)),
            xao_st_report(Name, Pass, (Out ++ " (expected " ++ ExpectedText ++ ")"))
    end.

%% f64 literals: every arithmetic law needs a proven fixnum/integer operand, so none may fire on a float operand;
%% 0.0 / -0.0 must stay distinct leaves; NaN-producing / sign-sensitive shapes must survive untouched.
% !caps: !io
xao_st_test_float_literals(Laws) ->
    F1 = xao_st_check_text("float-add-zero-kept", "(def f (u) (+ 1.5 0))", "(def f (u) (+ 1.5 0))\n", Laws),
    F2 = xao_st_check_text(
        "float-add-zero-neg0-kept",
        "(def f (u) (+ -0.0 0))",
        "(def f (u) (+ -0.0 0))\n",
        Laws
    ),
    F3 = xao_st_check_text("float-mul-zero-kept", "(def f (u) (* 1.5 0))", "(def f (u) (* 1.5 0))\n", Laws),
    F4 = xao_st_check_text(
        "float-sub-self-kept",
        "(def f (u) (- 1.5 1.5))",
        "(def f (u) (- 1.5 1.5))\n",
        Laws
    ),
    F5 = xao_st_check_text(
        "float-var-laws-kept",
        "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))",
        "(def f (u) (let ((y 2.5)) (list (+ y 0) (* 0 y) (- y y) (* y 1))))\n",
        Laws
    ),
    F6 = xao_st_check_text(
        "float-signed-zero-distinct",
        "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1e0) 0.0 -0.0)))",
        "(def f (a) (list (f64/ a 0.0) (f64/ a -0.0) (if (f64< a 1.0) 0.0 -0.0)))\n",
        Laws
    ),
    F7 = xao_st_check_text(
        "float-quoted-signed-zero",
        "(def f (u) (list '(0.0) '(-0.0) 1e22 5e-324))",
        "(def f (u) (list '(0.0) '(-0.0) 1.0e+22 5.0e-324))\n",
        Laws
    ),
    F8 = xao_st_check_text(
        "float-if-same-and-int-fold",
        "(def f (c) (list (if c 1.5 1.5) (fx+ 2 3)))",
        "(def f (c) (list 1.5 5))\n",
        Laws
    ),
    case al_truthy(F1) of
        true ->
            case al_truthy(F2) of
                true ->
                    case al_truthy(F3) of
                        true ->
                            case al_truthy(F4) of
                                true ->
                                    case al_truthy(F5) of
                                        true ->
                                            case al_truthy(F6) of
                                                true ->
                                                    case al_truthy(F7) of true -> F8; false -> nil end;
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

%% Comprehensive soundness regression suite covering typing, shadowing, trap-order, identity, and binder edge cases.
% !caps: !io
xao_st_test_soundness(Laws) ->
    xao_all_pass(
        [xao_st_kept("unsound-not-not-kept", ['not', ['not', x]], Laws), xao_st_kept("unsound-and-x-t-kept", ['and', x, true], Laws), xao_st_kept("unsound-or-x-nil-kept", ['or', x, nil], Laws), xao_st_kept("untyped-mul-zero-kept", ['*', x, 0], Laws), xao_st_kept("untyped-sub-self-kept", ['-', x, x], Laws), xao_st_kept("untyped-add-zero-kept", ['+', x, 0], Laws), xao_st_kept("untyped-mul-one-kept", ['*', x, 1], Laws), xao_st_kept("untyped-cancel-kept", ['-', ['+', x, y], y], Laws), xao_st_kept("partial-vec-ref-if-same", ['if', c, ['vec-ref', v, 0], ['vec-ref', v, 0]], Laws), xao_st_kept("shadow-op-let", ['let', [['fx*', [lambda, [a, b], ['+', a, b]]]], ['fx*', x, 8]], Laws), xao_st_kept("shadow-rhs-op-let", ['let', [[fxshl, [lambda, [a, b], 0]]], ['fx*', x, 8]], Laws), xao_st_check_prog(
            "def-typed-int-laws",
            "(def f1 ((x i64)) -> i64 (requires (>= x 0)) (fx* x 0))\n(def- f2 ((x i64)) -> i64 (fx+ x 0))",
            [
                [def, f1, [[x, i64]], '->', i64, [requires, ['>=', x, 0]], 0],
                ['def-', f2, [[x, i64]], '->', i64, x]
            ],
            Laws
        ), begin
            {values, Opt, _St, Ok} = xao_optimize_expr(['fx*', x, 8], Laws, 0, 0),
            xao_st_report(
                "zero-cap-cutoff-safe",
                case al_truthy(Ok) of true -> (Opt =:= ['fx*', x, 8]); false -> nil end,
                "cutoff preserved expr"
            )
        end, xao_st_kept("untyped-rev-rev-kept", [reverse, [reverse, x]], Laws), xao_st_kept("untyped-append-nil-r-kept", [append, x, nil], Laws), xao_st_kept("improper-list-rev-rev-kept", [reverse, [reverse, [quote, al_cons(1, 2)]]], Laws), xao_st_kept("improper-list-append-nil-r-kept", [append, [quote, al_cons(1, 2)], nil], Laws), xao_st_kept("proper-list-rev-rev-keeps-copy", [reverse, [reverse, [list, a, b]]], Laws), xao_st_kept("proper-list-append-keeps-copy", [append, [cons, a, nil], nil], Laws), xao_st_check_prog(
            "list-copy-identity",
            "(def f (a b) (let ((xs (list a b))) (list (eq xs (append xs nil)) (eq xs (reverse (reverse xs))))))",
            [
                [
                    def,
                    f,
                    [a, b],
                    [
                        'let',
                        [[xs, [list, a, b]]],
                        [list, [eq, xs, [append, xs, nil]], [eq, xs, [reverse, [reverse, xs]]]]
                    ]
                ]
            ],
            Laws
        ), xao_st_kept("trapping-cond-if-same-kept", ['if', [car, 42], 1, 1], Laws), xao_st_kept("trapping-cdr-car-cons-kept", [car, [cons, 1, [car, 42]]], Laws), xao_st_kept("trapping-car-cdr-cons-kept", [cdr, [cons, [car, 42], 1]], Laws), xao_st_kept("impure-fxadd-assoc-kept", ['fx+', ['fx+', a, b], [print, 1]], Laws), xao_st_check_prog(
            "bignum-fxmul-zero-kept",
            "(def f ((x i64) (y i64)) (fx* (+ x y) 0))",
            [[def, f, [[x, i64], [y, i64]], ['fx*', ['+', x, y], 0]]],
            Laws
        ), xao_st_check_prog(
            "typed-fxmul-distrib-factor",
            "(def f ((a i64) (b i64) (c i64)) -> i64 (fx+ (fx* a b) (fx* a c)))",
            [[def, f, [[a, i64], [b, i64], [c, i64]], '->', i64, ['fx*', a, ['fx+', b, c]]]],
            Laws
        ), xao_st_check_prog(
            "bind-shadows-intvar",
            "(def f ((x i64)) (bind (x y) (values \"a\" 1) (fx+ x 0)))",
            [[def, f, [[x, i64]], [bind, [x, y], [values, "a", 1], ['fx+', x, 0]]]],
            Laws
        ), xao_st_check_prog(
            "bind-preserves-outer-intvar",
            "(def f ((x i64)) -> i64 (bind (a b) (values 1 2) (fx+ x 0)))",
            [[def, f, [[x, i64]], '->', i64, [bind, [a, b], [values, 1, 2], x]]],
            Laws
        ), xao_st_check_prog(
            "match-pat-shadows-intvar",
            "(def f ((x i64) (p any)) (match p ((cons x y) (fx+ x 0)) (_ 0)))",
            [[def, f, [[x, i64], [p, any]], [match, p, [[cons, x, y], ['fx+', x, 0]], ['_', 0]]]],
            Laws
        ), xao_st_check_prog(
            "let-shadow-kills-intvar",
            "(def f ((x i64)) (let ((x \"str\")) (fx+ x 0)))",
            [[def, f, [[x, i64]], ['let', [[x, "str"]], ['fx+', x, 0]]]],
            Laws
        ), xao_st_check_prog(
            "recv-match-pat-kills-intvar",
            "(def f ((x i64)) !actors (recv-match (x (fx+ x 0))))",
            [[def, f, [[x, i64]], '!actors', ['recv-match', [x, ['fx+', x, 0]]]]],
            Laws
        ), xao_all_pass(
            [xao_st_check_prog(
                "fix-result-exact-arity-3arg-kept",
                "(def f ((a i64)) (let ((y (fx+ a 1 2))) (fx* y 0)))",
                [[def, f, [[a, i64]], ['let', [[y, ['fx+', a, 1, 2]]], ['fx*', y, 0]]]],
                Laws
            ), xao_st_check_prog(
                "fix-result-exact-arity-2arg-opt",
                "(def f ((a i64)) (let ((y (fx+ a 1))) (fx* y 0)))",
                [[def, f, [[a, i64]], ['let', [[y, ['fx+', a, 1]]], 0]]],
                Laws
            )]
        ), xao_st_check_prog(
            "data-variant-top-shadow",
            "(data Foo (car (x i64))) (def f (a) (car (cons a 1)))",
            [[data, foo, [car, [x, i64]]], [def, f, [a], [car, [cons, a, 1]]]],
            Laws
        ), xao_st_check_prog(
            "letstar-bind-verify-int",
            "(def f ((x i64)) -> i64 (let* ((a (fx+ x 0)) (b (fx* a 1))) b))",
            [[def, f, [[x, i64]], '->', i64, ['let*', [[a, x], [b, a]], b]]],
            Laws
        ), xao_st_check_prog(
            "list-param-rev-rev-kept",
            "(def f ((xs list)) (reverse (reverse xs)))",
            [[def, f, [[xs, list]], [reverse, [reverse, xs]]]],
            Laws
        ), xao_st_check_prog(
            "list-param-append-nil-kept",
            "(def f ((xs list)) (append xs nil))",
            [[def, f, [[xs, list]], [append, xs, nil]]],
            Laws
        ), xao_st_check_prog(
            "unchecked-let-ann-kept",
            "(def f () (let (((x i64) \"boom\")) (fx* x 0)))",
            [[def, f, nil, ['let', [[[x, i64], "boom"]], ['fx*', x, 0]]]],
            Laws
        ), xao_st_check_prog(
            "unchecked-letstar-ann-kept",
            "(def f () (let* (((x i64) \"boom\")) (fx+ x 0)))",
            [[def, f, nil, ['let*', [[[x, i64], "boom"]], ['fx+', x, 0]]]],
            Laws
        ), xao_st_check_prog(
            "unchecked-lambda-ann-kept",
            "(def f () (lambda ((x i64)) (fx* x 0)))",
            [[def, f, nil, [lambda, [[x, i64]], ['fx*', x, 0]]]],
            Laws
        ), xao_st_check_prog(
            "lambda-param-kills-intvar",
            "(def f ((x i64)) (funcall (lambda (x) (fx+ x 0)) \"s\"))",
            [[def, f, [[x, i64]], [funcall, [lambda, [x], ['fx+', x, 0]], "s"]]],
            Laws
        ), xao_st_check_prog(
            "letstar-shadow-kills-outer-intvar",
            "(def f () (let* ((x 1) (x \"s\")) (fx+ x 0)))",
            [[def, f, nil, ['let*', [[x, 1], [x, "s"]], ['fx+', x, 0]]]],
            Laws
        ), begin
            T1 = xao_verify_rewrite(
                ['fx+', ['fx/', 1, 0], [car, 5]],
                ['fx+', [car, 5], ['fx/', 1, 0]],
                [[['fx+', ['fx/', 1, 0], [car, 5]], ['fx+', [car, 5], ['fx/', 1, 0]], 'fxadd-comm', fwd]],
                Laws
            ),
            T2 = xao_verify_rewrite(
                ['+', [len, 5], [car, 5]],
                ['+', [car, 5], [len, 5]],
                [[['+', [len, 5], [car, 5]], ['+', [car, 5], [len, 5]], 'add-comm', fwd]],
                Laws
            ),
            Ok_1 = ((T1 =:= nil orelse T1 =:= []) andalso (T2 =:= nil orelse T2 =:= [])),
            xao_st_report("comm-trap-order-guarded", Ok_1, "fxadd-comm and add-comm reject trapping operands")
        end, xao_st_check_prog(
            "allowbig-struct-ret-int-not-fix",
            "(defstruct pair2 (a i64) (b i64)) (def mk ((x i64) (y i64)) -> pair2 (make-pair2 (fx+ x 0) (fx* y 0)))",
            [
                [defstruct, pair2, [a, i64], [b, i64]],
                [def, mk, [[x, i64], [y, i64]], '->', pair2, ['make-pair2', ['fx+', x, 0], ['fx*', y, 0]]]
            ],
            Laws
        ), xao_st_check_prog(
            "int-result-exact-arity-len-kept",
            "(def f (x) (let ((y (len x 1))) (fx+ y 0)))",
            [[def, f, [x], ['let', [[y, [len, x, 1]]], ['fx+', y, 0]]]],
            Laws
        ), begin
            ImpLet = ['let' | [al_cons([x, [print, 1]], bad) | [1]]],
            xao_st_report(
                "improper-let-impure",
                al_null(xao_pure_expr_p(ImpLet)),
                "improper let rejected as impure"
            )
        end, xao_st_check_prog(
            "match-pattern-preserved",
            "(def f (p) (match p ((cons (fx+ 1 0) y) (fx+ 2 3)) (_ 0)))",
            [[def, f, [p], [match, p, [[cons, ['fx+', 1, 0], y], 5], ['_', 0]]]],
            Laws
        ), begin
            Sh = xao_collect_top_shadow([[defstruct, mybox, [val, i64]]], #{}),
            Ok_2 = (maps:is_key(mybox, Sh) andalso
                maps:is_key('make-mybox', Sh) andalso
                maps:is_key('mybox-p', Sh) andalso
                maps:is_key('mybox-val', Sh) andalso
                maps:is_key('mybox-with-val', Sh)),
            xao_st_report("struct-top-shadow-complete", Ok_2, "struct ctor/pred/accessor/updater shadowed")
        end, xao_st_check_prog(
            "shadow-t-if-true-kept",
            "(def f (t) (if t 1 2))",
            [[def, f, [true], ['if', true, 1, 2]]],
            Laws
        ), xao_st_check_prog(
            "shadow-nil-append-kept",
            "(def f (nil) (append nil (list 1)))",
            [[def, f, [nil], [append, nil, [list, 1]]]],
            Laws
        )]
    ).

%% t1: macro-call guard, custom-law honesty
% !caps: (!io !fs-ro !try)
xao_st_test_macro_guard_and_laws(Laws) ->
    Src1 = ("(defmacro nm (x) (if (pairp x) (len x) -1))" ++ "(defmacro qq (x) (quasiquote (quote (unquote x))))" ++ "(def f ((x int)) (list (nm (fx+ 1 2)) (qq (fx+ x 0)) (fx+ x 0)))" ++ "(def g ((x int)) (fx+ x 0))"),
    Exp1 = [
        [defmacro, nm, [x], ['if', [pairp, x], [len, x], -1]],
        [defmacro, qq, [x], [quasiquote, [quote, [unquote, x]]]],
        [def, f, [[x, int]], [list, [nm, ['fx+', 1, 2]], [qq, ['fx+', x, 0]], ['fx+', x, 0]]],
        [def, g, [[x, int]], x]
    ],
    P1 = xao_parse_lisp(Src1),
    R1 = case al_null(al_car(P1)) of
        true -> nil;
        false ->
            {values, Of, Sv, Cr} = xao_optimize_program_guarded(al_cdr(P1), Laws, 4, 250, nil, "."),
            (Of =:= Exp1)
    end,
    A1 = xao_st_report("macro-call-args-not-rewritten", R1, "defs calling macros are kept verbatim"),
    Src2 = "(import nosuchmod) (def f ((x int)) (mystery (fx+ 1 2))) (def g ((x int)) (fx+ x 0))",
    Exp2 = [
        [import, nosuchmod],
        [def, f, [[x, int]], [mystery, ['fx+', 1, 2]]],
        [def, g, [[x, int]], ['fx+', x, 0]]
    ],
    P2 = xao_parse_lisp(Src2),
    R2 = case al_null(al_car(P2)) of
        true -> nil;
        false ->
            {values, Of_1, Sv_1, Cr_1} = xao_optimize_program_guarded(al_cdr(P2), Laws, 4, 250, nil, "."),
            ((Of_1 =:= Exp2) andalso
                (al_at(Sv_1, 1) =:= 0) andalso
                (al_at(Sv_1, 2) =:= 0) andalso
                (Cr_1 =:= nil orelse Cr_1 =:= []))
    end,
    A2 = xao_st_report(
        "unresolved-import-unknown-head-kept",
        R2,
        "unresolved import fails closed (unknown heads and builtins kept verbatim)"
    ),
    Bad = xao_parse_law_forms([[law, 'bad-inc', [x], ['+', x, 1], x]]),
    A3 = xao_st_report(
        "custom-law-differential-reject",
        al_null(al_car(Bad)),
        "(law bad (x) (+ x 1) x) rejected"
    ),
    Good = xao_parse_law_forms([[law, 'dsq-t1', [x], ['+', ['*', x, 2], ['*', x, 2]], ['*', x, 4]]]),
    R4 = case al_null(al_car(Good)) of
        true -> nil;
        false ->
            P4 = xao_parse_lisp("(def f ((x int)) -> int (+ (* x 2) (* x 2)))"),
            {values, Of_2, Sv_2, Cr_2} = xao_optimize_program_guarded(al_cdr(P4), xao_append_fast(Laws, al_cdr(Good)), 4, 250, nil, "."),
            ((al_at(Sv_2, 1) =:= 1) andalso (al_at(Sv_2, 2) =:= 0) andalso (al_at(Sv_2, 5) =:= 1))
    end,
    A4 = xao_st_report(
        "custom-law-rewrite-not-counted-verified",
        R4,
        "rewritten=1 verified=0 unverified_custom=1"
    ),
    Src5 = ("(defmacro gen (name) (quasiquote (defmacro (unquote name) (x) (quasiquote (quote (unquote x))))))" ++ "(gen dm)" ++ "(def f ((x int)) (dm (+ x 0)))" ++ "(def g ((x int)) (+ x 0))"),
    Exp5 = [
        [
            defmacro,
            gen,
            [name],
            [quasiquote, [defmacro, [unquote, name], [x], [quasiquote, [quote, [unquote, x]]]]]
        ],
        [gen, dm],
        [def, f, [[x, int]], [dm, ['+', x, 0]]],
        [def, g, [[x, int]], ['+', x, 0]]
    ],
    P5 = xao_parse_lisp(Src5),
    R5 = case al_null(al_car(P5)) of
        true -> nil;
        false ->
            {values, Of_3, Sv_3, Cr_3} = xao_optimize_program_guarded(al_cdr(P5), Laws, 4, 250, true, "."),
            ((Of_3 =:= Exp5) andalso
                (al_at(Sv_3, 0) =:= 2) andalso
                (al_at(Sv_3, 1) =:= 0) andalso
                (al_at(Sv_3, 2) =:= 0) andalso
                (Cr_3 =:= nil orelse Cr_3 =:= []))
    end,
    A5 = xao_st_report(
        "macro-generated-macro-args-not-rewritten",
        R5,
        "a top-level macro call fails closed: every def kept, no Lean records"
    ),
    Bigl = xao_parse_law_forms([[law, bigonly, [x], [fxand, ['*', x, x], 1024], 0]]),
    A6 = xao_st_report(
        "custom-law-big-values-rejected",
        al_null(al_car(Bigl)),
        "(fxand (* x x) 1024) = 0 fails for x = 32 (sampled)"
    ),
    Fxw = xao_parse_law_forms([[law, fxwrap, [x], ['fx*', x, x], ['*', x, x]]]),
    A7 = xao_st_report(
        "custom-law-fx-wrap-semantics",
        al_null(al_car(Fxw)),
        "fx* wraps at 61 bits, * does not"
    ),
    Okl = xao_parse_law_forms(
        [
            [law, fxcomm2, [x, y], ['fx*', x, y], ['fx*', y, x]],
            [law, adist, [x, y, z], ['*', x, ['+', y, z]], ['+', ['*', x, y], ['*', x, z]]]
        ]
    ),
    A8 = xao_st_report(
        "custom-law-valid-accepted",
        (not al_null(al_car(Okl))),
        "valid fx/generic laws accepted"
    ),
    Lenl = xao_parse_law_forms([[law, lenlaw, [x], [len, x], [len, x]]]),
    A9 = xao_st_report(
        "custom-law-unsupported-op-noted",
        ((not al_null(al_car(Lenl))) andalso
            (xao_ls_unsupported(xao_law_lhs(al_car(al_cdr(Lenl)))) =:= "len")),
        "laws with unevaluable operators are reported as unchecked"
    ),
    case al_truthy(A1) of
        true ->
            case al_truthy(A2) of
                true ->
                    case al_truthy(A3) of
                        true ->
                            case al_truthy(A4) of
                                true ->
                                    case al_truthy(A5) of
                                        true ->
                                            case al_truthy(A6) of
                                                true ->
                                                    case al_truthy(A7) of
                                                        true ->
                                                            case al_truthy(A8) of
                                                                true ->
                                                                    case al_truthy(A9) of
                                                                        true ->
                                                                            xao_st_check_prog(
                                                                                "quasiquote-template-kept",
                                                                                "(def f ((x int)) (list (quasiquote (a (unquote (fx+ x 0)) (fx+ 1 2))) (fx+ x 0)))",
                                                                                [[def, f, [[x, int]], [list, [quasiquote, [a, [unquote, ['fx+', x, 0]], ['fx+', 1, 2]]], x]]],
                                                                                Laws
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Self-test verifying Lean 4 certificate emission, strict evalLet, hygiene, zero sorry/axiom, and uncertifiable cond revert.
% !caps: !io
xao_st_test_emit_lean_proof(Laws) ->
    Src = ("(def calc ((a i64) (b i64) (c i64)) -> i64\n" ++ "  (let* ((p (+ (* a b) (* a c)))\n" ++ "         (q (- (+ p b) p))\n" ++ "         (s (fx* a 8))\n" ++ "         (k (fx+ (fx* 3 4) (fx- 10 5)))\n" ++ "         (d (if (fx> a 0) (fx+ s k) (fx+ s k))))\n" ++ "    (+ p (+ q d))))\n" ++ "(def dead-br ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n" ++ "(def app-id ((x i64)) -> i64 (fx- x x))\n" ++ "(def strict-let (x) (let ((a (car x))) (if a 1 1)))\n" ++ "(def hy-param ((evalAdd i64) (ofFix i64)) -> i64 (fx+ evalAdd (fx* ofFix 0)))\n"),
    Pres = xao_parse_lisp(Src),
    CondSrc = "(def cond-uncert ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n",
    PresCond = xao_parse_lisp(CondSrc),
    case (al_null(al_car(Pres)) orelse al_null(al_car(PresCond))) of
        true -> xao_st_report("emit-lean-proof-cert", nil, "parse failed");
        false ->
            {values, _Oforms, Sv, Crecs} = xao_optimize_program_cert(al_cdr(Pres), Laws, 4, 250),
            {values, OformsC, SvC, _CrecsC} = xao_optimize_program_cert(al_cdr(PresCond), Laws, 4, 250),
            {values, _OformsNc, _DcNc, RcntNc, _VcNc, _OnNc, _NnNc} = xao_optimize_program(al_cdr(PresCond), Laws, 4, 250),
            Rcnt = al_at(Sv, 1),
            Vcnt = al_at(Sv, 2),
            LeanTxt = xao_emit_lean_proof_text(Crecs, Laws),
            HasImp = xao_str_contains_p(LeanTxt, "import alien_opt_rules"),
            HasNs = xao_str_contains_p(LeanTxt, "namespace AlienOptCert"),
            HasMan = xao_str_contains_p(LeanTxt, "theorem opt_cert_laws_certified"),
            HasCalc = xao_str_contains_p(LeanTxt, "theorem opt_calc_v_sound"),
            HasDead = xao_str_contains_p(LeanTxt, "theorem opt_dead_br_sound"),
            HasApp = xao_str_contains_p(LeanTxt, "theorem opt_app_id_sound"),
            HasSlet = case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_strict_let_sound (p_x : OptVal)")) of
                true ->
                    case al_truthy(xao_str_contains_p(LeanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (evalIf (.ok _lv_0)")) of
                        true ->
                            xao_str_contains_p(LeanTxt, "(evalLet (evalCar (.ok p_x)) (fun _lv_0 => (.ok (ofFix 1))))");
                        false -> nil
                    end;
                false -> nil
            end,
            HasHy = xao_str_contains_p(
                LeanTxt,
                "theorem opt_hy_param_sound (p_evaladd : BitVec 61) (p_offix : BitVec 61)"
            ),
            HasAx = xao_str_contains_p(LeanTxt, "#print axioms opt_calc_v_sound"),
            NoSorry = ((not al_truthy(xao_str_contains_p(LeanTxt, "sorry"))) andalso
                (not al_truthy(xao_str_contains_p(LeanTxt, "admit"))) andalso
                (not al_truthy(xao_str_contains_p(LeanTxt, "axiom ")))),
            CondReverted = ((OformsC =:= al_cdr(PresCond)) andalso
                (al_at(SvC, 1) =:= 0) andalso
                (al_at(SvC, 2) =:= 0) andalso
                (RcntNc =:= 1)),
            Pass = case (Rcnt =:= 5) of
                true ->
                    case (Vcnt =:= 5) of
                        true ->
                            case al_truthy(HasImp) of
                                true ->
                                    case al_truthy(HasNs) of
                                        true ->
                                            case al_truthy(HasMan) of
                                                true ->
                                                    case al_truthy(HasCalc) of
                                                        true ->
                                                            case al_truthy(HasDead) of
                                                                true ->
                                                                    case al_truthy(HasApp) of
                                                                        true ->
                                                                            case al_truthy(HasSlet) of
                                                                                true ->
                                                                                    case al_truthy(HasHy) of
                                                                                        true ->
                                                                                            case al_truthy(HasAx) of
                                                                                                true ->
                                                                                                    case al_truthy(NoSorry) of true -> CondReverted; false -> nil end;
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
            xao_st_report(
                "emit-lean-proof-cert",
                Pass,
                case al_truthy(Pass) of
                    true -> ("emitted AlienOptCert (5/5 defuns + strict evalLet + param hygiene + cond revert + manifest, 0 sorry, " ++ al_str(al_len(LeanTxt)) ++ " B)");
                    false -> "FAILED Lean 4 certificate generation checks"
                end
            )
    end.

%% Self-test covering packed typed vectors, with-arena, refinements, match :when, recv-match :after, and module/import shadows.
% !caps: !io
xao_st_test_sprint234(Laws) ->
    VecOpsOk = case al_truthy(xao_pure_op_p('f32-vec-make')) of
        true ->
            case al_truthy(xao_pure_op_p('f32-vec-from-list')) of
                true ->
                    case al_truthy(xao_pure_op_p('f32-vecp')) of
                        true ->
                            case al_truthy(xao_pure_op_p('f32-vec-len')) of
                                true ->
                                    case al_truthy(xao_pure_op_p('f32-vec-ref')) of
                                        true ->
                                            case al_truthy(xao_pure_op_p('f32-vec-set')) of
                                                true ->
                                                    case al_truthy(xao_pure_op_p('f32-vec-dot')) of
                                                        true ->
                                                            case al_truthy(xao_pure_op_p('f32-vec-add')) of
                                                                true ->
                                                                    case al_truthy(xao_pure_op_p('f32-vec-scale')) of
                                                                        true ->
                                                                            case al_truthy(xao_pure_op_p('f32-vec-sum')) of
                                                                                true ->
                                                                                    case al_truthy(xao_pure_op_p('i32-vec-make')) of
                                                                                        true ->
                                                                                            case al_truthy(xao_pure_op_p('i32-vec-from-list')) of
                                                                                                true ->
                                                                                                    case al_truthy(xao_pure_op_p('i32-vecp')) of
                                                                                                        true ->
                                                                                                            case al_truthy(xao_pure_op_p('i32-vec-len')) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xao_pure_op_p('i32-vec-ref')) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xao_pure_op_p('i32-vec-set')) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xao_pure_op_p('i32-vec-add')) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xao_pure_op_p('i32-vec-dot')) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xao_pure_op_p('i32-vec-sum')) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xao_pure_op_p('u8-vec-make')) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xao_pure_op_p('u8-vec-from-list')) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xao_pure_op_p('u8-vecp')) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xao_pure_op_p('u8-vec-len')) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xao_pure_op_p('u8-vec-ref')) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xao_pure_op_p('u8-vec-set')) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xao_pure_op_p('u8-vec-find')) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xao_pure_op_p('u8-vec-sum')) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xao_pure_expr_p(['f32-vec-dot', a, b])) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case al_truthy(xao_pure_expr_p(['i32-vec-sum', v])) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_truthy(xao_pure_expr_p(['u8-vec-find', buf, 65, 0])) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_truthy(xao_pure_expr_p(['with-arena', ['+', x, 0]])) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_null(xao_pure_expr_p(['with-arena', [print, 1]])) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case al_null(xao_pure_expr_p(['recv-match', ['_', 1]])) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_null(xao_pure_expr_p([module, m])) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_null(xao_pure_expr_p([import, m])) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case al_null(xao_pure_expr_p([defvar, g, 1])) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case al_null(xao_pure_expr_p([setq, x, 1])) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            case al_null(xao_pure_expr_p([while, nil, 1])) of
                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_valid_cap_spec_p('!dyn')) of
                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                            case al_truthy(xao_valid_cap_spec_p(['!io', '!dyn'])) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    (al_null(xao_valid_cap_spec_p('!pure')) andalso al_null(xao_valid_cap_spec_p(['!pure', '!io'])));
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
    T1 = xao_st_report(
        "sp234-27vecs-and-purity",
        VecOpsOk,
        "27 packed vecs + with-arena/recv-match/module/cap purity checks ok"
    ),
    T2 = xao_st_check_opt(
        "sp234-pred-if-same",
        ['if', c, ['f32-vecp', x], ['f32-vecp', x]],
        ['f32-vecp', x],
        Laws
    ),
    T3 = case al_truthy(xao_st_check_opt(
        "sp234-partial-vec-cond-guarded",
        ['if', ['f32-vec-ref', v, 0], 1, 1],
        ['if', ['f32-vec-ref', v, 0], 1, 1],
        Laws
    )) of
        true ->
            case al_truthy(xao_st_check_opt(
                "sp234-partial-vec-carcons-guarded",
                [car, [cons, 1, ['f32-vec-ref', v, 0]]],
                [car, [cons, 1, ['f32-vec-ref', v, 0]]],
                Laws
            )) of
                true ->
                    xao_st_check_opt(
                        "sp234-partial-vec-ifsame-opt",
                        ['if', c, ['f32-vec-ref', v, 0], ['f32-vec-ref', v, 0]],
                        ['f32-vec-ref', v, 0],
                        Laws
                    );
                false -> nil
            end;
        false -> nil
    end,
    T4 = xao_st_check_opt(
        "sp234-arena-recv-zero-guarded",
        [list, ['*', ['with-arena', [print, 1]], 0], ['*', ['recv-match', [x, x]], 0]],
        [list, ['*', ['with-arena', [print, 1]], 0], ['*', ['recv-match', [x, x]], 0]],
        Laws
    ),
    ProgSrc = ("(data (Option a) (None) (Some (val a)))\n" ++ "(struct (Box a) (val a))\n" ++ "(def ref-caps ((x i64 (> x 0)) (v !f32-vec)) -> (i64 (>= result 0)) (!io !fs-ro)\n" ++ "  (with-arena\n" ++ "    (let (((tmp !i32-vec) (i32-vec-make (fx+ 2 0) 0)))\n" ++ "      (fx+ x 0))))\n" ++ "(def match-when-opt ((o (Option i64)) (k i64)) -> i64\n" ++ "  (match o\n" ++ "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" ++ "    ((Some v) (fx+ v 0))\n" ++ "    (None 0)))\n" ++ "(def dyn-call ((f (fn (i64) i64)) (x i64)) -> i64 (!io !dyn)\n" ++ "  (funcall f (fx+ x 0)))\n" ++ "(def recv-opt ((k i64)) -> i64 !actors\n" ++ "  (recv-match\n" ++ "    ((Some v) :when (> (fx+ k 0) 0) (fx+ k 0))\n" ++ "    ((:after (fx+ 10 5)) (fx+ k 0))))\n" ++ "(module Geo\n" ++ "  (export norm2 Box make-box)\n" ++ "  (import Extra :only (helper) :as ex)\n" ++ "  (struct (Box a) (val a))\n" ++ "  (def norm2 ((x i64)) -> i64\n" ++ "    (fx+ x 0)))\n"),
    ExpForms = [
        [data, [option, a], [none], [some, [val, a]]],
        [struct, [box, a], [val, a]],
        [
            def,
            'ref-caps',
            [[x, i64, ['>', x, 0]], [v, '!f32-vec']],
            '->',
            [i64, ['>=', result, 0]],
            ['!io', '!fs-ro'],
            ['with-arena', ['let', [[[tmp, '!i32-vec'], ['i32-vec-make', 2, 0]]], x]]
        ],
        [
            def,
            'match-when-opt',
            [[o, [option, i64]], [k, i64]],
            '->',
            i64,
            [match, o, [[some, v], ':when', ['>', k, 0], k], [[some, v], ['fx+', v, 0]], [none, 0]]
        ],
        [def, 'dyn-call', [[f, [fn, [i64], i64]], [x, i64]], '->', i64, ['!io', '!dyn'], [funcall, f, x]],
        [
            def,
            'recv-opt',
            [[k, i64]],
            '->',
            i64,
            '!actors',
            ['recv-match', [[some, v], ':when', ['>', k, 0], k], [[':after', 15], k]]
        ],
        [
            module,
            geo,
            [export, norm2, box, 'make-box'],
            [import, extra, ':only', [helper], ':as', ex],
            [struct, [box, a], [val, a]],
            [def, norm2, [[x, i64]], '->', i64, x]
        ]
    ],
    T5 = xao_st_check_prog("sp234-syntax-preserve-and-opt", ProgSrc, ExpForms, Laws),
    ModShSrc = "(module M (export f car) (def car (p) p) (def f (a) (car (cons a 1))))",
    ModShExp = [[module, m, [export, f, car], [def, car, [p], p], [def, f, [a], [car, [cons, a, 1]]]]],
    T6 = xao_st_check_prog("sp234-module-local-shadow", ModShSrc, ModShExp, Laws),
    ImpShSrc = "(module M (export car) (def car (p) p))\n(import M)\n(def f (a) (car (cons a 1)))",
    ImpShExp = [[module, m, [export, car], [def, car, [p], p]], [import, m], [def, f, [a], [car, [cons, a, 1]]]],
    T6b = xao_st_check_prog("sp234-import-shadow", ImpShSrc, ImpShExp, Laws),
    ShGen = xao_collect_top_shadow(
        [[struct, [box, a], [val, a]], [data, [opt, a], [n], [s, [v, a]]], [module, q, [def, h, [x], x]]],
        #{}
    ),
    ShOk = (maps:is_key(box, ShGen) andalso
        maps:is_key('make-box', ShGen) andalso
        maps:is_key('box-val', ShGen) andalso
        maps:is_key(opt, ShGen) andalso
        maps:is_key('opt-p', ShGen) andalso
        maps:is_key('s-v', ShGen) andalso
        maps:is_key('q/h', ShGen)),
    T7 = xao_st_report("sp234-generic-and-mod-shadow", ShOk, "generic Box/Opt and module shadows collected"),
    ElseSrc = ("(data Wrapper (WrapElse (item any)))\n" ++ "(def f ((else i64)) (match (WrapElse \"s\") ((WrapElse else) (fx* else 0)) (else (fx+ else 0))))\n"),
    ElseExp = [
        [data, wrapper, [wrapelse, [item, any]]],
        [
            def,
            f,
            [['else', i64]],
            [match, [wrapelse, "s"], [[wrapelse, 'else'], ['fx*', 'else', 0]], ['else', 'else']]
        ]
    ],
    T8 = xao_st_check_prog("sp234-nested-else-pattern-shadow", ElseSrc, ElseExp, Laws),
    case al_truthy(T1) of
        true ->
            case al_truthy(T2) of
                true ->
                    case al_truthy(T3) of
                        true ->
                            case al_truthy(T4) of
                                true ->
                                    case al_truthy(T5) of
                                        true ->
                                            case al_truthy(T6) of
                                                true ->
                                                    case al_truthy(T6b) of
                                                        true ->
                                                            case al_truthy(T7) of true -> T8; false -> nil end;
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

%% Verify 4-core pmap-vec optimization produces bit-identical ASTs, stats, and Lean 4 certs to sequential execution.
% !caps: !io
xao_st_test_parallel_parity(Laws) ->
    TopSrc = ("(struct (Pair2 a) (fst a) (snd a))\n" ++ "(def p0 ((x i64)) -> i64 (fx+ x 0))\n" ++ "(def- p1 ((x i64)) -> i64 (fx* x 1))\n" ++ "(def p2 ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" ++ "(def p3 ((x i64)) -> i64 (fx* x 8))\n" ++ "(def p4 ((x i64)) -> i64 (fx- x x))\n" ++ "(def p5 ((x i64)) -> i64 (cond ((> x 0) (fx+ x 0)) (t x)))\n" ++ "(def p6 ((x i64)) -> i64 (if t (fx+ x 0) 9))\n" ++ "(def p7 ((x i64)) -> i64 (fx- (fx+ x 3) 3))\n" ++ "(module SubMod\n" ++ "  (export m0 m1)\n" ++ "  (def m0 ((x i64)) -> i64 (fx+ x 0))\n" ++ "  (def m1 ((x i64)) -> i64 (fx* x 4))\n" ++ "  (def m2 ((x i64)) -> i64 (fx- x x))\n" ++ "  (def m3 ((x i64)) -> i64 (fx* x 0))\n" ++ "  (def m4 ((x i64)) -> i64 (fx+ 1 2))\n" ++ "  (def m5 ((x i64)) -> i64 (fx+ (fx* 2 3) 4))\n" ++ "  (def m6 ((x i64)) -> i64 (if nil 1 (fx+ x 0)))\n" ++ "  (def m7 ((x i64)) -> i64 (fx* 2 x)))\n" ++ "(def p8 (x) !io (progn (* (print x) 0) (+ x 0)))\n"),
    ModSrc = ("(module BigMod\n" ++ "  (export b0 b1)\n" ++ "  (def b0 ((x i64)) -> i64 (fx+ x 0))\n" ++ "  (def b1 ((x i64)) -> i64 (fx* x 1))\n" ++ "  (def b2 ((x i64)) -> i64 (fx* x 8))\n" ++ "  (def b3 ((x i64)) -> i64 (fx- x x))\n" ++ "  (def b4 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n" ++ "  (def b5 ((a i64) (b i64)) -> i64 (fx- (fx+ a b) b))\n" ++ "  (def b6 ((x i64)) -> i64 (fx+ 4 (fx* 2 5)))\n" ++ "  (def b7 ((x i64)) -> i64 (fx* x 0)))\n"),
    Pres1 = xao_parse_lisp(TopSrc),
    Pres2 = xao_parse_lisp(ModSrc),
    case (al_null(al_car(Pres1)) orelse al_null(al_car(Pres2))) of
        true -> xao_st_report("parallel-pmap-vec-parity", nil, "parse failed");
        false ->
            F1 = al_cdr(Pres1),
            F2 = al_cdr(Pres2),
            Imp1 = xao_find_impure_defuns(F1),
            Sh1 = xao_collect_top_shadow(F1, #{}),
            Imp2 = xao_find_impure_defuns(F2),
            Sh2 = xao_collect_top_shadow(F2, #{}),
            Bmap = xao_builtin_law_names_map(),
            {values, ParOf1, ParSv1, ParCr1} = xao_optimize_program_cert(F1, Laws, 4, 250),
            {values, SeqOf1, SeqCnt1, SeqCr1} = xao_opt_program_seq_loop(F1, Laws, 4, 250, Imp1, Sh1, true, Bmap, nil, nil, nil, 0, 0, 0),
            {values, ParOf2, ParSv2, ParCr2} = xao_optimize_program_cert(F2, Laws, 4, 250),
            {values, SeqOf2, SeqCnt2, SeqCr2} = xao_opt_program_seq_loop(F2, Laws, 4, 250, Imp2, Sh2, true, Bmap, nil, nil, nil, 0, 0, 0),
            {values, ParOf3, _Dc3, Rc3, Vc3, On3, Nn3} = xao_optimize_program(F1, Laws, 4, 250),
            LeanP1 = xao_emit_lean_proof_text(ParCr1, Laws),
            LeanS1 = xao_emit_lean_proof_text(SeqCr1, Laws),
            LeanP2 = xao_emit_lean_proof_text(ParCr2, Laws),
            LeanS2 = xao_emit_lean_proof_text(SeqCr2, Laws),
            Task0 = xao_opt_one_form_task(
                [def, t0, [[x, i64]], '->', i64, ['fx+', x, 0]],
                Laws,
                4,
                250,
                nil,
                #{},
                true,
                Bmap
            ),
            Pass = ((ParOf1 =:= SeqOf1) andalso
                (al_at(ParSv1, 0) =:= al_at(SeqCnt1, 0)) andalso
                (al_at(ParSv1, 1) =:= al_at(SeqCnt1, 1)) andalso
                (al_at(ParSv1, 2) =:= al_at(SeqCnt1, 2)) andalso
                (LeanP1 =:= LeanS1) andalso
                (ParOf2 =:= SeqOf2) andalso
                (al_at(ParSv2, 0) =:= al_at(SeqCnt2, 0)) andalso
                (al_at(ParSv2, 1) =:= al_at(SeqCnt2, 1)) andalso
                (al_at(ParSv2, 2) =:= al_at(SeqCnt2, 2)) andalso
                (LeanP2 =:= LeanS2) andalso
                (al_at(ParSv1, 0) =:= 17) andalso
                (al_at(ParSv1, 1) =:= 15) andalso
                (Rc3 =:= 16) andalso
                (Vc3 =:= 16) andalso
                (Nn3 < On3) andalso
                (not (ParOf3 =:= ParOf1)) andalso
                (al_at(Task0, 1) =:= 1) andalso
                (al_at(Task0, 2) =:= 1)),
            xao_st_report(
                "parallel-pmap-vec-parity",
                Pass,
                case al_truthy(Pass) of
                    true -> "11 top-forms + 10-form module pmap-vec AST & Lean4 cert exact parity";
                    false -> "FAILED parallel pmap-vec parity"
                end
            )
    end.

%% Encoding robustness: user data that looks like the internal float encoding must survive untouched, dotted tails and
%% vectors round-trip exactly, +-inf print back as readable literals, and unquoted dotted code is a clean error.
% !caps: (!io !fs !exec)
xao_st_test_encoding(Laws) ->
    E1 = xao_st_check_text(
        "enc-user-f64-form-quoted",
        "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)",
        "(def m (u) (print '(%f64 \"1.5\")) (print '(a (%f64 \"x\") b)) 0)\n",
        Laws
    ),
    E2 = xao_st_check_text(
        "enc-dotted-float-tail",
        "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)",
        "(def m (u) (print '(a . 1.5)) (print '(a b . -0.0)) (print '(1.5 . 2.5)) 0)\n",
        Laws
    ),
    E3 = xao_st_check_text(
        "enc-vector-and-escapes",
        "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)",
        "(def m (u) (print '#(1.5 (%f64 \"2.5\") %f64 %f64~ |%f64 x| %f64pinf)) 0)\n",
        Laws
    ),
    E4 = xao_st_check_text(
        "enc-string-mentions-sentinel",
        "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)",
        "(def m (u) (print \"%f64pinf %f64~\") (print '%f64pinf) (print 1e999) 0)\n",
        Laws
    ),
    E5 = xao_st_check_text(
        "inf-literals-print-back",
        "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))",
        "(def m (u) (list 1e999 -1e999 '(1e999 . -1e999) '#(1e999)))\n",
        Laws
    ),
    E6 = xao_st_check_text(
        "bar-escaped-bar-sentinel-text",
        "(def m (u) (print (quote |a\\|%f64pinf b|)) (print (quote |x\\|%f64ninf\\|y|)) 0)",
        "(def m (u) (print '|a\\|%f64pinf b|) (print '|x\\|%f64ninf\\|y|) 0)\n",
        Laws
    ),
    E7 = xao_st_check_text(
        "bar-escaped-bar-tilde-text",
        "(def m (u) (print (quote |q\\|%f64~z\\| w|)) (print '|%f64~~ a\\|%f64~~|) 0)",
        "(def m (u) (print '|q\\|%f64~z\\| w|) (print '|%f64~~ a\\|%f64~~|) 0)\n",
        Laws
    ),
    E8 = xao_st_check_text(
        "bar-backslash-and-string-escapes",
        "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)",
        "(def m (u) (print '|a\\\\|) (print \"s\\\"|%f64pinf\\\\\") (print '|b\\|\"q|) 0)\n",
        Laws
    ),
    Q1 = xao_parse_program("(def f (x) (quote . b))"),
    Q2 = xao_parse_program("(def f (x) '(quote . b))"),
    Q3 = xao_st_report(
        "quote-improper-clean-error",
        case al_null(al_car(Q1)) of
            true ->
                case (al_cdr(Q1) =:= "malformed quote: improper argument list") of
                    true ->
                        al_car(Q2);
                    false -> nil
                end;
            false -> nil
        end,
        case al_null(al_car(Q1)) of
            true -> al_cdr(Q1);
            false -> "malformed quote accepted"
        end
    ),
    G1 = xao_st_report(
        "self-test-in-dir-guard",
        (al_null(xao_self_test_dir_ok_p("/tmp")) andalso
            al_null(xao_self_test_dir_ok_p("/nonexistent-xyz-dir")) andalso
            al_null(xao_self_test_dir_ok_p(""))),
        "world-writable, missing and empty dirs refused"
    ),
    R1 = xao_parse_program("(def f (x) (a . b))"),
    R2 = xao_parse_program("(def f (x) '(a . b) '(c . 1.5))"),
    R3 = xao_parse_program("(def f (x) (a . 1.5))"),
    P1 = case al_null(al_car(R1)) of
        true ->
            case al_truthy(al_car(R2)) of true -> al_null(al_car(R3)); false -> nil end;
        false -> nil
    end,
    U1 = xao_st_report(
        "dotted-code-clean-error",
        P1,
        case al_null(al_car(R1)) of
            true -> al_cdr(R1);
            false -> "dotted code accepted"
        end
    ),
    case al_truthy(E1) of
        true ->
            case al_truthy(E2) of
                true ->
                    case al_truthy(E3) of
                        true ->
                            case al_truthy(E4) of
                                true ->
                                    case al_truthy(E5) of
                                        true ->
                                            case al_truthy(E6) of
                                                true ->
                                                    case al_truthy(E7) of
                                                        true ->
                                                            case al_truthy(E8) of
                                                                true ->
                                                                    case al_truthy(Q3) of
                                                                        true ->
                                                                            case al_truthy(G1) of true -> U1; false -> nil end;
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

%% Reader parity: the optimizer reads source with the compiler's own reader, keeps |...| symbols and float literals through
%% print-back, and agrees with builtin parse-lisp on tests/reader_corpus.aln (after the %f64 leaves are decoded).
xao_rc_snippets() ->
    [
        "(def f (x) (+ x 1) '|;| (+ x 1000))",
        "(def zz () '|nil)|) (def y () 1)",
        "(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
        "(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
        "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
        "(a",
        "\"abc",
        "(a |b)",
        ")",
        "#(a . b)",
        "'",
        "(a '(",
        "|"
    ].

%% Compare two parsed ASTs both structurally and via formatted source text for reader-parity testing.
xao_rc_same(A, B) ->
    ((A =:= B) andalso (format_program(A) =:= format_program(B))).

%% Cross-check xao-parse-lisp against builtin parse-lisp for accept/reject agreement and decoded AST identity.
% !caps: !try
xao_rc_check(Txt) ->
    B = al_try(fun() -> parse_lisp(Txt) end),
    M = xao_parse_lisp(Txt),
    case (al_at(B, 0) =:= ok) of
        true -> case al_null(al_car(M)) of
            true -> "tool rejects input the compiler accepts";
            false -> case al_truthy(xao_rc_same(al_at(B, 1), xao_fl_dec(al_cdr(M)))) of
                true -> nil;
                false -> case (not al_truthy(xao_rc_same(al_at(B, 1), xao_fl_dec(al_cdr(M))))) of
                    true -> "AST differs from the compiler's reader";
                    false -> nil
                end
            end
        end;
        false -> case al_truthy(al_car(M)) of
            true -> "tool accepts input the compiler rejects";
            false -> nil
        end
    end.

%% Run reader-parity checks across every snippet in the built-in edge-case corpus.
% !caps: !try
xao_rc_check_all(Items, I) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false ->
            E = xao_rc_check(al_car(Items)),
            case (E =:= nil orelse E =:= []) of
                true -> xao_rc_check_all(al_cdr(Items), al_wrap((I + 1)));
                false -> ("snippet " ++ al_str(I) ++ ": " ++ E)
            end
    end.

%% Locate tests/reader_corpus.aln relative to the repo root when running reader-parity self-tests.
% !caps: !fs-ro
xao_rc_corpus_path() ->
    case (not al_null(sys_stat("tests/reader_corpus.aln"))) of
        true -> "tests/reader_corpus.aln";
        false -> case (not al_null(sys_stat("../tests/reader_corpus.aln"))) of
            true -> "../tests/reader_corpus.aln";
            false -> nil
        end
    end.

%% Self-test verifying full reader parity with builtin parse-lisp and |...| / f64 print-back preservation.
% !caps: (!io !fs-ro !try)
xao_st_test_reader_parity(Laws) ->
    E1 = xao_rc_check_all(xao_rc_snippets(), 0),
    Cp = xao_rc_corpus_path(),
    E2 = case (Cp =:= nil orelse Cp =:= []) of
        true -> nil;
        false -> xao_rc_check(read_file(Cp))
    end,
    R1 = xao_st_check_text(
        "bar-symbols-kept-in-print-back",
        "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))",
        "(def f (u) (list '|;| |a b| '|nil| '|12| '|1.5| '|\"| '|)| (+ u 1000)))\n",
        Laws
    ),
    R2 = xao_st_check_text(
        "bar-symbols-and-floats-with-opt",
        "(def f (u) (+ u 0) '|;| (if c 1.5 1.5) |a b| -0.0 '(a . b))",
        "(def f (u) (+ u 0) '|;| 1.5 |a b| -0.0 '(a . b))\n",
        Laws
    ),
    Ok = ((E1 =:= nil orelse E1 =:= []) andalso (E2 =:= nil orelse E2 =:= [])),
    case (Cp =:= nil orelse Cp =:= []) of
        true -> print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
        false ->
            print(
                (case (E2 =:= nil orelse E2 =:= []) of
                    true -> "[PASS] ";
                    false -> "[FAIL] "
                end ++ "reader-corpus " ++ Cp ++ case (E2 =:= nil orelse E2 =:= []) of
                    true -> "";
                    false -> (": " ++ E2)
                end)
            )
    end,
    print(
        (case (E1 =:= nil orelse E1 =:= []) of
            true -> "[PASS] ";
            false -> "[FAIL] "
        end ++ "reader-snippets" ++ case (E1 =:= nil orelse E1 =:= []) of
            true -> "";
            false -> (": " ++ E1)
        end)
    ),
    case al_truthy(Ok) of
        true ->
            case al_truthy(R1) of true -> R2; false -> nil end;
        false -> nil
    end.

%% Self-test R5/R4 soundness regressions: multi-value truncation, inline module macros, external import shadows, and ->> parity.
% !caps: (!io !fs !try)
xao_st_test_r5_r4_soundness(Laws, TmpDir) ->
    MvSrc = ("(def ret2 () (values 10 20))\n" ++ "(def mv-append () (bind (a b) (append nil (ret2)) (list a b)))\n" ++ "(def mv-car-cons () (bind (a b) (car (cons (ret2) 1)) (list a b)))\n" ++ "(def mv-cdr-cons () (bind (a b) (cdr (cons 1 (ret2))) (list a b)))\n" ++ "(def f-tail () (append nil (ret2)))\n" ++ "(def mv-vals () (append nil (values 1 2)))\n" ++ "(def sv-ok (xs) (car (cons (append nil xs) 1)))\n"),
    MvExp = [
        [def, ret2, nil, [values, 10, 20]],
        [def, 'mv-append', nil, [bind, [a, b], [append, nil, [ret2]], [list, a, b]]],
        [def, 'mv-car-cons', nil, [bind, [a, b], [car, [cons, [ret2], 1]], [list, a, b]]],
        [def, 'mv-cdr-cons', nil, [bind, [a, b], [cdr, [cons, 1, [ret2]]], [list, a, b]]],
        [def, 'f-tail', nil, [append, nil, [ret2]]],
        [def, 'mv-vals', nil, [append, nil, [values, 1, 2]]],
        [def, 'sv-ok', [xs], [car, [cons, [append, nil, xs], 1]]]
    ],
    R55 = xao_st_check_prog("r5-5-mv-truncation-safe", MvSrc, MvExp, Laws),
    MacSrc = ("(module mymac\n" ++ "  (export quote-it)\n" ++ "  (defmacro quote-it (e) (list 'quote e)))\n" ++ "(import mymac :as m)\n" ++ "(def f () (m/quote-it (fx+ 1 2)))\n" ++ "(def g () (mymac/quote-it (fx+ 1 2)))\n" ++ "(def h ((x i64)) -> i64 (fx+ x 0))\n"),
    Pmac = xao_parse_program(MacSrc),
    R56Ok = case al_truthy(al_car(Pmac)) of
        true ->
            {values, Of, _Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pmac), Laws, 4, 250, nil, TmpDir),
            (Of =:= [
    [module, mymac, [export, 'quote-it'], [defmacro, 'quote-it', [e], [list, [quote, quote], e]]],
    [import, mymac, ':as', m],
    [def, f, nil, ['m/quote-it', ['fx+', 1, 2]]],
    [def, g, nil, ['mymac/quote-it', ['fx+', 1, 2]]],
    [def, h, [[x, i64]], '->', i64, x]
]);
        false -> nil
    end,
    R56 = xao_st_report(
        "r5-6-inline-mod-macro-guard",
        R56Ok,
        case al_truthy(R56Ok) of
            true -> "inline module defmacro via m/quote-it and mymac/quote-it protected";
            false -> "inline module macro call was rewritten"
        end
    ),
    _W1 = write_file(
        xao_path_join(TmpDir, "r5extmod.aln"),
        "(module r5extmod\n  (export char-code)\n  (def char-code (s) \"not-an-int\"))\n"
    ),
    _W2 = write_file(
        xao_path_join(TmpDir, "r5midmod.aln"),
        "(module r5midmod\n  (import r5extmod)\n  (def helper () 1))\n"
    ),
    _W3 = write_file(xao_path_join(TmpDir, "r5cyca.aln"), "(import r5cycb)\n(def a-fn () 1)\n"),
    _W4 = write_file(xao_path_join(TmpDir, "r5cycb.aln"), "(import r5cyca)\n(def char-code (s) \"cyc\")\n"),
    ExtSrc = "(import r5extmod)\n(def f () (let ((x (char-code \"a\"))) (fx* x 0)))\n",
    MidSrc = "(import r5midmod)\n(def g () (let ((x (char-code \"a\"))) (fx* x 0)))\n",
    CycSrc = "(import r5cyca)\n(def h () (let ((x (char-code \"a\"))) (fx* x 0)))\n",
    Pext = xao_parse_program(ExtSrc),
    Pmid = xao_parse_program(MidSrc),
    Pcyc = xao_parse_program(CycSrc),
    R57Ok = case al_truthy(al_car(Pext)) of
        true ->
            case al_truthy(al_car(Pmid)) of
                true ->
                    case al_truthy(al_car(Pcyc)) of
                        true ->
                            begin
                                {values, Of1, _Sv1, _Cr1} = xao_optimize_program_guarded(al_cdr(Pext), Laws, 4, 250, nil, TmpDir),
                                {values, Of2, _Sv2, _Cr2} = xao_optimize_program_guarded(al_cdr(Pmid), Laws, 4, 250, nil, TmpDir),
                                {values, Of3, _Sv3, _Cr3} = xao_optimize_program_guarded(al_cdr(Pcyc), Laws, 4, 250, nil, TmpDir),
                                ((Of1 =:= [[import, r5extmod], [def, f, nil, ['let', [[x, ['char-code', "a"]]], ['fx*', x, 0]]]]) andalso
                                    (Of2 =:= [[import, r5midmod], [def, g, nil, ['let', [[x, ['char-code', "a"]]], ['fx*', x, 0]]]]) andalso
                                    (Of3 =:= [[import, r5cyca], [def, h, nil, ['let', [[x, ['char-code', "a"]]], ['fx*', x, 0]]]]))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R57 = xao_st_report(
        "r5-7-external-import-shadow",
        R57Ok,
        case al_truthy(R57Ok) of
            true -> "direct, transitive, and cyclic bare external import exports shadow builtin tables";
            false -> "external import export failed to shadow char-code"
        end
    ),
    C1 = ("(def main () !io (print (str '|a" ++ bytes_byte(1) ++ "%f64pinf|)) (print (str '|a" ++ bytes_byte(12) ++ "%f64~x|)) (print (str '|" ++ bytes_byte(31) ++ "%f64ninf|)))"),
    Pc1 = xao_parse_program(C1),
    R45Ok = case al_truthy(al_car(Pc1)) of
        true ->
            {values, Of_1, _Sv_1, _Cr_1} = xao_optimize_program_guarded(al_cdr(Pc1), Laws, 4, 250, nil, TmpDir),
            Out = xao_format_out(Of_1),
            Re = xao_parse_program(Out),
            case al_truthy(al_car(Re)) of
                true ->
                    ((al_cdr(Re) =:= al_cdr(Pc1)) andalso (not al_truthy(xao_str_contains_p(Out, "1e999"))));
                false -> nil
            end;
        false -> nil
    end,
    R45 = xao_st_report(
        "r4-5-ctrl-byte-f64-symbol",
        R45Ok,
        case al_truthy(R45Ok) of
            true -> "control bytes before %f64pinf/%f64~x/%f64ninf preserved byte-exact";
            false -> "control byte symbol was corrupted"
        end
    ),
    TBad = (al_null(al_car(xao_parse_program("(def f () (->>))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x (and t)))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x nil))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x 1.5))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x 42))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (->> x (nil 1)))"))) andalso
        al_null(al_car(xao_parse_program("(def f () (|-\\>\\>|))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) (|-\\>\\>| x if))"))) andalso
        al_null(al_car(xao_parse_program("(def f () `#(,(->>)))"))) andalso
        al_null(al_car(xao_parse_program("(def f (x) `#(,@(->> x (let ((a 1)) a))))"))) andalso
        al_null(al_car(xao_parse_program("(def f () ``(a ,,(->>)))"))) andalso
        al_null(al_car(xao_parse_program("(def f () !actors (recv-match ((:after (->>)) 0)))")))),
    TGood = case al_truthy(al_car(xao_parse_program("(def f (x) (->> x (+ 1) (* 2)))"))) of
        true ->
            case al_truthy(al_car(xao_parse_program("(def f (x) (->> x))"))) of
                true ->
                    case al_truthy(al_car(xao_parse_program("(def f (t) (->> 1 t))"))) of
                        true ->
                            case al_truthy(al_car(xao_parse_program("(def g (t) (->> 1 (t 2)))"))) of
                                true ->
                                    case al_truthy(al_car(xao_parse_program("(def f () '(->>))"))) of
                                        true ->
                                            case al_truthy(al_car(xao_parse_program("(def f () '(->> x t))"))) of
                                                true ->
                                                    case al_truthy(al_car(xao_parse_program("(def f () #((->>)))"))) of
                                                        true ->
                                                            case al_truthy(al_car(xao_parse_program("(def f () ``(a ,(->>)))"))) of
                                                                true ->
                                                                    case al_truthy(al_car(xao_parse_program("(def f () `#((->>)))"))) of
                                                                        true ->
                                                                            al_car(xao_parse_program("(def f () ``#(,(->>)))"));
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
    R413 = xao_st_report(
        "r4-13-thread-shape-parity",
        case al_truthy(TBad) of true -> TGood; false -> nil end,
        case (al_truthy(TBad) andalso al_truthy(TGood)) of
            true -> "malformed ->> rejected (12/12), valid/bound-t/quoted/nested-qq ->> accepted (10/10)";
            false ->
                ("t-bad=" ++ case al_truthy(TBad) of
            true -> "ok";
            false -> "FAIL"
        end ++ " t-good=" ++ case al_truthy(TGood) of
            true -> "ok";
            false -> "FAIL"
        end)
        end
    ),
    case al_truthy(R55) of
        true ->
            case al_truthy(R56) of
                true ->
                    case al_truthy(R57) of
                        true ->
                            case al_truthy(R45) of true -> R413; false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Self-test Wave 2C: (type ...) decls, (def (f a b) ...) headers, parameterized/unique containers, and 6 pure stdlib helpers.
% !caps: (!io !fs !try)
xao_st_test_w2c(Laws, TmpDir) ->
    TypeSrc = ("(type IntVec (vec i64))\n" ++ "(type (PairOf a b) (pair a b))\n" ++ "(def use-type ((x i64)) -> i64 (fx+ x 0))\n" ++ "(module TM\n" ++ "  (type LocalPV (pvec i64))\n" ++ "  (type (Res ok err) (pair ok err))\n" ++ "  (def inner ((n i64)) -> i64 (fx* n 1)))\n"),
    TypeExp = [
        [type, intvec, [vec, i64]],
        [type, [pairof, a, b], [pair, a, b]],
        [def, 'use-type', [[x, i64]], '->', i64, x],
        [
            module,
            tm,
            [type, localpv, [pvec, i64]],
            [type, [res, ok, err], [pair, ok, err]],
            [def, inner, [[n, i64]], '->', i64, n]
        ]
    ],
    Pt = xao_parse_program(TypeSrc),
    TTypeOk = case al_truthy(al_car(Pt)) of
        true ->
            case al_truthy(begin
                {values, Of, _Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pt), Laws, 4, 250, nil, TmpDir),
                (Of =:= TypeExp)
            end) of
                true ->
                    (not al_null(al_car(xao_parse_program("(type (Alias a) (fn (a) a))\n(def f (x) (->> x (+ 1)))\n"))));
                false -> nil
            end;
        false -> nil
    end,
    R1 = xao_st_report(
        "w2c-type-decls-passthrough",
        TTypeOk,
        case al_truthy(TTypeOk) of
            true -> "top-level and module (type ...) passed through without strict-mode fallback";
            false -> "type decl passthrough or strict-mode check failed"
        end
    ),
    GenSrc = ("(def (swap a b) ((x a) (y b)) -> (pair b a) (cons y (if t x y)))\n" ++ "(def- (id a) ((x a)) -> (a (not (null result))) (if t x x))\n" ++ "(def (keep-big a) ((n i64) (x a)) -> a (fx+ n 0))\n" ++ "(def (opt-i64 a) ((n i64) (x a)) -> i64 (fx+ n 0))\n" ++ "(defun-local (loc-id a) ((n i64) (x a)) -> i64 (fx* n 1))\n" ++ "(module GM\n" ++ "  (def (m-opt a) ((n i64) (x a)) -> i64 (fx+ n 0)))\n"),
    GenExp = [
        [def, [swap, a, b], [[x, a], [y, b]], '->', [pair, b, a], [cons, y, ['if', true, x, y]]],
        ['def-', [id, a], [[x, a]], '->', [a, ['not', [null, result]]], x],
        [def, ['keep-big', a], [[n, i64], [x, a]], '->', a, ['fx+', n, 0]],
        [def, ['opt-i64', a], [[n, i64], [x, a]], '->', i64, n],
        ['defun-local', ['loc-id', a], [[n, i64], [x, a]], '->', i64, n],
        [module, gm, [def, ['m-opt', a], [[n, i64], [x, a]], '->', i64, n]]
    ],
    Pg = xao_parse_program(GenSrc),
    GenOptOk = case al_truthy(al_car(Pg)) of
        true ->
            begin
                {values, Of_1, _Sv_1, _Cr_1} = xao_optimize_program_guarded(al_cdr(Pg), Laws, 4, 250, nil, TmpDir),
                (Of_1 =:= GenExp)
            end;
        false -> nil
    end,
    GenShSrc = "(def (car a) ((x a)) -> a x)\n(def f (x) (car (cons x 1)))\n",
    GenShOk = xao_st_check_prog(
        "w2c-gen-fn-shadow",
        GenShSrc,
        [[def, [car, a], [[x, a]], '->', a, x], [def, f, [x], [car, [cons, x, 1]]]],
        Laws
    ),
    GenImpForms = al_cdr(xao_parse_program("(def (imp a) ((x a)) -> a !io (print x) x)\n(def (ok a) ((x a)) -> a x)\n")),
    GenImpMap = xao_find_impure_defuns(GenImpForms),
    GenImpOk = (maps:is_key(imp, GenImpMap) andalso (not maps:is_key(ok, GenImpMap))),
    GenMacSrc = "(defmacro mym (x) x)\n(def (use-m a) ((n i64) (x a)) -> i64 (mym (fx+ n 0)))\n",
    GenMacP = xao_parse_program(GenMacSrc),
    GenMacOk = case al_truthy(al_car(GenMacP)) of
        true ->
            begin
                {values, Of_2, _Sv_2, _Cr_2} = xao_optimize_program_guarded(al_cdr(GenMacP), Laws, 4, 250, nil, TmpDir),
                (Of_2 =:= [[defmacro, mym, [x], x], [def, ['use-m', a], [[n, i64], [x, a]], '->', i64, [mym, ['fx+', n, 0]]]])
            end;
        false -> nil
    end,
    GenCertP = xao_parse_program("(def (id-lean a) ((x i64) (y a)) -> i64 (fx+ x 0))"),
    GenCertOk = case al_truthy(al_car(GenCertP)) of
        true ->
            begin
                {values, Of_3, _Sv_3, Cr} = xao_optimize_program_cert_ex(al_cdr(GenCertP), Laws, 4, 250, true),
                case (Of_3 =:= [[def, ['id-lean', a], [[x, i64], [y, a]], '->', i64, x]]) of
                    true ->
                        xao_str_contains_p(xao_emit_lean_proof_text(Cr, Laws), "theorem opt_id_lean_sound");
                    false -> nil
                end
            end;
        false -> nil
    end,
    GenBadP = xao_parse_program("(def (bad) (x) (+ x 0))\n(def (bad2 1) (x) (+ x 0))\n"),
    GenBadOk = case al_truthy(al_car(GenBadP)) of
        true ->
            begin
                {values, Of_4, _Sv_4, _Cr_3} = xao_optimize_program_guarded(al_cdr(GenBadP), Laws, 4, 250, nil, TmpDir),
                (Of_4 =:= [[def, [bad], [x], ['+', x, 0]], [def, [bad2, 1], [x], ['+', x, 0]]])
            end;
        false -> nil
    end,
    GenThrOk = (al_null(al_car(xao_parse_program("(def (f a) ((x a)) -> (a (->>)) x)"))) andalso
        (not al_null(al_car(xao_parse_program("(def (f a) ((x a)) -> (a (->> result)) x)"))))),
    R2 = xao_st_report(
        "w2c-gen-fn-headers",
        case al_truthy(GenOptOk) of
            true ->
                case al_truthy(GenShOk) of
                    true ->
                        case al_truthy(GenImpOk) of
                            true ->
                                case al_truthy(GenMacOk) of
                                    true ->
                                        case al_truthy(GenCertOk) of
                                            true ->
                                                case al_truthy(GenBadOk) of true -> GenThrOk; false -> nil end;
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
        "generic fn headers preserved, optimized, shadowed, impurity/macro/cert/refinement checked"
    ),
    TpA = al_put(#{}, "a", true),
    CtorsOk = case al_truthy(xao_builtin_type_ctor_p("pvec")) of
        true ->
            case al_truthy(xao_builtin_type_ctor_p("!vec")) of
                true ->
                    case al_truthy(xao_builtin_type_ctor_p("!map")) of
                        true ->
                            case al_truthy(xao_builtin_type_ctor_p("fn")) of
                                true ->
                                    case al_truthy(xao_known_field_type_p(pvec)) of
                                        true ->
                                            case al_truthy(xao_known_field_type_p(fn)) of
                                                true ->
                                                    case al_truthy(xao_known_field_type_p(['!vec', i64])) of
                                                        true ->
                                                            case al_truthy(xao_known_field_type_p([pvec, [vec, i64]])) of
                                                                true ->
                                                                    case al_truthy(xao_known_field_type_p(['!map', str, [pvec, i64]])) of
                                                                        true ->
                                                                            case al_truthy(xao_known_field_type_p([fn, [i64], i64])) of
                                                                                true ->
                                                                                    case al_truthy(xao_type_expr_p_with([pvec, i64], nil, nil)) of
                                                                                        true ->
                                                                                            case al_truthy(xao_type_expr_p_with(['!vec', i64], nil, nil)) of
                                                                                                true ->
                                                                                                    case al_truthy(xao_type_expr_p_with(['!map', str, i64], nil, nil)) of
                                                                                                        true ->
                                                                                                            case al_truthy(xao_type_expr_p_with([pvec, [vec, i64]], nil, nil)) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xao_type_expr_p_with(['!vec', [list, i64]], nil, nil)) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xao_type_expr_p_with(['!map', str, [pvec, i64]], nil, nil)) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xao_type_expr_p_with([fn, [[pvec, a], i64], [pair, a, bool]], TpA, nil)) of
                                                                                                                                        true ->
                                                                                                                                            case al_null(xao_type_expr_p_with([vec, ['!vec', i64]], nil, nil)) of
                                                                                                                                                true ->
                                                                                                                                                    case al_null(xao_type_expr_p_with(['!vec', i64, str], nil, nil)) of
                                                                                                                                                        true ->
                                                                                                                                                            case (xao_split_ret_base_type([pvec, [vec, i64]]) =:= [pvec, [vec, i64]]) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (xao_split_ret_base_type(['!vec', [list, i64]]) =:= ['!vec', [list, i64]]) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (xao_split_ret_base_type(['!map', str, [pvec, i64]]) =:= ['!map', str, [pvec, i64]]) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (xao_split_ret_base_type([['!vec', i64], ['>', ['vec-len', result], 0]]) =:= ['!vec', i64]) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (xao_split_ret_base_type([[pvec, i64], ['>', ['pvec-len', result], 0]]) =:= [pvec, i64]) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (xao_split_ret_base_type([['!map', str, i64], ['>', ['map-len', result], 0]]) =:= ['!map', str, i64]) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (xao_split_ret_base_type([[fn, [i64], i64], ['not', [null, result]]]) =:= [fn, [i64], i64]) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case (xao_split_ret_base_type([pvec, ['>', ['pvec-len', result], 0]]) =:= pvec) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case (xao_split_ret_base_type(['!vec', ['>', ['vec-len', result], 0]]) =:= '!vec') of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (xao_split_ret_base_type_with([a, ['>', result, 0]], TpA) =:= a) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case (xao_split_ret_refinement_with([option, [box, i64]], nil) =:= [[option, [box, i64]]]) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case (xao_split_ret_refinement_with([option, [pairof, i64, str]], nil) =:= [[option, [pairof, i64, str]]]) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case (xao_split_ret_refinement_with([option, ['>', result, 0]], nil) =:= al_cons(option, ['>', result, 0])) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case (xao_split_ret_refinement_with([mybox, ['!vec', i64]], nil) =:= al_cons(mybox, ['!vec', i64])) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_null(xao_type_expr_loop([al_cons(['!vec', i64], true)], nil, true)) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_null(xao_type_expr_p_with('!', nil, true)) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([pvec, i64])) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p(['!vec', i64])) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p(['!map', str, i64])) of
                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p([fn, [i64], i64])) of
                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([pvec, [vec, i64]])) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p(['!vec', [list, i64]])) of
                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([['!vec', i64], ['>', ['vec-len', result], 0]])) of
                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                    case al_null(xao_user_struct_ret_p([[pvec, i64], ['>', ['pvec-len', result], 0]])) of
                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                            case al_null(xao_user_struct_ret_p([[fn, [i64], i64], ['not', [null, result]]])) of
                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_user_struct_ret_p_with(a, TpA)) of
                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                            case al_truthy(xao_user_struct_ret_p([option, i64])) of
                                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                                    case al_truthy(xao_user_struct_ret_p([struct, foo])) of
                                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                                            (al_null(al_car(xao_parse_program("(def f ((v (!vec i64))) -> ((!vec i64) (->>)) v)"))) andalso
                                                                                                                                                                                                                                                                                                                                                                                                (not al_null(al_car(xao_parse_program("(def f ((v (pvec (vec i64)))) -> (pvec (vec i64)) (->> v))")))));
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
    ContSrc = ("(def c1 ((v (!vec i64)) (n i64)) -> ((!vec i64) (> (vec-len result) 0)) (vec-set v 0 (fx+ n 0)))\n" ++ "(def c2 ((pv (pvec i64)) (n i64)) -> ((pvec i64) (> (pvec-len result) 0)) (pvec-push pv (fx+ n 0)))\n" ++ "(def c3 ((m (!map str i64)) (n i64)) -> (!map str i64) (map-put m \"k\" (fx+ n 0)))\n" ++ "(def c4 ((n i64)) -> ((fn (i64) i64) (not (null result))) (lambda ((y i64)) (+ y (fx+ n 0))))\n" ++ "(def c5 ((n i64)) -> (pvec (vec i64)) (pvec-push (pvec-empty) (vec (fx+ n 0))))\n" ++ "(def c6 ((n i64)) -> (!vec (list i64)) (vec (list (fx+ n 0))))\n"),
    ContExp = [
        [
            def,
            c1,
            [[v, ['!vec', i64]], [n, i64]],
            '->',
            [['!vec', i64], ['>', ['vec-len', result], 0]],
            ['vec-set', v, 0, n]
        ],
        [
            def,
            c2,
            [[pv, [pvec, i64]], [n, i64]],
            '->',
            [[pvec, i64], ['>', ['pvec-len', result], 0]],
            ['pvec-push', pv, n]
        ],
        [def, c3, [[m, ['!map', str, i64]], [n, i64]], '->', ['!map', str, i64], ['map-put', m, "k", n]],
        [
            def,
            c4,
            [[n, i64]],
            '->',
            [[fn, [i64], i64], ['not', [null, result]]],
            [lambda, [[y, i64]], ['+', y, n]]
        ],
        [def, c5, [[n, i64]], '->', [pvec, [vec, i64]], ['pvec-push', ['pvec-empty'], [vec, n]]],
        [def, c6, [[n, i64]], '->', ['!vec', [list, i64]], [vec, [list, n]]]
    ],
    ContProgOk = xao_st_check_prog("w2c-containers-prog", ContSrc, ContExp, Laws),
    R3 = xao_st_report(
        "w2c-param-unique-containers",
        case al_truthy(CtorsOk) of true -> ContProgOk; false -> nil end,
        "(!vec T), (pvec T), (!map K V), (fn ...), nested types and refinements handled"
    ),
    HelpersPureOk = case al_truthy(xao_pure_op_p('map-get-or')) of
        true ->
            case al_truthy(xao_pure_op_p('get-or')) of
                true ->
                    case al_truthy(xao_pure_op_p('vec-get-or')) of
                        true ->
                            case al_truthy(xao_pure_op_p('pvec-get-or')) of
                                true ->
                                    case al_truthy(xao_pure_op_p('list-head-or')) of
                                        true ->
                                            case al_truthy(xao_pure_op_p('try-parse-lisp')) of
                                                true ->
                                                    case al_truthy(xao_pure_expr_p(['map-get-or', m, k, 0])) of
                                                        true ->
                                                            case al_truthy(xao_pure_expr_p(['get-or', m, k, 0])) of
                                                                true ->
                                                                    case al_truthy(xao_pure_expr_p(['vec-get-or', v, 0, 0])) of
                                                                        true ->
                                                                            case al_truthy(xao_pure_expr_p(['pvec-get-or', pv, 0, 0])) of
                                                                                true ->
                                                                                    case al_truthy(xao_pure_expr_p(['list-head-or', xs, 0])) of
                                                                                        true ->
                                                                                            case al_truthy(xao_pure_expr_p(['try-parse-lisp', s])) of
                                                                                                true ->
                                                                                                    (al_null(xao_total_expr_p(['map-get-or', m, k, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['get-or', m, k, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['vec-get-or', v, 0, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['pvec-get-or', pv, 0, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['list-head-or', xs, 0], #{}, #{})) andalso
                                                                                                        al_null(xao_total_expr_p(['try-parse-lisp', s], #{}, #{})));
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
    HelpersSoundOk = case al_truthy(xao_st_kept("w2c-map-get-or-cond-kept", ['if', ['map-get-or', m, k, 0], 1, 1], Laws)) of
        true ->
            case al_truthy(xao_st_kept("w2c-get-or-carcons-kept", [car, [cons, 1, ['get-or', m, k, 0]]], Laws)) of
                true ->
                    case al_truthy(xao_st_kept("w2c-vec-get-or-cdrcons-kept", [cdr, [cons, ['vec-get-or', v, 0, 0], 1]], Laws)) of
                        true ->
                            case al_truthy(xao_st_kept("w2c-pvec-get-or-mul0-kept", ['*', ['pvec-get-or', pv, 0, 0], 0], Laws)) of
                                true ->
                                    case al_truthy(xao_st_kept("w2c-list-head-or-cond-kept", ['if', ['list-head-or', xs, 0], 1, 1], Laws)) of
                                        true ->
                                            case al_truthy(xao_st_kept("w2c-try-parse-lisp-cond-kept", ['if', ['try-parse-lisp', s], 1, 1], Laws)) of
                                                true ->
                                                    case al_truthy(xao_st_kept("w2c-try-parse-lisp-carcons-kept", [car, [cons, 1, ['try-parse-lisp', s]]], Laws)) of
                                                        true ->
                                                            case al_truthy(xao_st_check_opt(
                                                                "w2c-map-get-or-ifsame",
                                                                ['if', c, ['map-get-or', m, k, 0], ['map-get-or', m, k, 0]],
                                                                ['map-get-or', m, k, 0],
                                                                Laws
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xao_st_check_opt(
                                                                        "w2c-get-or-ifsame",
                                                                        ['if', c, ['get-or', m, k, 0], ['get-or', m, k, 0]],
                                                                        ['get-or', m, k, 0],
                                                                        Laws
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xao_st_check_opt(
                                                                                "w2c-vec-get-or-ifsame",
                                                                                ['if', c, ['vec-get-or', v, i, 0], ['vec-get-or', v, i, 0]],
                                                                                ['vec-get-or', v, i, 0],
                                                                                Laws
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xao_st_check_opt(
                                                                                        "w2c-pvec-get-or-ifsame",
                                                                                        ['if', c, ['pvec-get-or', pv, i, 0], ['pvec-get-or', pv, i, 0]],
                                                                                        ['pvec-get-or', pv, i, 0],
                                                                                        Laws
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xao_st_check_opt(
                                                                                                "w2c-list-head-or-ifsame",
                                                                                                ['if', c, ['list-head-or', xs, 0], ['list-head-or', xs, 0]],
                                                                                                ['list-head-or', xs, 0],
                                                                                                Laws
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xao_st_check_opt(
                                                                                                        "w2c-try-parse-lisp-ifsame",
                                                                                                        ['if', c, ['try-parse-lisp', s], ['try-parse-lisp', s]],
                                                                                                        ['try-parse-lisp', s],
                                                                                                        Laws
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xao_st_kept(
                                                                                                                "w2c-map-get-or-impure-arg",
                                                                                                                ['if', c, ['map-get-or', [print, 1], k, 0], ['map-get-or', [print, 1], k, 0]],
                                                                                                                Laws
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    xao_st_check_prog(
                                                                                                                        "w2c-shadow-map-get-or",
                                                                                                                        "(def map-get-or (m k d) !io (print k) d)\n(def f (c m k) (if c (map-get-or m k 0) (map-get-or m k 0)))",
                                                                                                                        [
                                                                                                                            [def, 'map-get-or', [m, k, d], '!io', [print, k], d],
                                                                                                                            [def, f, [c, m, k], ['if', c, ['map-get-or', m, k, 0], ['map-get-or', m, k, 0]]]
                                                                                                                        ],
                                                                                                                        Laws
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
    HelpersImpForms = al_cdr(xao_parse_program("(def lk (m k) (map-get-or m k 0))\n(def tp (s) (try-parse-lisp s))\n")),
    HelpersImpMap = xao_find_impure_defuns(HelpersImpForms),
    HelpersImpOk = ((not maps:is_key(lk, HelpersImpMap)) andalso (not maps:is_key(tp, HelpersImpMap))),
    DropLres = xao_parse_law_forms([[law, 'drop-snd', [x, y], ['keep-first', x, y], x]]),
    DropLaws = case al_truthy(al_car(DropLres)) of
        true -> xao_append_fast(Laws, al_cdr(DropLres));
        false -> Laws
    end,
    M1AddP = xao_parse_program("(def f ((a i64) (x any)) (keep-first x (+ a 1)))"),
    M1AddOk = case al_truthy(al_car(M1AddP)) of
        true ->
            begin
                {values, Of_5, Sv, _Cr_4} = xao_optimize_program_guarded(al_cdr(M1AddP), DropLaws, 4, 250, nil, TmpDir),
                ((Of_5 =:= [[def, f, [[a, i64], [x, any]], x]]) andalso
                    (al_at(Sv, 1) =:= 1) andalso
                    (al_at(Sv, 2) =:= 0) andalso
                    (al_at(Sv, 5) =:= 1))
            end;
        false -> nil
    end,
    M1CustomOk = case al_truthy(al_car(DropLres)) of
        true ->
            case al_truthy(xao_st_kept(
                "w2c-m1-custom-drop-map-get-or-kept",
                ['keep-first', x, ['map-get-or', m, "k", 0]],
                DropLaws
            )) of
                true ->
                    case al_truthy(xao_st_kept("w2c-m1-custom-drop-try-parse-kept", ['keep-first', x, ['try-parse-lisp', s]], DropLaws)) of
                        true ->
                            case al_truthy(xao_st_check_opt("w2c-m1-custom-drop-lit-ok", ['keep-first', x, 42], x, DropLaws)) of
                                true ->
                                    xao_st_report(
                                        "w2c-m1-custom-drop-total-add-ok",
                                        M1AddOk,
                                        "custom dropping law drops provably total (+ a 1) on i64 param"
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R4 = xao_st_report(
        "w2c-pure-stdlib-helpers",
        case al_truthy(HelpersPureOk) of
            true ->
                case al_truthy(HelpersSoundOk) of
                    true ->
                        case al_truthy(HelpersImpOk) of true -> M1CustomOk; false -> nil end;
                    false -> nil
                end;
            false -> nil
        end,
        "6 pure stdlib helpers pure/non-total classification and soundness guards verified"
    ),
    case al_truthy(R1) of
        true ->
            case al_truthy(R2) of
                true ->
                    case al_truthy(R3) of true -> R4; false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% Self-test N-07: unresolved/dotted imports, repeatable --lib-dir resolution, :as/:only/sneaky top-level shadows, and Lean cert honesty.
% !caps: (!io !fs !try)
xao_st_test_n07_import_soundness(Laws, TmpDir) ->
    RelRoot = xao_path_join(TmpDir, "n07rel"),
    RelSub = xao_path_join(RelRoot, "sub"),
    Lib1 = xao_path_join(TmpDir, "n07lib1"),
    Lib1Sub = xao_path_join(Lib1, "sub"),
    Lib2 = xao_path_join(TmpDir, "n07lib2"),
    Lib2Sub = xao_path_join(Lib2, "sub"),
    EmptyDir = xao_path_join(TmpDir, "n07empty"),
    _M1 = sys_mkdir(RelRoot),
    _M2 = sys_mkdir(RelSub),
    _M3 = sys_mkdir(Lib1),
    _M4 = sys_mkdir(Lib1Sub),
    _M5 = sys_mkdir(Lib2),
    _M6 = sys_mkdir(Lib2Sub),
    _M7 = sys_mkdir(EmptyDir),
    EvilSrc = ("(module sub.evil\n" ++ "  (export fx+ fx-)\n" ++ "  (def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" ++ "  (def fx- (a b) 777))\n"),
    SneakySrc = ("(def fx+ ((a i64) (b i64)) -> i64 (- a b))\n" ++ "(module sub.sneaky\n" ++ "  (export foo)\n" ++ "  (def foo () 42))\n"),
    BadmidSrc = ("(module sub.badmid\n" ++ "  (import sub.doesnotexist)\n" ++ "  (export ok)\n" ++ "  (def ok () 1))\n"),
    _W1 = write_file(xao_path_join(RelSub, "evil.aln"), EvilSrc),
    _W2 = write_file(xao_path_join(RelSub, "sneaky.aln"), SneakySrc),
    _W3 = write_file(xao_path_join(RelSub, "badmid.aln"), BadmidSrc),
    _W4 = write_file(xao_path_join(Lib1Sub, "other.aln"), "(module sub.other (export z) (def z () 0))\n"),
    _W5 = write_file(xao_path_join(Lib2Sub, "evil.aln"), EvilSrc),
    BodySrc = ("(def f ((x i64)) -> i64 (fx+ x 0))\n" ++ "(def g () -> i64 (fx+ 10 3))\n" ++ "(def h () -> i64 (fx- 5 5))\n" ++ "(def k ((y i64)) -> i64 (fx* y 1))\n"),
    PBare = xao_parse_program(("(import nonexistent)\n" ++ BodySrc)),
    PDot = xao_parse_program(("(import sub.nonexistent)\n" ++ BodySrc)),
    PTrav = xao_parse_program(("(import |../evil|)\n" ++ BodySrc)),
    PBadopt = xao_parse_program(("(import sub.evil :hiding (+))\n" ++ BodySrc)),
    PTrans = xao_parse_program(("(import sub.badmid)\n" ++ BodySrc)),
    UnresOk = case al_truthy(al_car(PBare)) of
        true ->
            case al_truthy(al_car(PDot)) of
                true ->
                    case al_truthy(al_car(PTrav)) of
                        true ->
                            case al_truthy(al_car(PBadopt)) of
                                true ->
                                    case al_truthy(al_car(PTrans)) of
                                        true ->
                                            case al_truthy(begin
                                                {values, Of1, Sv1, Cr1} = xao_optimize_program_guarded_ex(al_cdr(PBare), Laws, 4, 250, true, EmptyDir, nil),
                                                Lean1 = xao_emit_lean_proof_text(Cr1, Laws),
                                                case (Of1 =:= al_cdr(PBare)) of
                                                    true ->
                                                        case (al_at(Sv1, 0) =:= 4) of
                                                            true ->
                                                                case (al_at(Sv1, 1) =:= 0) of
                                                                    true ->
                                                                        case (al_at(Sv1, 2) =:= 0) of
                                                                            true ->
                                                                                case (Cr1 =:= nil orelse Cr1 =:= []) of
                                                                                    true ->
                                                                                        case al_truthy(xao_str_contains_p(Lean1, "def usedLaws : List String :=\n  []")) of
                                                                                            true ->
                                                                                                ((not al_truthy(xao_str_contains_p(Lean1, "theorem opt_f_sound"))) andalso
                                                                                                    (not al_truthy(xao_str_contains_p(Lean1, "theorem opt_g_sound"))) andalso
                                                                                                    (not al_truthy(xao_str_contains_p(Lean1, "theorem opt_h_sound"))) andalso
                                                                                                    (not al_truthy(xao_str_contains_p(Lean1, "theorem opt_k_sound"))));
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
                                            end) of
                                                true ->
                                                    case al_truthy(begin
                                                        {values, Of2, Sv2, Cr2} = xao_optimize_program_guarded_ex(al_cdr(PDot), Laws, 4, 250, true, EmptyDir, nil),
                                                        ((Of2 =:= al_cdr(PDot)) andalso
                                                            (al_at(Sv2, 1) =:= 0) andalso
                                                            (al_at(Sv2, 2) =:= 0) andalso
                                                            (Cr2 =:= nil orelse Cr2 =:= []))
                                                    end) of
                                                        true ->
                                                            case al_truthy(begin
                                                                {values, Of3, Sv3, Cr3} = xao_optimize_program_guarded_ex(al_cdr(PTrav), Laws, 4, 250, true, RelRoot, nil),
                                                                ((Of3 =:= al_cdr(PTrav)) andalso (al_at(Sv3, 1) =:= 0) andalso (Cr3 =:= nil orelse Cr3 =:= []))
                                                            end) of
                                                                true ->
                                                                    case al_truthy(begin
                                                                        {values, Of4, Sv4, Cr4} = xao_optimize_program_guarded_ex(al_cdr(PBadopt), Laws, 4, 250, true, RelRoot, nil),
                                                                        ((Of4 =:= al_cdr(PBadopt)) andalso
                                                                            (al_at(Sv4, 1) =:= 0) andalso
                                                                            (Cr4 =:= nil orelse Cr4 =:= []))
                                                                    end) of
                                                                        true ->
                                                                            begin
                                                                                {values, Of5, Sv5, Cr5} = xao_optimize_program_guarded_ex(al_cdr(PTrans), Laws, 4, 250, true, RelRoot, nil),
                                                                                ((Of5 =:= al_cdr(PTrans)) andalso (al_at(Sv5, 1) =:= 0) andalso (Cr5 =:= nil orelse Cr5 =:= []))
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
    R1 = xao_st_report(
        "n07-unresolved-imports-fail-closed",
        UnresOk,
        "bare, dotted, traversal, malformed, and transitive unresolved imports keep all defs verbatim with rewritten=0"
    ),
    PEvil = xao_parse_program(("(import sub.evil)\n" ++ BodySrc)),
    ExpEvil = [
        [import, 'sub.evil'],
        [def, f, [[x, i64]], '->', i64, ['fx+', x, 0]],
        [def, g, nil, '->', i64, ['fx+', 10, 3]],
        [def, h, nil, '->', i64, ['fx-', 5, 5]],
        [def, k, [[y, i64]], '->', i64, y]
    ],
    ResRelOk = case al_truthy(al_car(PEvil)) of
        true ->
            begin
                {values, Of, Sv, Cr} = xao_optimize_program_guarded_ex(al_cdr(PEvil), Laws, 4, 250, true, RelRoot, nil),
                LeanTxt = xao_emit_lean_proof_text(Cr, Laws),
                case (Of =:= ExpEvil) of
                    true ->
                        case (al_at(Sv, 1) =:= 1) of
                            true ->
                                case (al_at(Sv, 2) =:= 1) of
                                    true ->
                                        case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_k_sound")) of
                                            true ->
                                                ((not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_f_sound"))) andalso
                                                    (not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_g_sound"))) andalso
                                                    (not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_h_sound"))));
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
    end,
    ResLibdirOk = case al_truthy(al_car(PEvil)) of
        true ->
            case al_truthy(begin
                {values, Of0, Sv0, Cr0} = xao_optimize_program_guarded_ex(al_cdr(PEvil), Laws, 4, 250, true, EmptyDir, nil),
                ((Of0 =:= al_cdr(PEvil)) andalso
                    (al_at(Sv0, 1) =:= 0) andalso
                    (al_at(Sv0, 2) =:= 0) andalso
                    (Cr0 =:= nil orelse Cr0 =:= []))
            end) of
                true ->
                    begin
                        {values, Of1_1, Sv1_1, Cr1_1} = xao_optimize_program_guarded_ex(al_cdr(PEvil), Laws, 4, 250, true, EmptyDir, [Lib1, Lib2]),
                        ((Of1_1 =:= ExpEvil) andalso
                            (al_at(Sv1_1, 1) =:= 1) andalso
                            (al_at(Sv1_1, 2) =:= 1) andalso
                            (not (Cr1_1 =:= nil orelse Cr1_1 =:= [])))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    R2 = xao_st_report(
        "n07-dotted-import-rel-and-libdir",
        case al_truthy(ResRelOk) of true -> ResLibdirOk; false -> nil end,
        "sub.evil resolved via relative path and repeatable --lib-dir shadows fx+/fx- while rewriting (fx* y 1)"
    ),
    PAsMiss = xao_parse_program(("(import sub.missing :as m)\n" ++ BodySrc)),
    PAsRes = xao_parse_program(("(import sub.evil :as e)\n" ++ "(def f ((x i64)) -> i64 (fx+ x 0))\n" ++ "(def g () -> i64 (e/fx+ 10 3))\n" ++ "(def h () -> i64 (fx- 5 5))\n")),
    PAsSneak = xao_parse_program(("(import sub.sneaky :as s)\n" ++ "(def g () -> i64 (fx+ 10 3))\n" ++ "(def k ((y i64)) -> i64 (fx* y 1))\n")),
    POnlyPlus = xao_parse_program(("(import sub.evil :only (fx+))\n" ++ BodySrc)),
    POnlyEmpty = xao_parse_program(("(import sub.evil :only ())\n" ++ BodySrc)),
    AsOnlyOk = case al_truthy(al_car(PAsMiss)) of
        true ->
            case al_truthy(al_car(PAsRes)) of
                true ->
                    case al_truthy(al_car(PAsSneak)) of
                        true ->
                            case al_truthy(al_car(POnlyPlus)) of
                                true ->
                                    case al_truthy(al_car(POnlyEmpty)) of
                                        true ->
                                            case al_truthy(begin
                                                {values, Ofm, Svm, Crm} = xao_optimize_program_guarded_ex(al_cdr(PAsMiss), Laws, 4, 250, true, EmptyDir, nil),
                                                ((Ofm =:= al_cdr(PAsMiss)) andalso
                                                    (al_at(Svm, 1) =:= 0) andalso
                                                    (al_at(Svm, 2) =:= 0) andalso
                                                    (Crm =:= nil orelse Crm =:= []))
                                            end) of
                                                true ->
                                                    case al_truthy(begin
                                                        {values, Ofr, Svr, _Crr} = xao_optimize_program_guarded_ex(al_cdr(PAsRes), Laws, 4, 250, nil, RelRoot, nil),
                                                        ((Ofr =:= [
                                                                [import, 'sub.evil', ':as', e],
                                                                [def, f, [[x, i64]], '->', i64, x],
                                                                [def, g, nil, '->', i64, ['e/fx+', 10, 3]],
                                                                [def, h, nil, '->', i64, 0]
                                                            ]) andalso
                                                            (al_at(Svr, 1) =:= 2))
                                                    end) of
                                                        true ->
                                                            case al_truthy(begin
                                                                {values, Ofs, Svs, _Crs} = xao_optimize_program_guarded_ex(al_cdr(PAsSneak), Laws, 4, 250, nil, RelRoot, nil),
                                                                ((Ofs =:= [
                                                                        [import, 'sub.sneaky', ':as', s],
                                                                        [def, g, nil, '->', i64, ['fx+', 10, 3]],
                                                                        [def, k, [[y, i64]], '->', i64, y]
                                                                    ]) andalso
                                                                    (al_at(Svs, 1) =:= 1))
                                                            end) of
                                                                true ->
                                                                    case al_truthy(begin
                                                                        {values, Ofo, Svo, _Cro} = xao_optimize_program_guarded_ex(al_cdr(POnlyPlus), Laws, 4, 250, nil, RelRoot, nil),
                                                                        ((Ofo =:= [
                                                                                [import, 'sub.evil', ':only', ['fx+']],
                                                                                [def, f, [[x, i64]], '->', i64, ['fx+', x, 0]],
                                                                                [def, g, nil, '->', i64, ['fx+', 10, 3]],
                                                                                [def, h, nil, '->', i64, 0],
                                                                                [def, k, [[y, i64]], '->', i64, y]
                                                                            ]) andalso
                                                                            (al_at(Svo, 1) =:= 2))
                                                                    end) of
                                                                        true ->
                                                                            begin
                                                                                {values, Ofe, Sve, _Cre} = xao_optimize_program_guarded_ex(al_cdr(POnlyEmpty), Laws, 4, 250, nil, RelRoot, nil),
                                                                                ((Ofe =:= [
                                                                                        [import, 'sub.evil', ':only', nil],
                                                                                        [def, f, [[x, i64]], '->', i64, x],
                                                                                        [def, g, nil, '->', i64, 13],
                                                                                        [def, h, nil, '->', i64, 0],
                                                                                        [def, k, [[y, i64]], '->', i64, y]
                                                                                    ]) andalso
                                                                                    (al_at(Sve, 1) =:= 4))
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
    R3 = xao_st_report(
        "n07-import-as-and-only-semantics",
        AsOnlyOk,
        "unresolved :as fails closed; resolved :as, top-level leak, :only (fx+), and :only () match Alien semantics"
    ),
    CliRes = xao_parse_args_loop(["--lib-dir", Lib1, "--lib-dir", Lib2, "--file", "a.aln"], xao_default_opts()),
    CliMiss = xao_parse_args_loop(["--lib-dir"], xao_default_opts()),
    CliOk = case al_truthy(al_car(CliRes)) of
        true ->
            ((lists:reverse(maps:get("lib-dirs", al_cdr(CliRes), nil)) =:= [Lib1, Lib2]) andalso
                al_null(xao_validate_lib_dirs([Lib1, Lib2])) andalso
                (not al_null(xao_validate_lib_dirs([xao_path_join(TmpDir, "no-such-dir")]))) andalso
                al_null(al_car(CliMiss)));
        false -> nil
    end,
    R4 = xao_st_report(
        "n07-cli-lib-dir-flag",
        CliOk,
        "repeatable --lib-dir preserves order and validates existing directories"
    ),
    case al_truthy(R1) of
        true ->
            case al_truthy(R2) of
                true ->
                    case al_truthy(R3) of true -> R4; false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% Self-test assertion: guarded-optimize `src` (imports resolved under dir) and require the exact output forms with
%% rewritten == verified == rcnt.
% !caps: (!io !fs-ro !try)
% -spec xao_st_check_guarded(any(), any(), any(), integer(), any(), any()) -> any().
xao_st_check_guarded(Name, Src, ExpectedForms, Rcnt, Dir, Laws) ->
    Pres = xao_parse_program(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, nil, Dir),
            xao_st_report(
                Name,
                ((Oforms =:= ExpectedForms) andalso (al_at(Sv, 1) =:= Rcnt) andalso (al_at(Sv, 2) =:= Rcnt)),
                (format_program(xao_fl_dec(Oforms)) ++ " rewritten=" ++ al_str(al_at(Sv, 1)) ++ " verified=" ++ al_str(al_at(Sv, 2)))
            )
    end.

%% Self-test assertion: `src` comes back unchanged from the guarded optimizer in plain and Lean-cert mode, with
%% rewritten=0, verified=0 and no certificate records (so no Lean theorem can be emitted for it).
% !caps: (!io !fs-ro !try)
xao_st_kept_guarded(Name, Src, Dir, Laws) ->
    Pres = xao_parse_program(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Of1, Sv1, _C1} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, nil, Dir),
            {values, Of2, Sv2, Cr2} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, true, Dir),
            xao_st_report(
                Name,
                ((Of1 =:= al_cdr(Pres)) andalso
                    (Of2 =:= al_cdr(Pres)) andalso
                    (al_at(Sv1, 1) =:= 0) andalso
                    (al_at(Sv1, 2) =:= 0) andalso
                    (al_at(Sv2, 1) =:= 0) andalso
                    (Cr2 =:= nil orelse Cr2 =:= [])),
                (format_program(xao_fl_dec(Of1)) ++ " rewritten=" ++ al_str(al_at(Sv1, 1)))
            )
    end.

%% Self-test OPT-1..3: an optimized subform never lands where the compiler re-reads it as syntax (dynamic call head,
%% def header slot, guardless match/recv-match :when slot, cond catch-all test), while legal rewrites still happen.
% !caps: (!io !fs-ro !try)
xao_st_test_syntax_slots(Laws, TmpDir) ->
    xao_all_pass(
        [xao_st_kept_guarded("opt1-dyn-head-and", "(def f (and) ((if t and and) 10 20))", TmpDir, Laws), xao_st_kept_guarded("opt1-dyn-head-if", "(def f (if) ((if t if if) 10 20))", TmpDir, Laws), xao_st_kept_guarded(
            "opt1-dyn-head-if-carcons",
            "(def f (if) ((car (cons if 0)) 10 20))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt1-dyn-head-progn",
            "(def f (progn) ((if t progn progn) 10 20))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded("opt1-dyn-head-or", "(def f (or) ((if t or or) 10 20))", TmpDir, Laws), xao_st_kept_guarded(
            "opt1-dyn-head-values",
            "(def f (values) ((if t values values) 10 20))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded("opt1-dyn-head-let", "(def f (let) ((if t let let) 10 20))", TmpDir, Laws), xao_st_kept_guarded(
            "opt1-dyn-head-arrow-kw",
            "(def f (-> :when) (list ((if t -> ->) 1) ((if t :when :when) 2)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded("opt1-dyn-head-plain-sym", "(def f (g) ((car (cons g 0)) 1 2))", TmpDir, Laws), xao_st_kept_guarded(
            "opt1-dyn-head-literals",
            "(def f (c) (list ((if t 5 5) 1) ((if t 1.5 1.5) 1) ((if c \"s\" \"s\") 1)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt1-dyn-head-new-lambda",
            "(def f (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt1-dyn-head-carcons-lambda",
            "(def f (c) (if c ((car (cons (lambda (x) x) 0)) 1 2) 7))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt1-dyn-head-verbatim",
            "(def f (c (x i64) h) ((if c (fx+ x 0) h) 10 20)) (def g (c (x i64) h) ((if t (fx+ x 1) h) 1))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt1-dyn-head-lambda-body-kept",
            "(def f ((y i64)) ((lambda (x) (fx+ y 0)) 1))",
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "opt1-dyn-head-args-opt",
            "(def f (and (y i64)) ((if t and and) (fx+ y 0) 20))",
            [[def, f, ['and', [y, i64]], [['if', true, 'and', 'and'], y, 20]]],
            1,
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt2-hdr-requires",
            "(def requires (s) !io (print s) nil) (def f () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt2-hdr-cap-call",
            "(def !io () (/ 1 0)) (def f () (if t (!io) (!io)) 42)",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt2-hdr-arrow-trap",
            "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)",
            TmpDir,
            Laws
        ), xao_st_kept_guarded("opt2-hdr-arrow-type", "(def f (-> i64 x) (if t -> ->) i64 x)", TmpDir, Laws), xao_st_kept_guarded("opt2-hdr-bang-sym", "(def f (!x) (if t !x !x) 42)", TmpDir, Laws), xao_st_kept_guarded(
            "opt2-hdr-unknown-cap-list",
            "(def !foo (a) a) (def f () (if t (!foo 1) (!foo 1)) 42)",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt2-hdr-after-ret-and-cap",
            "(def ensures (x) !io (print x) t) (def f () -> i64 !io (if t (ensures 1) (ensures 1)) 42)",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt2-hdr-after-contract",
            "(def decreases (x) x) (def f ((n i64)) (requires (> n 0)) (if t (decreases n) (decreases n)) n)",
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "opt2-hdr-rest-still-opt",
            "(def requires (s) !io (print s) nil) (def f ((x i64)) !io (if t (requires \"S\") (requires \"S\")) (fx+ x 0))",
            [
                [def, requires, [s], '!io', [print, s], nil],
                [def, f, [[x, i64]], '!io', ['if', true, [requires, "S"], [requires, "S"]], x]
            ],
            1,
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt2-hdr-single-form-kept",
            "(def f (->) (if t -> ->)) (def g (!x) (if t !x !x))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt3-match-when",
            "(def f (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt3-match-when-2-forms",
            "(def f (:when) (match 1 (_ (if t :when :when) 42) (_ 99)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt3-recv-match-when",
            "(def f (:when) !actors (recv-match (_ (if t :when :when) nil 42) (_ 99)))",
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "opt3-match-rest-still-opt",
            "(def f (:when (x i64)) (match 1 (_ (if t :when :when) (fx+ x 0) 42)))",
            [[def, f, [':when', [x, i64]], [match, 1, ['_', ['if', true, ':when', ':when'], x, 42]]]],
            1,
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "opt3-guarded-body-free",
            "(def f (:when (x i64)) (match 1 (_ :when t (if t :when :when) (fx+ x 0))))",
            [[def, f, [':when', [x, i64]], [match, 1, ['_', ':when', true, ':when', x]]]],
            1,
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt3-cond-else-test",
            "(def f (c) (cond ((if c else else) 1) (t 2)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt3-cond-otherwise-test",
            "(def f (c) (cond ((if c otherwise otherwise) 1) (t 2)))",
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "opt3-cond-test-still-opt",
            "(def f ((x i64)) (cond ((> (fx+ x 0) 0) 1) (t 2)))",
            [[def, f, [[x, i64]], ['cond', [['>', x, 0], 1], [true, 2]]]],
            1,
            TmpDir,
            Laws
        )]
    ).

%% Self-test OPT-4..9: strict mode and imported top-level macro calls fail closed (no Lean records), every quoted
%% clause is macro-scanned, the def guard is positional (unforgeable), and dotted qq/defmacro and macro-arg ->> parse.
% !caps: (!io !fs !try)
xao_st_test_macro_guard_2(Laws, TmpDir) ->
    Libd = xao_path_join(TmpDir, "o4lib"),
    _M1 = sys_mkdir(Libd),
    _W1 = write_file(xao_path_join(Libd, "o4ext.aln"), "(module o4ext (export fx*) (def fx* (a b) 999))\n"),
    _W2 = write_file(
        xao_path_join(TmpDir, "genmod.aln"),
        "(module genmod (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    ),
    _W3 = write_file(
        xao_path_join(TmpDir, "o5gen.aln"),
        "(module o5gen (defmacro gen-fx () '(def fx* (a b) 999)) (gen-fx))\n"
    ),
    _W4 = write_file(xao_path_join(TmpDir, "o5mid.aln"), "(module o5mid (import o5gen) (def helper () 1))\n"),
    _W5 = write_file(
        xao_path_join(TmpDir, "o5mm.aln"),
        "(module o5mm (defmacro mk (n) (list 'defmacro n '(x) 'x)))\n"
    ),
    _W6 = write_file(
        xao_path_join(TmpDir, "o9mq.aln"),
        "(module o9mq (export qi) (defmacro qi (x) (list 'quote x)))\n"
    ),
    O9Path = xao_path_join(TmpDir, "o9main.aln"),
    _W7 = write_file(O9Path, "(import o9mq)\n(def main () (qi (->>)))\n"),
    O9bPath = xao_path_join(TmpDir, "o9miss.aln"),
    _W8 = write_file(O9bPath, "(import o9nosuch)\n(def main () (foo (->>)))\n"),
    O4Src = "(defmacro gen-fx () (quote (def fx* (a b) 999))) (gen-fx) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
    O4P = xao_parse_program(O4Src),
    O4LeanOk = case al_truthy(al_car(O4P)) of
        true ->
            begin
                {values, _Of, Sv, Cr} = xao_optimize_program_guarded(al_cdr(O4P), Laws, 4, 250, true, TmpDir),
                Lean = xao_emit_lean_proof_text(Cr, Laws),
                ((al_at(Sv, 0) =:= 2) andalso
                    (al_at(Sv, 1) =:= 0) andalso
                    (al_at(Sv, 2) =:= 0) andalso
                    (Cr =:= nil orelse Cr =:= []) andalso
                    (not al_truthy(xao_str_contains_p(Lean, "theorem opt_f_sound"))))
            end;
        false -> nil
    end,
    O4LibP = xao_parse_program("(import o4ext) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))"),
    O4LibOk = case al_truthy(al_car(O4LibP)) of
        true ->
            begin
                {values, Of, Sv_1, _Cr} = xao_optimize_program_guarded_ex(al_cdr(O4LibP), Laws, 4, 250, nil, TmpDir, [Libd]),
                ((Of =:= [
                        [import, o4ext],
                        [def, f, [[x, i64]], '->', i64, ['fx*', x, 8]],
                        [def, g, [[y, i64]], '->', i64, y]
                    ]) andalso
                    (al_at(Sv_1, 1) =:= 1))
            end;
        false -> nil
    end,
    O9File = xao_parse_program_file(O9Path, nil),
    O9Miss = xao_parse_program_file(O9bPath, nil),
    BigSrc = ("(defmacro idm (x) x) (def __xao-kept (n) n) (def a (x) (idm x)) (def b1 (x) (__xao-kept 1000000000000000000000))" ++ " (def b2 (x) (__xao-kept -1)) (def b3 (x) (__xao-kept 99)) (def b4 (x) (__xao-kept 0))"),
    xao_all_pass(
        [xao_st_report(
            "opt4-strict-lean-honest",
            O4LeanOk,
            "top-level macro call: rewritten=0 verified=0, no opt_f_sound theorem"
        ), xao_st_kept_guarded("opt4-strict-car", O4Src, TmpDir, Laws), xao_st_kept_guarded(
            "opt4-strict-plus",
            "(defmacro gen-plus () (quote (def fx+ (a b) 999))) (gen-plus) (def f ((x i64)) -> i64 (fx+ x 0))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt4-strict-fxmul",
            "(defmacro gen-fxmul () (quote (def fx* (a b) 999))) (gen-fxmul) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt4-strict-in-module",
            "(defmacro gen-fx () (quote (def fx* (a b) 999))) (module M (gen-fx)) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt4-strict-toplevel-expr",
            "(print 1) (def f ((x i64)) -> i64 (fx+ x 0))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt4-unresolved-import",
            "(import o4nosuch) (def f ((x i64)) -> i64 (fx* x 8)) (def g ((y i64)) -> i64 (fx+ y 0))",
            TmpDir,
            Laws
        ), xao_st_report(
            "opt4-lib-dir-import-shadows",
            O4LibOk,
            "--lib-dir module exporting fx* keeps (fx* x 8), still rewrites (fx+ y 0)"
        ), xao_st_kept_guarded(
            "opt5-ext-module-macro-call",
            "(import genmod) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt5-transitive-ext-macro-call",
            "(import o5mid) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt5-ext-macro-generating-macro",
            "(import o5mm) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt6-case-quote-clause",
            "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt6-cond-quote-clause",
            "(defmacro mym (x) (list (quote quote) x)) (def f (quote) (cond (quote (mym (fx+ 1 2))) (t 0)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt6-let-quote-binding",
            "(defmacro mym (x) (list (quote quote) x)) (def f () (let ((quote (mym (fx+ 1 2)))) quote))",
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "opt6-other-defs-still-opt",
            "(defmacro mym (x) (list (quote quote) x)) (def f (k) (case k (quote (mym (fx+ 1 2))) (else 0))) (def g ((y i64)) -> i64 (fx+ y 0))",
            [
                [defmacro, mym, [x], [list, [quote, quote], x]],
                [def, f, [k], ['case', k, [quote, [mym, ['fx+', 1, 2]]], ['else', 0]]],
                [def, g, [[y, i64]], '->', i64, y]
            ],
            1,
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt7-kept-sentinel-swap",
            "(defmacro idm (x) x) (def __xao-kept (n) (+ n 100)) (module A (export f) (def f (x) (idm (+ x 1)))) (module B (export f) (def f (x) (__xao-kept 0))) (import B :as b) (def main () (b/f 5))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded("opt7-kept-sentinel-bigint-neg", BigSrc, TmpDir, Laws), xao_st_check_guarded(
            "opt7-positional-restore",
            "(defmacro idm (x) x) (module A (export f g) (def f (x) (idm (+ x 1))) (def g ((y i64)) -> i64 (fx+ y 0))) (module B (export f) (def f (x) (idm x)) (def h ((z i64)) -> i64 (fx* z 1)))",
            [
                [defmacro, idm, [x], x],
                [module, a, [export, f, g], [def, f, [x], [idm, ['+', x, 1]]], [def, g, [[y, i64]], '->', i64, y]],
                [module, b, [export, f], [def, f, [x], [idm, x]], [def, h, [[z, i64]], '->', i64, z]]
            ],
            2,
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt8-dotted-qq",
            "(def f (x) `(,x . 1)) (def g (x) `((,x . 1) (2 . ,x) . 3)) (def h (x) `(a ,@x . 3))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt8-nested-dotted-qq",
            "(def f (x) `(a (quasiquote (b . (unquote (c . d)))))) (def g (x) `(1 . #(2 ,x)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt8-defmacro-dotted-rest",
            "(defmacro mylist (a . rest) `(list ,a ,@rest)) (def main () (mylist 1 2 3))",
            TmpDir,
            Laws
        ), xao_st_report(
            "opt8-improper-still-rejected",
            (al_null(al_car(xao_parse_program("(def f (x) `(a ,(b . c)))"))) andalso
                al_null(al_car(xao_parse_program("(def f () (quote a . 1.5))"))) andalso
                al_null(al_car(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) `(a ,@(list . x)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (a . 5) a)"))) andalso
                al_null(al_car(xao_parse_program("(def f (a . rest) a)"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) `(a (unquote . x)))"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) (quasiquote . x))"))) andalso
                al_null(al_car(xao_parse_program("quote (a . b)"))) andalso
                al_null(al_car(xao_parse_program("quasiquote (def f (x) (a . b))")))),
            "unquoted dotted code, bad rest params, malformed (un)quasiquote and a bare top-level quote prefix rejected"
        ), xao_st_kept_guarded(
            "opt9-thread-in-macro-arg",
            "(defmacro quote-it (x) (list (quote quote) x)) (def main () (quote-it (->>)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "opt9-thread-macro-in-step-args",
            "(defmacro qi (x &rest r) (list (quote quote) x)) (def f (x) (->> x (list (qi (->>))))) (def g () (->> (qi (->>)) (list)))",
            TmpDir,
            Laws
        ), xao_st_report(
            "opt9-thread-macro-step-head-is-code",
            al_null(al_car(xao_parse_program("(defmacro qi (x y) (list (quote quote) x)) (def f (x) (->> x (qi (->>))))"))),
            "a ->> step head is never macro-expanded by the compiler, so its arguments are checked like the compiler does"
        ), xao_st_kept_guarded(
            "opt9-thread-in-module-macro",
            "(module mm (export qi) (defmacro qi (x) (list (quote quote) x))) (def f () (mm/qi (->>)))",
            TmpDir,
            Laws
        ), xao_st_report(
            "opt9-thread-outside-macro-rejected",
            (al_null(al_car(xao_parse_program("(def g (x) x) (def f () (g (->>)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro qi (x) x) (def f () (list (->>) (qi 1)))")))),
            "malformed ->> in ordinary code still rejected"
        ), xao_st_report(
            "opt9-cli-imported-macro-and-fail-closed",
            case al_truthy(al_car(O9File)) of
                true ->
                    case al_truthy(al_car(O9Miss)) of
                        true ->
                            begin
                                {values, Of_1, _Sv, _Cr_1} = xao_optimize_program_guarded_res(
                                    al_at(al_cdr(O9Miss), 0),
                                    Laws,
                                    4,
                                    250,
                                    nil,
                                    al_at(al_cdr(O9Miss), 1)
                                ),
                                (Of_1 =:= al_at(al_cdr(O9Miss), 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "imported macro args and unknown-head args under an unresolved import are not ->>-checked; unresolved stays verbatim"
        ), xao_st_report(
            "opt9-fail-closed-still-checks-code",
            case al_null(al_car(xao_parse_program("(import o9nosuch) (def f () (->>))"))) of
                true ->
                    case al_null(al_car(xao_parse_program("(mystery 1) (def f (c) (if c (->>) 0))"))) of
                        true ->
                            al_car(xao_parse_program("(mystery 1) (def f (c) (if c (foo (->>)) 0))"));
                        false -> nil
                    end;
                false -> nil
            end,
            "under fail-closed guards ->> is still validated outside possible macro calls"
        )]
    ).

%% Self-test red-team round: a user macro named `type` is a top-level macro call, single-form bodies never become
%% contracts, literal lambdas never move, dotted data in macro args/case keys/patterns parses, bound `t` steps and
%% reverted custom-law rewrites keep honest stats.
% !caps: (!io !fs !try)
xao_st_test_redteam_fixes(Laws, TmpDir) ->
    _W1 = write_file(
        xao_path_join(TmpDir, "o10typ.aln"),
        ("(module o10typ (export helper) (def helper () 1))\n" ++ "(defmacro type (a b) (quote (def fx* (a b) 999)))\n(type foo bar)\n")
    ),
    _W2 = write_file(
        xao_path_join(TmpDir, "o11mq.aln"),
        "(module o11mq (export cp) (defmacro cp (p) (list 'quote (car p))))\n"
    ),
    O11Path = xao_path_join(TmpDir, "o11main.aln"),
    _W3 = write_file(O11Path, "(import o11mq)\n(def main () (cp (1 . 2)))\n"),
    O11 = xao_parse_program_file(O11Path, nil),
    Cl = xao_parse_law_forms([[law, 'to-else', [x], [cons, x, 1], 'else'], [law, 'to-when', [x], [cons, x, 2], ':when']]),
    Claws = case al_truthy(al_car(Cl)) of
        true -> xao_append_fast(Laws, al_cdr(Cl));
        false -> Laws
    end,
    CsP = xao_parse_program(("(def f ((x i64)) -> i64 (cond ((cons 0 1) (fx+ x 0)) (t 2)))\n" ++ "(def g ((x i64)) -> i64 (match 1 (_ (cons 0 2) (fx+ x 0) 42) (_ 99)))\n")),
    CsOk = case al_truthy(al_car(Cl)) of
        true ->
            case al_truthy(al_car(CsP)) of
                true ->
                    begin
                        {values, Of, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(CsP), Claws, 4, 250, nil, TmpDir),
                        ((Of =:= [
                                [def, f, [[x, i64]], '->', i64, ['cond', [[cons, 0, 1], x], [true, 2]]],
                                [def, g, [[x, i64]], '->', i64, [match, 1, ['_', [cons, 0, 2], x, 42], ['_', 99]]]
                            ]) andalso
                            (al_at(Sv, 1) =:= 2) andalso
                            (al_at(Sv, 2) =:= 2) andalso
                            (al_at(Sv, 5) =:= 0))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xao_all_pass(
        [xao_st_kept_guarded(
            "rev1-type-macro-local",
            "(defmacro type (x) (quote (def fx* (a b) 999))) (type foo) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev1-type-macro-imported",
            "(import o10typ) (def f ((x i64)) -> i64 (fx* x 8)) (def main () (f 42))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev1-type-macro-generates-macro",
            "(defmacro type (a b) (list (sym (cat \"def\" \"macro\")) (quote mym) (quote (x)) (quote (list (quote quote) x)))) (type foo bar) (def f () (mym (fx+ 1 2))) (def g () (mym (->>)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev2-single-form-contract-in-module",
            "(def ensures (x) (+ x 1000)) (module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x)))) (import M :as m) (def main () (m/f 5))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev2-single-form-requires-decreases",
            "(def requires (x) x) (def decreases (x) x) (def f ((x i64)) (if t (requires x) (requires x))) (def g ((x i64)) (requires (> x 0)) (if t (decreases x) (decreases x)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev3-lambda-typed-let",
            "(def f (c) (if c (let (((g (fn (i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1)) 7))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev3-lambda-ho-arg",
            "(def apply1 ((g (fn (i64) i64))) -> i64 (g 1)) (def f (c) (if c (apply1 (if t (lambda (x y) x) (lambda (x y) x))) 7))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev3-lambda-pmap-xa-try",
            "(def f (c) (if c (pmap (if t (lambda (x y) x) (lambda (x y) x)) (list 1 2)) 7)) (def g () !try (xa-try (if t (lambda () 1) (lambda () 1))))",
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "rev3-lambda-unmoved-still-opt",
            "(def f ((y i64)) (list (lambda (x) x) (fx+ y 0)))",
            [[def, f, [[y, i64]], [list, [lambda, [x], x], y]]],
            1,
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev4-dotted-macro-arg",
            "(defmacro car-of-pair (p) (list (quote quote) (car p))) (def main () (car-of-pair (1 . 2)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev4-dotted-toplevel-macro-arg",
            "(defmacro mk-def (spec) (list (quote def) (car spec) nil (cdr spec))) (mk-def (foo . 42)) (def main () (foo))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "rev4-dotted-case-key-and-pattern",
            "(def f () (case (quote (1 . 2)) (((1 . 2)) 42) (else 0))) (def g (x) (match x ((quote (1 . 2)) 42) (_ 0))) (def h () !actors (recv-match ((quote (1 . 2)) 42) ((:after 5) 0)))",
            TmpDir,
            Laws
        ), xao_st_report(
            "rev4-dotted-code-still-rejected",
            (al_null(al_car(xao_parse_program("(def f (x) `(1 . #(2 ,(a . b))))"))) andalso
                al_null(al_car(xao_parse_program("(def f () (case 1 (1 (a . b)) (else 0)))"))) andalso
                al_null(al_car(xao_parse_program("(def f (x) (match x (_ (a . b))))"))) andalso
                al_null(al_car(xao_parse_program("(def f () !actors (recv-match ((:after (a . b)) 0)))"))) andalso
                al_null(al_car(xao_parse_program("(def g (x) x) (def main () (g (1 . 2)))"))) andalso
                al_null(al_car(xao_parse_program("(defmacro m (x) x) (def main () (m . 1))")))),
            "dotted code in qq-vector unquotes, case/match bodies, :after timeouts, plain call args and dotted macro calls rejected"
        ), xao_st_report(
            "rev4-cli-imported-macro-dotted-arg",
            al_car(O11),
            "a resolved imported macro may take dotted data"
        ), xao_st_report(
            "rev6-reverted-custom-law-stats",
            CsOk,
            "reverted custom rewrites leave rewritten=2 verified=2 unverified_custom=0"
        )]
    ).

%% Self-test review round 2: vec tag slots, the static-type narrowing guard, verbatim dynamic heads, vectors in the
%% macro scans, dotted float tails, one cap slot in ->> checks, unreadable inputs, parallel restore and restore mismatch.
% !caps: (!io !fs !exec !try)
xao_st_test_r2_fixes(Laws, TmpDir) ->
    _W1 = write_file(
        xao_path_join(TmpDir, "o12vmm.aln"),
        "(module o12vmm (export mk) (defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))))\n"
    ),
    Secret = xao_path_join(TmpDir, "o12secret.aln"),
    _W2 = write_file(Secret, "(def f ((x i64)) -> i64 (fx+ x 0))\n"),
    _C1 = sys_exec(["/bin/chmod", "000", Secret], ""),
    RdOk = (al_at(al_try(fun() -> read_file(Secret) end), 0) =:= ok),
    Pf = xao_parse_program_file(Secret, nil),
    Lf = xao_load_laws_file(Secret),
    F7Ok = case RdOk of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (al_null(al_car(Pf)) andalso
                (al_cdr(Pf) =:= ("cannot read file: " ++ Secret)) andalso
                al_null(al_car(Lf)) andalso
                (al_cdr(Lf) =:= ("cannot read file: " ++ Secret)))
    end,
    _C2 = sys_exec(["/bin/chmod", "600", Secret], ""),
    ParSrc = ("(defmacro idm (x) x)\n(def a1 ((x i64)) -> i64 (fx+ x 0))\n(def p1 (x) (idm (fx+ 1 2)))\n" ++ "(def a2 ((x i64)) -> i64 (fx* x 8))\n" ++ "(module M (export p2 a3) (def p2 (x) (idm x)) (def a3 ((y i64)) -> i64 (fx- y y)))\n" ++ "(def a4 ((x i64)) -> i64 (fx* x 1))\n(def p3 () (idm 7))\n(def a5 ((x i64)) -> i64 (fx+ (fx+ x 1) 0))\n" ++ "(def a6 ((x i64)) -> i64 (if t (fx+ x 0) 0))\n(def p4 (x) (idm (fx* x 4)))\n"),
    ParExp = [
        [defmacro, idm, [x], x],
        [def, a1, [[x, i64]], '->', i64, x],
        [def, p1, [x], [idm, ['fx+', 1, 2]]],
        [def, a2, [[x, i64]], '->', i64, [fxshl, x, 3]],
        [module, m, [export, p2, a3], [def, p2, [x], [idm, x]], [def, a3, [[y, i64]], '->', i64, 0]],
        [def, a4, [[x, i64]], '->', i64, x],
        [def, p3, nil, [idm, 7]],
        [def, a5, [[x, i64]], '->', i64, ['fx+', x, 1]],
        [def, a6, [[x, i64]], '->', i64, x],
        [def, p4, [x], [idm, ['fx*', x, 4]]]
    ],
    ParP = xao_parse_program(ParSrc),
    ParOk = case al_truthy(al_car(ParP)) of
        true ->
            case (al_len(al_cdr(ParP)) >= 8) of
                true ->
                    begin
                        {values, Of, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(ParP), Laws, 4, 250, nil, TmpDir),
                        ((Of =:= ParExp) andalso (al_at(Sv, 1) =:= 6) andalso (al_at(Sv, 2) =:= 6))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    MmForms = [[defmacro, m, [x], x], [def, f, nil, [m, 1]], [module, m, [def, g, nil, [m, 2]], [def, h, nil, 3]]],
    MmMacros = al_put(#{}, m, true),
    MmOk = begin
        {values, Pforms, _N} = xao_mg_protect_loop(MmForms, MmMacros, nil, 0),
        case al_truthy(al_car(xao_mg_restore_loop(MmForms, Pforms, MmMacros, nil))) of
            true ->
                case (al_cdr(xao_mg_restore_loop(MmForms, Pforms, MmMacros, nil)) =:= MmForms) of
                    true ->
                        case al_null(al_car(xao_mg_restore_loop(MmForms, al_cdr(Pforms), MmMacros, nil))) of
                            true ->
                                case al_null(al_car(xao_mg_restore_loop(
                                    MmForms,
                                    [al_car(Pforms), al_nth(1, Pforms), [module, m, [def, g, nil, 1]]],
                                    MmMacros,
                                    nil
                                ))) of
                                    true ->
                                        case al_null(al_car(xao_mg_restore_loop(
                                            MmForms,
                                            [al_car(Pforms), al_nth(1, Pforms), [module, n, [def, g, nil, 1], [def, h, nil, 3]]],
                                            MmMacros,
                                            nil
                                        ))) of
                                            true ->
                                                case al_null(al_car(xao_mg_restore_loop(MmForms, xao_append_fast(Pforms, [[def, extra, nil, 1]]), MmMacros, nil))) of
                                                    true ->
                                                        begin
                                                            {values, Kf, Ksv, Kcr} = xao_guard_keep_all(MmForms),
                                                            ((Kf =:= MmForms) andalso
                                                                (al_at(Ksv, 1) =:= 0) andalso
                                                                (al_at(Ksv, 2) =:= 0) andalso
                                                                (Kcr =:= nil orelse Kcr =:= []))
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
    end,
    xao_all_pass(
        [xao_st_kept_guarded(
            "r2-f1-vec-pvec-tag",
            "(def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r2-f1-vec-struct-tag",
            "(struct box (x str)) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r2-f1-vec-adt-tag-const-fold",
            "(data myadt (mk (x i64))) (def take-vec ((v (vec any))) -> i64 (len v)) (def f () (take-vec (vec (fx+ 4416359 1) 1)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r2-f1-vec-tag-separate-args",
            "(def f () (vec (fx+ 4416359 1) (lambda (x) x)))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r2-f1-vec-tag-shadowed-vec",
            "(def vec (a b) a) (def g () (vec (fx+ 1 2) 3))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r2-f1-raw-struct-tag",
            "(def f () (__xa_raw_i64_struct (fx+ 4416359 1) 1))",
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "r2-f1-vec-other-slots-still-opt",
            "(def f ((y i64)) (list (vec (quote __pvec) (fx+ y 0) 2 3 4) (vec y (fx* y 2))))",
            [[def, f, [[y, i64]], [list, [vec, [quote, '__pvec'], y, 2, 3, 4], [vec, y, [fxshl, y, 1]]]]],
            1,
            TmpDir,
            Laws
        ), xao_st_kept("r2-f2-and-true-kept", ['and', true, x], Laws), xao_st_kept("r2-f2-or-false-kept", ['or', nil, x], Laws), xao_st_kept("r2-f2-and-false-kept", ['and', nil, x], Laws), xao_st_kept("r2-f2-or-true-kept", ['or', true, x], Laws), xao_st_kept("r2-f2-car-cons-kept", [car, [cons, "bad", 0]], Laws), xao_st_kept("r2-f2-cdr-cons-kept", [cdr, [cons, 0, "bad"]], Laws), xao_st_kept("r2-f2-append-nil-kept", [append, nil, [list, 1]], Laws), xao_st_kept("r2-f2-generic-fold-kept", [list, ['+', 1, 2], ['-', 0, 5], ['*', 62, 65536]], Laws), xao_st_kept(
            "r2-f2-if-mixed-kept",
            [
                list,
                ['if', true, "s", 0],
                ['if', true, true, 0],
                ['if', nil, 0, two],
                ['if', true, 99999999999999999999, 1]
            ],
            Laws
        ), xao_st_check_opt("r2-f2-if-same-class-int", ['if', true, 1, 2], 1, Laws), xao_st_check_opt("r2-f2-if-same-class-str", ['if', nil, "a", "b"], "b", Laws), xao_st_check_prog(
            "r2-f2-typed-arith-kept",
            "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (* y 1)) (string-length (- y y)) (string-length (- (+ y 1) 1))) 7))",
            [
                [
                    def,
                    f,
                    [c, [y, i64]],
                    [
                        'if',
                        c,
                        [
                            list,
                            ['string-length', ['+', y, 0]],
                            ['string-length', ['*', y, 1]],
                            ['string-length', ['-', y, y]],
                            ['string-length', ['-', ['+', y, 1], 1]]
                        ],
                        7
                    ]
                ]
            ],
            Laws
        ), xao_st_check_prog(
            "r2-f2-if-fix-vars",
            "(def f ((x i64) (y i64)) -> i64 (if t x y)) (def g ((x i64)) -> i64 (if nil 5 (len \"ab\"))) (def h ((x i64) z) (if t x z))",
            [
                [def, f, [[x, i64], [y, i64]], '->', i64, x],
                [def, g, [[x, i64]], '->', i64, [len, "ab"]],
                [def, h, [[x, i64], z], ['if', true, x, z]]
            ],
            Laws
        ), xao_st_report(
            "r2-f2-verifier-rejects-narrowing",
            case al_null(xao_verify_rewrite([car, [cons, 1, 2]], 1, [[[car, [cons, 1, 2]], 1, 'car-cons', fwd]], Laws)) of
                true ->
                    case al_null(xao_verify_rewrite(['+', 1, 2], 3, [[['+', 1, 2], 3, 'const-fold', fwd]], Laws)) of
                        true ->
                            case al_null(xao_verify_rewrite(['if', true, "s", 0], "s", [[['if', true, "s", 0], "s", 'if-true', fwd]], Laws)) of
                                true ->
                                    case al_truthy(xao_verify_rewrite(['if', true, 1, 2], 1, [[['if', true, 1, 2], 1, 'if-true', fwd]], Laws)) of
                                        true ->
                                            xao_verify_rewrite(['fx+', 1, 2], 3, [[['fx+', 1, 2], 3, 'const-fold', fwd]], Laws);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "narrowing steps (car-cons, generic fold, mixed if) are refused by the verifier; same-class if and fixnum fold verify"
        ), xao_st_report(
            "r2-f3-vector-macro-args",
            case al_truthy(al_car(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x)))) (gen-mac) (def f () `#(,(mym (->>))))"))) of
                true ->
                    case al_truthy(al_car(xao_parse_program("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (p)) (quote (list (quote quote) (car p))))) (gen-mac) (def f () `#(,(mym (1 . 2))))"))) of
                        true ->
                            case al_truthy(al_car(xao_parse_program("(import vm) (def f () `#(,(mym (->>))))"))) of
                                true ->
                                    al_null(al_car(xao_parse_program("(def f () `#(,(foo (->>))))")));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "a possible macro named only inside a quasiquoted #(...) still shields its arguments under fail-closed guards"
        ), xao_st_report(
            "r2-f4-dotted-float-tails",
            case al_null(al_car(xao_parse_program("(def f () (quote a . 1.5))"))) of
                true ->
                    case al_null(al_car(xao_parse_program("(def f () `(a (unquote b . 1.5)))"))) of
                        true ->
                            case al_null(al_car(xao_parse_program("(def f () `(a (unquote-splicing b . 1.5)))"))) of
                                true ->
                                    case al_null(al_car(xao_parse_program("(def f () (quasiquote a . 1.5))"))) of
                                        true ->
                                            case al_null(al_car(xao_parse_program("(defmacro m (a . 1.5) a) (def main () 1)"))) of
                                                true ->
                                                    case al_null(al_car(xao_parse_program("(defmacro m (a) a . 1.5) (def main () 1)"))) of
                                                        true ->
                                                            case al_truthy(al_car(xao_parse_program("(def f () (quote (a . 1.5)))"))) of
                                                                true ->
                                                                    al_car(xao_parse_program("(defmacro m (a . rest) a) (def main () 1)"));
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
            "dotted float tails in quote, (un)quasiquote and defmacro params/spines are rejected; quoted dotted floats parse"
        ), xao_st_kept_guarded(
            "r2-f5-ext-vector-macro-generator",
            "(import o12vmm) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r2-f5-local-vector-macro-generator",
            "(defmacro mk (n) (list (at (quote #(defmacro)) 0) n (quote (x)) (quote x))) (def f ((x i64)) -> i64 (fx* x 8))",
            TmpDir,
            Laws
        ), xao_st_report(
            "r2-f6-single-cap-slot",
            case al_null(al_car(xao_parse_program("(def !foo (x) x) (def f () !io (!foo (->>)) 42)"))) of
                true ->
                    case al_null(al_car(xao_parse_program("(def f () -> i64 !io (->>) 42)"))) of
                        true ->
                            case al_truthy(al_car(xao_parse_program("(def !foo (x) x) (def f () !io (!foo 1) 42)"))) of
                                true ->
                                    case al_truthy(al_car(xao_parse_program("(def f () (!io) (->> 1 (+ 2)))"))) of
                                        true ->
                                            al_car(xao_parse_program("(def f () -> (i64 (->> result (+ 1))) 1)"));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "->> checks skip at most one -> ret and one capability slot, like the compiler's def header split"
        ), xao_st_report(
            "r2-f7-unreadable-inputs",
            F7Ok,
            case al_truthy(RdOk) of
                true -> "running as a user who can read mode-000 files; clean-error path not exercised";
                false -> "unreadable --file and --laws inputs give a clean cannot-read error"
            end
        ), xao_st_report(
            "r2-f8-parallel-lockstep-restore",
            ParOk,
            "10 top-level forms (parallel path) restore every guarded def and module in place, rewritten=6 verified=6"
        ), xao_st_report(
            "r2-f8-restore-mismatch-fails-closed",
            MmOk,
            "lockstep restore refuses shorter, longer, renamed or reshaped modules; keep-all returns the original forms"
        )]
    ).

%% Self-test review round 3: the declared-return root exception (cancel-demo in plain and Lean-cert mode, no exception
%% without a plain matching return type or below the root), trivial dropped if branches, and the run_verify live module.
% !caps: (!io !fs !exec !try)
xao_st_test_r3_root(Laws, TmpDir) ->
    CdSrc = "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))",
    CdExp = [[def, 'cancel-demo', [[x, i64], [y, i64]], '->', i64, x]],
    CdP = xao_parse_program(CdSrc),
    CdLeanOk = case al_truthy(al_car(CdP)) of
        true ->
            begin
                {values, Of, Sv, Cr} = xao_optimize_program_guarded(al_cdr(CdP), Laws, 4, 250, true, TmpDir),
                case (Of =:= CdExp) of
                    true ->
                        case (al_at(Sv, 1) =:= 1) of
                            true ->
                                case (al_at(Sv, 2) =:= 1) of
                                    true ->
                                        xao_str_contains_p(xao_emit_lean_proof_text(Cr, Laws), "theorem opt_cancel_demo_sound");
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end,
    OcSrc = ("(def factor-demo ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))\n" ++ "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" ++ "(def strength-demo ((x i64)) -> i64 (fx* x 8))\n" ++ "(def dead-branch-demo ((c bool) (x i64) (y i64)) -> i64 (+ (if t x y) (if c y y)))\n" ++ "(def let-demo ((x i64) (y i64)) -> i64 (let* ((a (+ x 0)) (b (fx* a 4))) (- (+ b y) y)))\n" ++ "(def strict-let-demo (x) (let ((a (car x))) (if a 1 1)))\n"),
    OcP = xao_parse_program(OcSrc),
    OcLean = case al_truthy(al_car(OcP)) of
        true ->
            {values, _Of, Sv_1, Cr_1} = xao_optimize_program_guarded(al_cdr(OcP), Laws, 4, 250, true, TmpDir),
            case ((al_at(Sv_1, 1) =:= 6) andalso (al_at(Sv_1, 2) =:= 6)) of
                true -> xao_emit_lean_proof_text(Cr_1, Laws);
                false -> ""
            end;
        false -> ""
    end,
    OcThmOk = case al_truthy(xao_str_contains_p(OcLean, "theorem opt_cert_laws_certified")) of
        true ->
            case al_truthy(xao_str_contains_p(OcLean, "theorem opt_cert_steps_certified")) of
                true ->
                    case al_truthy(xao_str_contains_p(OcLean, "theorem opt_factor_demo_sound")) of
                        true ->
                            case al_truthy(xao_str_contains_p(OcLean, "theorem opt_cancel_demo_sound")) of
                                true ->
                                    case al_truthy(xao_str_contains_p(OcLean, "theorem opt_strength_demo_sound")) of
                                        true ->
                                            case al_truthy(xao_str_contains_p(OcLean, "theorem opt_dead_branch_demo_sound")) of
                                                true ->
                                                    case al_truthy(xao_str_contains_p(OcLean, "theorem opt_let_demo_sound")) of
                                                        true ->
                                                            case al_truthy(xao_str_contains_p(OcLean, "theorem opt_strict_let_demo_sound")) of
                                                                true ->
                                                                    xao_str_contains_p(OcLean, "(by exact isFixRes_evalFxShl _ _)");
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
    Iv = al_put(al_put(#{}, x, fix), y, fix),
    Lm = xao_build_law_map(Laws),
    St1 = [[['-', ['+', x, y], y], x, 'sub-add-cancel', fwd]],
    St2 = [[[list, ['+', x, 0]], [list, x], 'add-zero-r', fwd]],
    VkOk = case al_truthy(xao_verify_chain_loop_k(['-', ['+', x, y], y], x, St1, Lm, nil, #{}, Iv, i64)) of
        true ->
            case al_null(xao_verify_chain_loop_k(['-', ['+', x, y], y], x, St1, Lm, nil, #{}, Iv, nil)) of
                true ->
                    case al_null(xao_verify_chain_loop_k(['-', ['+', x, y], y], x, St1, Lm, nil, #{}, Iv, str)) of
                        true ->
                            case al_null(xao_verify_chain_loop_k([list, ['+', x, 0]], [list, x], St2, Lm, nil, #{}, Iv, i64)) of
                                true ->
                                    case al_truthy(xao_verify_chain_loop_k(
                                        ['+', 1, 2],
                                        3,
                                        [[['+', 1, 2], 3, 'const-fold', fwd]],
                                        Lm,
                                        nil,
                                        #{},
                                        Iv,
                                        i64
                                    )) of
                                        true ->
                                            al_null(xao_verify_chain_loop_k(
    ['+', 1, 2],
    3,
    [[['+', 1, 2], 3, 'const-fold', fwd]],
    Lm,
    nil,
    #{},
    Iv,
    str
));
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
    xao_all_pass(
        [xao_st_check_guarded("r3-root-cancel-demo", CdSrc, CdExp, 1, TmpDir, Laws), xao_st_report(
            "r3-root-cancel-demo-lean",
            CdLeanOk,
            "cancel-demo rewritten and certified (opt_cancel_demo_sound) in Lean-cert mode"
        ), xao_st_kept_guarded(
            "r3-root-no-return-type",
            "(def cancel-demo ((x i64) (y i64)) (- (+ x y) y))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r3-root-mismatched-type",
            "(def cancel-demo ((x i64) (y i64)) -> str (- (+ x y) y))",
            TmpDir,
            Laws
        ), xao_st_kept_guarded(
            "r3-root-excluded-defs",
            ("(def f1 ((x i64) (y i64)) -> i64 1 (- (+ x y) y)) (def (f2 a) ((x i64) (y i64) (z a)) -> i64 (- (+ x y) y))" ++ " (def f3 ((x i64) (y i64)) -> i64 (ensures (> result 0)) (- (+ x y) y))" ++ " (def f4 ((x i64) (y i64)) -> (i64 (> result 0)) (- (+ x y) y)) (def f5 ((x i64) (y i64)) -> bool (- (+ x y) y))"),
            TmpDir,
            Laws
        ), xao_st_check_guarded(
            "r3-root-forms",
            ("(def a () -> i64 (+ 1 2)) (def b ((x i64)) -> int (car (cons x 0))) (def c () -> string (and t \"s\"))" ++ " (def e () -> symbol (car (cons (quote q) 0))) (def g ((x i64)) -> fixnum (* x 1))"),
            [
                [def, a, nil, '->', i64, 3],
                [def, b, [[x, i64]], '->', int, x],
                [def, c, nil, '->', string, "s"],
                [def, e, nil, '->', symbol, [quote, q]],
                [def, g, [[x, i64]], '->', fixnum, x]
            ],
            5,
            TmpDir,
            Laws
        ), xao_st_check_text(
            "r3-root-float",
            "(def d () -> float (or nil 1.5)) (def k () -> f64 (+ 1.5 0))",
            "(def d nil -> float 1.5)\n\n(def k nil -> f64 (+ 1.5 0))\n",
            Laws
        ), xao_st_kept_guarded(
            "r3-root-kept-cases",
            ("(def a () (+ 1 2)) (def b () -> str (+ 1 2)) (def c ((x i64) (y i64)) -> i64 (car (cons x (fx+ y 1))))" ++ " (def d ((x i64)) -> i64 (if t x \"s\")) (def e ((x i64) (c bool)) -> i64 (if c (+ x 0) x))" ++ " (def f ((x i64)) -> i64 (list (+ x 0))) (def g () -> i64 (car (cons 1 undefined-var)))"),
            TmpDir,
            Laws
        ), xao_st_report(
            "r3-root-verifier",
            VkOk,
            "root narrowing and generic folds verify only on the whole expression with the declared class; nested narrowing never"
        ), xao_st_kept_guarded(
            "r3-if-drop-trivial",
            "(def f () (if t 1 (fx+ undefined 1))) (def g ((x i64)) (if nil (fx+ x 1) 5))",
            TmpDir,
            Laws
        ), xao_st_report(
            "r3-live-module-8-theorems",
            OcThmOk,
            "run_verify live module: rewritten=6 verified=6 with all 8 required theorems and a direct fx closure guard"
        ), case (al_len(OcLean) =:= 0) of
            true -> xao_st_report("r3-live-module-lean-kernel", nil, "no certificate emitted");
            false -> xao_st_lean_kernel_check_named("r3-live-module-lean-kernel", OcLean, TmpDir)
        end]
    ).

%% Locate a trusted Lean 4 executable like alien-verify does (PATH hit, else an owner-verified ~/.local or ~/.elan
%% install); nil when absent.
% !caps: (!fs-ro !exec)
xao_st_probe_lean() ->
    ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi",
    Ex = sys_exec(["/bin/sh", "-c", ShCmd], ""),
    Out = al_nth(1, Ex),
    case ((al_len(Out) > 0) andalso (al_at(Out, 0) =:= 47) andalso al_truthy(xao_executable_p(Out))) of
        true -> Out;
        false -> nil
    end.

%% bench/verify/alien_opt_rules.lean of the checkout this binary was built in, or nil.
% !caps: (!fs-ro !exec)
xao_st_rules_file() ->
    Ex = sys_exec(["/bin/sh", "-c", "exec /usr/bin/readlink -n -- \"/proc/$PPID/exe\""], ""),
    Path = al_nth(1, Ex),
    Cand = case ((al_car(Ex) =:= 0) andalso (al_len(Path) > 0) andalso (al_at(Path, 0) =:= 47)) of
        true -> xao_path_join(xao_dirname(xao_dirname(Path)), "bench/verify/alien_opt_rules.lean");
        false -> nil
    end,
    case ((not (Cand =:= nil orelse Cand =:= [])) andalso al_truthy(xao_regular_file_p(Cand))) of
        true -> Cand;
        false -> nil
    end.

%% Kernel-check an emitted certificate with lean against the checkout's alien_opt_rules.lean ([SKIP] without lean or
%% the rules file): build the rules olean in tmp-dir, then require exit 0 and no sorry.
% !caps: (!io !fs !exec !try)
xao_st_lean_kernel_check(LeanTxt, TmpDir) ->
    xao_st_lean_kernel_check_named("opt-e2e-lean-kernel", LeanTxt, TmpDir).

%% xao-st-lean-kernel-check reporting under a given test name (each call uses its own scratch subdirectory).
% !caps: (!io !fs !exec !try)
xao_st_lean_kernel_check_named(Name, LeanTxt, TmpDir) ->
    Lean = xao_st_probe_lean(),
    Rules = xao_st_rules_file(),
    case (Lean =:= nil orelse Lean =:= []) of
        true -> print(("[SKIP] " ++ Name ++ ": lean not found")),
        true;
        false -> case (Rules =:= nil orelse Rules =:= []) of
            true -> print(("[SKIP] " ++ Name ++ ": bench/verify/alien_opt_rules.lean not found")),
            true;
            false -> Ldir = xao_path_join(TmpDir, ("leanchk-" ++ Name)),
            _M = sys_mkdir(Ldir),
            Rl = xao_path_join(Ldir, "alien_opt_rules.lean"),
            _W1 = write_file(Rl, read_file(Rules)),
            C1 = sys_exec([Lean, "-R", Ldir, "-o", xao_path_join(Ldir, "alien_opt_rules.olean"), Rl], ""),
            Cp = xao_path_join(Ldir, "cert.lean"),
            _W2 = write_file(Cp, LeanTxt),
            C2 = case (al_car(C1) =:= 0) of
                true -> sys_exec(["/bin/sh", "-c", "LEAN_PATH=\"$1\" exec \"$2\" \"$3\"", "sh", Ldir, Lean, Cp], "");
                false -> C1
            end,
            Out = al_nth(1, C2),
            Ok = ((al_car(C1) =:= 0) andalso
                (al_car(C2) =:= 0) andalso
                (not al_truthy(xao_str_contains_p(Out, "sorry")))),
            xao_st_report(
                Name,
                Ok,
                case al_truthy(Ok) of
                    true -> "Lean-mode certificate kernel-checked (exit 0, no sorry)";
                    false ->
                        ("lean exit " ++ al_str(al_car(C1)) ++ "/" ++ al_str(al_car(C2)) ++ " " ++ case (al_len(Out) < 300) of
                    true -> Out;
                    false -> al_sub(Out, 0, 300)
                end)
                end
            )
        end
    end.

%% E2E parity in Lean-certificate mode: the cert-mode output compiles and runs like the original, the type-narrowing
%% cases get no theorem, and the certificate kernel-checks with lean when it is installed.
% !caps: (!io !fs !exec !try)
xao_st_test_opt_e2e_lean(Laws, TmpDir) ->
    Comp = xao_resolve_compiler(),
    case (Comp =:= nil orelse Comp =:= []) of
        true -> xao_st_report("opt-e2e-lean-parity", nil, "alien-compiler binary not found");
        false ->
            Src = ("(def fold ((x i64)) -> i64 (fx+ (fx* x 8) (fx+ 2 3)))\n" ++ "(def dead ((x i64) (y i64)) -> i64 (if t (fx+ x 0) y))\n" ++ "(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" ++ "(def fold3 () -> i64 (+ 1 2))\n" ++ "(def n1 ((c bool)) (if c (+ (if t t 0) 1) 7))\n" ++ "(def n2 (c) (if c (string-length (car (cons 5 0))) 7))\n" ++ "(def n3 (c (y i64)) (if c (string-length (+ y 0)) 7))\n" ++ "(def main () (list (fold 5) (dead 1 2) (cancel-demo 3 4) (fold3) (n1 nil) (n2 nil) (n3 nil 2)))\n"),
            Pres = xao_parse_program(Src),
            case al_null(al_car(Pres)) of
                true -> xao_st_report("opt-e2e-lean-parity", nil, al_cdr(Pres));
                false ->
                    {values, Oforms, Sv, Cr} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, true, TmpDir),
                    LeanTxt = xao_emit_lean_proof_text(Cr, Laws),
                    Sp = xao_path_join(TmpDir, "lean-e2e-orig.aln"),
                    Op = xao_path_join(TmpDir, "lean-e2e-opt.aln"),
                    Sb = xao_path_join(TmpDir, "lean-e2e-orig.elf"),
                    Ob = xao_path_join(TmpDir, "lean-e2e-opt.elf"),
                    _W1 = write_file(Sp, Src),
                    _W2 = write_file(Op, xao_format_out(Oforms)),
                    C1 = sys_exec([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Sp, "--out-elf", Sb], ""),
                    C2 = sys_exec([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Op, "--out-elf", Ob], ""),
                    R1 = case (al_car(C1) =:= 0) of
                        true -> sys_exec([Sb, "--call", "main"], "");
                        false -> [1, ""]
                    end,
                    R2 = case (al_car(C2) =:= 0) of
                        true -> sys_exec([Ob, "--call", "main"], "");
                        false -> [1, ""]
                    end,
                    Par = ((al_car(C1) =:= 0) andalso
                        (al_car(C2) =:= 0) andalso
                        (al_car(R1) =:= 0) andalso
                        (al_car(R2) =:= 0) andalso
                        (al_nth(1, R1) =:= al_nth(1, R2))),
                    Thm = case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_fold_sound")) of
                        true ->
                            case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_dead_sound")) of
                                true ->
                                    case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_cancel_demo_sound")) of
                                        true ->
                                            case al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_fold3_sound")) of
                                                true ->
                                                    ((not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_n1_sound"))) andalso
                                                        (not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_n2_sound"))) andalso
                                                        (not al_truthy(xao_str_contains_p(LeanTxt, "theorem opt_n3_sound"))));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Ok = case al_truthy(Par) of
                        true ->
                            case al_truthy(Thm) of
                                true ->
                                    ((al_at(Sv, 1) =:= 4) andalso (al_at(Sv, 2) =:= 4));
                                false -> nil
                            end;
                        false -> nil
                    end,
                    case al_truthy(xao_st_report(
                        "opt-e2e-lean-parity",
                        Ok,
                        ("cert-mode rewritten=" ++ al_str(al_at(Sv, 1)) ++ " verified=" ++ al_str(al_at(Sv, 2)) ++ case al_truthy(Par) of
                            true -> " parity=EXACT";
                            false -> " parity=MISMATCH"
                        end ++ case al_truthy(Thm) of
                            true -> "";
                            false -> " theorems=WRONG"
                        end)
                    )) of
                        true ->
                            xao_st_lean_kernel_check(LeanTxt, TmpDir);
                        false -> nil
                    end
            end
    end.

%% E2E parity for one program: compile the source and its guarded-optimized print-back with the sibling compiler, run
%% main in both, and require the same compile and run exit codes and the same output.
% !caps: (!io !fs !exec !try)
xao_st_e2e_pair(Comp, TmpDir, Tag, Src, Laws) ->
    Pres = xao_parse_program(Src),
    case al_null(al_car(Pres)) of
        true -> al_cons(nil, (Tag ++ ": " ++ al_cdr(Pres)));
        false ->
            {values, Oforms, Sv, _Cr} = xao_optimize_program_guarded(al_cdr(Pres), Laws, 4, 250, nil, TmpDir),
            Sp = xao_path_join(TmpDir, (Tag ++ "-orig.aln")),
            Op = xao_path_join(TmpDir, (Tag ++ "-opt.aln")),
            Sb = xao_path_join(TmpDir, (Tag ++ "-orig.elf")),
            Ob = xao_path_join(TmpDir, (Tag ++ "-opt.elf")),
            _W1 = write_file(Sp, Src),
            _W2 = write_file(Op, xao_format_out(Oforms)),
            C1 = sys_exec([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Sp, "--out-elf", Sb], ""),
            C2 = sys_exec([Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Op, "--out-elf", Ob], ""),
            case (not (al_car(C1) =:= 0)) of
                true -> al_cons(nil, (Tag ++ ": original failed to compile"));
                false -> case (not (al_car(C2) =:= 0)) of
                    true -> al_cons(nil, (Tag ++ ": optimized output failed to compile"));
                    false -> R1 = sys_exec([Sb, "--call", "main"], ""),
                    R2 = sys_exec([Ob, "--call", "main"], ""),
                    case ((al_car(R1) =:= al_car(R2)) andalso (al_nth(1, R1) =:= al_nth(1, R2))) of
                        true -> al_cons(true, (Tag ++ " rewritten=" ++ al_str(al_at(Sv, 1))));
                        false -> al_cons(nil, (Tag ++ ": run mismatch " ++ al_str(al_car(R1)) ++ "/" ++ al_str(al_car(R2)) ++ " " ++ format_sexp(al_nth(1, R1)) ++ " vs " ++ format_sexp(al_nth(1, R2))))
                    end
                end
            end
    end.

%% Run every e2e parity program, stopping at the first mismatch; returns (ok . detail).
% !caps: (!io !fs !exec !try)
xao_st_e2e_pairs(Comp, TmpDir, Items, Laws) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> al_cons(true, "");
        false ->
            R = xao_st_e2e_pair(Comp, TmpDir, al_car(al_car(Items)), al_cdr(al_car(Items)), Laws),
            case al_truthy(al_car(R)) of
                true -> xao_st_e2e_pairs(Comp, TmpDir, al_cdr(Items), Laws);
                false -> R
            end
    end.

%% E2E parity for the OPT-1..9 and review-round reproducers: original and optimized programs behave identically when
%% compiled.
% !caps: (!io !fs !exec !try)
xao_st_test_opt_e2e(Laws, TmpDir) ->
    Comp = xao_resolve_compiler(),
    case (Comp =:= nil orelse Comp =:= []) of
        true -> xao_st_report("opt-e2e-parity", nil, "alien-compiler binary not found");
        false ->
            MainSrc = ("(defmacro mym (x) (list (quote quote) x))\n" ++ "(defmacro idm (x) x)\n" ++ "(defmacro mylist (a . rest) `(list ,a ,@rest))\n" ++ "(defmacro quote-it (x) (list (quote quote) x))\n" ++ "(def requires (s) !io (print s) nil)\n" ++ "(def o1a (and) ((if t and and) 10 20))\n" ++ "(def o1b (if) ((if t if if) 10 20))\n" ++ "(def o1c (progn) ((if t progn progn) 10 20))\n" ++ "(def o1d (or) ((if t or or) 10 20))\n" ++ "(def o1e (values) ((if t values values) 10 20))\n" ++ "(def o1f (let) ((if t let let) 10 20))\n" ++ "(def o1g (c) (if c ((if t (lambda (x) x) 0) 1 2) 7))\n" ++ "(def o1i (if) ((car (cons if 0)) 10 20))\n" ++ "(def o1h (c g h) ((if c (car (cons g 0)) h) 10 20))\n" ++ "(def o2a () !io (if t (requires \"SIDE_EFFECT_RAN\") (requires \"SIDE_EFFECT_RAN\")) 42)\n" ++ "(def o2b (->) (if t -> ->))\n" ++ "(def o3a (:when) (match 1 (_ (if t :when :when) nil 42) (_ 99)))\n" ++ "(def o3b (:when) !actors (progn (send (self) 1) (recv-match (_ (if t :when :when) nil 42) (_ 99))))\n" ++ "(def o6a (k) (case k (quote (mym (fx+ 1 2))) (else 0)))\n" ++ "(module A (export f) (def f (x) (idm (+ x 1))))\n" ++ "(def __xao-kept (n) (+ n 100))\n" ++ "(module B (export f) (def f (x) (__xao-kept 0)))\n" ++ "(import B :as b)\n" ++ "(def o8a (x) `(,x . 1))\n" ++ "(def main () (!io !actors)\n" ++ "  (list (o1a (lambda (a b) (+ a b))) (o1b (lambda (a b) (+ a b 30))) (o1c (lambda (a b) (+ a b)))\n" ++ "        (o1d (lambda (a b) (+ a b))) (o1e (lambda (a b) (+ a b))) (o1f (lambda (a b) (+ a b)))\n" ++ "        (o1g nil) (o1h t (lambda (a b) (- a b)) nil) (o1i (lambda (a b) (+ a b 30)))\n" ++ "        (o2a) (o2b 5) (o3a 0) (o3b 0)\n" ++ "        (o6a (quote quote)) (b/f 5) (o8a 42) (mylist 1 2 3) (quote-it (->>))))\n"),
            Items = [
                al_cons("o-main", MainSrc),
                al_cons("o-cap", "(def !io () (/ 1 0))\n(def f () (if t (!io) (!io)) 42)\n(def main () (f))\n"),
                al_cons("o-arrow", "(def f (-> i64) (if t -> ->) (i64 (/ 1 0)) 42)\n(def main () (f (lambda (x) x) 5))\n"),
                al_cons("o-arrow2", "(def f (-> i64 x) (if t -> ->) i64 x)\n(def main () (f 1 2 \"s\"))\n"),
                al_cons("o-strict", "(defmacro gen-fx () (quote (def fx* (a b) 999)))\n(gen-fx)\n(def f ((x i64)) -> i64 (fx* x 8))\n(def main () (f 42))\n"),
                al_cons("o-type", "(defmacro type (x) (quote (def fx* (a b) 999)))\n(type foo)\n(def f ((x i64)) -> i64 (fx* x 8))\n(def main () (f 42))\n"),
                al_cons("o-modens", ("(def ensures (x) (+ x 1000))\n(module M (export f) (def ensures (x) (+ x 1)) (def f (x) (if t (ensures x) (ensures x))))\n" ++ "(import M :as m)\n(def main () (m/f 5))\n")),
                al_cons("o-lambda", ("(def apply2 ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n" ++ "(def k (c) (let ((g (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n" ++ "(def m (c) (let ((g (car (cons (lambda (x y) x) 0)))) (g 1 2)))\n" ++ "(def h (c) (apply2 (if c (lambda (x y) x) (lambda (x y) x))))\n" ++ "(def e (c) (let (((g (fn (i64 i64) i64)) (if t (lambda (x y) x) (lambda (x y) x)))) (g 1 2)))\n" ++ "(def q (c) (funcall (car (cons (lambda (x y) x) 0)) 1 2))\n" ++ "(def p (c) !try (xa-try (if c (lambda () 1) (lambda () 1))))\n" ++ "(def main () !try (list (k nil) (m nil) (h nil) (e nil) (q nil) (p nil)))\n")),
                al_cons("o-dotted", ("(defmacro car-of-pair (p) (list (quote quote) (car p)))\n" ++ "(def f (t) (->> 1 t))\n" ++ "(def g (x) (match x ((quote (1 . 2)) 42) (_ 0)))\n" ++ "(def main () (list (car-of-pair (1 . 2)) (case (quote (1 . 2)) (((1 . 2)) 42) (else 0)) (f (lambda (x) (+ x 10))) (g (cons 1 2))))\n")),
                al_cons("r2-vec", ("(data myadt (mk (x i64)))\n(struct box (x str))\n(def take-vec ((v (vec any))) -> i64 (len v))\n" ++ "(def f1 () (take-vec (vec (if t (quote __pvec) (quote __pvec)) 1 2 3 4)))\n" ++ "(def f2 () (take-vec (vec (if t (quote __struct_box) (quote __struct_box)) \"hi\")))\n" ++ "(def f3 () (take-vec (vec (fx+ 4416359 1) 1)))\n" ++ "(def main () (list (f1) (f2) (f3)))\n")),
                al_cons("r2-narrow-a", "(def f ((c bool)) (if c (+ (if t t 0) 1) 7))\n(def main () (f nil))\n"),
                al_cons("r2-narrow-b", "(def f ((c bool)) (if c (let (((x i64) (if t t 0))) (+ x 1)) 7))\n(def main () (f nil))\n"),
                al_cons("r2-narrow-c", ("(def two ((x i64) (y i64)) -> i64 x)\n(def apply1 ((g (fn (i64) i64))) -> i64 (g 1))\n" ++ "(def f (c) (if c (apply1 (if t two nil)) 7))\n(def main () (f nil))\n")),
                al_cons("r2-narrow-d", "(def apply1 ((x i64)) -> i64 (+ x 1))\n(def f (c) (if c (apply1 (car (cons \"bad\" 0))) 7))\n(def main () (f nil))\n"),
                al_cons("r2-narrow-e", "(def g ((x i64)) -> i64 x)\n(def f (c (x i64)) (if c ((if t (+ x 1) g) 1) 7))\n(def main () (f nil 5))\n"),
                al_cons("r2-narrow-arith", "(def f (c (y i64)) (if c (list (string-length (+ y 0)) (string-length (- 0 5))) 7))\n(def main () (f nil 2))\n"),
                al_cons("r3-root", ("(def cancel-demo ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" ++ "(def fold3 () -> i64 (+ 1 2))\n(def cc ((x i64)) -> int (car (cons x 0)))\n" ++ "(def ss () -> string (and t \"s\"))\n(def apply-o ((g (fn (i64 i64) i64))) -> i64 (g 1 2))\n" ++ "(def no-ret ((y i64)) (+ y 0))\n" ++ "(def main () (list (cancel-demo 5 7) (fold3) (cc 9) (ss) (apply-o cancel-demo) (no-ret 4)))\n")),
                al_cons("r3-root-untyped", ("(def h ((x i64) (y i64)) -> i64 (- (+ x y) y))\n" ++ "(def mism ((x i64) (y i64)) -> str (- (+ x y) y))\n" ++ "(def f (c) (if c (string-length (no-ret 1)) (h 2 3)))\n(def no-ret ((y i64)) (+ y 0))\n" ++ "(def main () (list (f nil) (h 4 5)))\n")),
                al_cons("r2-vecscan", ("(defmacro gen-mac () (list (quote defmacro) (sym (cat \"my\" \"m\")) (quote (x)) (quote (list (quote quote) x))))\n" ++ "(gen-mac)\n(def f () `#(,(mym (->>))))\n(def main () (f))\n"))
            ],
            R = xao_st_e2e_pairs(Comp, TmpDir, Items, Laws),
            xao_st_report(
                "opt-e2e-parity",
                al_car(R),
                case al_truthy(al_car(R)) of
                    true -> "OPT-1..9 and review-round reproducers: identical exit codes and output after optimization";
                    false -> al_cdr(R)
                end
            )
    end.

%% Execute the full internal optimizer self-test suite inside a pre-validated private scratch directory.
% !caps: (!io !fs !exec !try)
xao_run_self_test_in(TmpDir) ->
    T0 = sys_time_ns(),
    Laws = xao_builtin_laws(),
    AllOk = xao_all_pass(
        [xao_st_check_prog(
            "greedy-trap-factor",
            "(def f ((a i64) (b i64) (c i64)) -> i64 (+ (* a b) (* a c)))",
            [[def, f, [[a, i64], [b, i64], [c, i64]], '->', i64, ['*', a, ['+', b, c]]]],
            Laws
        ), xao_st_check_prog(
            "greedy-trap-cancel-r",
            "(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) y))",
            [[def, f, [[x, i64], [y, i64]], '->', i64, x]],
            Laws
        ), xao_st_check_prog(
            "greedy-trap-cancel-comm",
            "(def f ((x i64) (y i64)) -> i64 (fx- (fx+ x y) x))",
            [[def, f, [[x, i64], [y, i64]], '->', i64, y]],
            Laws
        ), xao_st_check_opt("strength-reduce-8", ['fx*', x, 8], [fxshl, x, 3], Laws), xao_st_check_opt("strength-reduce-4-l", ['fx*', 4, x], [fxshl, x, 2], Laws), xao_st_check_opt("dead-branch-same", ['if', c, ['+', a, b], ['+', a, b]], ['+', a, b], Laws), xao_st_check_opt("dead-branch-const", ['if', true, 1, ['if', nil, 2, 3]], 1, Laws), xao_st_check_prog(
            "keep-reverse-copies",
            "(def f (a b) (reverse (reverse (list a b))))",
            [[def, f, [a, b], [reverse, [reverse, [list, a, b]]]]],
            Laws
        ), xao_st_kept("stream-fusion-car-cons-typed-any-kept", [car, [cons, [append, nil, xs], ys]], Laws), xao_st_check_opt("const-fold-fx", ['fx+', ['fx*', 3, 4], ['fx-', 10, 5]], 17, Laws), xao_st_kept("side-effect-mul-zero", ['*', [print, 1], 0], Laws), xao_st_kept("side-effect-if-same", ['if', [print, 1], a, a], Laws), xao_st_kept("side-effect-distrib", ['+', ['*', [print, 1], b], ['*', [print, 1], c]], Laws), xao_st_test_custom_laws(Laws, TmpDir), xao_st_test_tampered(Laws), xao_st_e2e_parity(Laws, TmpDir), xao_st_test_soundness(Laws), xao_st_test_emit_lean_proof(Laws), xao_st_test_sprint234(Laws), xao_st_test_parallel_parity(Laws), xao_st_check_prog(
            "par-let-no-ast-corrupt",
            "(def f () (par-let ((car (cons 1 2))) (let ((y 1)) y)))",
            [[def, f, nil, ['par-let', [[car, [cons, 1, 2]]], ['let', [[y, 1]], y]]]],
            Laws
        ), xao_st_check_prog(
            "par-let-shadow-intvar",
            "(def f ((x i64)) -> i64 (par-let ((x \"str\")) (+ x 0)))",
            [[def, f, [[x, i64]], '->', i64, ['par-let', [[x, "str"]], ['+', x, 0]]]],
            Laws
        ), xao_st_check_prog(
            "par-let-shadow-plus",
            "(def f () (par-let ((+ (lambda (a b) 99))) (+ 1 2)))",
            [[def, f, nil, ['par-let', [['+', [lambda, [a, b], 99]]], ['+', 1, 2]]]],
            Laws
        ), xao_st_check_prog(
            "future-opt-preserve",
            "(def f ((x i64)) -> i64 (let ((a (future (/ 1 0))) (b (future (fx+ x 0)))) (force b)))",
            [[def, f, [[x, i64]], '->', i64, ['let', [[a, [future, ['/', 1, 0]]], [b, [future, x]]], [force, b]]]],
            Laws
        ), xao_st_test_float_literals(Laws), xao_st_test_reader_parity(Laws), xao_st_test_encoding(Laws), xao_st_check_prog(
            "thread-last-opt-preserve",
            "(def f ((x i64)) -> i64 (->> x (+ 1) (* 2)))",
            [[def, f, [[x, i64]], '->', i64, ['->>', x, ['+', 1], ['*', 2]]]],
            Laws
        ), xao_st_check_prog(
            "thread-last-nested-opaque",
            "(def f ((x int)) (+ 1 (->> x (+ 2 0)))) (def g ((x int)) (+ 1 (->> 5 (- x 0))))",
            [
                [def, f, [[x, int]], ['+', 1, ['->>', x, ['+', 2, 0]]]],
                [def, g, [[x, int]], ['+', 1, ['->>', 5, ['-', x, 0]]]]
            ],
            Laws
        ), xao_st_check_prog(
            "setq-in-quote-clause-kept",
            "(def s1 ((x i64) (k symbol)) (case k (quote (setq x \"boom\") (+ x 0)) (else 0))) (def s2 ((x i64)) (let ((quote (setq x \"boom\"))) (+ x 0))) (def s3 ((x i64)) (cond (quote (setq x \"boom\") (+ x 0)) (t 0))) (def s4 ((x i64) (k symbol)) (match k (quote (setq x \"boom\") (+ x 0))))",
            [
                [
                    def,
                    s1,
                    [[x, i64], [k, symbol]],
                    ['case', k, [quote, [setq, x, "boom"], ['+', x, 0]], ['else', 0]]
                ],
                [def, s2, [[x, i64]], ['let', [[quote, [setq, x, "boom"]]], ['+', x, 0]]],
                [def, s3, [[x, i64]], ['cond', [quote, [setq, x, "boom"], ['+', x, 0]], [true, 0]]],
                [def, s4, [[x, i64], [k, symbol]], [match, k, [quote, [setq, x, "boom"], ['+', x, 0]]]]
            ],
            Laws
        ), xao_st_test_macro_guard_and_laws(Laws), xao_st_test_r5_r4_soundness(Laws, TmpDir), xao_st_test_w2c(Laws, TmpDir), xao_st_test_n07_import_soundness(Laws, TmpDir), xao_st_test_syntax_slots(Laws, TmpDir), xao_st_test_macro_guard_2(Laws, TmpDir), xao_st_test_redteam_fixes(Laws, TmpDir), xao_st_test_r2_fixes(Laws, TmpDir), xao_st_test_r3_root(Laws, TmpDir), xao_st_test_opt_e2e(Laws, TmpDir), xao_st_test_opt_e2e_lean(Laws, TmpDir), begin
            BadVer = xao_verify_one_step_ctx(
                ['->>', 5, ['-', x, 0]],
                ['->>', 5, x],
                "sub_zero_r",
                0,
                xao_build_law_map(Laws),
                #{},
                #{},
                al_put(#{}, x, true)
            ),
            print(
                ("  [" ++ case (BadVer =:= nil orelse BadVer =:= []) of
                    true -> "PASS";
                    false -> "FAIL"
                end ++ "] thread-last-verify-reject")
            ),
            (BadVer =:= nil orelse BadVer =:= [])
        end]
    ),
    Ms = xao_format_ms((sys_time_ns() - T0)),
    print(
        ("SELF-TEST " ++ case al_truthy(AllOk) of
            true -> "ALL PASSED";
            false -> "FAILED"
        end ++ " in " ++ Ms ++ " ms")
    ),
    case al_truthy(AllOk) of
        true -> 0;
        false -> 1
    end.

%% --self-test-in is a hidden entry for the --self-test parent but is reachable by users, and the suite writes fixed file
%% names into <dir>. Refuse unless <dir> is a real directory (not a symlink, no trailing-slash trick), owned by the
%% invoking user, mode 0700 and empty; fail closed if the checking tools are unavailable. Contents are removed afterwards.
% !caps: !exec
% -spec xao_self_test_dir_ok_p(string()) -> boolean().
xao_self_test_dir_ok_p(Dir) ->
    (is_list(Dir) andalso
        (al_len(Dir) > 0) andalso
        (al_car(sys_exec(
            [
                "/bin/sh",
                "-c",
                "d=$1; case $d in */) exit 1;; esac; [ ! -L \"$d\" ] && [ -d \"$d\" ] && [ \"$(/usr/bin/stat -c '%u %a' -- \"$d\")\" = \"$(/usr/bin/id -u) 700\" ] && [ -z \"$(/bin/ls -A -- \"$d\")\" ]",
                "_",
                Dir
            ],
            ""
        )) =:= 0)).

%% Validate the scratch directory passed to --self-test-in, run the suite, and delete all scratch contents.
% !caps: (!io !fs !exec !try)
% -spec xao_run_self_test_in_guarded(string()) -> integer().
xao_run_self_test_in_guarded(Dir) ->
    case al_truthy(xao_self_test_dir_ok_p(Dir)) of
        true ->
            Rc = xao_run_self_test_in(Dir),
            Cl = sys_exec(["/usr/bin/find", Dir, "-mindepth", "1", "-delete"], ""),
            Rc;
        false -> xao_err("--self-test-in requires a fresh empty directory owned by you with mode 0700 (and not a symlink); use --self-test")
    end.

%% Spawn an isolated child --self-test-in process with a private mktemp -d directory and always clean up.
% !caps: (!io !fs !exec)
% -spec xao_run_self_test() -> integer().
xao_run_self_test() ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
            "_",
            "/tmp/alien-opt-test.XXXXXXXX"
        ],
        ""
    ),
    Out = al_nth(1, Ex),
    case ((not (al_car(Ex) =:= 0)) orelse (al_len(Out) =:= 0)) of
        true -> xao_err("could not create private optimizer self-test directory");
        false ->
            TmpDir = case (al_at(Out, -1) =:= 10) of
                true -> al_sub(Out, 0, al_wrap((al_len(Out) - 1)));
                false -> Out
            end,
            Child = sys_exec(["/proc/self/exe", "--self-test-in", TmpDir], ""),
            Cleanup = sys_exec(["/usr/bin/rm", "-rf", "--", TmpDir], ""),
            case is_list(al_nth(1, Child)) of
                true -> xao_write_stdout(al_nth(1, Child));
                false -> nil
            end,
            case (is_list(al_nth(2, Child)) andalso (al_len(al_nth(2, Child)) > 0)) of
                true -> xao_write_stderr(al_nth(2, Child));
                false -> nil
            end,
            case (not (al_car(Cleanup) =:= 0)) of
                true -> xao_err("could not remove private optimizer self-test directory");
                false -> case (al_car(Child) =:= 0) of
                    true -> 0;
                    false -> xao_err(("optimizer self-test failed (child exit " ++ al_str(al_car(Child)) ++ ")"))
                end
            end
    end.

%% Print CLI usage and option descriptions for alien-opt.
% !caps: !io
xao_print_help() ->
    print("Alien Proof-Carrying E-Graph AST Optimizer"),
    print(""),
    print("Usage: alien-opt [options]"),
    print("  --file <in.aln>                 Input Alien source file to optimize"),
    print("  --out <out.aln>                 Output optimized Alien path (default: stdout)"),
    print("  --lib-dir <dir>                 Module search root for (import ...) (repeatable)"),
    print("  --emit-lean-proof <out.lean>    Emit kernel-checkable Lean 4 optimization certificate"),
    print("  --laws <laws.aln>              Optional custom (law ...) / (bidi-law ...) file"),
    print("  --iters <N>                     Max e-graph saturation iterations (default: 4)"),
    print("  --node-cap <N>                  Max e-nodes per expression (default: 250)"),
    print("  --stats                         Print OPT stats line"),
    print("  --list-builtin-laws             List built-in rewrite law names (one per line)"),
    print("  --list-builtin-law-definitions  List exact built-in law definitions"),
    print("  --self-test                     Run built-in verification & parity test suite"),
    print("  --help, -h                      Show this help message"),
    0.

%% Serialize a compiled built-in law's patterns and guards for --list-builtin-law-definitions.
xao_law_definition(Law) ->
    [
        xao_law_name(Law),
        xao_law_bidi(Law),
        xao_law_vars(Law),
        xao_law_lhs(Law),
        xao_law_rhs(Law),
        xao_law_fwd_pure(Law),
        xao_law_bwd_pure(Law),
        xao_law_fwd_reqs(Law),
        xao_law_bwd_reqs(Law)
    ].

%% Print each built-in rewrite law's name or full compiled definition.
% !caps: !io
xao_print_builtin_laws_loop(Laws, Definitions) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> 0;
        false ->
            Law = al_car(Laws),
            print(
                case al_truthy(Definitions) of
                    true -> format_sexp(xao_law_definition(Law));
                    false -> al_str(xao_law_name(Law))
                end
            ),
            xao_print_builtin_laws_loop(al_cdr(Laws), Definitions)
    end.

%% Entrypoint for --list-builtin-laws and --list-builtin-law-definitions.
% !caps: !io
xao_list_builtin_laws(Definitions) ->
    xao_print_builtin_laws_loop(xao_builtin_laws(), Definitions).

%% Construct the default CLI options map (iters=4, node-cap=250, lib-dirs=nil).
% -spec xao_default_opts() -> xao_opts_map().
xao_default_opts() ->
    al_put(al_put(al_put(#{}, "iters", 4), "node-cap", 250), "lib-dirs", nil).

%% Consume a required string option value during CLI argument parsing.
% -spec xao_take_str(string(), xao_str_list(), xao_opts_map(), string()) -> {boolean(), any()}.
xao_take_str(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for " ++ Flag));
        false -> xao_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, al_car(Rest)))
    end.

%% Consume a repeatable --lib-dir option value, preserving CLI order after reversing on use.
% -spec xao_take_lib_dir(string(), xao_str_list(), xao_opts_map()) -> {boolean(), any()}.
xao_take_lib_dir(Flag, Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing value for " ++ Flag));
        false ->
            Prev = maps:get("lib-dirs", Opts, nil),
            xao_parse_args_loop(al_cdr(Rest), al_put(Opts, "lib-dirs", al_cons(al_car(Rest), Prev)))
    end.

%% Consume, parse, and range-check a required non-negative integer option value (0..1000000) during CLI argument parsing.
% -spec xao_take_uint(string(), xao_str_list(), xao_opts_map(), string()) -> {boolean(), any()}.
xao_take_uint(Flag, Rest, Opts, Key) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_cons(nil, ("missing integer value for " ++ Flag));
        false ->
            Val = xao_parse_uint(al_car(Rest)),
            case ((Val =:= nil orelse Val =:= []) orelse (Val > 1000000)) of
                true -> al_cons(nil, ("invalid non-negative integer for " ++ Flag ++ " (expected 0..1000000): " ++ al_car(Rest)));
                false -> xao_parse_args_loop(al_cdr(Rest), al_put(Opts, Key, Val))
            end
    end.

%% Parse alien-opt CLI flags and option arguments into an options map.
% -spec xao_parse_args_loop(xao_str_list(), xao_opts_map()) -> {boolean(), any()}.
xao_parse_args_loop(Args, Opts) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(true, Opts);
        false ->
            A = al_car(Args),
            Rest = al_cdr(Args),
            case ((A =:= "--help") orelse (A =:= "-h")) of
                true -> xao_parse_args_loop(Rest, al_put(Opts, "help", true));
                false -> case (A =:= "--file") of
                    true -> xao_take_str(A, Rest, Opts, "file");
                    false -> case (A =:= "--out") of
                        true -> xao_take_str(A, Rest, Opts, "out");
                        false -> case (A =:= "--lib-dir") of
                            true -> xao_take_lib_dir(A, Rest, Opts);
                            false -> case (A =:= "--emit-lean-proof") of
                                true -> xao_take_str(A, Rest, Opts, "emit-lean-proof");
                                false -> case (A =:= "--laws") of
                                    true -> xao_take_str(A, Rest, Opts, "laws");
                                    false -> case (A =:= "--iters") of
                                        true -> xao_take_uint(A, Rest, Opts, "iters");
                                        false -> case (A =:= "--node-cap") of
                                            true -> xao_take_uint(A, Rest, Opts, "node-cap");
                                            false -> case (A =:= "--stats") of
                                                true -> xao_parse_args_loop(Rest, al_put(Opts, "stats", true));
                                                false -> case (A =:= "--list-builtin-laws") of
                                                    true -> xao_parse_args_loop(Rest, al_put(Opts, "list-builtin-laws", true));
                                                    false -> case (A =:= "--list-builtin-law-definitions") of
                                                        true -> xao_parse_args_loop(Rest, al_put(Opts, "list-builtin-law-definitions", true));
                                                        false -> case (A =:= "--self-test-in") of
                                                            true -> xao_take_str(A, Rest, Opts, "self-test-in");
                                                            false -> case (A =:= "--self-test") of
                                                                true -> xao_parse_args_loop(Rest, al_put(Opts, "self-test", true));
                                                                false -> case (A =:= "--") of
                                                                    true -> al_cons(true, Opts);
                                                                    false -> al_cons(nil, ("unknown argument: " ++ A))
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Record a macro name in unqualified, module-qualified, and alias-qualified forms for the macro-call guard.
% -spec xao_mg_add_macro(atom(), any(), any(), xao_sym_set()) -> xao_sym_set().
xao_mg_add_macro(Name, Mname, Alias, M) ->
    M1 = al_put(M, Name, true),
    M2 = case (Mname =:= nil orelse Mname =:= []) of
        true -> M1;
        false -> al_put(M1, al_sym((Mname ++ "/" ++ al_str(Name))), true)
    end,
    case (Alias =:= nil orelse Alias =:= []) of
        true -> M2;
        false -> al_put(M2, al_sym((Alias ++ "/" ++ al_str(Name))), true)
    end.

%% Collect all defmacro names defined directly or inside nested (module ...) forms.
% -spec xao_mg_collect(list(any()), any(), any(), xao_sym_set()) -> xao_sym_set().
xao_mg_collect(Forms, Mname, Alias, M) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> M;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= defmacro) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_car(al_cdr(F)))) of
                true -> xao_mg_collect(al_cdr(Forms), Mname, Alias, xao_mg_add_macro(al_car(al_cdr(F)), Mname, Alias, M));
                false -> case ((is_list(F) andalso F =/= []) andalso
                    (al_car(F) =:= module) andalso
                    al_truthy(xao_proper_list_p(F))) of
                    true -> Subm = case (al_pairp(al_cdr(F)) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> string:lowercase(al_str(al_car(al_cdr(F))));
                        false -> Mname
                    end,
                    SubAl = case ((not (Mname =:= nil orelse Mname =:= [])) andalso (Subm =:= Mname)) of
                        true -> Alias;
                        false -> nil
                    end,
                    xao_mg_collect(al_cdr(Forms), Mname, Alias, xao_mg_collect(al_cdr(al_cdr(F)), Subm, SubAl, M));
                    false -> xao_mg_collect(al_cdr(Forms), Mname, Alias, M)
                end
            end
    end.

%% Collect defmacro names from an in-file `(module <target-mname> ...)` definition under both module and `:as` alias prefixes.
% -spec xao_mg_collect_in_file_mod(list(any()), string(), any(), xao_sym_set()) -> xao_sym_set().
xao_mg_collect_in_file_mod(Forms, TargetMname, Alias, M) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> M;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                al_truthy(xao_proper_list_p(F)) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_car(al_cdr(F)))) of
                true ->
                    Subm = string:lowercase(al_str(al_car(al_cdr(F)))),
                    M1 = case (Subm =:= TargetMname) of
                        true -> xao_mg_collect(al_cdr(al_cdr(F)), TargetMname, Alias, M);
                        false -> xao_mg_collect_in_file_mod(al_cdr(al_cdr(F)), TargetMname, Alias, M)
                    end,
                    xao_mg_collect_in_file_mod(al_cdr(Forms), TargetMname, Alias, M1);
                false -> xao_mg_collect_in_file_mod(al_cdr(Forms), TargetMname, Alias, M)
            end
    end.

%% all (import ...) forms, recursing into (module ...) bodies
% -spec xao_mg_imports(list(any()), list(any())) -> list(any()).
xao_mg_imports(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= import)) of
                true -> xao_mg_imports(al_cdr(Forms), al_cons(F, Acc));
                false -> case ((is_list(F) andalso F =/= []) andalso
                    (al_car(F) =:= module) andalso
                    al_truthy(xao_proper_list_p(F))) of
                    true -> xao_mg_imports(al_cdr(Forms), xao_mg_imports(al_cdr(al_cdr(F)), Acc));
                    false -> xao_mg_imports(al_cdr(Forms), Acc)
                end
            end
    end.

%% Check whether an imported module name is already defined inside the current source file.
% -spec xao_mg_in_file_module_p(list(any()), string()) -> boolean().
xao_mg_in_file_module_p(Forms, Mname) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                al_truthy(xao_proper_list_p(F)) andalso
                is_atom(al_car(al_cdr(F)))) of
                true -> case (string:lowercase(al_str(al_car(al_cdr(F)))) =:= Mname) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case xao_mg_in_file_module_p(al_cdr(al_cdr(F)), Mname) of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                xao_mg_in_file_module_p(al_cdr(Forms), Mname)
                        end
                end;
                false -> xao_mg_in_file_module_p(al_cdr(Forms), Mname)
            end
    end.

%% Return true if a string contains a '/' separator byte.
% -spec xao_str_has_slash(string()) -> boolean().
xao_str_has_slash(S) ->
    xao_str_has_slash_loop(S, 0).

%% Byte-scan loop testing whether a string contains '/'.
% -spec xao_str_has_slash_loop(string(), integer()) -> boolean().
xao_str_has_slash_loop(S, I) ->
    case (I >= al_len(S)) of
        true -> nil;
        false -> case (al_at(S, I) =:= 47) of
            true -> true;
            false -> xao_str_has_slash_loop(S, al_wrap((I + 1)))
        end
    end.

%% Probe candidate search roots in order for a validated module relative path, failing closed on stat I/O errors.
% !caps: (!fs-ro !try)
% -spec xao_mg_find_mod_in_roots(xao_str_list(), string(), any()) -> any().
xao_mg_find_mod_in_roots(Roots, Rel1, Rel2) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> nil;
        false ->
            Root = al_car(Roots),
            P1 = xao_path_join(Root, Rel1),
            R1 = xao_mod_file_probe(P1),
            case (R1 =:= err) of
                true -> err;
                false -> case (R1 =:= true) of
                    true -> P1;
                    false -> case (not (Rel2 =:= nil orelse Rel2 =:= [])) of
                        true -> P2 = xao_path_join(Root, Rel2),
                        R2 = xao_mod_file_probe(P2),
                        case (R2 =:= err) of
                            true -> err;
                            false -> case (R2 =:= true) of
                                true -> P2;
                                false -> xao_mg_find_mod_in_roots(al_cdr(Roots), Rel1, Rel2)
                            end
                        end;
                        false -> xao_mg_find_mod_in_roots(al_cdr(Roots), Rel1, Rel2)
                    end
                end
            end
    end.

%% Locate an external module file across entry-dir and --lib-dir roots using dotted-to-path mapping.
% !caps: (!fs-ro !try)
% -spec xao_mg_find_mod_file(xao_str_list(), string(), string()) -> any().
xao_mg_find_mod_file(Roots, RawName, Mname) ->
    Rel1 = xao_mod_name_to_relpath(RawName),
    Rel2 = case (RawName =:= Mname) of
        true -> nil;
        false -> xao_mod_name_to_relpath(Mname)
    end,
    xao_mg_find_mod_in_roots(Roots, Rel1, Rel2).

%% Resolve (import ...) declarations recursively across entry-dir and --lib-dir roots, returning macros, unresolved flag, exports, leaked top shadows, external strict flag, and visited paths.
% !caps: (!fs-ro !try)
% -spec xao_mg_import_loop(list(any()), list(any()), xao_str_list(), xao_sym_set(), boolean(), xao_mod_exports(), xao_shadow_set(), boolean(), xao_str_set()) -> {values, xao_sym_set(), boolean(), xao_mod_exports(), xao_shadow_set(), boolean(), xao_str_set()}.
xao_mg_import_loop(Imps, Forms, SearchRoots, M, Unres, ModExps, ExtTop, ExtStrict, Visited) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> {values, M, Unres, ModExps, ExtTop, ExtStrict, Visited};
        false ->
            Imp = al_car(Imps),
            RawName = case (al_pairp(al_cdr(Imp)) andalso is_atom(al_car(al_cdr(Imp)))) of
                true -> al_str(al_car(al_cdr(Imp)));
                false -> nil
            end,
            Mname = case (RawName =:= nil orelse RawName =:= []) of
                true -> nil;
                false -> string:lowercase(RawName)
            end,
            Opts = case ((not (RawName =:= nil orelse RawName =:= [])) andalso al_truthy(xao_proper_list_p(Imp))) of
                true -> xao_parse_import_opts_strict(al_cdr(al_cdr(Imp)), nil, nil, nil);
                false -> al_vec([nil, nil, nil, nil])
            end,
            OptsOk = al_at(Opts, 0),
            Alias = al_at(Opts, 1),
            case ((RawName =:= nil orelse RawName =:= []) orelse
                (OptsOk =:= nil orelse OptsOk =:= []) orelse
                (not al_truthy(xao_valid_mod_name_p(RawName)))) of
                true -> xao_mg_import_loop(al_cdr(Imps), Forms, SearchRoots, M, true, ModExps, ExtTop, ExtStrict, Visited);
                false -> case al_truthy(xao_mg_in_file_module_p(Forms, Mname)) of
                    true -> M1 = xao_mg_collect_in_file_mod(Forms, Mname, Alias, M),
                    xao_mg_import_loop(al_cdr(Imps), Forms, SearchRoots, M1, Unres, ModExps, ExtTop, ExtStrict, Visited);
                    false -> Path = xao_mg_find_mod_file(SearchRoots, RawName, Mname),
                    case ((Path =:= nil orelse Path =:= []) orelse (Path =:= err)) of
                        true -> xao_mg_import_loop(al_cdr(Imps), Forms, SearchRoots, M, true, ModExps, ExtTop, ExtStrict, Visited);
                        false ->
                            Rd = al_try(fun() -> read_file(Path) end),
                            case (not (al_at(Rd, 0) =:= ok)) of
                                true -> xao_mg_import_loop(al_cdr(Imps), Forms, SearchRoots, M, true, ModExps, ExtTop, ExtStrict, Visited);
                                false ->
                                    Pr = xao_parse_program_raw(al_at(Rd, 1)),
                                    case al_null(al_car(Pr)) of
                                        true -> xao_mg_import_loop(al_cdr(Imps), Forms, SearchRoots, M, true, ModExps, ExtTop, ExtStrict, Visited);
                                        false ->
                                            ExtForms = al_cdr(Pr),
                                            M1_1 = xao_mg_collect(ExtForms, Mname, Alias, M),
                                            case maps:is_key(Path, Visited) of
                                                true -> xao_mg_import_loop(
                                                    al_cdr(Imps),
                                                    Forms,
                                                    SearchRoots,
                                                    M1_1,
                                                    Unres,
                                                    ModExps,
                                                    ExtTop,
                                                    ExtStrict,
                                                    Visited
                                                );
                                                false -> case (al_len(Visited) >= 256) of
                                                    true -> xao_mg_import_loop(
                                                        al_cdr(Imps),
                                                        Forms,
                                                        SearchRoots,
                                                        M1_1,
                                                        true,
                                                        ModExps,
                                                        ExtTop,
                                                        ExtStrict,
                                                        Visited
                                                    );
                                                    false -> Vis1 = al_put(Visited, Path, true),
                                                    SubImps = xao_mg_imports(ExtForms, nil),
                                                    {values, M2, Unres2, Me2, Et2, Es2, Vis2} = xao_mg_import_loop(SubImps, ExtForms, SearchRoots, M1_1, Unres, ModExps, ExtTop, ExtStrict, Vis1),
                                                    Me3 = xao_collect_ext_mod_exports(ExtForms, Mname, Me2),
                                                    ScExt = xao_mg_scan_toplevel(ExtForms, Es2, M2),
                                                    Es3 = al_car(ScExt),
                                                    M3 = al_cdr(ScExt),
                                                    EtLocal = xao_apply_imports_in_body(ExtForms, Me3, xao_collect_top_shadow(ExtForms, #{})),
                                                    Et3 = xao_shadow_merge(Et2, EtLocal),
                                                    xao_mg_import_loop(al_cdr(Imps), Forms, SearchRoots, M3, Unres2, Me3, Et3, Es3, Vis2)
                                                end
                                            end
                                    end
                            end
                    end
                end
            end
    end.

%% Stack-walk an expression to detect any list headed by a known macro name. Quoted data is walked too: `(quote ...)`
%% is also a case/cond/match clause or a binding named quote, and over-approximating only keeps more defs verbatim.
% -spec xao_mg_walk(list(any()), any()) -> boolean().
xao_mg_walk(Stk, Macros) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xao_mg_walk(al_cdr(Stk), Macros);
                false -> case (is_atom(al_car(E)) andalso maps:is_key(al_car(E), Macros)) of
                    true -> true;
                    false -> xao_mg_walk(xao_mg_push_elems(E, al_cdr(Stk)), Macros)
                end
            end
    end.

%% Push proper list elements onto the macro-guard traversal stack.
% -spec xao_mg_push_elems(any(), list(any())) -> list(any()).
xao_mg_push_elems(L, Stk) ->
    case (is_list(L) andalso L =/= []) of
        true -> xao_mg_push_elems(al_cdr(L), al_cons(al_car(L), Stk));
        false -> Stk
    end.

%% Module form shape the optimizer recurses into (shared by the optimizer, the protect pass and the restore pass).
% -spec xao_opt_module_form_p(any()) -> boolean().
xao_opt_module_form_p(F) ->
    ((is_list(F) andalso F =/= []) andalso
        (al_car(F) =:= module) andalso
        (xao_proper_list_len(F) >= 2) andalso
        is_atom(al_car(al_cdr(F)))).

%% Def form the optimizer would rewrite whose tail mentions a known macro call, so it must be kept verbatim.
% -spec xao_mg_guarded_def_p(any(), any()) -> boolean().
xao_mg_guarded_def_p(F, Macros) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case al_truthy(xao_defun_head_p(al_car(F))) of
                true ->
                    case (xao_proper_list_len(F) >= 4) of
                        true ->
                            case al_truthy(xao_fn_hdr_valid_p(al_car(al_cdr(F)))) of
                                true ->
                                    case al_truthy(xao_proper_list_p(al_nth(2, F))) of
                                        true ->
                                            xao_mg_walk(al_cdr(al_cdr(al_cdr(F))), Macros);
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

%% Swap each guarded def for a same-header placeholder with an atom body (never rewritten, still shadows its name);
%% returns (values forms count). Nothing in-band marks it: the restore pass matches forms by position.
% -spec xao_mg_protect_loop(list(any()), any(), list(any()), integer()) -> {values, list(any()), integer()}.
xao_mg_protect_loop(Forms, Macros, Acc, N) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, lists:reverse(Acc), N};
        false ->
            F = al_car(Forms),
            case al_truthy(xao_opt_module_form_p(F)) of
                true -> {values, Sub, N2} = xao_mg_protect_loop(al_cdr(al_cdr(F)), Macros, nil, N),
                xao_mg_protect_loop(
                    al_cdr(Forms),
                    Macros,
                    al_cons([module | al_cons(al_car(al_cdr(F)), Sub)], Acc),
                    N2
                );
                false -> case al_truthy(xao_mg_guarded_def_p(F, Macros)) of
                    true -> xao_mg_protect_loop(
                        al_cdr(Forms),
                        Macros,
                        al_cons([al_car(F), al_car(al_cdr(F)), al_nth(2, F), nil], Acc),
                        al_wrap((N + 1))
                    );
                    false -> xao_mg_protect_loop(al_cdr(Forms), Macros, al_cons(F, Acc), N)
                end
            end
    end.

%% Walk original and optimized forms in lockstep (the optimizer keeps form count and order), putting every guarded
%% def back verbatim; returns (ok . forms), ok = nil on any shape mismatch so the caller can fail closed.
% -spec xao_mg_restore_loop(list(any()), list(any()), any(), list(any())) -> {boolean(), any()}.
xao_mg_restore_loop(Forms, Oforms, Macros, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> case (Oforms =:= nil orelse Oforms =:= []) of
            true -> al_cons(true, lists:reverse(Acc));
            false -> [nil]
        end;
        false -> case (not (is_list(Oforms) andalso Oforms =/= [])) of
            true -> [nil];
            false -> F = al_car(Forms),
            Of = al_car(Oforms),
            case al_truthy(xao_opt_module_form_p(F)) of
                true -> case ((is_list(Of) andalso Of =/= []) andalso
                    (al_car(Of) =:= module) andalso
                    al_pairp(al_cdr(Of)) andalso
                    (al_car(al_cdr(Of)) =:= al_car(al_cdr(F)))) of
                    true ->
                        Sub = xao_mg_restore_loop(al_cdr(al_cdr(F)), al_cdr(al_cdr(Of)), Macros, nil),
                        case al_truthy(al_car(Sub)) of
                            true ->
                                xao_mg_restore_loop(
                                    al_cdr(Forms),
                                    al_cdr(Oforms),
                                    Macros,
                                    al_cons([module | al_cons(al_car(al_cdr(F)), al_cdr(Sub))], Acc)
                                );
                            false -> Sub
                        end;
                    false -> [nil]
                end;
                false -> case al_truthy(xao_mg_guarded_def_p(F, Macros)) of
                    true -> xao_mg_restore_loop(al_cdr(Forms), al_cdr(Oforms), Macros, al_cons(F, Acc));
                    false -> xao_mg_restore_loop(al_cdr(Forms), al_cdr(Oforms), Macros, al_cons(Of, Acc))
                end
            end
        end
    end.

%% Top-level forms that can only define/declare something by themselves.  ANY other top-level form is a
%% macro call (or unknown form) that may itself generate defmacro/def forms alien-opt cannot see, so the whole file
%% then falls back to strict mode (every call head must be a core form/builtin or defined by a literal def here).
% -spec xao_mg_decl_head_p(atom()) -> boolean().
xao_mg_decl_head_p(Hd) ->
    case xao_defun_head_p(Hd) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Hd =:= defmacro) orelse
                (Hd =:= defstruct) orelse
                (Hd =:= struct) orelse
                (Hd =:= data) orelse
                (Hd =:= type) orelse
                (Hd =:= module) orelse
                (Hd =:= import) orelse
                (Hd =:= export))
    end.

%% Test whether a form mentions a given symbol anywhere in its tree, vectors included (used to spot macro-generating
%% macros).
% -spec xao_mg_mentions_p(list(any()), atom()) -> boolean().
xao_mg_mentions_p(Stk, Sym) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            case (is_list(E) andalso E =/= []) of
                true -> xao_mg_mentions_p([al_car(E) | al_cons(al_cdr(E), al_cdr(Stk))], Sym);
                false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                    true -> xao_mg_mentions_p(xao_push_vec_elems(E, al_wrap((al_len(E) - 1)), al_cdr(Stk)), Sym);
                    false -> case (E =:= Sym) of
                        true -> true;
                        false -> xao_mg_mentions_p(al_cdr(Stk), Sym)
                    end
                end
            end
    end.

%% Every symbol atom under the forms, vectors included (an unquote inside a quasiquoted #(...) is code), is a possible
%% generated macro name.
% -spec xao_mg_add_atoms(list(any()), xao_sym_set()) -> xao_sym_set().
xao_mg_add_atoms(Stk, M) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> M;
        false ->
            E = al_car(Stk),
            case (is_list(E) andalso E =/= []) of
                true -> xao_mg_add_atoms([al_car(E) | al_cons(al_cdr(E), al_cdr(Stk))], M);
                false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                    true -> xao_mg_add_atoms(xao_push_vec_elems(E, al_wrap((al_len(E) - 1)), al_cdr(Stk)), M);
                    false -> case (is_atom(E) andalso (not (E =:= nil orelse E =:= []))) of
                        true -> xao_mg_add_atoms(al_cdr(Stk), al_put(M, E, true));
                        false -> xao_mg_add_atoms(al_cdr(Stk), M)
                    end
                end
            end
    end.

%% Returns (cons strict-p macro-map). A form headed by a known macro is a macro call even when its name is a declaration
%% keyword the compiler does not reserve for macros (`type`), so it makes the file strict.
% -spec xao_mg_scan_toplevel(list(any()), boolean(), xao_sym_set()) -> {boolean(), xao_sym_set()}.
xao_mg_scan_toplevel(Forms, Strict, M) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Strict, M);
        false ->
            F = al_car(Forms),
            case (not (is_list(F) andalso F =/= [])) of
                true -> xao_mg_scan_toplevel(al_cdr(Forms), Strict, M);
                false -> case (is_atom(al_car(F)) andalso (al_car(F) =:= module) andalso al_truthy(xao_proper_list_p(F))) of
                    true -> R = xao_mg_scan_toplevel(al_cdr(al_cdr(F)), Strict, M),
                    xao_mg_scan_toplevel(al_cdr(Forms), al_car(R), al_cdr(R));
                    false -> case (is_atom(al_car(F)) andalso
                        al_truthy(xao_mg_decl_head_p(al_car(F))) andalso
                        (not maps:is_key(al_car(F), M))) of
                        true -> xao_mg_scan_toplevel(
                            al_cdr(Forms),
                            case Strict of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (al_car(F) =:= defmacro) of
                                        true ->
                                            xao_mg_mentions_p([al_cdr(F)], defmacro);
                                        false -> nil
                                    end
                            end,
                            M
                        );
                        false -> xao_mg_scan_toplevel(al_cdr(Forms), true, xao_mg_add_atoms([F], M))
                    end
                end
            end
    end.

%% Count valid defun forms at top level and inside modules (for fail-closed stats when imports are unresolved).
% -spec xao_count_defuns(list(any()), integer()) -> integer().
xao_count_defuns(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= module) andalso
                (xao_proper_list_len(F) >= 2) andalso
                is_atom(al_car(al_cdr(F)))) of
                true -> xao_count_defuns(al_cdr(Forms), xao_count_defuns(al_cdr(al_cdr(F)), Acc));
                false -> case ((is_list(F) andalso F =/= []) andalso
                    al_truthy(xao_defun_head_p(al_car(F))) andalso
                    (xao_proper_list_len(F) >= 4) andalso
                    al_truthy(xao_fn_hdr_valid_p(al_car(al_cdr(F)))) andalso
                    al_truthy(xao_proper_list_p(al_nth(2, F)))) of
                    true -> xao_count_defuns(al_cdr(Forms), al_wrap((Acc + 1)));
                    false -> xao_count_defuns(al_cdr(Forms), Acc)
                end
            end
    end.

%% Resolve imports across dir and repeatable lib-dirs once for the guard and the ->> check:
%% #(macros unresolved-p mod-exports ext-top-shadow ext-strict-p).
% !caps: (!fs-ro !try)
% -spec xao_mg_resolve(list(any()), string(), xao_str_list()) -> list().
xao_mg_resolve(Forms, Dir, LibDirs) ->
    M0 = xao_mg_collect(Forms, nil, nil, #{}),
    Me0 = xao_collect_mod_exports_with_imps(Forms, xao_collect_mod_exports(Forms, #{})),
    {values, M1, Unres, ModExps, ExtTop, ExtStrict, _Vis} = xao_mg_import_loop(
        xao_mg_imports(Forms, nil),
        Forms,
        al_cons(Dir, LibDirs),
        M0,
        nil,
        Me0,
        #{},
        nil,
        #{}
    ),
    al_vec([M1, Unres, ModExps, ExtTop, ExtStrict]).

%% Fail-closed result: every form kept verbatim, defuns counted, rewritten=0 verified=0, no Lean certificate records.
% -spec xao_guard_keep_all(list(any())) -> any().
xao_guard_keep_all(Forms) ->
    N = xao_prog_ast_size(Forms),
    {values, Forms, al_vec([xao_count_defuns(Forms, 0), 0, 0, N, N, 0]), nil}.

%% Guarded optimizer over a precomputed resolution. Fails closed (nothing rewritten) on an unresolved import or when a
%% top-level macro call or macro-generating macro (here or in an imported file) may define, or shadow, any built-in;
%% otherwise defs that call known macros are kept verbatim and restored by position.
% -spec xao_optimize_program_guarded_res(list(any()), any(), integer(), integer(), boolean(), list()) -> any().
xao_optimize_program_guarded_res(Forms, Laws, MaxIters, NodeCap, RequireLeanCert, Res) ->
    case (al_truthy(al_at(Res, 1)) orelse al_truthy(al_at(Res, 4))) of
        true -> xao_guard_keep_all(Forms);
        false ->
            Sc = xao_mg_scan_toplevel(Forms, nil, al_at(Res, 0)),
            Macros = al_cdr(Sc),
            case al_truthy(al_car(Sc)) of
                true -> xao_guard_keep_all(Forms);
                false ->
                    ModExps1 = xao_collect_mod_exports_with_imps(Forms, al_at(Res, 2)),
                    Top0 = xao_shadow_merge(al_at(Res, 3), xao_collect_top_shadow(Forms, #{})),
                    Shadow = xao_apply_imports_in_body(Forms, ModExps1, Top0),
                    case (al_len(Macros) =:= 0) of
                        true ->
                            xao_optimize_program_cert_with_shadow_ex(
                                Forms,
                                Laws,
                                MaxIters,
                                NodeCap,
                                RequireLeanCert,
                                Shadow,
                                ModExps1
                            );
                        false ->
                            {values, Pforms, N} = xao_mg_protect_loop(Forms, Macros, nil, 0),
                            case (N =:= 0) of
                                true ->
                                    xao_optimize_program_cert_with_shadow_ex(
                                        Forms,
                                        Laws,
                                        MaxIters,
                                        NodeCap,
                                        RequireLeanCert,
                                        Shadow,
                                        ModExps1
                                    );
                                false ->
                                    {values, Oforms, Sv, Crecs} = xao_optimize_program_cert_with_shadow_ex(
                                        Pforms,
                                        Laws,
                                        MaxIters,
                                        NodeCap,
                                        RequireLeanCert,
                                        Shadow,
                                        ModExps1
                                    ),
                                    Rr = xao_mg_restore_loop(Forms, Oforms, Macros, nil),
                                    case al_null(al_car(Rr)) of
                                        true -> xao_guard_keep_all(Forms);
                                        false ->
                                            Rforms = al_cdr(Rr),
                                            Onodes = xao_prog_ast_size(Forms),
                                            Nnodes = case (al_at(Sv, 1) =:= 0) of
                                                true -> Onodes;
                                                false -> xao_prog_ast_size(Rforms)
                                            end,
                                            {values, Rforms, al_vec([al_at(Sv, 0), al_at(Sv, 1), al_at(Sv, 2), Onodes, Nnodes, al_at(Sv, 5)]), Crecs}
                                    end
                            end
                    end
            end
    end.

%% Guarded optimizer resolving imports across dir and repeatable lib-dirs, failing closed on any unresolved or malformed import.
% !caps: (!fs-ro !try)
% -spec xao_optimize_program_guarded_ex(list(any()), any(), integer(), integer(), boolean(), string(), xao_str_list()) -> any().
xao_optimize_program_guarded_ex(Forms, Laws, MaxIters, NodeCap, RequireLeanCert, Dir, LibDirs) ->
    xao_optimize_program_guarded_res(
        Forms,
        Laws,
        MaxIters,
        NodeCap,
        RequireLeanCert,
        xao_mg_resolve(Forms, Dir, LibDirs)
    ).

%% Protect, optimize, and restore using entry directory dir with no additional --lib-dir search roots.
% !caps: (!fs-ro !try)
% -spec xao_optimize_program_guarded(list(any()), any(), integer(), integer(), boolean(), string()) -> any().
xao_optimize_program_guarded(Forms, Laws, MaxIters, NodeCap, RequireLeanCert, Dir) ->
    xao_optimize_program_guarded_ex(Forms, Laws, MaxIters, NodeCap, RequireLeanCert, Dir, nil).

%% one stderr note per custom law (not a built-in) that the differential check cannot evaluate
% !caps: (!io !fs)
% -spec xao_law_notes_loop(list(list()), xao_sym_set()) -> any().
xao_law_notes_loop(Laws, Bmap) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> nil;
        false ->
            case maps:is_key(xao_law_name(al_car(Laws)), Bmap) of
                true -> nil;
                false -> xao_law_unchecked_note(al_car(Laws))
            end,
            xao_law_notes_loop(al_cdr(Laws), Bmap)
    end.

%% Format the single-line OPT summary showing defun, rewrite, verified, custom, AST-node, and timing stats.
% -spec xao_format_stats(integer(), integer(), integer(), integer(), boolean(), integer(), integer(), integer()) -> string().
xao_format_stats(Dcnt, Rcnt, Vcnt, Ucnt, Custom, Onodes, Nnodes, Ms) ->
    ("OPT defuns=" ++ al_str(Dcnt) ++ " rewritten=" ++ al_str(Rcnt) ++ " verified=" ++ al_str(Vcnt) ++ case al_truthy(Custom) of
    true -> (" unverified_custom=" ++ al_str(Ucnt));
    false -> ""
end ++ " orig_nodes=" ++ al_str(Onodes) ++ " opt_nodes=" ++ al_str(Nnodes) ++ " ms=" ++ al_str(Ms)).

%% CLI reader: parse a file, resolve its imports once, then reject dotted code and malformed ->> outside known
%% macro-call arguments (precise unless the guard keeps the program verbatim); returns (t . #(forms res)) or (nil . msg).
% !caps: (!fs-ro !try)
% -spec xao_parse_program_file(string(), xao_str_list()) -> {boolean(), any()}.
xao_parse_program_file(InPath, LibDirs) ->
    Rd = al_try(fun() -> read_file(InPath) end),
    case (not (al_at(Rd, 0) =:= ok)) of
        true -> al_cons(nil, ("cannot read file: " ++ InPath));
        false ->
            Src = al_at(Rd, 1),
            R = xao_parse_program_raw(Src),
            case al_null(al_car(R)) of
                true -> al_cons(nil, ("parse error in " ++ InPath ++ ": " ++ al_cdr(R)));
                false ->
                    Forms = al_cdr(R),
                    Res = xao_mg_resolve(Forms, xao_dirname(InPath), LibDirs),
                    Err = xao_check_res(Forms, Src, Res),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> al_cons(true, al_vec([Forms, Res]));
                        false -> al_cons(nil, ("parse error in " ++ InPath ++ ": " ++ Err))
                    end
            end
    end.

%% Driver for --file mode: load laws, parse program, run guarded optimization, emit Lean cert, write output and stats.
% !caps: (!io !fs !try)
% -spec xao_run_optimize_file(xao_opts_map()) -> integer().
xao_run_optimize_file(Opts) ->
    InPath = maps:get("file", Opts, nil),
    LawsPath = maps:get("laws", Opts, nil),
    LeanProofPath = maps:get("emit-lean-proof", Opts, nil),
    LibDirs = lists:reverse(maps:get("lib-dirs", Opts, nil)),
    LibErr = xao_validate_lib_dirs(LibDirs),
    case (InPath =:= nil orelse InPath =:= []) of
        true -> xao_err("missing --file <in.aln> (or pass --self-test / --list-builtin-laws / --help)");
        false -> case (not (LibErr =:= nil orelse LibErr =:= [])) of
            true -> xao_err(LibErr);
            false -> case ((not (LawsPath =:= nil orelse LawsPath =:= [])) andalso
                (not (LeanProofPath =:= nil orelse LeanProofPath =:= []))) of
                true -> xao_err("--laws cannot be combined with --emit-lean-proof: custom uncertified laws cannot be emitted into a Lean 4 certificate");
                false -> case (not al_truthy(xao_regular_file_p(InPath))) of
                    true -> xao_err(("input file not found: " ++ InPath));
                    false -> T0 = sys_time_ns(),
                    BaseLaws = xao_builtin_laws(),
                    xao_let_ok_or(
                        fun xao_err/1,
                        (laws(
                            case (LawsPath =:= nil orelse LawsPath =:= []) of
                                true -> al_cons(true, BaseLaws);
                                false ->
                                    xao_let_ok(
                                        (claws(xao_load_laws_file(LawsPath)))(),
                                        [al_cons(true, xao_append_fast(BaseLaws, claws))]
                                    )
                            end
                        ))(pf(xao_parse_program_file(InPath, LibDirs))),
                        [begin
                            Iters = maps:get("iters", Opts, nil),
                            Ncap = maps:get("node-cap", Opts, nil),
                            OutPath = maps:get("out", Opts, nil),
                            WantStats = maps:get("stats", Opts, nil),
                            {values, Oforms, Sv, Crecs} = xao_optimize_program_guarded_res(
                                al_at(pf, 0),
                                laws,
                                Iters,
                                Ncap,
                                (not (LeanProofPath =:= nil orelse LeanProofPath =:= [])),
                                al_at(pf, 1)
                            ),
                            Dcnt = al_at(Sv, 0),
                            Rcnt = al_at(Sv, 1),
                            Vcnt = al_at(Sv, 2),
                            Onodes = al_at(Sv, 3),
                            Nnodes = al_at(Sv, 4),
                            OutTxt = xao_format_out(Oforms),
                            Ms = xao_ms_since(T0),
                            StLine = xao_format_stats(
                                Dcnt,
                                Rcnt,
                                Vcnt,
                                al_at(Sv, 5),
                                (not (LawsPath =:= nil orelse LawsPath =:= [])),
                                Onodes,
                                Nnodes,
                                Ms
                            ),
                            case (not (LawsPath =:= nil orelse LawsPath =:= [])) of
                                true -> xao_law_notes_loop(laws, xao_builtin_law_names_map());
                                false -> nil
                            end,
                            case (not (LawsPath =:= nil orelse LawsPath =:= [])) of
                                true -> xao_write_stderr(("alien-opt: warning: custom laws from " ++ LawsPath ++ " are TRUSTED, not proven (only a randomised integer sanity check ran); rewrites that use them are reported as unverified_custom=" ++ al_str(al_at(Sv, 5)) ++ ", not verified\n"));
                                false -> nil
                            end,
                            case (not (LeanProofPath =:= nil orelse LeanProofPath =:= [])) of
                                true -> write_file(LeanProofPath, xao_emit_lean_proof_text(Crecs, laws));
                                false -> nil
                            end,
                            case (not (OutPath =:= nil orelse OutPath =:= [])) of
                                true ->
                                    write_file(OutPath, OutTxt),
                                    case al_truthy(WantStats) of
                                        true -> print(StLine);
                                        false -> nil
                                    end;
                                false ->
                                    xao_write_stdout(OutTxt),
                                    case al_truthy(WantStats) of
                                        true -> xao_write_stderr((StLine ++ "\n"));
                                        false -> nil
                                    end
                            end,
                            0
                        end]
                    )
                end
            end
        end
    end.

%% Exported CLI entrypoint dispatching help, built-in law listing, self-test, and file optimization modes.
% !caps: (!io !fs !exec !try)
xa_cli_main() ->
    Argv = sys_argv(),
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    case (Args =:= nil orelse Args =:= []) of
        true -> xao_err("no arguments given (use --help for usage)");
        false ->
            xao_let_ok_or(
                fun xao_err/1,
                (opts(xao_parse_args_loop(Args, xao_default_opts())))(),
                [case al_truthy(maps:get("help", opts, nil)) of
                    true -> xao_print_help();
                    false -> case al_truthy(maps:get("list-builtin-law-definitions", opts, nil)) of
                        true -> xao_list_builtin_laws(true);
                        false -> case al_truthy(maps:get("list-builtin-laws", opts, nil)) of
                            true -> xao_list_builtin_laws(nil);
                            false -> case al_truthy(maps:get("self-test-in", opts, nil)) of
                                true -> xao_run_self_test_in_guarded(maps:get("self-test-in", opts, nil));
                                false -> case al_truthy(maps:get("self-test", opts, nil)) of
                                    true -> xao_run_self_test();
                                    false -> xao_run_optimize_file(opts)
                                end
                            end
                        end
                    end
                end]
            )
    end.

al_toplevel() ->
    xao_builtin_law_suite(
        (rx_fix([al_cons(x, fix)]))(rx_tint([al_cons(x, 'total-int')]), rx_tfix([al_cons(x, 'total-fix')]), rxy_fix_int([al_cons(x, fix), al_cons(y, 'total-int')]), rxy_tint([al_cons(x, 'total-int'), al_cons(y, 'total-int')]), rxy_fix([al_cons(x, fix), al_cons(y, 'total-fix')]), rxy_tfix([al_cons(x, 'total-fix'), al_cons(y, 'total-fix')]), rxyz_tint([al_cons(x, 'total-int'), al_cons(y, 'total-int'), al_cons(z, 'total-int')]), rxyz_tfix([al_cons(x, 'total-fix'), al_cons(y, 'total-fix'), al_cons(z, 'total-fix')]), rc_total([al_cons(c, total)]), rxs_total([al_cons(xs, total)]), rab_total([al_cons(a, total), al_cons(b, total)])),
        [xao_def_law('add-zero-r', nil, x(), (x + 0), x, [nil, nil, 'rx-fix']), xao_def_law('add-zero-l', nil, x(), (0 + x), x, [nil, nil, 'rx-fix']), xao_def_law('sub-zero-r', nil, x(), (x - 0), x, [nil, nil, 'rx-fix']), xao_def_law('sub-self', nil, x(), (x - x), 0, [x(), nil, 'rx-tint']), xao_def_law('mul-one-r', nil, x(), (x * 1), x, [nil, nil, 'rx-fix']), xao_def_law('mul-one-l', nil, x(), (1 * x), x, [nil, nil, 'rx-fix']), xao_def_law('mul-zero-r', nil, x(), (x * 0), 0, [x(), nil, 'rx-tint']), xao_def_law('mul-zero-l', nil, x(), (0 * x), 0, [x(), nil, 'rx-tint']), xao_def_law('add-sub-cancel', nil, x(y), ((x - y) + y), x, [y(), nil, 'rxy-fix-int']), xao_def_law('sub-add-cancel', nil, x(y), ((x + y) - y), x, [y(), nil, 'rxy-fix-int']), xao_def_law('fxadd-zero-r', nil, x(), al_wrap((x + 0)), x, [nil, nil, 'rx-fix']), xao_def_law('fxadd-zero-l', nil, x(), al_wrap((0 + x)), x, [nil, nil, 'rx-fix']), xao_def_law('fxsub-zero-r', nil, x(), al_wrap((x - 0)), x, [nil, nil, 'rx-fix']), xao_def_law('fxsub-self', nil, x(), al_wrap((x - x)), 0, [x(), nil, 'rx-tfix']), xao_def_law(
            'fxadd-sub-cancel',
            nil,
            x(y),
            al_wrap((al_wrap((x - y)) + y)),
            x,
            [y(), nil, 'rxy-fix']
        ), xao_def_law(
            'fxsub-add-cancel',
            nil,
            x(y),
            al_wrap((al_wrap((x + y)) - y)),
            x,
            [y(), nil, 'rxy-fix']
        ), xao_def_law('fxmul-one-r', nil, x(), al_wrap((x * 1)), x, [nil, nil, 'rx-fix']), xao_def_law('fxmul-one-l', nil, x(), al_wrap((1 * x)), x, [nil, nil, 'rx-fix']), xao_def_law('fxmul-zero-r', nil, x(), al_wrap((x * 0)), 0, [x(), nil, 'rx-tfix']), xao_def_law('fxmul-zero-l', nil, x(), al_wrap((0 * x)), 0, [x(), nil, 'rx-tfix']), xao_def_law('fxmul-2-r', nil, x(), al_wrap((x * 2)), al_wrap((x bsl 1)), []), xao_def_law('fxmul-4-r', nil, x(), al_wrap((x * 4)), al_wrap((x bsl 2)), []), xao_def_law('fxmul-8-r', nil, x(), al_wrap((x * 8)), al_wrap((x bsl 3)), []), xao_def_law('fxmul-2-l', nil, x(), al_wrap((2 * x)), al_wrap((x bsl 1)), []), xao_def_law('fxmul-4-l', nil, x(), al_wrap((4 * x)), al_wrap((x bsl 2)), []), xao_def_law('fxmul-8-l', nil, x(), al_wrap((8 * x)), al_wrap((x bsl 3)), []), xao_def_law('fxand-zero-r', nil, x(), (x band 0), 0, [x(), nil, 'rx-tfix']), xao_def_law('fxand-zero-l', nil, x(), (0 band x), 0, [x(), nil, 'rx-tfix']), xao_def_law('fxor-zero-r', nil, x(), (x bor 0), x, [nil, nil, 'rx-fix']), xao_def_law('fxor-zero-l', nil, x(), (0 bor x), x, [nil, nil, 'rx-fix']), xao_def_law('fxxor-zero-r', nil, x(), (x bxor 0), x, [nil, nil, 'rx-fix']), xao_def_law('fxxor-zero-l', nil, x(), (0 bxor x), x, [nil, nil, 'rx-fix']), xao_def_law('fxxor-self', nil, x(), (x bxor x), 0, [x(), nil, 'rx-tfix']), xao_def_law('fxshl-zero', nil, x(), al_wrap((x bsl 0)), x, [nil, nil, 'rx-fix']), xao_def_law('fxshr-zero', nil, x(), (x bsr 0), x, [nil, nil, 'rx-fix']), xao_def_law('add-comm', true, x(y), (x + y), (y + x), [x(y), x(y), 'rxy-tint', 'rxy-tint']), xao_def_law(
            'add-assoc',
            true,
            x(y, z),
            ((x + y) + z),
            (x + (y + z)),
            [x(y, z), x(y, z), 'rxyz-tint', 'rxyz-tint']
        ), xao_def_law('mul-comm', true, x(y), (x * y), (y * x), [x(y), x(y), 'rxy-tint', 'rxy-tint']), xao_def_law(
            'mul-distrib',
            true,
            x(y, z),
            (x * (y + z)),
            ((x * y) + (x * z)),
            [x(y, z), x(y, z), 'rxyz-tint', 'rxyz-tint']
        ), xao_def_law(
            'fxadd-comm',
            true,
            x(y),
            al_wrap((x + y)),
            al_wrap((y + x)),
            [x(y), x(y), 'rxy-tfix', 'rxy-tfix']
        ), xao_def_law(
            'fxadd-assoc',
            true,
            x(y, z),
            al_wrap((al_wrap((x + y)) + z)),
            al_wrap((x + al_wrap((y + z)))),
            [x(y, z), x(y, z), 'rxyz-tfix', 'rxyz-tfix']
        ), xao_def_law(
            'fxmul-comm',
            true,
            x(y),
            al_wrap((x * y)),
            al_wrap((y * x)),
            [x(y), x(y), 'rxy-tfix', 'rxy-tfix']
        ), xao_def_law(
            'fxmul-distrib',
            true,
            x(y, z),
            al_wrap((x * al_wrap((y + z)))),
            al_wrap((al_wrap((x * y)) + al_wrap((x * z)))),
            [x(y, z), x(y, z), 'rxyz-tfix', 'rxyz-tfix']
        ), xao_def_law(
            'if-true',
            nil,
            a(b),
            case true of
                true -> a;
                false -> b
            end,
            a,
            []
        ), xao_def_law(
            'if-false',
            nil,
            a(b),
            case al_truthy(nil) of
                true -> a;
                false -> b
            end,
            b,
            []
        ), xao_def_law(
            'if-same',
            nil,
            c(a),
            case al_truthy(c) of
                true -> a;
                false -> a
            end,
            a,
            [c(a), nil, 'rc-total']
        ), xao_def_law('and-true', nil, x(), case true of true -> x; false -> nil end, x, []), xao_def_law('and-false', nil, x(), case al_truthy(nil) of true -> x; false -> nil end, nil, []), xao_def_law(
            'or-false',
            nil,
            x(),
            case nil of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> x end,
            x,
            []
        ), xao_def_law(
            'or-true',
            nil,
            x(),
            case true of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> x end,
            true,
            []
        ), xao_def_law('append-nil-l', nil, xs(), (nil ++ xs), xs, [nil, nil, 'rxs-total']), xao_def_law('car-cons', nil, a(b), al_car(al_cons(a, b)), a, [b(), nil, 'rab-total']), xao_def_law('cdr-cons', nil, a(b), al_cdr(al_cons(a, b)), b, [a(), nil, 'rab-total'])]
    ).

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

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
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

