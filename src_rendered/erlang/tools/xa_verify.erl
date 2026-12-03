% [Alien pure view (erlang) | 623 fns, 0 structs | 23 effectful]
% effects: pmap=2
-module(alien_mod).
-export([xan_write_stdout/1, xan_write_stderr/1, xan_err/1, xan_rev_append/2, xan_append_fast/2, xan_list_all_p/2, xan_list_map_rev/3, xan_list_map/2, xan_proper_list_len_loop/2, xan_proper_list_len/1, xan_proper_list_p/1, xan_all_symbols_p/1, xan_law_form_valid_p/1, xan_abs/1, xan_gcd_loop/2, xan_gcd/2, xan_ceil_div/2, xan_regular_file_p/1, xan_format_ms/1, xan_match_at_loop/5, xan_str_starts_with_p/2, xan_str_contains_loop/5, xan_str_contains_p/2, xan_join_loop/4, xan_join/2, xan_json_esc_loop/4, xan_json_str/1, xan_vec_to_list_loop/3, xan_vec_to_list/1, xan_fx_min/0, xan_fx_max/0, xan_i64_raw_min/0, xan_i64_raw_max/0, xan_vlen_max/0, xan_i32_min/0, xan_i32_max/0, xan_i64vec_cap/0, xan_i32vec_cap/0, xan_f32vec_cap/0, xan_u8vec_cap/0, xan_has_f64_p/1, xan_parse_lisp/1, xan_bang_base_p/1, xan_unbang_type_str/1, xan_builtin_type_name_p/1, xan_known_prim_type_p/1, xan_arrow_sym_p/1, xan_sym_bang_p/1, xan_cap_name_valid_p/1, xan_cap_form_p/1, xan_parse_one_cap/1, xan_parse_cap_list_loop/3, xan_parse_fn_cap_spec/1, xan_when_kw_p/1, xan_split_match_clause/1, xan_special_head_p/1, xan_pure_special_p/1, xan_impure_op_p/1, xan_pure_builtin_p/1, xan_reserved_op_p/1, xan_mod_seg_start_p/1, xan_mod_seg_char_p/1, xan_mod_valid_name_loop/5, xan_mod_valid_name_p/1, xan_last_slash_loop/3, xan_has_slash_p/1, xan_mod_qual_sym/2, xan_mod_has_forms_p/1, xan_parse_type_header/1, xan_parse_def_header/1, xan_validate_tparams_loop/3, xan_validate_tparams/2, xan_mod_add_struct_names/3, xan_mod_add_data_var_fields/3, xan_mod_add_data_vars/4, xan_mod_collect_exps/4, xan_mod_scan_body/8, xan_mod_verify_exports/4, xan_mod_parse_import_opts/4, xan_mod_list_to_str_set/2, xan_mod_check_only_exported/3, xan_mod_is_nullary_orig_p/2, xan_mod_add_unqual_exps/8, xan_mod_build_impenv/8, xan_mod_cycle_dfs/4, xan_mod_cycle_imps/5, xan_mod_rewrite_sym/7, xan_mod_rw_type/6, xan_mod_rw_type_list/7, xan_mod_rw_expr_list/8, xan_mod_rw_let_binds/10, xan_mod_rw_pat/7, xan_find_last_dunder_loop/4, xan_mod_is_nullary_qual_p/2, xan_mod_rw_pat_list/8, xan_mod_rw_match_clauses/8, xan_mod_rw_cond_clauses/8, xan_mod_rw_case_clauses/8, xan_mod_rw_expr/7, xan_mod_bind_syms/2, xan_mod_rw_params/9, xan_mod_rw_struct_fields/7, xan_mod_rw_data_vars/7, xan_mod_is_type_head_p/5, xan_mod_is_type_qual_p/2, xan_ret_mentions_result_loop/5, xan_ret_mentions_result_p/5, xan_mod_rw_ret_spec/8, xan_mod_rw_clauses_and_body/8, xan_mod_rw_form/6, xan_mod_rw_form_list/7, xan_mod_collect_all/5, xan_mod_check_cycles/3, xan_mod_flatten_mods/3, xan_mod_collect_top_typs/2, xan_mod_collect_top_defs/2, xan_flatten_modules/1, xan_thread_bad_head_p/1, xan_has_thread_loop/1, xan_thread_used_loop/2, xan_thread_fresh/2, xan_thread_apply_step/2, xan_thread_build_letstar/5, xan_thread_pat_bind_list/2, xan_thread_pat_bind/2, xan_thread_expand_list/5, xan_thread_expand_bnds/7, xan_thread_expand_cond/5, xan_thread_expand_case/5, xan_thread_expand_match/5, xan_thread_expand_expr/4, xan_thread_expand_params/5, xan_thread_expand_rest/4, xan_thread_expand_top_loop/4, xan_expand_thread_forms/1, xan_valid_bang_type_p/1, xan_type_expr_list_p/5, xan_type_expr_p_in/5, xan_type_expr_p/3, xan_type_expr_expanded_p/3, xan_type_kind_list_in/6, xan_type_kind_in/5, xan_type_kind/4, xan_vec_kind_p/1, xan_list_kind_p/1, xan_kind_has_any_list_p/1, xan_kind_has_any_p/1, xan_kind_compat_p/2, xan_utd_p/1, xan_strip_utd/1, xan_utd_kind/1, xan_utd_int_p/1, xan_boolish_kind_p/1, xan_kind_guard_compat_p/3, xan_collect_type_arities/5, xan_type_node_count_loop/3, xan_type_size_ok_p/1, xan_subst_type_list/3, xan_subst_type/2, xan_norm_type_expr_list/7, xan_norm_type_expr/6, xan_norm_one_alias/5, xan_check_alias_targets/3, xan_norm_all_aliases/4, xan_validate_and_norm_aliases/3, xan_expand_type_list/4, xan_expand_type/3, xan_resolve_type_expr/5, xan_check_unique_syms/3, xan_parse_field_specs/7, xan_parse_data_variants/7, xan_type_struct_refs/4, xan_type_struct_refs_list/4, xan_struct_fields_refs/4, xan_check_struct_cycle_dfs/4, xan_check_struct_cycle_refs/5, xan_check_all_struct_cycles/3, xan_parse_params/10, xan_parse_clauses/4, xan_cc_ret_mentions_result_loop/1, xan_cc_ret_pred_head_p/1, xan_cc_ret_split_p/3, xan_parse_defun/3, xan_struct_make_syms_loop/4, xan_struct_make_syms/1, xan_struct_field_op_syms/3, xan_struct_op_syms/2, xan_data_var_field_op_syms/3, xan_data_var_op_syms/2, xan_data_op_syms/2, xan_claim_op_syms/4, xan_collect_decls/13, xan_pat_collect_vars/5, xan_pat_collect_vars_list/5, xan_map_same_keys_loop/2, xan_pat_var_list/3, xan_pat_var_list_loop/3, xan_pat_check_or_alts/6, xan_pat_irrefutable_p/2, xan_pat_adt_type/2, xan_pat_top_ctor_covered/2, xan_all_irref_pats_p/2, xan_expand_or_items/4, xan_expand_or_alts/3, xan_expand_match_clauses/2, xan_all_variants_cov_p/2, xan_items_has_adt_p/2, xan_pat_bool_lit/1, xan_unguarded_pats/2, xan_pat_list_exhaustive_p/4, xan_any_irref_in_pats_p/3, xan_first_adt_in_pats/2, xan_collect_ctor_subpats/4, xan_subpat_rows_exhaustive_p/4, xan_map_car/2, xan_any_all_irref_row_p/2, xan_all_variants_nested_cov_p/5, xan_check_match_exhaust/14, xan_check_match_exhaust_loop/15, xan_audit_let_binds/10, xan_audit_expr_list/8, xan_audit_cond_clauses/8, xan_audit_case_clauses/8, xan_audit_match_clauses/8, xan_audit_expr/8, xan_collect_calls_expr/4, xan_bind_let_names/2, xan_collect_calls_binds/5, xan_collect_calls_list/4, xan_collect_calls_cond/4, xan_collect_calls_case/4, xan_collect_calls_match/4, xan_dedup_syms/3, xan_build_cg/3, xan_cg_trim_roots/2, xan_cg_close/3, xan_cg_nonterminal_edge_p/2, xan_cg_scan/6, xan_cg_scan_root/4, xan_cg_scan_typed/3, xan_lin_const/1, xan_lin_var/1, xan_lin_var_c/2, xan_lin_scale_coeffs/3, xan_lin_scale/2, xan_lin_merge_coeffs/3, xan_lin_add/2, xan_lin_neg/1, xan_lin_sub/2, xan_lin_is_contra_p/1, xan_lin_is_taut_p/1, xan_lin_coeff/2, xan_lin_coeffs_gcd/2, xan_lin_all_div_p/2, xan_lin_div_coeffs/3, xan_lin_cg_div/2, xan_term_kind/2, xan_term_is_int_p/2, xan_lin_valid_coeffs_p/3, xan_lin_valid_p/2, xan_mono_cmp/2, xan_mono_mul/3, xan_poly_const/1, xan_poly_var/1, xan_poly_add/3, xan_poly_scale/3, xan_poly_neg/1, xan_poly_sub/2, xan_poly_mul_term/4, xan_poly_mul_loop/3, xan_poly_mul/2, xan_k_poly_valid_binder_p/1, xan_k_poly_of_ast/2, xan_k_poly_fold_add/3, xan_k_poly_fold_mul/3, xan_k_poly_fold_sub/3, xan_k_poly_eval_par_binds/4, xan_k_poly_eval_seq_binds/2, xan_k_poly_progn/2, xan_k_make_poly_env/3, xan_k_check_poly_law/3, xan_k_poly_of_lin_rhs/4, xan_k_poly_lin_loop/4, xan_k_poly_replay_defs/5, xan_k_check_poly_def_eq/6, xan_pair_mem_sym_p/3, xan_exact_int_vec_kind_p/1, xan_terms_disjoint_p/3, xan_k_check_teq_list/7, xan_k_check_teq/7, xan_k_load_bank/3, xan_k_eval_comb/4, xan_k_extract_unit_bound/2, xan_k_replay_cg/7, xan_k_check_refutation/6, xan_s_adj_add_one/4, xan_s_adj_add/4, xan_s_cc_init_hyps/2, xan_s_cc_bfs_step/8, xan_s_cc_find_proof/3, xan_s_cc_add_struct_projs/3, xan_s_cc_group_apps_loop/4, xan_s_cc_multi_buckets/3, xan_s_cc_build_buckets/2, xan_s_cc_args_proofs/4, xan_s_cc_inj_fields/8, xan_s_cc_pair_step/6, xan_s_cc_round_bucket/4, xan_s_cc_round_buckets/4, xan_s_cc_saturate_buckets/4, xan_s_cc_saturate/4, xan_s_cc_check_tne/2, xan_s_cc_check_disjoint_inner/4, xan_s_cc_check_disjoint_list/3, xan_s_cc_check_disjoint/3, xan_s_cc_collect_int_eqs_inner/5, xan_s_cc_collect_int_eqs_list/4, xan_s_cc_collect_int_eqs/4, xan_s_emit_step/3, xan_s_load_hyps/4, xan_s_find_contra/1, xan_s_inject_cc_eqs/2, xan_s_find_fdiv_c_pair/4, xan_s_inject_static_nl/4, xan_s_gcd_norm_loop/5, xan_lin_neg_coeffs/2, xan_s_dedup_active_loop/3, xan_s_dedup_collect/3, xan_s_norm_and_dedup/1, xan_s_collect_bounds/3, xan_s_emit_one_mccormick/9, xan_s_find_fmod_and_mul/5, xan_s_find_fmod_and_mul_loop/7, xan_s_enrich_nl/7, xan_s_find_lin_defs/2, xan_s_find_eq_pairs/3, xan_s_build_poly_defs/6, xan_s_find_undef_unit_var/2, xan_s_find_undef_unit_loop/3, xan_s_poly_def_pass_eqs/4, xan_s_poly_def_pass_muls/5, xan_s_try_poly_contra/4, xan_s_scan_poly_strict/4, xan_s_collect_nl_vars/3, xan_s_find_unit_eq/2, xan_s_pick_unit_var/3, xan_s_subst_var_loop/10, xan_s_elim_unit_eqs/4, xan_s_count_signs_fused/6, xan_s_pick_best_var/5, xan_s_part_by_var/5, xan_s_fm_cross_inner/10, xan_s_fm_cross/8, xan_s_fm_loop/2, xan_rat_le_p/2, xan_rat_max/2, xan_rat_min/2, xan_eval_other_vars/4, xan_trace_upper/4, xan_trace_lower/4, xan_s_backsub_int/2, xan_s_classify_nl_loop/6, xan_s_classify_nl/2, xan_s_try_bound_comb/7, xan_s_prop_one_ineq_vars/7, xan_s_prop_bounds_pass/5, xan_s_prop_bounds_rounds/5, xan_s_refute_lia_ex/7, xan_s_refute_lia/6, xan_s_collect_tids_loop/3, xan_s_prove_lia_only_ex/5, xan_s_prove_lia_only/4, xan_s_find_vlen_id/3, xan_s_cc_add_vec_axioms/6, xan_s_add_int_args/3, xan_s_add_bucket_int_args/3, xan_s_add_buckets_int_args/3, xan_s_add_tne_ints/3, xan_s_add_adj_ints/3, xan_s_cc_relevant_ints/4, xan_s_cc_add_lia_eqs_inner/9, xan_s_cc_add_lia_eqs_loop/8, xan_prove_refutation_core/5, xan_prove_refutation/5, xan_st_init/0, xan_st_true_id/0, xan_st_false_id/0, xan_st_alloc_fresh/2, xan_st_alloc_cached/3, xan_st_add_le/2, xan_st_add_eq_int/2, xan_st_add_teq/3, xan_st_add_tne/3, xan_st_bump_vc/3, xan_st_int_const/2, xan_st_lit/3, xan_st_assume_range/4, xan_st_vlen/2, xan_st_sizeof/2, xan_ids_key/2, xan_st_app/5, xan_st_check_dead/1, xan_vc_prove_le/3, xan_vc_prove_nz/3, xan_vc_prove_int_eq/4, xan_vc_prove_range/5, xan_vc_refute_all_states/4, xan_vc_prune_states/2, xan_vc_prune_branches/2, xan_ge_smap/1, xan_ge_dmap/1, xan_ge_vmap/1, xan_ge_fnmap/1, xan_ge_tsigs/1, xan_ge_cg/1, xan_ge_cur_fn/1, xan_ge_cur_pids/1, xan_ge_cur_decs/1, xan_ge_cur_adts/1, xan_ge_idepth/1, xan_ge_sopmap/1, xan_ge_with_idepth/2, xan_bind_tparams/3, xan_unify_one/4, xan_unify_list/4, xan_extract_field_types/2, xan_resolve_tp_args/3, xan_lookup_struct_op/3, xan_lookup_struct_field_op/6, xan_vc_eval_args_typed/5, xan_vc_eval_args_typed_loop/5, xan_vc_eval_args_step_k/6, xan_vc_expected_adt_arg_ks/3, xan_vc_expected_struct_arg_ks/3, xan_vc_eval_args/4, xan_vc_eval_args_loop/4, xan_vc_rev_arg_brs/2, xan_vc_eval_args_step/5, xan_vc_append_arg_results/4, xan_vc_prove_pred/5, xan_vc_assume_pred_list/5, xan_vc_assume_preds/4, xan_vc_prove_preds_on_st/5, xan_vc_eval_cond/4, xan_vc_cond_and/5, xan_vc_cond_or/5, xan_vc_cond_map_list/6, xan_vc_cond_over_env_sts/5, xan_vc_cond_from_bool_brs/3, xan_int_operands_ok_p/3, xan_arith_result_kind/3, xan_vc_cond_cmp_brs/5, xan_kind_list_decidable_eq_p/4, xan_data_variants_decidable_eq_p/5, xan_kind_decidable_eq_p/4, xan_kind_runtime_equal_p/1, xan_vc_cond_equal_brs/4, xan_vc_cond_eq_brs/3, xan_vc_cond_list_pred/4, xan_vc_eval_let_binds/5, xan_vc_eval_one_bind/7, xan_vc_bind_results/4, xan_vc_eval_progn/5, xan_vc_eval_progn_rest/6, xan_vc_eval_over_ests/5, xan_vc_known_const/2, xan_vc_known_const_loop/4, xan_pow2_loop/2, xan_vc_prove_int_args_range/6, xan_vc_guard_int_args/8, xan_vc_eval_arith_op/4, xan_vc_vec_cap_for/1, xan_vc_prove_vec_elem_range/4, xan_vc_vec_elem_kind/1, xan_vc_eval_vec_op/3, xan_vc_eval_safe_stdlib/3, xan_vc_ctor_info_of/2, xan_vc_find_bound_ctor_loop/3, xan_vc_find_bound_ctor/2, xan_pat_wild_like_p/2, xan_pats_any_wild_like_p/2, xan_vc_match_pat/8, xan_vc_tag_env/3, xan_vc_field_kinds/5, xan_vc_alloc_adt_fields/4, xan_vc_add_adt_sizeof_eq/4, xan_vc_sum_adt_sizes/4, xan_vc_match_subpats/6, xan_vc_match_subpat_one/7, xan_vc_match_or_alts/7, xan_vc_match_or_step/8, xan_vc_expand_adt_variants/7, xan_vc_expand_adt_sts/5, xan_pat_is_ctor_refut_p/3, xan_pats_any_ctor_refut_p/3, xan_pat_mark_nested_ctors/4, xan_pat_mark_nested_or/4, xan_pat_mark_nested_args/6, xan_pat_hits_marked_wild_p/4, xan_pats_any_marked_wild_p/4, xan_pat_args_marked_wild_p/6, xan_vc_prescan_match_utd/6, xan_vc_eval_match_clauses/9, xan_vc_retype_ctor_brs/4, xan_vc_eval_match_clauses_loop/9, xan_vc_match_arm_sts/9, xan_vc_eval_guard_ests/5, xan_vc_eval_measure_expr/4, xan_vc_eval_measures/5, xan_vc_prove_all_nonneg/3, xan_vc_prove_entry_measures/5, xan_st_with_counts/3, xan_vc_prove_lex_dec/3, xan_vc_collect_adt_sizes/5, xan_vc_prove_adt_dec/3, xan_vc_bind_call_env/6, xan_sig_param_guards/1, xan_sig_ret_bare_tparam_p/1, xan_vc_guard_ret_brs/4, xan_vc_check_arg_kinds/3, xan_vc_eval_vec_lit/2, xan_vc_eval_or_split_brs/3, xan_vc_eval_or_on_sts/6, xan_vc_eval_or/5, xan_vc_eval_and_on_sts/6, xan_vc_eval_and/5, xan_vc_eval/5, xan_vc_sts_to_brs/4, xan_vc_eval_on_sts/6, xan_vc_eval_cond_clauses/6, xan_case_validate_clauses/2, xan_vc_case_match_keys/4, xan_vc_case_match_key_list/5, xan_vc_case_one_key/6, xan_vc_eval_case_clauses/8, xan_vc_case_split_sts/6, xan_vc_eval_case_brs/6, xan_vc_eval_match_brs/6, xan_vc_eval_cons_brs/3, xan_vc_eval_adt_ctor/5, xan_build_sopmap_fields/6, xan_put_sym_list/3, xan_build_sopmap/3, xan_struct_fields_all_int_p/3, xan_struct_is_raw_i64_p/3, xan_vc_eval_struct_op/5, xan_vc_build_updated_fields/10, xan_vc_inst_fn_sig/6, xan_vc_eval_fn_call/5, xan_vc_alloc_params/8, xan_vc_check_ensures_on_brs/8, xan_vc_verify_typed_defun/9, xan_has_adt_kind_p/1, xan_vc_verify_defun_on_req_sts/11, xan_del_syms/2, xan_untyped_f64_lit_p/1, xan_untyped_elem_const_ok_p/2, xan_untyped_elem_list_ok_p/2, xan_untyped_is_fx_lit/1, xan_untyped_int_const_list_p/1, xan_untyped_int_const_expr_p/1, xan_untyped_fx_const_ok_p/2, xan_is_typed_vec_op_p/1, xan_untyped_const_vec_info/2, xan_untyped_match_has_catchall_p/2, xan_untyped_safety_list/8, xan_untyped_safety_binds/11, xan_untyped_safety_expr/8, xan_untyped_safety_cond/8, xan_untyped_safety_case/8, xan_untyped_safety_match/8, xan_vc_verify_law/8, xan_repeat_kind/3, xan_has_any_nonnull_p/1, xan_bind_fn_tparams/2, xan_typed_param_kinds_in/5, xan_try_build_tsig/4, xan_build_tsigs/5, xan_audit_all_defuns/6, xan_audit_all_laws/7, xan_verify_all_defuns/12, xan_verify_all_laws/11, xan_norm_struct_form/1, xan_norm_struct_forms/2, xan_mnorm_clauses/2, xan_mnorm_match_form/1, xan_mnorm_eval/2, xan_mnorm_cont/2, xan_prepare_forms/1, xan_verify_forms/1, xan_verify_source/1, xan_strip_fx_poly_list/2, xan_strip_fx_poly/1, xan_vc_check_equiv_brs2/10, xan_vc_check_equiv_brs1/11, xan_vc_prove_equiv_on_sts/12, xan_vc_prove_defun_equiv/10, xan_defun_sig_equal_p/2, xan_verify_opt_equiv_defuns/7, xan_verify_prepared_prog/1, xan_verify_opt_equiv/2, xan_st_report/3, xan_st_all_rejected/2, xan_st_kernel_forgeries/0, xan_st_contracts/0, xan_st_rec_adt/0, xan_st_call_graph/0, xan_st_modules_laws_parity/0, xan_st_int_gaps/0, xan_st_hardening/0, xan_st_opt_equiv/0, xan_st_reader_agree/1, xan_st_reader/0, xan_st_all_agree/2, xan_st_all_rejected_not/2, xan_st_r5_or_hygiene/0, xan_st_w2_aliases_poly_containers/0, xan_st_types_audit_soundness/0, xan_st_else_or_patterns/0, xan_run_self_test/0, xan_print_help/0, xan_parse_args/2, xa_cli_main/0]).
-export_type([xan_strlist/0, xan_symlist/0, xan_intlist/0, xan_strmap/0, xan_strset/0, xan_symset/0, xan_intset/0, xan_intuset/0, xan_intanyumap/0, xan_intcntumap/0, xan_anyumap/0, xan_strpair/0, xan_respair/0, xan_res/1, xan_pred/1]).

%% Type aliases for common native verifier container, result, and predicate shapes.
-type xan_strlist() :: list(string()).

-type xan_symlist() :: list(atom()).

-type xan_intlist() :: list(integer()).

-type xan_strmap() :: #{string() => string()}.

-type xan_strset() :: #{string() => boolean()}.

-type xan_symset() :: #{atom() => boolean()}.

-type xan_intset() :: #{integer() => boolean()}.

-type xan_intuset() :: #{integer() => boolean()}.

-type xan_intanyumap() :: #{integer() => any()}.

-type xan_intcntumap() :: #{integer() => integer()}.

-type xan_anyumap() :: #{any() => any()}.

-type xan_strpair() :: {string(), string()}.

-type xan_respair() :: {boolean(), any()}.

-type xan_res(A) :: {boolean(), A}.

-type xan_pred(A) :: fun((A) -> boolean()).

%% Hygienic Result short-circuiting binder: (cons t val) continues, (cons nil err) returns early.
% @macro
xan_let_ok(Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ([progn] ++ Body)
            end;
        false ->
            B = al_car(Bnds),
            ['let', [['res#', al_nth(1, B)]], ['if', [null, [car, 'res#']], 'res#', ['let', [[al_car(B), [cdr, 'res#']]], (['xan-let-ok'] ++ [al_cdr(Bnds)] ++ Body)]]]
    end.

%% Discovered pure macro (via alien-fmt --discover-macros)
%% Construct a (cons nil msg) error Result by concatenating two string fragments.
% @macro
xan_err_cat(A, B) ->
    [cons, nil, [cat, A, B]].

%% Write text to stdout without duplicating a trailing newline.
% !caps: !io
% -spec xan_write_stdout(string()) -> any().
xan_write_stdout(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(S, -1) =:= 10) of
            true -> print(al_sub(S, 0, al_wrap((N - 1))));
            false -> print(S)
        end
    end.

%% Write text to stderr, falling back to stdout if /dev/stderr is absent.
% !caps: (!io !fs-ro)
% -spec xan_write_stderr(string()) -> any().
xan_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (not al_null(sys_stat("/dev/stderr"))) of
            true -> case (al_at(S, -1) =:= 10) of
                true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
                false -> print_err(S)
            end;
            false -> xan_write_stdout(S)
        end
    end.

%% Print a formatted alien-verify CLI error to stderr and return exit code 1.
% !caps: (!io !fs-ro)
% -spec xan_err(string()) -> integer().
xan_err(Msg) ->
    xan_write_stderr(("alien-verify: error: " ++ Msg ++ "\n")),
    1.

%% Tail-recursively prepend reversed list elements onto a tail without stack growth.
% -spec xan_rev_append(list(A), list(A)) -> list(A).
xan_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xan_rev_append(al_cdr(Rxs), [al_car(Rxs) | Tail])
    end.

%% Concatenate two lists in O(n) via tail-recursive reverse-append.
% -spec xan_append_fast(list(A), list(A)) -> list(A).
xan_append_fast(Xs, Ys) ->
    xan_rev_append(lists:reverse(Xs), Ys).

%% Tail-recursively verify that every element of a list satisfies a predicate function.
% -spec xan_list_all_p(xan_pred(A), list(A)) -> boolean().
xan_list_all_p(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xan_list_all_p(Pred, al_cdr(Xs));
            false -> nil
        end
    end.

%% Tail-recursively transform each list element through a pure function into a reversed accumulator.
% -spec xan_list_map_rev(fun((A) -> B), list(A), list(B)) -> list(B).
xan_list_map_rev(F, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xan_list_map_rev(F, al_cdr(Xs), [F(al_car(Xs)) | Acc])
    end.

%% Map a pure function over a list in linear time preserving element order.
% -spec xan_list_map(fun((A) -> B), list(A)) -> list(B).
xan_list_map(F, Xs) ->
    xan_list_map_rev(F, Xs, nil).

%% Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
% -spec xan_proper_list_len_loop(any(), integer()) -> integer().
xan_proper_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xan_proper_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)));
            false -> -1
        end
    end.

%% Return the length of a proper list, or -1 if improper/dotted.
% -spec xan_proper_list_len(any()) -> integer().
xan_proper_list_len(Xs) ->
    xan_proper_list_len_loop(Xs, 0).

%% Return true if a value is a proper nil-terminated list.
% -spec xan_proper_list_p(any()) -> boolean().
xan_proper_list_p(Xs) ->
    (xan_proper_list_len(Xs) >= 0).

%% Verify that every element of a proper list is a symbol.
% -spec xan_all_symbols_p(any()) -> boolean().
xan_all_symbols_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso is_atom(al_car(Xs))) of
            true -> xan_all_symbols_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Validate the 5-element shape, non-boolean symbol name, and variable list of a law/verify-theorem form.
xan_law_form_valid_p(F) ->
    case (xan_proper_list_len(F) =:= 5) of true -> case is_atom(al_car(al_cdr(F))) of true -> case (not al_null(al_car(al_cdr(F)))) of true -> case (not (al_car(al_cdr(F)) =:= true)) of true -> xan_all_symbols_p(al_nth(2, F)); false -> nil end; false -> nil end; false -> nil end; false -> nil end.

%% Compute exact BigInt absolute value for GCD and linear-combination weights.
xan_abs(N) ->
    case (N < 0) of
        true -> (0 - N);
        false -> N
    end.

%% Euclidean GCD loop over non-negative exact BigInts for Chvatal-Gomory cuts.
xan_gcd_loop(A, B) ->
    case (B == 0) of
        true -> A;
        false -> xan_gcd_loop(B, al_mod(A, B))
    end.

%% Compute the non-negative exact BigInt greatest common divisor of two integers.
xan_gcd(A, B) ->
    Aa = xan_abs(A),
    Bb = xan_abs(B),
    case (Aa == 0) of
        true -> Bb;
        false -> case (Bb == 0) of
            true -> Aa;
            false -> xan_gcd_loop(Aa, Bb)
        end
    end.

%% Exact ceiling division for d > 0 using Alien's exact floor division / and mod
xan_ceil_div(A, D) ->
    Q = al_div(A, D),
    R = al_mod(A, D),
    case (R == 0) of
        true -> Q;
        false -> (Q + 1)
    end.

%% Return true if a filesystem path exists and is not a directory according to sys-stat.
% !caps: !fs-ro
% -spec xan_regular_file_p(string()) -> boolean().
xan_regular_file_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso (not al_truthy(al_nth(3, St)))).

%% Format a nanosecond duration as milliseconds with one decimal place.
% -spec xan_format_ms(any()) -> string().
xan_format_ms(DtNs) ->
    SafeDt = case (DtNs < 0) of
        true -> 0;
        false -> DtNs
    end,
    Tenths = al_div((SafeDt + 50000), 100000),
    Whole = al_div(Tenths, 10),
    Frac = al_mod(Tenths, 10),
    (al_str(Whole) ++ "." ++ al_str(Frac)).

%% Byte-by-byte equality loop backing prefix and substring matching.
% -spec xan_match_at_loop(string(), integer(), string(), integer(), integer()) -> boolean().
xan_match_at_loop(Hay, Pos, Needle, J, Nlen) ->
    case (J >= Nlen) of
        true -> true;
        false -> case (al_at(Hay, al_wrap((Pos + J))) =:= al_at(Needle, J)) of
            true -> xan_match_at_loop(Hay, Pos, Needle, al_wrap((J + 1)), Nlen);
            false -> nil
        end
    end.

%% Return true if string begins with the literal prefix.
% -spec xan_str_starts_with_p(string(), string()) -> boolean().
xan_str_starts_with_p(S, Pfx) ->
    Slen = al_len(S),
    Plen = al_len(Pfx),
    case (Slen < Plen) of
        true -> nil;
        false -> xan_match_at_loop(S, 0, Pfx, 0, Plen)
    end.

%% Scan haystack offsets for a literal needle substring.
% -spec xan_str_contains_loop(string(), integer(), integer(), string(), integer()) -> boolean().
xan_str_contains_loop(Hay, Pos, Maxpos, Needle, Nlen) ->
    case (Pos > Maxpos) of
        true -> nil;
        false -> case al_truthy(xan_match_at_loop(Hay, Pos, Needle, 0, Nlen)) of
            true -> true;
            false -> xan_str_contains_loop(Hay, al_wrap((Pos + 1)), Maxpos, Needle, Nlen)
        end
    end.

%% Return true if haystack contains the literal substring.
% -spec xan_str_contains_p(string(), string()) -> boolean().
xan_str_contains_p(Hay, Needle) ->
    Hlen = al_len(Hay),
    Nlen = al_len(Needle),
    case (Nlen =:= 0) of
        true -> true;
        false -> case (Hlen < Nlen) of
            true -> nil;
            false -> xan_str_contains_loop(Hay, 0, al_wrap((Hlen - Nlen)), Needle, Nlen)
        end
    end.

%% Accumulate strings interleaved with a separator into a byte buffer.
% -spec xan_join_loop(xan_strlist(), string(), boolean(), xan_strlist()) -> string().
xan_join_loop(Items, Sep, First, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Acc1 = case al_truthy(First) of
                true -> Acc;
                false -> [Sep | Acc]
            end,
            xan_join_loop(al_cdr(Items), Sep, nil, [al_car(Items) | Acc1])
    end.

%% Concatenate a list of strings with a separator.
% -spec xan_join(xan_strlist(), string()) -> string().
xan_join(Items, Sep) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> "";
        false -> xan_join_loop(Items, Sep, true, nil)
    end.

%% Escape quotes, backslashes, and control characters for --json diagnostic output.
% -spec xan_json_esc_loop(string(), integer(), integer(), xan_strlist()) -> string().
xan_json_esc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            C = al_at(S, I),
            xan_json_esc_loop(S, al_wrap((I + 1)), N, [case (C =:= 34) of
    true -> "\\\"";
    false -> case (C =:= 92) of
        true -> "\\\\";
        false -> case (C =:= 10) of
            true -> "\\n";
            false -> case (C =:= 13) of
                true -> "\\r";
                false -> case (C =:= 9) of
                    true -> "\\t";
                    false -> case (C < 32) of
                        true -> " ";
                        false -> string_ref(S, I)
                    end
                end
            end
        end
    end
end | Acc])
    end.

%% Format a string as a JSON-escaped double-quoted string literal.
% -spec xan_json_str(string()) -> string().
xan_json_str(S) ->
    ("\"" ++ xan_json_esc_loop(S, 0, al_len(S), nil) ++ "\"").

%% Convert vector elements from high to low index into a list.
% -spec xan_vec_to_list_loop(list(A), integer(), list(A)) -> list(A).
xan_vec_to_list_loop(V, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xan_vec_to_list_loop(V, al_wrap((I - 1)), [al_at(V, I) | Acc])
    end.

%% Convert a vector literal into a list for AST scanning.
% -spec xan_vec_to_list(list(A)) -> list(A).
xan_vec_to_list(V) ->
    xan_vec_to_list_loop(V, al_wrap((al_len(V) - 1)), nil).

%% Runtime exact domain bounds (matching compiled Alien runtime & xa_lean)
xan_fx_min() ->
    (0 - 1152921504606846976).

%% Return Alien's maximum signed 61-bit tagged fixnum (2^60 - 1).
xan_fx_max() ->
    1152921504606846975.

%% Return the minimum signed 64-bit integer (-2^63) for raw struct fields and packed i64 lanes.
xan_i64_raw_min() ->
    (0 - 9223372036854775808).

%% Return the maximum signed 64-bit integer (2^63 - 1) for raw struct fields and packed i64 lanes.
xan_i64_raw_max() ->
    9223372036854775807.

%% Return the maximum sound runtime container length bound (2^47).
xan_vlen_max() ->
    140737488355328.

%% Return the minimum signed 32-bit element value (-2^31) for i32-vec bounds.
xan_i32_min() ->
    (0 - 2147483648).

%% Return the maximum signed 32-bit element value (2^31 - 1) for i32-vec bounds.
xan_i32_max() ->
    2147483647.

%% Return the runtime maximum element count cap for i64-vec and f64-vec allocations.
xan_i64vec_cap() ->
    33554432.

%% Return the runtime maximum element count cap for i32-vec allocations.
xan_i32vec_cap() ->
    134217724.

%% Return the runtime maximum element count cap for f32-vec allocations.
xan_f32vec_cap() ->
    134217724.

%% Return the runtime maximum element count cap for u8-vec allocations.
xan_u8vec_cap() ->
    268435456.

%% Source reader.  The verifier MUST read a program exactly as the compiler does, so it uses pure `try-parse-lisp` (the
%% compiler's own reader: `|...|` escaped symbols, string escapes, `#(..)`, quote/quasiquote chains, bare-`.` dotted tails, f64 literals,
%% ASCII case folding of symbols) instead of a private re-implementation.  The earlier private tokenizer did not know `|...|`
%% (so `|a b|`, `|;|` or `|"|` desynchronised it from the compiler, and a program could be verified against a different
%% AST than the one compiled) and read `1.5` as a symbol.  f64 values have no faithful model in the integer/Lean encoding, so a
%% float literal anywhere in the source (code or quoted data) is rejected rather than modelled (`|1.5|` is a symbol, not a
%% float literal, and is accepted).
% -spec xan_has_f64_p(list(any())) -> boolean().
xan_has_f64_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rest = al_cdr(Stk),
            case is_float(X) of
                true -> true;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xan_has_f64_p([al_car(X) | [al_cdr(X) | Rest]]);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xan_has_f64_p(xan_rev_append(lists:reverse(xan_vec_to_list(X)), Rest));
                        false -> xan_has_f64_p(Rest)
                    end
                end
            end
    end.

%% Parses Alien source with pure `try-parse-lisp` without `!try`, reporting syntax and f64-literal errors as `(nil . msg)`.
% -spec xan_parse_lisp(string()) -> xan_respair().
xan_parse_lisp(Src) ->
    R = al_try_parse_lisp(Src),
    case (not (al_at(R, 0) =:= ok)) of
        true -> [nil | ("parse error: " ++ al_str(al_at(R, 1)))];
        false -> case al_truthy(xan_has_f64_p([al_at(R, 1)])) of
            true -> [nil | "float literal is not modelled by the native verifier (f64 values are unmodelled; verification fails closed)"];
            false -> [true | al_at(R, 1)]
        end
    end.

%% Recognize mutable/linear container base types that permit a leading '!' uniqueness sigil.
xan_bang_base_p(S) ->
    ((S =:= "vec") orelse (S =:= "map") orelse (S =:= "i64-vec") orelse (S =:= "f64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec")).

%% Strip a valid leading '!' uniqueness prefix from a container type name and lowercase it.
xan_unbang_type_str(Sym) ->
    S = string:lowercase(case is_atom(Sym) of
    true -> al_str(Sym);
    false -> Sym
end),
    case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
        true ->
            Base = al_sub(S, 1, al_len(S)),
            case al_truthy(xan_bang_base_p(Base)) of
                true -> Base;
                false -> S
            end;
        false -> S
    end.

%% Recognize reserved built-in type and keyword names forbidden as type parameter or alias names.
xan_builtin_type_name_p(S) ->
    ((S =:= "any") orelse (S =:= "val") orelse (S =:= "t") orelse (S =:= "nil") orelse (S =:= "_") orelse (S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum") orelse (S =:= "f64") orelse (S =:= "float") orelse (S =:= "bool") orelse (S =:= "boolean") orelse (S =:= "str") orelse (S =:= "string") orelse (S =:= "sym") orelse (S =:= "symbol") orelse (S =:= "slice") orelse (S =:= "f64-vec") orelse (S =:= "i64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec") orelse (S =:= "vec") orelse (S =:= "vector") orelse (S =:= "pvec") orelse (S =:= "map") orelse (S =:= "pid") orelse (S =:= "pair") orelse (S =:= "list") orelse (S =:= "fn") orelse (S =:= "function") orelse (S =:= "values") orelse (S =:= "struct") orelse (S =:= "defstruct") orelse (S =:= "data") orelse (S =:= "type") orelse (S =:= "module") orelse (S =:= "import") orelse (S =:= "export") orelse (S =:= "__xan_nom")).

%% Check whether a symbol names a built-in Alien primitive or container type.
xan_known_prim_type_p(Sym) ->
    case (not is_atom(Sym)) of
        true -> nil;
        false ->
            S = xan_unbang_type_str(Sym),
            ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum") orelse (S =:= "f64") orelse (S =:= "float") orelse (S =:= "bool") orelse (S =:= "boolean") orelse (S =:= "str") orelse (S =:= "string") orelse (S =:= "sym") orelse (S =:= "symbol") orelse (S =:= "slice") orelse (S =:= "f64-vec") orelse (S =:= "i64-vec") orelse (S =:= "f32-vec") orelse (S =:= "i32-vec") orelse (S =:= "u8-vec") orelse (S =:= "vec") orelse (S =:= "vector") orelse (S =:= "pvec") orelse (S =:= "map") orelse (S =:= "pid") orelse (S =:= "any") orelse (S =:= "val") orelse (S =:= "list") orelse (S =:= "pair") orelse (S =:= "fn") orelse (S =:= "function"))
    end.

%% Return true if a token is the '->' return-type separator symbol.
xan_arrow_sym_p(X) ->
    (is_atom(X) andalso (al_str(X) =:= "->")).

%% Return true if a symbol begins with '!' (capability annotation or uniqueness sigil).
xan_sym_bang_p(X) ->
    case is_atom(X) of true -> begin
        S = al_str(X),
        ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33))
    end; false -> nil end.

%% Validate a lowercased capability name against Alien's static capability set.
xan_cap_name_valid_p(Low) ->
    ((Low =:= "io") orelse (Low =:= "fs-ro") orelse (Low =:= "fs-rw") orelse (Low =:= "fs") orelse (Low =:= "net") orelse (Low =:= "exec") orelse (Low =:= "actors") orelse (Low =:= "jit") orelse (Low =:= "try") orelse (Low =:= "dyn")).

%% Detect whether a header token is a capability annotation (!cap or (!cap ...)).
xan_cap_form_p(C0) ->
    case xan_sym_bang_p(C0) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (is_list(C0) andalso C0 =/= []) of true -> xan_sym_bang_p(al_car(C0)); false -> nil end end.

%% Parse a single capability symbol, rejecting removed !pure and unknown capabilities.
xan_parse_one_cap(Sym) ->
    case (not is_atom(Sym)) of
        true -> xan_err_cat("Unknown capability annotation: ", al_str(Sym));
        false ->
            Raw = al_str(Sym),
            case ((al_len(Raw) < 2) orelse (not (al_at(Raw, 0) =:= 33))) of
                true -> xan_err_cat("Unknown capability annotation: ", Raw);
                false ->
                    Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                    case (Low =:= "pure") of
                        true -> [nil | "Capability error: functions are pure by default; !pure is removed"];
                        false -> case al_truthy(xan_cap_name_valid_p(Low)) of
                            true -> [true | Low];
                            false -> xan_err_cat("Unknown capability annotation: ", Raw)
                        end
                    end
            end
    end.

%% Validate and format a parenthesized list of capability annotations.
xan_parse_cap_list_loop(Xs, Hasother, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> case (Hasother =:= nil orelse Hasother =:= []) of
            true -> [nil | "Unknown capability annotation: empty capability list"];
            false -> [true | al_vec([effect, nil, bytes_concat(lists:reverse([")" | Acc]))])]
        end;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> [nil | "Unknown capability annotation: invalid capability list"];
            false -> xan_let_ok((pr(xan_parse_one_cap(al_car(Xs))))(), begin
    Sep = case al_null(al_cdr(Acc)) of
        true -> "";
        false -> " "
    end,
    Nacc = [al_str(al_car(Xs)) | [Sep | Acc]],
    xan_parse_cap_list_loop(al_cdr(Xs), true, Nacc)
end)
        end
    end.

%% Returns (vec cap-mode cap-err cap-spec)
xan_parse_fn_cap_spec(C0) ->
    case is_atom(C0) of
        true -> Pr = xan_parse_one_cap(C0),
        case al_null(al_car(Pr)) of
            true -> al_vec([effect, al_cdr(Pr), al_str(C0)]);
            false -> al_vec([effect, nil, al_str(C0)])
        end;
        false -> case ((is_list(C0) andalso C0 =/= []) andalso al_truthy(xan_proper_list_p(C0))) of
            true -> Res = xan_parse_cap_list_loop(C0, nil, ["("]),
            case al_null(al_car(Res)) of
                true -> al_vec([effect, al_cdr(Res), ""]);
                false -> al_cdr(Res)
            end;
            false -> al_vec([effect, "Unknown capability annotation: invalid capability spec", ""])
        end
    end.

%% Recognize the ':when' guard keyword inside match clauses.
xan_when_kw_p(X) ->
    (is_atom(X) andalso (string:lowercase(al_str(X)) =:= ":when")).

%% Decompose a match clause into validity flag, pattern, optional :when guard, and body expressions.
xan_split_match_clause(Cl) ->
    case ((not (is_list(Cl) andalso Cl =/= [])) orelse (not al_truthy(xan_proper_list_p(Cl)))) of
        true -> al_vec([nil, nil, nil, nil, nil]);
        false ->
            Pat = al_car(Cl),
            Rest = al_cdr(Cl),
            case ((is_list(Rest) andalso Rest =/= []) andalso al_truthy(xan_when_kw_p(al_car(Rest)))) of
                true -> case (al_pairp(al_cdr(Rest)) andalso al_pairp(al_cdr(al_cdr(Rest)))) of
                    true -> al_vec([true, Pat, true, al_nth(1, Rest), al_cdr(al_cdr(Rest))]);
                    false -> al_vec([nil, nil, nil, nil, nil])
                end;
                false -> case (Rest =:= nil orelse Rest =:= []) of
                    true -> al_vec([nil, nil, nil, nil, nil]);
                    false -> al_vec([true, Pat, nil, true, Rest])
                end
            end
    end.

%% Recognize all Alien special forms and top-level keywords that cannot be redefined or used as bare values.
xan_special_head_p(Op) ->
    case Op of
        quote -> true;
        '__xa_vec_lit' -> true;
        '__xan_float' -> true;
        'if' -> true;
        'let' -> true;
        'par-let' -> true;
        'let*' -> true;
        'mv-let' -> true;
        bind -> true;
        values -> true;
        progn -> true;
        'with-arena' -> true;
        'and' -> true;
        'or' -> true;
        'cond' -> true;
        'case' -> true;
        match -> true;
        lambda -> true;
        '->>' -> true;
        def -> true;
        defun -> true;
        'def-' -> true;
        struct -> true;
        defstruct -> true;
        data -> true;
        type -> true;
        law -> true;
        'bidi-law' -> true;
        'verify-theorem' -> true;
        module -> true;
        import -> true;
        export -> true;
        requires -> true;
        ensures -> true;
        decreases -> true;
        _ -> nil
    end.

%% Recognize pure special forms permitted inside verified pure expressions.
xan_pure_special_p(Op) ->
    case Op of
        quote -> true;
        '__xa_vec_lit' -> true;
        '__xan_float' -> true;
        'if' -> true;
        'let' -> true;
        'par-let' -> true;
        'let*' -> true;
        'mv-let' -> true;
        bind -> true;
        values -> true;
        progn -> true;
        'with-arena' -> true;
        'and' -> true;
        'or' -> true;
        'cond' -> true;
        'case' -> true;
        match -> true;
        _ -> nil
    end.

%% Identify effectful, mutating, concurrency, dynamic-dispatch, and unmodeled float-reduction ops forbidden in pure code.
xan_impure_op_p(Sym) ->
    case (not is_atom(Sym)) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(Sym)),
            case (S =:= "defvar") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (S =:= "setq") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case (S =:= "while") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case (S =:= "print") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case (S =:= "print-err") of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case (S =:= "write-stdout") of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> case (S =:= "read-file") of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> case (S =:= "write-file") of AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8; _ -> case (S =:= "append-file") of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> case (S =:= "bytes-write-file") of AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10; _ -> case (S =:= "bytes-patch-u32") of AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11; _ -> case (S =:= "read-line") of AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12; _ -> case (S =:= "mmap-file") of AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13; _ -> case (S =:= "cli-args") of AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14; _ -> case (S =:= "spawn") of AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15; _ -> case (S =:= "pmap") of AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16; _ -> case (S =:= "pmap-vec") of AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17; _ -> case (S =:= "pfold") of AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18; _ -> case (S =:= "future") of AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19; _ -> case (S =:= "force") of AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20; _ -> case (S =:= "futurep") of AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21; _ -> case (S =:= "self") of AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22; _ -> case (S =:= "send") of AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23; _ -> case (S =:= "recv") of AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24; _ -> case (S =:= "recv-timeout") of AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25; _ -> case (S =:= "monitor") of AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26; _ -> case (S =:= "make-pid") of AlOr_27 when AlOr_27 =/= nil, AlOr_27 =/= false -> AlOr_27; _ -> case (S =:= "xa-write-elf-raw") of AlOr_28 when AlOr_28 =/= nil, AlOr_28 =/= false -> AlOr_28; _ -> case (S =:= "xa-try") of AlOr_29 when AlOr_29 =/= nil, AlOr_29 =/= false -> AlOr_29; _ -> case (S =:= "error") of AlOr_30 when AlOr_30 =/= nil, AlOr_30 =/= false -> AlOr_30; _ -> case (S =:= "return-val") of AlOr_31 when AlOr_31 =/= nil, AlOr_31 =/= false -> AlOr_31; _ -> case (S =:= "catch-return") of AlOr_32 when AlOr_32 =/= nil, AlOr_32 =/= false -> AlOr_32; _ -> case (S =:= "apply") of AlOr_33 when AlOr_33 =/= nil, AlOr_33 =/= false -> AlOr_33; _ -> case (S =:= "funcall") of AlOr_34 when AlOr_34 =/= nil, AlOr_34 =/= false -> AlOr_34; _ -> case xan_str_starts_with_p(S, "sys-") of AlOr_35 when AlOr_35 =/= nil, AlOr_35 =/= false -> AlOr_35; _ -> case (S =:= "proc-spawn") of AlOr_36 when AlOr_36 =/= nil, AlOr_36 =/= false -> AlOr_36; _ -> case (S =:= "proc-write") of AlOr_37 when AlOr_37 =/= nil, AlOr_37 =/= false -> AlOr_37; _ -> case (S =:= "proc-read-line") of AlOr_38 when AlOr_38 =/= nil, AlOr_38 =/= false -> AlOr_38; _ -> case (S =:= "proc-wait") of AlOr_39 when AlOr_39 =/= nil, AlOr_39 =/= false -> AlOr_39; _ -> case xan_str_starts_with_p(S, "unix-") of AlOr_40 when AlOr_40 =/= nil, AlOr_40 =/= false -> AlOr_40; _ -> case xan_str_starts_with_p(S, "node-") of AlOr_41 when AlOr_41 =/= nil, AlOr_41 =/= false -> AlOr_41; _ -> case xan_str_starts_with_p(S, "xa-jit-") of AlOr_42 when AlOr_42 =/= nil, AlOr_42 =/= false -> AlOr_42; _ -> case xan_str_starts_with_p(S, "f64-vec-") of AlOr_43 when AlOr_43 =/= nil, AlOr_43 =/= false -> AlOr_43; _ -> ((S =:= "f32-vec-dot") orelse (S =:= "f32-vec-sum")) end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end end
    end.

%% Allowlist of pure built-in functions permitted during the static purity audit.
xan_pure_builtin_p(Op) ->
    case Op of
        '+' -> true;
        '-' -> true;
        '*' -> true;
        '/' -> true;
        mod -> true;
        'fx+' -> true;
        'fx-' -> true;
        'fx*' -> true;
        'fx/' -> true;
        fxmod -> true;
        fxand -> true;
        fxor -> true;
        fxxor -> true;
        fxshl -> true;
        fxshr -> true;
        '<' -> true;
        '>' -> true;
        '<=' -> true;
        '>=' -> true;
        '=' -> true;
        'fx<' -> true;
        'fx>' -> true;
        'fx<=' -> true;
        'fx>=' -> true;
        'fx=' -> true;
        eq -> true;
        equal -> true;
        cons -> true;
        car -> true;
        cdr -> true;
        cadr -> true;
        cddr -> true;
        caar -> true;
        cdar -> true;
        list -> true;
        append -> true;
        reverse -> true;
        length -> true;
        nth -> true;
        assoc -> true;
        member -> true;
        null -> true;
        'not' -> true;
        pairp -> true;
        numberp -> true;
        symbolp -> true;
        stringp -> true;
        vecp -> true;
        pvecp -> true;
        mapp -> true;
        'i64-vecp' -> true;
        'f64-vecp' -> true;
        'f32-vecp' -> true;
        'i32-vecp' -> true;
        'u8-vecp' -> true;
        vec -> true;
        'vec-ref' -> true;
        'vec-set' -> true;
        'vec-len' -> true;
        'vec-get-or' -> true;
        'pvec-empty' -> true;
        'pvec-len' -> true;
        'pvec-ref' -> true;
        'pvec-set' -> true;
        'pvec-push' -> true;
        'pvec-get-or' -> true;
        'list-head-or' -> true;
        'try-parse-lisp' -> true;
        'i64-vec-make' -> true;
        'i64-vec-from-list' -> true;
        'i64-vec-len' -> true;
        'i64-vec-ref' -> true;
        'i64-vec-set' -> true;
        'i64-vec-sum' -> true;
        'f32-vec-make' -> true;
        'f32-vec-from-list' -> true;
        'f32-vec-len' -> true;
        'f32-vec-ref' -> true;
        'f32-vec-set' -> true;
        'f32-vec-add' -> true;
        'f32-vec-scale' -> true;
        'i32-vec-make' -> true;
        'i32-vec-from-list' -> true;
        'i32-vec-len' -> true;
        'i32-vec-ref' -> true;
        'i32-vec-set' -> true;
        'i32-vec-add' -> true;
        'i32-vec-dot' -> true;
        'i32-vec-sum' -> true;
        'u8-vec-make' -> true;
        'u8-vec-from-list' -> true;
        'u8-vec-len' -> true;
        'u8-vec-ref' -> true;
        'u8-vec-set' -> true;
        'u8-vec-find' -> true;
        'u8-vec-sum' -> true;
        'make-map' -> true;
        map -> true;
        'map-get' -> true;
        'map-get-or' -> true;
        'map-put' -> true;
        'map-has' -> true;
        'map-del' -> true;
        'map-len' -> true;
        get -> true;
        'get-or' -> true;
        put -> true;
        has -> true;
        del -> true;
        'string-length' -> true;
        'string-append' -> true;
        cat -> true;
        substring -> true;
        sub -> true;
        'char-code-at' -> true;
        byte -> true;
        'symbol-to-string' -> true;
        'string-to-symbol' -> true;
        sym -> true;
        'number-to-string' -> true;
        str -> true;
        'string-to-number' -> true;
        int -> true;
        f64 -> true;
        len -> true;
        at -> true;
        _ -> nil
    end.

%% Return true if a symbol is any reserved special form, pure builtin, or impure builtin.
xan_reserved_op_p(Sym) ->
    case xan_special_head_p(Sym) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xan_pure_builtin_p(Sym) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xan_impure_op_p(Sym) end end.

%% Module name validation & flattening
%% Validate the leading ASCII letter or underscore of a module-name path segment.
xan_mod_seg_start_p(C) ->
    (((C >= 65) andalso (C =< 90)) orelse ((C >= 97) andalso (C =< 122)) orelse (C =:= 95)).

%% Validate subsequent characters (letter, digit, underscore, hyphen) in a module-name segment.
xan_mod_seg_char_p(C) ->
    case xan_mod_seg_start_p(C) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (((C >= 48) andalso (C =< 57)) orelse (C =:= 45)) end.

%% Validate dot-separated module name segments (up to 8 segments, no empty segments).
xan_mod_valid_name_loop(S, I, N, SegLen, SegCnt) ->
    case (I >= N) of
        true -> ((SegLen > 0) andalso (SegCnt =< 8));
        false ->
            C = al_at(S, I),
            case (C =:= 46) of
                true -> case ((SegLen =:= 0) orelse (SegCnt >= 8)) of
                    true -> nil;
                    false -> xan_mod_valid_name_loop(S, al_wrap((I + 1)), N, 0, al_wrap((SegCnt + 1)))
                end;
                false -> case (SegLen =:= 0) of
                    true -> case al_truthy(xan_mod_seg_start_p(C)) of
                        true -> xan_mod_valid_name_loop(S, al_wrap((I + 1)), N, 1, SegCnt);
                        false -> nil
                    end;
                    false -> case al_truthy(xan_mod_seg_char_p(C)) of
                        true -> xan_mod_valid_name_loop(S, al_wrap((I + 1)), N, al_wrap((SegLen + 1)), SegCnt);
                        false -> nil
                    end
                end
            end
    end.

%% Validate module name syntax (1..64 chars, valid dot-separated segments, no path traversal).
xan_mod_valid_name_p(S) ->
    case is_list(S) of true -> case (al_len(S) >= 1) of true -> case (al_len(S) =< 64) of true -> xan_mod_valid_name_loop(S, 0, al_len(S), 0, 1); false -> nil end; false -> nil end; false -> nil end.

%% Find the index of the final '/' byte in a symbol/module string, or -1 if none.
xan_last_slash_loop(S, I, Last) ->
    case (I >= al_len(S)) of
        true -> Last;
        false ->
            xan_last_slash_loop(S, al_wrap((I + 1)), case (al_at(S, I) =:= 47) of
    true -> I;
    false -> Last
end)
    end.

%% Return true if a string contains a '/' qualified-reference separator.
xan_has_slash_p(S) ->
    (xan_last_slash_loop(S, 0, -1) >= 0).

%% Construct the flattened module-qualified symbol <module>__<name>.
xan_mod_qual_sym(Mname, Name) ->
    al_sym((Mname ++ "__" ++ Name)).

%% Fast-path check for whether a program contains any top-level module or import forms.
xan_mod_has_forms_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso ((al_car(F) =:= module) orelse (al_car(F) =:= import))) of
                true -> true;
                false -> xan_mod_has_forms_p(al_cdr(Forms))
            end
    end.

%% Parse a plain or parameterized struct/data/type header into (name . type-params).
xan_parse_type_header(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= [])) andalso (not (Hdr =:= true))) of
        true -> [Hdr];
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso al_truthy(xan_proper_list_p(Hdr)) andalso (xan_proper_list_len(Hdr) >= 2) andalso is_atom(al_car(Hdr)) andalso (not al_null(al_car(Hdr))) andalso (not (al_car(Hdr) =:= true)) andalso al_truthy(xan_all_symbols_p(al_cdr(Hdr)))) of
            true -> Hdr;
            false -> nil
        end
    end.

%% Parse a plain or polymorphic def/defun/def- header into (name . type-params).
xan_parse_def_header(Hdr) ->
    xan_parse_type_header(Hdr).

%% Tail-recursively validate generic/function type parameters against builtins, sigils, slashes, and duplicates.
xan_validate_tparams_loop(Tps, Seen, Ctx) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> [true];
        false ->
            Tp = al_car(Tps),
            case ((not is_atom(Tp)) orelse (Tp =:= nil orelse Tp =:= []) orelse (Tp =:= true)) of
                true -> [nil | ("Invalid type parameter in " ++ Ctx ++ ": " ++ al_str(Tp))];
                false ->
                    Raw = al_str(Tp),
                    Low = string:lowercase(Raw),
                    case ((al_len(Raw) =:= 0) orelse (al_at(Raw, 0) =:= 33) orelse al_truthy(xan_has_slash_p(Raw)) orelse al_truthy(xan_builtin_type_name_p(Low))) of
                        true -> [nil | ("Invalid type parameter '" ++ Raw ++ "' in " ++ Ctx)];
                        false -> case maps:is_key(Low, Seen) of
                            true -> [nil | ("Duplicate type parameter '" ++ Low ++ "' in " ++ Ctx)];
                            false -> xan_validate_tparams_loop(al_cdr(Tps), al_put(Seen, Low, true), Ctx)
                        end
                    end
            end
    end.

%% Validate a list of type parameter symbols for struct, data, type alias, or polymorphic function declarations.
xan_validate_tparams(Tps, Ctx) ->
    xan_validate_tparams_loop(Tps, #{}, Ctx).

%% Register module-local struct field accessors and updaters while forbidding builtin shadowing.
xan_mod_add_struct_names(Nstr, Fields, Defmap) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> [true | Defmap];
        false ->
            F0 = al_car(Fields),
            Fsym = case (is_list(F0) andalso F0 =/= []) of
                true -> al_car(F0);
                false -> F0
            end,
            case ((not is_atom(Fsym)) orelse (Fsym =:= nil orelse Fsym =:= []) orelse (Fsym =:= true) orelse al_truthy(xan_has_slash_p(al_str(Fsym)))) of
                true -> xan_err_cat("Module error: invalid struct field in ", Nstr);
                false ->
                    Fnm = string:lowercase(al_str(Fsym)),
                    GetNm = (Nstr ++ "-" ++ Fnm),
                    WithNm = (Nstr ++ "-with-" ++ Fnm),
                    case (al_truthy(xan_reserved_op_p(al_sym(GetNm))) orelse al_truthy(xan_reserved_op_p(al_sym(WithNm)))) of
                        true -> xan_err_cat("Module error: struct accessor/updater shadows builtin in ", Nstr);
                        false ->
                            D1 = al_put(Defmap, GetNm, true),
                            D2 = al_put(D1, WithNm, true),
                            xan_mod_add_struct_names(Nstr, al_cdr(Fields), D2)
                    end
            end
    end.

%% Register module-local ADT variant field accessors while forbidding builtin shadowing.
xan_mod_add_data_var_fields(Vn, Fspecs, Defmap) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> [true | Defmap];
        false ->
            F0 = al_car(Fspecs),
            Fsym = case (is_list(F0) andalso F0 =/= []) of
                true -> al_car(F0);
                false -> F0
            end,
            case ((not is_atom(Fsym)) orelse (Fsym =:= nil orelse Fsym =:= []) orelse (Fsym =:= true) orelse al_truthy(xan_has_slash_p(al_str(Fsym)))) of
                true -> xan_err_cat("Module error: invalid field in variant ", Vn);
                false ->
                    AccNm = (Vn ++ "-" ++ string:lowercase(al_str(Fsym))),
                    case al_truthy(xan_reserved_op_p(al_sym(AccNm))) of
                        true -> [nil | ("Module error: variant accessor '" ++ AccNm ++ "' shadows builtin")];
                        false -> xan_mod_add_data_var_fields(Vn, al_cdr(Fspecs), al_put(Defmap, AccNm, true))
                    end
            end
    end.

%% Register module-local ADT variant constructors, predicates, and nullary/ctor tags.
xan_mod_add_data_vars(Tname, Vars, Defmap, Adtset) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> [true | [Defmap | Adtset]];
        false ->
            V = al_car(Vars),
            Vsym = case is_atom(V) of
                true -> V;
                false -> case (is_list(V) andalso V =/= []) of
                    true -> al_car(V);
                    false -> nil
                end
            end,
            case ((not is_atom(Vsym)) orelse (Vsym =:= nil orelse Vsym =:= []) orelse (Vsym =:= true) orelse al_truthy(xan_has_slash_p(al_str(Vsym)))) of
                true -> xan_err_cat("Module error: invalid variant in ", Tname);
                false ->
                    Vn = string:lowercase(al_str(Vsym)),
                    Fspecs = case is_atom(V) of
                        true -> nil;
                        false -> case al_truthy(xan_proper_list_p(al_cdr(V))) of
                            true -> al_cdr(V);
                            false -> nil
                        end
                    end,
                    case (al_truthy(xan_reserved_op_p(Vsym)) orelse al_truthy(xan_reserved_op_p(al_sym((Vn ++ "-p"))))) of
                        true -> [nil | ("Module error: variant '" ++ Vn ++ "' shadows builtin/special op")];
                        false ->
                            D1 = al_put(al_put(Defmap, (Vn ++ "-p"), true), Vn, true),
                            xan_let_ok((fr(xan_mod_add_data_var_fields(Vn, Fspecs, D1)))(), begin
    A1 = al_put(Adtset, Vn, case (Fspecs =:= nil orelse Fspecs =:= []) of
    true -> nullary;
    false -> ctor
end),
    xan_mod_add_data_vars(Tname, al_cdr(Vars), fr, A1)
end)
                    end
            end
    end.

%% Collect and validate symbol names from an (export ...) declaration, rejecting duplicates.
xan_mod_collect_exps(Syms, Mname, Exps, Seen) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> [true | [Exps | Seen]];
        false ->
            S = al_car(Syms),
            case ((not is_atom(S)) orelse (S =:= nil orelse S =:= []) orelse (S =:= true) orelse al_truthy(xan_has_slash_p(al_str(S)))) of
                true -> xan_err_cat("Module error: invalid export in module ", Mname);
                false ->
                    Nm = string:lowercase(al_str(S)),
                    case maps:is_key(Nm, Seen) of
                        true -> [nil | ("Module error: duplicate export '" ++ Nm ++ "' in module " ++ Mname)];
                        false -> xan_mod_collect_exps(al_cdr(Syms), Mname, [Nm | Exps], al_put(Seen, Nm, true))
                    end
            end
    end.

%% Scan module body -> (cons t (vec exps defmap typmap adtset imps))
xan_mod_scan_body(Body, Mname, Exps, Expseen, Defmap, Typmap, Adtset, Imps) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> [true | al_vec([lists:reverse(Exps), Defmap, Typmap, Adtset, lists:reverse(Imps)])];
        false ->
            F = al_car(Body),
            case ((not (is_list(F) andalso F =/= [])) orelse (not al_truthy(xan_proper_list_p(F))) orelse (not is_atom(al_car(F)))) of
                true -> xan_err_cat("Module error: malformed form inside module ", Mname);
                false ->
                    Hd = al_car(F),
                    case (Hd =:= module) of
                        true -> [nil | "Module error: nested modules are not allowed"];
                        false -> case (Hd =:= import) of
                            true -> case (al_null(al_cdr(F)) orelse (not is_atom(al_car(al_cdr(F)))) orelse (not al_truthy(xan_mod_valid_name_p(string:lowercase(al_str(al_car(al_cdr(F)))))))) of
                                true -> xan_err_cat("Module error: invalid import inside module ", Mname);
                                false -> xan_mod_scan_body(al_cdr(Body), Mname, Exps, Expseen, Defmap, Typmap, Adtset, [F | Imps])
                            end;
                            false -> case (Hd =:= export) of
                                true -> xan_let_ok((er(xan_mod_collect_exps(al_cdr(F), Mname, Exps, Expseen)))(), xan_mod_scan_body(al_cdr(Body), Mname, al_car(er), al_cdr(er), Defmap, Typmap, Adtset, Imps));
                                false -> case ((Hd =:= def) orelse (Hd =:= defun) orelse (Hd =:= 'def-')) of
                                    true -> Hdr = case al_pairp(al_cdr(F)) of
                                        true -> xan_parse_def_header(al_car(al_cdr(F)));
                                        false -> nil
                                    end,
                                    case ((xan_proper_list_len(F) < 4) orelse (Hdr =:= nil orelse Hdr =:= []) orelse al_truthy(xan_has_slash_p(al_str(al_car(Hdr)))) orelse (not al_truthy(xan_proper_list_p(al_nth(2, F))))) of
                                        true -> xan_err_cat("Module error: invalid def in module ", Mname);
                                        false -> case al_truthy(xan_reserved_op_p(al_car(Hdr))) of
                                            true -> [nil | ("Module error: cannot redefine builtin/special op '" ++ al_str(al_car(Hdr)) ++ "' in module " ++ Mname)];
                                            false -> xan_let_ok((a__tchk(xan_validate_tparams(al_cdr(Hdr), ("def " ++ al_str(al_car(Hdr)) ++ " in module " ++ Mname))))(), xan_mod_scan_body(al_cdr(Body), Mname, Exps, Expseen, al_put(Defmap, string:lowercase(al_str(al_car(Hdr))), true), Typmap, Adtset, Imps))
                                        end
                                    end;
                                    false -> case (Hd =:= type) of
                                        true -> Hdr_1 = case (xan_proper_list_len(F) =:= 3) of
                                            true -> xan_parse_type_header(al_car(al_cdr(F)));
                                            false -> nil
                                        end,
                                        case ((Hdr_1 =:= nil orelse Hdr_1 =:= []) orelse al_truthy(xan_has_slash_p(al_str(al_car(Hdr_1)))) orelse al_truthy(xan_sym_bang_p(al_car(Hdr_1)))) of
                                            true -> xan_err_cat("Module error: invalid type alias in module ", Mname);
                                            false ->
                                                Tn = string:lowercase(al_str(al_car(Hdr_1))),
                                                case (al_truthy(xan_reserved_op_p(al_car(Hdr_1))) orelse al_truthy(xan_builtin_type_name_p(Tn))) of
                                                    true -> [nil | ("Module error: type alias '" ++ Tn ++ "' shadows reserved/builtin name in module " ++ Mname)];
                                                    false -> xan_let_ok((a__tchk(xan_validate_tparams(al_cdr(Hdr_1), ("type " ++ Tn ++ " in module " ++ Mname))))(), xan_mod_scan_body(al_cdr(Body), Mname, Exps, Expseen, Defmap, al_put(Typmap, Tn, true), Adtset, Imps))
                                                end
                                        end;
                                        false -> case ((Hd =:= struct) orelse (Hd =:= defstruct)) of
                                            true -> Hdr_2 = case al_pairp(al_cdr(F)) of
                                                true -> xan_parse_type_header(al_car(al_cdr(F)));
                                                false -> nil
                                            end,
                                            case ((Hdr_2 =:= nil orelse Hdr_2 =:= []) orelse al_truthy(xan_has_slash_p(al_str(al_car(Hdr_2))))) of
                                                true -> xan_err_cat("Module error: invalid struct in module ", Mname);
                                                false ->
                                                    Tn_1 = string:lowercase(al_str(al_car(Hdr_2))),
                                                    case (al_truthy(xan_reserved_op_p(al_car(Hdr_2))) orelse al_truthy(xan_reserved_op_p(al_sym(("make-" ++ Tn_1)))) orelse al_truthy(xan_reserved_op_p(al_sym((Tn_1 ++ "-p"))))) of
                                                        true -> [nil | ("Module error: struct '" ++ Tn_1 ++ "' shadows builtin/special op in module " ++ Mname)];
                                                        false ->
                                                            D0 = al_put(al_put(al_put(Defmap, ("make-" ++ Tn_1), true), (Tn_1 ++ "-p"), true), Tn_1, true),
                                                            xan_let_ok((sr(xan_mod_add_struct_names(Tn_1, al_cdr(al_cdr(F)), D0)))(), xan_mod_scan_body(al_cdr(Body), Mname, Exps, Expseen, sr, al_put(Typmap, Tn_1, true), Adtset, Imps))
                                                    end
                                            end;
                                            false -> case (Hd =:= data) of
                                                true -> Hdr_3 = case al_pairp(al_cdr(F)) of
                                                    true -> xan_parse_type_header(al_car(al_cdr(F)));
                                                    false -> nil
                                                end,
                                                case ((Hdr_3 =:= nil orelse Hdr_3 =:= []) orelse al_truthy(xan_has_slash_p(al_str(al_car(Hdr_3))))) of
                                                    true -> xan_err_cat("Module error: invalid data in module ", Mname);
                                                    false ->
                                                        Tn_2 = string:lowercase(al_str(al_car(Hdr_3))),
                                                        case (al_truthy(xan_reserved_op_p(al_car(Hdr_3))) orelse al_truthy(xan_reserved_op_p(al_sym((Tn_2 ++ "-p"))))) of
                                                            true -> [nil | ("Module error: data '" ++ Tn_2 ++ "' shadows builtin/special op in module " ++ Mname)];
                                                            false -> xan_let_ok((vr(xan_mod_add_data_vars(Tn_2, al_cdr(al_cdr(F)), al_put(Defmap, (Tn_2 ++ "-p"), true), Adtset)))(), xan_mod_scan_body(al_cdr(Body), Mname, Exps, Expseen, al_car(vr), al_put(Typmap, Tn_2, true), al_cdr(vr), Imps))
                                                        end
                                                end;
                                                false -> case ((Hd =:= law) orelse (Hd =:= 'bidi-law') orelse (Hd =:= 'verify-theorem')) of
                                                    true -> xan_mod_scan_body(al_cdr(Body), Mname, Exps, Expseen, Defmap, Typmap, Adtset, Imps);
                                                    false -> [nil | ("Module error: unsupported form (" ++ al_str(Hd) ++ ") inside module " ++ Mname)]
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

%% Verify that every symbol listed in a module's export set is actually defined in that module.
xan_mod_verify_exports(Exps, Defmap, Typmap, Mname) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> [true];
        false ->
            Nm = al_car(Exps),
            case (maps:is_key(Nm, Defmap) orelse maps:is_key(Nm, Typmap)) of
                true -> xan_mod_verify_exports(al_cdr(Exps), Defmap, Typmap, Mname);
                false -> [nil | ("Module error: exported name '" ++ Nm ++ "' not defined in module " ++ Mname)]
            end
    end.

%% Parse :as alias and :only symbol-list options on an (import ...) form.
xan_mod_parse_import_opts(Opts, Alias, Onlys, HasOnly) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> [true | al_vec([Alias, Onlys, HasOnly])];
        false ->
            Kw = al_car(Opts),
            case (is_atom(Kw) andalso (string:lowercase(al_str(Kw)) =:= ":as") andalso al_pairp(al_cdr(Opts)) andalso is_atom(al_car(al_cdr(Opts))) andalso (not al_truthy(xan_has_slash_p(al_str(al_car(al_cdr(Opts))))))) of
                true -> xan_mod_parse_import_opts(al_cdr(al_cdr(Opts)), string:lowercase(al_str(al_car(al_cdr(Opts)))), Onlys, HasOnly);
                false -> case (is_atom(Kw) andalso (string:lowercase(al_str(Kw)) =:= ":only") andalso al_pairp(al_cdr(Opts)) andalso al_truthy(xan_proper_list_p(al_car(al_cdr(Opts)))) andalso al_truthy(xan_all_symbols_p(al_car(al_cdr(Opts))))) of
                    true -> xan_mod_parse_import_opts(al_cdr(al_cdr(Opts)), Alias, al_car(al_cdr(Opts)), true);
                    false -> [nil | "Module error: invalid import option"]
                end
            end
    end.

%% Convert a list of symbols or strings into a lowercased string membership map.
% -spec xan_mod_list_to_str_set(list(A), xan_strset()) -> xan_strset().
xan_mod_list_to_str_set(Syms, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false -> xan_mod_list_to_str_set(al_cdr(Syms), al_put(M, string:lowercase(al_str(al_car(Syms))), true))
    end.

%% Verify that every symbol requested in an import's :only list is exported by the target module.
% -spec xan_mod_check_only_exported(xan_symlist(), xan_strset(), string()) -> xan_respair().
xan_mod_check_only_exported(Onlys, ExpSet, Target) ->
    case (Onlys =:= nil orelse Onlys =:= []) of
        true -> [true];
        false ->
            Nm = string:lowercase(al_str(al_car(Onlys))),
            case maps:is_key(Nm, ExpSet) of
                true -> xan_mod_check_only_exported(al_cdr(Onlys), ExpSet, Target);
                false -> [nil | ("Module error: '" ++ Nm ++ "' is not exported by module " ++ Target)]
            end
    end.

%% Check whether an imported symbol's (module . name) origin is a nullary ADT constructor.
xan_mod_is_nullary_orig_p(Orig, Mods) ->
    ((is_list(Orig) andalso Orig =/= []) andalso maps:is_key(al_car(Orig), Mods) andalso (maps:get(al_cdr(Orig), al_at(maps:get(al_car(Orig), Mods, nil), 3), nil) =:= nullary)).

%% Merge a module's unqualified exports into an import environment, tracking ambiguities and nullary ADT origins.
xan_mod_add_unqual_exps(Exps, Target, OnlySet, HasOnly, Mods, Umap, Amb, Uorig) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> al_vec([Umap, Amb, Uorig]);
        false ->
            Nm = al_car(Exps),
            case (al_truthy(HasOnly) andalso (not maps:is_key(Nm, OnlySet))) of
                true -> xan_mod_add_unqual_exps(al_cdr(Exps), Target, OnlySet, HasOnly, Mods, Umap, Amb, Uorig);
                false ->
                    Q = xan_mod_qual_sym(Target, Nm),
                    case (maps:is_key(Nm, Umap) andalso (not (maps:get(Nm, Umap, nil) =:= Q))) of
                        true ->
                            OldO = al_map_get_or(Uorig, Nm, nil),
                            AnyNull = case (OldO =:= 'amb-null') of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xan_mod_is_nullary_orig_p(OldO, Mods) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xan_mod_is_nullary_orig_p([Target | Nm], Mods) end end,
                            Uorig1 = case al_truthy(AnyNull) of
                                true -> al_put(Uorig, Nm, 'amb-null');
                                false -> maps:remove(Nm, Uorig)
                            end,
                            xan_mod_add_unqual_exps(al_cdr(Exps), Target, OnlySet, HasOnly, Mods, Umap, al_put(Amb, Nm, true), Uorig1);
                        false -> xan_mod_add_unqual_exps(al_cdr(Exps), Target, OnlySet, HasOnly, Mods, al_put(Umap, Nm, Q), Amb, al_put(Uorig, Nm, [Target | Nm]))
                    end
            end
    end.

%% Build import resolution tables: (vec unqual-map ambig-map alias-map imported-set unqual-origin)
xan_mod_build_impenv(Imps, CurMod, Mods, Umap, Amb, Amap, Iset, Uorig) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> [true | al_vec([Umap, Amb, Amap, Iset, Uorig])];
        false ->
            F = al_car(Imps),
            Target = string:lowercase(al_str(al_car(al_cdr(F)))),
            case ((not (CurMod =:= nil orelse CurMod =:= [])) andalso (Target =:= CurMod)) of
                true -> [nil | ("Module error: circular import " ++ CurMod ++ " -> " ++ CurMod)];
                false -> case (not maps:is_key(Target, Mods)) of
                    true -> [nil | ("Module error: unknown imported module '" ++ Target ++ "'")];
                    false -> xan_let_ok((ov(xan_mod_parse_import_opts(al_cdr(al_cdr(F)), nil, nil, nil)))(), begin
    Alias = al_at(ov, 0),
    Onlys = al_at(ov, 1),
    HasOnly = al_at(ov, 2),
    Minfo = maps:get(Target, Mods, nil),
    Exps = al_at(Minfo, 0),
    Expset = al_at(Minfo, 5),
    xan_let_ok((cr(case al_truthy(HasOnly) of
    true -> xan_mod_check_only_exported(Onlys, Expset, Target);
    false -> [true]
end))(), begin
    OnlySet = case al_truthy(HasOnly) of
        true -> xan_mod_list_to_str_set(Onlys, #{});
        false -> #{}
    end,
    Amap1 = case (not (Alias =:= nil orelse Alias =:= [])) of
        true -> al_put(Amap, Alias, Target);
        false -> Amap
    end,
    Iset1 = al_put(Iset, Target, true),
    case (not (Alias =:= nil orelse Alias =:= [])) of
        true -> xan_mod_build_impenv(al_cdr(Imps), CurMod, Mods, Umap, Amb, Amap1, Iset1, Uorig);
        false ->
            Ur = xan_mod_add_unqual_exps(Exps, Target, OnlySet, HasOnly, Mods, Umap, Amb, Uorig),
            xan_mod_build_impenv(al_cdr(Imps), CurMod, Mods, al_at(Ur, 0), al_at(Ur, 1), Amap1, Iset1, al_at(Ur, 2))
    end
end)
end)
                end
            end
    end.

%% DFS cycle detection across modules
xan_mod_cycle_dfs(Mname, Mods, Visiting, Visited) ->
    case maps:is_key(Mname, Visiting) of
        true -> xan_err_cat("Module error: circular import involving ", Mname);
        false -> case maps:is_key(Mname, Visited) of
            true -> [true | Visited];
            false -> Minfo = maps:get(Mname, Mods, nil),
            Imps = al_at(Minfo, 4),
            Vis1 = al_put(Visiting, Mname, true),
            xan_mod_cycle_imps(Imps, Mods, Vis1, Visited, Mname)
        end
    end.

%% Traverse a module's import edges during DFS import-cycle detection.
xan_mod_cycle_imps(Imps, Mods, Visiting, Visited, Cur) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> [true | al_put(Visited, Cur, true)];
        false ->
            Target = string:lowercase(al_str(al_car(al_cdr(al_car(Imps))))),
            case (not maps:is_key(Target, Mods)) of
                true -> xan_err_cat("Module error: unknown module ", Target);
                false -> xan_let_ok((r(xan_mod_cycle_dfs(Target, Mods, Visiting, Visited)))(), xan_mod_cycle_imps(al_cdr(Imps), Mods, Visiting, r, Cur))
            end
    end.

%% Rewrite identifier in module/top-level scope
xan_mod_rewrite_sym(Sym, CurMod, LocalDefs, LocalTyps, Impenv, Mods, Bnd) ->
    case ((not is_atom(Sym)) orelse (Sym =:= nil orelse Sym =:= []) orelse (Sym =:= true) orelse maps:is_key(Sym, Bnd)) of
        true -> [true | Sym];
        false ->
            S = string:lowercase(al_str(Sym)),
            Sl = xan_last_slash_loop(S, 0, -1),
            case (Sl >= 0) of
                true -> Pfx = al_sub(S, 0, Sl),
                Nm = al_sub(S, al_wrap((Sl + 1)), al_len(S)),
                Amap = al_at(Impenv, 2),
                Iset = al_at(Impenv, 3),
                Target = case maps:is_key(Pfx, Amap) of
                    true -> maps:get(Pfx, Amap, nil);
                    false -> case maps:is_key(Pfx, Iset) of
                        true -> Pfx;
                        false -> nil
                    end
                end,
                case (Target =:= nil orelse Target =:= []) of
                    true -> [nil | ("Module error: unimported qualified reference '" ++ S ++ "'")];
                    false ->
                        Minfo = maps:get(Target, Mods, nil),
                        Expset = al_at(Minfo, 5),
                        case maps:is_key(Nm, Expset) of
                            true -> [true | xan_mod_qual_sym(Target, Nm)];
                            false -> [nil | ("Module error: '" ++ Nm ++ "' is not exported by module " ++ Target)]
                        end
                end;
                false -> case ((not (CurMod =:= nil orelse CurMod =:= [])) andalso (maps:is_key(S, LocalDefs) orelse maps:is_key(S, LocalTyps))) of
                    true -> [true | xan_mod_qual_sym(CurMod, S)];
                    false -> case ((CurMod =:= nil orelse CurMod =:= []) andalso (maps:is_key(S, LocalDefs) orelse maps:is_key(S, LocalTyps))) of
                        true -> [true | Sym];
                        false -> case maps:is_key(S, al_at(Impenv, 1)) of
                            true -> [nil | ("Module error: ambiguous unqualified import '" ++ S ++ "'")];
                            false -> case maps:is_key(S, al_at(Impenv, 0)) of
                                true -> [true | maps:get(S, al_at(Impenv, 0), nil)];
                                false -> [true | Sym]
                            end
                        end
                    end
                end
            end
    end.

%% Qualify user-defined type references inside a type expression during module flattening.
xan_mod_rw_type(Ty, CurMod, LocalTyps, Impenv, Mods, Tparams) ->
    case is_atom(Ty) of
        true -> case (maps:is_key(Ty, Tparams) orelse al_truthy(xan_known_prim_type_p(Ty)) orelse al_truthy(begin
    S = string:lowercase(al_str(Ty)),
    ((S =:= "fn") orelse (S =:= "function") orelse (S =:= "values") orelse (S =:= "struct"))
end)) of
            true -> [true | Ty];
            false -> xan_mod_rewrite_sym(Ty, CurMod, #{}, LocalTyps, Impenv, Mods, Tparams)
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xan_proper_list_p(Ty))) of
            true -> xan_mod_rw_type_list(Ty, CurMod, LocalTyps, Impenv, Mods, Tparams, nil);
            false -> [true | Ty]
        end
    end.

%% Qualify a list of type argument expressions during module flattening.
xan_mod_rw_type_list(Xs, CurMod, LocalTyps, Impenv, Mods, Tparams, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> xan_let_ok((r(xan_mod_rw_type(al_car(Xs), CurMod, LocalTyps, Impenv, Mods, Tparams)))(), xan_mod_rw_type_list(al_cdr(Xs), CurMod, LocalTyps, Impenv, Mods, Tparams, [r | Acc]))
    end.

%% Rewrite symbol references across a list of expressions in module scope.
xan_mod_rw_expr_list(Xs, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> xan_let_ok((r(xan_mod_rw_expr(al_car(Xs), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd)))(), xan_mod_rw_expr_list(al_cdr(Xs), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, [r | Acc]))
    end.

%% Rewrite let/let*/par-let binding RHSes and extend the local binder mask.
xan_mod_rw_let_binds(Binds, CurMod, Ldefs, Ltyps, Impenv, Mods, EvalBnd, BodyBnd, SeqP, Acc) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> [true | [lists:reverse(Acc) | BodyBnd]];
        false ->
            B = al_car(Binds),
            case (not ((is_list(B) andalso B =/= []) andalso (xan_proper_list_len(B) =:= 2) andalso is_atom(al_car(B)))) of
                true -> [nil | "Module error: malformed let binding"];
                false ->
                    xan_let_ok((vr(xan_mod_rw_expr(al_car(al_cdr(B)), CurMod, Ldefs, Ltyps, Impenv, Mods, EvalBnd)))(), begin
    Nbnd = al_put(BodyBnd, al_car(B), true),
    Neval = case al_truthy(SeqP) of
        true -> Nbnd;
        false -> EvalBnd
    end,
    xan_mod_rw_let_binds(al_cdr(Binds), CurMod, Ldefs, Ltyps, Impenv, Mods, Neval, Nbnd, SeqP, [[al_car(B), vr] | Acc])
end)
            end
    end.

%% Rewrite match patterns in module scope, distinguishing nullary ADT constructors from pattern variables (patterns are
%% pre-normalized by `xan-mnorm-eval`, so an `else` left here is an ordinary binder).
xan_mod_rw_pat(Pat, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse (Pat =:= true) orelse is_number(Pat) orelse is_list(Pat)) of
        true -> [true | [Pat | Bnd]];
        false -> case is_atom(Pat) of
            true -> case (Pat =:= '_') of
                true -> [true | [Pat | Bnd]];
                false ->
                    S = string:lowercase(al_str(Pat)),
                    IsLocNull = case (not (CurMod =:= nil orelse CurMod =:= [])) of true -> case maps:is_key(S, Ldefs) of true -> begin
                        Minfo = maps:get(CurMod, Mods, nil),
                        (maps:get(S, al_at(Minfo, 3), nil) =:= nullary)
                    end; false -> nil end; false -> nil end,
                    ImpOrig = al_map_get_or(al_at(Impenv, 4), S, nil),
                    case ((not al_truthy(IsLocNull)) andalso (not ((not (CurMod =:= nil orelse CurMod =:= [])) andalso maps:is_key(S, Ldefs))) andalso (ImpOrig =:= 'amb-null')) of
                        true -> [nil | ("Module error: ambiguous imported nullary ADT constructor '" ++ S ++ "' in match pattern")];
                        false -> case (al_truthy(IsLocNull) orelse al_truthy(xan_mod_is_nullary_orig_p(ImpOrig, Mods)) orelse al_truthy(xan_has_slash_p(S))) of
                            true -> xan_let_ok((rr(xan_mod_rewrite_sym(Pat, CurMod, Ldefs, Ltyps, Impenv, Mods, #{})))(), [true | [rr | Bnd]]);
                            false -> [true | [Pat | al_put(Bnd, Pat, true)]]
                        end
                    end
            end;
            false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat)) andalso is_atom(al_car(Pat))) of
                true -> Hd = al_car(Pat),
                case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float')) of
                    true -> [true | [Pat | Bnd]];
                    false -> case ((Hd =:= cons) orelse (Hd =:= 'or')) of
                        true -> xan_let_ok((ar(xan_mod_rw_pat_list(al_cdr(Pat), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil)))(), [true | [[Hd | al_car(ar)] | al_cdr(ar)]]);
                        false -> xan_let_ok((hr(xan_mod_rewrite_sym(Hd, CurMod, Ldefs, Ltyps, Impenv, Mods, #{})))(ar(xan_mod_rw_pat_list(al_cdr(Pat), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil))), [true | [[hr | al_car(ar)] | al_cdr(ar)]])
                    end
                end;
                false -> [true | [Pat | Bnd]]
            end
        end
    end.

%% Locate the final '__' separator index in a flattened symbol name so names containing '__' split cleanly.
xan_find_last_dunder_loop(S, I, N, Last) ->
    case (al_wrap((I + 1)) >= N) of
        true -> Last;
        false -> case ((al_at(S, I) =:= 95) andalso (al_at(S, al_wrap((I + 1))) =:= 95)) of
            true -> xan_find_last_dunder_loop(S, al_wrap((I + 2)), N, I);
            false -> xan_find_last_dunder_loop(S, al_wrap((I + 1)), N, Last)
        end
    end.

%% Check whether a flattened mod__variant string names a nullary ADT constructor.
xan_mod_is_nullary_qual_p(Qstr, Mods) ->
    Du = xan_find_last_dunder_loop(Qstr, 0, al_len(Qstr), -1),
    case (Du < 0) of
        true -> nil;
        false ->
            Mn = al_sub(Qstr, 0, Du),
            Vn = al_sub(Qstr, al_wrap((Du + 2)), al_len(Qstr)),
            case maps:is_key(Mn, Mods) of
                true -> (maps:get(Vn, al_at(maps:get(Mn, Mods, nil), 3), nil) =:= nullary);
                false -> nil
            end
    end.

%% Rewrite a list of nested match sub-patterns while threading newly bound pattern variables.
xan_mod_rw_pat_list(Ps, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [true | [lists:reverse(Acc) | Bnd]];
        false -> xan_let_ok((r(xan_mod_rw_pat(al_car(Ps), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd)))(), xan_mod_rw_pat_list(al_cdr(Ps), CurMod, Ldefs, Ltyps, Impenv, Mods, al_cdr(r), [al_car(r) | Acc]))
    end.

%% Rewrite match clause patterns, :when guards, and bodies in module scope.
xan_mod_rw_match_clauses(Cls, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Sr = xan_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sr, 0)) of
                true -> [nil | "Module error: malformed match clause"];
                false ->
                    xan_let_ok((pr(xan_mod_rw_pat(al_at(Sr, 1), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd)))(g1(case al_truthy(al_at(Sr, 2)) of
    true -> xan_mod_rw_expr(al_at(Sr, 3), CurMod, Ldefs, Ltyps, Impenv, Mods, al_cdr(pr));
    false -> [true]
end), b1(xan_mod_rw_expr_list(al_at(Sr, 4), CurMod, Ldefs, Ltyps, Impenv, Mods, al_cdr(pr), nil))), begin
    Cl1 = case al_truthy(al_at(Sr, 2)) of
        true -> [al_car(pr) | [':when' | [g1 | b1]]];
        false -> [al_car(pr) | b1]
    end,
    xan_mod_rw_match_clauses(al_cdr(Cls), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, [Cl1 | Acc])
end)
            end
    end.

%% Rewrite all test and body expressions in cond clauses within module scope.
xan_mod_rw_cond_clauses(Cls, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl)))) of
                true -> [nil | "Module error: malformed cond clause"];
                false -> xan_let_ok((e1(xan_mod_rw_expr_list(Cl, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil)))(), xan_mod_rw_cond_clauses(al_cdr(Cls), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, [e1 | Acc]))
            end
    end.

%% Rewrite case branch bodies while keeping literal dispatch keys untouched.
xan_mod_rw_case_clauses(Cls, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl)) andalso al_pairp(al_cdr(Cl)))) of
                true -> [nil | "Module error: malformed case clause"];
                false -> xan_let_ok((e1(xan_mod_rw_expr_list(al_cdr(Cl), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil)))(), xan_mod_rw_case_clauses(al_cdr(Cls), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, [[al_car(Cl) | e1] | Acc]))
            end
    end.

%% Rewrite an expression in module or top-level scope, resolving qualified/imported names and rejecting builtin shadowing.
xan_mod_rw_expr(Expr, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd) ->
    case is_atom(Expr) of
        true -> xan_mod_rewrite_sym(Expr, CurMod, Ldefs, case (CurMod =:= nil orelse CurMod =:= []) of
    true -> #{};
    false -> Ltyps
end, Impenv, Mods, Bnd);
        false -> case (not (is_list(Expr) andalso Expr =/= [])) of
            true -> [true | Expr];
            false -> case (not al_truthy(xan_proper_list_p(Expr))) of
                true -> [true | Expr];
                false -> Hd = al_car(Expr),
                case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float')) of
                    true -> [true | Expr];
                    false -> case ((Hd =:= 'let') orelse (Hd =:= 'par-let') orelse (Hd =:= 'let*')) of
                        true -> case ((xan_proper_list_len(Expr) < 3) orelse (not al_truthy(xan_proper_list_p(al_car(al_cdr(Expr)))))) of
                            true -> xan_err_cat("Module error: malformed ", al_str(Hd));
                            false -> xan_let_ok((br(xan_mod_rw_let_binds(al_car(al_cdr(Expr)), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, Bnd, (Hd =:= 'let*'), nil)))(bd(xan_mod_rw_expr_list(al_cdr(al_cdr(Expr)), CurMod, Ldefs, Ltyps, Impenv, Mods, al_cdr(br), nil))), [true | [Hd | [al_car(br) | bd]]])
                        end;
                        false -> case ((Hd =:= bind) orelse (Hd =:= 'mv-let')) of
                            true -> case ((xan_proper_list_len(Expr) < 4) orelse (not al_truthy(xan_proper_list_p(al_car(al_cdr(Expr))))) orelse (not al_truthy(xan_all_symbols_p(al_car(al_cdr(Expr)))))) of
                                true -> xan_err_cat("Module error: malformed ", al_str(Hd));
                                false -> xan_let_ok((p1(xan_mod_rw_expr(al_nth(2, Expr), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd)))(bd(xan_mod_rw_expr_list(al_cdr(al_cdr(al_cdr(Expr))), CurMod, Ldefs, Ltyps, Impenv, Mods, xan_mod_bind_syms(al_car(al_cdr(Expr)), Bnd), nil))), [true | [Hd | [al_car(al_cdr(Expr)) | [p1 | bd]]]])
                            end;
                            false -> case (Hd =:= 'cond') of
                                true -> xan_let_ok((c1(xan_mod_rw_cond_clauses(al_cdr(Expr), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil)))(), [true | ['cond' | c1]]);
                                false -> case (Hd =:= 'case') of
                                    true -> case (xan_proper_list_len(Expr) < 2) of
                                        true -> [nil | "Module error: malformed case"];
                                        false -> xan_let_ok((s1(xan_mod_rw_expr(al_car(al_cdr(Expr)), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd)))(c1(xan_mod_rw_case_clauses(al_cdr(al_cdr(Expr)), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil))), [true | ['case' | [s1 | c1]]])
                                    end;
                                    false -> case (Hd =:= match) of
                                        true -> case (xan_proper_list_len(Expr) < 2) of
                                            true -> [nil | "Module error: malformed match"];
                                            false -> xan_let_ok((s1(xan_mod_rw_expr(al_car(al_cdr(Expr)), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd)))(c1(xan_mod_rw_match_clauses(al_cdr(al_cdr(Expr)), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil))), [true | [match | [s1 | c1]]])
                                        end;
                                        false -> Hs = string:lowercase(al_str(Hd)),
                                        ShadowRes = case al_truthy(xan_reserved_op_p(Hd)) of true -> (((not (CurMod =:= nil orelse CurMod =:= [])) andalso maps:is_key(Hs, Ldefs)) orelse maps:is_key(Hs, al_at(Impenv, 0))); false -> nil end,
                                        case al_truthy(ShadowRes) of
                                            true -> [nil | ("Module error: cannot shadow builtin/special op '" ++ Hs ++ "'")];
                                            false ->
                                                xan_let_ok((h1(case al_truthy(xan_reserved_op_p(Hd)) of
    true -> [true | Hd];
    false ->
        xan_mod_rewrite_sym(Hd, CurMod, Ldefs, case (CurMod =:= nil orelse CurMod =:= []) of
    true -> #{};
    false -> Ltyps
end, Impenv, Mods, Bnd)
end))(a1(xan_mod_rw_expr_list(al_cdr(Expr), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil))), [true | [h1 | a1]])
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

%% Insert a list of bound local variable symbols into a lexical binder set.
xan_mod_bind_syms(Syms, Bnd) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Bnd;
        false -> xan_mod_bind_syms(al_cdr(Syms), al_put(Bnd, al_car(Syms), true))
    end.

%% Rewrite function parameter types and inline refinement predicates in module scope.
xan_mod_rw_params(Ps, CurMod, Ldefs, Ltyps, Impenv, Mods, Tparams, Bnd, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [true | [lists:reverse(Acc) | Bnd]];
        false -> case (not (is_list(Ps) andalso Ps =/= [])) of
            true -> [nil | "Module error: malformed parameter list"];
            false -> P = al_car(Ps),
            case is_atom(P) of
                true -> xan_mod_rw_params(al_cdr(Ps), CurMod, Ldefs, Ltyps, Impenv, Mods, Tparams, al_put(Bnd, P, true), [P | Acc]);
                false -> case ((is_list(P) andalso P =/= []) andalso (xan_proper_list_len(P) =:= 2) andalso is_atom(al_car(P))) of
                    true -> xan_let_ok((tr(xan_mod_rw_type(al_car(al_cdr(P)), CurMod, Ltyps, Impenv, Mods, Tparams)))(), xan_mod_rw_params(al_cdr(Ps), CurMod, Ldefs, Ltyps, Impenv, Mods, Tparams, al_put(Bnd, al_car(P), true), [[al_car(P), tr] | Acc]));
                    false -> case ((is_list(P) andalso P =/= []) andalso (xan_proper_list_len(P) =:= 3) andalso is_atom(al_car(P))) of
                        true -> xan_let_ok((tr(xan_mod_rw_type(al_car(al_cdr(P)), CurMod, Ltyps, Impenv, Mods, Tparams)))(), begin
    Nbnd = al_put(Bnd, al_car(P), true),
    xan_let_ok((pr(xan_mod_rw_expr(al_nth(2, P), CurMod, Ldefs, Ltyps, Impenv, Mods, Nbnd)))(), xan_mod_rw_params(al_cdr(Ps), CurMod, Ldefs, Ltyps, Impenv, Mods, Tparams, Nbnd, [[al_car(P), tr, pr] | Acc]))
end);
                        false -> [nil | "Module error: malformed parameter"]
                    end
                end
            end
        end
    end.

%% Rewrite field type expressions in a struct declaration during module flattening.
xan_mod_rw_struct_fields(Fs, CurMod, Ltyps, Impenv, Mods, Tparams, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            F = al_car(Fs),
            case ((is_list(F) andalso F =/= []) andalso (xan_proper_list_len(F) =:= 2) andalso is_atom(al_car(F))) of
                true -> xan_let_ok((tr(xan_mod_rw_type(al_car(al_cdr(F)), CurMod, Ltyps, Impenv, Mods, Tparams)))(), xan_mod_rw_struct_fields(al_cdr(Fs), CurMod, Ltyps, Impenv, Mods, Tparams, [[al_car(F), tr] | Acc]));
                false -> xan_mod_rw_struct_fields(al_cdr(Fs), CurMod, Ltyps, Impenv, Mods, Tparams, [F | Acc])
            end
    end.

%% Qualify ADT variant names and rewrite variant field types during module flattening.
xan_mod_rw_data_vars(Vs, CurMod, Ltyps, Impenv, Mods, Tparams, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            V = al_car(Vs),
            case is_atom(V) of
                true -> Nv = case (CurMod =:= nil orelse CurMod =:= []) of
                    true -> V;
                    false -> xan_mod_qual_sym(CurMod, string:lowercase(al_str(V)))
                end,
                xan_mod_rw_data_vars(al_cdr(Vs), CurMod, Ltyps, Impenv, Mods, Tparams, [Nv | Acc]);
                false -> case ((is_list(V) andalso V =/= []) andalso al_truthy(xan_proper_list_p(V)) andalso is_atom(al_car(V))) of
                    true -> Nv_1 = case (CurMod =:= nil orelse CurMod =:= []) of
                        true -> al_car(V);
                        false -> xan_mod_qual_sym(CurMod, string:lowercase(al_str(al_car(V))))
                    end,
                    xan_let_ok((fr(xan_mod_rw_struct_fields(al_cdr(V), CurMod, Ltyps, Impenv, Mods, Tparams, nil)))(), xan_mod_rw_data_vars(al_cdr(Vs), CurMod, Ltyps, Impenv, Mods, Tparams, [[Nv_1 | fr] | Acc]));
                    false -> [nil | "Module error: malformed data variant"]
                end
            end
    end.

%% Check whether a symbol is a type name or type constructor to disambiguate return refinements from parameterized types.
xan_mod_is_type_head_p(Sym, CurMod, Ltyps, Impenv, Mods) ->
    case (not is_atom(Sym)) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(Sym)),
            case xan_known_prim_type_p(Sym) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (S =:= "fn") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case (S =:= "function") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case (S =:= "values") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case (S =:= "struct") of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case maps:is_key(S, Ltyps) of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> case case maps:is_key(S, al_at(Impenv, 4)) of true -> begin
                Orig = maps:get(S, al_at(Impenv, 4), nil),
                ((is_list(Orig) andalso Orig =/= []) andalso maps:is_key(al_cdr(Orig), al_at(maps:get(al_car(Orig), Mods, nil), 2)))
            end; false -> nil end of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> begin
                Sl = xan_last_slash_loop(S, 0, -1),
                case (Sl >= 0) of
                    true ->
                        Pfx = al_sub(S, 0, Sl),
                        Nm = al_sub(S, al_wrap((Sl + 1)), al_len(S)),
                        Amap = al_at(Impenv, 2),
                        Iset = al_at(Impenv, 3),
                        Tgt = case maps:is_key(Pfx, Amap) of
                            true -> maps:get(Pfx, Amap, nil);
                            false -> case maps:is_key(Pfx, Iset) of
                                true -> Pfx;
                                false -> nil
                            end
                        end,
                        ((not (Tgt =:= nil orelse Tgt =:= [])) andalso maps:is_key(Nm, al_at(maps:get(Tgt, Mods, nil), 2)));
                    false -> nil
                end
            end end end end end end end end
    end.

%% Check whether a flattened mod__type string names a declared module type.
xan_mod_is_type_qual_p(Qstr, Mods) ->
    Du = xan_find_last_dunder_loop(Qstr, 0, al_len(Qstr), -1),
    case (Du < 0) of
        true -> nil;
        false ->
            Mn = al_sub(Qstr, 0, Du),
            Tn = al_sub(Qstr, al_wrap((Du + 2)), al_len(Qstr)),
            (maps:is_key(Mn, Mods) andalso maps:is_key(Tn, al_at(maps:get(Mn, Mods, nil), 2)))
    end.

%% Explicit-stack walk checking whether an expression contains an unquoted value reference to 'result',
%% skipping declared type heads like (Result i64 str) so ADT/type names named Result are not confused with 'result'.
xan_ret_mentions_result_loop(Stk, CurMod, Ltyps, Impenv, Mods) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> case (string:lowercase(al_str(E)) =:= "result") of
                    true -> true;
                    false -> xan_ret_mentions_result_loop(Rem, CurMod, Ltyps, Impenv, Mods)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> Hd = al_car(E),
                    case (is_atom(Hd) andalso ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float'))) of
                        true -> xan_ret_mentions_result_loop(Rem, CurMod, Ltyps, Impenv, Mods);
                        false -> case (is_atom(Hd) andalso al_truthy(xan_mod_is_type_head_p(Hd, CurMod, Ltyps, Impenv, Mods))) of
                            true -> xan_ret_mentions_result_loop([al_cdr(E) | Rem], CurMod, Ltyps, Impenv, Mods);
                            false -> xan_ret_mentions_result_loop([Hd | [al_cdr(E) | Rem]], CurMod, Ltyps, Impenv, Mods)
                        end
                    end;
                    false -> xan_ret_mentions_result_loop(Rem, CurMod, Ltyps, Impenv, Mods)
                end
            end
    end.

%% Detect whether a return-annotation subform mentions 'result' as a value, distinguishing refinements from type args.
xan_ret_mentions_result_p(Expr, CurMod, Ltyps, Impenv, Mods) ->
    xan_ret_mentions_result_loop([Expr], CurMod, Ltyps, Impenv, Mods).

%% Rewrite a return type or inline refined return spec (with 'result bound) during module flattening.
xan_mod_rw_ret_spec(Spec, CurMod, Ldefs, Ltyps, Impenv, Mods, Tparams, Bnd) ->
    case ((is_list(Spec) andalso Spec =/= []) andalso (xan_proper_list_len(Spec) =:= 2) andalso al_pairp(al_car(al_cdr(Spec))) andalso (al_truthy(xan_ret_mentions_result_p(al_car(al_cdr(Spec)), CurMod, Ltyps, Impenv, Mods)) orelse (not al_truthy(xan_mod_is_type_head_p(al_car(al_car(al_cdr(Spec))), CurMod, Ltyps, Impenv, Mods))))) of
        true -> xan_let_ok((tr(xan_mod_rw_type(al_car(Spec), CurMod, Ltyps, Impenv, Mods, Tparams)))(er(xan_mod_rw_expr(al_car(al_cdr(Spec)), CurMod, Ldefs, Ltyps, Impenv, Mods, al_put(Bnd, result, true)))), [true | [tr, er]]);
        false -> xan_mod_rw_type(Spec, CurMod, Ltyps, Impenv, Mods, Tparams)
    end.

%% Rewrite leading requires/ensures/decreases contract clauses and body expressions in module scope.
xan_mod_rw_clauses_and_body(Rest, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, Acc) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            F = al_car(Rest),
            case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso is_atom(al_car(F)) andalso ((al_car(F) =:= requires) orelse (al_car(F) =:= ensures) orelse (al_car(F) =:= decreases))) of
                true ->
                    Ebnd = case (al_car(F) =:= ensures) of
                        true -> al_put(Bnd, result, true);
                        false -> Bnd
                    end,
                    xan_let_ok((er(xan_mod_rw_expr_list(al_cdr(F), CurMod, Ldefs, Ltyps, Impenv, Mods, Ebnd, nil)))(), xan_mod_rw_clauses_and_body(al_cdr(Rest), CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, [[al_car(F) | er] | Acc]));
                false -> xan_let_ok((br(xan_mod_rw_expr_list(Rest, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil)))(), [true | xan_rev_append(Acc, br)])
            end
    end.

%% Flatten one top-level or module-body declaration (def, struct, data, law) into qualified top-level form.
xan_mod_rw_form(F, CurMod, Ldefs, Ltyps, Impenv, Mods) ->
    case ((not (is_list(F) andalso F =/= [])) orelse (not al_truthy(xan_proper_list_p(F))) orelse (not is_atom(al_car(F)))) of
        true -> [true | [F]];
        false ->
            Hd = al_car(F),
            case ((Hd =:= import) orelse (Hd =:= export)) of
                true -> [true];
                false -> case ((Hd =:= def) orelse (Hd =:= defun) orelse (Hd =:= 'def-')) of
                    true -> Hdr = case al_pairp(al_cdr(F)) of
                        true -> xan_parse_def_header(al_car(al_cdr(F)));
                        false -> nil
                    end,
                    case ((xan_proper_list_len(F) < 4) orelse (Hdr =:= nil orelse Hdr =:= []) orelse (not al_truthy(xan_proper_list_p(al_nth(2, F))))) of
                        true -> [nil | "Module error: malformed def/defun form"];
                        false ->
                            Nm = al_car(Hdr),
                            Tps = al_cdr(Hdr),
                            Nnm = case (CurMod =:= nil orelse CurMod =:= []) of
                                true -> Nm;
                                false -> xan_mod_qual_sym(CurMod, string:lowercase(al_str(Nm)))
                            end,
                            Nhdr = case (Tps =:= nil orelse Tps =:= []) of
                                true -> Nnm;
                                false -> [Nnm | Tps]
                            end,
                            TpSet = xan_mod_bind_syms(Tps, #{}),
                            Ps = al_nth(2, F),
                            xan_let_ok((a__tchk(xan_validate_tparams(Tps, ("def " ++ al_str(Nm)))))(pr(xan_mod_rw_params(Ps, CurMod, Ldefs, Ltyps, Impenv, Mods, TpSet, #{}, nil))), begin
    Ps1 = al_car(pr),
    Bnd = al_cdr(pr),
    Rest0 = al_cdr(al_cdr(al_cdr(F))),
    HasRet = case (is_list(Rest0) andalso Rest0 =/= []) of true -> case al_truthy(xan_arrow_sym_p(al_car(Rest0))) of true -> al_pairp(al_cdr(Rest0)); false -> nil end; false -> nil end,
    xan_let_ok((rr(case al_truthy(HasRet) of
    true -> xan_mod_rw_ret_spec(al_car(al_cdr(Rest0)), CurMod, Ldefs, Ltyps, Impenv, Mods, TpSet, Bnd);
    false -> [true]
end))(), begin
    Rest1 = case al_truthy(HasRet) of
        true -> al_cdr(al_cdr(Rest0));
        false -> Rest0
    end,
    HasCap = case (is_list(Rest1) andalso Rest1 =/= []) of true -> case al_truthy(xan_cap_form_p(al_car(Rest1))) of true -> al_pairp(al_cdr(Rest1)); false -> nil end; false -> nil end,
    CapTok = case al_truthy(HasCap) of
        true -> al_car(Rest1);
        false -> nil
    end,
    Rest2 = case al_truthy(HasCap) of
        true -> al_cdr(Rest1);
        false -> Rest1
    end,
    xan_let_ok((br(xan_mod_rw_clauses_and_body(Rest2, CurMod, Ldefs, Ltyps, Impenv, Mods, Bnd, nil)))(), begin
    Tail1 = case al_truthy(HasCap) of
        true -> [CapTok | br];
        false -> br
    end,
    Tail2 = case al_truthy(HasRet) of
        true -> ['->' | [rr | Tail1]];
        false -> Tail1
    end,
    [true | [[Hd | [Nhdr | [Ps1 | Tail2]]]]]
end)
end)
end)
                    end;
                    false -> case (Hd =:= type) of
                        true -> Hdr_1 = case (xan_proper_list_len(F) =:= 3) of
                            true -> xan_parse_type_header(al_car(al_cdr(F)));
                            false -> nil
                        end,
                        case (Hdr_1 =:= nil orelse Hdr_1 =:= []) of
                            true -> [nil | "Module error: malformed type alias"];
                            false ->
                                Tn = al_car(Hdr_1),
                                Ntn = case (CurMod =:= nil orelse CurMod =:= []) of
                                    true -> Tn;
                                    false -> xan_mod_qual_sym(CurMod, string:lowercase(al_str(Tn)))
                                end,
                                Tps_1 = al_cdr(Hdr_1),
                                Nhdr_1 = case (Tps_1 =:= nil orelse Tps_1 =:= []) of
                                    true -> Ntn;
                                    false -> [Ntn | Tps_1]
                                end,
                                TpSet_1 = xan_mod_bind_syms(Tps_1, #{}),
                                xan_let_ok((a__tchk(xan_validate_tparams(Tps_1, ("type " ++ al_str(Tn)))))(tr(xan_mod_rw_type(al_nth(2, F), CurMod, Ltyps, Impenv, Mods, TpSet_1))), [true | [[type, Nhdr_1, tr]]])
                        end;
                        false -> case ((Hd =:= struct) orelse (Hd =:= defstruct)) of
                            true -> Hdr_2 = case al_pairp(al_cdr(F)) of
                                true -> xan_parse_type_header(al_car(al_cdr(F)));
                                false -> nil
                            end,
                            case (Hdr_2 =:= nil orelse Hdr_2 =:= []) of
                                true -> [nil | "Module error: malformed struct"];
                                false ->
                                    Tn_1 = al_car(Hdr_2),
                                    Ntn_1 = case (CurMod =:= nil orelse CurMod =:= []) of
                                        true -> Tn_1;
                                        false -> xan_mod_qual_sym(CurMod, string:lowercase(al_str(Tn_1)))
                                    end,
                                    Tps_2 = al_cdr(Hdr_2),
                                    Nhdr_2 = case (Tps_2 =:= nil orelse Tps_2 =:= []) of
                                        true -> Ntn_1;
                                        false -> [Ntn_1 | Tps_2]
                                    end,
                                    TpSet_2 = xan_mod_bind_syms(Tps_2, #{}),
                                    xan_let_ok((fr(xan_mod_rw_struct_fields(al_cdr(al_cdr(F)), CurMod, Ltyps, Impenv, Mods, TpSet_2, nil)))(), [true | [[Hd | [Nhdr_2 | fr]]]])
                            end;
                            false -> case (Hd =:= data) of
                                true -> Hdr_3 = case al_pairp(al_cdr(F)) of
                                    true -> xan_parse_type_header(al_car(al_cdr(F)));
                                    false -> nil
                                end,
                                case (Hdr_3 =:= nil orelse Hdr_3 =:= []) of
                                    true -> [nil | "Module error: malformed data"];
                                    false ->
                                        Tn_2 = al_car(Hdr_3),
                                        Ntn_2 = case (CurMod =:= nil orelse CurMod =:= []) of
                                            true -> Tn_2;
                                            false -> xan_mod_qual_sym(CurMod, string:lowercase(al_str(Tn_2)))
                                        end,
                                        Tps_3 = al_cdr(Hdr_3),
                                        Nhdr_3 = case (Tps_3 =:= nil orelse Tps_3 =:= []) of
                                            true -> Ntn_2;
                                            false -> [Ntn_2 | Tps_3]
                                        end,
                                        TpSet_3 = xan_mod_bind_syms(Tps_3, #{}),
                                        xan_let_ok((vr(xan_mod_rw_data_vars(al_cdr(al_cdr(F)), CurMod, Ltyps, Impenv, Mods, TpSet_3, nil)))(), [true | [[data | [Nhdr_3 | vr]]]])
                                end;
                                false -> case ((Hd =:= law) orelse (Hd =:= 'bidi-law') orelse (Hd =:= 'verify-theorem')) of
                                    true -> case (not al_truthy(xan_law_form_valid_p(F))) of
                                        true -> [nil | "Module error: malformed law form"];
                                        false ->
                                            Lnm = al_car(al_cdr(F)),
                                            Nlnm = case (CurMod =:= nil orelse CurMod =:= []) of
                                                true -> Lnm;
                                                false -> xan_mod_qual_sym(CurMod, string:lowercase(al_str(Lnm)))
                                            end,
                                            Lvars = al_nth(2, F),
                                            xan_let_ok((a__vchk(xan_check_unique_syms(Lvars, #{}, ("law " ++ al_str(Nlnm)))))(), begin
    Lbnd = xan_mod_bind_syms(Lvars, #{}),
    xan_let_ok((lr(xan_mod_rw_expr(al_nth(3, F), CurMod, Ldefs, Ltyps, Impenv, Mods, Lbnd)))(rr(xan_mod_rw_expr(al_nth(4, F), CurMod, Ldefs, Ltyps, Impenv, Mods, Lbnd))), [true | [[Hd, Nlnm, Lvars, lr, rr]]])
end)
                                    end;
                                    false -> xan_let_ok((er(xan_mod_rw_expr(F, CurMod, Ldefs, Ltyps, Impenv, Mods, #{})))(), [true | [er]])
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Flatten a list of module or top-level forms into a single flat form stream.
xan_mod_rw_form_list(Fs, CurMod, Ldefs, Ltyps, Impenv, Mods, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> xan_let_ok((r(xan_mod_rw_form(al_car(Fs), CurMod, Ldefs, Ltyps, Impenv, Mods)))(), xan_mod_rw_form_list(al_cdr(Fs), CurMod, Ldefs, Ltyps, Impenv, Mods, xan_rev_append(r, Acc)))
    end.

%% Collect and scan all module declarations, top-level imports, and top-level forms before flattening.
xan_mod_collect_all(Forms, Mods, ModOrder, TopImps, TopForms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [true | al_vec([Mods, lists:reverse(ModOrder), lists:reverse(TopImps), lists:reverse(TopForms)])];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso (al_car(F) =:= module)) of
                true -> case ((xan_proper_list_len(F) < 2) orelse (not is_atom(al_car(al_cdr(F))))) of
                    true -> [nil | "Module error: malformed module declaration"];
                    false ->
                        Mname = string:lowercase(al_str(al_car(al_cdr(F)))),
                        case (not al_truthy(xan_mod_valid_name_p(Mname))) of
                            true -> [nil | ("Module error: invalid module name '" ++ Mname ++ "'")];
                            false -> case maps:is_key(Mname, Mods) of
                                true -> [nil | ("Module error: duplicate module '" ++ Mname ++ "'")];
                                false -> xan_let_ok((mv(xan_mod_scan_body(al_cdr(al_cdr(F)), Mname, nil, #{}, #{}, #{}, #{}, nil)))(vr(xan_mod_verify_exports(al_at(mv, 0), al_at(mv, 1), al_at(mv, 2), Mname))), begin
    Expset = xan_mod_list_to_str_set(al_at(mv, 0), #{}),
    Rec = al_vec([al_at(mv, 0), al_at(mv, 1), al_at(mv, 2), al_at(mv, 3), al_at(mv, 4), Expset, al_cdr(al_cdr(F))]),
    xan_mod_collect_all(al_cdr(Forms), al_put(Mods, Mname, Rec), [Mname | ModOrder], TopImps, TopForms)
end)
                            end
                        end
                end;
                false -> case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso (al_car(F) =:= import)) of
                    true -> case (al_null(al_cdr(F)) orelse (not is_atom(al_car(al_cdr(F)))) orelse (not al_truthy(xan_mod_valid_name_p(string:lowercase(al_str(al_car(al_cdr(F)))))))) of
                        true -> [nil | "Module error: invalid top-level import"];
                        false -> xan_mod_collect_all(al_cdr(Forms), Mods, ModOrder, [F | TopImps], TopForms)
                    end;
                    false -> xan_mod_collect_all(al_cdr(Forms), Mods, ModOrder, TopImps, [F | TopForms])
                end
            end
    end.

%% Run DFS cycle detection across all declared modules to reject circular imports.
xan_mod_check_cycles(Morder, Mods, Visited) ->
    case (Morder =:= nil orelse Morder =:= []) of
        true -> [true];
        false -> xan_let_ok((r(xan_mod_cycle_dfs(al_car(Morder), Mods, #{}, Visited)))(), xan_mod_check_cycles(al_cdr(Morder), Mods, r))
    end.

%% Flatten every module's body in declaration order using its resolved import environment.
xan_mod_flatten_mods(Morder, Mods, Acc) ->
    case (Morder =:= nil orelse Morder =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Mn = al_car(Morder),
            Minfo = maps:get(Mn, Mods, nil),
            xan_let_ok((ier(xan_mod_build_impenv(al_at(Minfo, 4), Mn, Mods, #{}, #{}, #{}, #{}, #{})))(fr(xan_mod_rw_form_list(al_at(Minfo, 6), Mn, al_at(Minfo, 1), al_at(Minfo, 2), ier, Mods, nil))), xan_mod_flatten_mods(al_cdr(Morder), Mods, xan_rev_append(fr, Acc)))
    end.

%% Collect top-level struct, data, and type alias names so top-level return specs recognize local type heads.
xan_mod_collect_top_typs(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(F)) andalso ((al_car(F) =:= struct) orelse (al_car(F) =:= defstruct) orelse (al_car(F) =:= data) orelse (al_car(F) =:= type))) of
                true ->
                    Hdr = xan_parse_type_header(al_car(al_cdr(F))),
                    case (Hdr =:= nil orelse Hdr =:= []) of
                        true -> xan_mod_collect_top_typs(al_cdr(Forms), Acc);
                        false -> xan_mod_collect_top_typs(al_cdr(Forms), al_put(Acc, string:lowercase(al_str(al_car(Hdr))), true))
                    end;
                false -> xan_mod_collect_top_typs(al_cdr(Forms), Acc)
            end
    end.

%% Collect top-level def/defun/def- names so top-level value definitions are not hijacked by unqualified imports.
xan_mod_collect_top_defs(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso al_pairp(al_cdr(F)) andalso is_atom(al_car(F)) andalso ((al_car(F) =:= def) orelse (al_car(F) =:= defun) orelse (al_car(F) =:= 'def-'))) of
                true ->
                    Hdr = xan_parse_def_header(al_car(al_cdr(F))),
                    case (Hdr =:= nil orelse Hdr =:= []) of
                        true -> xan_mod_collect_top_defs(al_cdr(Forms), Acc);
                        false -> xan_mod_collect_top_defs(al_cdr(Forms), al_put(Acc, string:lowercase(al_str(al_car(Hdr))), true))
                    end;
                false -> xan_mod_collect_top_defs(al_cdr(Forms), Acc)
            end
    end.

%% Validate exports, imports, and acyclic module dependencies and flatten all modules into top-level forms.
xan_flatten_modules(Forms) ->
    case (not al_truthy(xan_mod_has_forms_p(Forms))) of
        true -> [true | Forms];
        false ->
            xan_let_ok((cv(xan_mod_collect_all(Forms, #{}, nil, nil, nil)))(), begin
    Mods = al_at(cv, 0),
    Morder = al_at(cv, 1),
    TopImps = al_at(cv, 2),
    TopForms = al_at(cv, 3),
    TopDefs = xan_mod_collect_top_defs(TopForms, #{}),
    TopTyps = xan_mod_collect_top_typs(TopForms, #{}),
    xan_let_ok((cycr(xan_mod_check_cycles(Morder, Mods, #{})))(), xan_let_ok((mr(xan_mod_flatten_mods(Morder, Mods, nil)))(tier(xan_mod_build_impenv(TopImps, nil, Mods, #{}, #{}, #{}, #{}, #{})), tfr(xan_mod_rw_form_list(TopForms, nil, TopDefs, TopTyps, tier, Mods, nil))), [true | xan_append_fast(mr, tfr)]))
end)
    end.

%% Built-in ->> (thread-last) macro expansion (hygienic, runs after module flattening)
%% Reject special forms, keywords, and booleans as step heads inside ->> pipelines.
xan_thread_bad_head_p(Hn) ->
    ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "__xan_float") orelse (Hn =:= "if") orelse (Hn =:= "cond") orelse (Hn =:= "case") orelse (Hn =:= "match") orelse (Hn =:= "recv-match") orelse (Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let") orelse (Hn =:= "mv-let") orelse (Hn =:= "bind") orelse (Hn =:= "lambda") orelse (Hn =:= "progn") orelse (Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local") orelse (Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data") orelse (Hn =:= "type") orelse (Hn =:= "module") orelse (Hn =:= "import") orelse (Hn =:= "export") orelse (Hn =:= "setq") orelse (Hn =:= "defvar") orelse (Hn =:= "while") orelse (Hn =:= "with-arena") orelse (Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "values") orelse (Hn =:= "future") orelse (Hn =:= "map") orelse (Hn =:= "->>") orelse (Hn =:= "quasiquote") orelse (Hn =:= "unquote") orelse (Hn =:= "unquote-splicing") orelse (Hn =:= "defmacro") orelse (Hn =:= "requires") orelse (Hn =:= "ensures") orelse (Hn =:= "decreases") orelse (Hn =:= "law") orelse (Hn =:= "bidi-law") orelse (Hn =:= "verify-theorem") orelse (Hn =:= "nil") orelse (Hn =:= "t")).

%% Fast-path scan checking whether any form in the AST mentions the ->> thread-last macro.
xan_has_thread_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (E =:= '->>') of
                true -> true;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xan_has_thread_loop([al_car(E) | [al_cdr(E) | Rem]]);
                    false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                        true -> xan_has_thread_loop([xan_vec_to_list(E) | Rem]);
                        false -> xan_has_thread_loop(Rem)
                    end
                end
            end
    end.

%% Collect all existing lowercase symbol names in the program so ->> generates collision-free __th_N binders.
xan_thread_used_loop(Stk, Used) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Used;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> xan_thread_used_loop(Rem, al_put(Used, string:lowercase(al_str(E)), true));
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xan_thread_used_loop([al_car(E) | [al_cdr(E) | Rem]], Used);
                    false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                        true -> xan_thread_used_loop([xan_vec_to_list(E) | Rem], Used);
                        false -> xan_thread_used_loop(Rem, Used)
                    end
                end
            end
    end.

%% Allocate the next fresh hygienic __th_N temporary symbol not present in the source AST.
xan_thread_fresh(N, Used) ->
    Nm = ("__th_" ++ al_str(N)),
    case maps:is_key(Nm, Used) of
        true -> xan_thread_fresh(al_wrap((N + 1)), Used);
        false -> {values, al_sym(Nm), al_wrap((N + 1)), al_put(Used, Nm, true)}
    end.

%% Thread a temporary variable into the final argument position of one ->> pipeline step.
xan_thread_apply_step(St, Tsym) ->
    case is_atom(St) of
        true -> case ((St =:= nil orelse St =:= []) orelse (St =:= true) orelse al_truthy(xan_thread_bad_head_p(string:lowercase(al_str(St))))) of
            true -> xan_err_cat("Invalid ->> step: ", format_sexp(St));
            false -> [true | [St, Tsym]]
        end;
        false -> case ((is_list(St) andalso St =/= []) andalso al_truthy(xan_proper_list_p(St))) of
            true -> Shd = al_car(St),
            case (is_atom(Shd) andalso (not (Shd =:= nil orelse Shd =:= [])) andalso (not (Shd =:= true)) andalso (not al_truthy(xan_thread_bad_head_p(string:lowercase(al_str(Shd)))))) of
                true -> [true | xan_append_fast(St, [Tsym])];
                false -> xan_err_cat("Invalid ->> step: ", format_sexp(St))
            end;
            false -> xan_err_cat("Invalid ->> step: ", format_sexp(St))
        end
    end.

%% Lower a multi-step ->> pipeline into a sequential let* binding chain.
xan_thread_build_letstar(Steps, PrevSym, N, Used, Acc) ->
    Ar = xan_thread_apply_step(al_car(Steps), PrevSym),
    case al_null(al_car(Ar)) of
        true -> {values, nil, al_cdr(Ar), N, Used};
        false -> case al_null(al_cdr(Steps)) of
            true -> {values, true, ['let*', lists:reverse(Acc), al_cdr(Ar)], N, Used};
            false -> {values, Nsym, N1, U1} = xan_thread_fresh(N, Used),
            xan_thread_build_letstar(al_cdr(Steps), Nsym, N1, U1, [[Nsym, al_cdr(Ar)] | Acc])
        end
    end.

%% Extend the lexical binder map across a list of match sub-patterns during ->> expansion.
xan_thread_pat_bind_list(Ps, Bnd) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Bnd;
        false -> xan_thread_pat_bind_list(al_cdr(Ps), xan_thread_pat_bind(al_car(Ps), Bnd))
    end.

%% Record variables bound by a match pattern so shadowed ->> calls are rejected as hygiene errors.
xan_thread_pat_bind(Pat, Bnd) ->
    case is_atom(Pat) of
        true -> case ((Pat =:= nil orelse Pat =:= []) orelse (Pat =:= true) orelse (Pat =:= '_')) of
            true -> Bnd;
            false -> al_put(Bnd, Pat, true)
        end;
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat))) of
            true -> Hd = al_car(Pat),
            case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float')) of
                true -> Bnd;
                false -> xan_thread_pat_bind_list(al_cdr(Pat), Bnd)
            end;
            false -> Bnd
        end
    end.

%% Hygienically expand ->> pipelines across a list of expressions.
xan_thread_expand_list(Xs, N, Used, Bnd, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, true, lists:reverse(Acc), N, Used};
        false ->
            {values, Ok, V, N1, U1} = xan_thread_expand_expr(al_car(Xs), N, Used, Bnd),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, V, N1, U1};
                false -> xan_thread_expand_list(al_cdr(Xs), N1, U1, Bnd, [V | Acc])
            end
    end.

%% Expand ->> in let/let*/par-let binding RHSes while tracking shadowed local binders.
xan_thread_expand_bnds(Bnds, N, Used, EvalBnd, BodyBnd, SeqP, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> {values, true, lists:reverse(Acc), N, Used, BodyBnd};
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_truthy(xan_proper_list_p(B)) andalso (xan_proper_list_len(B) =:= 2) andalso is_atom(al_car(B))) of
                true ->
                    {values, Ok, Rv, N1, U1} = xan_thread_expand_expr(al_car(al_cdr(B)), N, Used, EvalBnd),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Rv, N1, U1, BodyBnd};
                        false ->
                            Nbnd = al_put(BodyBnd, al_car(B), true),
                            Neval = case al_truthy(SeqP) of
                                true -> Nbnd;
                                false -> EvalBnd
                            end,
                            xan_thread_expand_bnds(al_cdr(Bnds), N1, U1, Neval, Nbnd, SeqP, [[al_car(B), Rv] | Acc])
                    end;
                false -> xan_thread_expand_bnds(al_cdr(Bnds), N, Used, EvalBnd, BodyBnd, SeqP, [B | Acc])
            end
    end.

%% Expand ->> pipelines inside cond clause tests and bodies.
xan_thread_expand_cond(Cls, N, Used, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, true, lists:reverse(Acc), N, Used};
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl))) of
                true ->
                    {values, Ok, Cl2, N1, U1} = xan_thread_expand_list(Cl, N, Used, Bnd, nil),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Cl2, N1, U1};
                        false -> xan_thread_expand_cond(al_cdr(Cls), N1, U1, Bnd, [Cl2 | Acc])
                    end;
                false -> xan_thread_expand_cond(al_cdr(Cls), N, Used, Bnd, [Cl | Acc])
            end
    end.

%% Expand ->> pipelines inside case branch bodies while keeping literal keys intact.
xan_thread_expand_case(Cls, N, Used, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, true, lists:reverse(Acc), N, Used};
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl))) of
                true ->
                    {values, Ok, B2, N1, U1} = xan_thread_expand_list(al_cdr(Cl), N, Used, Bnd, nil),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, B2, N1, U1};
                        false -> xan_thread_expand_case(al_cdr(Cls), N1, U1, Bnd, [[al_car(Cl) | B2] | Acc])
                    end;
                false -> xan_thread_expand_case(al_cdr(Cls), N, Used, Bnd, [Cl | Acc])
            end
    end.

%% Expand ->> pipelines inside match :when guards and bodies with pattern variables shadowed.
xan_thread_expand_match(Cls, N, Used, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> {values, true, lists:reverse(Acc), N, Used};
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl)) andalso al_pairp(al_cdr(Cl))) of
                true ->
                    Pat = al_car(Cl),
                    Rest = al_cdr(Cl),
                    Abnd = xan_thread_pat_bind(Pat, Bnd),
                    case (al_truthy(xan_when_kw_p(al_car(Rest))) andalso al_pairp(al_cdr(Rest)) andalso al_pairp(al_cdr(al_cdr(Rest)))) of
                        true ->
                            {values, Ok, G2, N1, U1} = xan_thread_expand_expr(al_car(al_cdr(Rest)), N, Used, Abnd),
                            case (Ok =:= nil orelse Ok =:= []) of
                                true -> {values, nil, G2, N1, U1};
                                false ->
                                    {values, Ok2, B2, N2, U2} = xan_thread_expand_list(al_cdr(al_cdr(Rest)), N1, U1, Abnd, nil),
                                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                                        true -> {values, nil, B2, N2, U2};
                                        false -> xan_thread_expand_match(al_cdr(Cls), N2, U2, Bnd, [[Pat | [al_car(Rest) | [G2 | B2]]] | Acc])
                                    end
                            end;
                        false ->
                            {values, Ok_1, B2_1, N1_1, U1_1} = xan_thread_expand_list(Rest, N, Used, Abnd, nil),
                            case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                                true -> {values, nil, B2_1, N1_1, U1_1};
                                false -> xan_thread_expand_match(al_cdr(Cls), N1_1, U1_1, Bnd, [[Pat | B2_1] | Acc])
                            end
                    end;
                false -> xan_thread_expand_match(al_cdr(Cls), N, Used, Bnd, [Cl | Acc])
            end
    end.

%% Hygienically expand ->> pipelines within an expression, enforcing syntax and shadowing rules.
xan_thread_expand_expr(Expr, N, Used, Bnd) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> {values, true, Expr, N, Used};
        false -> case (not al_truthy(xan_proper_list_p(Expr))) of
            true -> case (is_atom(al_car(Expr)) andalso (al_car(Expr) =:= '->>')) of
                true -> {values, nil, "Malformed ->>: improper argument list", N, Used};
                false -> {values, true, Expr, N, Used}
            end;
            false -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case (not is_atom(Hd)) of
                true -> xan_thread_expand_list(Expr, N, Used, Bnd, nil);
                false -> case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float')) of
                    true -> {values, true, Expr, N, Used};
                    false -> case (Hd =:= '->>') of
                        true -> case maps:is_key('->>', Bnd) of
                            true -> {values, nil, "Hygiene violation: cannot call local variable '->>' in call-head position", N, Used};
                            false -> case (Args =:= nil orelse Args =:= []) of
                                true -> {values, nil, "Syntax error: ->> requires at least 1 argument", N, Used};
                                false -> case al_null(al_cdr(Args)) of
                                    true -> xan_thread_expand_expr(al_car(Args), N, Used, Bnd);
                                    false -> {values, Tsym, N1, U1} = xan_thread_fresh(N, Used),
                                    {values, Ok, Built, N2, U2} = xan_thread_build_letstar(al_cdr(Args), Tsym, N1, U1, [[Tsym, al_car(Args)]]),
                                    case (Ok =:= nil orelse Ok =:= []) of
                                        true -> {values, nil, Built, N2, U2};
                                        false -> xan_thread_expand_expr(Built, N2, U2, Bnd)
                                    end
                                end
                            end
                        end;
                        false -> case (((Hd =:= 'let') orelse (Hd =:= 'let*') orelse (Hd =:= 'par-let')) andalso (is_list(Args) andalso Args =/= []) andalso al_truthy(xan_proper_list_p(al_car(Args)))) of
                            true -> {values, Ok_1, B2, N1_1, U1_1, Nbnd} = xan_thread_expand_bnds(al_car(Args), N, Used, Bnd, Bnd, (Hd =:= 'let*'), nil),
                            case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                                true -> {values, nil, B2, N1_1, U1_1};
                                false ->
                                    {values, Ok2, Bd2, N2_1, U2_1} = xan_thread_expand_list(al_cdr(Args), N1_1, U1_1, Nbnd, nil),
                                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                                        true -> {values, nil, Bd2, N2_1, U2_1};
                                        false -> {values, true, [Hd | [B2 | Bd2]], N2_1, U2_1}
                                    end
                            end;
                            false -> case (((Hd =:= 'mv-let') orelse (Hd =:= bind)) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                true -> {values, Ok_2, P2, N1_2, U1_2} = xan_thread_expand_expr(al_car(al_cdr(Args)), N, Used, Bnd),
                                case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                                    true -> {values, nil, P2, N1_2, U1_2};
                                    false ->
                                        Nbnd_1 = case (al_truthy(xan_proper_list_p(al_car(Args))) andalso al_truthy(xan_all_symbols_p(al_car(Args)))) of
                                            true -> xan_mod_bind_syms(al_car(Args), Bnd);
                                            false -> Bnd
                                        end,
                                        {values, Ok2_1, Bd2_1, N2_2, U2_2} = xan_thread_expand_list(al_cdr(al_cdr(Args)), N1_2, U1_2, Nbnd_1, nil),
                                        case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                            true -> {values, nil, Bd2_1, N2_2, U2_2};
                                            false -> {values, true, [Hd | [al_car(Args) | [P2 | Bd2_1]]], N2_2, U2_2}
                                        end
                                end;
                                false -> case ((Hd =:= lambda) andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> Nbnd_2 = case (al_truthy(xan_proper_list_p(al_car(Args))) andalso al_truthy(xan_all_symbols_p(al_car(Args)))) of
                                        true -> xan_mod_bind_syms(al_car(Args), Bnd);
                                        false -> Bnd
                                    end,
                                    {values, Ok_3, Bd2_2, N1_3, U1_3} = xan_thread_expand_list(al_cdr(Args), N, Used, Nbnd_2, nil),
                                    case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                                        true -> {values, nil, Bd2_2, N1_3, U1_3};
                                        false -> {values, true, [Hd | [al_car(Args) | Bd2_2]], N1_3, U1_3}
                                    end;
                                    false -> case (Hd =:= 'cond') of
                                        true -> {values, Ok_4, C2, N1_4, U1_4} = xan_thread_expand_cond(Args, N, Used, Bnd, nil),
                                        case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                                            true -> {values, nil, C2, N1_4, U1_4};
                                            false -> {values, true, [Hd | C2], N1_4, U1_4}
                                        end;
                                        false -> case ((Hd =:= 'case') andalso (is_list(Args) andalso Args =/= [])) of
                                            true -> {values, Ok_5, K2, N1_5, U1_5} = xan_thread_expand_expr(al_car(Args), N, Used, Bnd),
                                            case (Ok_5 =:= nil orelse Ok_5 =:= []) of
                                                true -> {values, nil, K2, N1_5, U1_5};
                                                false ->
                                                    {values, Ok2_2, C2_1, N2_3, U2_3} = xan_thread_expand_case(al_cdr(Args), N1_5, U1_5, Bnd, nil),
                                                    case (Ok2_2 =:= nil orelse Ok2_2 =:= []) of
                                                        true -> {values, nil, C2_1, N2_3, U2_3};
                                                        false -> {values, true, [Hd | [K2 | C2_1]], N2_3, U2_3}
                                                    end
                                            end;
                                            false -> case ((Hd =:= match) andalso (is_list(Args) andalso Args =/= [])) of
                                                true -> {values, Ok_6, S2, N1_6, U1_6} = xan_thread_expand_expr(al_car(Args), N, Used, Bnd),
                                                case (Ok_6 =:= nil orelse Ok_6 =:= []) of
                                                    true -> {values, nil, S2, N1_6, U1_6};
                                                    false ->
                                                        {values, Ok2_3, C2_2, N2_4, U2_4} = xan_thread_expand_match(al_cdr(Args), N1_6, U1_6, Bnd, nil),
                                                        case (Ok2_3 =:= nil orelse Ok2_3 =:= []) of
                                                            true -> {values, nil, C2_2, N2_4, U2_4};
                                                            false -> {values, true, [Hd | [S2 | C2_2]], N2_4, U2_4}
                                                        end
                                                end;
                                                false -> {values, Ok_7, A2, N1_7, U1_7} = xan_thread_expand_list(Args, N, Used, Bnd, nil),
                                                case (Ok_7 =:= nil orelse Ok_7 =:= []) of
                                                    true -> {values, nil, A2, N1_7, U1_7};
                                                    false -> {values, true, [Hd | A2], N1_7, U1_7}
                                                end
                                            end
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

%% Expand ->> pipelines inside inline parameter refinement predicates while binding parameter names.
xan_thread_expand_params(Ps, N, Used, Bnd, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> {values, true, lists:reverse(Acc), N, Used, Bnd};
        false ->
            P = al_car(Ps),
            case is_atom(P) of
                true -> xan_thread_expand_params(al_cdr(Ps), N, Used, al_put(Bnd, P, true), [P | Acc]);
                false -> case ((is_list(P) andalso P =/= []) andalso al_truthy(xan_proper_list_p(P)) andalso (xan_proper_list_len(P) =:= 2) andalso is_atom(al_car(P))) of
                    true -> xan_thread_expand_params(al_cdr(Ps), N, Used, al_put(Bnd, al_car(P), true), [P | Acc]);
                    false -> case ((is_list(P) andalso P =/= []) andalso al_truthy(xan_proper_list_p(P)) andalso (xan_proper_list_len(P) =:= 3) andalso is_atom(al_car(P))) of
                        true -> Nbnd = al_put(Bnd, al_car(P), true),
                        {values, Ok, Pr2, N1, U1} = xan_thread_expand_expr(al_nth(2, P), N, Used, Nbnd),
                        case (Ok =:= nil orelse Ok =:= []) of
                            true -> {values, nil, Pr2, N1, U1, Nbnd};
                            false -> xan_thread_expand_params(al_cdr(Ps), N1, U1, Nbnd, [[al_car(P), al_car(al_cdr(P)), Pr2] | Acc])
                        end;
                        false -> xan_thread_expand_params(al_cdr(Ps), N, Used, Bnd, [P | Acc])
                    end
                end
            end
    end.

%% Expand ->> pipelines in return refinements, contract clauses, and function body expressions.
xan_thread_expand_rest(Rest, N, Used, Bnd) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso al_truthy(xan_arrow_sym_p(al_car(Rest))) andalso al_pairp(al_cdr(Rest)) andalso al_pairp(al_cdr(al_cdr(Rest)))) of
        true -> Rt = al_car(al_cdr(Rest)),
        After = al_cdr(al_cdr(Rest)),
        {values, Ok, Rt2, N1, U1} = case ((is_list(Rt) andalso Rt =/= []) andalso al_truthy(xan_proper_list_p(Rt)) andalso (xan_proper_list_len(Rt) =:= 2) andalso al_pairp(al_car(al_cdr(Rt)))) of
            true ->
                {values, Okp, Pr2, Np, Up} = xan_thread_expand_expr(al_car(al_cdr(Rt)), N, Used, al_put(Bnd, result, true)),
                case (Okp =:= nil orelse Okp =:= []) of
                    true -> {values, nil, Pr2, Np, Up};
                    false -> {values, true, [al_car(Rt), Pr2], Np, Up}
                end;
            false -> {values, true, Rt, N, Used}
        end,
        case (Ok =:= nil orelse Ok =:= []) of
            true -> {values, nil, Rt2, N1, U1};
            false -> case ((is_list(After) andalso After =/= []) andalso al_truthy(xan_cap_form_p(al_car(After))) andalso al_pairp(al_cdr(After))) of
                true -> {values, Ok2, B2, N2, U2} = xan_thread_expand_list(al_cdr(After), N1, U1, Bnd, nil),
                case (Ok2 =:= nil orelse Ok2 =:= []) of
                    true -> {values, nil, B2, N2, U2};
                    false -> {values, true, [al_car(Rest) | [Rt2 | [al_car(After) | B2]]], N2, U2}
                end;
                false -> {values, Ok2_1, B2_1, N2_1, U2_1} = xan_thread_expand_list(After, N1, U1, Bnd, nil),
                case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                    true -> {values, nil, B2_1, N2_1, U2_1};
                    false -> {values, true, [al_car(Rest) | [Rt2 | B2_1]], N2_1, U2_1}
                end
            end
        end;
        false -> case ((is_list(Rest) andalso Rest =/= []) andalso al_truthy(xan_cap_form_p(al_car(Rest))) andalso al_pairp(al_cdr(Rest))) of
            true -> {values, Ok_1, B2_2, N1_1, U1_1} = xan_thread_expand_list(al_cdr(Rest), N, Used, Bnd, nil),
            case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                true -> {values, nil, B2_2, N1_1, U1_1};
                false -> {values, true, [al_car(Rest) | B2_2], N1_1, U1_1}
            end;
            false -> xan_thread_expand_list(Rest, N, Used, Bnd, nil)
        end
    end.

%% Expand ->> pipelines across all top-level definitions, laws, and expressions.
xan_thread_expand_top_loop(Forms, N, Used, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso is_atom(al_car(F))) of
                true -> Hd = al_car(F),
                case ((Hd =:= struct) orelse (Hd =:= defstruct) orelse (Hd =:= data) orelse (Hd =:= type) orelse (Hd =:= export)) of
                    true -> xan_thread_expand_top_loop(al_cdr(Forms), N, Used, [F | Acc]);
                    false -> case (((Hd =:= def) orelse (Hd =:= defun) orelse (Hd =:= 'def-')) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_truthy(xan_proper_list_p(al_nth(2, F)))) of
                        true -> {values, Ok, Ps2, N1, U1, Bnd} = xan_thread_expand_params(al_nth(2, F), N, Used, #{}, nil),
                        case (Ok =:= nil orelse Ok =:= []) of
                            true -> [nil | Ps2];
                            false ->
                                {values, Ok2, R2, N2, U2} = xan_thread_expand_rest(al_cdr(al_cdr(al_cdr(F))), N1, U1, Bnd),
                                case (Ok2 =:= nil orelse Ok2 =:= []) of
                                    true -> [nil | R2];
                                    false -> xan_thread_expand_top_loop(al_cdr(Forms), N2, U2, [[Hd | [al_car(al_cdr(F)) | [Ps2 | R2]]] | Acc])
                                end
                        end;
                        false -> case (((Hd =:= law) orelse (Hd =:= 'bidi-law') orelse (Hd =:= 'verify-theorem')) andalso (xan_proper_list_len(F) >= 5) andalso is_atom(al_car(al_cdr(F))) andalso al_truthy(xan_proper_list_p(al_nth(2, F)))) of
                            true -> Lbnd = case al_truthy(xan_all_symbols_p(al_nth(2, F))) of
                                true -> xan_mod_bind_syms(al_nth(2, F), #{});
                                false -> #{}
                            end,
                            {values, Ok1, L2, N1_1, U1_1} = xan_thread_expand_expr(al_nth(3, F), N, Used, Lbnd),
                            case (Ok1 =:= nil orelse Ok1 =:= []) of
                                true -> [nil | L2];
                                false ->
                                    {values, Ok2_1, R2_1, N2_1, U2_1} = xan_thread_expand_expr(al_nth(4, F), N1_1, U1_1, Lbnd),
                                    case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                        true -> [nil | R2_1];
                                        false -> xan_thread_expand_top_loop(al_cdr(Forms), N2_1, U2_1, [[Hd | [al_car(al_cdr(F)) | [al_nth(2, F) | [L2 | [R2_1 | al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(F)))))]]]]] | Acc])
                                    end
                            end;
                            false -> {values, Ok_1, F2, N1_2, U1_2} = xan_thread_expand_expr(F, N, Used, #{}),
                            case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                                true -> [nil | F2];
                                false -> xan_thread_expand_top_loop(al_cdr(Forms), N1_2, U1_2, [F2 | Acc])
                            end
                        end
                    end
                end;
                false -> case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (al_car(F) =:= '->>')) of
                    true -> [nil | "Malformed ->>: improper argument list"];
                    false -> xan_thread_expand_top_loop(al_cdr(Forms), N, Used, [F | Acc])
                end
            end
    end.

%% Hygienically desugar all ->> thread-last forms across a flattened program.
xan_expand_thread_forms(Forms) ->
    case (not al_truthy(xan_has_thread_loop([Forms]))) of
        true -> [true | Forms];
        false ->
            Used = xan_thread_used_loop([Forms], #{}),
            xan_thread_expand_top_loop(Forms, 1, Used, nil)
    end.

%% Reject invalid uniqueness prefixes like !i64 (only vec/map/typed-vecs allowed)
xan_valid_bang_type_p(Sym) ->
    S = string:lowercase(al_str(Sym)),
    case ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33)) of
        true -> case (al_len(S) > 1) of true -> xan_bang_base_p(al_sub(S, 1, al_len(S))); false -> nil end;
        false -> true
    end.

%% Validate that every type argument in a parameterized type list is a well-formed type expression.
xan_type_expr_list_p(Xs, Tmap, Tparams, Intarg, AllowNom) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case al_truthy(xan_type_expr_p_in(al_car(Xs), Tmap, Tparams, Intarg, AllowNom)) of true -> xan_type_expr_list_p(al_cdr(Xs), Tmap, Tparams, Intarg, AllowNom); false -> nil end;
            false -> nil
        end
    end.

%% Check syntactic well-formedness and arity of a type expression, enforcing top-level-only '!' placement.
xan_type_expr_p_in(Expr, Tmap, Tparams, Intarg, AllowNom) ->
    case is_atom(Expr) of
        true -> case ((Expr =:= nil orelse Expr =:= []) orelse (Expr =:= true)) of
            true -> nil;
            false -> case al_truthy(xan_sym_bang_p(Expr)) of
                true -> case (Intarg =:= nil orelse Intarg =:= []) of true -> xan_valid_bang_type_p(Expr); false -> nil end;
                false -> case ((not (Tparams =:= nil orelse Tparams =:= [])) andalso maps:is_key(Expr, Tparams)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xan_known_prim_type_p(Expr) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> ((not (Tmap =:= nil orelse Tmap =:= [])) andalso maps:is_key(Expr, Tmap) andalso (maps:get(Expr, Tmap, nil) =:= 0)) end end
            end
        end;
        false -> case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xan_proper_list_p(Expr)) andalso is_atom(al_car(Expr)) andalso (not al_null(al_car(Expr))) andalso (not (al_car(Expr) =:= true))) of
            true -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            S = string:lowercase(al_str(Hd)),
            N = xan_proper_list_len(Args),
            case (al_truthy(AllowNom) andalso (Hd =:= '__xan_nom')) of
                true -> ((N =:= 1) andalso is_atom(al_car(Args)) andalso (not al_null(al_car(Args))) andalso (not (al_car(Args) =:= true)) andalso (not (Tmap =:= nil orelse Tmap =:= [])) andalso maps:is_key(al_car(Args), Tmap) andalso (maps:get(al_car(Args), Tmap, nil) =:= 0));
                false -> case al_truthy(xan_sym_bang_p(Hd)) of
                    true -> case (not (Intarg =:= nil orelse Intarg =:= [])) of
                        true -> nil;
                        false -> case (S =:= "!vec") of
                            true -> case (N =:= 1) of true -> xan_type_expr_p_in(al_car(Args), Tmap, Tparams, true, AllowNom); false -> nil end;
                            false -> case (S =:= "!map") of
                                true -> case (N =:= 2) of true -> xan_type_expr_list_p(Args, Tmap, Tparams, true, AllowNom); false -> nil end;
                                false -> nil
                            end
                        end
                    end;
                    false -> case ((S =:= "list") orelse (S =:= "vec") orelse (S =:= "pvec")) of
                        true -> case (N =:= 1) of true -> xan_type_expr_p_in(al_car(Args), Tmap, Tparams, true, AllowNom); false -> nil end;
                        false -> case ((S =:= "map") orelse (S =:= "pair")) of
                            true -> case (N =:= 2) of true -> xan_type_expr_list_p(Args, Tmap, Tparams, true, AllowNom); false -> nil end;
                            false -> case (S =:= "values") of
                                true -> case (N >= 1) of true -> xan_type_expr_list_p(Args, Tmap, Tparams, true, AllowNom); false -> nil end;
                                false -> case (S =:= "struct") of
                                    true -> ((N =:= 1) andalso is_atom(al_car(Args)) andalso (not al_null(al_car(Args))) andalso (not (al_car(Args) =:= true)) andalso (not al_truthy(xan_sym_bang_p(al_car(Args)))) andalso (not (Tmap =:= nil orelse Tmap =:= [])) andalso maps:is_key(al_car(Args), Tmap) andalso (maps:get(al_car(Args), Tmap, nil) =:= 0));
                                    false -> case (S =:= "fn") of
                                        true -> case (N =:= 2) of true -> case al_truthy(xan_proper_list_p(al_car(Args))) of true -> case al_truthy(xan_type_expr_list_p(al_car(Args), Tmap, Tparams, true, AllowNom)) of true -> xan_type_expr_p_in(al_car(al_cdr(Args)), Tmap, Tparams, true, AllowNom); false -> nil end; false -> nil end; false -> nil end;
                                        false -> case ((not (Tmap =:= nil orelse Tmap =:= [])) andalso maps:is_key(Hd, Tmap) andalso (maps:get(Hd, Tmap, nil) > 0)) of
                                            true -> case (N =:= maps:get(Hd, Tmap, nil)) of true -> xan_type_expr_list_p(Args, Tmap, Tparams, true, AllowNom); false -> nil end;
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
    end.

%% Check whether a raw top-level syntactic type expression is well-formed (forbidding internal __xan_nom wrappers).
xan_type_expr_p(Expr, Tmap, Tparams) ->
    xan_type_expr_p_in(Expr, Tmap, Tparams, nil, nil).

%% Check whether an alias-expanded type expression is well-formed, permitting internal __xan_nom nominal wrappers.
xan_type_expr_expanded_p(Expr, Tmap, Tparams) ->
    xan_type_expr_p_in(Expr, Tmap, Tparams, nil, true).

%% Canonicalize type expression into internal kind representation:
%% 'int | 'float | 'bool | 'str | 'sym | 'slice | 'pid | 'i64vec | 'i32vec | 'u8vec | 'f32vec | 'f64vec
%% | 'vec | (cons 'vec ek) | 'pvec | (cons 'pvec ek) | 'map | (cons 'map (cons kk vk))
%% | 'pair | (cons 'pair (cons ak bk)) | 'fn | (cons 'fn (cons aks rk))
%% | 'list | (cons 'list elem-k) | (cons 'struct (cons sname args))
%% | (cons 'data (cons dname args)) | (cons 'tparam sym) | 'any
%% Canonicalize a list of type argument expressions into internal semantic kinds with intarg context.
xan_type_kind_list_in(Xs, Smap, Dmap, TpBind, Intarg, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            K = xan_type_kind_in(al_car(Xs), Smap, Dmap, TpBind, Intarg),
            case (K =:= nil orelse K =:= []) of
                true -> [nil];
                false -> xan_type_kind_list_in(al_cdr(Xs), Smap, Dmap, TpBind, Intarg, [K | Acc])
            end
    end.

%% Canonicalize a validated type expression into internal kind representation while enforcing top-level-only '!'.
xan_type_kind_in(Expr, Smap, Dmap, TpBind, Intarg) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> nil;
        false -> case is_atom(Expr) of
            true -> case ((not (TpBind =:= nil orelse TpBind =:= [])) andalso maps:is_key(Expr, TpBind)) of
                true -> maps:get(Expr, TpBind, nil);
                false -> case al_truthy(xan_sym_bang_p(Expr)) of
                    true -> case (al_truthy(Intarg) orelse (not al_truthy(xan_valid_bang_type_p(Expr)))) of
                        true -> nil;
                        false ->
                            S = xan_unbang_type_str(Expr),
                            case (S =:= "i64-vec") of
                                true -> i64vec;
                                false -> case (S =:= "i32-vec") of
                                    true -> i32vec;
                                    false -> case (S =:= "u8-vec") of
                                        true -> u8vec;
                                        false -> case (S =:= "f32-vec") of
                                            true -> f32vec;
                                            false -> case (S =:= "f64-vec") of
                                                true -> f64vec;
                                                false -> case (S =:= "vec") of
                                                    true -> vec;
                                                    false -> case (S =:= "map") of
                                                        true -> map;
                                                        false -> nil
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end;
                    false -> S_1 = string:lowercase(al_str(Expr)),
                    case ((S_1 =:= "i64") orelse (S_1 =:= "int") orelse (S_1 =:= "fixnum")) of
                        true -> int;
                        false -> case ((S_1 =:= "f64") orelse (S_1 =:= "float")) of
                            true -> float;
                            false -> case ((S_1 =:= "bool") orelse (S_1 =:= "boolean")) of
                                true -> bool;
                                false -> case ((S_1 =:= "str") orelse (S_1 =:= "string")) of
                                    true -> str;
                                    false -> case ((S_1 =:= "sym") orelse (S_1 =:= "symbol")) of
                                        true -> sym;
                                        false -> case (S_1 =:= "slice") of
                                            true -> slice;
                                            false -> case (S_1 =:= "pid") of
                                                true -> pid;
                                                false -> case (S_1 =:= "i64-vec") of
                                                    true -> i64vec;
                                                    false -> case (S_1 =:= "i32-vec") of
                                                        true -> i32vec;
                                                        false -> case (S_1 =:= "u8-vec") of
                                                            true -> u8vec;
                                                            false -> case (S_1 =:= "f32-vec") of
                                                                true -> f32vec;
                                                                false -> case (S_1 =:= "f64-vec") of
                                                                    true -> f64vec;
                                                                    false -> case ((S_1 =:= "vec") orelse (S_1 =:= "vector")) of
                                                                        true -> vec;
                                                                        false -> case (S_1 =:= "pvec") of
                                                                            true -> pvec;
                                                                            false -> case (S_1 =:= "map") of
                                                                                true -> map;
                                                                                false -> case (S_1 =:= "list") of
                                                                                    true -> list;
                                                                                    false -> case (S_1 =:= "pair") of
                                                                                        true -> pair;
                                                                                        false -> case ((S_1 =:= "fn") orelse (S_1 =:= "function")) of
                                                                                            true -> fn;
                                                                                            false -> case ((S_1 =:= "any") orelse (S_1 =:= "val")) of
                                                                                                true -> any;
                                                                                                false -> case ((not (Smap =:= nil orelse Smap =:= [])) andalso maps:is_key(Expr, Smap) andalso (xan_proper_list_len(al_at(maps:get(Expr, Smap, nil), 0)) =:= 0)) of
                                                                                                    true -> [struct | [Expr]];
                                                                                                    false -> case ((not (Dmap =:= nil orelse Dmap =:= [])) andalso maps:is_key(Expr, Dmap) andalso (xan_proper_list_len(al_at(maps:get(Expr, Dmap, nil), 0)) =:= 0)) of
                                                                                                        true -> [data | [Expr]];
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
            end;
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xan_proper_list_p(Expr)) andalso is_atom(al_car(Expr))) of
                true -> Hd = al_car(Expr),
                Args = al_cdr(Expr),
                S_2 = string:lowercase(al_str(Hd)),
                N = xan_proper_list_len(Args),
                case ((Hd =:= '__xan_nom') andalso (N =:= 1) andalso is_atom(al_car(Args))) of
                    true -> Nm = al_car(Args),
                    case ((not (Smap =:= nil orelse Smap =:= [])) andalso maps:is_key(Nm, Smap) andalso (xan_proper_list_len(al_at(maps:get(Nm, Smap, nil), 0)) =:= 0)) of
                        true -> [struct | [Nm]];
                        false -> case ((not (Dmap =:= nil orelse Dmap =:= [])) andalso maps:is_key(Nm, Dmap) andalso (xan_proper_list_len(al_at(maps:get(Nm, Dmap, nil), 0)) =:= 0)) of
                            true -> [data | [Nm]];
                            false -> nil
                        end
                    end;
                    false -> case al_truthy(xan_sym_bang_p(Hd)) of
                        true -> case (not (Intarg =:= nil orelse Intarg =:= [])) of
                            true -> nil;
                            false -> case ((S_2 =:= "!vec") andalso (N =:= 1)) of
                                true -> Ek = xan_type_kind_in(al_car(Args), Smap, Dmap, TpBind, true),
                                case (Ek =:= nil orelse Ek =:= []) of
                                    true -> nil;
                                    false -> [vec | Ek]
                                end;
                                false -> case ((S_2 =:= "!map") andalso (N =:= 2)) of
                                    true -> Kk = xan_type_kind_in(al_nth(0, Args), Smap, Dmap, TpBind, true),
                                    Vk = xan_type_kind_in(al_nth(1, Args), Smap, Dmap, TpBind, true),
                                    case ((Kk =:= nil orelse Kk =:= []) orelse (Vk =:= nil orelse Vk =:= [])) of
                                        true -> nil;
                                        false -> [map | [Kk | Vk]]
                                    end;
                                    false -> nil
                                end
                            end
                        end;
                        false -> case ((S_2 =:= "list") andalso (N =:= 1)) of
                            true -> Ek_1 = xan_type_kind_in(al_car(Args), Smap, Dmap, TpBind, true),
                            case (Ek_1 =:= nil orelse Ek_1 =:= []) of
                                true -> nil;
                                false -> [list | Ek_1]
                            end;
                            false -> case ((S_2 =:= "vec") andalso (N =:= 1)) of
                                true -> Ek_2 = xan_type_kind_in(al_car(Args), Smap, Dmap, TpBind, true),
                                case (Ek_2 =:= nil orelse Ek_2 =:= []) of
                                    true -> nil;
                                    false -> [vec | Ek_2]
                                end;
                                false -> case ((S_2 =:= "pvec") andalso (N =:= 1)) of
                                    true -> Ek_3 = xan_type_kind_in(al_car(Args), Smap, Dmap, TpBind, true),
                                    case (Ek_3 =:= nil orelse Ek_3 =:= []) of
                                        true -> nil;
                                        false -> [pvec | Ek_3]
                                    end;
                                    false -> case ((S_2 =:= "map") andalso (N =:= 2)) of
                                        true -> Kk_1 = xan_type_kind_in(al_nth(0, Args), Smap, Dmap, TpBind, true),
                                        Vk_1 = xan_type_kind_in(al_nth(1, Args), Smap, Dmap, TpBind, true),
                                        case ((Kk_1 =:= nil orelse Kk_1 =:= []) orelse (Vk_1 =:= nil orelse Vk_1 =:= [])) of
                                            true -> nil;
                                            false -> [map | [Kk_1 | Vk_1]]
                                        end;
                                        false -> case ((S_2 =:= "pair") andalso (N =:= 2)) of
                                            true -> Ak = xan_type_kind_in(al_nth(0, Args), Smap, Dmap, TpBind, true),
                                            Bk = xan_type_kind_in(al_nth(1, Args), Smap, Dmap, TpBind, true),
                                            case ((Ak =:= nil orelse Ak =:= []) orelse (Bk =:= nil orelse Bk =:= [])) of
                                                true -> nil;
                                                false -> [pair | [Ak | Bk]]
                                            end;
                                            false -> case ((S_2 =:= "fn") andalso (N =:= 2) andalso al_truthy(xan_proper_list_p(al_car(Args)))) of
                                                true -> Akr = xan_type_kind_list_in(al_car(Args), Smap, Dmap, TpBind, true, nil),
                                                Rk = xan_type_kind_in(al_car(al_cdr(Args)), Smap, Dmap, TpBind, true),
                                                case (al_null(al_car(Akr)) orelse (Rk =:= nil orelse Rk =:= [])) of
                                                    true -> nil;
                                                    false -> [fn | [al_cdr(Akr) | Rk]]
                                                end;
                                                false -> case ((S_2 =:= "struct") andalso (N =:= 1) andalso is_atom(al_car(Args)) andalso (not (Smap =:= nil orelse Smap =:= [])) andalso maps:is_key(al_car(Args), Smap) andalso (xan_proper_list_len(al_at(maps:get(al_car(Args), Smap, nil), 0)) =:= 0)) of
                                                    true -> [struct | [al_car(Args)]];
                                                    false -> case ((not (Smap =:= nil orelse Smap =:= [])) andalso maps:is_key(Hd, Smap) andalso (N > 0) andalso (N =:= xan_proper_list_len(al_at(maps:get(Hd, Smap, nil), 0)))) of
                                                        true -> Kr = xan_type_kind_list_in(Args, Smap, Dmap, TpBind, true, nil),
                                                        case al_null(al_car(Kr)) of
                                                            true -> nil;
                                                            false -> [struct | [Hd | al_cdr(Kr)]]
                                                        end;
                                                        false -> case ((not (Dmap =:= nil orelse Dmap =:= [])) andalso maps:is_key(Hd, Dmap) andalso (N > 0) andalso (N =:= xan_proper_list_len(al_at(maps:get(Hd, Dmap, nil), 0)))) of
                                                            true -> Kr_1 = xan_type_kind_list_in(Args, Smap, Dmap, TpBind, true, nil),
                                                            case al_null(al_car(Kr_1)) of
                                                                true -> nil;
                                                                false -> [data | [Hd | al_cdr(Kr_1)]]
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
                end;
                false -> nil
            end
        end
    end.

%% Canonicalize a validated top-level syntactic type expression into the verifier's internal kind representation.
xan_type_kind(Expr, Smap, Dmap, TpBind) ->
    xan_type_kind_in(Expr, Smap, Dmap, TpBind, nil).

%% Return true if a semantic kind represents any tagged vector type ('vec or (vec . elem)), excluding pvec.
xan_vec_kind_p(K) ->
    ((K =:= vec) orelse ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= vec))).

%% Return true if a semantic kind represents any list type ('list, 'empty-list, or (list . elem)).
xan_list_kind_p(K) ->
    ((K =:= list) orelse (K =:= 'empty-list') orelse ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= list))).

%% Return true if any semantic kind in a list is 'any or nests 'any inside a compound type.
xan_kind_has_any_list_p(Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(xan_kind_has_any_p(al_car(Ks))) of
            true -> true;
            false -> xan_kind_has_any_list_p(al_cdr(Ks))
        end
    end.

%% Return true if a semantic kind is 'any or nests 'any inside a container, pair, fn, struct, or data kind.
xan_kind_has_any_p(K) ->
    case (K =:= any) of
        true -> true;
        false -> case (not (is_list(K) andalso K =/= [])) of
            true -> nil;
            false -> Tag = al_car(K),
            case ((Tag =:= list) orelse (Tag =:= vec) orelse (Tag =:= pvec)) of
                true -> xan_kind_has_any_p(al_cdr(K));
                false -> case ((Tag =:= map) orelse (Tag =:= pair)) of
                    true -> case xan_kind_has_any_p(al_car(al_cdr(K))) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xan_kind_has_any_p(al_cdr(al_cdr(K))) end;
                    false -> case (Tag =:= fn) of
                        true -> case xan_kind_has_any_list_p(al_car(al_cdr(K))) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xan_kind_has_any_p(al_cdr(al_cdr(K))) end;
                        false -> case ((Tag =:= struct) orelse (Tag =:= data)) of
                            true -> xan_kind_has_any_list_p(al_cdr(al_cdr(K)));
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Check strict semantic kind compatibility (rejecting any/nested-any, allowing 'empty-list for any list kind).
xan_kind_compat_p(Actual, Expected) ->
    case (al_truthy(xan_kind_has_any_p(Expected)) orelse al_truthy(xan_kind_has_any_p(Actual))) of
        true -> nil;
        false -> case (Actual =:= Expected) of
            true -> true;
            false -> case ((Actual =:= 'empty-list') andalso al_truthy(xan_list_kind_p(Expected))) of
                true -> true;
                false -> nil
            end
        end
    end.

%% True for an unvalidated (utd . K) kind.
xan_utd_p(K) ->
    ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= utd)).

%% Strip a top-level unvalidated wrapper, leaving validated kinds unchanged.
xan_strip_utd(K) ->
    case al_truthy(xan_utd_p(K)) of
        true -> al_cdr(K);
        false -> K
    end.

%% Kind of a value read from an unchecked position; opaque type parameters and 'any are left unchanged.
xan_utd_kind(K) ->
    case ((K =:= nil orelse K =:= []) orelse (K =:= any) orelse al_truthy(xan_utd_p(K))) of
        true -> K;
        false -> case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= tparam)) of
            true -> K;
            false -> [utd | K]
        end
    end.

%% True for an unvalidated int, which may hold a BigInt, a float, nil or any other value at runtime.
xan_utd_int_p(K) ->
    case al_truthy(xan_utd_p(K)) of true -> (al_cdr(K) =:= int); false -> nil end.

%% True for a canonical or unvalidated bool, usable only in truthiness positions.
xan_boolish_kind_p(K) ->
    case (K =:= bool) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case al_truthy(xan_utd_p(K)) of true -> (al_cdr(K) =:= bool); false -> nil end end.

%% Kind compatibility at a runtime-checked boundary (call arg, ctor/updater field, result): the guard re-validates
%% the top-level shape, so (utd . K) passes where K is expected; an unchecked bool passes only with allow-bool.
xan_kind_guard_compat_p(Actual, Expected, AllowBool) ->
    case al_truthy(xan_kind_compat_p(Actual, Expected)) of
        true -> true;
        false -> case (al_truthy(xan_utd_p(Actual)) andalso (not al_truthy(xan_utd_p(Expected)))) of
            true -> case (al_truthy(AllowBool) orelse (not (al_cdr(Actual) =:= bool))) of true -> xan_kind_compat_p(al_cdr(Actual), Expected); false -> nil end;
            false -> nil
        end
    end.

%% First pass: collect type arities (tmap: sym -> arity) and raw type aliases (amap: sym -> (vec tparams target)),
%% rejecting case-insensitive duplicate type names across struct, data, and type declarations.
xan_collect_type_arities(Forms, Tmap, Amap, Anames, SeenLow) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [true | al_vec([Tmap, Amap, lists:reverse(Anames)])];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso is_atom(al_car(F))) of
                true ->
                    Hd = al_car(F),
                    case ((Hd =:= struct) orelse (Hd =:= defstruct) orelse (Hd =:= data)) of
                        true -> case (xan_proper_list_len(F) < 2) of
                            true -> [nil | ("Malformed " ++ al_str(Hd) ++ " declaration")];
                            false ->
                                Hdr = xan_parse_type_header(al_car(al_cdr(F))),
                                case (Hdr =:= nil orelse Hdr =:= []) of
                                    true -> xan_err_cat("Malformed header in ", al_str(Hd));
                                    false ->
                                        Tn = al_car(Hdr),
                                        Tps = al_cdr(Hdr),
                                        Tlow = string:lowercase(al_str(Tn)),
                                        Ar = xan_proper_list_len(Tps),
                                        case (al_truthy(xan_sym_bang_p(Tn)) orelse al_truthy(xan_has_slash_p(al_str(Tn))) orelse al_truthy(xan_reserved_op_p(Tn)) orelse al_truthy(xan_builtin_type_name_p(Tlow))) of
                                            true -> [nil | ("Cannot redefine reserved type/op '" ++ al_str(Tn) ++ "'")];
                                            false -> case (maps:is_key(Tn, Tmap) orelse maps:is_key(Tlow, SeenLow)) of
                                                true -> [nil | ("Duplicate type declaration '" ++ al_str(Tn) ++ "'")];
                                                false -> xan_let_ok((a__tc(xan_validate_tparams(Tps, (al_str(Hd) ++ " " ++ al_str(Tn)))))(), xan_collect_type_arities(al_cdr(Forms), al_put(Tmap, Tn, Ar), Amap, Anames, al_put(SeenLow, Tlow, true)))
                                            end
                                        end
                                end
                        end;
                        false -> case (Hd =:= type) of
                            true -> case (not (xan_proper_list_len(F) =:= 3)) of
                                true -> [nil | "Malformed type alias declaration"];
                                false ->
                                    Hdr_1 = xan_parse_type_header(al_car(al_cdr(F))),
                                    case (Hdr_1 =:= nil orelse Hdr_1 =:= []) of
                                        true -> [nil | "Malformed header in type alias"];
                                        false ->
                                            Tn_1 = al_car(Hdr_1),
                                            Tps_1 = al_cdr(Hdr_1),
                                            Tlow_1 = string:lowercase(al_str(Tn_1)),
                                            Ar_1 = xan_proper_list_len(Tps_1),
                                            case (al_truthy(xan_sym_bang_p(Tn_1)) orelse al_truthy(xan_has_slash_p(al_str(Tn_1))) orelse al_truthy(xan_reserved_op_p(Tn_1)) orelse al_truthy(xan_builtin_type_name_p(Tlow_1))) of
                                                true -> [nil | ("Cannot redefine reserved type/op '" ++ al_str(Tn_1) ++ "'")];
                                                false -> case (maps:is_key(Tn_1, Tmap) orelse maps:is_key(Tlow_1, SeenLow)) of
                                                    true -> [nil | ("Duplicate type declaration '" ++ al_str(Tn_1) ++ "'")];
                                                    false -> xan_let_ok((a__tc(xan_validate_tparams(Tps_1, ("type " ++ al_str(Tn_1)))))(), xan_collect_type_arities(al_cdr(Forms), al_put(Tmap, Tn_1, Ar_1), al_put(Amap, Tn_1, al_vec([Tps_1, al_nth(2, F)])), [Tn_1 | Anames], al_put(SeenLow, Tlow_1, true)))
                                                end
                                            end
                                    end
                            end;
                            false -> xan_collect_type_arities(al_cdr(Forms), Tmap, Amap, Anames, SeenLow)
                        end
                    end;
                false -> xan_collect_type_arities(al_cdr(Forms), Tmap, Amap, Anames, SeenLow)
            end
    end.

%% Tail-recursively count AST nodes in a type expression up to a cap to prevent exponential alias blowup.
xan_type_node_count_loop(Stk, Cnt, Cap) ->
    case (Cnt > Cap) of
        true -> Cnt;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> Cnt;
            false -> E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_list(E) andalso E =/= []) of
                true -> xan_type_node_count_loop([al_car(E) | [al_cdr(E) | Rem]], al_wrap((Cnt + 1)), Cap);
                false -> xan_type_node_count_loop(Rem, al_wrap((Cnt + 1)), Cap)
            end
        end
    end.

%% Return true if a type expression stays within the 2048-node expansion size bound.
xan_type_size_ok_p(Ty) ->
    (xan_type_node_count_loop([Ty], 0, 2048) =< 2048).

%% Substitute formal type parameters across a list of type expressions.
xan_subst_type_list(Xs, Subst, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xan_subst_type_list(al_cdr(Xs), Subst, [xan_subst_type(al_car(Xs), Subst) | Acc])
    end.

%% Capture-avoiding substitution of type parameter bindings into a normalized alias target expression.
xan_subst_type(Ty, Subst) ->
    case is_atom(Ty) of
        true -> al_map_get_or(Subst, Ty, Ty);
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xan_proper_list_p(Ty)) andalso is_atom(al_car(Ty))) of
            true -> Hd = al_car(Ty),
            Hs = string:lowercase(al_str(Hd)),
            case ((Hd =:= '__xan_nom') orelse (Hs =:= "struct")) of
                true -> Ty;
                false -> case ((Hs =:= "fn") andalso (xan_proper_list_len(Ty) =:= 3) andalso al_truthy(xan_proper_list_p(al_car(al_cdr(Ty))))) of
                    true -> [fn, xan_subst_type_list(al_car(al_cdr(Ty)), Subst, nil), xan_subst_type(al_nth(2, Ty), Subst)];
                    false -> [Hd | xan_subst_type_list(al_cdr(Ty), Subst, nil)]
                end
            end;
            false -> Ty
        end
    end.

%% Normalize a list of type argument expressions against the alias DAG during cycle detection.
xan_norm_type_expr_list(Xs, Tmap, Amap, TpSet, Visiting, NormMap, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [true | [lists:reverse(Acc) | NormMap]];
        false -> xan_let_ok((r(xan_norm_type_expr(al_car(Xs), Tmap, Amap, TpSet, Visiting, NormMap)))(), xan_norm_type_expr_list(al_cdr(Xs), Tmap, Amap, TpSet, Visiting, al_cdr(r), [al_car(r) | Acc]))
    end.

%% Expand all type alias references within a type expression while detecting alias cycles via DFS,
%% wrapping 0-arity nominal struct/data references in (__xan_nom S) so outer type parameters never capture them.
xan_norm_type_expr(Ty, Tmap, Amap, TpSet, Visiting, NormMap) ->
    case is_atom(Ty) of
        true -> case ((not (TpSet =:= nil orelse TpSet =:= [])) andalso maps:is_key(Ty, TpSet)) of
            true -> [true | [Ty | NormMap]];
            false -> case maps:is_key(Ty, Amap) of
                true -> xan_let_ok((nm1(xan_norm_one_alias(Ty, Tmap, Amap, Visiting, NormMap)))(), begin
    Narec = maps:get(Ty, nm1, nil),
    Atps = al_at(Narec, 0),
    Anorm = al_at(Narec, 1),
    case (not (Atps =:= nil orelse Atps =:= [])) of
        true -> [nil | ("Type alias '" ++ al_str(Ty) ++ "' expects " ++ al_str(xan_proper_list_len(Atps)) ++ " type argument(s)")];
        false -> [true | [Anorm | nm1]]
    end
end);
                false -> case ((not (Tmap =:= nil orelse Tmap =:= [])) andalso maps:is_key(Ty, Tmap) andalso (maps:get(Ty, Tmap, nil) =:= 0)) of
                    true -> [true | [['__xan_nom', Ty] | NormMap]];
                    false -> [true | [Ty | NormMap]]
                end
            end
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xan_proper_list_p(Ty)) andalso is_atom(al_car(Ty))) of
            true -> Hd = al_car(Ty),
            Hs = string:lowercase(al_str(Hd)),
            Args = al_cdr(Ty),
            case ((Hs =:= "fn") andalso (xan_proper_list_len(Ty) =:= 3) andalso al_truthy(xan_proper_list_p(al_car(Args)))) of
                true -> xan_let_ok((pr(xan_norm_type_expr_list(al_car(Args), Tmap, Amap, TpSet, Visiting, NormMap, nil)))(rr(xan_norm_type_expr(al_car(al_cdr(Args)), Tmap, Amap, TpSet, Visiting, al_cdr(pr)))), [true | [[fn, al_car(pr), al_car(rr)] | al_cdr(rr)]]);
                false -> case ((Hs =:= "struct") andalso (xan_proper_list_len(Ty) =:= 2) andalso is_atom(al_car(Args))) of
                    true -> xan_let_ok((sr(xan_norm_type_expr(al_car(Args), Tmap, Amap, nil, Visiting, NormMap)))(), begin
    Sraw = al_car(sr),
    Sarg = case ((is_list(Sraw) andalso Sraw =/= []) andalso (xan_proper_list_len(Sraw) =:= 2) andalso (al_car(Sraw) =:= '__xan_nom')) of
        true -> al_car(al_cdr(Sraw));
        false -> Sraw
    end,
    [true | [[struct, Sarg] | al_cdr(sr)]]
end);
                    false -> case maps:is_key(Hd, Amap) of
                        true -> xan_let_ok((nm1(xan_norm_one_alias(Hd, Tmap, Amap, Visiting, NormMap)))(ar(xan_norm_type_expr_list(Args, Tmap, Amap, TpSet, Visiting, nm1, nil))), begin
    ExpArgs = al_car(ar),
    Nm2 = al_cdr(ar),
    Narec_1 = maps:get(Hd, Nm2, nil),
    Atps_1 = al_at(Narec_1, 0),
    Anorm_1 = al_at(Narec_1, 1),
    case (not (xan_proper_list_len(ExpArgs) =:= xan_proper_list_len(Atps_1))) of
        true -> [nil | ("Type alias '" ++ al_str(Hd) ++ "' arity mismatch")];
        false ->
            Inst = xan_subst_type(Anorm_1, xan_bind_tparams(Atps_1, ExpArgs, #{})),
            case (not al_truthy(xan_type_size_ok_p(Inst))) of
                true -> [nil | ("Type alias expansion size limit exceeded for '" ++ al_str(Hd) ++ "'")];
                false -> [true | [Inst | Nm2]]
            end
    end
end);
                        false -> xan_let_ok((ar(xan_norm_type_expr_list(Args, Tmap, Amap, TpSet, Visiting, NormMap, nil)))(), [true | [[Hd | al_car(ar)] | al_cdr(ar)]])
                    end
                end
            end;
            false -> [true | [Ty | NormMap]]
        end
    end.

%% Normalize one type alias via memoized DFS, rejecting direct, mutual, parameterized, and nested cycles.
xan_norm_one_alias(An, Tmap, Amap, Visiting, NormMap) ->
    case maps:is_key(An, Visiting) of
        true -> [nil | ("Cyclic type alias involving '" ++ al_str(An) ++ "'")];
        false -> case maps:is_key(An, NormMap) of
            true -> [true | NormMap];
            false -> Arec = maps:get(An, Amap, nil),
            Tps = al_at(Arec, 0),
            Target = al_at(Arec, 1),
            TpSet = xan_mod_bind_syms(Tps, #{}),
            xan_let_ok((er(xan_norm_type_expr(Target, Tmap, Amap, TpSet, al_put(Visiting, An, true), NormMap)))(), begin
    Ntgt = al_car(er),
    Nm1 = al_cdr(er),
    case (not al_truthy(xan_type_size_ok_p(Ntgt))) of
        true -> [nil | ("Type alias expansion size limit exceeded for '" ++ al_str(An) ++ "'")];
        false -> case (not al_truthy(xan_type_expr_expanded_p(Ntgt, Tmap, TpSet))) of
            true -> [nil | ("Invalid expanded target type in type alias '" ++ al_str(An) ++ "': " ++ al_str(Ntgt))];
            false -> [true | al_put(Nm1, An, al_vec([Tps, Ntgt]))]
        end
    end
end)
        end
    end.

%% Verify syntactic well-formedness and arity of every declared type alias target before DAG normalization.
xan_check_alias_targets(Anames, Tmap, Amap) ->
    case (Anames =:= nil orelse Anames =:= []) of
        true -> [true];
        false ->
            An = al_car(Anames),
            Arec = maps:get(An, Amap, nil),
            Tps = al_at(Arec, 0),
            Target = al_at(Arec, 1),
            TpSet = xan_mod_bind_syms(Tps, #{}),
            case (not al_truthy(xan_type_expr_p(Target, Tmap, TpSet))) of
                true -> [nil | ("Invalid target type in type alias '" ++ al_str(An) ++ "': " ++ al_str(Target))];
                false -> xan_check_alias_targets(al_cdr(Anames), Tmap, Amap)
            end
    end.

%% Normalize all declared type aliases into an alias-free DAG map, rejecting any cycle.
xan_norm_all_aliases(Anames, Tmap, Amap, NormMap) ->
    case (Anames =:= nil orelse Anames =:= []) of
        true -> [true | NormMap];
        false -> xan_let_ok((nm1(xan_norm_one_alias(al_car(Anames), Tmap, Amap, #{}, NormMap)))(), xan_norm_all_aliases(al_cdr(Anames), Tmap, Amap, nm1))
    end.

%% Validate all type alias targets, reject all cycles, and return the normalized alias-expansion map.
xan_validate_and_norm_aliases(Anames, Tmap, Amap) ->
    case (Anames =:= nil orelse Anames =:= []) of
        true -> [true | #{}];
        false -> xan_let_ok((a__chk(xan_check_alias_targets(Anames, Tmap, Amap)))(), xan_norm_all_aliases(Anames, Tmap, Amap, #{}))
    end.

%% Expand normalized type aliases across a list of type expressions.
xan_expand_type_list(Xs, NormAmap, TpSet, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> xan_let_ok((r(xan_expand_type(al_car(Xs), NormAmap, TpSet)))(), xan_expand_type_list(al_cdr(Xs), NormAmap, TpSet, [r | Acc]))
    end.

%% Expand all normalized type aliases in a type expression with capture-avoiding substitution and size cap.
xan_expand_type(Ty, NormAmap, TpSet) ->
    case is_atom(Ty) of
        true -> case ((not (TpSet =:= nil orelse TpSet =:= [])) andalso maps:is_key(Ty, TpSet)) of
            true -> [true | Ty];
            false -> case maps:is_key(Ty, NormAmap) of
                true -> Narec = maps:get(Ty, NormAmap, nil),
                Atps = al_at(Narec, 0),
                Anorm = al_at(Narec, 1),
                case (not (Atps =:= nil orelse Atps =:= [])) of
                    true -> [nil | ("Type alias '" ++ al_str(Ty) ++ "' expects " ++ al_str(xan_proper_list_len(Atps)) ++ " type argument(s)")];
                    false -> [true | Anorm]
                end;
                false -> [true | Ty]
            end
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xan_proper_list_p(Ty)) andalso is_atom(al_car(Ty))) of
            true -> Hd = al_car(Ty),
            Hs = string:lowercase(al_str(Hd)),
            Args = al_cdr(Ty),
            case (Hd =:= '__xan_nom') of
                true -> [true | Ty];
                false -> case ((Hs =:= "fn") andalso (xan_proper_list_len(Ty) =:= 3) andalso al_truthy(xan_proper_list_p(al_car(Args)))) of
                    true -> xan_let_ok((pr(xan_expand_type_list(al_car(Args), NormAmap, TpSet, nil)))(rr(xan_expand_type(al_car(al_cdr(Args)), NormAmap, TpSet))), [true | [fn, pr, rr]]);
                    false -> case ((Hs =:= "struct") andalso (xan_proper_list_len(Ty) =:= 2) andalso is_atom(al_car(Args))) of
                        true -> xan_let_ok((sr(xan_expand_type(al_car(Args), NormAmap, nil)))(), begin
    Sarg = case ((is_list(sr) andalso sr =/= []) andalso (xan_proper_list_len(sr) =:= 2) andalso (al_car(sr) =:= '__xan_nom')) of
        true -> al_car(al_cdr(sr));
        false -> sr
    end,
    [true | [struct, Sarg]]
end);
                        false -> case maps:is_key(Hd, NormAmap) of
                            true -> xan_let_ok((exp_args(xan_expand_type_list(Args, NormAmap, TpSet, nil)))(), begin
    Narec_1 = maps:get(Hd, NormAmap, nil),
    Atps_1 = al_at(Narec_1, 0),
    Anorm_1 = al_at(Narec_1, 1),
    case (not (xan_proper_list_len('exp-args') =:= xan_proper_list_len(Atps_1))) of
        true -> [nil | ("Type alias '" ++ al_str(Hd) ++ "' arity mismatch")];
        false ->
            Inst = xan_subst_type(Anorm_1, xan_bind_tparams(Atps_1, 'exp-args', #{})),
            case (not al_truthy(xan_type_size_ok_p(Inst))) of
                true -> [nil | ("Type alias expansion size limit exceeded for '" ++ al_str(Hd) ++ "'")];
                false -> [true | Inst]
            end
    end
end);
                            false -> xan_let_ok((exp_args(xan_expand_type_list(Args, NormAmap, TpSet, nil)))(), [true | [Hd | 'exp-args']])
                        end
                    end
                end
            end;
            false -> [true | Ty]
        end
    end.

%% Validate a raw type expression, expand any type aliases, and re-validate the expanded result (catching hidden nested '!').
xan_resolve_type_expr(Ty, Tmap, NormAmap, TpSet, Ctx) ->
    case (not al_truthy(xan_type_expr_p(Ty, Tmap, TpSet))) of
        true -> [nil | ("Invalid type in " ++ Ctx ++ ": " ++ al_str(Ty))];
        false ->
            xan_let_ok((exp(xan_expand_type(Ty, NormAmap, TpSet)))(), case (not al_truthy(xan_type_expr_expanded_p(exp, Tmap, TpSet))) of
    true -> [nil | ("Invalid expanded type in " ++ Ctx ++ ": " ++ al_str(exp))];
    false -> [true | exp]
end)
    end.

%% Verify that a list of binder/parameter/type-param symbols contains only valid, non-duplicate identifiers.
xan_check_unique_syms(Syms, Seen, Ctx) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> [true];
        false ->
            S = al_car(Syms),
            case ((not is_atom(S)) orelse (S =:= nil orelse S =:= []) orelse (S =:= true)) of
                true -> [nil | ("Invalid binder in " ++ Ctx ++ ": " ++ al_str(S))];
                false -> case maps:is_key(S, Seen) of
                    true -> [nil | ("Duplicate binder '" ++ al_str(S) ++ "' in " ++ Ctx)];
                    false -> xan_check_unique_syms(al_cdr(Syms), al_put(Seen, S, true), Ctx)
                end
            end
    end.

%% Parse and validate (name type) field specifications for a struct or ADT variant, expanding type aliases.
xan_parse_field_specs(Fs, Tmap, NormAmap, TpSet, Ctx, Seen, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            F = al_car(Fs),
            case (not ((is_list(F) andalso F =/= []) andalso (xan_proper_list_len(F) =:= 2) andalso is_atom(al_car(F)) andalso (not al_null(al_car(F))) andalso (not (al_car(F) =:= true)))) of
                true -> xan_err_cat("Malformed field spec in ", Ctx);
                false ->
                    Fnm = al_car(F),
                    Fty = al_car(al_cdr(F)),
                    case maps:is_key(Fnm, Seen) of
                        true -> [nil | ("Duplicate field '" ++ al_str(Fnm) ++ "' in " ++ Ctx)];
                        false -> xan_let_ok((ef(xan_resolve_type_expr(Fty, Tmap, NormAmap, TpSet, Ctx)))(), xan_parse_field_specs(al_cdr(Fs), Tmap, NormAmap, TpSet, Ctx, al_put(Seen, Fnm, true), [[Fnm | ef] | Acc]))
                    end
            end
    end.

%% Parse ADT variant declarations, checking uniqueness, builtin shadowing, and alias-expanded field types.
xan_parse_data_variants(Dname, Vs, Tmap, NormAmap, TpSet, Vmap, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> [true | [lists:reverse(Acc) | Vmap]];
        false ->
            V = al_car(Vs),
            case (is_atom(V) andalso (not (V =:= nil orelse V =:= [])) andalso (not (V =:= true))) of
                true -> case al_truthy(xan_reserved_op_p(V)) of
                    true -> [nil | ("Data variant cannot shadow builtin '" ++ al_str(V) ++ "'")];
                    false -> case maps:is_key(V, Vmap) of
                        true -> [nil | ("Duplicate data variant '" ++ al_str(V) ++ "'")];
                        false -> Vrec = al_vec([Dname, V, nil]),
                        xan_parse_data_variants(Dname, al_cdr(Vs), Tmap, NormAmap, TpSet, al_put(Vmap, V, Vrec), [[V] | Acc])
                    end
                end;
                false -> case ((is_list(V) andalso V =/= []) andalso al_truthy(xan_proper_list_p(V)) andalso is_atom(al_car(V)) andalso (not al_null(al_car(V))) andalso (not (al_car(V) =:= true))) of
                    true -> Vn = al_car(V),
                    case al_truthy(xan_reserved_op_p(Vn)) of
                        true -> [nil | ("Data variant cannot shadow builtin '" ++ al_str(Vn) ++ "'")];
                        false -> case maps:is_key(Vn, Vmap) of
                            true -> [nil | ("Duplicate data variant '" ++ al_str(Vn) ++ "'")];
                            false -> xan_let_ok((fr(xan_parse_field_specs(al_cdr(V), Tmap, NormAmap, TpSet, ("variant " ++ al_str(Vn)), #{}, nil)))(), begin
    Vrec_1 = al_vec([Dname, Vn, fr]),
    xan_parse_data_variants(Dname, al_cdr(Vs), Tmap, NormAmap, TpSet, al_put(Vmap, Vn, Vrec_1), [[Vn | fr] | Acc])
end)
                        end
                    end;
                    false -> xan_err_cat("Malformed variant in data ", al_str(Dname))
                end
            end
    end.

%% Detect cyclic struct definitions (struct A -> struct B -> struct A), respecting bound type parameters and __xan_nom refs.
xan_type_struct_refs(Ty, Smap, TpSet, Acc) ->
    case is_atom(Ty) of
        true -> case (((TpSet =:= nil orelse TpSet =:= []) orelse (not maps:is_key(Ty, TpSet))) andalso maps:is_key(Ty, Smap)) of
            true -> [Ty | Acc];
            false -> Acc
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xan_proper_list_p(Ty))) of
            true -> Hd = al_car(Ty),
            case (is_atom(Hd) andalso ((Hd =:= '__xan_nom') orelse (string:lowercase(al_str(Hd)) =:= "struct"))) of
                true -> xan_type_struct_refs_list(al_cdr(Ty), Smap, nil, Acc);
                false -> case (is_atom(Hd) andalso (string:lowercase(al_str(Hd)) =:= "fn") andalso (xan_proper_list_len(Ty) =:= 3) andalso al_truthy(xan_proper_list_p(al_car(al_cdr(Ty))))) of
                    true -> xan_type_struct_refs(al_nth(2, Ty), Smap, TpSet, xan_type_struct_refs_list(al_car(al_cdr(Ty)), Smap, TpSet, Acc));
                    false -> Acc1 = case (is_atom(Hd) andalso maps:is_key(Hd, Smap)) of
                        true -> [Hd | Acc];
                        false -> Acc
                    end,
                    xan_type_struct_refs_list(al_cdr(Ty), Smap, TpSet, Acc1)
                end
            end;
            false -> Acc
        end
    end.

%% Collect struct names referenced across a list of type expressions for cycle detection.
xan_type_struct_refs_list(Xs, Smap, TpSet, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xan_type_struct_refs_list(al_cdr(Xs), Smap, TpSet, xan_type_struct_refs(al_car(Xs), Smap, TpSet, Acc))
    end.

%% Collect all struct names referenced in a struct's field types.
xan_struct_fields_refs(Fields, Smap, TpSet, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Acc;
        false -> xan_struct_fields_refs(al_cdr(Fields), Smap, TpSet, xan_type_struct_refs(al_cdr(al_car(Fields)), Smap, TpSet, Acc))
    end.

%% DFS cycle detector rejecting mutually recursive or self-referential struct definitions.
xan_check_struct_cycle_dfs(Sn, Smap, Visiting, Visited) ->
    case maps:is_key(Sn, Visiting) of
        true -> [nil | ("Cyclic struct definition involving '" ++ al_str(Sn) ++ "'")];
        false -> case maps:is_key(Sn, Visited) of
            true -> [true | Visited];
            false -> Srec = maps:get(Sn, Smap, nil),
            TpSet = xan_mod_bind_syms(al_at(Srec, 0), #{}),
            Refs = xan_struct_fields_refs(al_at(Srec, 1), Smap, TpSet, nil),
            xan_check_struct_cycle_refs(Refs, Smap, al_put(Visiting, Sn, true), Visited, Sn)
        end
    end.

%% Traverse outgoing struct-type reference edges during struct cycle DFS.
xan_check_struct_cycle_refs(Refs, Smap, Visiting, Visited, Cur) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> [true | al_put(Visited, Cur, true)];
        false -> xan_let_ok((r(xan_check_struct_cycle_dfs(al_car(Refs), Smap, Visiting, Visited)))(), xan_check_struct_cycle_refs(al_cdr(Refs), Smap, Visiting, r, Cur))
    end.

%% Verify that no struct definition in the program participates in a value-type cycle.
xan_check_all_struct_cycles(Snames, Smap, Visited) ->
    case (Snames =:= nil orelse Snames =:= []) of
        true -> [true];
        false -> xan_let_ok((r(xan_check_struct_cycle_dfs(al_car(Snames), Smap, #{}, Visited)))(), xan_check_all_struct_cycles(al_cdr(Snames), Smap, r))
    end.

%% Parse parameters (with optional inline type and inline refinement predicate), expanding type aliases.
%% Returns (cons t (vec pnames ptypes has-typed inline-reqs))
xan_parse_params(Ps, Tmap, NormAmap, TpSet, Ctx, Seen, Names, Types, HasT, Reqs) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [true | al_vec([lists:reverse(Names), lists:reverse(Types), HasT, lists:reverse(Reqs)])];
        false -> case (not (is_list(Ps) andalso Ps =/= [])) of
            true -> xan_err_cat("Malformed parameter list in ", Ctx);
            false -> P = al_car(Ps),
            case is_atom(P) of
                true -> case ((P =:= nil orelse P =:= []) orelse (P =:= true)) of
                    true -> xan_err_cat("Invalid parameter name in ", Ctx);
                    false -> case maps:is_key(P, Seen) of
                        true -> [nil | ("Duplicate parameter '" ++ al_str(P) ++ "' in " ++ Ctx)];
                        false -> xan_parse_params(al_cdr(Ps), Tmap, NormAmap, TpSet, Ctx, al_put(Seen, P, true), [P | Names], [nil | Types], HasT, Reqs)
                    end
                end;
                false -> case ((is_list(P) andalso P =/= []) andalso ((xan_proper_list_len(P) =:= 2) orelse (xan_proper_list_len(P) =:= 3)) andalso is_atom(al_car(P)) andalso (not al_null(al_car(P))) andalso (not (al_car(P) =:= true))) of
                    true -> Pn = al_car(P),
                    Pt = al_car(al_cdr(P)),
                    case maps:is_key(Pn, Seen) of
                        true -> [nil | ("Duplicate parameter '" ++ al_str(Pn) ++ "' in " ++ Ctx)];
                        false ->
                            xan_let_ok((ept(xan_resolve_type_expr(Pt, Tmap, NormAmap, TpSet, Ctx)))(), begin
    Nreqs = case (xan_proper_list_len(P) =:= 3) of
        true -> [al_nth(2, P) | Reqs];
        false -> Reqs
    end,
    xan_parse_params(al_cdr(Ps), Tmap, NormAmap, TpSet, Ctx, al_put(Seen, Pn, true), [Pn | Names], [ept | Types], true, Nreqs)
end)
                    end;
                    false -> xan_err_cat("Malformed parameter spec in ", Ctx)
                end
            end
        end
    end.

%% Parse contract clauses (requires / ensures / decreases) before function body
xan_parse_clauses(Rest, Reqs, Ens, Decs) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> al_vec([lists:reverse(Reqs), lists:reverse(Ens), lists:reverse(Decs), nil]);
        false ->
            F = al_car(Rest),
            case ((is_list(F) andalso F =/= []) andalso al_truthy(xan_proper_list_p(F)) andalso is_atom(al_car(F))) of
                true ->
                    case (al_car(F) =:= requires) of
                        true -> xan_parse_clauses(al_cdr(Rest), xan_rev_append(al_cdr(F), Reqs), Ens, Decs);
                        false -> case (al_car(F) =:= ensures) of
                            true -> xan_parse_clauses(al_cdr(Rest), Reqs, xan_rev_append(al_cdr(F), Ens), Decs);
                            false -> case (al_car(F) =:= decreases) of
                                true -> xan_parse_clauses(al_cdr(Rest), Reqs, Ens, xan_rev_append(al_cdr(F), Decs));
                                false -> al_vec([lists:reverse(Reqs), lists:reverse(Ens), lists:reverse(Decs), Rest])
                            end
                        end
                    end;
                false -> al_vec([lists:reverse(Reqs), lists:reverse(Ens), lists:reverse(Decs), Rest])
            end
    end.

%% Explicit-stack mirror of the compiler's xa-ret-mentions-result-loop: does an unquoted `result` symbol occur
%% anywhere in a form, call heads included (quote and __xa_vec_lit subforms skipped)?
xan_cc_ret_mentions_result_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> case (string:lowercase(al_str(E)) =:= "result") of
                    true -> true;
                    false -> xan_cc_ret_mentions_result_loop(Rem)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> Hd = al_car(E),
                    case (is_atom(Hd) andalso ((string:lowercase(al_str(Hd)) =:= "quote") orelse (al_str(Hd) =:= "__xa_vec_lit"))) of
                        true -> xan_cc_ret_mentions_result_loop(Rem);
                        false -> xan_cc_ret_mentions_result_loop([al_car(E) | [al_cdr(E) | Rem]])
                    end;
                    false -> xan_cc_ret_mentions_result_loop(Rem)
                end
            end
    end.

%% Mirror of the compiler's xa-ret-pred-head-p (second return-spec item starts with a refinement predicate).
xan_cc_ret_pred_head_p(P0) ->
    case (is_list(P0) andalso P0 =/= []) of true -> case is_atom(al_car(P0)) of true -> begin
        S = string:lowercase(al_str(al_car(P0))),
        ((S =:= "=") orelse (S =:= "<") orelse (S =:= ">") orelse (S =:= "<=") orelse (S =:= ">=") orelse (S =:= "fx=") orelse (S =:= "fx<") orelse (S =:= "fx>") orelse (S =:= "fx<=") orelse (S =:= "fx>=") orelse (S =:= "f64=") orelse (S =:= "f64<") orelse (S =:= "f64>") orelse (S =:= "and") orelse (S =:= "or") orelse (S =:= "not") orelse (S =:= "eq") orelse (S =:= "equal") orelse (S =:= "null") orelse (S =:= "pairp") orelse (S =:= "vecp") orelse (S =:= "pvecp") orelse (S =:= "mapp") orelse (S =:= "numberp") orelse (S =:= "stringp") orelse (S =:= "symbolp"))
    end; false -> nil end; false -> nil end.

%% Decide exactly like the compiler's return splitter whether `(T0 P0)` is a refinement (type T0 plus runtime
%% ensures P0), so no contract the compiler emits is dropped (e.g. `(list (fail result))`, V-03).
xan_cc_ret_split_p(Rawret, Tmap, TpSet) ->
    case (not ((is_list(Rawret) andalso Rawret =/= []) andalso (xan_proper_list_len(Rawret) =:= 2) andalso al_pairp(al_car(al_cdr(Rawret))))) of
        true -> nil;
        false ->
            T0 = al_car(Rawret),
            P0 = al_car(al_cdr(Rawret)),
            Ment = case (not maps:is_key(result, TpSet)) of true -> xan_cc_ret_mentions_result_loop([P0]); false -> nil end,
            case (not is_atom(T0)) of
                true -> true;
                false ->
                    Ts = string:lowercase(al_str(T0)),
                    case ((Ts =:= "values") orelse (Ts =:= "fn") orelse (Ts =:= "struct")) of
                        true -> nil;
                        false -> case ((not (Tmap =:= nil orelse Tmap =:= [])) andalso maps:is_key(T0, Tmap)) of
                            true -> case (maps:get(T0, Tmap, nil) > 0) of
                                true -> Ment;
                                false -> true
                            end;
                            false -> case ((Ts =:= "list") orelse (Ts =:= "vec") orelse (Ts =:= "pvec") orelse (Ts =:= "!vec")) of
                                true -> case Ment of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xan_cc_ret_pred_head_p(P0) end;
                                false -> true
                            end
                        end
                    end
            end
    end.

%% Parse a plain or polymorphic def/defun/def- form ->
%% (cons t (vec nm pnames ptypes ret-ty cap-mode cap-spec reqs ens decs body fn-tparams))
xan_parse_defun(F, Tmap, NormAmap) ->
    case (xan_proper_list_len(F) < 4) of
        true -> [nil | "Malformed def/defun form"];
        false ->
            Hdr = xan_parse_def_header(al_car(al_cdr(F))),
            Ps = al_nth(2, F),
            case (Hdr =:= nil orelse Hdr =:= []) of
                true -> [nil | "Invalid function header"];
                false -> case al_truthy(xan_reserved_op_p(al_car(Hdr))) of
                    true -> [nil | ("Cannot redefine builtin/special op '" ++ al_str(al_car(Hdr)) ++ "'")];
                    false -> case (not al_truthy(xan_proper_list_p(Ps))) of
                        true -> xan_err_cat("Malformed parameter list in ", al_str(al_car(Hdr)));
                        false -> Nm = al_car(Hdr),
                        Tps = al_cdr(Hdr),
                        TpSet = xan_mod_bind_syms(Tps, #{}),
                        xan_let_ok((a__tchk(xan_validate_tparams(Tps, ("function " ++ al_str(Nm)))))(pv(xan_parse_params(Ps, Tmap, NormAmap, TpSet, al_str(Nm), #{}, nil, nil, nil, nil))), begin
    Pnames = al_at(pv, 0),
    Ptypes = al_at(pv, 1),
    Ireqs = al_at(pv, 3),
    Rest0 = al_cdr(al_cdr(al_cdr(F))),
    HasRet = case (is_list(Rest0) andalso Rest0 =/= []) of true -> case al_truthy(xan_arrow_sym_p(al_car(Rest0))) of true -> al_pairp(al_cdr(Rest0)); false -> nil end; false -> nil end,
    RetSpec = case al_truthy(HasRet) of
        true -> al_car(al_cdr(Rest0));
        false -> nil
    end,
    RetIsRef = case al_truthy(HasRet) of true -> xan_cc_ret_split_p(RetSpec, Tmap, TpSet); false -> nil end,
    RawRetTy = case al_truthy(HasRet) of
        true ->
            case al_truthy(RetIsRef) of
                true -> al_car(RetSpec);
                false -> RetSpec
            end;
        false -> nil
    end,
    Iens = case al_truthy(RetIsRef) of
        true -> [al_car(al_cdr(RetSpec))];
        false -> nil
    end,
    xan_let_ok((a__amb(case (al_truthy(RetIsRef) andalso al_truthy(xan_type_expr_p(RetSpec, Tmap, TpSet))) of
    true -> [nil | ("Ambiguous return spec in " ++ al_str(Nm) ++ ": the compiler treats it as a refinement because it mentions `result`" ++ " (rename the `result`/`Result` type or alias)")];
    false -> [true]
end))(ret_ty(case al_truthy(HasRet) of
    true -> xan_resolve_type_expr(RawRetTy, Tmap, NormAmap, TpSet, ("return type of " ++ al_str(Nm)));
    false -> [true]
end)), begin
    Rest1 = case al_truthy(HasRet) of
        true -> al_cdr(al_cdr(Rest0));
        false -> Rest0
    end,
    HasCap = case (is_list(Rest1) andalso Rest1 =/= []) of true -> case al_truthy(xan_cap_form_p(al_car(Rest1))) of true -> al_pairp(al_cdr(Rest1)); false -> nil end; false -> nil end,
    Cinfo = case al_truthy(HasCap) of
        true -> xan_parse_fn_cap_spec(al_car(Rest1));
        false -> al_vec([pure, nil, ""])
    end,
    case (not al_null(al_at(Cinfo, 1))) of
        true -> [nil | al_at(Cinfo, 1)];
        false ->
            Rest2 = case al_truthy(HasCap) of
                true -> al_cdr(Rest1);
                false -> Rest1
            end,
            Clv = xan_parse_clauses(Rest2, lists:reverse(Ireqs), lists:reverse(Iens), nil),
            Reqs = al_at(Clv, 0),
            Ens = al_at(Clv, 1),
            Decs = al_at(Clv, 2),
            Body = al_at(Clv, 3),
            case (Body =:= nil orelse Body =:= []) of
                true -> [nil | ("Empty function body in " ++ al_str(Nm))];
                false -> [true | al_vec([Nm, Pnames, Ptypes, 'ret-ty', al_at(Cinfo, 0), al_at(Cinfo, 2), Reqs, Ens, Decs, Body, Tps])]
            end
    end
end)
end)
                    end
                end
            end
    end.

%% Collect all declarations: structs, datas, defuns, laws
%% Returns (cons t (vec smap snames dmap vmap defuns dmap-fns laws effects allowed))
%% Generate module-flattened constructor aliases (mod__make-S) when a struct name contains '__'.
xan_struct_make_syms_loop(Nstr, I, N, Acc) ->
    case (al_wrap((I + 1)) >= N) of
        true -> Acc;
        false -> case ((al_at(Nstr, I) =:= 95) andalso (al_at(Nstr, al_wrap((I + 1))) =:= 95)) of
            true -> Cand = al_sym((al_sub(Nstr, 0, I) ++ "__make-" ++ al_sub(Nstr, al_wrap((I + 2)), N))),
            xan_struct_make_syms_loop(Nstr, al_wrap((I + 1)), N, [Cand | Acc]);
            false -> xan_struct_make_syms_loop(Nstr, al_wrap((I + 1)), N, Acc)
        end
    end.

%% Return all valid make-S constructor symbol spellings for a struct (plain and module-flattened).
xan_struct_make_syms(Sn) ->
    Nstr = string:lowercase(al_str(Sn)),
    Mk1 = al_sym(("make-" ++ Nstr)),
    [Mk1 | xan_struct_make_syms_loop(Nstr, 0, al_len(Nstr), nil)].

%% Collect generated accessor (S-f) and functional updater (S-with-f) symbols for a struct's fields.
xan_struct_field_op_syms(Nstr, Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = string:lowercase(al_str(al_car(al_car(Fields)))),
            xan_struct_field_op_syms(Nstr, al_cdr(Fields), [al_sym((Nstr ++ "-with-" ++ Fn)) | [al_sym((Nstr ++ "-" ++ Fn)) | Acc]])
    end.

%% Collect all auto-generated predicate, constructor, accessor, and updater symbols for a struct.
xan_struct_op_syms(Sn, Fields) ->
    Nstr = string:lowercase(al_str(Sn)),
    Mks = xan_struct_make_syms(Sn),
    Pr = al_sym((Nstr ++ "-p")),
    xan_append_fast([Pr | Mks], xan_struct_field_op_syms(Nstr, Fields, nil)).

%% Collect generated field accessor (V-f) symbols for one ADT variant.
xan_data_var_field_op_syms(Vstr, Fspecs, Acc) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = string:lowercase(al_str(al_car(al_car(Fspecs)))),
            xan_data_var_field_op_syms(Vstr, al_cdr(Fspecs), [al_sym((Vstr ++ "-" ++ Fn)) | Acc])
    end.

%% Collect constructor, predicate, and field-accessor symbols for all variants of an ADT.
xan_data_var_op_syms(Vars, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Acc;
        false ->
            V = al_car(Vars),
            Vn = al_car(V),
            Vstr = string:lowercase(al_str(Vn)),
            Fops = xan_data_var_field_op_syms(Vstr, al_cdr(V), nil),
            xan_data_var_op_syms(al_cdr(Vars), xan_append_fast(Acc, [Vn | [al_sym((Vstr ++ "-p")) | Fops]]))
    end.

%% Collect all auto-generated predicate, constructor, and accessor symbols for a data declaration.
xan_data_op_syms(Dname, Vars) ->
    [al_sym((string:lowercase(al_str(Dname)) ++ "-p")) | xan_data_var_op_syms(Vars, nil)].

%% Reserve generated struct/ADT operator symbols, failing closed on builtin or user-definition collisions.
xan_claim_op_syms(Ops, Used, Allowed, Ctx) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> [true | [Used | Allowed]];
        false ->
            Op = al_car(Ops),
            case al_truthy(xan_reserved_op_p(Op)) of
                true -> [nil | ("Name collision in " ++ Ctx ++ ": generated op '" ++ al_str(Op) ++ "' collides with reserved/builtin op")];
                false -> case maps:is_key(Op, Used) of
                    true -> [nil | ("Name collision in " ++ Ctx ++ ": generated op '" ++ al_str(Op) ++ "' collides with existing definition")];
                    false -> xan_claim_op_syms(al_cdr(Ops), al_put(Used, Op, true), al_put(Allowed, Op, true), Ctx)
                end
            end
    end.

%% Collect and validate all top-level struct, data, type, defun, and law declarations and check struct acyclicity.
xan_collect_decls(Forms, Tmap, NormAmap, Smap, Snames, Dmap, Vmap, Defuns, Fnmap, Laws, Effects, Allowed, Used) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> xan_let_ok((cr(xan_check_all_struct_cycles(lists:reverse(Snames), Smap, #{})))(), [true | al_vec([Smap, lists:reverse(Snames), Dmap, Vmap, lists:reverse(Defuns), Fnmap, lists:reverse(Laws), Effects, Allowed])]);
        false ->
            F = al_car(Forms),
            case ((not (is_list(F) andalso F =/= [])) orelse (not al_truthy(xan_proper_list_p(F))) orelse (not is_atom(al_car(F)))) of
                true -> [nil | "Unsupported non-list top-level form in verified program"];
                false ->
                    Hd = al_car(F),
                    case ((Hd =:= struct) orelse (Hd =:= defstruct)) of
                        true -> Hdr = xan_parse_type_header(al_car(al_cdr(F))),
                        Sn = al_car(Hdr),
                        Tps = al_cdr(Hdr),
                        Tchk = xan_validate_tparams(Tps, ("struct " ++ al_str(Sn))),
                        case (maps:is_key(Sn, Smap) orelse maps:is_key(Sn, Dmap)) of
                            true -> [nil | ("Duplicate type definition '" ++ al_str(Sn) ++ "'")];
                            false -> case al_null(al_car(Tchk)) of
                                true -> Tchk;
                                false -> TpSet = xan_mod_bind_syms(Tps, #{}),
                                xan_let_ok((fr(xan_parse_field_specs(al_cdr(al_cdr(F)), Tmap, NormAmap, TpSet, ("struct " ++ al_str(Sn)), #{}, nil)))(cl(xan_claim_op_syms(xan_struct_op_syms(Sn, fr), Used, Allowed, ("struct " ++ al_str(Sn))))), begin
    Srec = al_vec([Tps, fr]),
    xan_collect_decls(al_cdr(Forms), Tmap, NormAmap, al_put(Smap, Sn, Srec), [Sn | Snames], Dmap, Vmap, Defuns, Fnmap, Laws, Effects, al_cdr(cl), al_car(cl))
end)
                            end
                        end;
                        false -> case (Hd =:= data) of
                            true -> Hdr_1 = xan_parse_type_header(al_car(al_cdr(F))),
                            Dn = al_car(Hdr_1),
                            Tps_1 = al_cdr(Hdr_1),
                            Tchk_1 = xan_validate_tparams(Tps_1, ("data " ++ al_str(Dn))),
                            case (maps:is_key(Dn, Smap) orelse maps:is_key(Dn, Dmap)) of
                                true -> [nil | ("Duplicate type definition '" ++ al_str(Dn) ++ "'")];
                                false -> case al_null(al_car(Tchk_1)) of
                                    true -> Tchk_1;
                                    false -> TpSet_1 = xan_mod_bind_syms(Tps_1, #{}),
                                    xan_let_ok((vr(xan_parse_data_variants(Dn, al_cdr(al_cdr(F)), Tmap, NormAmap, TpSet_1, Vmap, nil)))(), begin
    Vlist = al_car(vr),
    Vmap1 = al_cdr(vr),
    Drec = al_vec([Tps_1, Vlist]),
    case (Vlist =:= nil orelse Vlist =:= []) of
        true -> [nil | ("Data type '" ++ al_str(Dn) ++ "' must have at least one variant")];
        false -> xan_let_ok((cl(xan_claim_op_syms(xan_data_op_syms(Dn, Vlist), Used, Allowed, ("data " ++ al_str(Dn)))))(), xan_collect_decls(al_cdr(Forms), Tmap, NormAmap, Smap, Snames, al_put(Dmap, Dn, Drec), Vmap1, Defuns, Fnmap, Laws, Effects, al_cdr(cl), al_car(cl)))
    end
end)
                                end
                            end;
                            false -> case (Hd =:= type) of
                                true -> xan_collect_decls(al_cdr(Forms), Tmap, NormAmap, Smap, Snames, Dmap, Vmap, Defuns, Fnmap, Laws, Effects, Allowed, Used);
                                false -> case ((Hd =:= def) orelse (Hd =:= defun) orelse (Hd =:= 'def-')) of
                                    true -> xan_let_ok((d(xan_parse_defun(F, Tmap, NormAmap)))(), begin
    Nm = al_at(d, 0),
    CapMode = al_at(d, 4),
    case (maps:is_key(Nm, Fnmap) orelse maps:is_key(Nm, Used)) of
        true -> [nil | ("Name collision: function '" ++ al_str(Nm) ++ "' collides with existing function or struct/data op")];
        false -> case ((CapMode =:= effect) andalso ((not al_null(al_at(d, 6))) orelse (not al_null(al_at(d, 7))) orelse (not al_null(al_at(d, 8))))) of
            true -> [nil | ("Verification error in " ++ al_str(Nm) ++ ": effectful function cannot have requires/ensures/decreases contracts")];
            false -> Eff1 = case (CapMode =:= effect) of
                true -> al_put(Effects, Nm, al_at(d, 5));
                false -> Effects
            end,
            All1 = case (CapMode =:= pure) of
                true -> al_put(Allowed, Nm, true);
                false -> Allowed
            end,
            xan_collect_decls(al_cdr(Forms), Tmap, NormAmap, Smap, Snames, Dmap, Vmap, [d | Defuns], al_put(Fnmap, Nm, d), Laws, Eff1, All1, al_put(Used, Nm, true))
        end
    end
end);
                                    false -> case ((Hd =:= law) orelse (Hd =:= 'bidi-law') orelse (Hd =:= 'verify-theorem')) of
                                        true -> case (not al_truthy(xan_law_form_valid_p(F))) of
                                            true -> [nil | "Malformed law/verify-theorem form"];
                                            false -> xan_let_ok((vchk(xan_check_unique_syms(al_nth(2, F), #{}, ("law " ++ al_str(al_car(al_cdr(F)))))))(), xan_collect_decls(al_cdr(Forms), Tmap, NormAmap, Smap, Snames, Dmap, Vmap, Defuns, Fnmap, [F | Laws], Effects, Allowed, Used))
                                        end;
                                        false -> case (Hd =:= export) of
                                            true -> xan_collect_decls(al_cdr(Forms), Tmap, NormAmap, Smap, Snames, Dmap, Vmap, Defuns, Fnmap, Laws, Effects, Allowed, Used);
                                            false -> [nil | ("Unsupported top-level form (" ++ al_str(Hd) ++ ") in verified program")]
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Static Purity + Lexical Shadowing + Duplicate Binder + Match Exhaustiveness Auditor
%% Validate match pattern structure, arities, and (or ...) branch consistency while detecting duplicate binders.
xan_pat_collect_vars(Pat, Vmap, Smap, Seen, Ctx) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse (Pat =:= true) orelse is_number(Pat) orelse is_list(Pat)) of
        true -> [true | Seen];
        false -> case is_atom(Pat) of
            true -> case ((Pat =:= '_') orelse (maps:is_key(Pat, Vmap) andalso al_null(al_at(maps:get(Pat, Vmap, nil), 2)))) of
                true -> [true | Seen];
                false -> case maps:is_key(Pat, Seen) of
                    true -> [nil | ("Match error: duplicate pattern variable '" ++ al_str(Pat) ++ "' in " ++ Ctx)];
                    false -> [true | al_put(Seen, Pat, true)]
                end
            end;
            false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat)) andalso is_atom(al_car(Pat))) of
                true -> Hd = al_car(Pat),
                case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float')) of
                    true -> [true | Seen];
                    false -> case (Hd =:= 'or') of
                        true -> case al_null(al_cdr(Pat)) of
                            true -> xan_err_cat("Match error: empty (or) pattern in ", Ctx);
                            false -> xan_pat_check_or_alts(al_cdr(Pat), Vmap, Smap, Seen, Ctx, nil)
                        end;
                        false -> case (Hd =:= cons) of
                            true -> case (not (xan_proper_list_len(al_cdr(Pat)) =:= 2)) of
                                true -> xan_err_cat("Match error: cons pattern expects 2 args in ", Ctx);
                                false -> xan_pat_collect_vars_list(al_cdr(Pat), Vmap, Smap, Seen, Ctx)
                            end;
                            false -> case maps:is_key(Hd, Vmap) of
                                true -> Nf = xan_proper_list_len(al_at(maps:get(Hd, Vmap, nil), 2)),
                                case (not (xan_proper_list_len(al_cdr(Pat)) =:= Nf)) of
                                    true -> [nil | ("Match error: variant '" ++ al_str(Hd) ++ "' expects " ++ al_str(Nf) ++ " fields in " ++ Ctx)];
                                    false -> xan_pat_collect_vars_list(al_cdr(Pat), Vmap, Smap, Seen, Ctx)
                                end;
                                false -> case maps:is_key(Hd, Smap) of
                                    true -> Nf_1 = xan_proper_list_len(al_at(maps:get(Hd, Smap, nil), 1)),
                                    case (not (xan_proper_list_len(al_cdr(Pat)) =:= Nf_1)) of
                                        true -> [nil | ("Match error: struct '" ++ al_str(Hd) ++ "' expects " ++ al_str(Nf_1) ++ " fields in " ++ Ctx)];
                                        false -> xan_pat_collect_vars_list(al_cdr(Pat), Vmap, Smap, Seen, Ctx)
                                    end;
                                    false -> [nil | ("Match error: unknown pattern constructor '" ++ al_str(Hd) ++ "' in " ++ Ctx)]
                                end
                            end
                        end
                    end
                end;
                false -> xan_err_cat("Match error: invalid pattern in ", Ctx)
            end
        end
    end.

%% Validate a sequence of nested match sub-patterns while accumulating bound variables.
xan_pat_collect_vars_list(Ps, Vmap, Smap, Seen, Ctx) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [true | Seen];
        false -> xan_let_ok((r(xan_pat_collect_vars(al_car(Ps), Vmap, Smap, Seen, Ctx)))(), xan_pat_collect_vars_list(al_cdr(Ps), Vmap, Smap, r, Ctx))
    end.

%% Check that every key in a list is present in a comparison map.
% -spec xan_map_same_keys_loop(list(K), #{K => V}) -> boolean().
xan_map_same_keys_loop(Ks, M2) ->
    xan_list_all_p(fun(X) -> maps:is_key(X, M2) end, Ks).

%% Extract the list of variables bound by a match pattern (excluding wildcards, literals, and nullary ADTs).
xan_pat_var_list(Pat, Vmap, Acc) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse (Pat =:= true) orelse is_number(Pat) orelse is_list(Pat)) of
        true -> Acc;
        false -> case is_atom(Pat) of
            true -> case ((Pat =:= '_') orelse (maps:is_key(Pat, Vmap) andalso al_null(al_at(maps:get(Pat, Vmap, nil), 2)))) of
                true -> Acc;
                false -> [Pat | Acc]
            end;
            false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat)) andalso is_atom(al_car(Pat))) of
                true -> case ((al_car(Pat) =:= quote) orelse (al_car(Pat) =:= '__xa_vec_lit') orelse (al_car(Pat) =:= '__xan_float')) of
                    true -> Acc;
                    false -> case (al_car(Pat) =:= 'or') of
                        true -> case al_pairp(al_cdr(Pat)) of
                            true -> xan_pat_var_list(al_car(al_cdr(Pat)), Vmap, Acc);
                            false -> Acc
                        end;
                        false -> xan_pat_var_list_loop(al_cdr(Pat), Vmap, Acc)
                    end
                end;
                false -> Acc
            end
        end
    end.

%% Collect pattern-bound variables across a list of sub-patterns.
xan_pat_var_list_loop(Ps, Vmap, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> xan_pat_var_list_loop(al_cdr(Ps), Vmap, xan_pat_var_list(al_car(Ps), Vmap, Acc))
    end.

%% Verify that every branch of an (or ...) pattern binds the exact same set of pattern variables.
xan_pat_check_or_alts(Alts, Vmap, Smap, OuterSeen, Ctx, RefInfo) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true ->
            [true | case (RefInfo =:= nil orelse RefInfo =:= []) of
    true -> OuterSeen;
    false -> al_cdr(RefInfo)
end];
        false ->
            xan_let_ok((r(xan_pat_collect_vars(al_car(Alts), Vmap, Smap, OuterSeen, Ctx)))(), begin
    AltVars = xan_pat_var_list(al_car(Alts), Vmap, nil),
    AltMap = r,
    case (RefInfo =:= nil orelse RefInfo =:= []) of
        true -> xan_pat_check_or_alts(al_cdr(Alts), Vmap, Smap, OuterSeen, Ctx, [AltVars | AltMap]);
        false ->
            RefVars = al_car(RefInfo),
            RefMap = al_cdr(RefInfo),
            case (al_truthy(xan_map_same_keys_loop(RefVars, AltMap)) andalso al_truthy(xan_map_same_keys_loop(AltVars, RefMap))) of
                true -> xan_pat_check_or_alts(al_cdr(Alts), Vmap, Smap, OuterSeen, Ctx, RefInfo);
                false -> [nil | ("Match error: (or ...) alternatives bind different variables in " ++ Ctx)]
            end
    end
end)
    end.

%% Return true if a match pattern always succeeds (wildcard or a variable that is not a nullary ADT constructor).
xan_pat_irrefutable_p(Pat, Vmap) ->
    case (Pat =:= '_') of
        true -> true;
        false -> case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (not (Pat =:= true))) of
            true -> (not (maps:is_key(Pat, Vmap) andalso al_null(al_at(maps:get(Pat, Vmap, nil), 2))));
            false -> nil
        end
    end.

%% Return the owning ADT name if a pattern matches a declared ADT constructor, else nil.
xan_pat_adt_type(Pat, Vmap) ->
    case (is_atom(Pat) andalso maps:is_key(Pat, Vmap) andalso al_null(al_at(maps:get(Pat, Vmap, nil), 2))) of
        true -> al_at(maps:get(Pat, Vmap, nil), 0);
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat)) andalso is_atom(al_car(Pat)) andalso maps:is_key(al_car(Pat), Vmap)) of
            true -> al_at(maps:get(al_car(Pat), Vmap, nil), 0);
            false -> nil
        end
    end.

%% Return the constructor name if a pattern unconditionally covers that variant (nullary or all-irrefutable subpats).
xan_pat_top_ctor_covered(Pat, Vmap) ->
    case (is_atom(Pat) andalso maps:is_key(Pat, Vmap) andalso al_null(al_at(maps:get(Pat, Vmap, nil), 2))) of
        true -> Pat;
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat)) andalso is_atom(al_car(Pat)) andalso maps:is_key(al_car(Pat), Vmap)) of
            true -> case al_truthy(xan_all_irref_pats_p(al_cdr(Pat), Vmap)) of
                true -> al_car(Pat);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Check that every sub-pattern in a constructor pattern is irrefutable.
xan_all_irref_pats_p(Ps, Vmap) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_truthy(xan_pat_irrefutable_p(al_car(Ps), Vmap)) of true -> xan_all_irref_pats_p(al_cdr(Ps), Vmap); false -> nil end
    end.

%% Flatten nested (or ...) match patterns into individual (pat has-guard from-or) coverage items.
xan_expand_or_items(Pat, Hasg, FromOr, Acc) ->
    case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat)) andalso (al_car(Pat) =:= 'or')) of
        true -> xan_expand_or_alts(al_cdr(Pat), Hasg, Acc);
        false -> [al_vec([Pat, Hasg, FromOr]) | Acc]
    end.

%% Flatten each alternative of an (or ...) pattern into the coverage item list.
xan_expand_or_alts(Alts, Hasg, Acc) ->
    case (Alts =:= nil orelse Alts =:= []) of
        true -> Acc;
        false -> xan_expand_or_alts(al_cdr(Alts), Hasg, xan_expand_or_items(al_car(Alts), Hasg, true, Acc))
    end.

%% Expand all clauses of a match expression into a flat list of coverage items for exhaustiveness checking.
xan_expand_match_clauses(Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Sr = xan_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sr, 0)) of
                true -> [nil | "Match error: malformed match clause"];
                false -> xan_expand_match_clauses(al_cdr(Cls), xan_expand_or_items(al_at(Sr, 1), al_at(Sr, 2), nil, Acc))
            end
    end.

%% Return true if every variant of an ADT is present in the covered-variant map.
xan_all_variants_cov_p(Vlist, CovMap) ->
    case (Vlist =:= nil orelse Vlist =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(al_car(Vlist)), CovMap) of
            true -> xan_all_variants_cov_p(al_cdr(Vlist), CovMap);
            false -> nil
        end
    end.

%% Return true if any pattern item in a match expression references an ADT constructor.
xan_items_has_adt_p(Items, Vmap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false -> case (not al_null(xan_pat_adt_type(al_at(al_car(Items), 0), Vmap))) of
            true -> true;
            false -> xan_items_has_adt_p(al_cdr(Items), Vmap)
        end
    end.

%% Classify a literal match pattern as 'bool_true (t/'t), 'bool_false (nil/'nil), or nil.
xan_pat_bool_lit(Pat) ->
    case (Pat =:= true) of
        true -> bool_true;
        false -> case (Pat =:= nil orelse Pat =:= []) of
            true -> bool_false;
            false -> case ((is_list(Pat) andalso Pat =/= []) andalso (xan_proper_list_len(Pat) =:= 2) andalso (al_car(Pat) =:= quote)) of
                true -> case (al_car(al_cdr(Pat)) =:= true) of
                    true -> bool_true;
                    false -> case al_null(al_car(al_cdr(Pat))) of
                        true -> bool_false;
                        false -> nil
                    end
                end;
                false -> nil
            end
        end
    end.

%% Recursive nested-ADT exhaustiveness checker over unguarded pattern matrix
%% Filter expanded match coverage items down to unguarded patterns for nested-ADT exhaustiveness analysis.
xan_unguarded_pats(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Items),
            case al_truthy(al_at(It, 1)) of
                true -> xan_unguarded_pats(al_cdr(Items), Acc);
                false -> xan_unguarded_pats(al_cdr(Items), [al_at(It, 0) | Acc])
            end
    end.

%% Recursively verify whether a column of unguarded patterns exhausts an ADT (up to nesting depth 12).
xan_pat_list_exhaustive_p(Pats, Dmap, Vmap, Depth) ->
    case ((Depth > 12) orelse (Pats =:= nil orelse Pats =:= [])) of
        true -> nil;
        false -> case al_truthy(xan_any_irref_in_pats_p(Pats, Vmap, (Depth =:= 0))) of
            true -> true;
            false -> Dname = xan_first_adt_in_pats(Pats, Vmap),
            case ((Dname =:= nil orelse Dname =:= []) orelse (not maps:is_key(Dname, Dmap))) of
                true -> nil;
                false -> xan_all_variants_nested_cov_p(al_at(maps:get(Dname, Dmap, nil), 1), Pats, Dmap, Vmap, Depth)
            end
        end
    end.

%% Return true if any pattern in a column is irrefutable (or top-level t wildcard).
xan_any_irref_in_pats_p(Pats, Vmap, AllowTWild) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> nil;
        false ->
            P = al_car(Pats),
            case (al_truthy(xan_pat_irrefutable_p(P, Vmap)) orelse (al_truthy(AllowTWild) andalso (P =:= true))) of
                true -> true;
                false -> xan_any_irref_in_pats_p(al_cdr(Pats), Vmap, AllowTWild)
            end
    end.

%% Find the first ADT type referenced in a pattern column to split nested exhaustiveness by constructor.
xan_first_adt_in_pats(Pats, Vmap) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> nil;
        false ->
            A = xan_pat_adt_type(al_car(Pats), Vmap),
            case (not (A =:= nil orelse A =:= [])) of
                true -> A;
                false -> xan_first_adt_in_pats(al_cdr(Pats), Vmap)
            end
    end.

%% Specialize a pattern column to the sub-pattern rows matching one ADT variant constructor.
xan_collect_ctor_subpats(Vn, Nf, Pats, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Pats),
            case ((Nf =:= 0) andalso (P =:= Vn)) of
                true -> xan_collect_ctor_subpats(Vn, Nf, al_cdr(Pats), [nil | Acc]);
                false -> case ((is_list(P) andalso P =/= []) andalso (al_car(P) =:= Vn) andalso (xan_proper_list_len(al_cdr(P)) =:= Nf)) of
                    true -> xan_collect_ctor_subpats(Vn, Nf, al_cdr(Pats), [al_cdr(P) | Acc]);
                    false -> xan_collect_ctor_subpats(Vn, Nf, al_cdr(Pats), Acc)
                end
            end
    end.

%% Check whether specialized sub-pattern rows for one ADT constructor are exhaustive.
xan_subpat_rows_exhaustive_p(Rows, Dmap, Vmap, Depth) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> nil;
        false -> case al_null(al_car(Rows)) of
            true -> true;
            false -> case al_null(al_cdr(al_car(Rows))) of
                true -> xan_pat_list_exhaustive_p(xan_map_car(Rows, nil), Dmap, Vmap, al_wrap((Depth + 1)));
                false -> xan_any_all_irref_row_p(Rows, Vmap)
            end
        end
    end.

%% Extract the first element from each sub-pattern row for single-field nested ADT recursion.
xan_map_car(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xan_map_car(al_cdr(Xs), [al_car(al_car(Xs)) | Acc])
    end.

%% Check whether at least one multi-field constructor row has exclusively irrefutable field patterns.
xan_any_all_irref_row_p(Rows, Vmap) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> nil;
        false -> case al_truthy(xan_all_irref_pats_p(al_car(Rows), Vmap)) of
            true -> true;
            false -> xan_any_all_irref_row_p(al_cdr(Rows), Vmap)
        end
    end.

%% Verify that every variant of an ADT has exhaustive specialized sub-pattern rows.
xan_all_variants_nested_cov_p(Vlist, Pats, Dmap, Vmap, Depth) ->
    case (Vlist =:= nil orelse Vlist =:= []) of
        true -> true;
        false ->
            V = al_car(Vlist),
            Vn = al_car(V),
            Nf = xan_proper_list_len(al_cdr(V)),
            Rows = xan_collect_ctor_subpats(Vn, Nf, Pats, nil),
            case al_truthy(xan_subpat_rows_exhaustive_p(Rows, Dmap, Vmap, Depth)) of
                true -> xan_all_variants_nested_cov_p(al_cdr(Vlist), Pats, Dmap, Vmap, Depth);
                false -> nil
            end
    end.

%% Entrypoint for static match exhaustiveness auditing over ADT, Bool, and guarded match arms.
xan_check_match_exhaust(Items, HasAdt, CovWild, UngBt, UngBf, SawGuard, PrevCov, AdtTy, MixedAdt, UngAdts, OnlyBool, Dmap, Vmap, Ctx) ->
    xan_check_match_exhaust_loop(Items, Items, HasAdt, CovWild, UngBt, UngBf, SawGuard, PrevCov, AdtTy, MixedAdt, UngAdts, OnlyBool, Dmap, Vmap, Ctx).

%% Walk expanded match items enforcing guard fallbacks, forbidding t in (or ...), and checking ADT/Bool coverage.
xan_check_match_exhaust_loop(AllItems, Items, HasAdt, CovWild, UngBt, UngBf, SawGuard, PrevCov, AdtTy, MixedAdt, UngAdts, OnlyBool, Dmap, Vmap, Ctx) ->
    case (Items =:= nil orelse Items =:= []) of
        true ->
            AdtCov = case (not (AdtTy =:= nil orelse AdtTy =:= [])) of true -> case (not al_truthy(MixedAdt)) of true -> case maps:is_key(AdtTy, Dmap) of true -> case xan_all_variants_cov_p(al_at(maps:get(AdtTy, Dmap, nil), 1), UngAdts) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xan_pat_list_exhaustive_p(xan_unguarded_pats(AllItems, nil), Dmap, Vmap, 0) end; false -> nil end; false -> nil end; false -> nil end,
            BoolCov = case al_truthy(OnlyBool) of true -> case al_truthy(UngBt) of true -> UngBf; false -> nil end; false -> nil end,
            case (al_truthy(SawGuard) andalso (not al_truthy(CovWild)) andalso (not al_truthy(AdtCov)) andalso (not al_truthy(BoolCov))) of
                true -> [nil | ("Match error in " ++ Ctx ++ ": non-exhaustive match (guarded arm requires unguarded fallback)")];
                false -> case (al_truthy(HasAdt) andalso (not al_truthy(CovWild)) andalso (not al_truthy(AdtCov))) of
                    true -> [nil | ("Match error in " ++ Ctx ++ ": non-exhaustive ADT match")];
                    false -> case (al_truthy(OnlyBool) andalso (al_truthy(UngBt) orelse al_truthy(UngBf)) andalso (not al_truthy(CovWild)) andalso (not al_truthy(BoolCov))) of
                        true -> [nil | ("Match error in " ++ Ctx ++ ": non-exhaustive Bool match")];
                        false -> [true]
                    end
                end
            end;
        false ->
            It = al_car(Items),
            Pat = al_at(It, 0),
            Hasg = al_at(It, 1),
            FromOr = al_at(It, 2),
            IsOrTe = case al_truthy(FromOr) of true -> (Pat =:= true); false -> nil end,
            case (al_truthy(HasAdt) andalso al_truthy(IsOrTe)) of
                true -> [nil | ("Match error in " ++ Ctx ++ ": t inside (or ...) is not an ADT wildcard")];
                false ->
                    IsLast = al_null(al_cdr(Items)),
                    Irref = case al_truthy(IsOrTe) of
                        true -> nil;
                        false -> xan_pat_irrefutable_p(Pat, Vmap)
                    end,
                    Atp = xan_pat_adt_type(Pat, Vmap),
                    Nadt = case (AdtTy =:= nil orelse AdtTy =:= []) of
                        true -> Atp;
                        false -> AdtTy
                    end,
                    Nmixed = case MixedAdt of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> ((not (AdtTy =:= nil orelse AdtTy =:= [])) andalso (not (Atp =:= nil orelse Atp =:= [])) andalso (not (AdtTy =:= Atp))) end,
                    AdtDone = case (not (Nadt =:= nil orelse Nadt =:= [])) of true -> case (not al_truthy(Nmixed)) of true -> case maps:is_key(Nadt, Dmap) of true -> xan_all_variants_cov_p(al_at(maps:get(Nadt, Dmap, nil), 1), UngAdts); false -> nil end; false -> nil end; false -> nil end,
                    NowPrev = case PrevCov of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case CovWild of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case AdtDone of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case al_truthy(OnlyBool) of true -> case al_truthy(UngBt) of true -> UngBf; false -> nil end; false -> nil end end end end,
                    case al_truthy(Hasg) of
                        true ->
                            case (al_truthy(IsLast) andalso (not al_truthy(NowPrev))) of
                                true -> [nil | ("Match error in " ++ Ctx ++ ": non-exhaustive match (guarded arm requires unguarded fallback)")];
                                false ->
                                    Nb = case al_truthy(OnlyBool) of true -> case Irref of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> (not al_null(xan_pat_bool_lit(Pat))) end; false -> nil end,
                                    xan_check_match_exhaust_loop(AllItems, al_cdr(Items), HasAdt, CovWild, UngBt, UngBf, true, NowPrev, Nadt, Nmixed, UngAdts, Nb, Dmap, Vmap, Ctx)
                            end;
                        false ->
                            IsWc = case Irref of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> case al_truthy(HasAdt) of true -> ((not al_truthy(FromOr)) andalso (Pat =:= true)); false -> nil end end,
                            Bl = xan_pat_bool_lit(Pat),
                            Nbt = case UngBt of AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8; _ -> (Bl =:= bool_true) end,
                            Nbf = case UngBf of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> (Bl =:= bool_false) end,
                            Cv = xan_pat_top_ctor_covered(Pat, Vmap),
                            Nuadts = case (Cv =:= nil orelse Cv =:= []) of
                                true -> UngAdts;
                                false -> al_put(UngAdts, Cv, true)
                            end,
                            Nb_1 = case al_truthy(OnlyBool) of true -> case IsWc of AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10; _ -> (not (Bl =:= nil orelse Bl =:= [])) end; false -> nil end,
                            xan_check_match_exhaust_loop(AllItems, al_cdr(Items), HasAdt, case CovWild of AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11; _ -> IsWc end, Nbt, Nbf, SawGuard, NowPrev, Nadt, Nmixed, Nuadts, Nb_1, Dmap, Vmap, Ctx)
                    end
            end
    end.

%% Pure expression auditor: purity, value leaks, binder uniqueness, builtin head shadow, match exhaustiveness
%% Audit let/par-let/let* bindings for purity, well-formedness, and duplicate parallel binders.
xan_audit_let_binds(Binds, Bnd, SeqP, Seen, Ctx, Allowed, Effects, Dmap, Smap, Vmap) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> [true | Bnd];
        false -> case (not (is_list(Binds) andalso Binds =/= [])) of
            true -> xan_err_cat("Malformed let bindings in ", Ctx);
            false -> B = al_car(Binds),
            case (not ((is_list(B) andalso B =/= []) andalso (xan_proper_list_len(B) =:= 2) andalso is_atom(al_car(B)) andalso (not al_null(al_car(B))) andalso (not (al_car(B) =:= true)))) of
                true -> xan_err_cat("Malformed let binding in ", Ctx);
                false ->
                    Nm = al_car(B),
                    case ((not al_truthy(SeqP)) andalso maps:is_key(Nm, Seen)) of
                        true -> [nil | ("Duplicate binder '" ++ al_str(Nm) ++ "' in parallel let/par-let in " ++ Ctx)];
                        false ->
                            xan_let_ok((vr(xan_audit_expr(al_car(al_cdr(B)), case al_truthy(SeqP) of
    true -> Bnd;
    false -> Bnd
end, Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(), begin
    Nbnd = al_put(Bnd, Nm, true),
    case al_truthy(SeqP) of
        true -> xan_audit_let_binds(al_cdr(Binds), Nbnd, true, Seen, Ctx, Allowed, Effects, Dmap, Smap, Vmap);
        false -> xan_let_ok((rr(xan_audit_let_binds(al_cdr(Binds), Bnd, nil, al_put(Seen, Nm, true), Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(), [true | al_put(rr, Nm, true)])
    end
end)
                    end
            end
        end
    end.

%% Run the static purity, hygiene, and exhaustiveness audit over every expression in a list.
xan_audit_expr_list(Xs, Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [true];
        false -> xan_let_ok((r(xan_audit_expr(al_car(Xs), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(), xan_audit_expr_list(al_cdr(Xs), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap))
    end.

%% Audit cond clauses, rejecting unbound 'else (Alien cond uses t) and auditing tests/bodies.
xan_audit_cond_clauses(Cls, Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl)) andalso (xan_proper_list_len(Cl) >= 2))) of
                true -> xan_err_cat("Malformed cond clause in ", Ctx);
                false -> case ((al_car(Cl) =:= 'else') andalso (not maps:is_key('else', Bnd))) of
                    true -> [nil | ("Invalid cond clause in " ++ Ctx ++ ": cond uses t, not unbound else")];
                    false -> xan_let_ok((r(xan_audit_expr_list(Cl, Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(), xan_audit_cond_clauses(al_cdr(Cls), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap))
                end
            end
    end.

%% Audit case branch bodies for purity and hygiene.
xan_audit_case_clauses(Cls, Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl)) andalso (xan_proper_list_len(Cl) >= 2))) of
                true -> xan_err_cat("Malformed case clause in ", Ctx);
                false -> xan_let_ok((r(xan_audit_expr_list(al_cdr(Cl), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(), xan_audit_case_clauses(al_cdr(Cls), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap))
            end
    end.

%% Audit match clause patterns, :when guards, and bodies with pattern variables in scope.
xan_audit_match_clauses(Cls, Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false ->
            Sr = xan_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sr, 0)) of
                true -> xan_err_cat("Match error: malformed match clause in ", Ctx);
                false ->
                    xan_let_ok((pr(xan_pat_collect_vars(al_at(Sr, 1), Vmap, Smap, #{}, Ctx)))(), begin
    Pvars = xan_pat_var_list(al_at(Sr, 1), Vmap, nil),
    Abnd = xan_mod_bind_syms(Pvars, Bnd),
    xan_let_ok((gr(case al_truthy(al_at(Sr, 2)) of
    true -> xan_audit_expr(al_at(Sr, 3), Abnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap);
    false -> [true]
end))(br(xan_audit_expr_list(al_at(Sr, 4), Abnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap))), xan_audit_match_clauses(al_cdr(Cls), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap))
end)
            end
    end.

%% Static purity and hygiene auditor rejecting impure ops, effectful/special value leaks, local-var calls, and non-exhaustive matches.
xan_audit_expr(Expr, Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap) ->
    case (is_tuple(Expr) andalso element(1, Expr) =:= al_vec) of
        true -> [true];
        false -> case (not (is_list(Expr) andalso Expr =/= [])) of
            true -> case (is_atom(Expr) andalso (not (Expr =:= nil orelse Expr =:= [])) andalso (not (Expr =:= true)) andalso (not maps:is_key(Expr, Bnd))) of
                true ->
                    case (al_truthy(xan_impure_op_p(Expr)) orelse maps:is_key(Expr, Effects)) of
                        true -> [nil | ("Purity violation in " ++ Ctx ++ ": effectful op/function cannot be used as value: " ++ al_str(Expr))];
                        false -> case al_truthy(xan_special_head_p(Expr)) of
                            true -> [nil | ("Purity violation in " ++ Ctx ++ ": special form cannot be used as bare value: " ++ al_str(Expr))];
                            false -> case (maps:is_key(Expr, Vmap) orelse maps:is_key(Expr, Allowed)) of
                                true -> [true];
                                false -> [true]
                            end
                        end
                    end;
                false -> [true]
            end;
            false -> case (not al_truthy(xan_proper_list_p(Expr))) of
                true -> xan_err_cat("Improper call form in ", Ctx);
                false -> Hd = al_car(Expr),
                case (not is_atom(Hd)) of
                    true -> [nil | ("Purity violation in " ++ Ctx ++ ": non-symbol call head")];
                    false -> case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float')) of
                        true -> [true];
                        false -> case al_truthy(xan_impure_op_p(Hd)) of
                            true -> [nil | ("Purity violation in " ++ Ctx ++ ": forbidden impure form (" ++ al_str(Hd) ++ " ...)")];
                            false -> case maps:is_key(Hd, Bnd) of
                                true -> [nil | ("Hygiene violation in " ++ Ctx ++ ": cannot call local variable '" ++ al_str(Hd) ++ "' in call-head position")];
                                false -> case ((Hd =:= 'let') orelse (Hd =:= 'par-let') orelse (Hd =:= 'let*')) of
                                    true -> case (xan_proper_list_len(Expr) < 3) of
                                        true -> [nil | ("Malformed " ++ al_str(Hd) ++ " in " ++ Ctx)];
                                        false -> xan_let_ok((br(xan_audit_let_binds(al_car(al_cdr(Expr)), Bnd, (Hd =:= 'let*'), #{}, Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(), xan_audit_expr_list(al_cdr(al_cdr(Expr)), br, Ctx, Allowed, Effects, Dmap, Smap, Vmap))
                                    end;
                                    false -> case ((Hd =:= bind) orelse (Hd =:= 'mv-let')) of
                                        true -> case ((xan_proper_list_len(Expr) < 4) orelse (not al_truthy(xan_proper_list_p(al_car(al_cdr(Expr)))))) of
                                            true -> [nil | ("Malformed " ++ al_str(Hd) ++ " in " ++ Ctx)];
                                            false ->
                                                xan_let_ok((uchk(xan_check_unique_syms(al_car(al_cdr(Expr)), #{}, (al_str(Hd) ++ " in " ++ Ctx))))(), begin
    Prod = al_nth(2, Expr),
    xan_let_ok((pr(case ((is_list(Prod) andalso Prod =/= []) andalso (al_car(Prod) =:= values) andalso al_truthy(xan_proper_list_p(Prod))) of
    true -> xan_audit_expr_list(al_cdr(Prod), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap);
    false -> xan_audit_expr(Prod, Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap)
end))(), begin
    Nbnd = xan_mod_bind_syms(al_car(al_cdr(Expr)), Bnd),
    xan_audit_expr_list(al_cdr(al_cdr(al_cdr(Expr))), Nbnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap)
end)
end)
                                        end;
                                        false -> case ((Hd =:= values) andalso (not (xan_proper_list_len(al_cdr(Expr)) =:= 1))) of
                                            true -> [nil | ("Unsupported in verified model in " ++ Ctx ++ ": multi-arg (values ...) only allowed as bind/mv-let producer")];
                                            false -> case (Hd =:= 'cond') of
                                                true -> xan_audit_cond_clauses(al_cdr(Expr), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap);
                                                false -> case (Hd =:= 'case') of
                                                    true -> case (xan_proper_list_len(Expr) < 2) of
                                                        true -> xan_err_cat("Malformed case in ", Ctx);
                                                        false -> xan_let_ok((sr(xan_audit_expr(al_car(al_cdr(Expr)), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(), xan_audit_case_clauses(al_cdr(al_cdr(Expr)), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap))
                                                    end;
                                                    false -> case (Hd =:= match) of
                                                        true -> case (xan_proper_list_len(Expr) < 2) of
                                                            true -> xan_err_cat("Malformed match in ", Ctx);
                                                            false ->
                                                                xan_let_ok((sr(xan_audit_expr(al_car(al_cdr(Expr)), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap)))(items(xan_expand_match_clauses(al_cdr(al_cdr(Expr)), nil))), begin
    HasAdt = xan_items_has_adt_p(items, Vmap),
    xan_let_ok((exr(xan_check_match_exhaust(items, HasAdt, nil, nil, nil, nil, nil, nil, nil, #{}, true, Dmap, Vmap, Ctx)))(), xan_audit_match_clauses(al_cdr(al_cdr(Expr)), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap))
end)
                                                        end;
                                                        false -> case maps:is_key(Hd, Effects) of
                                                            true -> [nil | ("Purity violation in " ++ Ctx ++ ": pure code cannot call effectful function " ++ al_str(Hd))];
                                                            false -> case (al_truthy(xan_pure_special_p(Hd)) orelse al_truthy(xan_pure_builtin_p(Hd)) orelse maps:is_key(Hd, Allowed)) of
                                                                true -> xan_audit_expr_list(al_cdr(Expr), Bnd, Ctx, Allowed, Effects, Dmap, Smap, Vmap);
                                                                false -> [nil | ("Purity/verification error in " ++ Ctx ++ ": disallowed or unknown op (" ++ al_str(Hd) ++ " ...)")]
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Call Graph & Recursion / Mutual-Cycle Analysis
%% Collect user-defined function calls within an expression for call-graph and recursion analysis.
xan_collect_calls_expr(Expr, Fnmap, Bnd, Acc) ->
    case (not (is_list(Expr) andalso Expr =/= [])) of
        true -> Acc;
        false -> case (not al_truthy(xan_proper_list_p(Expr))) of
            true -> Acc;
            false -> Hd = al_car(Expr),
            case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit') orelse (Hd =:= '__xan_float')) of
                true -> Acc;
                false -> case ((Hd =:= 'let') orelse (Hd =:= 'par-let') orelse (Hd =:= 'let*')) of
                    true -> Bs = al_car(al_cdr(Expr)),
                    A1 = xan_collect_calls_binds(Bs, Fnmap, Bnd, (Hd =:= 'let*'), Acc),
                    Nb = xan_bind_let_names(Bs, Bnd),
                    xan_collect_calls_list(al_cdr(al_cdr(Expr)), Fnmap, Nb, A1);
                    false -> case ((Hd =:= bind) orelse (Hd =:= 'mv-let')) of
                        true -> A1_1 = xan_collect_calls_expr(al_nth(2, Expr), Fnmap, Bnd, Acc),
                        Nb_1 = xan_mod_bind_syms(al_car(al_cdr(Expr)), Bnd),
                        xan_collect_calls_list(al_cdr(al_cdr(al_cdr(Expr))), Fnmap, Nb_1, A1_1);
                        false -> case (Hd =:= 'cond') of
                            true -> xan_collect_calls_cond(al_cdr(Expr), Fnmap, Bnd, Acc);
                            false -> case (Hd =:= 'case') of
                                true -> xan_collect_calls_case(al_cdr(al_cdr(Expr)), Fnmap, Bnd, xan_collect_calls_expr(al_car(al_cdr(Expr)), Fnmap, Bnd, Acc));
                                false -> case (Hd =:= match) of
                                    true -> xan_collect_calls_match(al_cdr(al_cdr(Expr)), Fnmap, Bnd, xan_collect_calls_expr(al_car(al_cdr(Expr)), Fnmap, Bnd, Acc));
                                    false -> A1_2 = case (is_atom(Hd) andalso (not maps:is_key(Hd, Bnd)) andalso maps:is_key(Hd, Fnmap)) of
                                        true -> [Hd | Acc];
                                        false -> Acc
                                    end,
                                    xan_collect_calls_list(al_cdr(Expr), Fnmap, Bnd, A1_2)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Add all variable names from a let binding list into the lexical shadow map during call collection.
xan_bind_let_names(Bs, Bnd) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Bnd;
        false -> xan_bind_let_names(al_cdr(Bs), al_put(Bnd, al_car(al_car(Bs)), true))
    end.

%% Collect user function calls inside let/let*/par-let binding RHS expressions.
xan_collect_calls_binds(Bs, Fnmap, Bnd, SeqP, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false ->
            B = al_car(Bs),
            A1 = xan_collect_calls_expr(al_car(al_cdr(B)), Fnmap, Bnd, Acc),
            Nb = case al_truthy(SeqP) of
                true -> al_put(Bnd, al_car(B), true);
                false -> Bnd
            end,
            xan_collect_calls_binds(al_cdr(Bs), Fnmap, Nb, SeqP, A1)
    end.

%% Collect user function calls across a list of expressions.
xan_collect_calls_list(Xs, Fnmap, Bnd, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xan_collect_calls_list(al_cdr(Xs), Fnmap, Bnd, xan_collect_calls_expr(al_car(Xs), Fnmap, Bnd, Acc))
    end.

%% Collect user function calls across all cond clause tests and bodies.
xan_collect_calls_cond(Cls, Fnmap, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> xan_collect_calls_cond(al_cdr(Cls), Fnmap, Bnd, xan_collect_calls_list(al_car(Cls), Fnmap, Bnd, Acc))
    end.

%% Collect user function calls across all case branch bodies.
xan_collect_calls_case(Cls, Fnmap, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false -> xan_collect_calls_case(al_cdr(Cls), Fnmap, Bnd, xan_collect_calls_list(al_cdr(al_car(Cls)), Fnmap, Bnd, Acc))
    end.

%% Collect user function calls across match :when guards and bodies.
xan_collect_calls_match(Cls, Fnmap, Bnd, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Acc;
        false ->
            Sr = xan_split_match_clause(al_car(Cls)),
            _Th1 = case al_truthy(al_at(Sr, 2)) of
                true -> xan_collect_calls_expr(al_at(Sr, 3), Fnmap, Bnd, Acc);
                false -> Acc
            end,
            _Th2 = xan_collect_calls_list(al_at(Sr, 4), Fnmap, Bnd, _Th1),
            xan_collect_calls_match(al_cdr(Cls), Fnmap, Bnd, _Th2)
    end.

%% Deduplicate a list of callee symbols while preserving order.
xan_dedup_syms(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(al_car(Xs), Seen) of
            true -> xan_dedup_syms(al_cdr(Xs), Seen, Acc);
            false -> xan_dedup_syms(al_cdr(Xs), al_put(Seen, al_car(Xs), true), [al_car(Xs) | Acc])
        end
    end.

%% The purity audit already rejected calls from pure functions into effectful
%% functions. Verification also skips effectful bodies, so their edges cannot
%% affect pure recursion or contract checks.
xan_build_cg(Defuns, Fnmap, Cg) ->
    case (Defuns =:= nil orelse Defuns =:= []) of
        true -> Cg;
        false ->
            D = al_car(Defuns),
            case (al_at(D, 4) =:= effect) of
                true -> xan_build_cg(al_cdr(Defuns), Fnmap, Cg);
                false ->
                    Nm = al_at(D, 0),
                    Bnd = xan_mod_bind_syms(al_at(D, 1), #{}),
                    Reqs = al_at(D, 6),
                    Ens = al_at(D, 7),
                    Decs = al_at(D, 8),
                    C0 = xan_collect_calls_list(al_at(D, 9), Fnmap, Bnd, nil),
                    C1 = case (Reqs =:= nil orelse Reqs =:= []) of
                        true -> C0;
                        false -> xan_collect_calls_list(Reqs, Fnmap, Bnd, C0)
                    end,
                    C2 = case (Ens =:= nil orelse Ens =:= []) of
                        true -> C1;
                        false -> xan_collect_calls_list(Ens, Fnmap, al_put(Bnd, result, true), C1)
                    end,
                    C3 = case (Decs =:= nil orelse Decs =:= []) of
                        true -> C2;
                        false -> xan_collect_calls_list(Decs, Fnmap, Bnd, C2)
                    end,
                    Cs = case al_null(al_cdr(C3)) of
                        true -> C3;
                        false -> xan_dedup_syms(C3, #{}, nil)
                    end,
                    xan_build_cg(al_cdr(Defuns), Fnmap, case (Cs =:= nil orelse Cs =:= []) of
    true -> Cg;
    false -> al_put(Cg, Nm, Cs)
end)
            end
    end.

%% Gabow's path-based SCC pass uses an explicit DFS stack with pending
%% edge lists and function-name finish markers. The active path holds vertices
%% awaiting a component and candidates holds possible component roots.
xan_cg_trim_roots(Candidates, Preorder) ->
    case (cdar(Candidates) > Preorder) of
        true -> xan_cg_trim_roots(al_cdr(Candidates), Preorder);
        false -> Candidates
    end.

%% Pop an entire multi-node SCC off Gabow's active stack and classify every member as 'mutual.
xan_cg_close(Active, Root, Seen) ->
    Fn = caar(Active),
    Rest = al_cdr(Active),
    NewSeen = al_put(Seen, Fn, mutual),
    case (Fn =:= Root) of
        true -> [Rest | NewSeen];
        false -> xan_cg_close(Rest, Root, NewSeen)
    end.

%% Skip Gabow DFS when a function's outgoing edges all point to leaf functions with no outgoing edges.
xan_cg_nonterminal_edge_p(Edges, Cg) ->
    case (not (Edges =:= nil orelse Edges =:= [])) of true -> case maps:is_key(al_car(Edges), Cg) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xan_cg_nonterminal_edge_p(al_cdr(Edges), Cg) end; false -> nil end.

%% A positive preorder is live only within this scan. Finished vertices
%% remain memoized as 'acyclic, 'self, or 'mutual for subsequent roots.
xan_cg_scan(Stack, Cg, Seen, Active, Candidates, Preorder) ->
    case (Stack =:= nil orelse Stack =:= []) of
        true -> Seen;
        false -> case al_null(al_car(Stack)) of
            true -> xan_cg_scan(al_cdr(Stack), Cg, Seen, Active, Candidates, Preorder);
            false -> case is_atom(al_car(Stack)) of
                true -> Fn = al_car(Stack),
                case (not (Fn =:= caar(Candidates))) of
                    true -> xan_cg_scan(al_cdr(Stack), Cg, Seen, Active, Candidates, Preorder);
                    false -> case (Fn =:= caar(Active)) of
                        true -> xan_cg_scan(al_cdr(Stack), Cg, al_put(Seen, Fn, case al_truthy(member(Fn, maps:get(Fn, Cg, nil))) of
    true -> self;
    false -> acyclic
end), al_cdr(Active), al_cdr(Candidates), Preorder);
                        false -> Closed = xan_cg_close(Active, Fn, Seen),
                        xan_cg_scan(al_cdr(Stack), Cg, al_cdr(Closed), al_car(Closed), al_cdr(Candidates), Preorder)
                    end
                end;
                false -> Edges = al_car(Stack),
                Fn_1 = al_car(Edges),
                Rest = [al_cdr(Edges) | al_cdr(Stack)],
                Index = maps:get(Fn_1, Seen, nil),
                case is_number(Index) of
                    true -> xan_cg_scan(Rest, Cg, Seen, Active, xan_cg_trim_roots(Candidates, Index), Preorder);
                    false -> case (Index =:= nil orelse Index =:= []) of
                        true -> Outgoing = maps:get(Fn_1, Cg, nil),
                        case (Outgoing =:= nil orelse Outgoing =:= []) of
                            true -> xan_cg_scan(Rest, Cg, Seen, Active, Candidates, Preorder);
                            false ->
                                Entry = [Fn_1 | Preorder],
                                xan_cg_scan([Outgoing | [Fn_1 | Rest]], Cg, al_put(Seen, Fn_1, Preorder), [Entry | Active], [Entry | Candidates], al_wrap((Preorder + 1)))
                        end;
                        false -> xan_cg_scan(Rest, Cg, Seen, Active, Candidates, Preorder)
                    end
                end
            end
        end
    end.

%% Launch Gabow's path-based SCC scan from one unvisited call-graph root function.
xan_cg_scan_root(Fn, Outgoing, Cg, Seen) ->
    case (not al_truthy(xan_cg_nonterminal_edge_p(Outgoing, Cg))) of
        true -> Seen;
        false ->
            Entry = [Fn | 1],
            xan_cg_scan([Outgoing, Fn], Cg, al_put(Seen, Fn, 1), [Entry], [Entry], 2)
    end.

%% Valid typed signatures always have a return annotation. Untyped functions
%% are classified on demand when verification reaches them in source order.
xan_cg_scan_typed(Defuns, Cg, Seen) ->
    case (Defuns =:= nil orelse Defuns =:= []) of
        true -> Seen;
        false ->
            D = al_car(Defuns),
            Fn = al_at(D, 0),
            Next = case ((al_at(D, 4) =:= effect) orelse al_null(al_at(D, 3)) orelse maps:is_key(Fn, Seen)) of
                true -> Seen;
                false -> xan_cg_scan_root(Fn, maps:get(Fn, Cg, nil), Cg, Seen)
            end,
            xan_cg_scan_typed(al_cdr(Defuns), Cg, Next)
    end.

%% Construct a constant linear inequality k <= 0 with empty variable terms.
xan_lin_const(K) ->
    [K].

%% Construct the unit linear expression 1 * x_v <= 0.
xan_lin_var(V) ->
    [0 | [[V | 1]]].

%% Construct the single-term linear expression c * x_v <= 0 (or 0 <= 0 when c = 0).
xan_lin_var_c(V, C) ->
    case (C == 0) of
        true -> [0];
        false -> [0 | [[V | C]]]
    end.

%% Scale every sparse (var . coeff) term by an exact BigInt weight, dropping zeroed terms.
xan_lin_scale_coeffs(Cs, W, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Cs),
            Nc = (al_cdr(P) * W),
            case (Nc == 0) of
                true -> xan_lin_scale_coeffs(al_cdr(Cs), W, Acc);
                false -> xan_lin_scale_coeffs(al_cdr(Cs), W, [[al_car(P) | Nc] | Acc])
            end
    end.

%% Multiply a canonical linear inequality by an exact BigInt scalar.
xan_lin_scale(Lin, W) ->
    case (W == 0) of
        true -> [0];
        false -> [(al_car(Lin) * W) | xan_lin_scale_coeffs(al_cdr(Lin), W, nil)]
    end.

%% Merge two ascending sparse variable-coefficient lists by exact BigInt addition, cancelling zeroes.
xan_lin_merge_coeffs(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xan_rev_append(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xan_rev_append(Acc, A);
            false -> Pa = al_car(A),
            Pb = al_car(B),
            Va = al_car(Pa),
            Vb = al_car(Pb),
            case (Va < Vb) of
                true -> xan_lin_merge_coeffs(al_cdr(A), B, [Pa | Acc]);
                false -> case (Va > Vb) of
                    true -> xan_lin_merge_coeffs(A, al_cdr(B), [Pb | Acc]);
                    false -> Sc = (al_cdr(Pa) + al_cdr(Pb)),
                    case (Sc == 0) of
                        true -> xan_lin_merge_coeffs(al_cdr(A), al_cdr(B), Acc);
                        false -> xan_lin_merge_coeffs(al_cdr(A), al_cdr(B), [[Va | Sc] | Acc])
                    end
                end
            end
        end
    end.

%% Add two canonical linear inequalities using exact BigInt arithmetic.
xan_lin_add(L1, L2) ->
    [(al_car(L1) + al_car(L2)) | xan_lin_merge_coeffs(al_cdr(L1), al_cdr(L2), nil)].

%% Negate a canonical linear form (multiplying constant and all coefficients by -1).
xan_lin_neg(L) ->
    xan_lin_scale(L, -1).

%% Subtract two canonical linear forms (l1 - l2) in exact BigInt arithmetic.
xan_lin_sub(L1, L2) ->
    xan_lin_add(L1, xan_lin_neg(L2)).

%% Return true if a canonical linear inequality is a constant contradiction (c0 <= 0 with c0 > 0).
xan_lin_is_contra_p(L) ->
    (al_null(al_cdr(L)) andalso (al_car(L) > 0)).

%% Return true if a canonical linear inequality is a trivial tautology (c0 <= 0 with c0 <= 0).
xan_lin_is_taut_p(L) ->
    (al_null(al_cdr(L)) andalso (al_car(L) =< 0)).

%% Look up the exact BigInt coefficient of a variable in an ascending sparse coefficient list.
xan_lin_coeff(Cs, V) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> 0;
        false ->
            P = al_car(Cs),
            case (al_car(P) == V) of
                true -> al_cdr(P);
                false -> case (al_car(P) > V) of
                    true -> 0;
                    false -> xan_lin_coeff(al_cdr(Cs), V)
                end
            end
    end.

%% Compute the GCD across all variable coefficients of a linear inequality for Chvatal-Gomory tightening.
xan_lin_coeffs_gcd(Cs, G) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> G;
        false ->
            Ng = xan_gcd(G, al_cdr(al_car(Cs))),
            case (Ng == 1) of
                true -> 1;
                false -> xan_lin_coeffs_gcd(al_cdr(Cs), Ng)
            end
    end.

%% Verify that a positive divisor d evenly divides every variable coefficient of a linear form.
xan_lin_all_div_p(Cs, D) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case (al_mod(al_cdr(al_car(Cs)), D) == 0) of
            true -> xan_lin_all_div_p(al_cdr(Cs), D);
            false -> nil
        end
    end.

%% Divide every variable coefficient by an exact common divisor d.
xan_lin_div_coeffs(Cs, D, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Cs),
            xan_lin_div_coeffs(al_cdr(Cs), D, [[al_car(P) | al_div(al_cdr(P), D)] | Acc])
    end.

%% Exact CG integer division cut: requires d > 0 and d | c_i for all i
xan_lin_cg_div(L, D) ->
    case ((D =< 0) orelse (not al_truthy(xan_lin_all_div_p(al_cdr(L), D)))) of
        true -> nil;
        false -> [xan_ceil_div(al_car(L), D) | xan_lin_div_coeffs(al_cdr(L), D, nil)]
    end.

%% Check structural validity of linear form against terms table (all vars must be int terms)
%% Look up the semantic kind of a term ID in the terms table (mul/fdiv/fmod are always 'int).
xan_term_kind(V, Terms) ->
    case ((not is_number(V)) orelse (not maps:is_key(V, Terms))) of
        true -> nil;
        false ->
            D = maps:get(V, Terms, nil),
            Tag = al_at(D, 0),
            case ((Tag =:= mul) orelse (Tag =:= 'fdiv-c') orelse (Tag =:= 'fmod-c') orelse (Tag =:= fdiv) orelse (Tag =:= fmod)) of
                true -> int;
                false -> case (Tag =:= var) of
                    true -> al_at(D, 2);
                    false -> case (Tag =:= app) of
                        true -> al_at(D, 3);
                        false -> nil
                    end
                end
            end
    end.

%% Return true if a term ID denotes an integer-typed symbolic term.
xan_term_is_int_p(V, Terms) ->
    (xan_term_kind(V, Terms) =:= int).

%% Kernel check verifying sparse coefficients are strictly ascending, non-zero, and reference int terms.
xan_lin_valid_coeffs_p(Cs, Prev, Terms) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> true;
        false -> case (not (is_list(Cs) andalso Cs =/= [])) of
            true -> nil;
            false -> P = al_car(Cs),
            case (not ((is_list(P) andalso P =/= []) andalso is_number(al_car(P)) andalso is_number(al_cdr(P)) andalso (not (al_cdr(P) == 0)) andalso ((Prev =:= nil orelse Prev =:= []) orelse (Prev < al_car(P))) andalso al_truthy(xan_term_is_int_p(al_car(P), Terms)))) of
                true -> nil;
                false -> xan_lin_valid_coeffs_p(al_cdr(Cs), al_car(P), Terms)
            end
        end
    end.

%% Kernel check verifying a linear inequality is canonically well-formed over integer terms.
xan_lin_valid_p(L, Terms) ->
    case (is_list(L) andalso L =/= []) of true -> case is_number(al_car(L)) of true -> xan_lin_valid_coeffs_p(al_cdr(L), nil, Terms); false -> nil end; false -> nil end.

%% Pure lexicographic order on sparse monomials (guarantees multiplicative monotonicity over Z[x]).
xan_mono_cmp(M1, M2) ->
    case ((M1 =:= nil orelse M1 =:= []) andalso (M2 =:= nil orelse M2 =:= [])) of
        true -> 0;
        false -> case (M1 =:= nil orelse M1 =:= []) of
            true -> -1;
            false -> case (M2 =:= nil orelse M2 =:= []) of
                true -> 1;
                false -> P1 = al_car(M1),
                P2 = al_car(M2),
                V1 = al_car(P1),
                V2 = al_car(P2),
                E1 = al_cdr(P1),
                E2 = al_cdr(P2),
                case (V1 < V2) of
                    true -> 1;
                    false -> case (V1 > V2) of
                        true -> -1;
                        false -> case (E1 < E2) of
                            true -> -1;
                            false -> case (E1 > E2) of
                                true -> 1;
                                false -> xan_mono_cmp(al_cdr(M1), al_cdr(M2))
                            end
                        end
                    end
                end
            end
        end
    end.

%% Multiply two canonical sparse monomials by adding exponents of shared variables.
xan_mono_mul(M1, M2, Acc) ->
    case (M1 =:= nil orelse M1 =:= []) of
        true -> xan_rev_append(Acc, M2);
        false -> case (M2 =:= nil orelse M2 =:= []) of
            true -> xan_rev_append(Acc, M1);
            false -> P1 = al_car(M1),
            P2 = al_car(M2),
            V1 = al_car(P1),
            V2 = al_car(P2),
            case (V1 < V2) of
                true -> xan_mono_mul(al_cdr(M1), M2, [P1 | Acc]);
                false -> case (V1 > V2) of
                    true -> xan_mono_mul(M1, al_cdr(M2), [P2 | Acc]);
                    false -> xan_mono_mul(al_cdr(M1), al_cdr(M2), [[V1 | (al_cdr(P1) + al_cdr(P2))] | Acc])
                end
            end
        end
    end.

%% Construct a constant multivariate integer polynomial (nil for 0).
xan_poly_const(K) ->
    case (K == 0) of
        true -> nil;
        false -> [[nil | K]]
    end.

%% Construct a single-variable linear polynomial x_v over Z.
xan_poly_var(V) ->
    [[[[V | 1]] | 1]].

%% Add two canonical lex-sorted multivariate polynomials over Z, cancelling zero terms.
xan_poly_add(P1, P2, Acc) ->
    case (P1 =:= nil orelse P1 =:= []) of
        true -> xan_rev_append(Acc, P2);
        false -> case (P2 =:= nil orelse P2 =:= []) of
            true -> xan_rev_append(Acc, P1);
            false -> T1 = al_car(P1),
            T2 = al_car(P2),
            C = xan_mono_cmp(al_car(T1), al_car(T2)),
            case (C < 0) of
                true -> xan_poly_add(al_cdr(P1), P2, [T1 | Acc]);
                false -> case (C > 0) of
                    true -> xan_poly_add(P1, al_cdr(P2), [T2 | Acc]);
                    false -> Sc = (al_cdr(T1) + al_cdr(T2)),
                    case (Sc == 0) of
                        true -> xan_poly_add(al_cdr(P1), al_cdr(P2), Acc);
                        false -> xan_poly_add(al_cdr(P1), al_cdr(P2), [[al_car(T1) | Sc] | Acc])
                    end
                end
            end
        end
    end.

%% Multiply every term of a multivariate polynomial by an exact BigInt scalar.
xan_poly_scale(P, K, Acc) ->
    case ((K == 0) orelse (P =:= nil orelse P =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            T0 = al_car(P),
            xan_poly_scale(al_cdr(P), K, [[al_car(T0) | (al_cdr(T0) * K)] | Acc])
    end.

%% Negate a multivariate integer polynomial.
xan_poly_neg(P) ->
    xan_poly_scale(P, -1, nil).

%% Subtract two multivariate integer polynomials (p1 - p2).
xan_poly_sub(P1, P2) ->
    xan_poly_add(P1, xan_poly_neg(P2), nil).

%% Multiply a polynomial by a single (monomial, coefficient) term while preserving lex order.
xan_poly_mul_term(M, K, P, Acc) ->
    case (P =:= nil orelse P =:= []) of
        true -> lists:reverse(Acc);
        false ->
            T0 = al_car(P),
            xan_poly_mul_term(M, K, al_cdr(P), [[xan_mono_mul(M, al_car(T0), nil) | (K * al_cdr(T0))] | Acc])
    end.

%% Accumulate partial term products for multivariate polynomial multiplication.
xan_poly_mul_loop(P1, P2, Acc) ->
    case (P1 =:= nil orelse P1 =:= []) of
        true -> Acc;
        false ->
            T0 = al_car(P1),
            Prod = xan_poly_mul_term(al_car(T0), al_cdr(T0), P2, nil),
            xan_poly_mul_loop(al_cdr(P1), P2, xan_poly_add(Acc, Prod, nil))
    end.

%% Multiply two canonical multivariate integer polynomials over Z.
xan_poly_mul(P1, P2) ->
    case ((P1 =:= nil orelse P1 =:= []) orelse (P2 =:= nil orelse P2 =:= [])) of
        true -> nil;
        false -> xan_poly_mul_loop(P1, P2, nil)
    end.

%% Standalone Kernel Check for Pure Ring Polynomial Laws (law / bidi-law / verify-theorem)
%% Kernel check ensuring a polynomial law variable or let binder is a non-reserved symbol.
xan_k_poly_valid_binder_p(S) ->
    (is_atom(S) andalso (not (S =:= nil orelse S =:= [])) andalso (not (S =:= true)) andalso (not al_truthy(xan_reserved_op_p(S)))).

%% Kernel ring evaluator compiling a pure (+, -, *, let, let*, progn) AST into a canonical polynomial over Z.
xan_k_poly_of_ast(Expr, Env) ->
    case is_number(Expr) of
        true -> [true | xan_poly_const(Expr)];
        false -> case is_atom(Expr) of
            true -> case ((not (Expr =:= nil orelse Expr =:= [])) andalso (not (Expr =:= true)) andalso maps:is_key(Expr, Env)) of
                true -> [true | maps:get(Expr, Env, nil)];
                false -> [nil | "unbound variable in polynomial law"]
            end;
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xan_proper_list_p(Expr)) andalso is_atom(al_car(Expr))) of
                true -> Hd = al_car(Expr),
                Args = al_cdr(Expr),
                N = xan_proper_list_len(Args),
                case maps:is_key(Hd, Env) of
                    true -> xan_err_cat("local variable cannot be called in polynomial law: ", al_str(Hd));
                    false -> case (Hd =:= '+') of
                        true -> case (N < 2) of
                            true -> [nil | "bad + arity"];
                            false -> xan_k_poly_fold_add(Args, Env, nil)
                        end;
                        false -> case (Hd =:= '*') of
                            true -> case (N < 2) of
                                true -> [nil | "bad * arity"];
                                false -> xan_k_poly_fold_mul(Args, Env, xan_poly_const(1))
                            end;
                            false -> case (Hd =:= '-') of
                                true -> case (N =:= 1) of
                                    true -> xan_let_ok((r(xan_k_poly_of_ast(al_car(Args), Env)))(), [true | xan_poly_neg(r)]);
                                    false -> case (N >= 2) of
                                        true -> xan_let_ok((r0(xan_k_poly_of_ast(al_car(Args), Env)))(), xan_k_poly_fold_sub(al_cdr(Args), Env, r0));
                                        false -> [nil | "bad - arity"]
                                    end
                                end;
                                false -> case ((Hd =:= 'let') orelse (Hd =:= 'par-let')) of
                                    true -> case ((N < 2) orelse (not al_truthy(xan_proper_list_p(al_car(Args))))) of
                                        true -> [nil | "malformed let in law"];
                                        false -> xan_let_ok((br(xan_k_poly_eval_par_binds(al_car(Args), Env, Env, #{})))(), xan_k_poly_progn(al_cdr(Args), br))
                                    end;
                                    false -> case (Hd =:= 'let*') of
                                        true -> case ((N < 2) orelse (not al_truthy(xan_proper_list_p(al_car(Args))))) of
                                            true -> [nil | "malformed let* in law"];
                                            false -> xan_let_ok((br(xan_k_poly_eval_seq_binds(al_car(Args), Env)))(), xan_k_poly_progn(al_cdr(Args), br))
                                        end;
                                        false -> case ((Hd =:= progn) orelse (Hd =:= 'with-arena')) of
                                            true -> case (Args =:= nil orelse Args =:= []) of
                                                true -> [nil | "empty progn"];
                                                false -> xan_k_poly_progn(Args, Env)
                                            end;
                                            false -> xan_err_cat("non-polynomial op in law: ", al_str(Hd))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> [nil | "non-polynomial expr in law"]
            end
        end
    end.

%% Fold n-ary addition into a canonical polynomial in the kernel ring checker.
xan_k_poly_fold_add(Args, Env, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | Acc];
        false -> xan_let_ok((r(xan_k_poly_of_ast(al_car(Args), Env)))(), xan_k_poly_fold_add(al_cdr(Args), Env, xan_poly_add(Acc, r, nil)))
    end.

%% Fold n-ary multiplication into a canonical polynomial in the kernel ring checker.
xan_k_poly_fold_mul(Args, Env, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | Acc];
        false -> xan_let_ok((r(xan_k_poly_of_ast(al_car(Args), Env)))(), xan_k_poly_fold_mul(al_cdr(Args), Env, xan_poly_mul(Acc, r)))
    end.

%% Fold left-associative subtraction into a canonical polynomial in the kernel ring checker.
xan_k_poly_fold_sub(Args, Env, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | Acc];
        false -> xan_let_ok((r(xan_k_poly_of_ast(al_car(Args), Env)))(), xan_k_poly_fold_sub(al_cdr(Args), Env, xan_poly_sub(Acc, r)))
    end.

%% Evaluate parallel let/par-let bindings in the kernel ring evaluator while rejecting duplicate binders.
xan_k_poly_eval_par_binds(Bs, EvalEnv, OutEnv, Seen) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [true | OutEnv];
        false ->
            B = al_car(Bs),
            case (not ((is_list(B) andalso B =/= []) andalso (xan_proper_list_len(B) =:= 2) andalso al_truthy(xan_k_poly_valid_binder_p(al_car(B))))) of
                true -> [nil | "bad let binding"];
                false -> case maps:is_key(al_car(B), Seen) of
                    true -> [nil | "duplicate let binder"];
                    false -> xan_let_ok((vr(xan_k_poly_of_ast(al_car(al_cdr(B)), EvalEnv)))(), xan_k_poly_eval_par_binds(al_cdr(Bs), EvalEnv, al_put(OutEnv, al_car(B), vr), al_put(Seen, al_car(B), true)))
                end
            end
    end.

%% Evaluate sequential let* bindings in the kernel ring evaluator.
xan_k_poly_eval_seq_binds(Bs, Env) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [true | Env];
        false ->
            B = al_car(Bs),
            case (not ((is_list(B) andalso B =/= []) andalso (xan_proper_list_len(B) =:= 2) andalso al_truthy(xan_k_poly_valid_binder_p(al_car(B))))) of
                true -> [nil | "bad let* binding"];
                false -> xan_let_ok((vr(xan_k_poly_of_ast(al_car(al_cdr(B)), Env)))(), xan_k_poly_eval_seq_binds(al_cdr(Bs), al_put(Env, al_car(B), vr)))
            end
    end.

%% Evaluate a progn/with-arena sequence in the kernel ring evaluator, checking every expression.
xan_k_poly_progn(Xs, Env) ->
    case al_null(al_cdr(Xs)) of
        true -> xan_k_poly_of_ast(al_car(Xs), Env);
        false -> xan_let_ok((r(xan_k_poly_of_ast(al_car(Xs), Env)))(), xan_k_poly_progn(al_cdr(Xs), Env))
    end.

%% Map distinct law variables to fresh polynomial indeterminate IDs for kernel ring checking.
xan_k_make_poly_env(Vars, Idx, Env) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> [true | Env];
        false -> case (not (is_list(Vars) andalso Vars =/= [])) of
            true -> [nil];
            false -> V = al_car(Vars),
            case ((not al_truthy(xan_k_poly_valid_binder_p(V))) orelse maps:is_key(V, Env)) of
                true -> [nil];
                false -> xan_k_make_poly_env(al_cdr(Vars), al_wrap((Idx + 1)), al_put(Env, V, xan_poly_var(Idx)))
            end
        end
    end.

%% Zero-trust kernel check certifying a ring identity (law/bidi-law/verify-theorem) by canonical polynomial equality.
xan_k_check_poly_law(Vars, Lhs, Rhs) ->
    Er = xan_k_make_poly_env(Vars, 0, #{}),
    case al_null(al_car(Er)) of
        true -> nil;
        false ->
            Env = al_cdr(Er),
            Pl = xan_k_poly_of_ast(Lhs, Env),
            Pr = xan_k_poly_of_ast(Rhs, Env),
            case al_truthy(al_car(Pl)) of true -> case al_truthy(al_car(Pr)) of true -> (al_cdr(Pl) =:= al_cdr(Pr)); false -> nil end; false -> nil end
    end.

%% Kernel check for polynomial identity over bank + terms definitions
xan_k_poly_of_lin_rhs(V, C0, Cs, Pmap) ->
    xan_k_poly_lin_loop(V, Cs, Pmap, xan_poly_const((0 - C0))).

%% Substitute existing polynomial definitions into the remaining terms of a linear equality RHS.
xan_k_poly_lin_loop(V, Cs, Pmap, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Cs),
            U = al_car(P),
            C = al_cdr(P),
            case (U == V) of
                true -> xan_k_poly_lin_loop(V, al_cdr(Cs), Pmap, Acc);
                false ->
                    Pu = al_map_get_or(Pmap, U, xan_poly_var(U)),
                    Term = xan_poly_scale(Pu, (0 - C), nil),
                    xan_k_poly_lin_loop(V, al_cdr(Cs), Pmap, xan_poly_add(Acc, Term, nil))
            end
    end.

%% Zero-trust kernel replayer verifying acyclic lin-def and mul-def polynomial substitutions against the CG bank.
xan_k_poly_replay_defs(Steps, Bank, BankN, Terms, Pmap) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> [true | Pmap];
        false ->
            St = al_car(Steps),
            Tag = case (is_list(St) andalso St =/= []) of
                true -> al_car(St);
                false -> nil
            end,
            case ((Tag =:= 'lin-def') andalso (xan_proper_list_len(St) =:= 4)) of
                true -> V = al_nth(1, St),
                I1 = al_nth(2, St),
                I2 = al_nth(3, St),
                case ((not is_number(V)) orelse maps:is_key(V, Pmap) orelse (not al_truthy(xan_term_is_int_p(V, Terms))) orelse (not is_number(I1)) orelse (not is_number(I2)) orelse (I1 < 0) orelse (I1 >= BankN) orelse (I2 < 0) orelse (I2 >= BankN)) of
                    true -> [nil];
                    false ->
                        L1 = maps:get(I1, Bank, nil),
                        L2 = maps:get(I2, Bank, nil),
                        S = xan_lin_add(L1, L2),
                        case ((al_car(S) == 0) andalso al_null(al_cdr(S)) andalso (xan_lin_coeff(al_cdr(L1), V) == 1)) of
                            true ->
                                Pv = xan_k_poly_of_lin_rhs(V, al_car(L1), al_cdr(L1), Pmap),
                                xan_k_poly_replay_defs(al_cdr(Steps), Bank, BankN, Terms, al_put(Pmap, V, Pv));
                            false -> [nil]
                        end
                end;
                false -> case ((Tag =:= 'mul-def') andalso (xan_proper_list_len(St) =:= 2)) of
                    true -> V_1 = al_nth(1, St),
                    case ((not is_number(V_1)) orelse maps:is_key(V_1, Pmap) orelse (not maps:is_key(V_1, Terms))) of
                        true -> [nil];
                        false ->
                            Td = maps:get(V_1, Terms, nil),
                            case (not (al_at(Td, 0) =:= mul)) of
                                true -> [nil];
                                false ->
                                    Va = al_at(Td, 1),
                                    Vb = al_at(Td, 2),
                                    case ((Va == V_1) orelse (Vb == V_1) orelse (not al_truthy(xan_term_is_int_p(Va, Terms))) orelse (not al_truthy(xan_term_is_int_p(Vb, Terms)))) of
                                        true -> [nil];
                                        false ->
                                            Pa = al_map_get_or(Pmap, Va, xan_poly_var(Va)),
                                            Pb = al_map_get_or(Pmap, Vb, xan_poly_var(Vb)),
                                            Pv_1 = xan_poly_mul(Pa, Pb),
                                            xan_k_poly_replay_defs(al_cdr(Steps), Bank, BankN, Terms, al_put(Pmap, V_1, Pv_1))
                                    end
                            end
                    end;
                    false -> [nil]
                end
            end
    end.

%% Zero-trust kernel check proving v1 = v2 via replayed linear and multiplicative polynomial definitions.
xan_k_check_poly_def_eq(Bank, BankN, Terms, V1, V2, DefSteps) ->
    case ((not al_truthy(xan_term_is_int_p(V1, Terms))) orelse (not al_truthy(xan_term_is_int_p(V2, Terms))) orelse (not al_truthy(xan_proper_list_p(DefSteps)))) of
        true -> nil;
        false ->
            R = xan_k_poly_replay_defs(DefSteps, Bank, BankN, Terms, #{}),
            case al_null(al_car(R)) of
                true -> nil;
                false ->
                    Pmap = al_cdr(R),
                    P1 = al_map_get_or(Pmap, V1, xan_poly_var(V1)),
                    P2 = al_map_get_or(Pmap, V2, xan_poly_var(V2)),
                    (P1 =:= P2)
            end
    end.

%% Helper: check if pair (t1 . t2) or (t2 . t1) is in list of pairs (exact BigInt =)
xan_pair_mem_sym_p(Xs, A, B) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            P = al_car(Xs),
            case (((al_car(P) == A) andalso (al_cdr(P) == B)) orelse ((al_car(P) == B) andalso (al_cdr(P) == A))) of
                true -> true;
                false -> xan_pair_mem_sym_p(al_cdr(Xs), A, B)
            end
    end.

%% Return true for exact integer vector kinds (i64vec, i32vec, u8vec), excluding quantizing f32vec.
xan_exact_int_vec_kind_p(Vt) ->
    ((Vt =:= i64vec) orelse (Vt =:= i32vec) orelse (Vt =:= u8vec)).

%% Kernel check proving two terms are semantically disjoint (distinct ADT ctors, bool lits, or exact str/sym lits).
xan_terms_disjoint_p(T1, T2, Terms) ->
    case ((not is_number(T1)) orelse (not is_number(T2)) orelse (not maps:is_key(T1, Terms)) orelse (not maps:is_key(T2, Terms))) of
        true -> nil;
        false ->
            D1 = maps:get(T1, Terms, nil),
            D2 = maps:get(T2, Terms, nil),
            case ((al_at(D1, 0) =:= app) andalso (al_at(D2, 0) =:= app)) of
                true ->
                    Op1 = al_at(D1, 1),
                    Op2 = al_at(D2, 1),
                    case ((is_list(Op1) andalso Op1 =/= []) andalso (al_car(Op1) =:= ctor) andalso (is_list(Op2) andalso Op2 =/= []) andalso (al_car(Op2) =:= ctor)) of
                        true -> (not (al_cdr(Op1) =:= al_cdr(Op2)));
                        false -> case ((is_list(Op1) andalso Op1 =/= []) andalso (al_car(Op1) =:= 'bool-lit') andalso (is_list(Op2) andalso Op2 =/= []) andalso (al_car(Op2) =:= 'bool-lit')) of
                            true -> (not (al_cdr(Op1) =:= al_cdr(Op2)));
                            false -> case ((is_list(Op1) andalso Op1 =/= []) andalso (al_car(Op1) =:= lit) andalso (is_list(Op2) andalso Op2 =/= []) andalso (al_car(Op2) =:= lit)) of
                                true -> K1 = al_at(D1, 3),
                                K2 = al_at(D2, 3),
                                (((K1 =:= str) orelse (K1 =:= sym)) andalso (K1 =:= K2) andalso (not (al_cdr(Op1) =:= al_cdr(Op2))));
                                false -> nil
                            end
                        end
                    end;
                false -> nil
            end
    end.

%% Kernel Term-Equality Checker (xan-k-check-teq) -- enforces matching term kinds + exact int checks
%% Kernel helper verifying pointwise term-equality proofs across argument lists for congruence.
xan_k_check_teq_list(HypsLe, HypsTeq, Terms, Pfs, A1, A2, Depth) ->
    case ((Pfs =:= nil orelse Pfs =:= []) andalso (A1 =:= nil orelse A1 =:= []) andalso (A2 =:= nil orelse A2 =:= [])) of
        true -> true;
        false -> case ((not (is_list(Pfs) andalso Pfs =/= [])) orelse (not (is_list(A1) andalso A1 =/= [])) orelse (not (is_list(A2) andalso A2 =/= []))) of
            true -> nil;
            false -> case al_truthy(xan_k_check_teq(HypsLe, HypsTeq, Terms, al_car(Pfs), al_car(A1), al_car(A2), al_wrap((Depth + 1)))) of true -> xan_k_check_teq_list(HypsLe, HypsTeq, Terms, al_cdr(Pfs), al_cdr(A1), al_cdr(A2), Depth); false -> nil end
        end
    end.

%% Zero-trust kernel checker for term-equality proofs (refl, hyp, sym, trans, congr, lia-eq, struct-proj, vec axioms, ctor-inj).
xan_k_check_teq(HypsLe, HypsTeq, Terms, Pf, T1, T2, Depth) ->
    case ((Depth > 64) orelse (not (is_list(Pf) andalso Pf =/= [])) orelse (not al_truthy(xan_proper_list_p(Pf))) orelse (not is_number(T1)) orelse (not is_number(T2)) orelse (not maps:is_key(T1, Terms)) orelse (not maps:is_key(T2, Terms)) orelse (not (xan_term_kind(T1, Terms) =:= xan_term_kind(T2, Terms)))) of
        true -> nil;
        false ->
            Tag = al_car(Pf),
            case (Tag =:= refl) of
                true -> (T1 == T2);
                false -> case (Tag =:= hyp) of
                    true -> xan_pair_mem_sym_p(HypsTeq, T1, T2);
                    false -> case ((Tag =:= sym) andalso (xan_proper_list_len(Pf) =:= 2)) of
                        true -> xan_k_check_teq(HypsLe, HypsTeq, Terms, al_car(al_cdr(Pf)), T2, T1, al_wrap((Depth + 1)));
                        false -> case ((Tag =:= trans) andalso (xan_proper_list_len(Pf) =:= 4)) of
                            true -> Mid = al_nth(1, Pf),
                            case is_number(Mid) of true -> case maps:is_key(Mid, Terms) of true -> case al_truthy(xan_k_check_teq(HypsLe, HypsTeq, Terms, al_nth(2, Pf), T1, Mid, al_wrap((Depth + 1)))) of true -> xan_k_check_teq(HypsLe, HypsTeq, Terms, al_nth(3, Pf), Mid, T2, al_wrap((Depth + 1))); false -> nil end; false -> nil end; false -> nil end;
                            false -> case ((Tag =:= congr) andalso (xan_proper_list_len(Pf) =:= 2)) of
                                true -> D1 = maps:get(T1, Terms, nil),
                                D2 = maps:get(T2, Terms, nil),
                                case (al_at(D1, 0) =:= app) of true -> case (al_at(D2, 0) =:= app) of true -> case (al_at(D1, 1) =:= al_at(D2, 1)) of true -> case al_truthy(xan_proper_list_p(al_car(al_cdr(Pf)))) of true -> xan_k_check_teq_list(HypsLe, HypsTeq, Terms, al_car(al_cdr(Pf)), al_at(D1, 2), al_at(D2, 2), Depth); false -> nil end; false -> nil end; false -> nil end; false -> nil end;
                                false -> case ((Tag =:= 'lia-eq') andalso (xan_proper_list_len(Pf) =:= 3)) of
                                    true -> case (not (al_truthy(xan_term_is_int_p(T1, Terms)) andalso al_truthy(xan_term_is_int_p(T2, Terms)))) of
                                        true -> nil;
                                        false ->
                                            LtIneq = xan_lin_add(xan_lin_sub(xan_lin_var(T1), xan_lin_var(T2)), xan_lin_const(1)),
                                            GtIneq = xan_lin_add(xan_lin_sub(xan_lin_var(T2), xan_lin_var(T1)), xan_lin_const(1)),
                                            case al_truthy(xan_k_check_refutation([LtIneq | HypsLe], HypsTeq, nil, Terms, al_nth(1, Pf), al_wrap((Depth + 1)))) of true -> xan_k_check_refutation([GtIneq | HypsLe], HypsTeq, nil, Terms, al_nth(2, Pf), al_wrap((Depth + 1))); false -> nil end
                                    end;
                                    false -> case ((Tag =:= 'struct-proj') andalso (xan_proper_list_len(Pf) =:= 2)) of
                                        true -> Idx = al_car(al_cdr(Pf)),
                                        D1_1 = maps:get(T1, Terms, nil),
                                        case (not (is_number(Idx) andalso (Idx >= 0) andalso (al_at(D1_1, 0) =:= app) andalso al_pairp(al_at(D1_1, 1)) andalso (al_car(al_at(D1_1, 1)) =:= sget) andalso (xan_proper_list_len(al_at(D1_1, 2)) =:= 1))) of
                                            true -> nil;
                                            false ->
                                                Op1 = al_cdr(al_at(D1_1, 1)),
                                                Sn1 = al_car(Op1),
                                                Fi1 = al_cdr(Op1),
                                                Arg = al_car(al_at(D1_1, 2)),
                                                case (not ((Fi1 == Idx) andalso maps:is_key(Arg, Terms))) of
                                                    true -> nil;
                                                    false ->
                                                        Da = maps:get(Arg, Terms, nil),
                                                        ((al_at(Da, 0) =:= app) andalso al_pairp(al_at(Da, 1)) andalso (al_car(al_at(Da, 1)) =:= smake) andalso (al_cdr(al_at(Da, 1)) =:= Sn1) andalso (Idx < xan_proper_list_len(al_at(Da, 2))) andalso (al_nth(Idx, al_at(Da, 2)) == T2))
                                                end
                                        end;
                                        false -> case ((Tag =:= 'vec-ref-set-same') andalso (xan_proper_list_len(Pf) =:= 5)) of
                                            true -> EqIj = al_nth(1, Pf),
                                            VlenId = al_nth(2, Pf),
                                            CertGe0 = al_nth(3, Pf),
                                            CertLt = al_nth(4, Pf),
                                            D1_2 = maps:get(T1, Terms, nil),
                                            case (not ((al_at(D1_2, 0) =:= app) andalso al_pairp(al_at(D1_2, 1)) andalso (al_car(al_at(D1_2, 1)) =:= vref) andalso al_truthy(xan_exact_int_vec_kind_p(al_cdr(al_at(D1_2, 1)))) andalso (xan_proper_list_len(al_at(D1_2, 2)) =:= 2))) of
                                                true -> nil;
                                                false ->
                                                    Vt = al_cdr(al_at(D1_2, 1)),
                                                    Vs = al_nth(0, al_at(D1_2, 2)),
                                                    J = al_nth(1, al_at(D1_2, 2)),
                                                    case (not (maps:is_key(Vs, Terms) andalso maps:is_key(VlenId, Terms) andalso al_truthy(xan_term_is_int_p(J, Terms)) andalso al_truthy(xan_term_is_int_p(VlenId, Terms)))) of
                                                        true -> nil;
                                                        false ->
                                                            Ds = maps:get(Vs, Terms, nil),
                                                            Dl = maps:get(VlenId, Terms, nil),
                                                            case (not ((al_at(Ds, 0) =:= app) andalso al_pairp(al_at(Ds, 1)) andalso (al_car(al_at(Ds, 1)) =:= vset) andalso (al_cdr(al_at(Ds, 1)) =:= Vt) andalso (xan_proper_list_len(al_at(Ds, 2)) =:= 3) andalso (al_at(Dl, 0) =:= app) andalso (al_at(Dl, 1) =:= vlen) andalso (xan_proper_list_len(al_at(Dl, 2)) =:= 1) andalso (al_car(al_at(Dl, 2)) == al_nth(0, al_at(Ds, 2))))) of
                                                                true -> nil;
                                                                false ->
                                                                    I = al_nth(1, al_at(Ds, 2)),
                                                                    X = al_nth(2, al_at(Ds, 2)),
                                                                    case (X == T2) of true -> case al_truthy(xan_term_is_int_p(I, Terms)) of true -> case al_truthy(xan_term_is_int_p(X, Terms)) of true -> case al_truthy(xan_k_check_teq(HypsLe, HypsTeq, Terms, EqIj, I, J, al_wrap((Depth + 1)))) of true -> case al_truthy(xan_k_check_refutation([xan_lin_add(xan_lin_var(I), xan_lin_const(1)) | HypsLe], HypsTeq, nil, Terms, CertGe0, al_wrap((Depth + 1)))) of true -> xan_k_check_refutation([xan_lin_sub(xan_lin_var(VlenId), xan_lin_var(I)) | HypsLe], HypsTeq, nil, Terms, CertLt, al_wrap((Depth + 1))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end
                                                            end
                                                    end
                                            end;
                                            false -> case ((Tag =:= 'vec-ref-make') andalso (xan_proper_list_len(Pf) =:= 3)) of
                                                true -> CertGe0_1 = al_nth(1, Pf),
                                                CertLt_1 = al_nth(2, Pf),
                                                D1_3 = maps:get(T1, Terms, nil),
                                                case (not ((al_at(D1_3, 0) =:= app) andalso al_pairp(al_at(D1_3, 1)) andalso (al_car(al_at(D1_3, 1)) =:= vref) andalso al_truthy(xan_exact_int_vec_kind_p(al_cdr(al_at(D1_3, 1)))) andalso (xan_proper_list_len(al_at(D1_3, 2)) =:= 2))) of
                                                    true -> nil;
                                                    false ->
                                                        Vt_1 = al_cdr(al_at(D1_3, 1)),
                                                        Vm = al_nth(0, al_at(D1_3, 2)),
                                                        J_1 = al_nth(1, al_at(D1_3, 2)),
                                                        case (not (maps:is_key(Vm, Terms) andalso al_truthy(xan_term_is_int_p(J_1, Terms)))) of
                                                            true -> nil;
                                                            false ->
                                                                Dm = maps:get(Vm, Terms, nil),
                                                                case (not ((al_at(Dm, 0) =:= app) andalso al_pairp(al_at(Dm, 1)) andalso (al_car(al_at(Dm, 1)) =:= vmake) andalso (al_cdr(al_at(Dm, 1)) =:= Vt_1) andalso (xan_proper_list_len(al_at(Dm, 2)) =:= 2))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        N = al_nth(0, al_at(Dm, 2)),
                                                                        X_1 = al_nth(1, al_at(Dm, 2)),
                                                                        case (X_1 == T2) of true -> case al_truthy(xan_term_is_int_p(N, Terms)) of true -> case al_truthy(xan_term_is_int_p(X_1, Terms)) of true -> case al_truthy(xan_k_check_refutation([xan_lin_add(xan_lin_var(J_1), xan_lin_const(1)) | HypsLe], HypsTeq, nil, Terms, CertGe0_1, al_wrap((Depth + 1)))) of true -> xan_k_check_refutation([xan_lin_sub(xan_lin_var(N), xan_lin_var(J_1)) | HypsLe], HypsTeq, nil, Terms, CertLt_1, al_wrap((Depth + 1))); false -> nil end; false -> nil end; false -> nil end; false -> nil end
                                                                end
                                                        end
                                                end;
                                                false -> case ((Tag =:= 'ctor-inj') andalso (xan_proper_list_len(Pf) =:= 5)) of
                                                    true -> C1 = al_nth(1, Pf),
                                                    C2 = al_nth(2, Pf),
                                                    Idx_1 = al_nth(3, Pf),
                                                    EqC = al_nth(4, Pf),
                                                    case (not (is_number(C1) andalso is_number(C2) andalso maps:is_key(C1, Terms) andalso maps:is_key(C2, Terms) andalso is_number(Idx_1) andalso (Idx_1 >= 0))) of
                                                        true -> nil;
                                                        false ->
                                                            D1_4 = maps:get(C1, Terms, nil),
                                                            D2_1 = maps:get(C2, Terms, nil),
                                                            case (al_at(D1_4, 0) =:= app) of true -> case (al_at(D2_1, 0) =:= app) of true -> case al_pairp(al_at(D1_4, 1)) of true -> case (al_car(al_at(D1_4, 1)) =:= ctor) of true -> case (al_at(D1_4, 1) =:= al_at(D2_1, 1)) of true -> case (Idx_1 < xan_proper_list_len(al_at(D1_4, 2))) of true -> case (Idx_1 < xan_proper_list_len(al_at(D2_1, 2))) of true -> case (al_nth(Idx_1, al_at(D1_4, 2)) == T1) of true -> case (al_nth(Idx_1, al_at(D2_1, 2)) == T2) of true -> xan_k_check_teq(HypsLe, HypsTeq, Terms, EqC, C1, C2, al_wrap((Depth + 1))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end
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
    end.

%% Kernel CG Bank Loader & Step Replayer
%% Load initial linear inequality hypotheses into the kernel's 0-indexed CG proof bank.
xan_k_load_bank(Hyps, Idx, Bank) ->
    case (Hyps =:= nil orelse Hyps =:= []) of
        true -> [Idx | Bank];
        false -> xan_k_load_bank(al_cdr(Hyps), al_wrap((Idx + 1)), al_put(Bank, Idx, al_car(Hyps)))
    end.

%% Kernel check computing a strictly positive-weight Farkas linear combination of existing bank inequalities.
xan_k_eval_comb(Wlist, Bank, BankN, Acc) ->
    case (Wlist =:= nil orelse Wlist =:= []) of
        true -> [true | Acc];
        false -> case (not (is_list(Wlist) andalso Wlist =/= [])) of
            true -> [nil];
            false -> P = al_car(Wlist),
            case (not ((is_list(P) andalso P =/= []) andalso is_number(al_car(P)) andalso is_number(al_cdr(P)) andalso (al_car(P) >= 0) andalso (al_car(P) < BankN) andalso (al_cdr(P) > 0))) of
                true -> [nil];
                false ->
                    Scaled = xan_lin_scale(maps:get(al_car(P), Bank, nil), al_cdr(P)),
                    xan_k_eval_comb(al_cdr(Wlist), Bank, BankN, xan_lin_add(Acc, Scaled))
            end
        end
    end.

%% Check if inequality is strictly single-variable s*x_v + k <= 0 with s in {1, -1}
xan_k_extract_unit_bound(Lin, ExpectedV) ->
    Cs = al_cdr(Lin),
    case ((is_list(Cs) andalso Cs =/= []) andalso al_null(al_cdr(Cs)) andalso (al_car(al_car(Cs)) == ExpectedV)) of
        true ->
            S = al_cdr(al_car(Cs)),
            case ((S == 1) orelse (S == -1)) of
                true -> [S | al_car(Lin)];
                false -> nil
            end;
        false -> nil
    end.

%% Zero-trust kernel step replayer verifying comb, div, mccormick, mul-const, mul-sq, fdiv/fmod, poly-eq, and teq-le deductions.
xan_k_replay_cg(Steps, Bank, BankN, HypsLe, HypsTeq, Terms, Depth) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> [true | [BankN | Bank]];
        false -> case (not (is_list(Steps) andalso Steps =/= [])) of
            true -> [nil];
            false -> St = al_car(Steps),
            Tag = case ((is_list(St) andalso St =/= []) andalso al_truthy(xan_proper_list_p(St))) of
                true -> al_car(St);
                false -> nil
            end,
            case ((Tag =:= comb) andalso (xan_proper_list_len(St) =:= 2) andalso al_pairp(al_car(al_cdr(St))) andalso al_truthy(xan_proper_list_p(al_car(al_cdr(St))))) of
                true -> Cr = xan_k_eval_comb(al_car(al_cdr(St)), Bank, BankN, xan_lin_const(0)),
                case al_null(al_car(Cr)) of
                    true -> [nil];
                    false -> xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, al_cdr(Cr)), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth)
                end;
                false -> case ((Tag =:= 'div') andalso (xan_proper_list_len(St) =:= 3)) of
                    true -> Idx = al_nth(1, St),
                    D = al_nth(2, St),
                    case (not (is_number(Idx) andalso is_number(D) andalso (Idx >= 0) andalso (Idx < BankN) andalso (D > 0))) of
                        true -> [nil];
                        false ->
                            Res = xan_lin_cg_div(maps:get(Idx, Bank, nil), D),
                            case (Res =:= nil orelse Res =:= []) of
                                true -> [nil];
                                false -> xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, Res), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth)
                            end
                    end;
                    false -> case ((Tag =:= mccormick) andalso (xan_proper_list_len(St) =:= 4)) of
                        true -> Mv = al_nth(1, St),
                        I1 = al_nth(2, St),
                        I2 = al_nth(3, St),
                        case (not (is_number(Mv) andalso maps:is_key(Mv, Terms) andalso is_number(I1) andalso is_number(I2) andalso (I1 >= 0) andalso (I1 < BankN) andalso (I2 >= 0) andalso (I2 < BankN))) of
                            true -> [nil];
                            false ->
                                Td = maps:get(Mv, Terms, nil),
                                case (not (al_at(Td, 0) =:= mul)) of
                                    true -> [nil];
                                    false ->
                                        Va = al_at(Td, 1),
                                        Vb = al_at(Td, 2),
                                        case (not (al_truthy(xan_term_is_int_p(Va, Terms)) andalso al_truthy(xan_term_is_int_p(Vb, Terms)))) of
                                            true -> [nil];
                                            false ->
                                                B1 = xan_k_extract_unit_bound(maps:get(I1, Bank, nil), Va),
                                                B2 = xan_k_extract_unit_bound(maps:get(I2, Bank, nil), Vb),
                                                case ((B1 =:= nil orelse B1 =:= []) orelse (B2 =:= nil orelse B2 =:= [])) of
                                                    true -> [nil];
                                                    false ->
                                                        S1 = al_car(B1),
                                                        K1 = al_cdr(B1),
                                                        S2 = al_car(B2),
                                                        K2 = al_cdr(B2),
                                                        L0 = xan_lin_const((0 - (K1 * K2))),
                                                        L1 = xan_lin_add(L0, xan_lin_var_c(Mv, (0 - (S1 * S2)))),
                                                        L2 = xan_lin_add(L1, xan_lin_var_c(Va, (0 - (S1 * K2)))),
                                                        L3 = xan_lin_add(L2, xan_lin_var_c(Vb, (0 - (S2 * K1)))),
                                                        xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, L3), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth)
                                                end
                                        end
                                end
                        end;
                        false -> case ((Tag =:= 'mul-const') andalso (xan_proper_list_len(St) =:= 6)) of
                            true -> Mv_1 = al_nth(1, St),
                            Wa = al_nth(2, St),
                            I1_1 = al_nth(3, St),
                            I2_1 = al_nth(4, St),
                            Side = al_nth(5, St),
                            case (not (is_number(Mv_1) andalso maps:is_key(Mv_1, Terms) andalso is_number(Wa) andalso ((Wa == 0) orelse (Wa == 1)) andalso is_number(Side) andalso ((Side == 1) orelse (Side == -1)) andalso is_number(I1_1) andalso is_number(I2_1) andalso (I1_1 >= 0) andalso (I1_1 < BankN) andalso (I2_1 >= 0) andalso (I2_1 < BankN))) of
                                true -> [nil];
                                false ->
                                    Td_1 = maps:get(Mv_1, Terms, nil),
                                    case (not (al_at(Td_1, 0) =:= mul)) of
                                        true -> [nil];
                                        false ->
                                            Va_1 = al_at(Td_1, 1),
                                            Vb_1 = al_at(Td_1, 2),
                                            case (not (al_truthy(xan_term_is_int_p(Va_1, Terms)) andalso al_truthy(xan_term_is_int_p(Vb_1, Terms)))) of
                                                true -> [nil];
                                                false ->
                                                    Vc = case (Wa == 0) of
                                                        true -> Va_1;
                                                        false -> Vb_1
                                                    end,
                                                    Vo = case (Wa == 0) of
                                                        true -> Vb_1;
                                                        false -> Va_1
                                                    end,
                                                    B1_1 = xan_k_extract_unit_bound(maps:get(I1_1, Bank, nil), Vc),
                                                    B2_1 = xan_k_extract_unit_bound(maps:get(I2_1, Bank, nil), Vc),
                                                    case ((not (B1_1 =:= nil orelse B1_1 =:= [])) andalso (not (B2_1 =:= nil orelse B2_1 =:= [])) andalso (al_car(B1_1) == 1) andalso (al_car(B2_1) == -1) andalso ((al_cdr(B1_1) + al_cdr(B2_1)) == 0)) of
                                                        true ->
                                                            C = al_cdr(B2_1),
                                                            EqLin = xan_lin_sub(xan_lin_var(Mv_1), xan_lin_var_c(Vo, C)),
                                                            Res_1 = case (Side == 1) of
                                                                true -> EqLin;
                                                                false -> xan_lin_neg(EqLin)
                                                            end,
                                                            xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, Res_1), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth);
                                                        false -> [nil]
                                                    end
                                            end
                                    end
                            end;
                            false -> case ((Tag =:= 'mul-sq') andalso (xan_proper_list_len(St) =:= 2)) of
                                true -> Mv_2 = al_nth(1, St),
                                case (not (is_number(Mv_2) andalso maps:is_key(Mv_2, Terms))) of
                                    true -> [nil];
                                    false ->
                                        Td_2 = maps:get(Mv_2, Terms, nil),
                                        case ((al_at(Td_2, 0) =:= mul) andalso (al_at(Td_2, 1) == al_at(Td_2, 2)) andalso al_truthy(xan_term_is_int_p(al_at(Td_2, 1), Terms))) of
                                            true -> xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, xan_lin_var_c(Mv_2, -1)), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth);
                                            false -> [nil]
                                        end
                                end;
                                false -> case ((Tag =:= 'fdiv-c') andalso (xan_proper_list_len(St) =:= 3)) of
                                    true -> Qv = al_nth(1, St),
                                    W = al_nth(2, St),
                                    case (not (is_number(Qv) andalso maps:is_key(Qv, Terms) andalso is_number(W) andalso ((W == 1) orelse (W == 2)))) of
                                        true -> [nil];
                                        false ->
                                            Td_3 = maps:get(Qv, Terms, nil),
                                            case (not (al_at(Td_3, 0) =:= 'fdiv-c')) of
                                                true -> [nil];
                                                false ->
                                                    Va_2 = al_at(Td_3, 1),
                                                    D_1 = al_at(Td_3, 2),
                                                    case ((not al_truthy(xan_term_is_int_p(Va_2, Terms))) orelse (not is_number(D_1)) orelse (D_1 == 0)) of
                                                        true -> [nil];
                                                        false ->
                                                            Res_2 = case (D_1 > 0) of
                                                                true -> case (W == 1) of
                                                                    true -> xan_lin_sub(xan_lin_var_c(Qv, D_1), xan_lin_var(Va_2));
                                                                    false -> xan_lin_add(xan_lin_sub(xan_lin_var(Va_2), xan_lin_var_c(Qv, D_1)), xan_lin_const((1 - D_1)))
                                                                end;
                                                                false -> case (W == 1) of
                                                                    true -> xan_lin_sub(xan_lin_var(Va_2), xan_lin_var_c(Qv, D_1));
                                                                    false -> xan_lin_add(xan_lin_sub(xan_lin_var_c(Qv, D_1), xan_lin_var(Va_2)), xan_lin_const((D_1 + 1)))
                                                                end
                                                            end,
                                                            xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, Res_2), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth)
                                                    end
                                            end
                                    end;
                                    false -> case ((Tag =:= 'fmod-c') andalso (xan_proper_list_len(St) =:= 4)) of
                                        true -> Rv = al_nth(1, St),
                                        Qv_1 = al_nth(2, St),
                                        W_1 = al_nth(3, St),
                                        case (not (is_number(Rv) andalso is_number(Qv_1) andalso maps:is_key(Rv, Terms) andalso maps:is_key(Qv_1, Terms) andalso is_number(W_1) andalso (W_1 >= 1) andalso (W_1 =< 4))) of
                                            true -> [nil];
                                            false ->
                                                Tr = maps:get(Rv, Terms, nil),
                                                Tq = maps:get(Qv_1, Terms, nil),
                                                case (not ((al_at(Tr, 0) =:= 'fmod-c') andalso (al_at(Tq, 0) =:= 'fdiv-c') andalso (al_at(Tr, 1) == al_at(Tq, 1)) andalso al_truthy(xan_term_is_int_p(al_at(Tr, 1), Terms)) andalso is_number(al_at(Tr, 2)) andalso is_number(al_at(Tq, 2)) andalso (al_at(Tr, 2) == al_at(Tq, 2)) andalso (not (al_at(Tr, 2) == 0)))) of
                                                    true -> [nil];
                                                    false ->
                                                        Va_3 = al_at(Tr, 1),
                                                        D_2 = al_at(Tr, 2),
                                                        Res_3 = case (W_1 == 1) of
                                                            true -> xan_lin_add(xan_lin_sub(xan_lin_var(Rv), xan_lin_var(Va_3)), xan_lin_var_c(Qv_1, D_2));
                                                            false -> case (W_1 == 2) of
                                                                true -> xan_lin_sub(xan_lin_sub(xan_lin_var(Va_3), xan_lin_var(Rv)), xan_lin_var_c(Qv_1, D_2));
                                                                false -> case (W_1 == 3) of
                                                                    true -> case (D_2 > 0) of
                                                                        true -> xan_lin_var_c(Rv, -1);
                                                                        false -> xan_lin_var(Rv)
                                                                    end;
                                                                    false -> case (D_2 > 0) of
                                                                        true -> xan_lin_add(xan_lin_var(Rv), xan_lin_const((1 - D_2)));
                                                                        false -> xan_lin_add(xan_lin_var_c(Rv, -1), xan_lin_const((D_2 + 1)))
                                                                    end
                                                                end
                                                            end
                                                        end,
                                                        xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, Res_3), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth)
                                                end
                                        end;
                                        false -> case ((Tag =:= 'fdiv-var') andalso (xan_proper_list_len(St) =:= 6)) of
                                            true -> Qv_2 = al_nth(1, St),
                                            Rv_1 = al_nth(2, St),
                                            Pv = al_nth(3, St),
                                            Isign = al_nth(4, St),
                                            W_2 = al_nth(5, St),
                                            case (not (is_number(Qv_2) andalso is_number(Rv_1) andalso is_number(Pv) andalso maps:is_key(Qv_2, Terms) andalso maps:is_key(Rv_1, Terms) andalso maps:is_key(Pv, Terms) andalso is_number(Isign) andalso (Isign >= 0) andalso (Isign < BankN) andalso is_number(W_2) andalso (W_2 >= 1) andalso (W_2 =< 4))) of
                                                true -> [nil];
                                                false ->
                                                    Tq_1 = maps:get(Qv_2, Terms, nil),
                                                    Tr_1 = maps:get(Rv_1, Terms, nil),
                                                    Tp = maps:get(Pv, Terms, nil),
                                                    case (not ((al_at(Tq_1, 0) =:= fdiv) andalso (al_at(Tr_1, 0) =:= fmod) andalso (al_at(Tp, 0) =:= mul) andalso (al_at(Tq_1, 1) == al_at(Tr_1, 1)) andalso (al_at(Tq_1, 2) == al_at(Tr_1, 2)) andalso (al_at(Tp, 1) == Qv_2) andalso (al_at(Tp, 2) == al_at(Tq_1, 2)) andalso al_truthy(xan_term_is_int_p(al_at(Tq_1, 1), Terms)) andalso al_truthy(xan_term_is_int_p(al_at(Tq_1, 2), Terms)))) of
                                                        true -> [nil];
                                                        false ->
                                                            Va_4 = al_at(Tq_1, 1),
                                                            Vd = al_at(Tq_1, 2),
                                                            Sb = xan_k_extract_unit_bound(maps:get(Isign, Bank, nil), Vd),
                                                            IsPos = ((not (Sb =:= nil orelse Sb =:= [])) andalso (al_car(Sb) == -1) andalso (al_cdr(Sb) >= 1)),
                                                            IsNeg = ((not (Sb =:= nil orelse Sb =:= [])) andalso (al_car(Sb) == 1) andalso (al_cdr(Sb) >= 1)),
                                                            case (not (al_truthy(IsPos) orelse al_truthy(IsNeg))) of
                                                                true -> [nil];
                                                                false ->
                                                                    Res_4 = case (W_2 == 1) of
                                                                        true -> xan_lin_sub(xan_lin_add(xan_lin_var(Pv), xan_lin_var(Rv_1)), xan_lin_var(Va_4));
                                                                        false -> case (W_2 == 2) of
                                                                            true -> xan_lin_sub(xan_lin_var(Va_4), xan_lin_add(xan_lin_var(Pv), xan_lin_var(Rv_1)));
                                                                            false -> case (W_2 == 3) of
                                                                                true -> case al_truthy(IsPos) of
                                                                                    true -> xan_lin_var_c(Rv_1, -1);
                                                                                    false -> xan_lin_var(Rv_1)
                                                                                end;
                                                                                false -> case al_truthy(IsPos) of
                                                                                    true -> xan_lin_add(xan_lin_sub(xan_lin_var(Rv_1), xan_lin_var(Vd)), xan_lin_const(1));
                                                                                    false -> xan_lin_add(xan_lin_sub(xan_lin_var(Vd), xan_lin_var(Rv_1)), xan_lin_const(1))
                                                                                end
                                                                            end
                                                                        end
                                                                    end,
                                                                    xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, Res_4), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth)
                                                            end
                                                    end
                                            end;
                                            false -> case ((Tag =:= 'poly-eq') andalso (xan_proper_list_len(St) =:= 5)) of
                                                true -> V1 = al_nth(1, St),
                                                V2 = al_nth(2, St),
                                                Dsteps = al_nth(3, St),
                                                Side_1 = al_nth(4, St),
                                                case (is_number(Side_1) andalso ((Side_1 == 1) orelse (Side_1 == -1)) andalso al_truthy(xan_proper_list_p(Dsteps)) andalso al_truthy(xan_k_check_poly_def_eq(Bank, BankN, Terms, V1, V2, Dsteps))) of
                                                    true ->
                                                        Res_5 = case (Side_1 == 1) of
                                                            true -> xan_lin_sub(xan_lin_var(V1), xan_lin_var(V2));
                                                            false -> xan_lin_sub(xan_lin_var(V2), xan_lin_var(V1))
                                                        end,
                                                        xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, Res_5), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth);
                                                    false -> [nil]
                                                end;
                                                false -> case ((Tag =:= 'teq-le') andalso (xan_proper_list_len(St) =:= 5)) of
                                                    true -> V1_1 = al_nth(1, St),
                                                    V2_1 = al_nth(2, St),
                                                    Epf = al_nth(3, St),
                                                    Side_2 = al_nth(4, St),
                                                    case (is_number(Side_2) andalso ((Side_2 == 1) orelse (Side_2 == -1)) andalso al_truthy(xan_term_is_int_p(V1_1, Terms)) andalso al_truthy(xan_term_is_int_p(V2_1, Terms)) andalso al_truthy(xan_k_check_teq(HypsLe, HypsTeq, Terms, Epf, V1_1, V2_1, al_wrap((Depth + 1))))) of
                                                        true ->
                                                            Res_6 = case (Side_2 == 1) of
                                                                true -> xan_lin_sub(xan_lin_var(V1_1), xan_lin_var(V2_1));
                                                                false -> xan_lin_sub(xan_lin_var(V2_1), xan_lin_var(V1_1))
                                                            end,
                                                            xan_k_replay_cg(al_cdr(Steps), al_put(Bank, BankN, Res_6), al_wrap((BankN + 1)), HypsLe, HypsTeq, Terms, Depth);
                                                        false -> [nil]
                                                    end;
                                                    false -> [nil]
                                                end
                                            end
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

%% Main Zero-Trust Proof Kernel Entrypoint
xan_k_check_refutation(HypsLe, HypsTeq, HypsTne, Terms, Cert, Depth) ->
    case ((Depth > 64) orelse (not (is_list(Cert) andalso Cert =/= [])) orelse (not al_truthy(xan_proper_list_p(Cert)))) of
        true -> nil;
        false ->
            Tag = al_car(Cert),
            case ((Tag =:= cg) andalso (xan_proper_list_len(Cert) =:= 3)) of
                true -> Steps = al_nth(1, Cert),
                Cidx = al_nth(2, Cert),
                case (not al_truthy(xan_proper_list_p(Steps))) of
                    true -> nil;
                    false ->
                        Loaded = xan_k_load_bank(HypsLe, 0, #{}),
                        Rr = xan_k_replay_cg(Steps, al_cdr(Loaded), al_car(Loaded), HypsLe, HypsTeq, Terms, Depth),
                        case al_null(al_car(Rr)) of
                            true -> nil;
                            false ->
                                Bn = al_car(al_cdr(Rr)),
                                Bk = al_cdr(al_cdr(Rr)),
                                case is_number(Cidx) of true -> case (Cidx >= 0) of true -> case (Cidx < Bn) of true -> xan_lin_is_contra_p(maps:get(Cidx, Bk, nil)); false -> nil end; false -> nil end; false -> nil end
                        end
                end;
                false -> case ((Tag =:= split) andalso (xan_proper_list_len(Cert) =:= 5)) of
                    true -> Lexpr = al_nth(1, Cert),
                    K = al_nth(2, Cert),
                    Lcert = al_nth(3, Cert),
                    Rcert = al_nth(4, Cert),
                    case (not (al_truthy(xan_lin_valid_p(Lexpr, Terms)) andalso is_number(K))) of
                        true -> nil;
                        false ->
                            LeftLe = xan_lin_add(Lexpr, xan_lin_const((0 - K))),
                            RightLe = xan_lin_add(xan_lin_neg(Lexpr), xan_lin_const((K + 1))),
                            case al_truthy(xan_k_check_refutation([LeftLe | HypsLe], HypsTeq, HypsTne, Terms, Lcert, al_wrap((Depth + 1)))) of true -> xan_k_check_refutation([RightLe | HypsLe], HypsTeq, HypsTne, Terms, Rcert, al_wrap((Depth + 1))); false -> nil end
                    end;
                    false -> case ((Tag =:= 'teq-contra') andalso (xan_proper_list_len(Cert) =:= 4)) of
                        true -> T1 = al_nth(1, Cert),
                        T2 = al_nth(2, Cert),
                        Epf = al_nth(3, Cert),
                        case is_number(T1) of true -> case is_number(T2) of true -> case al_truthy(xan_pair_mem_sym_p(HypsTne, T1, T2)) of true -> xan_k_check_teq(HypsLe, HypsTeq, Terms, Epf, T1, T2, al_wrap((Depth + 1))); false -> nil end; false -> nil end; false -> nil end;
                        false -> case ((Tag =:= 'ctor-disjoint') andalso (xan_proper_list_len(Cert) =:= 4)) of
                            true -> T1_1 = al_nth(1, Cert),
                            T2_1 = al_nth(2, Cert),
                            Epf_1 = al_nth(3, Cert),
                            case is_number(T1_1) of true -> case is_number(T2_1) of true -> case al_truthy(xan_terms_disjoint_p(T1_1, T2_1, Terms)) of true -> xan_k_check_teq(HypsLe, HypsTeq, Terms, Epf_1, T1_1, T2_1, al_wrap((Depth + 1))); false -> nil end; false -> nil end; false -> nil end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Append a directed equality-proof edge to one node's adjacency list in the CC proof graph.
xan_s_adj_add_one(Adj, A, B, Pf) ->
    al_put(Adj, A, [[B | Pf] | maps:get(A, Adj, nil)]).

%% Insert a bidirectional equality proof edge (forward and sym) into the CC proof graph.
xan_s_adj_add(Adj, A, B, Pf) ->
    case (A =:= B) of
        true -> Adj;
        false -> xan_s_adj_add_one(xan_s_adj_add_one(Adj, A, B, Pf), B, A, [sym, Pf])
    end.

%% Seed the congruence-closure proof graph with all path term-equality hypotheses.
xan_s_cc_init_hyps(HypsTeq, Adj) ->
    case (HypsTeq =:= nil orelse HypsTeq =:= []) of
        true -> Adj;
        false ->
            P = al_car(HypsTeq),
            xan_s_cc_init_hyps(al_cdr(HypsTeq), xan_s_adj_add(Adj, al_car(P), al_cdr(P), [hyp]))
    end.

%% O(1) amortized two-stack BFS shortest path from src to dst in adj -> proof or nil
% -spec xan_s_cc_bfs_step(any(), integer(), any(), any(), any(), integer(), any(), xan_intuset()) -> any().
xan_s_cc_bfs_step(Edges, Cur, Pf, Qfront, Qback, Dst, Adj, Visited) ->
    case (not (Edges =:= nil orelse Edges =:= [])) of
        true -> E = al_car(Edges),
        Nxt = al_car(E),
        Epf = al_cdr(E),
        case maps:is_key(Nxt, Visited) of
            true -> xan_s_cc_bfs_step(al_cdr(Edges), Cur, Pf, Qfront, Qback, Dst, Adj, Visited);
            false ->
                Npf = case (al_car(Pf) =:= refl) of
                    true -> Epf;
                    false -> [trans, Cur, Pf, Epf]
                end,
                case (Nxt =:= Dst) of
                    true -> Npf;
                    false -> xan_s_cc_bfs_step(al_cdr(Edges), Cur, Pf, Qfront, [[Nxt | Npf] | Qback], Dst, Adj, al_put(Visited, Nxt, true))
                end
        end;
        false -> case (not (Qfront =:= nil orelse Qfront =:= [])) of
            true -> Item = al_car(Qfront),
            Ncur = al_car(Item),
            Npf_1 = al_cdr(Item),
            case (Ncur =:= Dst) of
                true -> Npf_1;
                false -> xan_s_cc_bfs_step(maps:get(Ncur, Adj, nil), Ncur, Npf_1, al_cdr(Qfront), Qback, Dst, Adj, Visited)
            end;
            false -> case (not (Qback =:= nil orelse Qback =:= [])) of
                true -> Nf = lists:reverse(Qback),
                Item_1 = al_car(Nf),
                Ncur_1 = al_car(Item_1),
                Npf_2 = al_cdr(Item_1),
                case (Ncur_1 =:= Dst) of
                    true -> Npf_2;
                    false -> xan_s_cc_bfs_step(maps:get(Ncur_1, Adj, nil), Ncur_1, Npf_2, al_cdr(Nf), nil, Dst, Adj, Visited)
                end;
                false -> nil
            end
        end
    end.

%% Query the CC proof graph for a shortest certified term-equality proof between two term IDs.
xan_s_cc_find_proof(Adj, Src, Dst) ->
    case (Src =:= Dst) of
        true -> [refl, Src];
        false -> case ((al_len(Adj) =:= 0) orelse al_null(maps:get(Src, Adj, nil)) orelse al_null(maps:get(Dst, Adj, nil))) of
            true -> nil;
            false -> V0 = al_put(#{}, Src, true),
            xan_s_cc_bfs_step(maps:get(Src, Adj, nil), Src, [refl, Src], nil, nil, Dst, Adj, V0)
        end
    end.

%% Add struct-proj edges directly from terms table
xan_s_cc_add_struct_projs(Tids, Terms, Adj) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> Adj;
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            case ((al_at(Td, 0) =:= app) andalso al_pairp(al_at(Td, 1)) andalso (al_car(al_at(Td, 1)) =:= sget) andalso (xan_proper_list_len(al_at(Td, 2)) =:= 1)) of
                true ->
                    Op = al_cdr(al_at(Td, 1)),
                    Sn = al_car(Op),
                    Fi = al_cdr(Op),
                    Arg = al_car(al_at(Td, 2)),
                    case maps:is_key(Arg, Terms) of
                        true ->
                            Da = maps:get(Arg, Terms, nil),
                            case ((al_at(Da, 0) =:= app) andalso al_pairp(al_at(Da, 1)) andalso (al_car(al_at(Da, 1)) =:= smake) andalso (al_cdr(al_at(Da, 1)) =:= Sn) andalso (Fi < xan_proper_list_len(al_at(Da, 2)))) of
                                true -> xan_s_cc_add_struct_projs(al_cdr(Tids), Terms, xan_s_adj_add(Adj, Tid, al_nth(Fi, al_at(Da, 2)), ['struct-proj', Fi]));
                                false -> xan_s_cc_add_struct_projs(al_cdr(Tids), Terms, Adj)
                            end;
                        false -> xan_s_cc_add_struct_projs(al_cdr(Tids), Terms, Adj)
                    end;
                false -> xan_s_cc_add_struct_projs(al_cdr(Tids), Terms, Adj)
            end
    end.

%% Group app terms by (op . kind), preserving deterministic first-seen tid order (never merging distinct kinds).
xan_s_cc_group_apps_loop(Tids, Terms, Acc, OpOrder) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> [Acc | OpOrder];
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            case (al_at(Td, 0) =:= app) of
                true ->
                    Key = [al_at(Td, 1) | al_at(Td, 3)],
                    Old = maps:get(Key, Acc, nil),
                    Ord1 = case (Old =:= nil orelse Old =:= []) of
                        true -> [Key | OpOrder];
                        false -> OpOrder
                    end,
                    xan_s_cc_group_apps_loop(al_cdr(Tids), Terms, al_put(Acc, Key, [Tid | Old]), Ord1);
                false -> xan_s_cc_group_apps_loop(al_cdr(Tids), Terms, Acc, OpOrder)
            end
    end.

%% Keep only operator buckets with at least two application terms since singleton buckets can never form a congruence pair.
xan_s_cc_multi_buckets(Ks, Opmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            B = maps:get(al_car(Ks), Opmap, nil),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xan_s_cc_multi_buckets(al_cdr(Ks), Opmap, [lists:reverse(B) | Acc]);
                false -> xan_s_cc_multi_buckets(al_cdr(Ks), Opmap, Acc)
            end
    end.

%% Group application term IDs by operator symbol and discard singletons to accelerate congruence-closure pair scanning.
xan_s_cc_build_buckets(Tids, Terms) ->
    Gr = xan_s_cc_group_apps_loop(Tids, Terms, #{}, nil),
    xan_s_cc_multi_buckets(al_cdr(Gr), al_car(Gr), nil).

%% Congruence closure step over app terms
%% Collect CC equality proofs for every corresponding pair of arguments to derive a 'congr edge.
xan_s_cc_args_proofs(A1, A2, Adj, Acc) ->
    case ((A1 =:= nil orelse A1 =:= []) andalso (A2 =:= nil orelse A2 =:= [])) of
        true -> [true | lists:reverse(Acc)];
        false -> case ((A1 =:= nil orelse A1 =:= []) orelse (A2 =:= nil orelse A2 =:= [])) of
            true -> [nil];
            false -> P = xan_s_cc_find_proof(Adj, al_car(A1), al_car(A2)),
            case (P =:= nil orelse P =:= []) of
                true -> [nil];
                false -> xan_s_cc_args_proofs(al_cdr(A1), al_cdr(A2), Adj, [P | Acc])
            end
        end
    end.

%% Propagate ADT constructor injectivity by adding 'ctor-inj proof edges between fields of equal constructor terms.
xan_s_cc_inj_fields(C1, C2, A1, A2, Idx, EqC, Adj, Changed) ->
    case ((A1 =:= nil orelse A1 =:= []) orelse (A2 =:= nil orelse A2 =:= [])) of
        true -> [Adj | Changed];
        false ->
            U1 = al_car(A1),
            U2 = al_car(A2),
            case al_null(xan_s_cc_find_proof(Adj, U1, U2)) of
                true -> xan_s_cc_inj_fields(C1, C2, al_cdr(A1), al_cdr(A2), al_wrap((Idx + 1)), EqC, xan_s_adj_add(Adj, U1, U2, ['ctor-inj', C1, C2, Idx, EqC]), true);
                false -> xan_s_cc_inj_fields(C1, C2, al_cdr(A1), al_cdr(A2), al_wrap((Idx + 1)), EqC, Adj, Changed)
            end
    end.

%% Check one pair of matching-operator app terms for constructor injectivity or congruence closure.
xan_s_cc_pair_step(Id1, D1, Rest, Terms, Adj, Changed) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> [Adj | Changed];
        false ->
            Id2 = al_car(Rest),
            D2 = maps:get(Id2, Terms, nil),
            Existing = xan_s_cc_find_proof(Adj, Id1, Id2),
            case (not (Existing =:= nil orelse Existing =:= [])) of
                true ->
                    case (al_pairp(al_at(D1, 1)) andalso (al_car(al_at(D1, 1)) =:= ctor)) of
                        true ->
                            Ir = xan_s_cc_inj_fields(Id1, Id2, al_at(D1, 2), al_at(D2, 2), 0, Existing, Adj, Changed),
                            xan_s_cc_pair_step(Id1, D1, al_cdr(Rest), Terms, al_car(Ir), al_cdr(Ir));
                        false -> xan_s_cc_pair_step(Id1, D1, al_cdr(Rest), Terms, Adj, Changed)
                    end;
                false ->
                    Ar = xan_s_cc_args_proofs(al_at(D1, 2), al_at(D2, 2), Adj, nil),
                    case al_truthy(al_car(Ar)) of
                        true -> xan_s_cc_pair_step(Id1, D1, al_cdr(Rest), Terms, xan_s_adj_add(Adj, Id1, Id2, [congr, al_cdr(Ar)]), true);
                        false -> xan_s_cc_pair_step(Id1, D1, al_cdr(Rest), Terms, Adj, Changed)
                    end
            end
    end.

%% Run one pairwise congruence-discovery pass over a single operator bucket, adding newly justified equality edges to `adj`.
xan_s_cc_round_bucket(Tids, Terms, Adj, Changed) ->
    case ((Tids =:= nil orelse Tids =:= []) orelse al_null(al_cdr(Tids))) of
        true -> [Adj | Changed];
        false ->
            Id1 = al_car(Tids),
            D1 = maps:get(Id1, Terms, nil),
            Pr = xan_s_cc_pair_step(Id1, D1, al_cdr(Tids), Terms, Adj, Changed),
            xan_s_cc_round_bucket(al_cdr(Tids), Terms, al_car(Pr), al_cdr(Pr))
    end.

%% Execute one congruence-closure round across all multi-term operator buckets and report whether any equality was added.
xan_s_cc_round_buckets(Buckets, Terms, Adj, Changed) ->
    case (Buckets =:= nil orelse Buckets =:= []) of
        true -> [Adj | Changed];
        false ->
            Br = xan_s_cc_round_bucket(al_car(Buckets), Terms, Adj, Changed),
            xan_s_cc_round_buckets(al_cdr(Buckets), Terms, al_car(Br), al_cdr(Br))
    end.

%% Repeat bucketed congruence-closure rounds up to `rounds` iterations until a fixed point is reached.
xan_s_cc_saturate_buckets(Buckets, Terms, Adj, Rounds) ->
    case ((Buckets =:= nil orelse Buckets =:= []) orelse (Rounds =< 0)) of
        true -> Adj;
        false ->
            R = xan_s_cc_round_buckets(Buckets, Terms, Adj, nil),
            case al_null(al_cdr(R)) of
                true -> al_car(R);
                false -> xan_s_cc_saturate_buckets(Buckets, Terms, al_car(R), al_wrap((Rounds - 1)))
            end
    end.

%% Iterate congruence and injectivity rounds up to a fixed cap until no new proof edges are added.
xan_s_cc_saturate(Tids, Terms, Adj, Rounds) ->
    xan_s_cc_saturate_buckets(xan_s_cc_build_buckets(Tids, Terms), Terms, Adj, Rounds).

%% Scan disequality hypotheses for any pair proved equal in CC, emitting a 'teq-contra certificate.
xan_s_cc_check_tne(HypsTne, Adj) ->
    case (HypsTne =:= nil orelse HypsTne =:= []) of
        true -> nil;
        false ->
            P = al_car(HypsTne),
            Pf = xan_s_cc_find_proof(Adj, al_car(P), al_cdr(P)),
            case (not (Pf =:= nil orelse Pf =:= [])) of
                true -> ['teq-contra', al_car(P), al_cdr(P), Pf];
                false -> xan_s_cc_check_tne(al_cdr(HypsTne), Adj)
            end
    end.

%% Search for a CC equality proof between one term and any later semantically disjoint term.
xan_s_cc_check_disjoint_inner(Id1, Rest, Terms, Adj) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> nil;
        false ->
            Id2 = al_car(Rest),
            case al_truthy(xan_terms_disjoint_p(Id1, Id2, Terms)) of
                true ->
                    Pf = xan_s_cc_find_proof(Adj, Id1, Id2),
                    case (not (Pf =:= nil orelse Pf =:= [])) of
                        true -> ['ctor-disjoint', Id1, Id2, Pf];
                        false -> xan_s_cc_check_disjoint_inner(Id1, al_cdr(Rest), Terms, Adj)
                    end;
                false -> xan_s_cc_check_disjoint_inner(Id1, al_cdr(Rest), Terms, Adj)
            end
    end.

%% Check all pairs in a term list for disjoint-constructor/constant conflicts connected in the congruence graph.
xan_s_cc_check_disjoint_list(Tids, Terms, Adj) ->
    case ((Tids =:= nil orelse Tids =:= []) orelse al_null(al_cdr(Tids))) of
        true -> nil;
        false ->
            R = xan_s_cc_check_disjoint_inner(al_car(Tids), al_cdr(Tids), Terms, Adj),
            case (not (R =:= nil orelse R =:= [])) of
                true -> R;
                false -> xan_s_cc_check_disjoint_list(al_cdr(Tids), Terms, Adj)
            end
    end.

%% Scan all term pairs for a CC equality between distinct constructors/literals, emitting 'ctor-disjoint.
xan_s_cc_check_disjoint(Tids, Terms, Adj) ->
    case (al_len(Adj) =:= 0) of
        true -> nil;
        false -> xan_s_cc_check_disjoint_list(maps:keys(Adj), Terms, Adj)
    end.

%% Collect connected int pairs from CC to bridge into LIA
xan_s_cc_collect_int_eqs_inner(Id1, Rest, Terms, Adj, Acc) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> Acc;
        false ->
            Id2 = al_car(Rest),
            case al_truthy(xan_term_is_int_p(Id2, Terms)) of
                true ->
                    Pf = xan_s_cc_find_proof(Adj, Id1, Id2),
                    case (not (Pf =:= nil orelse Pf =:= [])) of
                        true -> xan_s_cc_collect_int_eqs_inner(Id1, al_cdr(Rest), Terms, Adj, [al_vec([Id1, Id2, Pf]) | Acc]);
                        false -> xan_s_cc_collect_int_eqs_inner(Id1, al_cdr(Rest), Terms, Adj, Acc)
                    end;
                false -> xan_s_cc_collect_int_eqs_inner(Id1, al_cdr(Rest), Terms, Adj, Acc)
            end
    end.

%% Collect integer-typed term pairs made equal by congruence closure for Nelson-Oppen propagation into the LIA solver.
xan_s_cc_collect_int_eqs_list(Tids, Terms, Adj, Acc) ->
    case ((Tids =:= nil orelse Tids =:= []) orelse al_null(al_cdr(Tids))) of
        true -> Acc;
        false ->
            Id1 = al_car(Tids),
            case al_truthy(xan_term_is_int_p(Id1, Terms)) of
                true -> xan_s_cc_collect_int_eqs_list(al_cdr(Tids), Terms, Adj, xan_s_cc_collect_int_eqs_inner(Id1, al_cdr(Tids), Terms, Adj, Acc));
                false -> xan_s_cc_collect_int_eqs_list(al_cdr(Tids), Terms, Adj, Acc)
            end
    end.

%% Harvest all CC-proved equalities between integer-typed terms to bridge into the LIA solver.
xan_s_cc_collect_int_eqs(Tids, Terms, Adj, Acc) ->
    case (al_len(Adj) =:= 0) of
        true -> Acc;
        false -> xan_s_cc_collect_int_eqs_list(maps:keys(Adj), Terms, Adj, Acc)
    end.

%% Solver state: (vec bank bank-n steps-rev active step-limit)
%% Append a derived linear inequality and its kernel-checkable proof step to the solver's CG bank.
xan_s_emit_step(St, Step, Lin) ->
    Bank = al_at(St, 0),
    Bn = al_at(St, 1),
    Srev = al_at(St, 2),
    Act = al_at(St, 3),
    Lim = al_at(St, 4),
    Nbank = al_put(Bank, Bn, Lin),
    al_vec([Nbank, al_wrap((Bn + 1)), [Step | Srev], [[Bn | Lin] | Act], Lim]).

%% Initialize the untrusted CG solver state from linear inequality hypotheses with a 6000-step budget.
% -spec xan_s_load_hyps(list(any()), integer(), xan_intanyumap(), list(any())) -> list(any()).
xan_s_load_hyps(Hyps, Idx, Bank, ActRev) ->
    case (Hyps =:= nil orelse Hyps =:= []) of
        true -> al_vec([Bank, Idx, nil, lists:reverse(ActRev), 6000]);
        false ->
            H = al_car(Hyps),
            xan_s_load_hyps(al_cdr(Hyps), al_wrap((Idx + 1)), al_put(Bank, Idx, H), [[Idx | H] | ActRev])
    end.

%% Return the bank index of the first constant contradiction (c0 <= 0, c0 > 0) in the active list.
xan_s_find_contra(Act) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> nil;
        false -> case al_truthy(xan_lin_is_contra_p(al_cdr(al_car(Act)))) of
            true -> al_car(al_car(Act));
            false -> xan_s_find_contra(al_cdr(Act))
        end
    end.

%% Inject CC int equalities into CG bank
xan_s_inject_cc_eqs(Eqs, St) ->
    case (Eqs =:= nil orelse Eqs =:= []) of
        true -> St;
        false ->
            E = al_car(Eqs),
            V1 = al_at(E, 0),
            V2 = al_at(E, 1),
            Pf = al_at(E, 2),
            St1 = xan_s_emit_step(St, ['teq-le', V1, V2, Pf, 1], xan_lin_sub(xan_lin_var(V1), xan_lin_var(V2))),
            St2 = xan_s_emit_step(St1, ['teq-le', V1, V2, Pf, -1], xan_lin_sub(xan_lin_var(V2), xan_lin_var(V1))),
            xan_s_inject_cc_eqs(al_cdr(Eqs), St2)
    end.

%% Inject fdiv-c, fmod-c, mul-sq axioms for terms in terms table
%% Find the matching constant-divisor 'fdiv-c term ID paired with an 'fmod-c remainder term.
xan_s_find_fdiv_c_pair(Tids, Terms, Va, D) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> nil;
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            case ((al_at(Td, 0) =:= 'fdiv-c') andalso (al_at(Td, 1) =:= Va) andalso (al_at(Td, 2) == D)) of
                true -> Tid;
                false -> xan_s_find_fdiv_c_pair(al_cdr(Tids), Terms, Va, D)
            end
    end.

%% Emit kernel-checkable mul-sq, fdiv-c, and fmod-c defining inequalities for static nonlinear terms.
xan_s_inject_static_nl(Tids, AllTids, Terms, St) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> St;
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            Tag = al_at(Td, 0),
            case ((Tag =:= mul) andalso (al_at(Td, 1) =:= al_at(Td, 2))) of
                true -> xan_s_inject_static_nl(al_cdr(Tids), AllTids, Terms, xan_s_emit_step(St, ['mul-sq', Tid], xan_lin_var_c(Tid, -1)));
                false -> case (Tag =:= 'fdiv-c') of
                    true -> Va = al_at(Td, 1),
                    D = al_at(Td, 2),
                    case (D == 0) of
                        true -> xan_s_inject_static_nl(al_cdr(Tids), AllTids, Terms, St);
                        false ->
                            L1 = case (D > 0) of
                                true -> xan_lin_sub(xan_lin_var_c(Tid, D), xan_lin_var(Va));
                                false -> xan_lin_sub(xan_lin_var(Va), xan_lin_var_c(Tid, D))
                            end,
                            L2 = case (D > 0) of
                                true -> xan_lin_add(xan_lin_sub(xan_lin_var(Va), xan_lin_var_c(Tid, D)), xan_lin_const((1 - D)));
                                false -> xan_lin_add(xan_lin_sub(xan_lin_var_c(Tid, D), xan_lin_var(Va)), xan_lin_const((D + 1)))
                            end,
                            St1 = xan_s_emit_step(St, ['fdiv-c', Tid, 1], L1),
                            St2 = xan_s_emit_step(St1, ['fdiv-c', Tid, 2], L2),
                            xan_s_inject_static_nl(al_cdr(Tids), AllTids, Terms, St2)
                    end;
                    false -> case (Tag =:= 'fmod-c') of
                        true -> Va_1 = al_at(Td, 1),
                        D_1 = al_at(Td, 2),
                        Qv = case (D_1 == 0) of
                            true -> nil;
                            false -> xan_s_find_fdiv_c_pair(AllTids, Terms, Va_1, D_1)
                        end,
                        case (Qv =:= nil orelse Qv =:= []) of
                            true -> xan_s_inject_static_nl(al_cdr(Tids), AllTids, Terms, St);
                            false ->
                                L1_1 = xan_lin_add(xan_lin_sub(xan_lin_var(Tid), xan_lin_var(Va_1)), xan_lin_var_c(Qv, D_1)),
                                L2_1 = xan_lin_sub(xan_lin_sub(xan_lin_var(Va_1), xan_lin_var(Tid)), xan_lin_var_c(Qv, D_1)),
                                L3 = case (D_1 > 0) of
                                    true -> xan_lin_var_c(Tid, -1);
                                    false -> xan_lin_var(Tid)
                                end,
                                L4 = case (D_1 > 0) of
                                    true -> xan_lin_add(xan_lin_var(Tid), xan_lin_const((1 - D_1)));
                                    false -> xan_lin_add(xan_lin_var_c(Tid, -1), xan_lin_const((D_1 + 1)))
                                end,
                                St1_1 = xan_s_emit_step(St, ['fmod-c', Tid, Qv, 1], L1_1),
                                St2_1 = xan_s_emit_step(St1_1, ['fmod-c', Tid, Qv, 2], L2_1),
                                St3 = xan_s_emit_step(St2_1, ['fmod-c', Tid, Qv, 3], L3),
                                St4 = xan_s_emit_step(St3, ['fmod-c', Tid, Qv, 4], L4),
                                xan_s_inject_static_nl(al_cdr(Tids), AllTids, Terms, St4)
                        end;
                        false -> xan_s_inject_static_nl(al_cdr(Tids), AllTids, Terms, St)
                    end
                end
            end
    end.

%% GCD normalize active list & deduplicate/subsume identical coeff vectors (keep max c0)
xan_s_gcd_norm_loop(Act, Bank, Bn, Srev, OutAct) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> al_vec([nil, Bank, Bn, Srev, lists:reverse(OutAct)]);
        false ->
            Item = al_car(Act),
            Idx = al_car(Item),
            Lin = al_cdr(Item),
            case al_truthy(xan_lin_is_contra_p(Lin)) of
                true -> al_vec([Idx, Bank, Bn, Srev, OutAct]);
                false -> case al_truthy(xan_lin_is_taut_p(Lin)) of
                    true -> xan_s_gcd_norm_loop(al_cdr(Act), Bank, Bn, Srev, OutAct);
                    false -> G = xan_lin_coeffs_gcd(al_cdr(Lin), 0),
                    case (G > 1) of
                        true ->
                            Nlin = xan_lin_cg_div(Lin, G),
                            case al_truthy(xan_lin_is_contra_p(Nlin)) of
                                true -> al_vec([Bn, al_put(Bank, Bn, Nlin), al_wrap((Bn + 1)), [['div', Idx, G] | Srev], OutAct]);
                                false -> case al_truthy(xan_lin_is_taut_p(Nlin)) of
                                    true -> xan_s_gcd_norm_loop(al_cdr(Act), Bank, Bn, Srev, OutAct);
                                    false -> xan_s_gcd_norm_loop(al_cdr(Act), al_put(Bank, Bn, Nlin), al_wrap((Bn + 1)), [['div', Idx, G] | Srev], [[Bn | Nlin] | OutAct])
                                end
                            end;
                        false -> xan_s_gcd_norm_loop(al_cdr(Act), Bank, Bn, Srev, [Item | OutAct])
                    end
                end
            end
    end.

%% Negate every variable coefficient in a sparse linear combination while preserving variable order.
xan_lin_neg_coeffs(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Cs),
            xan_lin_neg_coeffs(al_cdr(Cs), [[al_car(P) | (0 - al_cdr(P))] | Acc])
    end.

%% Deduplicate by structural coeff-alist key + instant 1-step opposite-sign contradiction check
%% Deduplicate active inequalities sharing the same coefficient vector, keeping only the tightest constant term.
% -spec xan_s_dedup_active_loop(list(any()), xan_anyumap(), list(any())) -> any().
xan_s_dedup_active_loop(Act, BestMap, KeyOrder) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> [nil | xan_s_dedup_collect(KeyOrder, BestMap, nil)];
        false ->
            Item = al_car(Act),
            Lin = al_cdr(Item),
            Cs = al_cdr(Lin),
            NegCs = xan_lin_neg_coeffs(Cs, nil),
            Opp = maps:get(NegCs, BestMap, nil),
            case ((not (Opp =:= nil orelse Opp =:= [])) andalso ((al_car(Lin) + al_car(al_cdr(Opp))) > 0)) of
                true -> [[Item | Opp]];
                false ->
                    Prev = maps:get(Cs, BestMap, nil),
                    case (not (Prev =:= nil orelse Prev =:= [])) of
                        true ->
                            case (al_car(Lin) > al_car(al_cdr(Prev))) of
                                true -> xan_s_dedup_active_loop(al_cdr(Act), al_put(BestMap, Cs, Item), KeyOrder);
                                false -> xan_s_dedup_active_loop(al_cdr(Act), BestMap, KeyOrder)
                            end;
                        false -> xan_s_dedup_active_loop(al_cdr(Act), al_put(BestMap, Cs, Item), [Cs | KeyOrder])
                    end
            end
    end.

%% Materialize the deduplicated active inequality list from the best-per-direction map.
xan_s_dedup_collect(Keys, BestMap, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false -> xan_s_dedup_collect(al_cdr(Keys), BestMap, [maps:get(al_car(Keys), BestMap, nil) | Acc])
    end.

%% Returns (cons contra-idx-or-nil updated-st)
xan_s_norm_and_dedup(St) ->
    Nr = xan_s_gcd_norm_loop(al_at(St, 3), al_at(St, 0), al_at(St, 1), al_at(St, 2), nil),
    case (not al_null(al_at(Nr, 0))) of
        true -> [al_at(Nr, 0) | al_vec([al_at(Nr, 1), al_at(Nr, 2), al_at(Nr, 3), nil, al_at(St, 4)])];
        false ->
            Dr = xan_s_dedup_active_loop(al_at(Nr, 4), #{}, nil),
            case (not al_null(al_car(Dr))) of
                true ->
                    Pair = al_car(Dr),
                    It1 = al_car(Pair),
                    It2 = al_cdr(Pair),
                    Bn = al_at(Nr, 2),
                    CLin = xan_lin_const((al_car(al_cdr(It1)) + al_car(al_cdr(It2)))),
                    Step = [comb, [[al_car(It1) | 1], [al_car(It2) | 1]]],
                    Nbank = al_put(al_at(Nr, 1), Bn, CLin),
                    [Bn | al_vec([Nbank, al_wrap((Bn + 1)), [Step | al_at(Nr, 3)], nil, al_at(St, 4)])];
                false -> [nil | al_vec([al_at(Nr, 1), al_at(Nr, 2), al_at(Nr, 3), al_cdr(Dr), al_at(St, 4)])]
            end
    end.

%% Collect tightest unit single-var bounds from active:
%% lo-map: v -> (cons k idx) meaning -v + k <= 0 (v >= k)
%% hi-map: v -> (cons k idx) meaning  v + k <= 0 (v <= -k)
% -spec xan_s_collect_bounds(list(any()), xan_intanyumap(), xan_intanyumap()) -> any().
xan_s_collect_bounds(Act, Lom, Him) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> [Lom | Him];
        false ->
            Item = al_car(Act),
            Idx = al_car(Item),
            Lin = al_cdr(Item),
            Cs = al_cdr(Lin),
            case ((is_list(Cs) andalso Cs =/= []) andalso al_null(al_cdr(Cs))) of
                true ->
                    V = al_car(al_car(Cs)),
                    S = al_cdr(al_car(Cs)),
                    K = al_car(Lin),
                    case (S == -1) of
                        true -> Old = maps:get(V, Lom, nil),
                        case ((Old =:= nil orelse Old =:= []) orelse (K > al_car(Old))) of
                            true -> xan_s_collect_bounds(al_cdr(Act), al_put(Lom, V, [K | Idx]), Him);
                            false -> xan_s_collect_bounds(al_cdr(Act), Lom, Him)
                        end;
                        false -> case (S == 1) of
                            true -> Old_1 = maps:get(V, Him, nil),
                            case ((Old_1 =:= nil orelse Old_1 =:= []) orelse (K > al_car(Old_1))) of
                                true -> xan_s_collect_bounds(al_cdr(Act), Lom, al_put(Him, V, [K | Idx]));
                                false -> xan_s_collect_bounds(al_cdr(Act), Lom, Him)
                            end;
                            false -> xan_s_collect_bounds(al_cdr(Act), Lom, Him)
                        end
                    end;
                false -> xan_s_collect_bounds(al_cdr(Act), Lom, Him)
            end
    end.

%% Emit McCormick + mul-const + fdiv-var steps using discovered bounds
%% Emit one McCormick bilinear envelope inequality for a 'mul term from a pair of unit bounds on its factors.
xan_s_emit_one_mccormick(Mv, Va, Vb, B1, S1, B2, S2, St, Done) ->
    case ((B1 =:= nil orelse B1 =:= []) orelse (B2 =:= nil orelse B2 =:= [])) of
        true -> [St | Done];
        false ->
            I1 = al_cdr(B1),
            K1 = al_car(B1),
            I2 = al_cdr(B2),
            K2 = al_car(B2),
            Dk = ("mc:" ++ al_str(Mv) ++ ":" ++ al_str(I1) ++ ":" ++ al_str(I2)),
            case maps:is_key(Dk, Done) of
                true -> [St | Done];
                false ->
                    L0 = xan_lin_const((0 - (K1 * K2))),
                    L1 = xan_lin_add(L0, xan_lin_var_c(Mv, (0 - (S1 * S2)))),
                    L2 = xan_lin_add(L1, xan_lin_var_c(Va, (0 - (S1 * K2)))),
                    L3 = xan_lin_add(L2, xan_lin_var_c(Vb, (0 - (S2 * K1)))),
                    St1 = xan_s_emit_step(St, [mccormick, Mv, I1, I2], L3),
                    [St1 | al_put(Done, Dk, true)]
            end
    end.

%% Locate the paired 'fmod remainder and 'mul quotient*divisor terms for a variable-divisor 'fdiv term.
xan_s_find_fmod_and_mul(Tids, Terms, Va, Vd, Qv) ->
    xan_s_find_fmod_and_mul_loop(Tids, Terms, Va, Vd, Qv, nil, nil).

%% Scan term descriptors to match 'fmod(a, d) and 'mul(q, d) for a variable floor-division term.
xan_s_find_fmod_and_mul_loop(Tids, Terms, Va, Vd, Qv, Rv, Pv) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> [Rv | Pv];
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            Tag = al_at(Td, 0),
            Nrv = case ((Rv =:= nil orelse Rv =:= []) andalso (Tag =:= fmod) andalso (al_at(Td, 1) =:= Va) andalso (al_at(Td, 2) =:= Vd)) of
                true -> Tid;
                false -> Rv
            end,
            Npv = case ((Pv =:= nil orelse Pv =:= []) andalso (Tag =:= mul) andalso (al_at(Td, 1) =:= Qv) andalso (al_at(Td, 2) =:= Vd)) of
                true -> Tid;
                false -> Pv
            end,
            xan_s_find_fmod_and_mul_loop(al_cdr(Tids), Terms, Va, Vd, Qv, Nrv, Npv)
    end.

%% Emit mul-const, McCormick bilinear envelopes, and variable-divisor fdiv-var axioms using discovered unit bounds.
xan_s_enrich_nl(Tids, AllTids, Terms, Lom, Him, St, Done) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> [St | Done];
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            Tag = al_at(Td, 0),
            case (Tag =:= mul) of
                true -> Va = al_at(Td, 1),
                Vb = al_at(Td, 2),
                Loa = maps:get(Va, Lom, nil),
                Hia = maps:get(Va, Him, nil),
                Lob = maps:get(Vb, Lom, nil),
                Hib = maps:get(Vb, Him, nil),
                R0 = case ((not (Loa =:= nil orelse Loa =:= [])) andalso (not (Hia =:= nil orelse Hia =:= [])) andalso ((al_car(Loa) + al_car(Hia)) == 0) andalso (not maps:is_key(("mc0:" ++ al_str(Tid)), Done))) of
                    true ->
                        C = al_car(Loa),
                        EqLin = xan_lin_sub(xan_lin_var(Tid), xan_lin_var_c(Vb, C)),
                        S1 = xan_s_emit_step(St, ['mul-const', Tid, 0, al_cdr(Hia), al_cdr(Loa), 1], EqLin),
                        S2 = xan_s_emit_step(S1, ['mul-const', Tid, 0, al_cdr(Hia), al_cdr(Loa), -1], xan_lin_neg(EqLin)),
                        [S2 | al_put(Done, ("mc0:" ++ al_str(Tid)), true)];
                    false -> [St | Done]
                end,
                R1 = case ((not (Lob =:= nil orelse Lob =:= [])) andalso (not (Hib =:= nil orelse Hib =:= [])) andalso ((al_car(Lob) + al_car(Hib)) == 0) andalso (not maps:is_key(("mc1:" ++ al_str(Tid)), al_cdr(R0)))) of
                    true ->
                        C_1 = al_car(Lob),
                        EqLin_1 = xan_lin_sub(xan_lin_var(Tid), xan_lin_var_c(Va, C_1)),
                        S1_1 = xan_s_emit_step(al_car(R0), ['mul-const', Tid, 1, al_cdr(Hib), al_cdr(Lob), 1], EqLin_1),
                        S2_1 = xan_s_emit_step(S1_1, ['mul-const', Tid, 1, al_cdr(Hib), al_cdr(Lob), -1], xan_lin_neg(EqLin_1)),
                        [S2_1 | al_put(al_cdr(R0), ("mc1:" ++ al_str(Tid)), true)];
                    false -> R0
                end,
                R2 = xan_s_emit_one_mccormick(Tid, Va, Vb, Loa, -1, Lob, -1, al_car(R1), al_cdr(R1)),
                R3 = xan_s_emit_one_mccormick(Tid, Va, Vb, Hia, 1, Hib, 1, al_car(R2), al_cdr(R2)),
                R4 = xan_s_emit_one_mccormick(Tid, Va, Vb, Loa, -1, Hib, 1, al_car(R3), al_cdr(R3)),
                R5 = xan_s_emit_one_mccormick(Tid, Va, Vb, Hia, 1, Lob, -1, al_car(R4), al_cdr(R4)),
                xan_s_enrich_nl(al_cdr(Tids), AllTids, Terms, Lom, Him, al_car(R5), al_cdr(R5));
                false -> case (Tag =:= fdiv) of
                    true -> Va_1 = al_at(Td, 1),
                    Vd = al_at(Td, 2),
                    Lod = maps:get(Vd, Lom, nil),
                    Hid = maps:get(Vd, Him, nil),
                    IsPos = ((not (Lod =:= nil orelse Lod =:= [])) andalso (al_car(Lod) >= 1)),
                    IsNeg = ((not (Hid =:= nil orelse Hid =:= [])) andalso (al_car(Hid) >= 1)),
                    Dk = ("fdv:" ++ al_str(Tid)),
                    case ((al_truthy(IsPos) orelse al_truthy(IsNeg)) andalso (not maps:is_key(Dk, Done))) of
                        true ->
                            Rp = xan_s_find_fmod_and_mul(AllTids, Terms, Va_1, Vd, Tid),
                            Rv = al_car(Rp),
                            Pv = al_cdr(Rp),
                            case ((Rv =:= nil orelse Rv =:= []) orelse (Pv =:= nil orelse Pv =:= [])) of
                                true -> xan_s_enrich_nl(al_cdr(Tids), AllTids, Terms, Lom, Him, St, Done);
                                false ->
                                    Isign = case al_truthy(IsPos) of
                                        true -> al_cdr(Lod);
                                        false -> al_cdr(Hid)
                                    end,
                                    L1 = xan_lin_sub(xan_lin_add(xan_lin_var(Pv), xan_lin_var(Rv)), xan_lin_var(Va_1)),
                                    L2 = xan_lin_sub(xan_lin_var(Va_1), xan_lin_add(xan_lin_var(Pv), xan_lin_var(Rv))),
                                    L3 = case al_truthy(IsPos) of
                                        true -> xan_lin_var_c(Rv, -1);
                                        false -> xan_lin_var(Rv)
                                    end,
                                    L4 = case al_truthy(IsPos) of
                                        true -> xan_lin_add(xan_lin_sub(xan_lin_var(Rv), xan_lin_var(Vd)), xan_lin_const(1));
                                        false -> xan_lin_add(xan_lin_sub(xan_lin_var(Vd), xan_lin_var(Rv)), xan_lin_const(1))
                                    end,
                                    S1_2 = xan_s_emit_step(St, ['fdiv-var', Tid, Rv, Pv, Isign, 1], L1),
                                    S2_2 = xan_s_emit_step(S1_2, ['fdiv-var', Tid, Rv, Pv, Isign, 2], L2),
                                    S3 = xan_s_emit_step(S2_2, ['fdiv-var', Tid, Rv, Pv, Isign, 3], L3),
                                    S4 = xan_s_emit_step(S3, ['fdiv-var', Tid, Rv, Pv, Isign, 4], L4),
                                    xan_s_enrich_nl(al_cdr(Tids), AllTids, Terms, Lom, Him, S4, al_put(Done, Dk, true))
                            end;
                        false -> xan_s_enrich_nl(al_cdr(Tids), AllTids, Terms, Lom, Him, St, Done)
                    end;
                    false -> xan_s_enrich_nl(al_cdr(Tids), AllTids, Terms, Lom, Him, St, Done)
                end
            end
    end.

%% Polynomial equality shortcut over linear defs + mul terms (structural HAMT keys, zero string allocs!)
%% Collect opposite inequality pairs (l <= 0 and -l <= 0) representing exact linear equalities in the active set.
xan_s_find_lin_defs(Act, SeenMap) ->
    xan_s_find_eq_pairs(Act, #{}, nil).

%% Hash-match opposing active inequalities (l and -l) to identify exact equalities in O(n).
% -spec xan_s_find_eq_pairs(list(any()), xan_anyumap(), list(any())) -> list(any()).
xan_s_find_eq_pairs(Act, Tbl, Eqs) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> Eqs;
        false ->
            It = al_car(Act),
            Lin = al_cdr(It),
            NegLin = xan_lin_neg(Lin),
            Hit = maps:get(NegLin, Tbl, nil),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> xan_s_find_eq_pairs(al_cdr(Act), Tbl, [[It | Hit] | Eqs]);
                false -> xan_s_find_eq_pairs(al_cdr(Act), al_put(Tbl, Lin, It), Eqs)
            end
    end.

%% Iteratively extract acyclic lin-def and mul-def polynomial definitions for the polynomial contradiction shortcut.
xan_s_build_poly_defs(EqPairs, MulTids, Terms, Pmap, DstepsRev, Rounds) ->
    case (Rounds =< 0) of
        true -> [Pmap | lists:reverse(DstepsRev)];
        false ->
            R1 = xan_s_poly_def_pass_eqs(EqPairs, Pmap, DstepsRev, nil),
            R2 = xan_s_poly_def_pass_muls(MulTids, Terms, al_at(R1, 0), al_at(R1, 1), al_at(R1, 2)),
            case al_null(al_at(R2, 2)) of
                true -> [al_at(R2, 0) | lists:reverse(al_at(R2, 1))];
                false -> xan_s_build_poly_defs(EqPairs, MulTids, Terms, al_at(R2, 0), al_at(R2, 1), al_wrap((Rounds - 1)))
            end
    end.

%% Choose an undefined variable with coefficient +1 or -1 in a linear equality to turn into a lin-def.
xan_s_find_undef_unit_var(Cs, Pmap) ->
    xan_s_find_undef_unit_loop(Cs, Pmap, nil).

%% Pick the largest-ID undefined unit-coefficient variable in a linear equality.
xan_s_find_undef_unit_loop(Cs, Pmap, Best) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Best;
        false ->
            P = al_car(Cs),
            V = al_car(P),
            C = al_cdr(P),
            case (((C == 1) orelse (C == -1)) andalso (not maps:is_key(V, Pmap))) of
                true ->
                    case ((Best =:= nil orelse Best =:= []) orelse (V > al_car(Best))) of
                        true -> xan_s_find_undef_unit_loop(al_cdr(Cs), Pmap, P);
                        false -> xan_s_find_undef_unit_loop(al_cdr(Cs), Pmap, Best)
                    end;
                false -> xan_s_find_undef_unit_loop(al_cdr(Cs), Pmap, Best)
            end
    end.

%% Run one pass recording 'lin-def polynomial definitions from discovered linear equalities.
xan_s_poly_def_pass_eqs(Eqs, Pmap, DstepsRev, Changed) ->
    case (Eqs =:= nil orelse Eqs =:= []) of
        true -> al_vec([Pmap, DstepsRev, Changed]);
        false ->
            Ep = al_car(Eqs),
            It1 = al_car(Ep),
            It2 = al_cdr(Ep),
            L1 = al_cdr(It1),
            Uv = xan_s_find_undef_unit_var(al_cdr(L1), Pmap),
            case (Uv =:= nil orelse Uv =:= []) of
                true -> xan_s_poly_def_pass_eqs(al_cdr(Eqs), Pmap, DstepsRev, Changed);
                false ->
                    V = al_car(Uv),
                    C = al_cdr(Uv),
                    PosIt = case (C == 1) of
                        true -> It1;
                        false -> It2
                    end,
                    NegIt = case (C == 1) of
                        true -> It2;
                        false -> It1
                    end,
                    Pl = al_cdr(PosIt),
                    Pv = xan_k_poly_of_lin_rhs(V, al_car(Pl), al_cdr(Pl), Pmap),
                    xan_s_poly_def_pass_eqs(al_cdr(Eqs), al_put(Pmap, V, Pv), [['lin-def', V, al_car(PosIt), al_car(NegIt)] | DstepsRev], true)
            end
    end.

%% Run one pass recording 'mul-def polynomial definitions for 'mul terms.
xan_s_poly_def_pass_muls(Tids, Terms, Pmap, DstepsRev, Changed) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> al_vec([Pmap, DstepsRev, Changed]);
        false ->
            V = al_car(Tids),
            Td = maps:get(V, Terms, nil),
            case ((al_at(Td, 0) =:= mul) andalso (not maps:is_key(V, Pmap))) of
                true ->
                    Va = al_at(Td, 1),
                    Vb = al_at(Td, 2),
                    Pa = al_map_get_or(Pmap, Va, xan_poly_var(Va)),
                    Pb = al_map_get_or(Pmap, Vb, xan_poly_var(Vb)),
                    Pv = xan_poly_mul(Pa, Pb),
                    xan_s_poly_def_pass_muls(al_cdr(Tids), Terms, al_put(Pmap, V, Pv), [['mul-def', V] | DstepsRev], true);
                false -> xan_s_poly_def_pass_muls(al_cdr(Tids), Terms, Pmap, DstepsRev, Changed)
            end
    end.

%% Attempt to refute the active set by finding a strict inequality v1 < v2 whose polynomial normal forms are equal.
xan_s_try_poly_contra(Act, AllTids, Terms, St) ->
    Eqs = xan_s_find_eq_pairs(Act, #{}, nil),
    Pr = xan_s_build_poly_defs(Eqs, AllTids, Terms, #{}, nil, 12),
    Pmap = al_car(Pr),
    Dsteps = al_cdr(Pr),
    xan_s_scan_poly_strict(Act, Pmap, Dsteps, St).

%% Scan active strict difference inequalities (v1 - v2 + k <= 0, k > 0) for matching polynomials and emit 'poly-eq.
xan_s_scan_poly_strict(Act, Pmap, Dsteps, St) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> nil;
        false ->
            It = al_car(Act),
            Idx = al_car(It),
            Lin = al_cdr(It),
            Cs = al_cdr(Lin),
            case ((al_car(Lin) > 0) andalso (is_list(Cs) andalso Cs =/= []) andalso al_pairp(al_cdr(Cs)) andalso al_null(al_cdr(al_cdr(Cs)))) of
                true ->
                    P1 = al_car(Cs),
                    P2 = al_car(al_cdr(Cs)),
                    V1 = al_car(P1),
                    C1 = al_cdr(P1),
                    V2 = al_car(P2),
                    C2 = al_cdr(P2),
                    case (((C1 + C2) == 0) andalso ((C1 == 1) orelse (C1 == -1))) of
                        true ->
                            Pv1 = al_map_get_or(Pmap, V1, xan_poly_var(V1)),
                            Pv2 = al_map_get_or(Pmap, V2, xan_poly_var(V2)),
                            case (Pv1 =:= Pv2) of
                                true ->
                                    Side = case (C1 == 1) of
                                        true -> -1;
                                        false -> 1
                                    end,
                                    PeqLin = case (C1 == 1) of
                                        true -> xan_lin_sub(xan_lin_var(V2), xan_lin_var(V1));
                                        false -> xan_lin_sub(xan_lin_var(V1), xan_lin_var(V2))
                                    end,
                                    St1 = xan_s_emit_step(St, ['poly-eq', V1, V2, Dsteps, Side], PeqLin),
                                    PeqIdx = al_wrap((al_at(St1, 1) - 1)),
                                    CLin = xan_lin_add(Lin, PeqLin),
                                    St2 = xan_s_emit_step(St1, [comb, [[Idx | 1], [PeqIdx | 1]]], CLin),
                                    CIdx = al_wrap((al_at(St2, 1) - 1)),
                                    [cg, lists:reverse(al_at(St2, 2)), CIdx];
                                false -> xan_s_scan_poly_strict(al_cdr(Act), Pmap, Dsteps, St)
                            end;
                        false -> xan_s_scan_poly_strict(al_cdr(Act), Pmap, Dsteps, St)
                    end;
                false -> xan_s_scan_poly_strict(al_cdr(Act), Pmap, Dsteps, St)
            end
    end.

%% Collect variables used as operands OR results of mul/fdiv/fmod so unit-eq elim preserves NL structure
xan_s_collect_nl_vars(Tids, Terms, M) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> M;
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            Tag = al_at(Td, 0),
            case ((Tag =:= mul) orelse (Tag =:= fdiv) orelse (Tag =:= fmod)) of
                true -> xan_s_collect_nl_vars(al_cdr(Tids), Terms, al_put(al_put(al_put(M, Tid, true), al_at(Td, 1), true), al_at(Td, 2), true));
                false -> xan_s_collect_nl_vars(al_cdr(Tids), Terms, M)
            end
    end.

%% Unit-coefficient equality substitution pass (prefers largest non-NL unit var)
xan_s_find_unit_eq(Eqs, NlVars) ->
    case (Eqs =:= nil orelse Eqs =:= []) of
        true -> nil;
        false ->
            Ep = al_car(Eqs),
            It1 = al_car(Ep),
            It2 = al_cdr(Ep),
            L1 = al_cdr(It1),
            Uv = xan_s_pick_unit_var(al_cdr(L1), NlVars, nil),
            case (not (Uv =:= nil orelse Uv =:= [])) of
                true -> al_vec([al_car(Uv), al_cdr(Uv), It1, It2]);
                false -> xan_s_find_unit_eq(al_cdr(Eqs), NlVars)
            end
    end.

%% Select the largest-ID non-NL variable with coefficient +/-1 for Gaussian unit-equality elimination.
xan_s_pick_unit_var(Cs, NlVars, Best) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Best;
        false ->
            P = al_car(Cs),
            case (((al_cdr(P) == 1) orelse (al_cdr(P) == -1)) andalso (not maps:is_key(al_car(P), NlVars))) of
                true ->
                    case ((Best =:= nil orelse Best =:= []) orelse (al_car(P) > al_car(Best))) of
                        true -> xan_s_pick_unit_var(al_cdr(Cs), NlVars, P);
                        false -> xan_s_pick_unit_var(al_cdr(Cs), NlVars, Best)
                    end;
                false -> xan_s_pick_unit_var(al_cdr(Cs), NlVars, Best)
            end
    end.

%% Substitute a unit equality across all other active inequalities using certified positive-weight 'comb steps.
xan_s_subst_var_loop(Act, V, PosIdx, PosLin, NegIdx, NegLin, Bank, Bn, Srev, OutAct) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> al_vec([nil, Bank, Bn, Srev, lists:reverse(OutAct)]);
        false ->
            It = al_car(Act),
            Idx = al_car(It),
            Lin = al_cdr(It),
            case ((Idx =:= PosIdx) orelse (Idx =:= NegIdx)) of
                true -> xan_s_subst_var_loop(al_cdr(Act), V, PosIdx, PosLin, NegIdx, NegLin, Bank, Bn, Srev, OutAct);
                false ->
                    C = xan_lin_coeff(al_cdr(Lin), V),
                    case (C == 0) of
                        true -> xan_s_subst_var_loop(al_cdr(Act), V, PosIdx, PosLin, NegIdx, NegLin, Bank, Bn, Srev, [It | OutAct]);
                        false ->
                            UseIdx = case (C > 0) of
                                true -> NegIdx;
                                false -> PosIdx
                            end,
                            UseLin = case (C > 0) of
                                true -> NegLin;
                                false -> PosLin
                            end,
                            W = xan_abs(C),
                            Nlin = xan_lin_add(Lin, xan_lin_scale(UseLin, W)),
                            Step = [comb, [[Idx | 1], [UseIdx | W]]],
                            case al_truthy(xan_lin_is_contra_p(Nlin)) of
                                true -> al_vec([Bn, al_put(Bank, Bn, Nlin), al_wrap((Bn + 1)), [Step | Srev], OutAct]);
                                false -> case al_truthy(xan_lin_is_taut_p(Nlin)) of
                                    true -> xan_s_subst_var_loop(al_cdr(Act), V, PosIdx, PosLin, NegIdx, NegLin, Bank, Bn, Srev, OutAct);
                                    false -> xan_s_subst_var_loop(al_cdr(Act), V, PosIdx, PosLin, NegIdx, NegLin, al_put(Bank, Bn, Nlin), al_wrap((Bn + 1)), [Step | Srev], [[Bn | Nlin] | OutAct])
                                end
                            end
                    end
            end
    end.

%% Returns (vec contra-idx-or-nil st eq-trace)
xan_s_elim_unit_eqs(St, NlVars, EqTrace, MaxIters) ->
    case (MaxIters =< 0) of
        true -> al_vec([nil, St, EqTrace]);
        false ->
            Eqs = xan_s_find_eq_pairs(al_at(St, 3), #{}, nil),
            U = xan_s_find_unit_eq(Eqs, NlVars),
            case (U =:= nil orelse U =:= []) of
                true -> al_vec([nil, St, EqTrace]);
                false ->
                    V = al_at(U, 0),
                    C = al_at(U, 1),
                    It1 = al_at(U, 2),
                    It2 = al_at(U, 3),
                    PosIt = case (C == 1) of
                        true -> It1;
                        false -> It2
                    end,
                    NegIt = case (C == 1) of
                        true -> It2;
                        false -> It1
                    end,
                    Sr = xan_s_subst_var_loop(al_at(St, 3), V, al_car(PosIt), al_cdr(PosIt), al_car(NegIt), al_cdr(NegIt), al_at(St, 0), al_at(St, 1), al_at(St, 2), nil),
                    case (not al_null(al_at(Sr, 0))) of
                        true -> al_vec([al_at(Sr, 0), al_vec([al_at(Sr, 1), al_at(Sr, 2), al_at(Sr, 3), nil, al_at(St, 4)]), EqTrace]);
                        false ->
                            St1 = al_vec([al_at(Sr, 1), al_at(Sr, 2), al_at(Sr, 3), al_at(Sr, 4), al_at(St, 4)]),
                            Nr = xan_s_norm_and_dedup(St1),
                            case (not al_null(al_car(Nr))) of
                                true -> al_vec([al_car(Nr), al_cdr(Nr), EqTrace]);
                                false -> xan_s_elim_unit_eqs(al_cdr(Nr), NlVars, [al_vec([V, [PosIt], [NegIt]]) | EqTrace], al_wrap((MaxIters - 1)))
                            end
                    end
            end
    end.

%% Fourier-Motzkin variable selection (minimum fill-in |pos|*|neg|) with linear !map counters
% -spec xan_s_count_signs_fused(list(any()), list(any()), xan_intcntumap(), xan_intcntumap(), xan_intlist(), xan_intuset()) -> any().
xan_s_count_signs_fused(Act, Cs, Pcnt, Ncnt, Vlist, Seen) ->
    case (not (Cs =:= nil orelse Cs =:= [])) of
        true -> P = al_car(Cs),
        V = al_car(P),
        C = al_cdr(P),
        IsNew = (not maps:is_key(V, Seen)),
        Vlist1 = case al_truthy(IsNew) of
            true -> [V | Vlist];
            false -> Vlist
        end,
        Seen1 = case al_truthy(IsNew) of
            true -> al_put(Seen, V, true);
            false -> Seen
        end,
        OldP = case (C > 0) of
            true -> al_map_get_or(Pcnt, V, 0);
            false -> 0
        end,
        Pcnt1 = case (C > 0) of
            true -> al_put(Pcnt, V, al_wrap((OldP + 1)));
            false -> Pcnt
        end,
        OldN = case (C < 0) of
            true -> al_map_get_or(Ncnt, V, 0);
            false -> 0
        end,
        Ncnt1 = case (C < 0) of
            true -> al_put(Ncnt, V, al_wrap((OldN + 1)));
            false -> Ncnt
        end,
        xan_s_count_signs_fused(Act, al_cdr(Cs), Pcnt1, Ncnt1, Vlist1, Seen1);
        false -> case (not (Act =:= nil orelse Act =:= [])) of
            true -> xan_s_count_signs_fused(al_cdr(Act), al_cdr(al_cdr(al_car(Act))), Pcnt, Ncnt, Vlist, Seen);
            false -> xan_s_pick_best_var(Vlist, Pcnt, Ncnt, nil, 0)
        end
    end.

%% Select the next Fourier-Motzkin elimination variable minimizing |pos| * |neg| fill-in.
% -spec xan_s_pick_best_var(xan_intlist(), #{integer() => integer()}, #{integer() => integer()}, any(), any()) -> any().
xan_s_pick_best_var(Vlist, Pcnt, Ncnt, BestV, BestScore) ->
    case (Vlist =:= nil orelse Vlist =:= []) of
        true -> BestV;
        false ->
            V = al_car(Vlist),
            Pc = al_map_get_or(Pcnt, V, 0),
            Nc = al_map_get_or(Ncnt, V, 0),
            Sc = (Pc * Nc),
            case ((BestV =:= nil orelse BestV =:= []) orelse (Sc < BestScore)) of
                true -> xan_s_pick_best_var(al_cdr(Vlist), Pcnt, Ncnt, V, Sc);
                false -> xan_s_pick_best_var(al_cdr(Vlist), Pcnt, Ncnt, BestV, BestScore)
            end
    end.

%% Partition active inequalities into positive-, negative-, and zero-coefficient buckets for a chosen variable.
xan_s_part_by_var(Act, V, Pos, Neg, Zero) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> al_vec([lists:reverse(Pos), lists:reverse(Neg), lists:reverse(Zero)]);
        false ->
            It = al_car(Act),
            C = xan_lin_coeff(al_cdr(al_cdr(It)), V),
            case (C > 0) of
                true -> xan_s_part_by_var(al_cdr(Act), V, [It | Pos], Neg, Zero);
                false -> case (C < 0) of
                    true -> xan_s_part_by_var(al_cdr(Act), V, Pos, [It | Neg], Zero);
                    false -> xan_s_part_by_var(al_cdr(Act), V, Pos, Neg, [It | Zero])
                end
            end
    end.

%% Eliminate one variable between a single positive inequality and all negative inequalities via GCD-scaled 'comb steps.
xan_s_fm_cross_inner(Ip, Lp, A, Negs, V, Bank, Bn, Srev, OutAct, Lim) ->
    case (Negs =:= nil orelse Negs =:= []) of
        true -> al_vec([nil, Bank, Bn, Srev, OutAct]);
        false -> case (Bn >= Lim) of
            true -> al_vec([budget, Bank, Bn, Srev, OutAct]);
            false -> Nit = al_car(Negs),
            In = al_car(Nit),
            Ln = al_cdr(Nit),
            B = (0 - xan_lin_coeff(al_cdr(Ln), V)),
            G = xan_gcd(A, B),
            Wp = al_div(B, G),
            Wq = al_div(A, G),
            Nlin = xan_lin_add(xan_lin_scale(Lp, Wp), xan_lin_scale(Ln, Wq)),
            Step = [comb, [[Ip | Wp], [In | Wq]]],
            case al_truthy(xan_lin_is_contra_p(Nlin)) of
                true -> al_vec([Bn, al_put(Bank, Bn, Nlin), al_wrap((Bn + 1)), [Step | Srev], OutAct]);
                false -> case al_truthy(xan_lin_is_taut_p(Nlin)) of
                    true -> xan_s_fm_cross_inner(Ip, Lp, A, al_cdr(Negs), V, Bank, Bn, Srev, OutAct, Lim);
                    false -> xan_s_fm_cross_inner(Ip, Lp, A, al_cdr(Negs), V, al_put(Bank, Bn, Nlin), al_wrap((Bn + 1)), [Step | Srev], [[Bn | Nlin] | OutAct], Lim)
                end
            end
        end
    end.

%% Compute all pairwise Fourier-Motzkin cross-combinations for one variable elimination step within the budget.
xan_s_fm_cross(Pos, Negs, V, Bank, Bn, Srev, OutAct, Lim) ->
    case (Pos =:= nil orelse Pos =:= []) of
        true -> al_vec([nil, Bank, Bn, Srev, OutAct]);
        false ->
            Pit = al_car(Pos),
            Ip = al_car(Pit),
            Lp = al_cdr(Pit),
            A = xan_lin_coeff(al_cdr(Lp), V),
            Ir = xan_s_fm_cross_inner(Ip, Lp, A, Negs, V, Bank, Bn, Srev, OutAct, Lim),
            case (not al_null(al_at(Ir, 0))) of
                true -> Ir;
                false -> xan_s_fm_cross(al_cdr(Pos), Negs, V, al_at(Ir, 1), al_at(Ir, 2), al_at(Ir, 3), al_at(Ir, 4), Lim)
            end
    end.

%% FM loop -> (vec status contra-idx-or-nil st trace) where status in 'contra | 'sat | 'budget
xan_s_fm_loop(St, Trace) ->
    Act = al_at(St, 3),
    case (Act =:= nil orelse Act =:= []) of
        true -> al_vec([sat, nil, St, Trace]);
        false -> case (al_at(St, 1) >= al_at(St, 4)) of
            true -> al_vec([budget, nil, St, Trace]);
            false -> V = xan_s_count_signs_fused(Act, nil, #{}, #{}, nil, #{}),
            case (V =:= nil orelse V =:= []) of
                true -> al_vec([sat, nil, St, Trace]);
                false ->
                    Pv = xan_s_part_by_var(Act, V, nil, nil, nil),
                    Pos = al_at(Pv, 0),
                    Neg = al_at(Pv, 1),
                    Zero = al_at(Pv, 2),
                    Ntrace = [al_vec([V, Pos, Neg]) | Trace],
                    case ((Pos =:= nil orelse Pos =:= []) orelse (Neg =:= nil orelse Neg =:= [])) of
                        true -> xan_s_fm_loop(al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), Zero, al_at(St, 4)]), Ntrace);
                        false -> case (xan_proper_list_len(Zero) > 350) of
                            true -> al_vec([budget, nil, St, Trace]);
                            false -> Cr = xan_s_fm_cross(Pos, Neg, V, al_at(St, 0), al_at(St, 1), al_at(St, 2), Zero, al_at(St, 4)),
                            case (al_at(Cr, 0) =:= budget) of
                                true -> al_vec([budget, nil, St, Trace]);
                                false -> case (not al_null(al_at(Cr, 0))) of
                                    true -> al_vec([contra, al_at(Cr, 0), al_vec([al_at(Cr, 1), al_at(Cr, 2), al_at(Cr, 3), nil, al_at(St, 4)]), Ntrace]);
                                    false -> St1 = al_vec([al_at(Cr, 1), al_at(Cr, 2), al_at(Cr, 3), al_at(Cr, 4), al_at(St, 4)]),
                                    Nr = xan_s_norm_and_dedup(St1),
                                    case (not al_null(al_car(Nr))) of
                                        true -> al_vec([contra, al_car(Nr), al_cdr(Nr), Ntrace]);
                                        false -> xan_s_fm_loop(al_cdr(Nr), Ntrace)
                                    end
                                end
                            end
                        end
                    end
            end
        end
    end.

%% Exact Rational Witness Back-Substitution to Detect Integer Gaps for Branch-and-Bound
%% Rational: (cons num den) with den > 0
xan_rat_le_p(R1, R2) ->
    ((al_car(R1) * al_cdr(R2)) =< (al_car(R2) * al_cdr(R1))).

%% Return the larger of two exact rational numbers (treating nil as -infinity).
xan_rat_max(R1, R2) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> R2;
        false -> case (R2 =:= nil orelse R2 =:= []) of
            true -> R1;
            false -> case al_truthy(xan_rat_le_p(R1, R2)) of
                true -> R2;
                false -> R1
            end
        end
    end.

%% Return the smaller of two exact rational numbers (treating nil as +infinity).
xan_rat_min(R1, R2) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> R2;
        false -> case (R2 =:= nil orelse R2 =:= []) of
            true -> R1;
            false -> case al_truthy(xan_rat_le_p(R1, R2)) of
                true -> R1;
                false -> R2
            end
        end
    end.

%% Evaluate all already-assigned variables in a linear form during exact rational back-substitution.
xan_eval_other_vars(Cs, SkipV, Asgn, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Cs),
            U = al_car(P),
            C = al_cdr(P),
            case (U =:= SkipV) of
                true -> xan_eval_other_vars(al_cdr(Cs), SkipV, Asgn, Acc);
                false ->
                    Val = al_map_get_or(Asgn, U, 0),
                    xan_eval_other_vars(al_cdr(Cs), SkipV, Asgn, (Acc + (C * Val)))
            end
    end.

%% For c*v + rest <= 0 with c > 0 => v <= (-rest)/c
xan_trace_upper(Pos, V, Asgn, Best) ->
    case (Pos =:= nil orelse Pos =:= []) of
        true -> Best;
        false ->
            Lin = al_cdr(al_car(Pos)),
            C = xan_lin_coeff(al_cdr(Lin), V),
            Rest = (al_car(Lin) + xan_eval_other_vars(al_cdr(Lin), V, Asgn, 0)),
            Cand = [(0 - Rest) | C],
            xan_trace_upper(al_cdr(Pos), V, Asgn, xan_rat_min(Best, Cand))
    end.

%% For (-b)*v + rest <= 0 with b > 0 => v >= rest/b
xan_trace_lower(Neg, V, Asgn, Best) ->
    case (Neg =:= nil orelse Neg =:= []) of
        true -> Best;
        false ->
            Lin = al_cdr(al_car(Neg)),
            B = (0 - xan_lin_coeff(al_cdr(Lin), V)),
            Rest = (al_car(Lin) + xan_eval_other_vars(al_cdr(Lin), V, Asgn, 0)),
            Cand = [Rest | B],
            xan_trace_lower(al_cdr(Neg), V, Asgn, xan_rat_max(Best, Cand))
    end.

%% Returns (cons 'int-sat asgn) or (cons 'gap (cons v k)) where v has fractional gap at floor(hi)=k
xan_s_backsub_int(Trace, Asgn) ->
    case (Trace =:= nil orelse Trace =:= []) of
        true -> ['int-sat' | Asgn];
        false ->
            Fr = al_car(Trace),
            V = al_at(Fr, 0),
            Lo = xan_trace_lower(al_at(Fr, 2), V, Asgn, nil),
            Hi = xan_trace_upper(al_at(Fr, 1), V, Asgn, nil),
            case ((Lo =:= nil orelse Lo =:= []) andalso (Hi =:= nil orelse Hi =:= [])) of
                true -> xan_s_backsub_int(al_cdr(Trace), al_put(Asgn, V, 0));
                false -> case (Lo =:= nil orelse Lo =:= []) of
                    true -> K = al_div(al_car(Hi), al_cdr(Hi)),
                    xan_s_backsub_int(al_cdr(Trace), al_put(Asgn, V, K));
                    false -> case (Hi =:= nil orelse Hi =:= []) of
                        true -> K_1 = xan_ceil_div(al_car(Lo), al_cdr(Lo)),
                        xan_s_backsub_int(al_cdr(Trace), al_put(Asgn, V, K_1));
                        false -> Ilo = xan_ceil_div(al_car(Lo), al_cdr(Lo)),
                        Ihi = al_div(al_car(Hi), al_cdr(Hi)),
                        case (Ilo =< Ihi) of
                            true -> xan_s_backsub_int(al_cdr(Trace), al_put(Asgn, V, Ilo));
                            false -> [gap | [V | Ihi]]
                        end
                    end
                end
            end
    end.

%% Single-pass classification of nonlinear terms:
%% (vec static-nl-tids dyn-nl-tids has-mul nl-vars)
% -spec xan_s_classify_nl_loop(xan_intlist(), #{integer() => any()}, xan_intlist(), xan_intlist(), boolean(), xan_intuset()) -> list(any()).
xan_s_classify_nl_loop(Tids, Terms, Snl, Dnl, HasMul, Nlv) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> al_vec([lists:reverse(Snl), lists:reverse(Dnl), HasMul, Nlv]);
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            Tag = al_at(Td, 0),
            case (Tag =:= mul) of
                true -> A = al_at(Td, 1),
                B = al_at(Td, 2),
                Snl1 = case (A =:= B) of
                    true -> [Tid | Snl];
                    false -> Snl
                end,
                M1 = al_put(Nlv, Tid, true),
                M2 = al_put(M1, A, true),
                M3 = al_put(M2, B, true),
                xan_s_classify_nl_loop(al_cdr(Tids), Terms, Snl1, [Tid | Dnl], true, M3);
                false -> case (Tag =:= fdiv) of
                    true -> M1_1 = al_put(Nlv, Tid, true),
                    M2_1 = al_put(M1_1, al_at(Td, 1), true),
                    M3_1 = al_put(M2_1, al_at(Td, 2), true),
                    xan_s_classify_nl_loop(al_cdr(Tids), Terms, Snl, [Tid | Dnl], HasMul, M3_1);
                    false -> case (Tag =:= fmod) of
                        true -> M1_2 = al_put(Nlv, Tid, true),
                        M2_2 = al_put(M1_2, al_at(Td, 1), true),
                        M3_2 = al_put(M2_2, al_at(Td, 2), true),
                        xan_s_classify_nl_loop(al_cdr(Tids), Terms, Snl, Dnl, HasMul, M3_2);
                        false -> case ((Tag =:= 'fdiv-c') orelse (Tag =:= 'fmod-c')) of
                            true -> xan_s_classify_nl_loop(al_cdr(Tids), Terms, [Tid | Snl], Dnl, HasMul, Nlv);
                            false -> xan_s_classify_nl_loop(al_cdr(Tids), Terms, Snl, Dnl, HasMul, Nlv)
                        end
                    end
                end
            end
    end.

%% Scan all term IDs to classify nonlinear subterms (squares, products, divisions) for nonlinear bound-tightening lemmas.
xan_s_classify_nl(AllTids, Terms) ->
    xan_s_classify_nl_loop(AllTids, Terms, nil, nil, nil, #{}).

%% Certifying single-pass interval bound propagation for nonlinear terms:
%% Given active inequalities and current single-var bounds (lom/him), derive tighter
%% single-var bounds for variables (e.g. from y+z=w or q+r<=K) using exact CG comb/div steps.
xan_s_try_bound_comb(Cs, TargetV, CTarget, Lom, Him, AccW, AccLin) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> [AccW | AccLin];
        false ->
            P = al_car(Cs),
            U = al_car(P),
            Cu = al_cdr(P),
            case (U =:= TargetV) of
                true -> xan_s_try_bound_comb(al_cdr(Cs), TargetV, CTarget, Lom, Him, AccW, AccLin);
                false ->
                    B = case (Cu > 0) of
                        true -> maps:get(U, Lom, nil);
                        false -> maps:get(U, Him, nil)
                    end,
                    case (B =:= nil orelse B =:= []) of
                        true -> nil;
                        false ->
                            W = xan_abs(Cu),
                            BIdx = al_cdr(B),
                            BK = al_car(B),
                            BLin = [BK | [[U | case (Cu > 0) of
    true -> -1;
    false -> 1
end]]],
                            Nlin = xan_lin_add(AccLin, xan_lin_scale(BLin, W)),
                            xan_s_try_bound_comb(al_cdr(Cs), TargetV, CTarget, Lom, Him, [[BIdx | W] | AccW], Nlin)
                    end
            end
    end.

%% Try tightening each variable's lower or upper bound from one linear inequality by combining it with current bounds on the other variables and emitting proof steps.
xan_s_prop_one_ineq_vars(CsRem, Idx, Lin, Lom, Him, St, Chg) ->
    case ((CsRem =:= nil orelse CsRem =:= []) orelse (al_at(St, 1) >= al_at(St, 4))) of
        true -> al_vec([Lom, Him, St, Chg]);
        false ->
            P = al_car(CsRem),
            V = al_car(P),
            Cv = al_cdr(P),
            Res = xan_s_try_bound_comb(al_cdr(Lin), V, Cv, Lom, Him, [[Idx | 1]], Lin),
            case (Res =:= nil orelse Res =:= []) of
                true -> xan_s_prop_one_ineq_vars(al_cdr(CsRem), Idx, Lin, Lom, Him, St, Chg);
                false ->
                    Wlist = al_car(Res),
                    RawLin = al_cdr(Res),
                    AbsCv = xan_abs(Cv),
                    KFinal = case (AbsCv > 1) of
                        true -> xan_ceil_div(al_car(RawLin), AbsCv);
                        false -> al_car(RawLin)
                    end,
                    IsLo = (Cv < 0),
                    OldB = case al_truthy(IsLo) of
                        true -> maps:get(V, Lom, nil);
                        false -> maps:get(V, Him, nil)
                    end,
                    case ((not (OldB =:= nil orelse OldB =:= [])) andalso (KFinal =< al_car(OldB))) of
                        true -> xan_s_prop_one_ineq_vars(al_cdr(CsRem), Idx, Lin, Lom, Him, St, Chg);
                        false ->
                            St1 = xan_s_emit_step(St, [comb, Wlist], RawLin),
                            Idx1 = al_wrap((al_at(St1, 1) - 1)),
                            St2 = case (AbsCv > 1) of
                                true ->
                                    xan_s_emit_step(St1, ['div', Idx1, AbsCv], [KFinal | [[V | case al_truthy(IsLo) of
    true -> -1;
    false -> 1
end]]]);
                                false -> St1
                            end,
                            BIdx = al_wrap((al_at(St2, 1) - 1)),
                            Lom1 = case al_truthy(IsLo) of
                                true -> al_put(Lom, V, [KFinal | BIdx]);
                                false -> Lom
                            end,
                            Him1 = case al_truthy(IsLo) of
                                true -> Him;
                                false -> al_put(Him, V, [KFinal | BIdx])
                            end,
                            xan_s_prop_one_ineq_vars(al_cdr(CsRem), Idx, Lin, Lom1, Him1, St2, true)
                    end
            end
    end.

%% Sweep one bound-propagation pass over active multi-variable inequalities (skipping unit and >32-variable rows) within the step budget.
xan_s_prop_bounds_pass(Act, Lom, Him, St, Chg) ->
    case ((Act =:= nil orelse Act =:= []) orelse (al_at(St, 1) >= al_at(St, 4))) of
        true -> al_vec([Lom, Him, St, Chg]);
        false ->
            It = al_car(Act),
            Idx = al_car(It),
            Lin = al_cdr(It),
            Cs = al_cdr(Lin),
            case ((Cs =:= nil orelse Cs =:= []) orelse al_null(al_cdr(Cs)) orelse (xan_proper_list_len(Cs) > 32)) of
                true -> xan_s_prop_bounds_pass(al_cdr(Act), Lom, Him, St, Chg);
                false ->
                    R = xan_s_prop_one_ineq_vars(Cs, Idx, Lin, Lom, Him, St, Chg),
                    xan_s_prop_bounds_pass(al_cdr(Act), al_at(R, 0), al_at(R, 1), al_at(R, 2), al_at(R, 3))
            end
    end.

%% Iterate alternating-direction linear bound-propagation passes up to `rounds` times until no bound tightens.
xan_s_prop_bounds_rounds(Act, Lom, Him, St, Rounds) ->
    case (Rounds =< 0) of
        true -> al_vec([Lom, Him, St]);
        false ->
            R = xan_s_prop_bounds_pass(Act, Lom, Him, St, nil),
            case al_null(al_at(R, 3)) of
                true -> al_vec([al_at(R, 0), al_at(R, 1), al_at(R, 2)]);
                false -> xan_s_prop_bounds_rounds(lists:reverse(Act), al_at(R, 0), al_at(R, 1), al_at(R, 2), al_wrap((Rounds - 1)))
            end
    end.

%% Top-level certifying refutation search (with B&B split depth limit & preclassified NL info)
xan_s_refute_lia_ex(HypsLe, HypsTeq, AllTids, Terms, CcEqs, NlInfo, BbDepth) ->
    St0 = xan_s_load_hyps(HypsLe, 0, #{}, nil),
    C0 = xan_s_find_contra(al_at(St0, 3)),
    case (not (C0 =:= nil orelse C0 =:= [])) of
        true -> [cg, nil, C0];
        false ->
            StaticNl = al_at(NlInfo, 0),
            DynNl = al_at(NlInfo, 1),
            HasMul = al_at(NlInfo, 2),
            NlVars = al_at(NlInfo, 3),
            St1 = case (CcEqs =:= nil orelse CcEqs =:= []) of
                true -> St0;
                false -> xan_s_inject_cc_eqs(CcEqs, St0)
            end,
            St2 = case (StaticNl =:= nil orelse StaticNl =:= []) of
                true -> St1;
                false -> xan_s_inject_static_nl(StaticNl, AllTids, Terms, St1)
            end,
            Nr0 = xan_s_norm_and_dedup(St2),
            case (not al_null(al_car(Nr0))) of
                true -> [cg, lists:reverse(al_at(al_cdr(Nr0), 2)), al_car(Nr0)];
                false ->
                    St3 = al_cdr(Nr0),
                    Er0 = case (DynNl =:= nil orelse DynNl =:= []) of
                        true -> [St3 | #{}];
                        false ->
                            Bs0 = xan_s_collect_bounds(al_at(St3, 3), #{}, #{}),
                            Pb0 = xan_s_prop_bounds_rounds(al_at(St3, 3), al_car(Bs0), al_cdr(Bs0), St3, 6),
                            xan_s_enrich_nl(DynNl, AllTids, Terms, al_at(Pb0, 0), al_at(Pb0, 1), al_at(Pb0, 2), #{})
                    end,
                    Nr1 = case (al_at(al_car(Er0), 1) =:= al_at(St3, 1)) of
                        true -> [nil | al_car(Er0)];
                        false -> xan_s_norm_and_dedup(al_car(Er0))
                    end,
                    case (not al_null(al_car(Nr1))) of
                        true -> [cg, lists:reverse(al_at(al_cdr(Nr1), 2)), al_car(Nr1)];
                        false ->
                            PolyHit = case (HasMul =:= nil orelse HasMul =:= []) of
                                true -> nil;
                                false -> xan_s_try_poly_contra(al_at(al_cdr(Nr1), 3), DynNl, Terms, al_cdr(Nr1))
                            end,
                            case (not (PolyHit =:= nil orelse PolyHit =:= [])) of
                                true -> PolyHit;
                                false ->
                                    Ue = xan_s_elim_unit_eqs(al_cdr(Nr1), NlVars, nil, 40),
                                    case (not al_null(al_at(Ue, 0))) of
                                        true -> [cg, lists:reverse(al_at(al_at(Ue, 1), 2)), al_at(Ue, 0)];
                                        false ->
                                            St4 = al_at(Ue, 1),
                                            EqTrace = al_at(Ue, 2),
                                            Nr2 = case (DynNl =:= nil orelse DynNl =:= []) of
                                                true -> [nil | St4];
                                                false ->
                                                    Bs1 = xan_s_collect_bounds(al_at(St4, 3), #{}, #{}),
                                                    Pb1 = xan_s_prop_bounds_rounds(al_at(St4, 3), al_car(Bs1), al_cdr(Bs1), St4, 6),
                                                    Er1 = xan_s_enrich_nl(DynNl, AllTids, Terms, al_at(Pb1, 0), al_at(Pb1, 1), al_at(Pb1, 2), al_cdr(Er0)),
                                                    case (al_at(al_car(Er1), 1) =:= al_at(St4, 1)) of
                                                        true -> [nil | al_car(Er1)];
                                                        false -> xan_s_norm_and_dedup(al_car(Er1))
                                                    end
                                            end,
                                            case (not al_null(al_car(Nr2))) of
                                                true -> [cg, lists:reverse(al_at(al_cdr(Nr2), 2)), al_car(Nr2)];
                                                false ->
                                                    Fmr = xan_s_fm_loop(al_cdr(Nr2), EqTrace),
                                                    case (al_at(Fmr, 0) =:= contra) of
                                                        true -> [cg, lists:reverse(al_at(al_at(Fmr, 2), 2)), al_at(Fmr, 1)];
                                                        false -> case ((al_at(Fmr, 0) =:= sat) andalso (BbDepth < 8)) of
                                                            true -> Bsr = xan_s_backsub_int(al_at(Fmr, 3), #{}),
                                                            case (al_car(Bsr) =:= gap) of
                                                                true ->
                                                                    Gv = al_car(al_cdr(Bsr)),
                                                                    Gk = al_cdr(al_cdr(Bsr)),
                                                                    Lexpr = xan_lin_var(Gv),
                                                                    LeftLe = xan_lin_add(Lexpr, xan_lin_const((0 - Gk))),
                                                                    RightLe = xan_lin_add(xan_lin_neg(Lexpr), xan_lin_const((Gk + 1))),
                                                                    Lcert = xan_s_refute_lia_ex([LeftLe | HypsLe], HypsTeq, AllTids, Terms, CcEqs, NlInfo, al_wrap((BbDepth + 1))),
                                                                    case (Lcert =:= nil orelse Lcert =:= []) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Rcert = xan_s_refute_lia_ex([RightLe | HypsLe], HypsTeq, AllTids, Terms, CcEqs, NlInfo, al_wrap((BbDepth + 1))),
                                                                            case (Rcert =:= nil orelse Rcert =:= []) of
                                                                                true -> nil;
                                                                                false -> [split, Lexpr, Gk, Lcert, Rcert]
                                                                            end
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
    end.

%% Run LIA refutation with on-demand nonlinear term classification before delegating to `xan-s-refute-lia-ex`.
xan_s_refute_lia(HypsLe, HypsTeq, AllTids, Terms, CcEqs, BbDepth) ->
    xan_s_refute_lia_ex(HypsLe, HypsTeq, AllTids, Terms, CcEqs, xan_s_classify_nl(AllTids, Terms), BbDepth).

%% Full VC Refuter: CC + Vector Read-Over-Write + LIA + Mandatory Kernel Gate
%% Build the ordered list of term IDs 0..n-1 for congruence closure and nonlinear enrichment passes.
xan_s_collect_tids_loop(I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xan_s_collect_tids_loop(al_wrap((I + 1)), N, [I | Acc])
    end.

%% Attempt a pure LIA refutation using precomputed nonlinear metadata and return the certificate only if the kernel checker verifies it.
xan_s_prove_lia_only_ex(HypsLe, HypsTeq, AllTids, Terms, NlInfo) ->
    Cert = xan_s_refute_lia_ex(HypsLe, HypsTeq, AllTids, Terms, nil, NlInfo, 0),
    case ((not (Cert =:= nil orelse Cert =:= [])) andalso al_truthy(xan_k_check_refutation(HypsLe, HypsTeq, nil, Terms, Cert, 0))) of
        true -> Cert;
        false -> nil
    end.

%% Run the LIA refuter and immediately gate its certificate through the zero-trust kernel (for vector/NO lemmas).
xan_s_prove_lia_only(HypsLe, HypsTeq, AllTids, Terms) ->
    xan_s_prove_lia_only_ex(HypsLe, HypsTeq, AllTids, Terms, xan_s_classify_nl(AllTids, Terms)).

%% Locate an existing 'vlen(v) term ID in the terms table for vector read-over-write axiom instantiation.
xan_s_find_vlen_id(Tids, Terms, V) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> nil;
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            case ((al_at(Td, 0) =:= app) andalso (al_at(Td, 1) =:= vlen) andalso (xan_proper_list_len(al_at(Td, 2)) =:= 1) andalso (al_car(al_at(Td, 2)) =:= V)) of
                true -> Tid;
                false -> xan_s_find_vlen_id(al_cdr(Tids), Terms, V)
            end
    end.

%% Add vector read-over-write / read-over-make edges verified by LIA bounds proofs (exact int vecs only, NEVER f32vec!)
xan_s_cc_add_vec_axioms(Tids, AllTids, HypsLe, HypsTeq, Terms, Adj) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> Adj;
        false ->
            Tid = al_car(Tids),
            Td = maps:get(Tid, Terms, nil),
            case ((al_at(Td, 0) =:= app) andalso al_pairp(al_at(Td, 1)) andalso (al_car(al_at(Td, 1)) =:= vref) andalso al_truthy(xan_exact_int_vec_kind_p(al_cdr(al_at(Td, 1)))) andalso (xan_proper_list_len(al_at(Td, 2)) =:= 2)) of
                true ->
                    Vt = al_cdr(al_at(Td, 1)),
                    Vs = al_nth(0, al_at(Td, 2)),
                    J = al_nth(1, al_at(Td, 2)),
                    Ds = maps:get(Vs, Terms, nil),
                    case ((al_at(Ds, 0) =:= app) andalso al_pairp(al_at(Ds, 1)) andalso (al_car(al_at(Ds, 1)) =:= vset) andalso (al_cdr(al_at(Ds, 1)) =:= Vt) andalso (xan_proper_list_len(al_at(Ds, 2)) =:= 3)) of
                        true -> V0 = al_nth(0, al_at(Ds, 2)),
                        I = al_nth(1, al_at(Ds, 2)),
                        X = al_nth(2, al_at(Ds, 2)),
                        VlenId = xan_s_find_vlen_id(AllTids, Terms, V0),
                        EqIj = case (I =:= J) of
                            true -> [refl, I];
                            false ->
                                Clt = xan_s_prove_lia_only([xan_lin_add(xan_lin_sub(xan_lin_var(I), xan_lin_var(J)), xan_lin_const(1)) | HypsLe], HypsTeq, AllTids, Terms),
                                Cgt = xan_s_prove_lia_only([xan_lin_add(xan_lin_sub(xan_lin_var(J), xan_lin_var(I)), xan_lin_const(1)) | HypsLe], HypsTeq, AllTids, Terms),
                                case ((not (Clt =:= nil orelse Clt =:= [])) andalso (not (Cgt =:= nil orelse Cgt =:= []))) of
                                    true -> ['lia-eq', Clt, Cgt];
                                    false -> nil
                                end
                        end,
                        case ((not (VlenId =:= nil orelse VlenId =:= [])) andalso (not (EqIj =:= nil orelse EqIj =:= []))) of
                            true ->
                                CGe0 = xan_s_prove_lia_only([xan_lin_add(xan_lin_var(I), xan_lin_const(1)) | HypsLe], HypsTeq, AllTids, Terms),
                                CLt = xan_s_prove_lia_only([xan_lin_sub(xan_lin_var(VlenId), xan_lin_var(I)) | HypsLe], HypsTeq, AllTids, Terms),
                                case ((not (CGe0 =:= nil orelse CGe0 =:= [])) andalso (not (CLt =:= nil orelse CLt =:= []))) of
                                    true -> xan_s_cc_add_vec_axioms(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, xan_s_adj_add(Adj, Tid, X, ['vec-ref-set-same', EqIj, VlenId, CGe0, CLt]));
                                    false -> xan_s_cc_add_vec_axioms(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, Adj)
                                end;
                            false -> xan_s_cc_add_vec_axioms(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, Adj)
                        end;
                        false -> case ((al_at(Ds, 0) =:= app) andalso al_pairp(al_at(Ds, 1)) andalso (al_car(al_at(Ds, 1)) =:= vmake) andalso (al_cdr(al_at(Ds, 1)) =:= Vt) andalso (xan_proper_list_len(al_at(Ds, 2)) =:= 2)) of
                            true -> N = al_nth(0, al_at(Ds, 2)),
                            X_1 = al_nth(1, al_at(Ds, 2)),
                            CGe0_1 = xan_s_prove_lia_only([xan_lin_add(xan_lin_var(J), xan_lin_const(1)) | HypsLe], HypsTeq, AllTids, Terms),
                            CLt_1 = xan_s_prove_lia_only([xan_lin_sub(xan_lin_var(N), xan_lin_var(J)) | HypsLe], HypsTeq, AllTids, Terms),
                            case ((not (CGe0_1 =:= nil orelse CGe0_1 =:= [])) andalso (not (CLt_1 =:= nil orelse CLt_1 =:= []))) of
                                true -> xan_s_cc_add_vec_axioms(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, xan_s_adj_add(Adj, Tid, X_1, ['vec-ref-make', CGe0_1, CLt_1]));
                                false -> xan_s_cc_add_vec_axioms(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, Adj)
                            end;
                            false -> xan_s_cc_add_vec_axioms(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, Adj)
                        end
                    end;
                false -> xan_s_cc_add_vec_axioms(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, Adj)
            end
    end.

%% Collect CC-relevant int terms (args of repeated-op app terms, hyps-tne int endpoints, or int nodes already in adj).
%% Any int term outside this set has degree 0 in adj, no tne, and no repeated-op app parent, so Nelson-Oppen LIA->CC
%% propagation on it can never trigger congr, ctor-inj, ctor-disjoint, or teq-contra.
% -spec xan_s_add_int_args(xan_intlist(), #{integer() => any()}, xan_intuset()) -> xan_intuset().
xan_s_add_int_args(Args, Terms, M) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> M;
        false ->
            A = al_car(Args),
            case al_truthy(xan_term_is_int_p(A, Terms)) of
                true -> xan_s_add_int_args(al_cdr(Args), Terms, al_put(M, A, true));
                false -> xan_s_add_int_args(al_cdr(Args), Terms, M)
            end
    end.

%% Record all integer-typed argument term IDs from applications in one congruence bucket for targeted Nelson-Oppen equality probing.
% -spec xan_s_add_bucket_int_args(xan_intlist(), #{integer() => any()}, xan_intuset()) -> xan_intuset().
xan_s_add_bucket_int_args(Tids, Terms, M) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> M;
        false ->
            Td = maps:get(al_car(Tids), Terms, nil),
            xan_s_add_bucket_int_args(al_cdr(Tids), Terms, xan_s_add_int_args(al_at(Td, 2), Terms, M))
    end.

%% Aggregate integer-typed application arguments across all multi-term congruence buckets into `m`.
% -spec xan_s_add_buckets_int_args(list(xan_intlist()), #{integer() => any()}, xan_intuset()) -> xan_intuset().
xan_s_add_buckets_int_args(Buckets, Terms, M) ->
    case (Buckets =:= nil orelse Buckets =:= []) of
        true -> M;
        false -> xan_s_add_buckets_int_args(al_cdr(Buckets), Terms, xan_s_add_bucket_int_args(al_car(Buckets), Terms, M))
    end.

%% Record integer-typed endpoints of term-disequality hypotheses in the set of Nelson-Oppen relevant integer terms.
% -spec xan_s_add_tne_ints(list({integer(), integer()}), #{integer() => any()}, xan_intuset()) -> xan_intuset().
xan_s_add_tne_ints(HypsTne, Terms, M) ->
    case (HypsTne =:= nil orelse HypsTne =:= []) of
        true -> M;
        false ->
            P = al_car(HypsTne),
            A = al_car(P),
            B = al_cdr(P),
            M1 = case al_truthy(xan_term_is_int_p(A, Terms)) of
                true -> al_put(M, A, true);
                false -> M
            end,
            M2 = case al_truthy(xan_term_is_int_p(B, Terms)) of
                true -> al_put(M1, B, true);
                false -> M1
            end,
            xan_s_add_tne_ints(al_cdr(HypsTne), Terms, M2)
    end.

%% Record integer-typed nodes present in the congruence adjacency graph as Nelson-Oppen relevant integer terms.
% -spec xan_s_add_adj_ints(xan_intlist(), #{integer() => any()}, xan_intuset()) -> xan_intuset().
xan_s_add_adj_ints(Ks, Terms, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            case al_truthy(xan_term_is_int_p(K, Terms)) of
                true -> xan_s_add_adj_ints(al_cdr(Ks), Terms, al_put(M, K, true));
                false -> xan_s_add_adj_ints(al_cdr(Ks), Terms, M)
            end
    end.

%% Collect the minimal set of integer term IDs shared across congruence buckets, disequalities, and EUF edges to avoid wasteful Nelson-Oppen probing.
% -spec xan_s_cc_relevant_ints(list(xan_intlist()), list({integer(), integer()}), #{integer() => any()}, #{integer() => any()}) -> xan_intlist().
xan_s_cc_relevant_ints(Buckets, HypsTne, Adj, Terms) ->
    M0 = xan_s_add_buckets_int_args(Buckets, Terms, #{}),
    M1 = xan_s_add_tne_ints(HypsTne, Terms, M0),
    M2 = case (al_len(Adj) =:= 0) of
        true -> M1;
        false -> xan_s_add_adj_ints(maps:keys(Adj), Terms, M1)
    end,
    maps:keys(M2).

%% Propagate LIA-proved equalities between CC-relevant int terms into CC (for congruence on app args!)
%% Returns (cons changed-p adj)
xan_s_cc_add_lia_eqs_inner(Id1, Rest, HypsLe, HypsTeq, AllTids, Terms, NlInfo, Adj, Chg) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> [Chg | Adj];
        false ->
            Id2 = al_car(Rest),
            case al_null(xan_s_cc_find_proof(Adj, Id1, Id2)) of
                true ->
                    Clt = xan_s_prove_lia_only_ex([xan_lin_add(xan_lin_sub(xan_lin_var(Id1), xan_lin_var(Id2)), xan_lin_const(1)) | HypsLe], HypsTeq, AllTids, Terms, NlInfo),
                    case (Clt =:= nil orelse Clt =:= []) of
                        true -> xan_s_cc_add_lia_eqs_inner(Id1, al_cdr(Rest), HypsLe, HypsTeq, AllTids, Terms, NlInfo, Adj, Chg);
                        false ->
                            Cgt = xan_s_prove_lia_only_ex([xan_lin_add(xan_lin_sub(xan_lin_var(Id2), xan_lin_var(Id1)), xan_lin_const(1)) | HypsLe], HypsTeq, AllTids, Terms, NlInfo),
                            case (Cgt =:= nil orelse Cgt =:= []) of
                                true -> xan_s_cc_add_lia_eqs_inner(Id1, al_cdr(Rest), HypsLe, HypsTeq, AllTids, Terms, NlInfo, Adj, Chg);
                                false -> xan_s_cc_add_lia_eqs_inner(Id1, al_cdr(Rest), HypsLe, HypsTeq, AllTids, Terms, NlInfo, xan_s_adj_add(Adj, Id1, Id2, ['lia-eq', Clt, Cgt]), true)
                            end
                    end;
                false -> xan_s_cc_add_lia_eqs_inner(Id1, al_cdr(Rest), HypsLe, HypsTeq, AllTids, Terms, NlInfo, Adj, Chg)
            end
    end.

%% Probe pairs of relevant integer terms via LIA for implied equalities and add justified `'lia-eq` edges to the EUF graph.
xan_s_cc_add_lia_eqs_loop(Tids, AllTids, HypsLe, HypsTeq, Terms, NlInfo, Adj, Chg) ->
    case ((Tids =:= nil orelse Tids =:= []) orelse al_null(al_cdr(Tids))) of
        true -> [Chg | Adj];
        false ->
            R = xan_s_cc_add_lia_eqs_inner(al_car(Tids), al_cdr(Tids), HypsLe, HypsTeq, AllTids, Terms, NlInfo, Adj, Chg),
            xan_s_cc_add_lia_eqs_loop(al_cdr(Tids), AllTids, HypsLe, HypsTeq, Terms, NlInfo, al_cdr(R), al_car(R))
    end.

%% MANDATORY KERNEL-GATED REFUTATION ENTRYPOINT
%% Returns (cons 'ok cert) | (cons 'kernel-err msg) | (cons 'unproved nil)
xan_prove_refutation_core(HypsLe, HypsTeq, HypsTne, NextId, Terms) ->
    AllTids = xan_s_collect_tids_loop(0, NextId, nil),
    NlInfo = xan_s_classify_nl(AllTids, Terms),
    Buckets = xan_s_cc_build_buckets(AllTids, Terms),
    Adj0 = xan_s_cc_init_hyps(HypsTeq, #{}),
    Adj1 = xan_s_cc_add_struct_projs(AllTids, Terms, Adj0),
    Adj2 = xan_s_cc_add_vec_axioms(AllTids, AllTids, HypsLe, HypsTeq, Terms, Adj1),
    Adj3 = xan_s_cc_saturate_buckets(Buckets, Terms, Adj2, 5),
    CcHit = case xan_s_cc_check_tne(HypsTne, Adj3) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xan_s_cc_check_disjoint(AllTids, Terms, Adj3) end,
    case (not (CcHit =:= nil orelse CcHit =:= [])) of
        true ->
            case al_truthy(xan_k_check_refutation(HypsLe, HypsTeq, HypsTne, Terms, CcHit, 0)) of
                true -> [ok | CcHit];
                false -> ['kernel-err' | "Internal kernel rejection on CC certificate"]
            end;
        false ->
            CcEqs = xan_s_cc_collect_int_eqs(AllTids, Terms, Adj3, nil),
            LiaCert = xan_s_refute_lia_ex(HypsLe, HypsTeq, AllTids, Terms, CcEqs, NlInfo, 0),
            case (not (LiaCert =:= nil orelse LiaCert =:= [])) of
                true ->
                    case al_truthy(xan_k_check_refutation(HypsLe, HypsTeq, HypsTne, Terms, LiaCert, 0)) of
                        true -> [ok | LiaCert];
                        false -> ['kernel-err' | "Internal kernel rejection on LIA certificate"]
                    end;
                false ->
                    CcInts = case (NextId > 48) of
                        true -> nil;
                        false -> xan_s_cc_relevant_ints(Buckets, HypsTne, Adj3, Terms)
                    end,
                    case ((CcInts =:= nil orelse CcInts =:= []) orelse al_null(al_cdr(CcInts))) of
                        true -> [unproved];
                        false ->
                            NoR = xan_s_cc_add_lia_eqs_loop(CcInts, AllTids, HypsLe, HypsTeq, Terms, NlInfo, Adj3, nil),
                            case al_null(al_car(NoR)) of
                                true -> [unproved];
                                false ->
                                    Adj4 = al_cdr(NoR),
                                    Adj5 = xan_s_cc_saturate_buckets(Buckets, Terms, Adj4, 4),
                                    CcHit2 = case xan_s_cc_check_tne(HypsTne, Adj5) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xan_s_cc_check_disjoint(AllTids, Terms, Adj5) end,
                                    case (not (CcHit2 =:= nil orelse CcHit2 =:= [])) of
                                        true ->
                                            case al_truthy(xan_k_check_refutation(HypsLe, HypsTeq, HypsTne, Terms, CcHit2, 0)) of
                                                true -> [ok | CcHit2];
                                                false -> ['kernel-err' | "Internal kernel rejection on NO-CC certificate"]
                                            end;
                                        false ->
                                            CcEqs2 = xan_s_cc_collect_int_eqs(AllTids, Terms, Adj5, nil),
                                            LiaCert2 = case (CcEqs2 =:= nil orelse CcEqs2 =:= []) of
                                                true -> nil;
                                                false -> xan_s_refute_lia_ex(HypsLe, HypsTeq, AllTids, Terms, CcEqs2, NlInfo, 0)
                                            end,
                                            case (LiaCert2 =:= nil orelse LiaCert2 =:= []) of
                                                true -> [unproved];
                                                false -> case al_truthy(xan_k_check_refutation(HypsLe, HypsTeq, HypsTne, Terms, LiaCert2, 0)) of
                                                    true -> [ok | LiaCert2];
                                                    false -> ['kernel-err' | "Internal kernel rejection on NO-LIA certificate"]
                                                end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Run the EUF+LIA+NL refutation prover inside a scratch arena so temporary solver structures are reclaimed immediately after proof generation.
xan_prove_refutation(HypsLe, HypsTeq, HypsTne, NextId, Terms) ->
    % with-arena
    xan_prove_refutation_core(HypsLe, HypsTeq, HypsTne, NextId, Terms).

%% Create the initial symbolic state with canonical boolean literal terms t (id 0), nil (id 1), and t != nil.
xan_st_init() ->
    T0 = al_put(al_put(#{}, 0, al_vec([app, ['bool-lit' | true], nil, bool])), 1, al_vec([app, ['bool-lit'], nil, bool])),
    C0 = al_put(al_put(#{}, "bool:t", 0), "bool:nil", 1),
    al_vec([2, T0, C0, nil, nil, [[0 | 1]], 0, 0]).

%% Return the reserved symbolic term ID (0) representing boolean true.
xan_st_true_id() ->
    0.

%% Return the reserved symbolic term ID (1) representing boolean false/nil.
xan_st_false_id() ->
    1.

%% Allocate a new uncached symbolic term ID with the given descriptor in the state.
xan_st_alloc_fresh(St, Desc) ->
    Id = al_at(St, 0),
    [Id | al_vec([al_wrap((Id + 1)), al_put(al_at(St, 1), Id, Desc), al_at(St, 2), al_at(St, 3), al_at(St, 4), al_at(St, 5), al_at(St, 6), al_at(St, 7)])].

%% Hash-cons a deterministic symbolic term by string key so identical expressions share one term ID.
xan_st_alloc_cached(St, Key, Desc) ->
    Tc = al_at(St, 2),
    case maps:is_key(Key, Tc) of
        true -> [maps:get(Key, Tc, nil) | St];
        false ->
            Id = al_at(St, 0),
            [Id | al_vec([al_wrap((Id + 1)), al_put(al_at(St, 1), Id, Desc), al_put(Tc, Key, Id), al_at(St, 3), al_at(St, 4), al_at(St, 5), al_at(St, 6), al_at(St, 7)])]
    end.

%% Conjoin a canonical linear inequality hypothesis (lin <= 0) onto a symbolic path state.
xan_st_add_le(St, Lin) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), [Lin | al_at(St, 3)], al_at(St, 4), al_at(St, 5), al_at(St, 6), al_at(St, 7)]).

%% Conjoin an exact integer equality (lin = 0) as both lin <= 0 and -lin <= 0.
xan_st_add_eq_int(St, Lin) ->
    xan_st_add_le(xan_st_add_le(St, Lin), xan_lin_neg(Lin)).

%% Record a term equality hypothesis (t1 = t2), also adding linear equalities when both terms are integers.
xan_st_add_teq(St, T1, T2) ->
    case (T1 =:= T2) of
        true -> St;
        false ->
            S1 = al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), al_at(St, 3), [[T1 | T2] | al_at(St, 4)], al_at(St, 5), al_at(St, 6), al_at(St, 7)]),
            Terms = al_at(S1, 1),
            case (al_truthy(xan_term_is_int_p(T1, Terms)) andalso al_truthy(xan_term_is_int_p(T2, Terms))) of
                true -> xan_st_add_eq_int(S1, xan_lin_sub(xan_lin_var(T1), xan_lin_var(T2)));
                false -> S1
            end
    end.

%% Record a term disequality hypothesis (t1 != t2) onto a symbolic path state.
xan_st_add_tne(St, T1, T2) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), al_at(St, 3), al_at(St, 4), [[T1 | T2] | al_at(St, 5)], al_at(St, 6), al_at(St, 7)]).

%% Increment the state's verified VC and kernel-checked certificate counters.
xan_st_bump_vc(St, NVc, NCert) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), al_at(St, 3), al_at(St, 4), al_at(St, 5), al_wrap((al_at(St, 6) + NVc)), al_wrap((al_at(St, 7) + NCert))]).

%% Intern a cached symbolic term constrained to equal a specific exact BigInt constant.
xan_st_int_const(St, N) ->
    Key = ("int:" ++ al_str(N)),
    Tc = al_at(St, 2),
    case maps:is_key(Key, Tc) of
        true -> [maps:get(Key, Tc, nil) | St];
        false ->
            Ar = xan_st_alloc_cached(St, Key, al_vec([var, ("__c_" ++ al_str(N)), int])),
            Id = al_car(Ar),
            S1 = al_cdr(Ar),
            S2 = xan_st_add_eq_int(S1, xan_lin_add(xan_lin_var(Id), xan_lin_const((0 - N)))),
            [Id | S2]
    end.

%% Intern a cached symbolic literal term (string, symbol, or empty list) with its semantic kind.
xan_st_lit(St, Val, Kind) ->
    Key = ("lit:" ++ al_str(Kind) ++ ":" ++ al_str(Val)),
    xan_st_alloc_cached(St, Key, al_vec([app, [lit | Val], nil, Kind])).

%% Conjoin lower and upper integer range hypotheses (lo <= vid <= hi) onto a symbolic state.
xan_st_assume_range(St, Vid, Lo, Hi) ->
    S1 = xan_st_add_le(St, xan_lin_add(xan_lin_var_c(Vid, -1), xan_lin_const(Lo))),
    S2 = xan_st_add_le(S1, xan_lin_add(xan_lin_var(Vid), xan_lin_const((0 - Hi)))),
    S2.

%% Intern the cached non-negative container length term vlen(vid) bounded by [0, xan-vlen-max].
xan_st_vlen(St, Vid) ->
    Key = ("vlen:" ++ al_str(Vid)),
    Tc = al_at(St, 2),
    case maps:is_key(Key, Tc) of
        true -> [maps:get(Key, Tc, nil) | St];
        false ->
            Ar = xan_st_alloc_cached(St, Key, al_vec([app, vlen, [Vid], int])),
            Lid = al_car(Ar),
            S1 = xan_st_assume_range(al_cdr(Ar), Lid, 0, xan_vlen_max()),
            [Lid | S1]
    end.

%% Intern the cached positive ADT structural size term sizeof(tid) >= 1 for termination proofs.
xan_st_sizeof(St, Tid) ->
    Key = ("sizeof:" ++ al_str(Tid)),
    Tc = al_at(St, 2),
    case maps:is_key(Key, Tc) of
        true -> [maps:get(Key, Tc, nil) | St];
        false ->
            Ar = xan_st_alloc_cached(St, Key, al_vec([app, sizeof, [Tid], int])),
            Sid = al_car(Ar),
            S1 = xan_st_add_le(al_cdr(Ar), xan_lin_add(xan_lin_var_c(Sid, -1), xan_lin_const(1))),
            [Sid | S1]
    end.

%% Format a list of argument term IDs into a comma-separated hash-cons key fragment.
xan_ids_key(Ids, Acc) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xan_ids_key(al_cdr(Ids), [("," ++ al_str(al_car(Ids))) | Acc])
    end.

%% Intern a cached uninterpreted/interpreted application term (app op arg-ids kind) in the state, keyed by kind.
xan_st_app(St, OpKey, Op, ArgIds, Kind) ->
    Key = (OpKey ++ ":" ++ format_sexp(Kind) ++ "(" ++ xan_ids_key(ArgIds, nil) ++ ")"),
    xan_st_alloc_cached(St, Key, al_vec([app, Op, ArgIds, Kind])).

%% Check if a state is dead (contradictory under current path hypotheses)
%% Returns (cons 'dead st-bumped) | (cons 'alive st) | (cons 'kernel-err msg)
xan_st_check_dead(St) ->
    R = xan_prove_refutation(al_at(St, 3), al_at(St, 4), al_at(St, 5), al_at(St, 0), al_at(St, 1)),
    case (al_car(R) =:= ok) of
        true -> [dead | xan_st_bump_vc(St, 0, 1)];
        false -> case (al_car(R) =:= 'kernel-err') of
            true -> R;
            false -> [alive | St]
        end
    end.

%% Prove a single linear inequality lin <= 0 on state st (by refuting -lin + 1 <= 0, i.e., lin >= 1)
xan_vc_prove_le(St, Lin, Desc) ->
    NegGoal = xan_lin_add(xan_lin_neg(Lin), xan_lin_const(1)),
    R = xan_prove_refutation([NegGoal | al_at(St, 3)], al_at(St, 4), al_at(St, 5), al_at(St, 0), al_at(St, 1)),
    case (al_car(R) =:= ok) of
        true -> [true | xan_st_bump_vc(St, 1, 1)];
        false -> case (al_car(R) =:= 'kernel-err') of
            true -> [nil | al_cdr(R)];
            false -> xan_err_cat("Verification failed: could not prove ", Desc)
        end
    end.

%% Prove integer non-zero (v != 0) by refuting v = 0
xan_vc_prove_nz(St, Vid, Desc) ->
    Hyps1 = [xan_lin_var(Vid) | [xan_lin_var_c(Vid, -1) | al_at(St, 3)]],
    R = xan_prove_refutation(Hyps1, al_at(St, 4), al_at(St, 5), al_at(St, 0), al_at(St, 1)),
    case (al_car(R) =:= ok) of
        true -> [true | xan_st_bump_vc(St, 1, 1)];
        false -> case (al_car(R) =:= 'kernel-err') of
            true -> [nil | al_cdr(R)];
            false -> xan_err_cat("Verification failed: could not prove ", Desc)
        end
    end.

%% Prove integer equality v1 = v2
xan_vc_prove_int_eq(St, V1, V2, Desc) ->
    xan_let_ok((r1(xan_vc_prove_le(St, xan_lin_sub(xan_lin_var(V1), xan_lin_var(V2)), Desc)))(), xan_vc_prove_le(r1, xan_lin_sub(xan_lin_var(V2), xan_lin_var(V1)), Desc)).

%% Prove range lo <= vid <= hi
xan_vc_prove_range(St, Vid, Lo, Hi, Desc) ->
    xan_let_ok((r1(xan_vc_prove_le(St, xan_lin_add(xan_lin_var_c(Vid, -1), xan_lin_const(Lo)), (Desc ++ " >= " ++ al_str(Lo)))))(), xan_vc_prove_le(r1, xan_lin_add(xan_lin_var(Vid), xan_lin_const((0 - Hi))), (Desc ++ " <= " ++ al_str(Hi)))).

%% Prove all states in a list are dead (used for proving any boolean condition!)
xan_vc_refute_all_states(Sts, Desc, VcAcc, CertAcc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | [VcAcc | CertAcc]];
        false ->
            St = al_car(Sts),
            R = xan_prove_refutation(al_at(St, 3), al_at(St, 4), al_at(St, 5), al_at(St, 0), al_at(St, 1)),
            case (al_car(R) =:= ok) of
                true -> xan_vc_refute_all_states(al_cdr(Sts), Desc, al_wrap((VcAcc + 1)), al_wrap((CertAcc + 1)));
                false -> case (al_car(R) =:= 'kernel-err') of
                    true -> [nil | al_cdr(R)];
                    false -> xan_err_cat("Verification failed: could not prove ", Desc)
                end
            end
    end.

%% Filter out provably dead states from a list (with branch limit!)
xan_vc_prune_states(Sts, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Dr = xan_st_check_dead(al_car(Sts)),
            case (al_car(Dr) =:= 'kernel-err') of
                true -> [nil | al_cdr(Dr)];
                false -> case (al_car(Dr) =:= dead) of
                    true -> xan_vc_prune_states(al_cdr(Sts), Acc);
                    false -> xan_vc_prune_states(al_cdr(Sts), [al_cdr(Dr) | Acc])
                end
            end
    end.

%% Filter out provably dead (value, kind, state) evaluation branches using the kernel-gated refuter.
xan_vc_prune_branches(Brs, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Br = al_car(Brs),
            Dr = xan_st_check_dead(al_at(Br, 2)),
            case (al_car(Dr) =:= 'kernel-err') of
                true -> [nil | al_cdr(Dr)];
                false -> case (al_car(Dr) =:= dead) of
                    true -> xan_vc_prune_branches(al_cdr(Brs), Acc);
                    false -> xan_vc_prune_branches(al_cdr(Brs), [al_vec([al_at(Br, 0), al_at(Br, 1), al_cdr(Dr)]) | Acc])
                end
            end
    end.

%% Global VC Environment accessors
%% genv = (vec smap dmap vmap fnmap tsigs cg cur-fn cur-p-ids cur-decs cur-adt-ps inline-depth)
%% Return the struct declarations map from the global VC environment.
xan_ge_smap(G) ->
    al_at(G, 0).

%% Return the ADT data declarations map from the global VC environment.
xan_ge_dmap(G) ->
    al_at(G, 1).

%% Return the ADT variant-to-declaration map from the global VC environment.
xan_ge_vmap(G) ->
    al_at(G, 2).

%% Return the parsed defun declarations map from the global VC environment.
xan_ge_fnmap(G) ->
    al_at(G, 3).

%% Return the verified typed function signatures map from the global VC environment.
xan_ge_tsigs(G) ->
    al_at(G, 4).

%% Return the pure function call graph from the global VC environment.
xan_ge_cg(G) ->
    al_at(G, 5).

%% Return the currently verified function name (or nil in contract/equiv contexts to disable self-IH).
xan_ge_cur_fn(G) ->
    al_at(G, 6).

%% Return the symbolic parameter term IDs of the currently verified function.
xan_ge_cur_pids(G) ->
    al_at(G, 7).

%% Return the evaluated entry decreases-measure term IDs for the currently verified recursive function.
xan_ge_cur_decs(G) ->
    al_at(G, 8).

%% Return the (param-index . term-id) list of ADT parameters used for structural termination.
xan_ge_cur_adts(G) ->
    al_at(G, 9).

%% Return the current non-recursive callee inlining depth (capped at 4).
xan_ge_idepth(G) ->
    al_at(G, 10).

%% Return the struct operator lookup table (make-S, S-f, S-with-f) from the global VC environment.
xan_ge_sopmap(G) ->
    al_at(G, 11).

%% Clone the global VC environment with an updated non-recursive call inlining depth.
xan_ge_with_idepth(G, D) ->
    al_vec([al_at(G, 0), al_at(G, 1), al_at(G, 2), al_at(G, 3), al_at(G, 4), al_at(G, 5), al_at(G, 6), al_at(G, 7), al_at(G, 8), al_at(G, 9), D, al_at(G, 11)]).

%% Build type-param binding map from formal tparams and actual type-arg kinds
xan_bind_tparams(Tps, Ks, M) ->
    case ((Tps =:= nil orelse Tps =:= []) orelse (Ks =:= nil orelse Ks =:= [])) of
        true -> M;
        false -> xan_bind_tparams(al_cdr(Tps), al_cdr(Ks), al_put(M, al_car(Tps), al_car(Ks)))
    end.

%% Unify formal type expression against actual kind to infer polymorphic type parameters (an unvalidated actual
%% binds through its validated shape; trust is tracked on values, never inside type arguments).
xan_unify_one(Fty, Ak0, TpSet, Bind) ->
    Ak = xan_strip_utd(Ak0),
    case (is_atom(Fty) andalso maps:is_key(Fty, TpSet)) of
        true -> case maps:is_key(Fty, Bind) of
            true ->
                Prev = maps:get(Fty, Bind, nil),
                case al_truthy(xan_kind_compat_p(Ak, Prev)) of
                    true -> [true | Bind];
                    false -> case ((Prev =:= 'empty-list') andalso al_truthy(xan_list_kind_p(Ak))) of
                        true -> [true | al_put(Bind, Fty, Ak)];
                        false -> [nil]
                    end
                end;
            false -> [true | al_put(Bind, Fty, Ak)]
        end;
        false -> case ((is_list(Fty) andalso Fty =/= []) andalso al_truthy(xan_proper_list_p(Fty)) andalso is_atom(al_car(Fty))) of
            true -> Hs = string:lowercase(al_str(al_car(Fty))),
            N = xan_proper_list_len(Fty),
            case ((Hs =:= "list") andalso (N =:= 2) andalso (is_list(Ak) andalso Ak =/= []) andalso (al_car(Ak) =:= list)) of
                true -> xan_unify_one(al_car(al_cdr(Fty)), al_cdr(Ak), TpSet, Bind);
                false -> case (((Hs =:= "vec") orelse (Hs =:= "!vec")) andalso (N =:= 2) andalso (is_list(Ak) andalso Ak =/= []) andalso (al_car(Ak) =:= vec)) of
                    true -> xan_unify_one(al_car(al_cdr(Fty)), al_cdr(Ak), TpSet, Bind);
                    false -> case ((Hs =:= "pvec") andalso (N =:= 2) andalso (is_list(Ak) andalso Ak =/= []) andalso (al_car(Ak) =:= pvec)) of
                        true -> xan_unify_one(al_car(al_cdr(Fty)), al_cdr(Ak), TpSet, Bind);
                        false -> case (((Hs =:= "map") orelse (Hs =:= "!map")) andalso (N =:= 3) andalso (is_list(Ak) andalso Ak =/= []) andalso (al_car(Ak) =:= map) andalso al_pairp(al_cdr(Ak))) of
                            true -> xan_let_ok((b1(xan_unify_one(al_nth(1, Fty), al_car(al_cdr(Ak)), TpSet, Bind)))(), xan_unify_one(al_nth(2, Fty), al_cdr(al_cdr(Ak)), TpSet, b1));
                            false -> case ((Hs =:= "pair") andalso (N =:= 3) andalso (is_list(Ak) andalso Ak =/= []) andalso (al_car(Ak) =:= pair) andalso al_pairp(al_cdr(Ak))) of
                                true -> xan_let_ok((b1(xan_unify_one(al_nth(1, Fty), al_car(al_cdr(Ak)), TpSet, Bind)))(), xan_unify_one(al_nth(2, Fty), al_cdr(al_cdr(Ak)), TpSet, b1));
                                false -> case ((Hs =:= "fn") andalso (N =:= 3) andalso al_truthy(xan_proper_list_p(al_nth(1, Fty))) andalso (is_list(Ak) andalso Ak =/= []) andalso (al_car(Ak) =:= fn) andalso al_pairp(al_cdr(Ak))) of
                                    true -> xan_let_ok((b1(xan_unify_list(al_nth(1, Fty), al_car(al_cdr(Ak)), TpSet, Bind)))(), xan_unify_one(al_nth(2, Fty), al_cdr(al_cdr(Ak)), TpSet, b1));
                                    false -> case ((is_list(Ak) andalso Ak =/= []) andalso ((al_car(Ak) =:= struct) orelse (al_car(Ak) =:= data)) andalso (al_car(Fty) =:= al_car(al_cdr(Ak)))) of
                                        true -> xan_unify_list(al_cdr(Fty), al_cdr(al_cdr(Ak)), TpSet, Bind);
                                        false -> [true | Bind]
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> [true | Bind]
        end
    end.

%% Pointwise-unify formal field types against actual argument kinds to infer generic type parameters.
xan_unify_list(Ftys, Aks, TpSet, Bind) ->
    case ((Ftys =:= nil orelse Ftys =:= []) andalso (Aks =:= nil orelse Aks =:= [])) of
        true -> [true | Bind];
        false -> case ((Ftys =:= nil orelse Ftys =:= []) orelse (Aks =:= nil orelse Aks =:= [])) of
            true -> [nil];
            false -> xan_let_ok((r(xan_unify_one(al_car(Ftys), al_car(Aks), TpSet, Bind)))(), xan_unify_list(al_cdr(Ftys), al_cdr(Aks), TpSet, r))
        end
    end.

%% Extract the list of raw field type expressions from (field-name . field-type) specs.
xan_extract_field_types(Fspecs, Acc) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> lists:reverse(Acc);
        false -> xan_extract_field_types(al_cdr(Fspecs), [al_cdr(al_car(Fspecs)) | Acc])
    end.

%% Resolve every formal type parameter against a unification map, failing if any remains unconstrained.
xan_resolve_tp_args(Tps, Bind, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> case maps:is_key(al_car(Tps), Bind) of
            true -> xan_resolve_tp_args(al_cdr(Tps), Bind, [maps:get(al_car(Tps), Bind, nil) | Acc]);
            false -> [nil]
        end
    end.

%% Lookup struct op kind: returns nil or (vec 'make sname) | (vec 'get sname fidx fty) | (vec 'with sname fidx fty)
xan_lookup_struct_op(Sym, Smap, Snames) ->
    case (Snames =:= nil orelse Snames =:= []) of
        true -> nil;
        false ->
            Sn = al_car(Snames),
            Sstr = string:lowercase(al_str(Sn)),
            Srec = maps:get(Sn, Smap, nil),
            Fields = al_at(Srec, 1),
            case (Sym =:= Sym(("make-" ++ Sstr))) of
                true -> al_vec([make, Sn, Srec]);
                false ->
                    Fr = xan_lookup_struct_field_op(Sym, Sstr, Sn, Srec, Fields, 0),
                    case (not (Fr =:= nil orelse Fr =:= [])) of
                        true -> Fr;
                        false -> xan_lookup_struct_op(Sym, Smap, al_cdr(Snames))
                    end
            end
    end.

%% Match a symbol against a struct's generated field accessor (S-f) or updater (S-with-f) names.
xan_lookup_struct_field_op(Sym, Sstr, Sn, Srec, Fields, Idx) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> nil;
        false ->
            F = al_car(Fields),
            Fstr = string:lowercase(al_str(al_car(F))),
            case (Sym =:= Sym((Sstr ++ "-" ++ Fstr))) of
                true -> al_vec([get, Sn, Srec, Idx, al_cdr(F)]);
                false -> case (Sym =:= Sym((Sstr ++ "-with-" ++ Fstr))) of
                    true -> al_vec([with, Sn, Srec, Idx, al_cdr(F)]);
                    false -> xan_lookup_struct_field_op(Sym, Sstr, Sn, Srec, al_cdr(Fields), al_wrap((Idx + 1)))
                end
            end
    end.

%% Evaluate a list of argument expressions sequentially across branches
%% Returns (cons t (list (vec arg-ids arg-kinds st))) | (cons nil err)
%% Evaluate argument expressions with optional per-argument expected kinds (bidirectional inference)
xan_vc_eval_args_typed(Args, ExpKs, Env, St, Genv) ->
    xan_vc_eval_args_typed_loop(Args, ExpKs, Env, [al_vec([nil, nil, St])], Genv).

%% Sequentially symbolically evaluate argument expressions across live branches with a 128-branch explosion cap.
% -spec xan_vc_eval_args_typed_loop(list(any()), list(any()), any(), any(), any()) -> any().
xan_vc_eval_args_typed_loop(Args, ExpKs, Env, AccBrs, Genv) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | xan_vc_rev_arg_brs(AccBrs, nil)];
        false ->
            Ek = al_list_head_or(ExpKs, nil),
            NextEks = case (is_list(ExpKs) andalso ExpKs =/= []) of
                true -> al_cdr(ExpKs);
                false -> nil
            end,
            xan_let_ok((r(xan_vc_eval_args_step_k(al_car(Args), Ek, Env, AccBrs, Genv, nil)))(), case (xan_proper_list_len(r) > 128) of
    true -> [nil | "Verification failed: branch explosion limit (128) exceeded"];
    false -> xan_vc_eval_args_typed_loop(al_cdr(Args), NextEks, Env, r, Genv)
end)
    end.

%% Evaluate one argument expression with its expected kind across all currently accumulated branches.
xan_vc_eval_args_step_k(Arg, Ek, Env, Brs, Genv, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            xan_let_ok((er(xan_vc_eval(Arg, Env, al_at(B, 2), Genv, Ek)))(), begin
    Nacc = xan_vc_append_arg_results(er, al_at(B, 0), al_at(B, 1), Acc),
    xan_vc_eval_args_step_k(Arg, Ek, Env, al_cdr(Brs), Genv, Nacc)
end)
    end.

%% Derive bidirectional expected field kinds for an ADT constructor call from an outer expected data kind.
xan_vc_expected_adt_arg_ks(Cname, Genv, ExpK) ->
    Vrec = maps:get(Cname, xan_ge_vmap(Genv), nil),
    Dname = al_at(Vrec, 0),
    Fspecs = al_at(Vrec, 2),
    case ((is_list(ExpK) andalso ExpK =/= []) andalso (al_car(ExpK) =:= data) andalso (al_car(al_cdr(ExpK)) =:= Dname)) of
        true ->
            Drec = maps:get(Dname, xan_ge_dmap(Genv), nil),
            TpBind = xan_bind_tparams(al_at(Drec, 0), al_cdr(al_cdr(ExpK)), #{}),
            Fkr = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind, nil),
            case al_truthy(al_car(Fkr)) of
                true -> al_cdr(Fkr);
                false -> nil
            end;
        false -> nil
    end.

%% Derive bidirectional expected field kinds for a make-S call from an outer expected struct kind.
xan_vc_expected_struct_arg_ks(Sinfo, Genv, ExpK) ->
    case (al_at(Sinfo, 0) =:= make) of
        true ->
            Sn = al_at(Sinfo, 1),
            Srec = al_at(Sinfo, 2),
            Fspecs = al_at(Srec, 1),
            case ((is_list(ExpK) andalso ExpK =/= []) andalso (al_car(ExpK) =:= struct) andalso (al_car(al_cdr(ExpK)) =:= Sn)) of
                true ->
                    TpBind = xan_bind_tparams(al_at(Srec, 0), al_cdr(al_cdr(ExpK)), #{}),
                    Fkr = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind, nil),
                    case al_truthy(al_car(Fkr)) of
                        true -> al_cdr(Fkr);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Symbolically evaluate a call's argument list without bidirectional expected kinds.
xan_vc_eval_args(Args, Env, St, Genv) ->
    xan_vc_eval_args_typed(Args, nil, Env, St, Genv).

%% Untyped-expectation sequential argument evaluator enforcing the 128-branch cap.
xan_vc_eval_args_loop(Args, Env, AccBrs, Genv) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | xan_vc_rev_arg_brs(AccBrs, nil)];
        false ->
            xan_let_ok((r(xan_vc_eval_args_step(al_car(Args), Env, AccBrs, Genv, nil)))(), case (xan_proper_list_len(r) > 128) of
    true -> [nil | "Verification failed: branch explosion limit (128) exceeded"];
    false -> xan_vc_eval_args_loop(al_cdr(Args), Env, r, Genv)
end)
    end.

%% Reverse accumulated per-branch argument ID and kind lists back into left-to-right argument order.
xan_vc_rev_arg_brs(Brs, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Brs),
            xan_vc_rev_arg_brs(al_cdr(Brs), [al_vec([lists:reverse(al_at(B, 0)), lists:reverse(al_at(B, 1)), al_at(B, 2)]) | Acc])
    end.

%% Evaluate one argument expression without an expected kind across all current branches.
xan_vc_eval_args_step(Arg, Env, Brs, Genv, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            xan_let_ok((er(xan_vc_eval(Arg, Env, al_at(B, 2), Genv, nil)))(), begin
    Nacc = xan_vc_append_arg_results(er, al_at(B, 0), al_at(B, 1), Acc),
    xan_vc_eval_args_step(Arg, Env, al_cdr(Brs), Genv, Nacc)
end)
    end.

%% Extend accumulated argument ID/kind prefixes with each branch returned from evaluating the next argument.
xan_vc_append_arg_results(ResBrs, PrevIds, PrevKs, Acc) ->
    case (ResBrs =:= nil orelse ResBrs =:= []) of
        true -> Acc;
        false ->
            Rb = al_car(ResBrs),
            xan_vc_append_arg_results(al_cdr(ResBrs), PrevIds, PrevKs, [al_vec([[al_at(Rb, 0) | PrevIds], [al_at(Rb, 1) | PrevKs], al_at(Rb, 2)]) | Acc])
    end.

%% Prove predicate pred holds on state st -> (cons t st-bumped) | (cons nil err)
xan_vc_prove_pred(Pred, Env, St, Genv, Desc) ->
    xan_let_ok((cr(xan_vc_eval_cond(Pred, Env, St, Genv)))(), begin
    Fsts = al_cdr(cr),
    xan_let_ok((counts(xan_vc_refute_all_states(Fsts, Desc, 0, 0)))(), [true | xan_st_bump_vc(St, case (al_car(counts) =:= 0) of
    true -> 1;
    false -> al_car(counts)
end, al_cdr(counts))])
end).

%% Assume predicate pred holds on a list of states -> (cons t true-states) | (cons nil err)
xan_vc_assume_pred_list(Pred, Env, Sts, Genv, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> xan_vc_prune_states(lists:reverse(Acc), nil);
        false -> xan_let_ok((cr(xan_vc_eval_cond(Pred, Env, al_car(Sts), Genv)))(), xan_vc_assume_pred_list(Pred, Env, al_cdr(Sts), Genv, xan_rev_append(al_car(cr), Acc)))
    end.

%% Progressively assume a sequence of contract precondition predicates, pruning dead states after each.
xan_vc_assume_preds(Preds, Env, Sts, Genv) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> [true | Sts];
        false -> xan_let_ok((r(xan_vc_assume_pred_list(al_car(Preds), Env, Sts, Genv, nil)))(), xan_vc_assume_preds(al_cdr(Preds), Env, r, Genv))
    end.

%% Prove every predicate in a contract clause list (requires or ensures) holds on a symbolic state.
xan_vc_prove_preds_on_st(Preds, Env, St, Genv, Ctx) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> [true | St];
        false -> xan_let_ok((r(xan_vc_prove_pred(al_car(Preds), Env, St, Genv, Ctx)))(), xan_vc_prove_preds_on_st(al_cdr(Preds), Env, r, Genv, Ctx))
    end.

%% Evaluate a condition expression into (cons t (cons true-states false-states)) | (cons nil err)
xan_vc_eval_cond(Expr, Env, St, Genv) ->
    case (Expr =:= true) of
        true -> [true | [[St]]];
        false -> case (Expr =:= nil orelse Expr =:= []) of
            true -> [true | [nil | [St]]];
            false -> case is_atom(Expr) of
                true -> case (not maps:is_key(Expr, Env)) of
                    true -> xan_err_cat("Unbound variable in condition: ", al_str(Expr));
                    false ->
                        Bk = maps:get(Expr, Env, nil),
                        Vid = al_car(Bk),
                        K = al_cdr(Bk),
                        case (not al_truthy(xan_boolish_kind_p(K))) of
                            true -> xan_err_cat("Non-bool variable used as condition: ", al_str(Expr));
                            false -> xan_let_ok((t_pr(xan_vc_prune_states([xan_st_add_tne(St, Vid, xan_st_false_id())], nil)))(f_pr(xan_vc_prune_states([xan_st_add_teq(St, Vid, xan_st_false_id())], nil))), [true | ['t-pr' | 'f-pr']])
                        end
                end;
                false -> case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xan_proper_list_p(Expr)) andalso is_atom(al_car(Expr))) of
                    true -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    Alen = xan_proper_list_len(Args),
                    case maps:is_key(Hd, Env) of
                        true -> [nil | ("Hygiene violation: cannot call local variable '" ++ al_str(Hd) ++ "' in condition")];
                        false -> case (Hd =:= 'not') of
                            true -> case (not (Alen =:= 1)) of
                                true -> xan_err_cat("Arity error: 'not' expects 1 argument, got ", al_str(Alen));
                                false -> xan_let_ok((r(xan_vc_eval_cond(al_car(Args), Env, St, Genv)))(), [true | [al_cdr(r) | al_car(r)]])
                            end;
                            false -> case (Hd =:= 'and') of
                                true -> xan_vc_cond_and(Args, Env, [St], nil, Genv);
                                false -> case (Hd =:= 'or') of
                                    true -> xan_vc_cond_or(Args, Env, nil, [St], Genv);
                                    false -> case ((Hd =:= '<') orelse (Hd =:= '<=') orelse (Hd =:= '>') orelse (Hd =:= '>=') orelse (Hd =:= '=') orelse (Hd =:= 'fx<') orelse (Hd =:= 'fx<=') orelse (Hd =:= 'fx>') orelse (Hd =:= 'fx>=') orelse (Hd =:= 'fx=')) of
                                        true -> case (not (Alen =:= 2)) of
                                            true -> [nil | ("Arity error: '" ++ al_str(Hd) ++ "' expects 2 arguments, got " ++ al_str(Alen))];
                                            false ->
                                                IsFx = ((Hd =:= 'fx<') orelse (Hd =:= 'fx<=') orelse (Hd =:= 'fx>') orelse (Hd =:= 'fx>=') orelse (Hd =:= 'fx=')),
                                                xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_cond_cmp_brs(Hd, IsFx, ar, nil, nil))
                                        end;
                                        false -> case (Hd =:= equal) of
                                            true -> case (not (Alen =:= 2)) of
                                                true -> xan_err_cat("Arity error: 'equal' expects 2 arguments, got ", al_str(Alen));
                                                false -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_cond_equal_brs(ar, Genv, nil, nil))
                                            end;
                                            false -> case (Hd =:= eq) of
                                                true -> case (not (Alen =:= 2)) of
                                                    true -> xan_err_cat("Arity error: 'eq' expects 2 arguments, got ", al_str(Alen));
                                                    false -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_cond_eq_brs(ar, nil, nil))
                                                end;
                                                false -> case ((Hd =:= null) orelse (Hd =:= pairp)) of
                                                    true -> case (not (Alen =:= 1)) of
                                                        true -> [nil | ("Arity error: '" ++ al_str(Hd) ++ "' expects 1 argument, got " ++ al_str(Alen))];
                                                        false -> xan_let_ok((ar(xan_vc_eval(al_car(Args), Env, St, Genv, nil)))(), xan_vc_cond_list_pred(Hd, ar, nil, nil))
                                                    end;
                                                    false -> case ((Hd =:= 'let') orelse (Hd =:= 'par-let') orelse (Hd =:= 'let*')) of
                                                        true -> case (Alen < 2) of
                                                            true -> [nil | ("Malformed " ++ al_str(Hd) ++ " in condition")];
                                                            false -> xan_let_ok((br(xan_vc_eval_let_binds(al_car(Args), Env, [[Env | St]], (Hd =:= 'let*'), Genv)))(), xan_vc_cond_over_env_sts(al_cdr(Args), br, Genv, nil, nil))
                                                        end;
                                                        false -> xan_let_ok((er(xan_vc_eval(Expr, Env, St, Genv, bool)))(), xan_vc_cond_from_bool_brs(er, nil, nil))
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end;
                    false -> [nil | "Unsupported expression in boolean condition"]
                end
            end
        end
    end.

%% Symbolically split states across short-circuiting (and ...), collecting surviving true and false path sets.
xan_vc_cond_and(Args, Env, Tsts, Fsts, Genv) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Tsts =:= nil orelse Tsts =:= [])) of
        true -> [true | [Tsts | Fsts]];
        false -> xan_let_ok((r(xan_vc_cond_map_list(al_car(Args), Env, Tsts, Genv, nil, nil)))(), xan_vc_cond_and(al_cdr(Args), Env, al_car(r), xan_append_fast(Fsts, al_cdr(r)), Genv))
    end.

%% Symbolically split states across short-circuiting (or ...), collecting surviving true and false path sets.
xan_vc_cond_or(Args, Env, Tsts, Fsts, Genv) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Fsts =:= nil orelse Fsts =:= [])) of
        true -> [true | [Tsts | Fsts]];
        false -> xan_let_ok((r(xan_vc_cond_map_list(al_car(Args), Env, Fsts, Genv, nil, nil)))(), xan_vc_cond_or(al_cdr(Args), Env, xan_append_fast(Tsts, al_car(r)), al_cdr(r), Genv))
    end.

%% Evaluate a boolean predicate across a list of states and partition into true- and false-state lists.
xan_vc_cond_map_list(Pred, Env, Sts, Genv, Tacc, Facc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | [lists:reverse(Tacc) | lists:reverse(Facc)]];
        false -> xan_let_ok((r(xan_vc_eval_cond(Pred, Env, al_car(Sts), Genv)))(), xan_vc_cond_map_list(Pred, Env, al_cdr(Sts), Genv, xan_rev_append(al_car(r), Tacc), xan_rev_append(al_cdr(r), Facc)))
    end.

%% Evaluate a let/let* body as a boolean condition across each bound (env . state) branch.
xan_vc_cond_over_env_sts(Body, Ests, Genv, Tacc, Facc) ->
    case (Ests =:= nil orelse Ests =:= []) of
        true -> [true | [lists:reverse(Tacc) | lists:reverse(Facc)]];
        false ->
            Es = al_car(Ests),
            Env1 = al_car(Es),
            St1 = al_cdr(Es),
            case al_null(al_cdr(Body)) of
                true -> xan_let_ok((r(xan_vc_eval_cond(al_car(Body), Env1, St1, Genv)))(), xan_vc_cond_over_env_sts(Body, al_cdr(Ests), Genv, xan_rev_append(al_car(r), Tacc), xan_rev_append(al_cdr(r), Facc)));
                false -> xan_let_ok((er(xan_vc_eval_progn(Body, Env1, St1, Genv, bool)))(fr(xan_vc_cond_from_bool_brs(er, nil, nil))), xan_vc_cond_over_env_sts(Body, al_cdr(Ests), Genv, xan_rev_append(al_car(fr), Tacc), xan_rev_append(al_cdr(fr), Facc)))
            end
    end.

%% Split bool-valued expression branches into truthy (val != nil) and falsy (val = nil) path states.
xan_vc_cond_from_bool_brs(Brs, Tacc, Facc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> xan_let_ok((tp(xan_vc_prune_states(lists:reverse(Tacc), nil)))(fp(xan_vc_prune_states(lists:reverse(Facc), nil))), [true | [tp | fp]]);
        false ->
            B = al_car(Brs),
            Vid = al_at(B, 0),
            K = al_at(B, 1),
            St = al_at(B, 2),
            case (not al_truthy(xan_boolish_kind_p(K))) of
                true -> xan_err_cat("Expected bool expression in condition, got ", al_str(K));
                false -> xan_vc_cond_from_bool_brs(al_cdr(Brs), [xan_st_add_tne(St, Vid, xan_st_false_id()) | Tacc], [xan_st_add_teq(St, Vid, xan_st_false_id()) | Facc])
            end
    end.

%% Admissible int operand kinds for a comparison (or a validated-result arithmetic op): both validated, or exactly
%% one unvalidated and non-fx (the runtime traps on any non-integer operand there, so exact integer semantics hold).
xan_int_operands_ok_p(Ka, Kb, IsFx) ->
    case ((Ka =:= int) andalso (Kb =:= int)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (not al_truthy(IsFx)) of true -> case case (Ka =:= int) of true -> xan_utd_int_p(Kb); false -> nil end of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case al_truthy(xan_utd_int_p(Ka)) of true -> (Kb =:= int); false -> nil end end; false -> nil end end.

%% Result kind of a non-fx int arithmetic op, or nil when inadmissible: two unvalidated operands give an unvalidated
%% result (float + float does not trap), any validated operand gives a validated int (mixed operands trap).
xan_arith_result_kind(Ka, Kb, IsFx) ->
    case al_truthy(xan_int_operands_ok_p(Ka, Kb, IsFx)) of
        true -> int;
        false -> case ((not al_truthy(IsFx)) andalso al_truthy(xan_utd_int_p(Ka)) andalso al_truthy(xan_utd_int_p(Kb))) of
            true -> [utd | int];
            false -> nil
        end
    end.

%% Split numeric comparison branches (<, <=, >, >=, =, fx*) into true/false linear constraints, proving fixnum bounds on fx*.
xan_vc_cond_cmp_brs(Op, IsFx, Brs, Tacc, Facc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> xan_let_ok((tp(xan_vc_prune_states(lists:reverse(Tacc), nil)))(fp(xan_vc_prune_states(lists:reverse(Facc), nil))), [true | [tp | fp]]);
        false ->
            B = al_car(Brs),
            A = al_nth(0, al_at(B, 0)),
            V2 = al_nth(1, al_at(B, 0)),
            Ka = al_nth(0, al_at(B, 1)),
            Kb = al_nth(1, al_at(B, 1)),
            St0 = al_at(B, 2),
            case (not al_truthy(xan_int_operands_ok_p(Ka, Kb, IsFx))) of
                true -> [nil | ("Numeric comparison '" ++ al_str(Op) ++ "' requires int operands, got " ++ al_str(Ka) ++ " and " ++ al_str(Kb))];
                false ->
                    xan_let_ok((sr(case al_truthy(IsFx) of
    true -> xan_let_ok((r1(xan_vc_prove_range(St0, A, xan_fx_min(), xan_fx_max(), (al_str(Op) ++ " lhs fixnum"))))(), xan_vc_prove_range(r1, V2, xan_fx_min(), xan_fx_max(), (al_str(Op) ++ " rhs fixnum")));
    false -> [true | St0]
end))(), begin
    St = sr,
    DAb = xan_lin_sub(xan_lin_var(A), xan_lin_var(V2)),
    DBa = xan_lin_sub(xan_lin_var(V2), xan_lin_var(A)),
    case ((Op =:= '<') orelse (Op =:= 'fx<')) of
        true -> xan_vc_cond_cmp_brs(Op, IsFx, al_cdr(Brs), [xan_st_add_le(St, xan_lin_add(DAb, xan_lin_const(1))) | Tacc], [xan_st_add_le(St, DBa) | Facc]);
        false -> case ((Op =:= '<=') orelse (Op =:= 'fx<=')) of
            true -> xan_vc_cond_cmp_brs(Op, IsFx, al_cdr(Brs), [xan_st_add_le(St, DAb) | Tacc], [xan_st_add_le(St, xan_lin_add(DBa, xan_lin_const(1))) | Facc]);
            false -> case ((Op =:= '>') orelse (Op =:= 'fx>')) of
                true -> xan_vc_cond_cmp_brs(Op, IsFx, al_cdr(Brs), [xan_st_add_le(St, xan_lin_add(DBa, xan_lin_const(1))) | Tacc], [xan_st_add_le(St, DAb) | Facc]);
                false -> case ((Op =:= '>=') orelse (Op =:= 'fx>=')) of
                    true -> xan_vc_cond_cmp_brs(Op, IsFx, al_cdr(Brs), [xan_st_add_le(St, DBa) | Tacc], [xan_st_add_le(St, xan_lin_add(DAb, xan_lin_const(1))) | Facc]);
                    false -> xan_vc_cond_cmp_brs(Op, IsFx, al_cdr(Brs), [xan_st_add_teq(St, A, V2) | Tacc], [xan_st_add_le(St, xan_lin_add(DBa, xan_lin_const(1))) | [xan_st_add_le(St, xan_lin_add(DAb, xan_lin_const(1))) | Facc]])
                end
            end
        end
    end
end)
            end
    end.

%% Coinductive check: does kind k have exact mathematical equality (no IEEE-754 floats or untyped containers)?
xan_kind_list_decidable_eq_p(Ks, Smap, Dmap, Seen) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case al_truthy(xan_kind_decidable_eq_p(al_car(Ks), Smap, Dmap, Seen)) of
            true -> xan_kind_list_decidable_eq_p(al_cdr(Ks), Smap, Dmap, Seen);
            false -> nil
        end
    end.

%% Coinductively check that every field of every variant of an ADT supports exact mathematical equality.
xan_data_variants_decidable_eq_p(Vs, TpBind, Smap, Dmap, Seen) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> true;
        false ->
            Fkr = xan_vc_field_kinds(al_cdr(al_car(Vs)), Smap, Dmap, TpBind, nil),
            case (al_truthy(al_car(Fkr)) andalso al_truthy(xan_kind_list_decidable_eq_p(al_cdr(Fkr), Smap, Dmap, Seen))) of
                true -> xan_data_variants_decidable_eq_p(al_cdr(Vs), TpBind, Smap, Dmap, Seen);
                false -> nil
            end
    end.

%% Coinductively decide whether a semantic kind has exact equality (forbidding IEEE-754 floats and untyped containers).
xan_kind_decidable_eq_p(K, Smap, Dmap, Seen) ->
    case ((K =:= int) orelse (K =:= bool) orelse (K =:= str) orelse (K =:= sym) orelse (K =:= 'empty-list') orelse (K =:= i64vec) orelse (K =:= i32vec) orelse (K =:= u8vec)) of
        true -> true;
        false -> case ((K =:= float) orelse (K =:= f32vec) orelse (K =:= f64vec) orelse (K =:= vec) orelse (K =:= map) orelse (K =:= list)) of
            true -> nil;
            false -> case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= list)) of
                true -> xan_kind_decidable_eq_p(al_cdr(K), Smap, Dmap, Seen);
                false -> case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= struct)) of
                    true -> Key = al_str(K),
                    case maps:is_key(Key, Seen) of
                        true -> true;
                        false -> case (not maps:is_key(al_car(al_cdr(K)), Smap)) of
                            true -> nil;
                            false -> Srec = maps:get(al_car(al_cdr(K)), Smap, nil),
                            TpBind = xan_bind_tparams(al_at(Srec, 0), al_cdr(al_cdr(K)), #{}),
                            Fkr = xan_vc_field_kinds(al_at(Srec, 1), Smap, Dmap, TpBind, nil),
                            case al_truthy(al_car(Fkr)) of true -> xan_kind_list_decidable_eq_p(al_cdr(Fkr), Smap, Dmap, al_put(Seen, Key, true)); false -> nil end
                        end
                    end;
                    false -> case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= data)) of
                        true -> Key_1 = al_str(K),
                        case maps:is_key(Key_1, Seen) of
                            true -> true;
                            false -> case (not maps:is_key(al_car(al_cdr(K)), Dmap)) of
                                true -> nil;
                                false -> Drec = maps:get(al_car(al_cdr(K)), Dmap, nil),
                                TpBind_1 = xan_bind_tparams(al_at(Drec, 0), al_cdr(al_cdr(K)), #{}),
                                xan_data_variants_decidable_eq_p(al_at(Drec, 1), TpBind_1, Smap, Dmap, al_put(Seen, Key_1, true))
                            end
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% May runtime `equal` on validated values of kind k be modelled as term equality? Only for scalars: elements,
%% fields and payloads are never checked (NaN, floats, forged slots), so structural equal can be non-reflexive.
xan_kind_runtime_equal_p(K) ->
    ((K =:= int) orelse (K =:= bool) orelse (K =:= str) orelse (K =:= sym) orelse (K =:= 'empty-list') orelse (K =:= i64vec) orelse (K =:= i32vec) orelse (K =:= u8vec)).

%% Split (equal a b) branches into equality and disequality states, failing closed on floats or mismatched types.
xan_vc_cond_equal_brs(Brs, Genv, Tacc, Facc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> xan_let_ok((tp(xan_vc_prune_states(lists:reverse(Tacc), nil)))(fp(xan_vc_prune_states(lists:reverse(Facc), nil))), [true | [tp | fp]]);
        false ->
            B = al_car(Brs),
            A = al_nth(0, al_at(B, 0)),
            V2 = al_nth(1, al_at(B, 0)),
            Ka = al_nth(0, al_at(B, 1)),
            Kb = al_nth(1, al_at(B, 1)),
            St = al_at(B, 2),
            case (al_truthy(xan_utd_p(Ka)) orelse al_truthy(xan_utd_p(Kb))) of
                true -> [nil | ("equal is unmodeled on an unvalidated value (container element, ADT payload, generic field or bool): " ++ al_str(Ka) ++ " / " ++ al_str(Kb))];
                false -> case (not (al_truthy(xan_kind_compat_p(Ka, Kb)) orelse al_truthy(xan_kind_compat_p(Kb, Ka)))) of
                    true -> [nil | ("equal requires matching types, got " ++ al_str(Ka) ++ " and " ++ al_str(Kb))];
                    false -> case (not (((Ka =:= 'empty-list') andalso al_truthy(xan_list_kind_p(Kb))) orelse ((Kb =:= 'empty-list') andalso al_truthy(xan_list_kind_p(Ka))) orelse (al_truthy(xan_kind_runtime_equal_p(Ka)) andalso al_truthy(xan_kind_runtime_equal_p(Kb))))) of
                        true -> [nil | ("equal is unmodeled on float/container/struct/ADT type: " ++ al_str(Ka) ++ " / " ++ al_str(Kb))];
                        false -> case (Ka =:= int) of
                            true -> DAb = xan_lin_sub(xan_lin_var(A), xan_lin_var(V2)),
                            DBa = xan_lin_sub(xan_lin_var(V2), xan_lin_var(A)),
                            xan_vc_cond_equal_brs(al_cdr(Brs), Genv, [xan_st_add_teq(St, A, V2) | Tacc], [xan_st_add_le(St, xan_lin_add(DBa, xan_lin_const(1))) | [xan_st_add_le(St, xan_lin_add(DAb, xan_lin_const(1))) | Facc]]);
                            false -> xan_vc_cond_equal_brs(al_cdr(Brs), Genv, [xan_st_add_teq(St, A, V2) | Tacc], [xan_st_add_tne(St, A, V2) | Facc])
                        end
                    end
                end
            end
    end.

%% Split (eq a b) branches safely on proven 61-bit fixnums, booleans, and symbols, rejecting heap/BigInt eq.
xan_vc_cond_eq_brs(Brs, Tacc, Facc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> xan_let_ok((tp(xan_vc_prune_states(lists:reverse(Tacc), nil)))(fp(xan_vc_prune_states(lists:reverse(Facc), nil))), [true | [tp | fp]]);
        false ->
            B = al_car(Brs),
            A = al_nth(0, al_at(B, 0)),
            V2 = al_nth(1, al_at(B, 0)),
            Ka = al_nth(0, al_at(B, 1)),
            Kb = al_nth(1, al_at(B, 1)),
            St0 = al_at(B, 2),
            case ((Ka =:= int) andalso (Kb =:= int)) of
                true -> xan_let_ok((r1(xan_vc_prove_range(St0, A, xan_fx_min(), xan_fx_max(), "eq lhs fixnum")))(r2(xan_vc_prove_range(r1, V2, xan_fx_min(), xan_fx_max(), "eq rhs fixnum"))), begin
    St = r2,
    DAb = xan_lin_sub(xan_lin_var(A), xan_lin_var(V2)),
    DBa = xan_lin_sub(xan_lin_var(V2), xan_lin_var(A)),
    xan_vc_cond_eq_brs(al_cdr(Brs), [xan_st_add_teq(St, A, V2) | Tacc], [xan_st_add_le(St, xan_lin_add(DBa, xan_lin_const(1))) | [xan_st_add_le(St, xan_lin_add(DAb, xan_lin_const(1))) | Facc]])
end);
                false -> case (((Ka =:= bool) orelse (Ka =:= sym)) andalso (Ka =:= Kb)) of
                    true -> xan_vc_cond_eq_brs(al_cdr(Brs), [xan_st_add_teq(St0, A, V2) | Tacc], [xan_st_add_tne(St0, A, V2) | Facc]);
                    false -> [nil | ("eq is unmodeled/unsafe on heap or mismatched types: " ++ al_str(Ka) ++ ", " ++ al_str(Kb))]
                end
            end
    end.

%% Split (null x) and (pairp x) branches using exact list-length constraints (vlen = 0 vs vlen >= 1) or bool nil.
xan_vc_cond_list_pred(Op, Brs, Tacc, Facc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> xan_let_ok((tp(xan_vc_prune_states(lists:reverse(Tacc), nil)))(fp(xan_vc_prune_states(lists:reverse(Facc), nil))), [true | [tp | fp]]);
        false ->
            B = al_car(Brs),
            Vid = al_at(B, 0),
            K = al_at(B, 1),
            St = al_at(B, 2),
            case ((Op =:= null) andalso al_truthy(xan_boolish_kind_p(K))) of
                true -> xan_vc_cond_list_pred(Op, al_cdr(Brs), [xan_st_add_teq(St, Vid, xan_st_false_id()) | Tacc], [xan_st_add_tne(St, Vid, xan_st_false_id()) | Facc]);
                false -> case al_truthy(xan_list_kind_p(K)) of
                    true -> Lr = xan_st_vlen(St, Vid),
                    Lid = al_car(Lr),
                    S1 = al_cdr(Lr),
                    Eq0 = xan_st_add_eq_int(S1, xan_lin_var(Lid)),
                    Ge1 = xan_st_add_le(S1, xan_lin_add(xan_lin_var_c(Lid, -1), xan_lin_const(1))),
                    case (Op =:= null) of
                        true -> xan_vc_cond_list_pred(Op, al_cdr(Brs), [Eq0 | Tacc], [Ge1 | Facc]);
                        false -> xan_vc_cond_list_pred(Op, al_cdr(Brs), [Ge1 | Tacc], [Eq0 | Facc])
                    end;
                    false -> [nil | (al_str(Op) ++ " requires list operand in verified contract, got " ++ al_str(K))]
                end
            end
    end.

%% Evaluate let / par-let / let* bindings -> (cons t (list (cons new-env st))) | (cons nil err)
xan_vc_eval_let_binds(Binds, OuterEnv, Ests, SeqP, Genv) ->
    case (Binds =:= nil orelse Binds =:= []) of
        true -> [true | Ests];
        false ->
            B = al_car(Binds),
            Nm = al_car(B),
            Rhs = al_car(al_cdr(B)),
            xan_let_ok((r(xan_vc_eval_one_bind(Nm, Rhs, OuterEnv, Ests, SeqP, Genv, nil)))(), case (xan_proper_list_len(r) > 128) of
    true -> [nil | "Verification failed: branch explosion limit (128) exceeded in let"];
    false -> xan_vc_eval_let_binds(al_cdr(Binds), OuterEnv, r, SeqP, Genv)
end)
    end.

%% Symbolically evaluate one let/let*/par-let binding RHS across active (env . state) pairs and bind its result.
xan_vc_eval_one_bind(Nm, Rhs, OuterEnv, Ests, SeqP, Genv, Acc) ->
    case (Ests =:= nil orelse Ests =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Es = al_car(Ests),
            CurEnv = al_car(Es),
            St = al_cdr(Es),
            EvalEnv = case al_truthy(SeqP) of
                true -> CurEnv;
                false -> OuterEnv
            end,
            xan_let_ok((er(xan_vc_eval(Rhs, EvalEnv, St, Genv, nil)))(), begin
    Nacc = xan_vc_bind_results(Nm, CurEnv, er, Acc),
    xan_vc_eval_one_bind(Nm, Rhs, OuterEnv, al_cdr(Ests), SeqP, Genv, Nacc)
end)
    end.

%% Extend a lexical symbolic environment with a newly bound variable across all result branches.
xan_vc_bind_results(Nm, BaseEnv, Brs, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> Acc;
        false ->
            B = al_car(Brs),
            xan_vc_bind_results(Nm, BaseEnv, al_cdr(Brs), [[al_put(BaseEnv, Nm, [al_at(B, 0) | al_at(B, 1)]) | al_at(B, 2)] | Acc])
    end.

%% Evaluate progn over a list of expressions (checking safety on all non-final exprs!)
xan_vc_eval_progn(Exprs, Env, St, Genv, ExpK) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> [nil | "Empty progn"];
        false -> case al_null(al_cdr(Exprs)) of
            true -> xan_vc_eval(al_car(Exprs), Env, St, Genv, ExpK);
            false -> xan_let_ok((er(xan_vc_eval(al_car(Exprs), Env, St, Genv, nil)))(), xan_vc_eval_progn_rest(al_cdr(Exprs), Env, er, Genv, ExpK, nil))
        end
    end.

%% Continue evaluating remaining progn expressions across each branch produced by an earlier side expression.
xan_vc_eval_progn_rest(Exprs, Env, Brs, Genv, ExpK, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> xan_let_ok((er(xan_vc_eval_progn(Exprs, Env, al_at(al_car(Brs), 2), Genv, ExpK)))(), xan_vc_eval_progn_rest(Exprs, Env, al_cdr(Brs), Genv, ExpK, xan_rev_append(er, Acc)))
    end.

%% Symbolically evaluate a body expression sequence across every bound (env . state) pair.
xan_vc_eval_over_ests(Body, Ests, Genv, ExpK, Acc) ->
    case (Ests =:= nil orelse Ests =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            Es = al_car(Ests),
            xan_let_ok((er(xan_vc_eval_progn(Body, al_car(Es), al_cdr(Es), Genv, ExpK)))(), xan_vc_eval_over_ests(Body, al_cdr(Ests), Genv, ExpK, xan_rev_append(er, Acc)))
    end.

%% Check constant value of an integer var-id from its term/hyps (for constant divisor/mul detection)
xan_vc_known_const(Vid, HypsLe) ->
    xan_vc_known_const_loop(Vid, HypsLe, nil, nil).

%% Scan unit bounds in linear hypotheses to detect when an integer variable is pinned to an exact constant.
xan_vc_known_const_loop(Vid, Hyps, Lo, Hi) ->
    case (Hyps =:= nil orelse Hyps =:= []) of
        true ->
            case ((not (Lo =:= nil orelse Lo =:= [])) andalso (not (Hi =:= nil orelse Hi =:= [])) andalso (Lo == Hi)) of
                true -> Lo;
                false -> nil
            end;
        false ->
            L = al_car(Hyps),
            Cs = al_cdr(L),
            case ((is_list(Cs) andalso Cs =/= []) andalso al_null(al_cdr(Cs)) andalso (al_car(al_car(Cs)) =:= Vid)) of
                true ->
                    S = al_cdr(al_car(Cs)),
                    K = al_car(L),
                    case (S == -1) of
                        true -> xan_vc_known_const_loop(Vid, al_cdr(Hyps), case ((Lo =:= nil orelse Lo =:= []) orelse (K > Lo)) of
    true -> K;
    false -> Lo
end, Hi);
                        false -> case (S == 1) of
                            true -> U = (0 - K),
                            xan_vc_known_const_loop(Vid, al_cdr(Hyps), Lo, case ((Hi =:= nil orelse Hi =:= []) orelse (U < Hi)) of
    true -> U;
    false -> Hi
end);
                            false -> xan_vc_known_const_loop(Vid, al_cdr(Hyps), Lo, Hi)
                        end
                    end;
                false -> xan_vc_known_const_loop(Vid, al_cdr(Hyps), Lo, Hi)
            end
    end.

%% Evaluate binary arithmetic op on arg branches
%% Compute exact BigInt 2^k for constant fxshl shift multiplication.
xan_pow2_loop(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xan_pow2_loop(al_wrap((K - 1)), (Acc * 2))
    end.

%% Prove every integer-typed argument in a call or constructor fits within its required runtime domain [lo, hi].
xan_vc_prove_int_args_range(Aids, Ks, Lo, Hi, St, Desc) ->
    case (Aids =:= nil orelse Aids =:= []) of
        true -> [true | St];
        false ->
            Aid = al_car(Aids),
            K = al_car(Ks),
            case (K =:= int) of
                true -> xan_let_ok((r(xan_vc_prove_range(St, Aid, Lo, Hi, Desc)))(), xan_vc_prove_int_args_range(al_cdr(Aids), al_cdr(Ks), Lo, Hi, r, Desc));
                false -> xan_vc_prove_int_args_range(al_cdr(Aids), al_cdr(Ks), Lo, Hi, St, Desc)
            end
    end.

%% Discharge the i64 range of int boundary args: prove it for validated actuals; assume it for unvalidated ones where
%% the boundary has a runtime guard (per-arg flag in gs; the guard traps otherwise) and leave it open elsewhere.
xan_vc_guard_int_args(Aids, Aks, Ks, Gs, Lo, Hi, St, Desc) ->
    case (Aids =:= nil orelse Aids =:= []) of
        true -> [true | St];
        false ->
            Aid = al_car(Aids),
            Ak = al_car(Aks),
            K = al_car(Ks),
            G = al_car(Gs),
            case (not (K =:= int)) of
                true -> xan_vc_guard_int_args(al_cdr(Aids), al_cdr(Aks), al_cdr(Ks), al_cdr(Gs), Lo, Hi, St, Desc);
                false -> case al_truthy(xan_utd_int_p(Ak)) of
                    true -> xan_vc_guard_int_args(al_cdr(Aids), al_cdr(Aks), al_cdr(Ks), al_cdr(Gs), Lo, Hi, case al_truthy(G) of
    true -> xan_st_assume_range(St, Aid, Lo, Hi);
    false -> St
end, Desc);
                    false -> xan_let_ok((r(xan_vc_prove_range(St, Aid, Lo, Hi, Desc)))(), xan_vc_guard_int_args(al_cdr(Aids), al_cdr(Aks), al_cdr(Ks), al_cdr(Gs), Lo, Hi, r, Desc))
                end
            end
    end.

%% Symbolically evaluate exact and fixnum arithmetic (+, -, *, /, mod, fx*, fxshl), generating overflow and div!=0 VCs.
xan_vc_eval_arith_op(Op, IsFx, Brs, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            Ids = al_at(B, 0),
            Ks = al_at(B, 1),
            St0 = al_at(B, 2),
            A = al_nth(0, Ids),
            V2 = al_nth(1, Ids),
            Ka = al_nth(0, Ks),
            Kb = al_nth(1, Ks),
            Rk = xan_arith_result_kind(Ka, Kb, IsFx),
            case (Rk =:= nil orelse Rk =:= []) of
                true -> [nil | ("Arithmetic op '" ++ al_str(Op) ++ "' requires int operands, got " ++ al_str(Ka) ++ " and " ++ al_str(Kb))];
                false ->
                    xan_let_ok((st(case al_truthy(IsFx) of
    true -> xan_let_ok((r1(xan_vc_prove_range(St0, A, xan_fx_min(), xan_fx_max(), (al_str(Op) ++ " lhs fixnum"))))(), xan_vc_prove_range(r1, V2, xan_fx_min(), xan_fx_max(), (al_str(Op) ++ " rhs fixnum")));
    false -> [true | St0]
end))(), case al_truthy(xan_utd_p(Rk)) of
    true -> xan_let_ok((s1(case ((Op =:= '/') orelse (Op =:= mod)) of
    true -> xan_vc_prove_nz(st, V2, (al_str(Op) ++ " divisor != 0"));
    false -> [true | st]
end))(), begin
    Ar = xan_st_alloc_fresh(s1, al_vec([var, "__utd_arith", int])),
    xan_vc_eval_arith_op(Op, IsFx, al_cdr(Brs), [al_vec([al_car(Ar), Rk, al_cdr(Ar)]) | Acc])
end);
    false -> case ((Op =:= '+') orelse (Op =:= 'fx+')) of
        true -> Ar_1 = xan_st_alloc_fresh(st, al_vec([var, "__add", int])),
        Rid = al_car(Ar_1),
        S1 = xan_st_add_eq_int(al_cdr(Ar_1), xan_lin_sub(xan_lin_var(Rid), xan_lin_add(xan_lin_var(A), xan_lin_var(V2)))),
        xan_let_ok((sr1(case al_truthy(IsFx) of
    true -> xan_vc_prove_range(S1, Rid, xan_fx_min(), xan_fx_max(), "fx+ result fixnum");
    false -> [true | S1]
end))(), xan_vc_eval_arith_op(Op, IsFx, al_cdr(Brs), [al_vec([Rid, Rk, sr1]) | Acc]));
        false -> case ((Op =:= '-') orelse (Op =:= 'fx-')) of
            true -> Ar_2 = xan_st_alloc_fresh(st, al_vec([var, "__sub", int])),
            Rid_1 = al_car(Ar_2),
            S1_1 = xan_st_add_eq_int(al_cdr(Ar_2), xan_lin_sub(xan_lin_var(Rid_1), xan_lin_sub(xan_lin_var(A), xan_lin_var(V2)))),
            xan_let_ok((sr1(case al_truthy(IsFx) of
    true -> xan_vc_prove_range(S1_1, Rid_1, xan_fx_min(), xan_fx_max(), "fx- result fixnum");
    false -> [true | S1_1]
end))(), xan_vc_eval_arith_op(Op, IsFx, al_cdr(Brs), [al_vec([Rid_1, Rk, sr1]) | Acc]));
            false -> case ((Op =:= '*') orelse (Op =:= 'fx*')) of
                true -> Ca = xan_vc_known_const(A, al_at(st, 3)),
                Cb = xan_vc_known_const(V2, al_at(st, 3)),
                ResPair = case (not (Ca =:= nil orelse Ca =:= [])) of
                    true -> Ar_3 = xan_st_alloc_fresh(st, al_vec([var, "__mulc", int])),
                    Rid_2 = al_car(Ar_3),
                    S1_2 = xan_st_add_eq_int(al_cdr(Ar_3), xan_lin_sub(xan_lin_var(Rid_2), xan_lin_var_c(V2, Ca))),
                    [Rid_2 | S1_2];
                    false -> case (not (Cb =:= nil orelse Cb =:= [])) of
                        true -> Ar_4 = xan_st_alloc_fresh(st, al_vec([var, "__mulc", int])),
                        Rid_3 = al_car(Ar_4),
                        S1_3 = xan_st_add_eq_int(al_cdr(Ar_4), xan_lin_sub(xan_lin_var(Rid_3), xan_lin_var_c(A, Cb))),
                        [Rid_3 | S1_3];
                        false -> K = ("mul:" ++ al_str(A) ++ ":" ++ al_str(V2)),
                        xan_st_alloc_cached(st, K, al_vec([mul, A, V2]))
                    end
                end,
                Rid_4 = al_car(ResPair),
                S1_4 = al_cdr(ResPair),
                xan_let_ok((sr1(case al_truthy(IsFx) of
    true -> xan_vc_prove_range(S1_4, Rid_4, xan_fx_min(), xan_fx_max(), "fx* result fixnum");
    false -> [true | S1_4]
end))(), xan_vc_eval_arith_op(Op, IsFx, al_cdr(Brs), [al_vec([Rid_4, Rk, sr1]) | Acc]));
                false -> case ((Op =:= '/') orelse (Op =:= mod) orelse (Op =:= 'fx/') orelse (Op =:= fxmod)) of
                    true -> xan_let_ok((s1(xan_vc_prove_nz(st, V2, (al_str(Op) ++ " divisor != 0"))))(), begin
    Cd = xan_vc_known_const(V2, al_at(s1, 3)),
    IsDiv = ((Op =:= '/') orelse (Op =:= 'fx/')),
    Pair = case ((not (Cd =:= nil orelse Cd =:= [])) andalso (not (Cd == 0))) of
        true ->
            Qr = xan_st_alloc_cached(s1, ("fdivc:" ++ al_str(A) ++ ":" ++ al_str(Cd)), al_vec(['fdiv-c', A, Cd])),
            Qid = al_car(Qr),
            S2 = al_cdr(Qr),
            case al_truthy(IsDiv) of
                true -> [Qid | S2];
                false -> xan_st_alloc_cached(S2, ("fmodc:" ++ al_str(A) ++ ":" ++ al_str(Cd)), al_vec(['fmod-c', A, Cd]))
            end;
        false ->
            Qr_1 = xan_st_alloc_cached(s1, ("fdiv:" ++ al_str(A) ++ ":" ++ al_str(V2)), al_vec([fdiv, A, V2])),
            Qid_1 = al_car(Qr_1),
            Rr = xan_st_alloc_cached(al_cdr(Qr_1), ("fmod:" ++ al_str(A) ++ ":" ++ al_str(V2)), al_vec([fmod, A, V2])),
            Rid_5 = al_car(Rr),
            Pr = xan_st_alloc_cached(al_cdr(Rr), ("mul:" ++ al_str(Qid_1) ++ ":" ++ al_str(V2)), al_vec([mul, Qid_1, V2])),
            [case al_truthy(IsDiv) of
    true -> Qid_1;
    false -> Rid_5
end | al_cdr(Pr)]
    end,
    Rid_6 = al_car(Pair),
    S2_1 = al_cdr(Pair),
    xan_let_ok((sr1(case al_truthy(IsFx) of
    true -> xan_vc_prove_range(S2_1, Rid_6, xan_fx_min(), xan_fx_max(), (al_str(Op) ++ " result fixnum"));
    false -> [true | S2_1]
end))(), xan_vc_eval_arith_op(Op, IsFx, al_cdr(Brs), [al_vec([Rid_6, Rk, sr1]) | Acc]))
end);
                    false -> case (Op =:= fxshl) of
                        true -> Ck = xan_vc_known_const(V2, al_at(st, 3)),
                        case ((Ck =:= nil orelse Ck =:= []) orelse (Ck < 0) orelse (Ck > 60)) of
                            true -> [nil | "fxshl requires provably constant shift count in 0..60"];
                            false ->
                                Mult = xan_pow2_loop(Ck, 1),
                                Ar_5 = xan_st_alloc_fresh(st, al_vec([var, "__fxshl", int])),
                                Rid_7 = al_car(Ar_5),
                                S1_5 = xan_st_add_eq_int(al_cdr(Ar_5), xan_lin_sub(xan_lin_var(Rid_7), xan_lin_var_c(A, Mult))),
                                xan_let_ok((sr1(xan_vc_prove_range(S1_5, Rid_7, xan_fx_min(), xan_fx_max(), "fxshl result fixnum")))(), xan_vc_eval_arith_op(Op, IsFx, al_cdr(Brs), [al_vec([Rid_7, Rk, sr1]) | Acc]))
                        end;
                        false -> [nil | ("Unsupported arithmetic op: " ++ al_str(Op))]
                    end
                end
            end
        end
    end
end)
            end
    end.

%% Evaluate typed vector operations with FULL runtime bounds, cap & domain safety VCs
%% Return the runtime maximum allocation length cap for a typed vector kind.
xan_vc_vec_cap_for(Vt) ->
    case Vt of
        i64vec -> xan_i64vec_cap();
        i32vec -> xan_i32vec_cap();
        u8vec -> xan_u8vec_cap();
        f32vec -> xan_f32vec_cap();
        f64vec -> xan_i64vec_cap();
        _ -> 0
    end.

%% Prove a vector element value fits within the domain of i64-vec, i32-vec, u8-vec, or f32-vec.
xan_vc_prove_vec_elem_range(St, Vt, ValId, ValK) ->
    case (Vt =:= i64vec) of
        true -> case (not (ValK =:= int)) of
            true -> [nil | "i64-vec element must be int"];
            false -> xan_vc_prove_range(St, ValId, xan_i64_raw_min(), xan_i64_raw_max(), "i64-vec element i64")
        end;
        false -> case (Vt =:= i32vec) of
            true -> case (not (ValK =:= int)) of
                true -> [nil | "i32-vec element must be int"];
                false -> xan_vc_prove_range(St, ValId, xan_i32_min(), xan_i32_max(), "i32-vec element i32")
            end;
            false -> case (Vt =:= u8vec) of
                true -> case (not (ValK =:= int)) of
                    true -> [nil | "u8-vec element must be int"];
                    false -> xan_vc_prove_range(St, ValId, 0, 255, "u8-vec element u8")
                end;
                false -> case (Vt =:= f32vec) of
                    true -> case ((ValK =:= float) orelse (ValK =:= int)) of
                        true -> [true | St];
                        false -> [nil | "f32-vec element must be float or int"]
                    end;
                    false -> [nil | "unknown vector type"]
                end
            end
        end
    end.

%% Return the symbolic element kind ('float for f32-vec, 'int for integer vectors).
xan_vc_vec_elem_kind(Vt) ->
    case (Vt =:= f32vec) of
        true -> float;
        false -> int
    end.

%% Symbolically evaluate typed vector ops and len/length, discharging bounds, cap, equal-length, and element-range VCs.
xan_vc_eval_vec_op(Op, Brs, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            Ids = al_at(B, 0),
            Ks = al_at(B, 1),
            St = al_at(B, 2),
            Nargs = xan_proper_list_len(Ids),
            case ((Op =:= 'i64-vec-len') orelse (Op =:= 'i32-vec-len') orelse (Op =:= 'u8-vec-len') orelse (Op =:= 'f32-vec-len')) of
                true -> Want = case Op of
                    'i64-vec-len' -> i64vec;
                    'i32-vec-len' -> i32vec;
                    'u8-vec-len' -> u8vec;
                    _ -> f32vec
                end,
                case (not ((Nargs =:= 1) andalso (al_nth(0, Ks) =:= Want))) of
                    true -> [nil | (al_str(Op) ++ " requires 1 arg of type " ++ al_str(Want))];
                    false ->
                        Lr = xan_st_vlen(St, al_nth(0, Ids)),
                        xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([al_car(Lr), int, al_cdr(Lr)]) | Acc])
                end;
                false -> case (Op =:= len) of
                    true -> case (not (Nargs =:= 1)) of
                        true -> [nil | "len requires 1 arg"];
                        false ->
                            K0 = al_nth(0, Ks),
                            case ((K0 =:= i64vec) orelse (K0 =:= i32vec) orelse (K0 =:= u8vec) orelse (K0 =:= f32vec) orelse (K0 =:= f64vec) orelse (K0 =:= str) orelse al_truthy(xan_vec_kind_p(K0)) orelse al_truthy(xan_list_kind_p(K0))) of
                                true ->
                                    Lr_1 = xan_st_vlen(St, al_nth(0, Ids)),
                                    xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([al_car(Lr_1), int, al_cdr(Lr_1)]) | Acc]);
                                false -> xan_err_cat("len unsupported on type ", al_str(K0))
                            end
                    end;
                    false -> case (Op =:= length) of
                        true -> case (not (Nargs =:= 1)) of
                            true -> [nil | "length requires 1 arg"];
                            false ->
                                K0_1 = al_nth(0, Ks),
                                case ((K0_1 =:= str) orelse al_truthy(xan_vec_kind_p(K0_1)) orelse al_truthy(xan_list_kind_p(K0_1))) of
                                    true ->
                                        Lr_2 = xan_st_vlen(St, al_nth(0, Ids)),
                                        xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([al_car(Lr_2), int, al_cdr(Lr_2)]) | Acc]);
                                    false -> [nil | ("length unsupported on typed vector/type " ++ al_str(K0_1) ++ " (use len)")]
                                end
                        end;
                        false -> case ((Op =:= 'i64-vec-make') orelse (Op =:= 'i32-vec-make') orelse (Op =:= 'u8-vec-make') orelse (Op =:= 'f32-vec-make')) of
                            true -> case (not (Nargs =:= 2)) of
                                true -> xan_err_cat(al_str(Op), " requires 2 args");
                                false ->
                                    Vt = case Op of
                                        'i64-vec-make' -> i64vec;
                                        'i32-vec-make' -> i32vec;
                                        'u8-vec-make' -> u8vec;
                                        _ -> f32vec
                                    end,
                                    NId = al_nth(0, Ids),
                                    VId = al_nth(1, Ids),
                                    case (not (al_nth(0, Ks) =:= int)) of
                                        true -> xan_err_cat(al_str(Op), " size must be int");
                                        false ->
                                            xan_let_ok((r1(xan_vc_prove_range(St, NId, 0, xan_vc_vec_cap_for(Vt), (al_str(Op) ++ " length cap"))))(r2(xan_vc_prove_vec_elem_range(r1, Vt, VId, al_nth(1, Ks)))), begin
    Ar = xan_st_app(r2, ("vmake:" ++ al_str(Vt)), [vmake | Vt], [NId, VId], Vt),
    Vid = al_car(Ar),
    Lr_3 = xan_st_vlen(al_cdr(Ar), Vid),
    S3 = xan_st_add_eq_int(al_cdr(Lr_3), xan_lin_sub(xan_lin_var(al_car(Lr_3)), xan_lin_var(NId))),
    xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([Vid, Vt, S3]) | Acc])
end)
                                    end
                            end;
                            false -> case ((Op =:= 'i64-vec-ref') orelse (Op =:= 'i32-vec-ref') orelse (Op =:= 'u8-vec-ref') orelse (Op =:= 'f32-vec-ref')) of
                                true -> case (not (Nargs =:= 2)) of
                                    true -> xan_err_cat(al_str(Op), " requires 2 args");
                                    false ->
                                        Vt_1 = case Op of
                                            'i64-vec-ref' -> i64vec;
                                            'i32-vec-ref' -> i32vec;
                                            'u8-vec-ref' -> u8vec;
                                            _ -> f32vec
                                        end,
                                        VId_1 = al_nth(0, Ids),
                                        IId = al_nth(1, Ids),
                                        case (not ((al_nth(0, Ks) =:= Vt_1) andalso (al_nth(1, Ks) =:= int))) of
                                            true -> xan_err_cat(al_str(Op), " type mismatch");
                                            false ->
                                                Lr_4 = xan_st_vlen(St, VId_1),
                                                Lid = al_car(Lr_4),
                                                S1 = al_cdr(Lr_4),
                                                xan_let_ok((r1(xan_vc_prove_le(S1, xan_lin_var_c(IId, -1), (al_str(Op) ++ " index >= 0"))))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(IId), xan_lin_var(Lid)), xan_lin_const(1)), (al_str(Op) ++ " index < len")))), begin
    Ek = xan_vc_vec_elem_kind(Vt_1),
    Ar_1 = xan_st_app(r2, ("vref:" ++ al_str(Vt_1)), [vref | Vt_1], [VId_1, IId], Ek),
    Rid = al_car(Ar_1),
    S2 = al_cdr(Ar_1),
    S3_1 = case (Vt_1 =:= u8vec) of
        true -> xan_st_add_le(xan_st_add_le(S2, xan_lin_var_c(Rid, -1)), xan_lin_add(xan_lin_var(Rid), xan_lin_const(-255)));
        false -> case (Vt_1 =:= i32vec) of
            true -> xan_st_add_le(xan_st_add_le(S2, xan_lin_add(xan_lin_var_c(Rid, -1), xan_lin_const(xan_i32_min()))), xan_lin_add(xan_lin_var(Rid), xan_lin_const((0 - xan_i32_max()))));
            false -> case (Vt_1 =:= i64vec) of
                true -> xan_st_assume_range(S2, Rid, xan_i64_raw_min(), xan_i64_raw_max());
                false -> S2
            end
        end
    end,
    xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([Rid, Ek, S3_1]) | Acc])
end)
                                        end
                                end;
                                false -> case ((Op =:= 'i64-vec-set') orelse (Op =:= 'i32-vec-set') orelse (Op =:= 'u8-vec-set') orelse (Op =:= 'f32-vec-set')) of
                                    true -> case (not (Nargs =:= 3)) of
                                        true -> xan_err_cat(al_str(Op), " requires 3 args");
                                        false ->
                                            Vt_2 = case Op of
                                                'i64-vec-set' -> i64vec;
                                                'i32-vec-set' -> i32vec;
                                                'u8-vec-set' -> u8vec;
                                                _ -> f32vec
                                            end,
                                            VId_2 = al_nth(0, Ids),
                                            IId_1 = al_nth(1, Ids),
                                            XId = al_nth(2, Ids),
                                            case (not ((al_nth(0, Ks) =:= Vt_2) andalso (al_nth(1, Ks) =:= int))) of
                                                true -> xan_err_cat(al_str(Op), " type mismatch");
                                                false ->
                                                    Lr_5 = xan_st_vlen(St, VId_2),
                                                    Lid_1 = al_car(Lr_5),
                                                    S1_1 = al_cdr(Lr_5),
                                                    xan_let_ok((r1(xan_vc_prove_le(S1_1, xan_lin_var_c(IId_1, -1), (al_str(Op) ++ " index >= 0"))))(r2(xan_vc_prove_le(r1, xan_lin_add(xan_lin_sub(xan_lin_var(IId_1), xan_lin_var(Lid_1)), xan_lin_const(1)), (al_str(Op) ++ " index < len"))), r3(xan_vc_prove_vec_elem_range(r2, Vt_2, XId, al_nth(2, Ks)))), begin
    Ar_2 = xan_st_app(r3, ("vset:" ++ al_str(Vt_2)), [vset | Vt_2], [VId_2, IId_1, XId], Vt_2),
    Nid = al_car(Ar_2),
    Nlr = xan_st_vlen(al_cdr(Ar_2), Nid),
    S4 = xan_st_add_eq_int(al_cdr(Nlr), xan_lin_sub(xan_lin_var(al_car(Nlr)), xan_lin_var(Lid_1))),
    xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([Nid, Vt_2, S4]) | Acc])
end)
                                            end
                                    end;
                                    false -> case ((Op =:= 'i32-vec-add') orelse (Op =:= 'f32-vec-add') orelse (Op =:= 'i32-vec-dot')) of
                                        true -> case (not (Nargs =:= 2)) of
                                            true -> xan_err_cat(al_str(Op), " requires 2 args");
                                            false ->
                                                Vt_3 = case (Op =:= 'f32-vec-add') of
                                                    true -> f32vec;
                                                    false -> i32vec
                                                end,
                                                AId = al_nth(0, Ids),
                                                BId = al_nth(1, Ids),
                                                case (not ((al_nth(0, Ks) =:= Vt_3) andalso (al_nth(1, Ks) =:= Vt_3))) of
                                                    true -> xan_err_cat(al_str(Op), " type mismatch");
                                                    false ->
                                                        La = xan_st_vlen(St, AId),
                                                        Lb = xan_st_vlen(al_cdr(La), BId),
                                                        xan_let_ok((er(xan_vc_prove_int_eq(al_cdr(Lb), al_car(La), al_car(Lb), (al_str(Op) ++ " equal lengths"))))(), case (Op =:= 'i32-vec-dot') of
    true ->
        Ar_3 = xan_st_app(er, "i32dot", i32dot, [AId, BId], int),
        xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([al_car(Ar_3), int, al_cdr(Ar_3)]) | Acc]);
    false ->
        Ar_4 = xan_st_app(er, ("vadd:" ++ al_str(Vt_3)), [vadd | Vt_3], [AId, BId], Vt_3),
        Nid_1 = al_car(Ar_4),
        Nlr_1 = xan_st_vlen(al_cdr(Ar_4), Nid_1),
        S3_2 = xan_st_add_eq_int(al_cdr(Nlr_1), xan_lin_sub(xan_lin_var(al_car(Nlr_1)), xan_lin_var(al_car(La)))),
        xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([Nid_1, Vt_3, S3_2]) | Acc])
end)
                                                end
                                        end;
                                        false -> case (Op =:= 'f32-vec-scale') of
                                            true -> case (not (Nargs =:= 2)) of
                                                true -> [nil | "f32-vec-scale requires 2 args"];
                                                false ->
                                                    AId_1 = al_nth(0, Ids),
                                                    KId = al_nth(1, Ids),
                                                    case (not ((al_nth(0, Ks) =:= f32vec) andalso (al_nth(1, Ks) =:= float))) of
                                                        true -> [nil | "f32-vec-scale type mismatch (expected f32-vec and f64)"];
                                                        false ->
                                                            La_1 = xan_st_vlen(St, AId_1),
                                                            Ar_5 = xan_st_app(al_cdr(La_1), "f32scale", f32scale, [AId_1, KId], f32vec),
                                                            Nid_2 = al_car(Ar_5),
                                                            Nlr_2 = xan_st_vlen(al_cdr(Ar_5), Nid_2),
                                                            S3_3 = xan_st_add_eq_int(al_cdr(Nlr_2), xan_lin_sub(xan_lin_var(al_car(Nlr_2)), xan_lin_var(al_car(La_1)))),
                                                            xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([Nid_2, f32vec, S3_3]) | Acc])
                                                    end
                                            end;
                                            false -> case (Op =:= 'u8-vec-find') of
                                                true -> case (not (Nargs =:= 3)) of
                                                    true -> [nil | "u8-vec-find requires 3 args"];
                                                    false ->
                                                        VId_3 = al_nth(0, Ids),
                                                        BId_1 = al_nth(1, Ids),
                                                        SId = al_nth(2, Ids),
                                                        case (not ((al_nth(0, Ks) =:= u8vec) andalso (al_nth(1, Ks) =:= int) andalso (al_nth(2, Ks) =:= int))) of
                                                            true -> [nil | "u8-vec-find type mismatch"];
                                                            false ->
                                                                Lr_6 = xan_st_vlen(St, VId_3),
                                                                Lid_2 = al_car(Lr_6),
                                                                S1_2 = al_cdr(Lr_6),
                                                                xan_let_ok((r1(xan_vc_prove_range(S1_2, BId_1, 0, 255, "u8-vec-find byte")))(r2(xan_vc_prove_le(r1, xan_lin_var_c(SId, -1), "u8-vec-find start >= 0")), r3(xan_vc_prove_le(r2, xan_lin_sub(xan_lin_var(SId), xan_lin_var(Lid_2)), "u8-vec-find start <= len"))), begin
    Ar_6 = xan_st_app(r3, "u8find", u8find, [VId_3, BId_1, SId], int),
    Rid_1 = al_car(Ar_6),
    S4_1 = xan_st_add_le(al_cdr(Ar_6), xan_lin_add(xan_lin_var_c(Rid_1, -1), xan_lin_const(-1))),
    S5 = xan_st_add_le(S4_1, xan_lin_add(xan_lin_sub(xan_lin_var(Rid_1), xan_lin_var(Lid_2)), xan_lin_const(1))),
    xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([Rid_1, int, S5]) | Acc])
end)
                                                        end
                                                end;
                                                false -> case ((Op =:= 'i64-vec-sum') orelse (Op =:= 'i32-vec-sum') orelse (Op =:= 'u8-vec-sum')) of
                                                    true -> Want_1 = case Op of
                                                        'i64-vec-sum' -> i64vec;
                                                        'i32-vec-sum' -> i32vec;
                                                        _ -> u8vec
                                                    end,
                                                    case (not ((Nargs =:= 1) andalso (al_nth(0, Ks) =:= Want_1))) of
                                                        true -> [nil | (al_str(Op) ++ " requires 1 arg of type " ++ al_str(Want_1))];
                                                        false ->
                                                            Vid_1 = al_nth(0, Ids),
                                                            Lr_7 = xan_st_vlen(St, Vid_1),
                                                            Lid_3 = al_car(Lr_7),
                                                            Ar_7 = xan_st_app(al_cdr(Lr_7), ("vsum:" ++ al_str(Want_1)), [vsum | Want_1], [Vid_1], int),
                                                            Rid_2 = al_car(Ar_7),
                                                            S0 = al_cdr(Ar_7),
                                                            S1_3 = case (Op =:= 'u8-vec-sum') of
                                                                true -> xan_st_add_le(xan_st_add_le(S0, xan_lin_var_c(Rid_2, -1)), xan_lin_sub(xan_lin_var(Rid_2), xan_lin_var_c(Lid_3, 255)));
                                                                false -> case (Op =:= 'i32-vec-sum') of
                                                                    true -> xan_st_add_le(xan_st_add_le(S0, xan_lin_add(xan_lin_var_c(Lid_3, xan_i32_min()), xan_lin_var_c(Rid_2, -1))), xan_lin_sub(xan_lin_var(Rid_2), xan_lin_var_c(Lid_3, xan_i32_max())));
                                                                    false -> xan_st_add_le(xan_st_add_le(S0, xan_lin_add(xan_lin_var_c(Lid_3, xan_i64_raw_min()), xan_lin_var_c(Rid_2, -1))), xan_lin_sub(xan_lin_var(Rid_2), xan_lin_var_c(Lid_3, xan_i64_raw_max())))
                                                                end
                                                            end,
                                                            xan_vc_eval_vec_op(Op, al_cdr(Brs), [al_vec([Rid_2, int, S1_3]) | Acc])
                                                    end;
                                                    false -> xan_err_cat("Unsupported vector op: ", al_str(Op))
                                                end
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

%% Symbolically evaluate safe stdlib helpers (map-get-or, get-or, vec-get-or, pvec-get-or, list-head-or, try-parse-lisp),
%% checking argument types and fix61 defaults; element results are opaque terms of unvalidated (utd) kind.
xan_vc_eval_safe_stdlib(Op, Brs, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            Ids = al_at(B, 0),
            Ks = al_at(B, 1),
            St = al_at(B, 2),
            Nargs = xan_proper_list_len(Ids),
            case ((Op =:= 'map-get-or') orelse (Op =:= 'get-or')) of
                true -> case (not (Nargs =:= 3)) of
                    true -> xan_err_cat(al_str(Op), " requires 3 args");
                    false ->
                        Mk = al_nth(0, Ks),
                        Kk = al_nth(1, Ks),
                        Dk = al_nth(2, Ks),
                        case (not ((is_list(Mk) andalso Mk =/= []) andalso (al_car(Mk) =:= map) andalso al_pairp(al_cdr(Mk)))) of
                            true -> xan_err_cat(al_str(Op), " requires parameterized (map K V) container");
                            false ->
                                ExpKk = al_car(al_cdr(Mk)),
                                ExpVk = al_cdr(al_cdr(Mk)),
                                case (not (al_truthy(xan_kind_compat_p(Kk, ExpKk)) andalso al_truthy(xan_kind_compat_p(Dk, ExpVk)))) of
                                    true -> xan_err_cat(al_str(Op), " key/default type mismatch");
                                    false ->
                                        xan_let_ok((s1(case (ExpVk =:= int) of
    true -> xan_vc_prove_range(St, al_nth(2, Ids), xan_fx_min(), xan_fx_max(), (al_str(Op) ++ " default fix61"));
    false -> [true | St]
end))(), begin
    Ar = xan_st_app(s1, "map-get-or", 'map-get-or', Ids, ExpVk),
    Rid = al_car(Ar),
    xan_vc_eval_safe_stdlib(Op, al_cdr(Brs), [al_vec([Rid, xan_utd_kind(ExpVk), al_cdr(Ar)]) | Acc])
end)
                                end
                        end
                end;
                false -> case (Op =:= 'vec-get-or') of
                    true -> case (not (Nargs =:= 3)) of
                        true -> [nil | "vec-get-or requires 3 args"];
                        false ->
                            Vk = al_nth(0, Ks),
                            Ik = al_nth(1, Ks),
                            Dk_1 = al_nth(2, Ks),
                            case (not ((is_list(Vk) andalso Vk =/= []) andalso (al_car(Vk) =:= vec) andalso (Ik =:= int))) of
                                true -> [nil | "vec-get-or requires parameterized (vec T) and i64 index"];
                                false ->
                                    Ek = al_cdr(Vk),
                                    case (not al_truthy(xan_kind_compat_p(Dk_1, Ek))) of
                                        true -> [nil | "vec-get-or default type mismatch"];
                                        false ->
                                            xan_let_ok((s1(case (Ek =:= int) of
    true -> xan_vc_prove_range(St, al_nth(2, Ids), xan_fx_min(), xan_fx_max(), "vec-get-or default fix61");
    false -> [true | St]
end))(), begin
    Ar_1 = xan_st_app(s1, "vec-get-or", 'vec-get-or', Ids, Ek),
    Rid_1 = al_car(Ar_1),
    xan_vc_eval_safe_stdlib(Op, al_cdr(Brs), [al_vec([Rid_1, xan_utd_kind(Ek), al_cdr(Ar_1)]) | Acc])
end)
                                    end
                            end
                    end;
                    false -> case (Op =:= 'pvec-get-or') of
                        true -> case (not (Nargs =:= 3)) of
                            true -> [nil | "pvec-get-or requires 3 args"];
                            false ->
                                Pvk = al_nth(0, Ks),
                                Ik_1 = al_nth(1, Ks),
                                Dk_2 = al_nth(2, Ks),
                                case (not ((is_list(Pvk) andalso Pvk =/= []) andalso (al_car(Pvk) =:= pvec) andalso (Ik_1 =:= int))) of
                                    true -> [nil | "pvec-get-or requires parameterized (pvec T) and i64 index"];
                                    false ->
                                        Ek_1 = al_cdr(Pvk),
                                        case (not al_truthy(xan_kind_compat_p(Dk_2, Ek_1))) of
                                            true -> [nil | "pvec-get-or default type mismatch"];
                                            false ->
                                                xan_let_ok((s1(case (Ek_1 =:= int) of
    true -> xan_vc_prove_range(St, al_nth(2, Ids), xan_fx_min(), xan_fx_max(), "pvec-get-or default fix61");
    false -> [true | St]
end))(), begin
    Ar_2 = xan_st_app(s1, "pvec-get-or", 'pvec-get-or', Ids, Ek_1),
    Rid_2 = al_car(Ar_2),
    xan_vc_eval_safe_stdlib(Op, al_cdr(Brs), [al_vec([Rid_2, xan_utd_kind(Ek_1), al_cdr(Ar_2)]) | Acc])
end)
                                        end
                                end
                        end;
                        false -> case (Op =:= 'list-head-or') of
                            true -> case (not (Nargs =:= 2)) of
                                true -> [nil | "list-head-or requires 2 args"];
                                false ->
                                    Lk = al_nth(0, Ks),
                                    Dk_3 = al_nth(1, Ks),
                                    case (Lk =:= 'empty-list') of
                                        true -> xan_vc_eval_safe_stdlib(Op, al_cdr(Brs), [al_vec([al_nth(1, Ids), Dk_3, St]) | Acc]);
                                        false -> case ((is_list(Lk) andalso Lk =/= []) andalso (al_car(Lk) =:= list)) of
                                            true -> Ek_2 = al_cdr(Lk),
                                            case (not al_truthy(xan_kind_compat_p(Dk_3, Ek_2))) of
                                                true -> [nil | "list-head-or default type mismatch"];
                                                false ->
                                                    xan_let_ok((s1(case (Ek_2 =:= int) of
    true -> xan_vc_prove_range(St, al_nth(1, Ids), xan_fx_min(), xan_fx_max(), "list-head-or default fix61");
    false -> [true | St]
end))(), begin
    Ar_3 = xan_st_app(s1, "list-head-or", 'list-head-or', Ids, Ek_2),
    Rid_3 = al_car(Ar_3),
    xan_vc_eval_safe_stdlib(Op, al_cdr(Brs), [al_vec([Rid_3, xan_utd_kind(Ek_2), al_cdr(Ar_3)]) | Acc])
end)
                                            end;
                                            false -> [nil | "list-head-or requires parameterized (list T) container"]
                                        end
                                    end
                            end;
                            false -> case (Op =:= 'try-parse-lisp') of
                                true -> case (not ((Nargs =:= 1) andalso (al_nth(0, Ks) =:= str))) of
                                    true -> [nil | "try-parse-lisp requires 1 str argument"];
                                    false ->
                                        Ar_4 = xan_st_app(St, "try-parse-lisp", 'try-parse-lisp', Ids, vec),
                                        Rid_4 = al_car(Ar_4),
                                        xan_vc_eval_safe_stdlib(Op, al_cdr(Brs), [al_vec([Rid_4, vec, al_cdr(Ar_4)]) | Acc])
                                end;
                                false -> xan_err_cat("Unsupported safe stdlib op: ", al_str(Op))
                            end
                        end
                    end
                end
            end
    end.

%% Extract (ctor-name . field-ids) if a term ID directly denotes an ADT constructor application.
xan_vc_ctor_info_of(Tid, Terms) ->
    case (not maps:is_key(Tid, Terms)) of
        true -> nil;
        false ->
            D = maps:get(Tid, Terms, nil),
            case ((al_at(D, 0) =:= app) andalso al_pairp(al_at(D, 1)) andalso (al_car(al_at(D, 1)) =:= ctor)) of
                true -> [al_cdr(al_at(D, 1)) | al_at(D, 2)];
                false -> nil
            end
    end.

%% Search path term-equality hypotheses to find a known ADT constructor bound to a scrutinee term.
xan_vc_find_bound_ctor_loop(Sv, Teqs, Terms) ->
    case (Teqs =:= nil orelse Teqs =:= []) of
        true -> nil;
        false ->
            P = al_car(Teqs),
            Other = case (al_car(P) =:= Sv) of
                true -> al_cdr(P);
                false -> case (al_cdr(P) =:= Sv) of
                    true -> al_car(P);
                    false -> nil
                end
            end,
            case (Other =:= nil orelse Other =:= []) of
                true -> xan_vc_find_bound_ctor_loop(Sv, al_cdr(Teqs), Terms);
                false ->
                    Ci = xan_vc_ctor_info_of(Other, Terms),
                    case (not (Ci =:= nil orelse Ci =:= [])) of
                        true -> Ci;
                        false -> xan_vc_find_bound_ctor_loop(Sv, al_cdr(Teqs), Terms)
                    end
            end
    end.

%% Return the known ADT constructor and field IDs for a scrutinee term from its descriptor or path equalities.
xan_vc_find_bound_ctor(Sv, St) ->
    C0 = xan_vc_ctor_info_of(Sv, al_at(St, 1)),
    case (not (C0 =:= nil orelse C0 =:= [])) of
        true -> C0;
        false -> xan_vc_find_bound_ctor_loop(Sv, al_at(St, 4), al_at(St, 1))
    end.

%% Is a match pattern catch-all-like (_, else, t, a binding variable, or an (or ...) with such an alternative)?
xan_pat_wild_like_p(Pat, Vmap) ->
    case ((Pat =:= '_') orelse (Pat =:= 'else') orelse (Pat =:= true)) of
        true -> true;
        false -> case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= []))) of
            true -> (not (maps:is_key(Pat, Vmap) andalso al_null(al_at(maps:get(Pat, Vmap, nil), 2))));
            false -> case ((is_list(Pat) andalso Pat =/= []) andalso (al_car(Pat) =:= 'or')) of
                true -> xan_pats_any_wild_like_p(al_cdr(Pat), Vmap);
                false -> nil
            end
        end
    end.

%% Does any pattern in a list look like a catch-all (see xan-pat-wild-like-p)?
xan_pats_any_wild_like_p(Ps, Vmap) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case al_truthy(xan_pat_wild_like_p(al_car(Ps), Vmap)) of
            true -> true;
            false -> xan_pats_any_wild_like_p(al_cdr(Ps), Vmap)
        end
    end.

%% Match an arm against scrutinee (sv, sk0) -> (cons t (vec matched-env-sts fallthrough-sts)) | (cons nil err); a utd
%% scrutinee matches on its stripped kind, binders stay utd, and catch-all or t/nil arms on it fail closed.
xan_vc_match_pat(Pat, Sv, Sk0, Env, St, Genv, FromOr, IsTop) ->
    U = xan_utd_p(Sk0),
    Sk = xan_strip_utd(Sk0),
    case (al_truthy(U) andalso al_truthy(IsTop) andalso (is_list(Sk) andalso Sk =/= []) andalso ((al_car(Sk) =:= data) orelse (al_car(Sk) =:= struct)) andalso al_truthy(xan_pat_wild_like_p(Pat, xan_ge_vmap(Genv)))) of
        true -> [nil | ("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: " ++ al_str(Sk))];
        false -> case (al_truthy(U) andalso ((Pat =:= true) orelse (Pat =:= nil orelse Pat =:= []))) of
            true -> [nil | ("Pattern t/nil on an unvalidated value is unmodeled: " ++ al_str(Sk))];
            false -> case (al_truthy(U) andalso (is_number(Pat) orelse is_list(Pat))) of
                true -> [nil | ("Literal pattern on an unvalidated value (payload, element or generic field) is unmodeled: " ++ al_str(Sk))];
                false -> case (Pat =:= '_') of
                    true -> [true | al_vec([[[Env | St]], nil])];
                    false -> case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (not (Pat =:= true))) of
                        true -> Vmap = xan_ge_vmap(Genv),
                        case (maps:is_key(Pat, Vmap) andalso al_null(al_at(maps:get(Pat, Vmap, nil), 2))) of
                            true ->
                                case (not ((is_list(Sk) andalso Sk =/= []) andalso (al_car(Sk) =:= data) andalso (al_car(al_cdr(Sk)) =:= al_at(maps:get(Pat, Vmap, nil), 0)))) of
                                    true -> [nil | ("ADT pattern '" ++ al_str(Pat) ++ "' does not match scrutinee type " ++ al_str(Sk))];
                                    false ->
                                        Bc = xan_vc_find_bound_ctor(Sv, St),
                                        case (not (Bc =:= nil orelse Bc =:= [])) of
                                            true ->
                                                case (al_car(Bc) =:= Pat) of
                                                    true -> [true | al_vec([[[Env | St]], nil])];
                                                    false -> [true | al_vec([nil, [St]])]
                                                end;
                                            false ->
                                                Cr = xan_st_app(St, ("ctor:" ++ al_str(Pat)), [ctor | Pat], nil, Sk),
                                                Cid = al_car(Cr),
                                                S1 = al_cdr(Cr),
                                                MSt = xan_st_add_teq(S1, Sv, Cid),
                                                FSt = xan_st_add_tne(S1, Sv, Cid),
                                                xan_let_ok((mp(xan_vc_prune_states([MSt], nil)))(fp(xan_vc_prune_states([FSt], nil))), [true | al_vec([xan_vc_tag_env(Env, mp, nil), fp])])
                                        end
                                end;
                            false -> [true | al_vec([[[al_put(Env, Pat, [Sv | Sk0]) | St]], nil])]
                        end;
                        false -> case (Pat =:= true) of
                            true -> case (Sk =:= bool) of
                                true -> xan_let_ok((mp(xan_vc_prune_states([xan_st_add_teq(St, Sv, xan_st_true_id())], nil)))(fp(xan_vc_prune_states([xan_st_add_tne(St, Sv, xan_st_true_id())], nil))), [true | al_vec([xan_vc_tag_env(Env, mp, nil), fp])]);
                                false -> case (al_truthy(IsTop) andalso (not al_truthy(FromOr)) andalso (is_list(Sk) andalso Sk =/= []) andalso (al_car(Sk) =:= data)) of
                                    true -> [true | al_vec([[[Env | St]], nil])];
                                    false -> xan_err_cat("Pattern 't' is not a valid wildcard for type ", al_str(Sk))
                                end
                            end;
                            false -> case (Pat =:= nil orelse Pat =:= []) of
                                true -> case (Sk =:= bool) of
                                    true -> xan_let_ok((mp(xan_vc_prune_states([xan_st_add_teq(St, Sv, xan_st_false_id())], nil)))(fp(xan_vc_prune_states([xan_st_add_tne(St, Sv, xan_st_false_id())], nil))), [true | al_vec([xan_vc_tag_env(Env, mp, nil), fp])]);
                                    false -> case al_truthy(xan_list_kind_p(Sk)) of
                                        true -> Lr = xan_st_vlen(St, Sv),
                                        Lid = al_car(Lr),
                                        S1_1 = al_cdr(Lr),
                                        xan_let_ok((mp(xan_vc_prune_states([xan_st_add_eq_int(S1_1, xan_lin_var(Lid))], nil)))(fp(xan_vc_prune_states([xan_st_add_le(S1_1, xan_lin_add(xan_lin_var_c(Lid, -1), xan_lin_const(1)))], nil))), [true | al_vec([xan_vc_tag_env(Env, mp, nil), fp])]);
                                        false -> xan_err_cat("Pattern 'nil' does not match type ", al_str(Sk))
                                    end
                                end;
                                false -> case is_number(Pat) of
                                    true -> case (not (Sk =:= int)) of
                                        true -> [nil | ("Integer pattern " ++ al_str(Pat) ++ " does not match type " ++ al_str(Sk))];
                                        false ->
                                            MSt_1 = xan_st_add_eq_int(St, xan_lin_add(xan_lin_var(Sv), xan_lin_const((0 - Pat)))),
                                            F1 = xan_st_add_le(St, xan_lin_add(xan_lin_var(Sv), xan_lin_const((1 + (0 - Pat))))),
                                            F2 = xan_st_add_le(St, xan_lin_add(xan_lin_var_c(Sv, -1), xan_lin_const((Pat + 1)))),
                                            xan_let_ok((mp(xan_vc_prune_states([MSt_1], nil)))(fp(xan_vc_prune_states([F1, F2], nil))), [true | al_vec([xan_vc_tag_env(Env, mp, nil), fp])])
                                    end;
                                    false -> case is_list(Pat) of
                                        true -> case (not (Sk =:= str)) of
                                            true -> xan_err_cat("String pattern does not match type ", al_str(Sk));
                                            false ->
                                                Lr_1 = xan_st_lit(St, Pat, str),
                                                Lid_1 = al_car(Lr_1),
                                                S1_2 = al_cdr(Lr_1),
                                                xan_let_ok((mp(xan_vc_prune_states([xan_st_add_teq(S1_2, Sv, Lid_1)], nil)))(fp(xan_vc_prune_states([xan_st_add_tne(S1_2, Sv, Lid_1)], nil))), [true | al_vec([xan_vc_tag_env(Env, mp, nil), fp])])
                                        end;
                                        false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_truthy(xan_proper_list_p(Pat)) andalso is_atom(al_car(Pat))) of
                                            true -> Hd = al_car(Pat),
                                            case (Hd =:= 'or') of
                                                true -> xan_vc_match_or_alts(al_cdr(Pat), Sv, Sk0, Env, [St], Genv, nil);
                                                false -> case maps:is_key(Hd, xan_ge_vmap(Genv)) of
                                                    true -> Vrec = maps:get(Hd, xan_ge_vmap(Genv), nil),
                                                    Dname = al_at(Vrec, 0),
                                                    Fspecs = al_at(Vrec, 2),
                                                    case (not ((is_list(Sk) andalso Sk =/= []) andalso (al_car(Sk) =:= data) andalso (al_car(al_cdr(Sk)) =:= Dname))) of
                                                        true -> [nil | ("ADT pattern '" ++ al_str(Hd) ++ "' does not match scrutinee type " ++ al_str(Sk))];
                                                        false ->
                                                            Drec = maps:get(Dname, xan_ge_dmap(Genv), nil),
                                                            TpBind = xan_bind_tparams(al_at(Drec, 0), al_cdr(al_cdr(Sk)), #{}),
                                                            FksR = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind, nil),
                                                            case al_null(al_car(FksR)) of
                                                                true -> xan_err_cat("Could not resolve ADT field types for ", al_str(Hd));
                                                                false ->
                                                                    Fks = al_cdr(FksR),
                                                                    Bc_1 = xan_vc_find_bound_ctor(Sv, St),
                                                                    case (not (Bc_1 =:= nil orelse Bc_1 =:= [])) of
                                                                        true ->
                                                                            case (al_car(Bc_1) =:= Hd) of
                                                                                true -> xan_vc_match_subpats(al_cdr(Pat), al_cdr(Bc_1), Fks, [[Env | St]], nil, Genv);
                                                                                false -> [true | al_vec([nil, [St]])]
                                                                            end;
                                                                        false ->
                                                                            Ar = xan_vc_alloc_adt_fields(al_cdr(Pat), Fks, St, nil),
                                                                            Fids = al_car(Ar),
                                                                            S1_3 = al_cdr(Ar),
                                                                            Cr_1 = xan_st_app(S1_3, ("ctor:" ++ al_str(Hd)), [ctor | Hd], Fids, Sk),
                                                                            Cid_1 = al_car(Cr_1),
                                                                            S2 = al_cdr(Cr_1),
                                                                            SrSv = xan_st_sizeof(S2, Sv),
                                                                            S3 = xan_vc_add_adt_sizeof_eq(al_car(SrSv), Fids, Fks, al_cdr(SrSv)),
                                                                            MSt_2 = xan_st_add_teq(S3, Sv, Cid_1),
                                                                            FSt_1 = xan_st_add_tne(S2, Sv, Cid_1),
                                                                            xan_let_ok((mp(xan_vc_prune_states([MSt_2], nil)))(fp(xan_vc_prune_states([FSt_1], nil))), xan_vc_match_subpats(al_cdr(Pat), Fids, Fks, xan_vc_tag_env(Env, mp, nil), fp, Genv))
                                                                    end
                                                            end
                                                    end;
                                                    false -> xan_err_cat("Unsupported match pattern: ", al_str(Hd))
                                                end
                                            end;
                                            false -> [nil | "Unsupported match pattern"]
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

%% Pair a symbolic environment with every state in a list.
xan_vc_tag_env(Env, Sts, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> lists:reverse(Acc);
        false -> xan_vc_tag_env(Env, al_cdr(Sts), [[Env | al_car(Sts)] | Acc])
    end.

%% Resolve formal struct/ADT field type specs into concrete semantic kinds under a type-parameter binding map.
xan_vc_field_kinds(Fspecs, Smap, Dmap, TpBind, Acc) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            K = xan_type_kind(al_cdr(al_car(Fspecs)), Smap, Dmap, TpBind),
            case (K =:= nil orelse K =:= []) of
                true -> [nil];
                false -> xan_vc_field_kinds(al_cdr(Fspecs), Smap, Dmap, TpBind, [K | Acc])
            end
    end.

%% Allocate fresh symbolic variables for unpacked ADT constructor fields. No range is assumed: payloads are never
%% checked by `match` (a forged or generic payload may be a BigInt, float or any other value).
xan_vc_alloc_adt_fields(Pats, Fks, St, Acc) ->
    case (Fks =:= nil orelse Fks =:= []) of
        true -> [lists:reverse(Acc) | St];
        false ->
            Fk = al_car(Fks),
            Ar = xan_st_alloc_fresh(St, al_vec([var, "__adt_f", Fk])),
            xan_vc_alloc_adt_fields(al_cdr(Pats), al_cdr(Fks), al_cdr(Ar), [al_car(Ar) | Acc])
    end.

%% Constrain sizeof(ctor) = 1 + sum(sizeof(adt_field_i)) to enable structural termination proofs.
xan_vc_add_adt_sizeof_eq(SvSz, Fids, Fks, St) ->
    R = xan_vc_sum_adt_sizes(Fids, Fks, St, xan_lin_const(1)),
    xan_st_add_eq_int(al_cdr(R), xan_lin_sub(xan_lin_var(SvSz), al_car(R))).

%% Sum the structural sizeof terms of all ADT-typed fields of a constructor.
xan_vc_sum_adt_sizes(Fids, Fks, St, LinAcc) ->
    case (Fids =:= nil orelse Fids =:= []) of
        true -> [LinAcc | St];
        false ->
            K = al_car(Fks),
            case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= data)) of
                true ->
                    Sr = xan_st_sizeof(St, al_car(Fids)),
                    xan_vc_sum_adt_sizes(al_cdr(Fids), al_cdr(Fks), al_cdr(Sr), xan_lin_add(LinAcc, xan_lin_var(al_car(Sr))));
                false -> xan_vc_sum_adt_sizes(al_cdr(Fids), al_cdr(Fks), St, LinAcc)
            end
    end.

%% Match constructor sub-patterns left-to-right against unpacked field IDs, collecting matched and fallthrough states.
xan_vc_match_subpats(Pats, Fids, Fks, Ests, Fsts, Genv) ->
    case ((Pats =:= nil orelse Pats =:= []) orelse (Ests =:= nil orelse Ests =:= [])) of
        true -> [true | al_vec([Ests, Fsts])];
        false -> xan_let_ok((r(xan_vc_match_subpat_one(al_car(Pats), al_car(Fids), al_car(Fks), Ests, Genv, nil, Fsts)))(), xan_vc_match_subpats(al_cdr(Pats), al_cdr(Fids), al_cdr(Fks), al_at(r, 0), al_at(r, 1), Genv))
    end.

%% Match one constructor field pattern, expanding nested ADT fields into disjoint variants when refutable.
%% The field value is bound as unvalidated (utd): `match` never checks payload types.
xan_vc_match_subpat_one(Pat, Fid, Fk, Ests, Genv, Macc, Facc) ->
    case (Ests =:= nil orelse Ests =:= []) of
        true -> [true | al_vec([lists:reverse(Macc), Facc])];
        false ->
            Es = al_car(Ests),
            Env1 = al_car(Es),
            St1 = al_cdr(Es),
            NeedExp = ((is_list(Fk) andalso Fk =/= []) andalso (al_car(Fk) =:= data) andalso (not al_truthy(xan_pat_irrefutable_p(Pat, xan_ge_vmap(Genv))))),
            xan_let_ok((er(case al_truthy(NeedExp) of
    true -> xan_vc_expand_adt_sts(Fid, Fk, [St1], Genv, nil);
    false -> [true | [St1]]
end))(sr(xan_vc_match_arm_sts(Pat, Fid, xan_utd_kind(Fk), Env1, er, Genv, nil, nil, nil))), xan_vc_match_subpat_one(Pat, Fid, Fk, al_cdr(Ests), Genv, xan_rev_append(al_at(sr, 0), Macc), xan_rev_append(al_at(sr, 1), Facc)))
    end.

%% Evaluate (or ...) pattern alternatives sequentially, threading unmatched states to subsequent alternatives.
xan_vc_match_or_alts(Alts, Sv, Sk, Env, RemSts, Genv, Macc) ->
    case ((Alts =:= nil orelse Alts =:= []) orelse (RemSts =:= nil orelse RemSts =:= [])) of
        true -> [true | al_vec([lists:reverse(Macc), RemSts])];
        false -> xan_let_ok((r(xan_vc_match_or_step(al_car(Alts), Sv, Sk, Env, RemSts, Genv, nil, nil)))(), xan_vc_match_or_alts(al_cdr(Alts), Sv, Sk, Env, al_at(r, 1), Genv, xan_rev_append(al_at(r, 0), Macc)))
    end.

%% Match one (or ...) alternative pattern across all remaining unmatched states.
xan_vc_match_or_step(Pat, Sv, Sk, Env, Sts, Genv, Macc, Facc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | al_vec([lists:reverse(Macc), lists:reverse(Facc)])];
        false -> xan_let_ok((r(xan_vc_match_pat(Pat, Sv, Sk, Env, al_car(Sts), Genv, true, nil)))(), xan_vc_match_or_step(Pat, Sv, Sk, Env, al_cdr(Sts), Genv, xan_rev_append(al_at(r, 0), Macc), xan_rev_append(al_at(r, 1), Facc)))
    end.

%% Expand a data-typed value sv into disjoint variant states so nested ADT matches close cleanly!
xan_vc_expand_adt_variants(Vlist, Sv, Sk, TpBind, St, Genv, Acc) ->
    case (Vlist =:= nil orelse Vlist =:= []) of
        true -> xan_vc_prune_states(lists:reverse(Acc), nil);
        false ->
            V = al_car(Vlist),
            Vn = al_car(V),
            Fspecs = al_cdr(V),
            Fkr = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind, nil),
            case al_null(al_car(Fkr)) of
                true -> xan_err_cat("Could not resolve ADT variant field types for ", al_str(Vn));
                false ->
                    Fks = al_cdr(Fkr),
                    Ar = xan_vc_alloc_adt_fields(Fspecs, Fks, St, nil),
                    Fids = al_car(Ar),
                    S1 = al_cdr(Ar),
                    Cr = xan_st_app(S1, ("ctor:" ++ al_str(Vn)), [ctor | Vn], Fids, Sk),
                    Cid = al_car(Cr),
                    S2 = al_cdr(Cr),
                    SrSv = xan_st_sizeof(S2, Sv),
                    S3 = xan_vc_add_adt_sizeof_eq(al_car(SrSv), Fids, Fks, al_cdr(SrSv)),
                    S4 = xan_st_add_teq(S3, Sv, Cid),
                    xan_vc_expand_adt_variants(al_cdr(Vlist), Sv, Sk, TpBind, St, Genv, [S4 | Acc])
            end
    end.

%% Expand every unexpanded ADT scrutinee state into disjoint variant cases before matching.
xan_vc_expand_adt_sts(Sv, Sk, Sts, Genv, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            St = al_car(Sts),
            case ((is_list(Sk) andalso Sk =/= []) andalso (al_car(Sk) =:= data) andalso maps:is_key(al_car(al_cdr(Sk)), xan_ge_dmap(Genv)) andalso al_null(xan_vc_find_bound_ctor(Sv, St))) of
                true ->
                    Drec = maps:get(al_car(al_cdr(Sk)), xan_ge_dmap(Genv), nil),
                    TpBind = xan_bind_tparams(al_at(Drec, 0), al_cdr(al_cdr(Sk)), #{}),
                    xan_let_ok((er(xan_vc_expand_adt_variants(al_at(Drec, 1), Sv, Sk, TpBind, St, Genv, nil)))(), xan_vc_expand_adt_sts(Sv, Sk, al_cdr(Sts), Genv, xan_rev_append(er, Acc)));
                false -> xan_vc_expand_adt_sts(Sv, Sk, al_cdr(Sts), Genv, [St | Acc])
            end
    end.

%% Check if pattern `p` is a refutable ADT/struct constructor pattern (directly or inside `(or ...)`).
xan_pat_is_ctor_refut_p(P, Vmap, Smap) ->
    case (is_atom(P) andalso (not (P =:= nil orelse P =:= [])) andalso maps:is_key(P, Vmap) andalso al_null(al_at(maps:get(P, Vmap, nil), 2))) of
        true -> true;
        false -> case ((is_list(P) andalso P =/= []) andalso (al_car(P) =:= 'or')) of
            true -> xan_pats_any_ctor_refut_p(al_cdr(P), Vmap, Smap);
            false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso (maps:is_key(al_car(P), Vmap) orelse maps:is_key(al_car(P), Smap))) of
                true -> true;
                false -> nil
            end
        end
    end.

%% True iff any pattern in `ps` is a refutable ADT/struct constructor pattern.
xan_pats_any_ctor_refut_p(Ps, Vmap, Smap) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case al_truthy(xan_pat_is_ctor_refut_p(al_car(Ps), Vmap, Smap)) of
            true -> true;
            false -> xan_pats_any_ctor_refut_p(al_cdr(Ps), Vmap, Smap)
        end
    end.

%% Record `"C:idx"` keys in `marks` for every constructor field position holding a nested ADT/struct constructor pattern.
xan_pat_mark_nested_ctors(Pat, Vmap, Smap, Marks) ->
    case ((is_list(Pat) andalso Pat =/= []) andalso (al_car(Pat) =:= 'or')) of
        true -> xan_pat_mark_nested_or(al_cdr(Pat), Vmap, Smap, Marks);
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat)) andalso (maps:is_key(al_car(Pat), Vmap) orelse maps:is_key(al_car(Pat), Smap))) of
            true -> xan_pat_mark_nested_args(al_str(al_car(Pat)), al_cdr(Pat), 0, Vmap, Smap, Marks);
            false -> Marks
        end
    end.

%% Fold `xan-pat-mark-nested-ctors` over `(or ...)` pattern alternatives.
xan_pat_mark_nested_or(Ps, Vmap, Smap, Marks) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Marks;
        false -> xan_pat_mark_nested_or(al_cdr(Ps), Vmap, Smap, xan_pat_mark_nested_ctors(al_car(Ps), Vmap, Smap, Marks))
    end.

%% Walk constructor sub-patterns `args` at position `idx`, marking `"cname:idx"` when a sub-pattern refutes an ADT/struct.
xan_pat_mark_nested_args(Cname, Args, Idx, Vmap, Smap, Marks) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> Marks;
        false ->
            A = al_car(Args),
            _Th1 = case al_truthy(xan_pat_is_ctor_refut_p(A, Vmap, Smap)) of
                true -> al_put(Marks, (Cname ++ (":" ++ al_str(Idx))), true);
                false -> Marks
            end,
            _Th2 = xan_pat_mark_nested_ctors(A, Vmap, Smap, _Th1),
            xan_pat_mark_nested_args(Cname, al_cdr(Args), al_wrap((Idx + 1)), Vmap, Smap, _Th2)
    end.

%% Return t iff `pat` places a catch-all-like sub-pattern at any marked `"C:idx"` nested ADT/struct field position.
xan_pat_hits_marked_wild_p(Pat, Vmap, Smap, Marks) ->
    case ((is_list(Pat) andalso Pat =/= []) andalso (al_car(Pat) =:= 'or')) of
        true -> xan_pats_any_marked_wild_p(al_cdr(Pat), Vmap, Smap, Marks);
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat)) andalso (maps:is_key(al_car(Pat), Vmap) orelse maps:is_key(al_car(Pat), Smap))) of
            true -> xan_pat_args_marked_wild_p(al_str(al_car(Pat)), al_cdr(Pat), 0, Vmap, Smap, Marks);
            false -> nil
        end
    end.

%% True iff any alternative in `(or ...)` places a catch-all at a marked nested ADT/struct field position.
xan_pats_any_marked_wild_p(Ps, Vmap, Smap, Marks) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case al_truthy(xan_pat_hits_marked_wild_p(al_car(Ps), Vmap, Smap, Marks)) of
            true -> true;
            false -> xan_pats_any_marked_wild_p(al_cdr(Ps), Vmap, Smap, Marks)
        end
    end.

%% Walk constructor sub-patterns `args`, returning t if position `idx` is marked and `wild-like` (or recursively inside).
xan_pat_args_marked_wild_p(Cname, Args, Idx, Vmap, Smap, Marks) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false ->
            A = al_car(Args),
            K = (Cname ++ (":" ++ al_str(Idx))),
            case (maps:is_key(K, Marks) andalso al_truthy(xan_pat_wild_like_p(A, Vmap))) of
                true -> true;
                false -> case al_truthy(xan_pat_hits_marked_wild_p(A, Vmap, Smap, Marks)) of
                    true -> true;
                    false -> xan_pat_args_marked_wild_p(Cname, al_cdr(Args), al_wrap((Idx + 1)), Vmap, Smap, Marks)
                end
            end
    end.

%% Pre-scan ALL clauses of a match before state-reduction short-circuiting so V-05 rejects:
%% (1) any catch-all arm on an unvalidated ADT/struct scrutinee (even trailing after exhaustive constructors), and
%% (2) any catch-all arm (outer or nested sub-pattern) following a refutable nested ADT/struct constructor pattern.
xan_vc_prescan_match_utd(Cls, Sk, UtdAdtP, Vmap, Smap, Marks) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false ->
            Sr = xan_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sr, 0)) of
                true -> [nil | "Malformed match clause"];
                false ->
                    Pat = al_at(Sr, 1),
                    WildP = xan_pat_wild_like_p(Pat, Vmap),
                    case (al_truthy(UtdAdtP) andalso al_truthy(WildP)) of
                        true -> [nil | ("Catch-all match arm on an unvalidated ADT/struct value (payload, element or generic field) is unmodeled; match every constructor explicitly: " ++ al_str(Sk))];
                        false -> case ((al_len(Marks) > 0) andalso al_truthy(WildP)) of
                            true -> [nil | "Catch-all match arm after a nested ADT/struct payload pattern is unmodeled (forged payload fallthrough); match every constructor explicitly"];
                            false -> case ((al_len(Marks) > 0) andalso al_truthy(xan_pat_hits_marked_wild_p(Pat, Vmap, Smap, Marks))) of
                                true -> [nil | "Nested catch-all sub-pattern on an unvalidated ADT/struct payload is unmodeled; match every constructor explicitly"];
                                false -> Marks2 = xan_pat_mark_nested_ctors(Pat, Vmap, Smap, Marks),
                                xan_vc_prescan_match_utd(al_cdr(Cls), Sk, UtdAdtP, Vmap, Smap, Marks2)
                            end
                        end
                    end
            end
    end.

%% Match arm dispatcher across all clauses (pre-scans all arms for V-05 soundness, then expands ADT scrutinee!)
xan_vc_eval_match_clauses(Cls, Sv, Sk, Env, Sts, CovAdts, Genv, ExpK, AccBrs) ->
    Bk = xan_strip_utd(Sk),
    UtdAdtP = case al_truthy(xan_utd_p(Sk)) of true -> ((is_list(Bk) andalso Bk =/= []) andalso ((al_car(Bk) =:= data) orelse (al_car(Bk) =:= struct))); false -> nil end,
    xan_let_ok((a__chk(xan_vc_prescan_match_utd(Cls, Bk, UtdAdtP, xan_ge_vmap(Genv), xan_ge_smap(Genv), #{})))(), xan_let_ok((er(case ((is_list(Bk) andalso Bk =/= []) andalso (al_car(Bk) =:= data)) of
    true -> xan_vc_expand_adt_sts(Sv, Bk, Sts, Genv, nil);
    false -> [true | Sts]
end))(), xan_vc_eval_match_clauses_loop(Cls, Sv, Sk, Env, er, CovAdts, Genv, ExpK, AccBrs))).

%% Retype a matched-ADT branch returning a known constructor `vn` from `(data D s1..sn)` to `exp-k = (data D t1..tn)`
%% when `vn`'s instantiated field kinds are identical under both parameter lists (e.g. `(Err e)` / `(None)` short-circuit).
xan_vc_retype_ctor_brs(Brs, ExpK, Genv, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Brs),
            Rid = al_at(B, 0),
            Rk = al_at(B, 1),
            St = al_at(B, 2),
            Bk = xan_strip_utd(Rk),
            Ek = xan_strip_utd(ExpK),
            B2 = case ((is_list(Bk) andalso Bk =/= []) andalso (al_car(Bk) =:= data) andalso (is_list(Ek) andalso Ek =/= []) andalso (al_car(Ek) =:= data) andalso (al_car(al_cdr(Bk)) =:= al_car(al_cdr(Ek))) andalso (not (Bk =:= Ek))) of
                true ->
                    Ci = xan_vc_find_bound_ctor(Rid, St),
                    case (Ci =:= nil orelse Ci =:= []) of
                        true -> B;
                        false ->
                            Vn = al_car(Ci),
                            Drec = maps:get(al_car(al_cdr(Bk)), xan_ge_dmap(Genv), nil),
                            Vrec = case (Drec =:= nil orelse Drec =:= []) of
                                true -> nil;
                                false -> assoc(Vn, al_at(Drec, 1))
                            end,
                            case (Vrec =:= nil orelse Vrec =:= []) of
                                true -> B;
                                false ->
                                    Fspecs = al_cdr(Vrec),
                                    TpB = xan_bind_tparams(al_at(Drec, 0), al_cdr(al_cdr(Bk)), #{}),
                                    TpE = xan_bind_tparams(al_at(Drec, 0), al_cdr(al_cdr(Ek)), #{}),
                                    Fkb = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpB, nil),
                                    Fke = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpE, nil),
                                    case (al_truthy(al_car(Fkb)) andalso al_truthy(al_car(Fke)) andalso (al_cdr(Fkb) =:= al_cdr(Fke))) of
                                        true ->
                                            al_vec([Rid, case al_truthy(xan_utd_p(Rk)) of
    true -> xan_utd_kind(Ek);
    false -> Ek
end, St]);
                                        false -> B
                                    end
                            end
                    end;
                false -> B
            end,
            xan_vc_retype_ctor_brs(al_cdr(Brs), ExpK, Genv, [B2 | Acc])
    end.

%% Walk match clauses, evaluating :when guards and bodies on matched states and failing on reachable fallthrough.
xan_vc_eval_match_clauses_loop(Cls, Sv, Sk, Env, Sts, CovAdts, Genv, ExpK, AccBrs) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(AccBrs)];
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> [nil | "Match error: reachable non-exhaustive fallthrough in verified function"];
            false -> Sr = xan_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sr, 0)) of
                true -> [nil | "Malformed match clause"];
                false ->
                    Pat = al_at(Sr, 1),
                    Hasg = al_at(Sr, 2),
                    Guard = al_at(Sr, 3),
                    Body = al_at(Sr, 4),
                    xan_let_ok((mr(xan_vc_match_arm_sts(Pat, Sv, Sk, Env, Sts, Genv, true, nil, nil)))(), begin
    MEsts = al_at(mr, 0),
    FSts = al_at(mr, 1),
    xan_let_ok((gr(case al_truthy(Hasg) of
    true -> xan_vc_eval_guard_ests(Guard, MEsts, Genv, nil, nil);
    false -> [true | [MEsts]]
end))(), begin
    RunEsts = al_car(gr),
    GfailSts = al_cdr(gr),
    xan_let_ok((br0(xan_vc_eval_over_ests(Body, RunEsts, Genv, ExpK, nil)))(), begin
    Br = case (ExpK =:= nil orelse ExpK =:= []) of
        true -> br0;
        false -> xan_vc_retype_ctor_brs(br0, ExpK, Genv, nil)
    end,
    NextSts = xan_append_fast(FSts, GfailSts),
    Cv = case al_truthy(Hasg) of
        true -> nil;
        false -> xan_pat_top_ctor_covered(Pat, xan_ge_vmap(Genv))
    end,
    Ncov = case (Cv =:= nil orelse Cv =:= []) of
        true -> CovAdts;
        false -> al_put(CovAdts, Cv, true)
    end,
    xan_vc_eval_match_clauses_loop(al_cdr(Cls), Sv, Sk, Env, NextSts, Ncov, Genv, ExpK, xan_rev_append(Br, AccBrs))
end)
end)
end)
            end
        end
    end.

%% Match a single clause's top-level pattern against every currently surviving fallthrough state.
xan_vc_match_arm_sts(Pat, Sv, Sk, Env, Sts, Genv, IsTop, Macc, Facc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | al_vec([lists:reverse(Macc), lists:reverse(Facc)])];
        false -> xan_let_ok((r(xan_vc_match_pat(Pat, Sv, Sk, Env, al_car(Sts), Genv, nil, IsTop)))(), xan_vc_match_arm_sts(Pat, Sv, Sk, Env, al_cdr(Sts), Genv, IsTop, xan_rev_append(al_at(r, 0), Macc), xan_rev_append(al_at(r, 1), Facc)))
    end.

%% Split pattern-matched (env . state) pairs across a :when guard into guard-true and guard-false paths.
xan_vc_eval_guard_ests(Guard, Ests, Genv, Tacc, Facc) ->
    case (Ests =:= nil orelse Ests =:= []) of
        true -> [true | [lists:reverse(Tacc) | lists:reverse(Facc)]];
        false ->
            Es = al_car(Ests),
            Env1 = al_car(Es),
            St1 = al_cdr(Es),
            xan_let_ok((r(xan_vc_eval_cond(Guard, Env1, St1, Genv)))(), xan_vc_eval_guard_ests(Guard, al_cdr(Ests), Genv, xan_rev_append(xan_vc_tag_env(Env1, al_car(r), nil), Tacc), xan_rev_append(al_cdr(r), Facc)))
    end.

%% Termination & Decreases Measure Verification on Self-Recursive Calls
xan_vc_eval_measure_expr(Mexpr, Env, St, Genv) ->
    xan_let_ok((er(xan_vc_eval(Mexpr, Env, St, Genv, nil)))(), case (not (xan_proper_list_len(er) =:= 1)) of
    true -> [nil | "decreases measure must be deterministic (single branch)"];
    false ->
        B = al_car(er),
        Id = al_at(B, 0),
        K = al_at(B, 1),
        S1 = al_at(B, 2),
        case (K =:= int) of
            true -> [true | [Id | S1]];
            false -> case ((K =:= i64vec) orelse (K =:= i32vec) orelse (K =:= u8vec) orelse (K =:= f32vec) orelse al_truthy(xan_list_kind_p(K))) of
                true -> Lr = xan_st_vlen(S1, Id),
                [true | [al_car(Lr) | al_cdr(Lr)]];
                false -> case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= data)) of
                    true -> Sr = xan_st_sizeof(S1, Id),
                    [true | [al_car(Sr) | al_cdr(Sr)]];
                    false -> [nil | ("Unsupported decreases measure type: " ++ al_str(K))]
                end
            end
        end
end).

%% Evaluate all expressions in a (decreases ...) tuple into non-negative integer measure term IDs.
xan_vc_eval_measures(Decs, Env, St, Genv, Acc) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> [true | [lists:reverse(Acc) | St]];
        false -> xan_let_ok((r(xan_vc_eval_measure_expr(al_car(Decs), Env, St, Genv)))(), xan_vc_eval_measures(al_cdr(Decs), Env, al_cdr(r), Genv, [al_car(r) | Acc]))
    end.

%% Build lexicographic strict decrease negated states:
%% Must prove: all cur_j >= 0, all arg_j >= 0, AND (arg_0 < cur_0 \/ (arg_0 = cur_0 /\ arg_1 < cur_1) \/ ...)
xan_vc_prove_all_nonneg(Ids, St, Desc) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> [true | St];
        false -> xan_let_ok((r(xan_vc_prove_le(St, xan_lin_var_c(al_car(Ids), -1), (Desc ++ " >= 0"))))(), xan_vc_prove_all_nonneg(al_cdr(Ids), r, Desc))
    end.

%% V-06: the compiled `decreases` check traps unless every int measure is >= 0 on entry, so prove that under the
%% requires for recursive and non-recursive functions alike (list/vector lengths and ADT sizes are never negative).
xan_vc_prove_entry_measures(Decs, Env, St, Genv, Nm) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> [true | St];
        false ->
            xan_let_ok((er(xan_vc_eval(al_car(Decs), Env, St, Genv, nil)))(), case (not (xan_proper_list_len(er) =:= 1)) of
    true -> [nil | "decreases measure must be deterministic (single branch)"];
    false ->
        B = al_car(er),
        Id = al_at(B, 0),
        K = al_at(B, 1),
        S1 = al_at(B, 2),
        case (K =:= int) of
            true -> xan_let_ok((s2(xan_vc_prove_le(S1, xan_lin_var_c(Id, -1), ("decreases measure >= 0 on entry to " ++ al_str(Nm)))))(), xan_vc_prove_entry_measures(al_cdr(Decs), Env, s2, Genv, Nm));
            false -> xan_vc_prove_entry_measures(al_cdr(Decs), Env, S1, Genv, Nm)
        end
end)
    end.

%% Preserve updated VC and certificate counters from a sub-proof without leaking temporary path hypotheses.
xan_st_with_counts(St, NVc, NCert) ->
    al_vec([al_at(St, 0), al_at(St, 1), al_at(St, 2), al_at(St, 3), al_at(St, 4), al_at(St, 5), NVc, NCert]).

%% Lex decrease check: cur-ids and arg-ids (non-empty same length).
%% To prove (a0 < c0 \/ (a0 = c0 /\ rest)):
%% Refute (a0 > c0) AND refute (a0 = c0 /\ ~rest), NEVER leaking temporary a0 = c0 into returned state!
xan_vc_prove_lex_dec(CurIds, ArgIds, St) ->
    case (CurIds =:= nil orelse CurIds =:= []) of
        true -> [nil | "Verification failed: decreases measure did not strictly decrease"];
        false ->
            C0 = al_car(CurIds),
            A0 = al_car(ArgIds),
            xan_let_ok((st1(xan_vc_prove_le(St, xan_lin_sub(xan_lin_var(A0), xan_lin_var(C0)), "decreases measure <= previous")))(), begin
    StEq = xan_st_add_eq_int(st1, xan_lin_sub(xan_lin_var(A0), xan_lin_var(C0))),
    case al_null(al_cdr(CurIds)) of
        true ->
            Dr = xan_st_check_dead(StEq),
            case (al_car(Dr) =:= dead) of
                true -> [true | xan_st_bump_vc(st1, 1, 1)];
                false -> case (al_car(Dr) =:= 'kernel-err') of
                    true -> [nil | al_cdr(Dr)];
                    false -> [nil | "Verification failed: decreases measure not strictly smaller"]
                end
            end;
        false -> xan_let_ok((r2(xan_vc_prove_lex_dec(al_cdr(CurIds), al_cdr(ArgIds), StEq)))(), [true | xan_st_with_counts(st1, al_at(r2, 6), al_at(r2, 7))])
    end
end)
    end.

%% Collect entry and recursive-call sizeof term IDs for all ADT parameters in fixed parameter order.
xan_vc_collect_adt_sizes(AdtPs, ArgIds, St, CAcc, AAcc) ->
    case (AdtPs =:= nil orelse AdtPs =:= []) of
        true -> al_vec([lists:reverse(CAcc), lists:reverse(AAcc), St]);
        false ->
            P = al_car(AdtPs),
            Pidx = al_car(P),
            Pvid = al_cdr(P),
            Avid = al_nth(Pidx, ArgIds),
            Sr1 = xan_st_sizeof(St, Pvid),
            Sr2 = xan_st_sizeof(al_cdr(Sr1), Avid),
            xan_vc_collect_adt_sizes(al_cdr(AdtPs), ArgIds, al_cdr(Sr2), [al_car(Sr1) | CAcc], [al_car(Sr2) | AAcc])
    end.

%% Structural ADT termination: FIXED global lexicographic order over (sizeof(adt_0), ..., sizeof(adt_{k-1})).
%% Every sizeof(t) >= 1 >= 0, so lex order over Nat^k is strictly well-founded across all call sites!
xan_vc_prove_adt_dec(AdtPs, ArgIds, St) ->
    case (AdtPs =:= nil orelse AdtPs =:= []) of
        true -> [nil | "Verification failed: recursive call requires (decreases ...) or ADT structural param"];
        false ->
            Sv = xan_vc_collect_adt_sizes(AdtPs, ArgIds, St, nil, nil),
            Cids = al_at(Sv, 0),
            Aids = al_at(Sv, 1),
            St1 = al_at(Sv, 2),
            xan_vc_prove_lex_dec(Cids, Aids, St1)
    end.

%% Bind callee params to argument ids/kinds: a guarded non-bool param (gs flag) binds an unvalidated argument with
%% the formal kind (its entry guard re-validated it); bare type-parameter and bool params keep the actual kind.
xan_vc_bind_call_env(Pnames, Aids, Aks, Pks, Gs, Env) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Env;
        false ->
            Ak = al_car(Aks),
            Pk = al_car(Pks),
            Bk = case (al_truthy(xan_utd_p(Ak)) andalso al_truthy(al_car(Gs)) andalso (not (Pk =:= nil orelse Pk =:= [])) andalso (not (Pk =:= bool))) of
                true -> Pk;
                false -> Ak
            end,
            xan_vc_bind_call_env(al_cdr(Pnames), al_cdr(Aids), al_cdr(Aks), al_cdr(Pks), al_cdr(Gs), al_put(Env, al_car(Pnames), [al_car(Aids) | Bk]))
    end.

%% Per-parameter runtime-guard flags of a signature: a parameter whose declared type is a bare type parameter of the
%% function is never checked at entry.
xan_sig_param_guards(Sig) ->
    Tps = al_at(Sig, 8),
    Ptys = al_at(Sig, 9),
    case (Tps =:= nil orelse Tps =:= []) of
        true -> xan_repeat_kind(xan_proper_list_len(al_at(Sig, 0)), true, nil);
        false -> xan_list_map(fun(Pt) -> (not (is_atom(Pt) andalso (not al_null(member(Pt, Tps))))) end, Ptys)
    end.

%% Does a signature declare a bare type-parameter return type (no runtime return guard; may return a payload)?
xan_sig_ret_bare_tparam_p(Sig) ->
    Tps = al_at(Sig, 8),
    Rt = al_at(Sig, 10),
    ((not (Tps =:= nil orelse Tps =:= [])) andalso is_atom(Rt) andalso (not al_null(member(Rt, Tps)))).

%% Apply an inlined callee's runtime return guard to its result branches: an unvalidated result of the guarded
%% declared kind is validated by the guard (an int result then lies in the fix61 range); unguarded results stay utd.
xan_vc_guard_ret_brs(Brs, RetK, Guarded, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Brs),
            K = al_at(B, 1),
            case (al_truthy(Guarded) andalso al_truthy(xan_utd_p(K)) andalso (not (RetK =:= bool)) andalso al_truthy(xan_kind_compat_p(al_cdr(K), RetK))) of
                true ->
                    xan_vc_guard_ret_brs(al_cdr(Brs), RetK, Guarded, [al_vec([al_at(B, 0), RetK, case (RetK =:= int) of
    true -> xan_st_assume_range(al_at(B, 2), al_at(B, 0), xan_fx_min(), xan_fx_max());
    false -> al_at(B, 2)
end]) | Acc]);
                false -> xan_vc_guard_ret_brs(al_cdr(Brs), RetK, Guarded, [B | Acc])
            end
    end.

%% Verify call argument count and kind compatibility against a function or constructor signature; the callee's
%% or constructor's runtime guard re-validates an unvalidated (utd) argument's top-level shape.
xan_vc_check_arg_kinds(Aks, Pkinds, FnNm) ->
    case ((Aks =:= nil orelse Aks =:= []) andalso (Pkinds =:= nil orelse Pkinds =:= [])) of
        true -> [true];
        false -> case ((Aks =:= nil orelse Aks =:= []) orelse (Pkinds =:= nil orelse Pkinds =:= [])) of
            true -> xan_err_cat("Arity mismatch in call to ", al_str(FnNm));
            false -> case (not al_truthy(xan_kind_guard_compat_p(al_car(Aks), al_car(Pkinds), true))) of
                true -> [nil | ("Type mismatch in call to " ++ al_str(FnNm) ++ ": expected " ++ al_str(al_car(Pkinds)) ++ ", got " ++ al_str(al_car(Aks)))];
                false -> xan_vc_check_arg_kinds(al_cdr(Aks), al_cdr(Pkinds), FnNm)
            end
        end
    end.

%% Constant vector literals #(...) / (__xa_vec_lit ...) have kind 'vec and exact length n.
%% Elements can be heterogeneous quoted datums, so do NOT assert element types.
xan_vc_eval_vec_lit(St, N) ->
    Ar = xan_st_alloc_fresh(St, al_vec([var, "__vec_lit", vec])),
    Vid = al_car(Ar),
    Lr = xan_st_vlen(al_cdr(Ar), Vid),
    S2 = xan_st_add_eq_int(al_cdr(Lr), xan_lin_add(xan_lin_var(al_car(Lr)), xan_lin_const((0 - N)))),
    [true | [al_vec([Vid, vec, S2])]].

%% Partition symbolic `or` operand branches into truthy short-circuit results and falsy continuation states.
xan_vc_eval_or_split_brs(Brs, TbrAcc, FstAcc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | [lists:reverse(TbrAcc) | lists:reverse(FstAcc)]];
        false ->
            B = al_car(Brs),
            Vid = al_at(B, 0),
            K = al_at(B, 1),
            S1 = al_at(B, 2),
            case (not al_truthy(xan_boolish_kind_p(K))) of
                true -> xan_err_cat("Expected bool operand in value-position 'or', got ", al_str(K));
                false ->
                    xan_let_ok((t_pr(xan_vc_prune_states([xan_st_add_tne(S1, Vid, xan_st_false_id())], nil)))(f_pr(xan_vc_prune_states([xan_st_add_teq(S1, Vid, xan_st_false_id())], nil))), begin
    Tbrs = xan_vc_sts_to_brs('t-pr', Vid, K, nil),
    xan_vc_eval_or_split_brs(al_cdr(Brs), xan_rev_append(Tbrs, TbrAcc), xan_rev_append('f-pr', FstAcc))
end)
            end
    end.

%% Evaluate remaining value-position `or` operands across every falsy path state.
xan_vc_eval_or_on_sts(Args, Env, Sts, Genv, ExpK, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> xan_let_ok((r(xan_vc_eval_or(Args, Env, al_car(Sts), Genv, ExpK)))(), xan_vc_eval_or_on_sts(Args, Env, al_cdr(Sts), Genv, ExpK, xan_rev_append(r, Acc)))
    end.

%% Symbolically evaluate short-circuiting value-position `(or ...)` without duplicating operand effects or capturing temps.
xan_vc_eval_or(Args, Env, St, Genv, ExpK) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | [al_vec([xan_st_false_id(), bool, St])]];
        false -> case al_null(al_cdr(Args)) of
            true -> xan_vc_eval(al_car(Args), Env, St, Genv, ExpK);
            false -> xan_let_ok((er(xan_vc_eval(al_car(Args), Env, St, Genv, nil)))(sp(xan_vc_eval_or_split_brs(er, nil, nil)), fbrs(xan_vc_eval_or_on_sts(al_cdr(Args), Env, al_cdr(sp), Genv, ExpK, nil))), [true | xan_append_fast(al_car(sp), fbrs)])
        end
    end.

%% Evaluate remaining value-position `and` operands across every truthy path state.
xan_vc_eval_and_on_sts(Args, Env, Sts, Genv, ExpK, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> xan_let_ok((r(xan_vc_eval_and(Args, Env, al_car(Sts), Genv, ExpK)))(), xan_vc_eval_and_on_sts(Args, Env, al_cdr(Sts), Genv, ExpK, xan_rev_append(r, Acc)))
    end.

%% Symbolically evaluate short-circuiting value-position `(and ...)` returning the final operand or false on short-circuit.
xan_vc_eval_and(Args, Env, St, Genv, ExpK) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | [al_vec([xan_st_true_id(), bool, St])]];
        false -> case al_null(al_cdr(Args)) of
            true -> xan_vc_eval(al_car(Args), Env, St, Genv, ExpK);
            false -> xan_let_ok((cr(xan_vc_eval_cond(al_car(Args), Env, St, Genv)))(tbrs(xan_vc_eval_and_on_sts(al_cdr(Args), Env, al_car(cr), Genv, ExpK, nil)), fbrs(xan_vc_eval_on_sts(nil, Env, al_cdr(cr), Genv, ExpK, nil))), [true | xan_append_fast(tbrs, fbrs)])
        end
    end.

%% Main Symbolic Expression Evaluator -> (cons t (list (vec val-id kind st))) | (cons nil err)
xan_vc_eval(Expr, Env, St, Genv, ExpK) ->
    case is_number(Expr) of
        true -> Cr = xan_st_int_const(St, Expr),
        [true | [al_vec([al_car(Cr), int, al_cdr(Cr)])]];
        false -> case (Expr =:= true) of
            true -> [true | [al_vec([xan_st_true_id(), bool, St])]];
            false -> case (Expr =:= nil orelse Expr =:= []) of
                true -> case ((not (ExpK =:= nil orelse ExpK =:= [])) andalso al_truthy(xan_list_kind_p(ExpK))) of
                    true ->
                        Ar = xan_st_lit(St, nil, ExpK),
                        Lr = xan_st_vlen(al_cdr(Ar), al_car(Ar)),
                        S2 = xan_st_add_eq_int(al_cdr(Lr), xan_lin_var(al_car(Lr))),
                        [true | [al_vec([al_car(Ar), ExpK, S2])]];
                    false -> [true | [al_vec([xan_st_false_id(), bool, St])]]
                end;
                false -> case is_list(Expr) of
                    true -> Ar_1 = xan_st_lit(St, Expr, str),
                    Lr_1 = xan_st_vlen(al_cdr(Ar_1), al_car(Ar_1)),
                    S2_1 = xan_st_add_eq_int(al_cdr(Lr_1), xan_lin_add(xan_lin_var(al_car(Lr_1)), xan_lin_const((0 - al_len(Expr))))),
                    [true | [al_vec([al_car(Ar_1), str, S2_1])]];
                    false -> case (is_tuple(Expr) andalso element(1, Expr) =:= al_vec) of
                        true -> xan_vc_eval_vec_lit(St, al_len(Expr));
                        false -> case is_atom(Expr) of
                            true -> case maps:is_key(Expr, Env) of
                                true -> Bk = maps:get(Expr, Env, nil),
                                [true | [al_vec([al_car(Bk), al_cdr(Bk), St])]];
                                false -> case (maps:is_key(Expr, xan_ge_vmap(Genv)) andalso al_null(al_at(maps:get(Expr, xan_ge_vmap(Genv), nil), 2))) of
                                    true -> [nil | ("Nullary ADT constructor '" ++ al_str(Expr) ++ "' must be called as (" ++ al_str(Expr) ++ ") in expression position")];
                                    false -> xan_err_cat("Unbound variable in verified function: ", al_str(Expr))
                                end
                            end;
                            false -> case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xan_proper_list_p(Expr)) andalso is_atom(al_car(Expr))) of
                                true -> Hd = al_car(Expr),
                                Args = al_cdr(Expr),
                                Alen = xan_proper_list_len(Args),
                                case maps:is_key(Hd, Env) of
                                    true -> [nil | ("Hygiene violation: cannot call local variable '" ++ al_str(Hd) ++ "'")];
                                    false -> case (Hd =:= '__xan_float') of
                                        true -> [nil | "Unsupported float literal syntax in Alien"];
                                        false -> case ((Hd =:= quote) andalso (Alen =:= 1)) of
                                            true -> Qv = al_car(Args),
                                            case is_atom(Qv) of
                                                true -> Ar_2 = xan_st_lit(St, Qv, sym),
                                                [true | [al_vec([al_car(Ar_2), sym, al_cdr(Ar_2)])]];
                                                false -> case (Qv =:= nil orelse Qv =:= []) of
                                                    true -> Lk = case ((not (ExpK =:= nil orelse ExpK =:= [])) andalso al_truthy(xan_list_kind_p(ExpK))) of
                                                        true -> ExpK;
                                                        false -> 'empty-list'
                                                    end,
                                                    Ar_3 = xan_st_lit(St, nil, Lk),
                                                    Lr_2 = xan_st_vlen(al_cdr(Ar_3), al_car(Ar_3)),
                                                    S2_2 = xan_st_add_eq_int(al_cdr(Lr_2), xan_lin_var(al_car(Lr_2))),
                                                    [true | [al_vec([al_car(Ar_3), Lk, S2_2])]];
                                                    false -> [nil | "Unsupported quoted literal in verified contract"]
                                                end
                                            end;
                                            false -> case (Hd =:= '__xa_vec_lit') of
                                                true -> xan_vc_eval_vec_lit(St, Alen);
                                                false -> case (Hd =:= 'and') of
                                                    true -> xan_vc_eval_and(Args, Env, St, Genv, ExpK);
                                                    false -> case (Hd =:= 'or') of
                                                        true -> xan_vc_eval_or(Args, Env, St, Genv, ExpK);
                                                        false -> case ((Hd =:= '<') orelse (Hd =:= '<=') orelse (Hd =:= '>') orelse (Hd =:= '>=') orelse (Hd =:= '=') orelse (Hd =:= 'fx<') orelse (Hd =:= 'fx<=') orelse (Hd =:= 'fx>') orelse (Hd =:= 'fx>=') orelse (Hd =:= 'fx=') orelse (Hd =:= equal) orelse (Hd =:= eq) orelse (Hd =:= 'not') orelse (Hd =:= null) orelse (Hd =:= pairp)) of
                                                            true -> xan_let_ok((cr(xan_vc_eval_cond(Expr, Env, St, Genv)))(), begin
    Tbrs = xan_vc_sts_to_brs(al_car(cr), xan_st_true_id(), bool, nil),
    Fbrs = xan_vc_sts_to_brs(al_cdr(cr), xan_st_false_id(), bool, nil),
    [true | xan_append_fast(Tbrs, Fbrs)]
end);
                                                            false -> case ((Hd =:= '+') andalso (Alen >= 2)) of
                                                                true -> case (Alen =:= 2) of
                                                                    true -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_eval_arith_op('+', nil, ar, nil));
                                                                    false -> xan_vc_eval(['+' | [['+', al_nth(0, Args), al_nth(1, Args)] | al_cdr(al_cdr(Args))]], Env, St, Genv, ExpK)
                                                                end;
                                                                false -> case ((Hd =:= '*') andalso (Alen >= 2)) of
                                                                    true -> case (Alen =:= 2) of
                                                                        true -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_eval_arith_op('*', nil, ar, nil));
                                                                        false -> xan_vc_eval(['*' | [['*', al_nth(0, Args), al_nth(1, Args)] | al_cdr(al_cdr(Args))]], Env, St, Genv, ExpK)
                                                                    end;
                                                                    false -> case ((Hd =:= '-') andalso (Alen =:= 1)) of
                                                                        true -> xan_vc_eval(['-', 0, al_car(Args)], Env, St, Genv, ExpK);
                                                                        false -> case ((Hd =:= '-') andalso (Alen =:= 2)) of
                                                                            true -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_eval_arith_op('-', nil, ar, nil));
                                                                            false -> case (((Hd =:= '/') orelse (Hd =:= mod)) andalso (Alen =:= 2)) of
                                                                                true -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_eval_arith_op(Hd, nil, ar, nil));
                                                                                false -> case (((Hd =:= 'fx+') orelse (Hd =:= 'fx-') orelse (Hd =:= 'fx*') orelse (Hd =:= 'fx/') orelse (Hd =:= fxmod) orelse (Hd =:= fxshl)) andalso (Alen =:= 2)) of
                                                                                    true -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_eval_arith_op(Hd, true, ar, nil));
                                                                                    false -> case ((Hd =:= 'if') andalso ((Alen =:= 2) orelse (Alen =:= 3))) of
                                                                                        true -> CondE = al_nth(0, Args),
                                                                                        TE = al_nth(1, Args),
                                                                                        EE = case (Alen =:= 3) of
                                                                                            true -> al_nth(2, Args);
                                                                                            false -> nil
                                                                                        end,
                                                                                        xan_let_ok((cr(xan_vc_eval_cond(CondE, Env, St, Genv)))(tr(xan_vc_eval_on_sts(TE, Env, al_car(cr), Genv, ExpK, nil)), er(xan_vc_eval_on_sts(EE, Env, al_cdr(cr), Genv, ExpK, nil))), [true | xan_append_fast(tr, er)]);
                                                                                        false -> case (Hd =:= 'cond') of
                                                                                            true -> xan_vc_eval_cond_clauses(Args, Env, [St], Genv, ExpK, nil);
                                                                                            false -> case ((Hd =:= 'case') andalso (Alen >= 2)) of
                                                                                                true -> xan_let_ok((ccr(xan_case_validate_clauses(al_cdr(Args), nil)))(sr(xan_vc_eval(al_car(Args), Env, St, Genv, nil))), xan_vc_eval_case_brs(al_cdr(Args), sr, Env, Genv, ExpK, nil));
                                                                                                false -> case ((Hd =:= match) andalso (Alen >= 2)) of
                                                                                                    true -> xan_let_ok((sr(xan_vc_eval(al_car(Args), Env, St, Genv, nil)))(), xan_vc_eval_match_brs(al_cdr(Args), sr, Env, Genv, ExpK, nil));
                                                                                                    false -> case ((Hd =:= 'let') orelse (Hd =:= 'par-let') orelse (Hd =:= 'let*')) of
                                                                                                        true -> case (Alen < 2) of
                                                                                                            true -> xan_err_cat("Malformed ", al_str(Hd));
                                                                                                            false -> xan_let_ok((br(xan_vc_eval_let_binds(al_car(Args), Env, [[Env | St]], (Hd =:= 'let*'), Genv)))(), xan_vc_eval_over_ests(al_cdr(Args), br, Genv, ExpK, nil))
                                                                                                        end;
                                                                                                        false -> case ((Hd =:= progn) orelse (Hd =:= 'with-arena')) of
                                                                                                            true -> xan_vc_eval_progn(Args, Env, St, Genv, ExpK);
                                                                                                            false -> case ((Hd =:= cons) andalso (Alen =:= 2)) of
                                                                                                                true -> TailEk = case ((not (ExpK =:= nil orelse ExpK =:= [])) andalso al_truthy(xan_list_kind_p(ExpK))) of
                                                                                                                    true -> ExpK;
                                                                                                                    false -> 'empty-list'
                                                                                                                end,
                                                                                                                HeadEk = case ((is_list(ExpK) andalso ExpK =/= []) andalso (al_car(ExpK) =:= list)) of
                                                                                                                    true -> al_cdr(ExpK);
                                                                                                                    false -> nil
                                                                                                                end,
                                                                                                                xan_let_ok((ar(xan_vc_eval_args_typed(Args, [HeadEk, TailEk], Env, St, Genv)))(), xan_vc_eval_cons_brs(ar, ExpK, nil));
                                                                                                                false -> case (Hd =:= list) of
                                                                                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                                                                                        true ->
                                                                                                                            xan_vc_eval(nil, Env, St, Genv, case ((not (ExpK =:= nil orelse ExpK =:= [])) andalso al_truthy(xan_list_kind_p(ExpK))) of
    true -> ExpK;
    false -> 'empty-list'
end);
                                                                                                                        false -> xan_vc_eval([cons, al_car(Args), [list | al_cdr(Args)]], Env, St, Genv, ExpK)
                                                                                                                    end;
                                                                                                                    false -> case ((Hd =:= 'i64-vec-len') orelse (Hd =:= 'i32-vec-len') orelse (Hd =:= 'u8-vec-len') orelse (Hd =:= 'f32-vec-len') orelse (Hd =:= 'i64-vec-make') orelse (Hd =:= 'i32-vec-make') orelse (Hd =:= 'u8-vec-make') orelse (Hd =:= 'f32-vec-make') orelse (Hd =:= 'i64-vec-ref') orelse (Hd =:= 'i32-vec-ref') orelse (Hd =:= 'u8-vec-ref') orelse (Hd =:= 'f32-vec-ref') orelse (Hd =:= 'i64-vec-set') orelse (Hd =:= 'i32-vec-set') orelse (Hd =:= 'u8-vec-set') orelse (Hd =:= 'f32-vec-set') orelse (Hd =:= 'i32-vec-add') orelse (Hd =:= 'f32-vec-add') orelse (Hd =:= 'i32-vec-dot') orelse (Hd =:= 'f32-vec-scale') orelse (Hd =:= 'u8-vec-find') orelse (Hd =:= 'i64-vec-sum') orelse (Hd =:= 'i32-vec-sum') orelse (Hd =:= 'u8-vec-sum') orelse (Hd =:= len) orelse (Hd =:= length)) of
                                                                                                                        true -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_eval_vec_op(Hd, ar, nil));
                                                                                                                        false -> case ((Hd =:= 'map-get-or') orelse (Hd =:= 'get-or') orelse (Hd =:= 'vec-get-or') orelse (Hd =:= 'pvec-get-or')) of
                                                                                                                            true -> xan_let_ok((ar(xan_vc_eval_args_typed(Args, [nil, nil, ExpK], Env, St, Genv)))(), xan_vc_eval_safe_stdlib(Hd, ar, nil));
                                                                                                                            false -> case (Hd =:= 'list-head-or') of
                                                                                                                                true -> xan_let_ok((ar(xan_vc_eval_args_typed(Args, ['empty-list', ExpK], Env, St, Genv)))(), xan_vc_eval_safe_stdlib(Hd, ar, nil));
                                                                                                                                false -> case (Hd =:= 'try-parse-lisp') of
                                                                                                                                    true -> xan_let_ok((ar(xan_vc_eval_args(Args, Env, St, Genv)))(), xan_vc_eval_safe_stdlib(Hd, ar, nil));
                                                                                                                                    false -> case maps:is_key(Hd, xan_ge_vmap(Genv)) of
                                                                                                                                        true -> Eks = xan_vc_expected_adt_arg_ks(Hd, Genv, ExpK),
                                                                                                                                        xan_let_ok((ar(xan_vc_eval_args_typed(Args, Eks, Env, St, Genv)))(), xan_vc_eval_adt_ctor(Hd, ar, Genv, ExpK, nil));
                                                                                                                                        false -> case maps:is_key(Hd, xan_ge_sopmap(Genv)) of
                                                                                                                                            true -> Sinfo = maps:get(Hd, xan_ge_sopmap(Genv), nil),
                                                                                                                                            Eks_1 = xan_vc_expected_struct_arg_ks(Sinfo, Genv, ExpK),
                                                                                                                                            xan_let_ok((ar(xan_vc_eval_args_typed(Args, Eks_1, Env, St, Genv)))(), xan_vc_eval_struct_op(Sinfo, ar, Genv, ExpK, nil));
                                                                                                                                            false -> case maps:is_key(Hd, xan_ge_tsigs(Genv)) of
                                                                                                                                                true -> Sig = maps:get(Hd, xan_ge_tsigs(Genv), nil),
                                                                                                                                                Pkinds = case al_null(al_at(Sig, 8)) of
                                                                                                                                                    true -> al_at(Sig, 1);
                                                                                                                                                    false -> nil
                                                                                                                                                end,
                                                                                                                                                xan_let_ok((ar(xan_vc_eval_args_typed(Args, Pkinds, Env, St, Genv)))(), xan_vc_eval_fn_call(Hd, ar, Genv, ExpK, nil));
                                                                                                                                                false -> [nil | ("Unsupported or unmodeled op in verified contract/body: (" ++ al_str(Hd) ++ " ...)")]
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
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
                                false -> [nil | "Unsupported expression in verified function"]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Wrap each path state in a list with a shared symbolic result term ID and kind.
xan_vc_sts_to_brs(Sts, Vid, K, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> lists:reverse(Acc);
        false -> xan_vc_sts_to_brs(al_cdr(Sts), Vid, K, [al_vec([Vid, K, al_car(Sts)]) | Acc])
    end.

%% Symbolically evaluate an expression on every state in a list while enforcing the 128-branch cap.
xan_vc_eval_on_sts(Expr, Env, Sts, Genv, ExpK, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            xan_let_ok((r(xan_vc_eval(Expr, Env, al_car(Sts), Genv, ExpK)))(), begin
    Nacc = xan_rev_append(r, Acc),
    case (xan_proper_list_len(Nacc) > 128) of
        true -> [nil | "Verification failed: branch limit (128) exceeded"];
        false -> xan_vc_eval_on_sts(Expr, Env, al_cdr(Sts), Genv, ExpK, Nacc)
    end
end)
    end.

%% Symbolically evaluate cond clauses sequentially, returning false/nil on any surviving fallthrough states.
xan_vc_eval_cond_clauses(Cls, Env, Sts, Genv, ExpK, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> [true | xan_rev_append(Acc, xan_vc_sts_to_brs(Sts, xan_st_false_id(), bool, nil))];
            false -> Cl = al_car(Cls),
            Test = al_car(Cl),
            Body = al_cdr(Cl),
            xan_let_ok((cr(xan_vc_cond_map_list(Test, Env, Sts, Genv, nil, nil)))(), begin
    Tsts = al_car(cr),
    Fsts = al_cdr(cr),
    xan_let_ok((tr(xan_vc_eval_over_ests(Body, xan_vc_tag_env(Env, Tsts, nil), Genv, ExpK, nil)))(), xan_vc_eval_cond_clauses(al_cdr(Cls), Env, Fsts, Genv, ExpK, xan_rev_append(tr, Acc)))
end)
        end
    end.

%% Validate case clause structure and reject duplicate default (t/else) branches or improper datum lists.
xan_case_validate_clauses(Cls, SeenDef) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xan_proper_list_p(Cl)) andalso (xan_proper_list_len(Cl) >= 2))) of
                true -> [nil | "Malformed case clause"];
                false ->
                    Keys = al_car(Cl),
                    case ((Keys =:= 'else') orelse (Keys =:= true)) of
                        true -> case al_truthy(SeenDef) of
                            true -> [nil | "Duplicate else clause in case"];
                            false -> xan_case_validate_clauses(al_cdr(Cls), true)
                        end;
                        false -> case ((is_list(Keys) andalso Keys =/= []) andalso (not al_truthy(xan_proper_list_p(Keys)))) of
                            true -> [nil | "Malformed case datum list"];
                            false -> xan_case_validate_clauses(al_cdr(Cls), SeenDef)
                        end
                    end
            end
    end.

%% Split a state across a case clause's default marker, single datum, or datum list.
xan_vc_case_match_keys(Keys, Sv, Sk, St) ->
    case ((Keys =:= 'else') orelse (Keys =:= true)) of
        true -> [true | [[St]]];
        false -> case ((is_list(Keys) andalso Keys =/= []) andalso al_truthy(xan_proper_list_p(Keys))) of
            true -> xan_vc_case_match_key_list(Keys, Sv, Sk, [St], nil);
            false -> xan_vc_case_match_key_list([Keys], Sv, Sk, [St], nil)
        end
    end.

%% Match a case clause's list of literal datums sequentially, accumulating matched and unmatched states.
xan_vc_case_match_key_list(Ks, Sv, Sk, RemSts, Macc) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse (RemSts =:= nil orelse RemSts =:= [])) of
        true -> [true | [lists:reverse(Macc) | RemSts]];
        false ->
            K = al_car(Ks),
            xan_let_ok((r(xan_vc_case_one_key(K, Sv, Sk, RemSts, nil, nil)))(), xan_vc_case_match_key_list(al_cdr(Ks), Sv, Sk, al_cdr(r), xan_rev_append(al_car(r), Macc)))
    end.

%% Split states on equality/disequality against one integer, symbol, or string case datum.
xan_vc_case_one_key(K, Sv, Sk, Sts, Macc, Facc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> xan_let_ok((mp(xan_vc_prune_states(lists:reverse(Macc), nil)))(fp(xan_vc_prune_states(lists:reverse(Facc), nil))), [true | [mp | fp]]);
        false ->
            St = al_car(Sts),
            case (is_number(K) andalso (Sk =:= int)) of
                true -> xan_vc_case_one_key(K, Sv, Sk, al_cdr(Sts), [xan_st_add_eq_int(St, xan_lin_add(xan_lin_var(Sv), xan_lin_const((0 - K)))) | Macc], [xan_st_add_le(St, xan_lin_add(xan_lin_var_c(Sv, -1), xan_lin_const((K + 1)))) | [xan_st_add_le(St, xan_lin_add(xan_lin_var(Sv), xan_lin_const((1 + (0 - K))))) | Facc]]);
                false -> case (is_atom(K) andalso (Sk =:= sym)) of
                    true -> Lr = xan_st_lit(St, K, sym),
                    xan_vc_case_one_key(K, Sv, Sk, al_cdr(Sts), [xan_st_add_teq(al_cdr(Lr), Sv, al_car(Lr)) | Macc], [xan_st_add_tne(al_cdr(Lr), Sv, al_car(Lr)) | Facc]);
                    false -> case (is_list(K) andalso (Sk =:= str)) of
                        true -> Lr_1 = xan_st_lit(St, K, str),
                        xan_vc_case_one_key(K, Sv, Sk, al_cdr(Sts), [xan_st_add_teq(al_cdr(Lr_1), Sv, al_car(Lr_1)) | Macc], [xan_st_add_tne(al_cdr(Lr_1), Sv, al_car(Lr_1)) | Facc]);
                        false -> [nil | "Unsupported case key type in verified function"]
                    end
                end
            end
    end.

%% Symbolically evaluate case clauses across surviving scrutinee states, returning nil on fallthrough.
xan_vc_eval_case_clauses(Cls, Sv, Sk, Env, Sts, Genv, ExpK, Acc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | lists:reverse(Acc)];
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> [true | xan_rev_append(Acc, xan_vc_sts_to_brs(Sts, xan_st_false_id(), bool, nil))];
            false -> Cl = al_car(Cls),
            Keys = al_car(Cl),
            Body = al_cdr(Cl),
            xan_let_ok((mr(xan_vc_case_split_sts(Keys, Sv, Sk, Sts, nil, nil)))(br(xan_vc_eval_over_ests(Body, xan_vc_tag_env(Env, al_car(mr), nil), Genv, ExpK, nil))), xan_vc_eval_case_clauses(al_cdr(Cls), Sv, Sk, Env, al_cdr(mr), Genv, ExpK, xan_rev_append(br, Acc)))
        end
    end.

%% Partition a list of scrutinee states into those matching a case clause's keys and those falling through.
xan_vc_case_split_sts(Keys, Sv, Sk, Sts, Macc, Facc) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> [true | [lists:reverse(Macc) | lists:reverse(Facc)]];
        false -> xan_let_ok((r(xan_vc_case_match_keys(Keys, Sv, Sk, al_car(Sts))))(), xan_vc_case_split_sts(Keys, Sv, Sk, al_cdr(Sts), xan_rev_append(al_car(r), Macc), xan_rev_append(al_cdr(r), Facc)))
    end.

%% Dispatch symbolic case evaluation across every branch returned by evaluating the scrutinee.
xan_vc_eval_case_brs(Cls, Sbrs, Env, Genv, ExpK, Acc) ->
    case (Sbrs =:= nil orelse Sbrs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Sbrs),
            xan_let_ok((r(xan_vc_eval_case_clauses(Cls, al_at(B, 0), al_at(B, 1), Env, [al_at(B, 2)], Genv, ExpK, nil)))(), xan_vc_eval_case_brs(Cls, al_cdr(Sbrs), Env, Genv, ExpK, xan_rev_append(r, Acc)))
    end.

%% Dispatch symbolic match evaluation across every branch returned by evaluating the scrutinee.
xan_vc_eval_match_brs(Cls, Sbrs, Env, Genv, ExpK, Acc) ->
    case (Sbrs =:= nil orelse Sbrs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Sbrs),
            xan_let_ok((r(xan_vc_eval_match_clauses(Cls, al_at(B, 0), al_at(B, 1), Env, [al_at(B, 2)], #{}, Genv, ExpK, nil)))(), xan_vc_eval_match_brs(Cls, al_cdr(Sbrs), Env, Genv, ExpK, xan_rev_append(r, Acc)))
    end.

%% Symbolically evaluate (cons h t), checking list-tail kind compatibility and constraining vlen(cons) = vlen(t) + 1.
xan_vc_eval_cons_brs(Brs, ExpK, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            Hid = al_nth(0, al_at(B, 0)),
            Tid = al_nth(1, al_at(B, 0)),
            Hk = al_nth(0, al_at(B, 1)),
            Tk = al_nth(1, al_at(B, 1)),
            St = al_at(B, 2),
            case (not al_truthy(xan_list_kind_p(Tk))) of
                true -> xan_err_cat("cons tail must be a list in verified function, got ", al_str(Tk));
                false -> case ((is_list(Tk) andalso Tk =/= []) andalso (al_car(Tk) =:= list) andalso (not al_truthy(xan_kind_compat_p(xan_strip_utd(Hk), al_cdr(Tk))))) of
                    true -> [nil | ("cons element type mismatch: expected " ++ al_str(al_cdr(Tk)) ++ ", got " ++ al_str(Hk))];
                    false -> Lk = case (Tk =:= 'empty-list') of
                        true -> [list | xan_strip_utd(Hk)];
                        false -> case (Tk =:= list) of
                            true -> list;
                            false -> Tk
                        end
                    end,
                    xan_let_ok((s0(case ((is_list(Lk) andalso Lk =/= []) andalso (al_car(Lk) =:= list) andalso (al_cdr(Lk) =:= int) andalso (not al_truthy(xan_utd_p(Hk)))) of
    true -> xan_vc_prove_range(St, Hid, xan_fx_min(), xan_fx_max(), "cons i64 element fix61");
    false -> [true | St]
end))(), begin
    Ar = xan_st_app(s0, "cons", cons, [Hid, Tid], Lk),
    Cid = al_car(Ar),
    L1 = xan_st_vlen(al_cdr(Ar), Tid),
    L2 = xan_st_vlen(al_cdr(L1), Cid),
    S3 = xan_st_add_eq_int(al_cdr(L2), xan_lin_sub(xan_lin_var(al_car(L2)), xan_lin_add(xan_lin_var(al_car(L1)), xan_lin_const(1)))),
    xan_vc_eval_cons_brs(al_cdr(Brs), ExpK, [al_vec([Cid, Lk, S3]) | Acc])
end)
                end
            end
    end.

%% ADT constructor call (C a1 ... ak)
xan_vc_eval_adt_ctor(Cname, Brs, Genv, ExpK, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            Aids = al_at(B, 0),
            Aks = al_at(B, 1),
            St = al_at(B, 2),
            Vrec = maps:get(Cname, xan_ge_vmap(Genv), nil),
            Dname = al_at(Vrec, 0),
            Fspecs = al_at(Vrec, 2),
            Drec = maps:get(Dname, xan_ge_dmap(Genv), nil),
            Tps = al_at(Drec, 0),
            case (not (xan_proper_list_len(Aids) =:= xan_proper_list_len(Fspecs))) of
                true -> xan_err_cat("Arity mismatch in ADT constructor ", al_str(Cname));
                false ->
                    TpSet = xan_mod_bind_syms(Tps, #{}),
                    InitBind = case ((is_list(ExpK) andalso ExpK =/= []) andalso (al_car(ExpK) =:= data) andalso (al_car(al_cdr(ExpK)) =:= Dname)) of
                        true -> xan_bind_tparams(Tps, al_cdr(al_cdr(ExpK)), #{});
                        false -> #{}
                    end,
                    Ftys = xan_extract_field_types(Fspecs, nil),
                    Ur = xan_unify_list(Ftys, Aks, TpSet, InitBind),
                    case al_null(al_car(Ur)) of
                        true -> xan_err_cat("Type mismatch in ADT constructor ", al_str(Cname));
                        false ->
                            Tr = xan_resolve_tp_args(Tps, al_cdr(Ur), nil),
                            case al_null(al_car(Tr)) of
                                true -> xan_err_cat("Cannot infer type parameters for ADT constructor ", al_str(Cname));
                                false ->
                                    Targs = al_cdr(Tr),
                                    TpBind = xan_bind_tparams(Tps, Targs, #{}),
                                    Fkr = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind, nil),
                                    case (al_null(al_car(Fkr)) orelse al_null(al_car(xan_vc_check_arg_kinds(Aks, al_cdr(Fkr), Cname)))) of
                                        true -> xan_err_cat("Field type mismatch in ADT constructor ", al_str(Cname));
                                        false ->
                                            xan_let_ok((brng(xan_vc_guard_int_args(Aids, Aks, al_cdr(Fkr), xan_repeat_kind(xan_proper_list_len(Aids), (Tps =:= nil orelse Tps =:= []), nil), xan_fx_min(), xan_fx_max(), St, ("ADT " ++ al_str(Cname) ++ " i64 field fix61"))))(), begin
    Rk = [data | [Dname | Targs]],
    Ar = xan_st_app(brng, ("ctor:" ++ al_str(Cname)), [ctor | Cname], Aids, Rk),
    Cid = al_car(Ar),
    Sr = xan_st_sizeof(al_cdr(Ar), Cid),
    S2 = xan_vc_add_adt_sizeof_eq(al_car(Sr), Aids, xan_list_map(fun(K) -> xan_strip_utd(K) end, Aks), al_cdr(Sr)),
    xan_vc_eval_adt_ctor(Cname, al_cdr(Brs), Genv, ExpK, [al_vec([Cid, Rk, S2]) | Acc])
end)
                                    end
                            end
                    end
            end
    end.

%% Struct ops: make-S, S-f, S-with-f
%% Populate the struct-op lookup map with accessor ('get) and updater ('with) descriptors for a struct's fields.
xan_build_sopmap_fields(Sn, Sstr, Srec, Fields, Idx, M) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> M;
        false ->
            F = al_car(Fields),
            Fstr = string:lowercase(al_str(al_car(F))),
            M1 = al_put(M, al_sym((Sstr ++ "-" ++ Fstr)), al_vec([get, Sn, Srec, Idx, al_cdr(F)])),
            M2 = al_put(M1, al_sym((Sstr ++ "-with-" ++ Fstr)), al_vec([with, Sn, Srec, Idx, al_cdr(F)])),
            xan_build_sopmap_fields(Sn, Sstr, Srec, al_cdr(Fields), al_wrap((Idx + 1)), M2)
    end.

%% Map every symbol alias in a list to a shared descriptor value.
xan_put_sym_list(Syms, Val, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false -> xan_put_sym_list(al_cdr(Syms), Val, al_put(M, al_car(Syms), Val))
    end.

%% Build the complete struct-op lookup table mapping make-S, S-f, and S-with-f to their descriptors.
xan_build_sopmap(Snames, Smap, M) ->
    case (Snames =:= nil orelse Snames =:= []) of
        true -> M;
        false ->
            Sn = al_car(Snames),
            Sstr = string:lowercase(al_str(Sn)),
            Srec = maps:get(Sn, Smap, nil),
            _Th1 = M,
            _Th2 = xan_put_sym_list(xan_struct_make_syms(Sn), al_vec([make, Sn, Srec]), _Th1),
            _Th3 = xan_build_sopmap_fields(Sn, Sstr, Srec, al_at(Srec, 1), 0, _Th2),
            xan_build_sopmap(al_cdr(Snames), Smap, _Th3)
    end.

%% Return true if every field of a struct has integer kind 'int.
xan_struct_fields_all_int_p(Fspecs, Smap, Dmap) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> true;
        false -> case (xan_type_kind(al_cdr(al_car(Fspecs)), Smap, Dmap, nil) =:= int) of
            true -> xan_struct_fields_all_int_p(al_cdr(Fspecs), Smap, Dmap);
            false -> nil
        end
    end.

%% Detect monomorphic 1..6-field all-i64 structs that the compiler stores as raw 64-bit integers instead of fix61.
xan_struct_is_raw_i64_p(Srec, Smap, Dmap) ->
    Tps = al_at(Srec, 0),
    Fspecs = al_at(Srec, 1),
    Nf = xan_proper_list_len(Fspecs),
    case (Tps =:= nil orelse Tps =:= []) of true -> case (Nf >= 1) of true -> case (Nf =< 6) of true -> xan_struct_fields_all_int_p(Fspecs, Smap, Dmap); false -> nil end; false -> nil end; false -> nil end.

%% Symbolically evaluate make-S, S-f, and S-with-f (lowering updaters to make-S), checking field types and int bounds.
xan_vc_eval_struct_op(Sinfo, Brs, Genv, ExpK, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            Aids = al_at(B, 0),
            Aks = al_at(B, 1),
            St = al_at(B, 2),
            Kind = al_at(Sinfo, 0),
            Sn = al_at(Sinfo, 1),
            Srec = al_at(Sinfo, 2),
            Tps = al_at(Srec, 0),
            Fspecs = al_at(Srec, 1),
            IsRaw = xan_struct_is_raw_i64_p(Srec, xan_ge_smap(Genv), xan_ge_dmap(Genv)),
            IntLo = case al_truthy(IsRaw) of
                true -> xan_i64_raw_min();
                false -> xan_fx_min()
            end,
            IntHi = case al_truthy(IsRaw) of
                true -> xan_i64_raw_max();
                false -> xan_fx_max()
            end,
            case (Kind =:= make) of
                true -> case (not (xan_proper_list_len(Aids) =:= xan_proper_list_len(Fspecs))) of
                    true -> xan_err_cat("Arity mismatch in make-", al_str(Sn));
                    false ->
                        TpSet = xan_mod_bind_syms(Tps, #{}),
                        InitBind = case ((is_list(ExpK) andalso ExpK =/= []) andalso (al_car(ExpK) =:= struct) andalso (al_car(al_cdr(ExpK)) =:= Sn)) of
                            true -> xan_bind_tparams(Tps, al_cdr(al_cdr(ExpK)), #{});
                            false -> #{}
                        end,
                        Ftys = xan_extract_field_types(Fspecs, nil),
                        Ur = xan_unify_list(Ftys, Aks, TpSet, InitBind),
                        case al_null(al_car(Ur)) of
                            true -> xan_err_cat("Type mismatch in make-", al_str(Sn));
                            false ->
                                Tr = xan_resolve_tp_args(Tps, al_cdr(Ur), nil),
                                case al_null(al_car(Tr)) of
                                    true -> xan_err_cat("Cannot infer type params for make-", al_str(Sn));
                                    false ->
                                        Targs = al_cdr(Tr),
                                        TpBind = xan_bind_tparams(Tps, Targs, #{}),
                                        Fkr = xan_vc_field_kinds(Fspecs, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind, nil),
                                        case (al_null(al_car(Fkr)) orelse al_null(al_car(xan_vc_check_arg_kinds(Aks, al_cdr(Fkr), Sn)))) of
                                            true -> xan_err_cat("Field type mismatch in make-", al_str(Sn));
                                            false ->
                                                xan_let_ok((brng(xan_vc_guard_int_args(Aids, Aks, al_cdr(Fkr), xan_repeat_kind(xan_proper_list_len(Aids), (Tps =:= nil orelse Tps =:= []), nil), IntLo, IntHi, St, ("make-" ++ al_str(Sn) ++ case al_truthy(IsRaw) of
    true -> " i64 raw64";
    false -> " i64 fix61"
end))))(), begin
    Rk = [struct | [Sn | Targs]],
    Ar = xan_st_app(brng, ("smake:" ++ al_str(Sn)), [smake | Sn], Aids, Rk),
    xan_vc_eval_struct_op(Sinfo, al_cdr(Brs), Genv, ExpK, [al_vec([al_car(Ar), Rk, al_cdr(Ar)]) | Acc])
end)
                                        end
                                end
                        end
                end;
                false -> case (Kind =:= get) of
                    true -> case (not (xan_proper_list_len(Aids) =:= 1)) of
                        true -> xan_err_cat("Struct accessor expects 1 arg for ", al_str(Sn));
                        false ->
                            Sk = xan_strip_utd(al_nth(0, Aks)),
                            Sid = al_nth(0, Aids),
                            Fidx = al_at(Sinfo, 3),
                            Fty = al_at(Sinfo, 4),
                            case (not ((is_list(Sk) andalso Sk =/= []) andalso (al_car(Sk) =:= struct) andalso (al_car(al_cdr(Sk)) =:= Sn))) of
                                true -> xan_err_cat("Struct accessor type mismatch for ", al_str(Sn));
                                false ->
                                    TpBind_1 = xan_bind_tparams(Tps, al_cdr(al_cdr(Sk)), #{}),
                                    Fk = xan_type_kind(Fty, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind_1),
                                    case (Fk =:= nil orelse Fk =:= []) of
                                        true -> [nil | "Could not resolve struct field type"];
                                        false ->
                                            Checked = ((Tps =:= nil orelse Tps =:= []) andalso (not (Fk =:= bool))),
                                            Rk_1 = case al_truthy(Checked) of
                                                true -> Fk;
                                                false -> xan_utd_kind(Fk)
                                            end,
                                            Ar_1 = xan_st_app(St, ("sget:" ++ al_str(Sn) ++ ":" ++ al_str(Fidx)), [sget | [Sn | Fidx]], [Sid], Fk),
                                            Gid = al_car(Ar_1),
                                            S1 = al_cdr(Ar_1),
                                            S1b = case (al_truthy(Checked) andalso (Fk =:= int)) of
                                                true -> xan_st_assume_range(S1, Gid, IntLo, IntHi);
                                                false -> S1
                                            end,
                                            Sd = maps:get(Sid, al_at(S1b, 1), nil),
                                            S2 = case ((al_at(Sd, 0) =:= app) andalso al_pairp(al_at(Sd, 1)) andalso (al_car(al_at(Sd, 1)) =:= smake) andalso (al_cdr(al_at(Sd, 1)) =:= Sn)) of
                                                true -> xan_st_add_teq(S1b, Gid, al_nth(Fidx, al_at(Sd, 2)));
                                                false -> S1b
                                            end,
                                            xan_vc_eval_struct_op(Sinfo, al_cdr(Brs), Genv, ExpK, [al_vec([Gid, Rk_1, S2]) | Acc])
                                    end
                            end
                    end;
                    false -> case (Kind =:= with) of
                        true -> case (not (xan_proper_list_len(Aids) =:= 2)) of
                            true -> xan_err_cat("Struct updater expects 2 args for ", al_str(Sn));
                            false ->
                                Sk_1 = xan_strip_utd(al_nth(0, Aks)),
                                Sid_1 = al_nth(0, Aids),
                                Vid = al_nth(1, Aids),
                                Vk = al_nth(1, Aks),
                                Fidx_1 = al_at(Sinfo, 3),
                                Fty_1 = al_at(Sinfo, 4),
                                case (not ((is_list(Sk_1) andalso Sk_1 =/= []) andalso (al_car(Sk_1) =:= struct) andalso (al_car(al_cdr(Sk_1)) =:= Sn))) of
                                    true -> xan_err_cat("Struct updater type mismatch for ", al_str(Sn));
                                    false ->
                                        TpBind_2 = xan_bind_tparams(Tps, al_cdr(al_cdr(Sk_1)), #{}),
                                        Fk_1 = xan_type_kind(Fty_1, xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind_2),
                                        case ((Fk_1 =:= nil orelse Fk_1 =:= []) orelse (not al_truthy(xan_kind_guard_compat_p(Vk, Fk_1, true)))) of
                                            true -> xan_err_cat("Struct updater value type mismatch for ", al_str(Sn));
                                            false ->
                                                xan_let_ok((brng(xan_vc_guard_int_args([Vid], [Vk], [Fk_1], [(Tps =:= nil orelse Tps =:= [])], IntLo, IntHi, St, (al_str(Sn) ++ "-with i64" ++ case al_truthy(IsRaw) of
    true -> " raw64";
    false -> " fix61"
end))))(fr(xan_vc_build_updated_fields(Sn, Fspecs, TpBind_2, Sid_1, Fidx_1, Vid, 0, brng, Genv, nil))), begin
    Fids = al_car(fr),
    S1_1 = al_cdr(fr),
    Ar_2 = xan_st_app(S1_1, ("smake:" ++ al_str(Sn)), [smake | Sn], Fids, Sk_1),
    xan_vc_eval_struct_op(Sinfo, al_cdr(Brs), Genv, ExpK, [al_vec([al_car(Ar_2), Sk_1, al_cdr(Ar_2)]) | Acc])
end)
                                        end
                                end
                        end;
                        false -> [nil | "Unknown struct op"]
                    end
                end
            end
    end.

%% Build the field-ID vector for S-with-f(s, v) by projecting unchanged fields via sget and substituting v at fidx.
xan_vc_build_updated_fields(Sn, Fspecs, TpBind, Sid, Fidx, Vid, Cur, St, Genv, Acc) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> [true | [lists:reverse(Acc) | St]];
        false -> case (Cur =:= Fidx) of
            true -> xan_vc_build_updated_fields(Sn, al_cdr(Fspecs), TpBind, Sid, Fidx, Vid, al_wrap((Cur + 1)), St, Genv, [Vid | Acc]);
            false -> Fk = xan_type_kind(al_cdr(al_car(Fspecs)), xan_ge_smap(Genv), xan_ge_dmap(Genv), TpBind),
            case (Fk =:= nil orelse Fk =:= []) of
                true -> [nil | "Could not resolve struct field type"];
                false ->
                    Ar = xan_st_app(St, ("sget:" ++ al_str(Sn) ++ ":" ++ al_str(Cur)), [sget | [Sn | Cur]], [Sid], Fk),
                    xan_vc_build_updated_fields(Sn, al_cdr(Fspecs), TpBind, Sid, Fidx, Vid, al_wrap((Cur + 1)), al_cdr(Ar), Genv, [al_car(Ar) | Acc])
            end
        end
    end.

%% Instantiate a monomorphic or polymorphic function signature against call-site argument and expected return kinds.
xan_vc_inst_fn_sig(Sig, Aks, ExpK, Smap, Dmap, Fname) ->
    FnTps = al_at(Sig, 8),
    case (FnTps =:= nil orelse FnTps =:= []) of
        true -> [true | [al_at(Sig, 1) | al_at(Sig, 2)]];
        false ->
            Ptypes = al_at(Sig, 9),
            RetTy = al_at(Sig, 10),
            TpSet = xan_mod_bind_syms(FnTps, #{}),
            Ur0 = xan_unify_list(Ptypes, Aks, TpSet, #{}),
            case al_null(al_car(Ur0)) of
                true -> xan_err_cat("Type mismatch in polymorphic call to ", al_str(Fname));
                false ->
                    Ur1 = case (not (ExpK =:= nil orelse ExpK =:= [])) of
                        true -> xan_unify_one(RetTy, ExpK, TpSet, al_cdr(Ur0));
                        false -> Ur0
                    end,
                    case al_null(al_car(Ur1)) of
                        true -> xan_err_cat("Return type mismatch in polymorphic call to ", al_str(Fname));
                        false ->
                            Tr = xan_resolve_tp_args(FnTps, al_cdr(Ur1), nil),
                            case al_null(al_car(Tr)) of
                                true -> xan_err_cat("Cannot infer type parameters in call to ", al_str(Fname));
                                false ->
                                    TpBind = xan_bind_tparams(FnTps, al_cdr(Tr), #{}),
                                    Pkr = xan_typed_param_kinds_in(Ptypes, Smap, Dmap, TpBind, nil),
                                    Rk = xan_type_kind(RetTy, Smap, Dmap, TpBind),
                                    case (al_null(al_car(Pkr)) orelse (Rk =:= nil orelse Rk =:= [])) of
                                        true -> xan_err_cat("Could not instantiate polymorphic signature of ", al_str(Fname));
                                        false -> [true | [al_cdr(Pkr) | Rk]]
                                    end
                            end
                    end
            end
    end.

%% User Function Call Evaluator (Preconditions, Termination, IH / Non-Rec Inlining)
xan_vc_eval_fn_call(Fname, Brs, Genv, ExpK, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            B = al_car(Brs),
            Aids = al_at(B, 0),
            Aks = al_at(B, 1),
            St0 = al_at(B, 2),
            Sig = maps:get(Fname, xan_ge_tsigs(Genv), nil),
            Pnames = al_at(Sig, 0),
            FormalRetK = al_at(Sig, 2),
            Reqs = al_at(Sig, 3),
            Ens = al_at(Sig, 4),
            Decs = al_at(Sig, 5),
            IsRec = al_at(Sig, 6),
            xan_let_ok((inst(xan_vc_inst_fn_sig(Sig, Aks, ExpK, xan_ge_smap(Genv), xan_ge_dmap(Genv), Fname)))(), begin
    Pkinds = al_car(inst),
    RetK = al_cdr(inst),
    Gs = xan_sig_param_guards(Sig),
    ResK = case al_truthy(xan_sig_ret_bare_tparam_p(Sig)) of
        true -> xan_utd_kind(RetK);
        false -> RetK
    end,
    xan_let_ok((tchk(xan_vc_check_arg_kinds(Aks, Pkinds, Fname)))(st_a(xan_vc_guard_int_args(Aids, Aks, Pkinds, Gs, xan_fx_min(), xan_fx_max(), St0, ("call to " ++ al_str(Fname) ++ " i64 arg fix61")))), begin
    Cenv = xan_vc_bind_call_env(Pnames, Aids, Aks, Pkinds, Gs, #{}),
    xan_let_ok((st1(xan_vc_prove_preds_on_st(Reqs, Cenv, 'st-a', Genv, ("requires of " ++ al_str(Fname)))))(), case (Fname =:= xan_ge_cur_fn(Genv)) of
    true -> xan_let_ok((s3(case (not al_null(xan_ge_cur_decs(Genv))) of
    true ->
        xan_let_ok((mr(xan_vc_eval_measures(Decs, Cenv, st1, Genv, nil)))(), begin
    ArgDecs = al_car(mr),
    S2 = al_cdr(mr),
    xan_let_ok((nn1(xan_vc_prove_all_nonneg(xan_ge_cur_decs(Genv), S2, "decreases current")))(nn2(xan_vc_prove_all_nonneg(ArgDecs, nn1, "decreases recursive"))), xan_vc_prove_lex_dec(xan_ge_cur_decs(Genv), ArgDecs, nn2))
end);
    false -> xan_vc_prove_adt_dec(xan_ge_cur_adts(Genv), Aids, st1)
end))(), begin
    Ar = xan_st_app(s3, ("fn:" ++ al_str(Fname)), [fn | Fname], Aids, RetK),
    Rid = al_car(Ar),
    S4a = al_cdr(Ar),
    S4 = case (FormalRetK =:= int) of
        true -> xan_st_assume_range(S4a, Rid, xan_fx_min(), xan_fx_max());
        false -> S4a
    end,
    IhEnv = al_put(Cenv, result, [Rid | ResK]),
    xan_let_ok((ihr(xan_vc_assume_preds(Ens, IhEnv, [S4], Genv)))(), xan_vc_eval_fn_call(Fname, al_cdr(Brs), Genv, ExpK, xan_rev_append(xan_vc_sts_to_brs(ihr, Rid, ResK, nil), Acc)))
end);
    false -> case ((not al_truthy(IsRec)) andalso (xan_ge_idepth(Genv) < 4) andalso maps:is_key(Fname, xan_ge_fnmap(Genv))) of
        true -> D = maps:get(Fname, xan_ge_fnmap(Genv), nil),
        GenvIn = xan_ge_with_idepth(Genv, al_wrap((xan_ge_idepth(Genv) + 1))),
        xan_let_ok((ir(xan_vc_eval_progn(al_at(D, 9), Cenv, st1, GenvIn, RetK)))(), xan_vc_eval_fn_call(Fname, al_cdr(Brs), Genv, ExpK, xan_rev_append(xan_vc_guard_ret_brs(ir, RetK, (not al_truthy(xan_sig_ret_bare_tparam_p(Sig))), nil), Acc)));
        false -> Ar_1 = xan_st_app(st1, ("fn:" ++ al_str(Fname)), [fn | Fname], Aids, RetK),
        Rid_1 = al_car(Ar_1),
        S2a = al_cdr(Ar_1),
        S2_1 = case (FormalRetK =:= int) of
            true -> xan_st_assume_range(S2a, Rid_1, xan_fx_min(), xan_fx_max());
            false -> S2a
        end,
        EEnv = al_put(Cenv, result, [Rid_1 | ResK]),
        xan_let_ok((er(xan_vc_assume_preds(Ens, EEnv, [S2_1], Genv)))(), xan_vc_eval_fn_call(Fname, al_cdr(Brs), Genv, ExpK, xan_rev_append(xan_vc_sts_to_brs(er, Rid_1, ResK, nil), Acc)))
    end
end)
end)
end)
    end.

%% Allocate fresh symbolic variables for a function's parameters, optionally assuming fix61 bounds on i64 params;
%% a `bool` parameter is never checked at entry, so it is bound as unvalidated (V-04).
xan_vc_alloc_params(Pnames, Pkinds, Idx, St, Env, Pids, AdtPs, BoundI64P) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> al_vec([St, Env, lists:reverse(Pids), lists:reverse(AdtPs)]);
        false ->
            Pn = al_car(Pnames),
            Pk = al_car(Pkinds),
            Ar = xan_st_alloc_fresh(St, al_vec([var, al_str(Pn), Pk])),
            Vid = al_car(Ar),
            S1 = case (al_truthy(BoundI64P) andalso (Pk =:= int)) of
                true -> xan_st_assume_range(al_cdr(Ar), Vid, xan_fx_min(), xan_fx_max());
                false -> al_cdr(Ar)
            end,
            Nadt = case ((is_list(Pk) andalso Pk =/= []) andalso (al_car(Pk) =:= data)) of
                true -> [[Idx | Vid] | AdtPs];
                false -> AdtPs
            end,
            xan_vc_alloc_params(al_cdr(Pnames), al_cdr(Pkinds), al_wrap((Idx + 1)), S1, al_put(Env, Pn, [Vid | case (Pk =:= bool) of
    true -> xan_utd_kind(Pk);
    false -> Pk
end]), [Vid | Pids], Nadt, BoundI64P)
    end.

%% Check return type, fix61 return bounds and ensures on every exit branch; an unvalidated result of the declared
%% kind passes (the return guard re-checks it, so an int lies in fix61), an unchecked bool result does not.
xan_vc_check_ensures_on_brs(Brs, RetK, Ens, BaseEnv, Genv, Nm, VcAcc, CertAcc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> [true | [VcAcc | CertAcc]];
        false ->
            B = al_car(Brs),
            Rid = al_at(B, 0),
            Rk = al_at(B, 1),
            St = al_at(B, 2),
            case (not al_truthy(xan_kind_guard_compat_p(Rk, RetK, nil))) of
                true -> [nil | ("Return type mismatch in " ++ al_str(Nm) ++ ": expected " ++ al_str(RetK) ++ ", got " ++ al_str(Rk))];
                false ->
                    xan_let_ok((st_r(case (not (RetK =:= int)) of
    true -> [true | St];
    false -> case al_truthy(xan_utd_p(Rk)) of
        true -> [true | xan_st_assume_range(St, Rid, xan_fx_min(), xan_fx_max())];
        false -> xan_vc_prove_range(St, Rid, xan_fx_min(), xan_fx_max(), ("return i64 fix61 in " ++ al_str(Nm)))
    end
end))(), begin
    Eenv = al_put(BaseEnv, result, [Rid | RetK]),
    xan_let_ok((sf(xan_vc_prove_preds_on_st(Ens, Eenv, 'st-r', Genv, ("ensures in " ++ al_str(Nm)))))(), xan_vc_check_ensures_on_brs(al_cdr(Brs), RetK, Ens, BaseEnv, Genv, Nm, al_wrap((VcAcc + al_at(sf, 6))), al_wrap((CertAcc + al_at(sf, 7)))))
end)
            end
    end.

%% Verify a single typed defun -> (cons t (vec has-spec vc-cnt cert-cnt)) | (cons nil err)
xan_vc_verify_typed_defun(D, Sig, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap) ->
    Nm = al_at(D, 0),
    Pnames = al_at(Sig, 0),
    Pkinds = al_at(Sig, 1),
    RetK = al_at(Sig, 2),
    Reqs = al_at(Sig, 3),
    Ens = al_at(Sig, 4),
    Decs = al_at(Sig, 5),
    IsRec = al_at(Sig, 6),
    InMut = al_at(Sig, 7),
    Bnd = xan_mod_bind_syms(Pnames, #{}),
    Ebnd = al_put(Bnd, result, true),
    CCalls = xan_collect_calls_list(Reqs, Fnmap, Bnd, xan_collect_calls_list(Ens, Fnmap, Ebnd, xan_collect_calls_list(Decs, Fnmap, Bnd, nil))),
    case (al_truthy(IsRec) andalso al_truthy(InMut)) of
        true -> [nil | ("Verification error in " ++ al_str(Nm) ++ ": mutually recursive typed function is not supported")];
        false -> case (al_truthy(IsRec) andalso (Decs =:= nil orelse Decs =:= []) andalso (not al_truthy(xan_has_adt_kind_p(Pkinds)))) of
            true -> [nil | ("Verification error in " ++ al_str(Nm) ++ ": recursive typed function requires (decreases ...) or ADT structural param")];
            false -> case al_truthy(member(Nm, CCalls)) of
                true -> [nil | ("Verification error in " ++ al_str(Nm) ++ ": function cannot call itself (or mutual cycle) inside requires/ensures/decreases")];
                false -> St0 = xan_st_init(),
                Pv = xan_vc_alloc_params(Pnames, Pkinds, 0, St0, #{}, nil, nil, true),
                St1 = al_at(Pv, 0),
                Env0 = al_at(Pv, 1),
                Pids = al_at(Pv, 2),
                AdtPs = al_at(Pv, 3),
                GCt = al_vec([Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, nil, Pids, nil, AdtPs, 0, Sopmap]),
                G0 = al_vec([Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Nm, Pids, nil, AdtPs, 0, Sopmap]),
                xan_let_ok((req_sts(xan_vc_assume_preds(Reqs, Env0, [St1], GCt)))(), case ('req-sts' =:= nil orelse 'req-sts' =:= []) of
    true -> [nil | ("Verification error in " ++ al_str(Nm) ++ ": requires precondition is unsatisfiable (vacuous contract rejected)")];
    false -> xan_vc_verify_defun_on_req_sts(D, Sig, Env0, 'req-sts', G0, GCt, Decs, Ens, RetK, 0, 0)
end)
            end
        end
    end.

%% Return true if any parameter kind in a list is an ADT ('data) eligible for structural recursion.
xan_has_adt_kind_p(Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ks)) andalso (al_car(al_car(Ks)) =:= data)) of
            true -> true;
            false -> xan_has_adt_kind_p(al_cdr(Ks))
        end
    end.

%% Evaluate entry decreases measures, symbolically run a defun body, and prove ensures over each requires branch.
xan_vc_verify_defun_on_req_sts(D, Sig, Env0, ReqSts, G0, GCt, Decs, Ens, RetK, VcAcc, CertAcc) ->
    case (ReqSts =:= nil orelse ReqSts =:= []) of
        true -> [true | al_vec([((not al_null(al_at(Sig, 3))) orelse (not (Ens =:= nil orelse Ens =:= [])) orelse (not (Decs =:= nil orelse Decs =:= []))), VcAcc, CertAcc])];
        false ->
            Nm = al_at(D, 0),
            St = al_car(ReqSts),
            xan_let_ok((mr(case (not (Decs =:= nil orelse Decs =:= [])) of
    true -> xan_vc_eval_measures(Decs, Env0, St, GCt, nil);
    false -> [true | [nil | St]]
end))(st_m(case (Decs =:= nil orelse Decs =:= []) of
    true -> [true | al_cdr(mr)];
    false -> xan_vc_prove_entry_measures(Decs, Env0, al_cdr(mr), GCt, Nm)
end)), begin
    CurDecs = al_car(mr),
    G1 = al_vec([al_at(G0, 0), al_at(G0, 1), al_at(G0, 2), al_at(G0, 3), al_at(G0, 4), al_at(G0, 5), al_at(G0, 6), al_at(G0, 7), CurDecs, al_at(G0, 9), 0, al_at(G0, 11)]),
    xan_let_ok((br(xan_vc_eval_progn(al_at(D, 9), Env0, 'st-m', G1, RetK)))(er(xan_vc_check_ensures_on_brs(br, RetK, Ens, Env0, GCt, Nm, 0, 0))), xan_vc_verify_defun_on_req_sts(D, Sig, Env0, al_cdr(ReqSts), G0, GCt, Decs, Ens, RetK, al_wrap((VcAcc + al_car(er))), al_wrap((CertAcc + al_cdr(er)))))
end)
    end.

%% Safety check for untyped pure functions (strict fail-closed whitelist: rejects trapping ops,
%% unproved arithmetic/vec/fx ops, bare nullary ADTs, non-values bind, non-exhaustive match,
%% recursion, and calls to typed/contracted functions)
%% Remove shadowed variable names from the untyped safety checker's constant-vector environment.
xan_del_syms(Syms, Env) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Env;
        false -> xan_del_syms(al_cdr(Syms), maps:remove(al_car(Syms), Env))
    end.

%% Recognize a constant (f64 <number>) literal form in the untyped safety checker.
xan_untyped_f64_lit_p(E) ->
    case (is_list(E) andalso E =/= []) of true -> case al_truthy(xan_proper_list_p(E)) of true -> ((al_car(E) =:= f64) andalso (xan_proper_list_len(al_cdr(E)) =:= 1) andalso is_number(al_car(al_cdr(E)))); false -> nil end; false -> nil end.

%% Verify a compile-time constant vector element satisfies its typed-vector domain in untyped code.
xan_untyped_elem_const_ok_p(Vt, E) ->
    case (Vt =:= u8vec) of
        true -> (is_number(E) andalso (E >= 0) andalso (E =< 255));
        false -> case (Vt =:= i32vec) of
            true -> (is_number(E) andalso (E >= xan_i32_min()) andalso (E =< xan_i32_max()));
            false -> case (Vt =:= i64vec) of
                true -> (is_number(E) andalso (E >= xan_i64_raw_min()) andalso (E =< xan_i64_raw_max()));
                false -> case ((Vt =:= f32vec) orelse (Vt =:= f64vec)) of
                    true -> case is_number(E) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xan_untyped_f64_lit_p(E) end;
                    false -> nil
                end
            end
        end
    end.

%% Verify every constant element in a literal list fits its target typed-vector domain.
xan_untyped_elem_list_ok_p(Vt, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xan_untyped_elem_const_ok_p(Vt, al_car(Xs))) of
            true -> xan_untyped_elem_list_ok_p(Vt, al_cdr(Xs));
            false -> nil
        end
    end.

%% Return true if a literal is an integer within signed 61-bit fixnum bounds.
xan_untyped_is_fx_lit(X) ->
    (is_number(X) andalso (X >= xan_fx_min()) andalso (X =< xan_fx_max())).

%% Check that every argument in a list is a provably safe integer-constant expression.
xan_untyped_int_const_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xan_untyped_int_const_expr_p(al_car(Xs))) of
            true -> xan_untyped_int_const_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Check that an untyped arithmetic expression consists solely of integer constants with non-zero divisors.
xan_untyped_int_const_expr_p(E) ->
    case is_number(E) of
        true -> true;
        false -> case ((is_list(E) andalso E =/= []) andalso al_truthy(xan_proper_list_p(E)) andalso is_atom(al_car(E))) of
            true -> Hd = al_car(E),
            Args = al_cdr(E),
            Alen = xan_proper_list_len(al_cdr(E)),
            case (((Hd =:= '+') orelse (Hd =:= '*')) andalso (Alen >= 2)) of
                true -> xan_untyped_int_const_list_p(Args);
                false -> case ((Hd =:= '-') andalso ((Alen =:= 1) orelse (Alen =:= 2))) of
                    true -> xan_untyped_int_const_list_p(Args);
                    false -> case (((Hd =:= '/') orelse (Hd =:= mod)) andalso (Alen =:= 2) andalso is_number(al_nth(1, Args)) andalso (not (al_nth(1, Args) == 0))) of
                        true -> xan_untyped_int_const_expr_p(al_nth(0, Args));
                        false -> nil
                    end
                end
            end;
            false -> nil
        end
    end.

%% Verify that a fixnum operation in untyped code operates on constant fixnums with no overflow or div-by-zero.
xan_untyped_fx_const_ok_p(Op, Args) ->
    case (not (xan_proper_list_len(Args) =:= 2)) of
        true -> nil;
        false ->
            A = al_nth(0, Args),
            B = al_nth(1, Args),
            case (not (al_truthy(xan_untyped_is_fx_lit(A)) andalso al_truthy(xan_untyped_is_fx_lit(B)))) of
                true -> nil;
                false -> case (Op =:= 'fx+') of
                    true -> xan_untyped_is_fx_lit((A + B));
                    false -> case (Op =:= 'fx-') of
                        true -> xan_untyped_is_fx_lit((A - B));
                        false -> case (Op =:= 'fx*') of
                            true -> xan_untyped_is_fx_lit((A * B));
                            false -> case (Op =:= 'fx/') of
                                true -> case (not (B == 0)) of true -> xan_untyped_is_fx_lit(al_div(A, B)); false -> nil end;
                                false -> case (Op =:= fxmod) of
                                    true -> case (not (B == 0)) of true -> xan_untyped_is_fx_lit(al_mod(A, B)); false -> nil end;
                                    false -> case ((Op =:= 'fx<') orelse (Op =:= 'fx<=') orelse (Op =:= 'fx>') orelse (Op =:= 'fx>=') orelse (Op =:= 'fx=') orelse (Op =:= fxand) orelse (Op =:= fxor) orelse (Op =:= fxxor)) of
                                        true -> true;
                                        false -> case (Op =:= fxshl) of
                                            true -> case (B >= 0) of true -> case (B =< 60) of true -> xan_untyped_is_fx_lit((A * xan_pow2_loop(B, 1))); false -> nil end; false -> nil end;
                                            false -> case (Op =:= fxshr) of
                                                true -> ((B >= 0) andalso (B =< 60));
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

%% Recognize any i64-vec-*, i32-vec-*, u8-vec-*, f32-vec-*, or f64-vec-* operator name.
xan_is_typed_vec_op_p(Hd) ->
    S = string:lowercase(al_str(Hd)),
    case xan_str_starts_with_p(S, "i64-vec-") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xan_str_starts_with_p(S, "i32-vec-") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xan_str_starts_with_p(S, "u8-vec-") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case xan_str_starts_with_p(S, "f32-vec-") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xan_str_starts_with_p(S, "f64-vec-") end end end end.

%% Returns (cons vec-kind len) or nil
% -spec xan_untyped_const_vec_info(any(), #{atom() => any()}) -> any().
xan_untyped_const_vec_info(Expr, Env) ->
    case is_atom(Expr) of
        true -> al_map_get_or(Env, Expr, nil);
        false -> case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xan_proper_list_p(Expr)) andalso is_atom(al_car(Expr))) of
            true -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case (((Hd =:= 'i64-vec-make') orelse (Hd =:= 'i32-vec-make') orelse (Hd =:= 'u8-vec-make') orelse (Hd =:= 'f32-vec-make') orelse (Hd =:= 'f64-vec-make')) andalso (xan_proper_list_len(Args) =:= 2)) of
                true -> Vt = case Hd of
                    'i64-vec-make' -> i64vec;
                    'i32-vec-make' -> i32vec;
                    'u8-vec-make' -> u8vec;
                    'f32-vec-make' -> f32vec;
                    _ -> f64vec
                end,
                N = al_nth(0, Args),
                V = al_nth(1, Args),
                case (is_number(N) andalso (N >= 0) andalso (N =< xan_vc_vec_cap_for(Vt)) andalso al_truthy(xan_untyped_elem_const_ok_p(Vt, V))) of
                    true -> [Vt | N];
                    false -> nil
                end;
                false -> case (((Hd =:= 'i64-vec-set') orelse (Hd =:= 'i32-vec-set') orelse (Hd =:= 'u8-vec-set') orelse (Hd =:= 'f32-vec-set') orelse (Hd =:= 'f64-vec-set')) andalso (xan_proper_list_len(Args) =:= 3)) of
                    true -> Want = case Hd of
                        'i64-vec-set' -> i64vec;
                        'i32-vec-set' -> i32vec;
                        'u8-vec-set' -> u8vec;
                        'f32-vec-set' -> f32vec;
                        _ -> f64vec
                    end,
                    Vi = xan_untyped_const_vec_info(al_car(Args), Env),
                    case ((not (Vi =:= nil orelse Vi =:= [])) andalso (al_car(Vi) =:= Want)) of
                        true -> Vi;
                        false -> nil
                    end;
                    false -> case (((Hd =:= 'i64-vec-from-list') orelse (Hd =:= 'i32-vec-from-list') orelse (Hd =:= 'u8-vec-from-list') orelse (Hd =:= 'f32-vec-from-list') orelse (Hd =:= 'f64-vec-from-list')) andalso (xan_proper_list_len(Args) =:= 1)) of
                        true -> Vt_1 = case Hd of
                            'i64-vec-from-list' -> i64vec;
                            'i32-vec-from-list' -> i32vec;
                            'u8-vec-from-list' -> u8vec;
                            'f32-vec-from-list' -> f32vec;
                            _ -> f64vec
                        end,
                        A = al_car(Args),
                        Els = case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= quote) andalso al_truthy(xan_proper_list_p(al_car(al_cdr(A))))) of
                            true -> al_car(al_cdr(A));
                            false -> case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= list) andalso al_truthy(xan_proper_list_p(al_cdr(A)))) of
                                true -> al_cdr(A);
                                false -> bad
                            end
                        end,
                        case ((not (Els =:= bad)) andalso (xan_proper_list_len(Els) =< xan_vc_vec_cap_for(Vt_1)) andalso al_truthy(xan_untyped_elem_list_ok_p(Vt_1, Els))) of
                            true -> [Vt_1 | xan_proper_list_len(Els)];
                            false -> nil
                        end;
                        false -> case (((Hd =:= 'i32-vec-add') orelse (Hd =:= 'f32-vec-add') orelse (Hd =:= 'f64-vec-add')) andalso (xan_proper_list_len(Args) =:= 2)) of
                            true -> Want_1 = case Hd of
                                'i32-vec-add' -> i32vec;
                                'f32-vec-add' -> f32vec;
                                _ -> f64vec
                            end,
                            V1 = xan_untyped_const_vec_info(al_nth(0, Args), Env),
                            V2 = xan_untyped_const_vec_info(al_nth(1, Args), Env),
                            case ((not (V1 =:= nil orelse V1 =:= [])) andalso (not (V2 =:= nil orelse V2 =:= [])) andalso (al_car(V1) =:= Want_1) andalso (al_car(V2) =:= Want_1) andalso (al_cdr(V1) == al_cdr(V2))) of
                                true -> V1;
                                false -> nil
                            end;
                            false -> case (((Hd =:= 'f32-vec-scale') orelse (Hd =:= 'f64-vec-scale')) andalso (xan_proper_list_len(Args) =:= 2)) of
                                true -> Want_2 = case (Hd =:= 'f32-vec-scale') of
                                    true -> f32vec;
                                    false -> f64vec
                                end,
                                Vi_1 = xan_untyped_const_vec_info(al_nth(0, Args), Env),
                                K = al_nth(1, Args),
                                case ((not (Vi_1 =:= nil orelse Vi_1 =:= [])) andalso (al_car(Vi_1) =:= Want_2) andalso al_truthy(xan_untyped_f64_lit_p(K))) of
                                    true -> Vi_1;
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
    end.

%% Require untyped match expressions to include at least one unguarded irrefutable catch-all clause.
xan_untyped_match_has_catchall_p(Cls, Vmap) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> nil;
        false ->
            Sr = xan_split_match_clause(al_car(Cls)),
            case (al_truthy(al_at(Sr, 0)) andalso (not al_truthy(al_at(Sr, 2))) andalso al_truthy(xan_pat_irrefutable_p(al_at(Sr, 1), Vmap))) of
                true -> true;
                false -> xan_untyped_match_has_catchall_p(al_cdr(Cls), Vmap)
            end
    end.

%% Run the fail-closed untyped safety whitelist across a sequence of expressions.
xan_untyped_safety_list(Xs, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [true];
        false -> xan_let_ok((r(xan_untyped_safety_expr(al_car(Xs), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx)))(), xan_untyped_safety_list(al_cdr(Xs), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx))
    end.

%% Audit untyped let/let*/par-let bindings while tracking statically known constant-vector lengths.
xan_untyped_safety_binds(Bs, Bvars, OutBvars, Env, OutEnv, SeqP, Tsigs, Vmap, Sopmap, Fnmap, Ctx) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [true | [OutBvars | OutEnv]];
        false ->
            B = al_car(Bs),
            Nm = al_car(B),
            Rhs = al_car(al_cdr(B)),
            CurBv = case al_truthy(SeqP) of
                true -> OutBvars;
                false -> Bvars
            end,
            CurEnv = case al_truthy(SeqP) of
                true -> OutEnv;
                false -> Env
            end,
            xan_let_ok((r(xan_untyped_safety_expr(Rhs, CurBv, CurEnv, Tsigs, Vmap, Sopmap, Fnmap, Ctx)))(), begin
    Vi = xan_untyped_const_vec_info(Rhs, CurEnv),
    Nbv = al_put(OutBvars, Nm, true),
    Nenv = case (not (Vi =:= nil orelse Vi =:= [])) of
        true -> al_put(OutEnv, Nm, Vi);
        false -> maps:remove(Nm, OutEnv)
    end,
    xan_untyped_safety_binds(al_cdr(Bs), Bvars, Nbv, Env, Nenv, SeqP, Tsigs, Vmap, Sopmap, Fnmap, Ctx)
end)
    end.

%% Strict fail-closed safety checker for untyped pure functions, rejecting trapping ops, recursion, and typed-callee calls.
xan_untyped_safety_expr(Expr, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx) ->
    case (is_number(Expr) orelse is_list(Expr) orelse (Expr =:= nil orelse Expr =:= []) orelse (Expr =:= true) orelse (is_tuple(Expr) andalso element(1, Expr) =:= al_vec)) of
        true -> [true];
        false -> case is_atom(Expr) of
            true -> case maps:is_key(Expr, Bvars) of
                true -> [true];
                false -> case maps:is_key(Expr, Vmap) of
                    true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": nullary/ADT constructor '" ++ al_str(Expr) ++ "' cannot be used bare in expression position")];
                    false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unbound or unverified symbol '" ++ al_str(Expr) ++ "'")]
                end
            end;
            false -> case (not (is_list(Expr) andalso Expr =/= [])) of
                true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unsupported literal value")];
                false -> case (not al_truthy(xan_proper_list_p(Expr))) of
                    true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": improper list expression")];
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    Alen = xan_proper_list_len(Args),
                    case ((Hd =:= quote) orelse (Hd =:= '__xa_vec_lit')) of
                        true -> [true];
                        false -> case (Hd =:= '__xan_float') of
                            true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unsupported float literal syntax in Alien")];
                            false -> case ((Hd =:= 'let') orelse (Hd =:= 'par-let') orelse (Hd =:= 'let*')) of
                                true -> xan_let_ok((br(xan_untyped_safety_binds(al_car(Args), Bvars, Bvars, Env, Env, (Hd =:= 'let*'), Tsigs, Vmap, Sopmap, Fnmap, Ctx)))(), xan_untyped_safety_list(al_cdr(Args), al_car(br), al_cdr(br), Tsigs, Vmap, Sopmap, Fnmap, Ctx));
                                false -> case ((Hd =:= bind) orelse (Hd =:= 'mv-let')) of
                                    true -> Vars = al_car(Args),
                                    Prod = al_car(al_cdr(Args)),
                                    Body = al_cdr(al_cdr(Args)),
                                    case (not ((is_list(Prod) andalso Prod =/= []) andalso (al_car(Prod) =:= values) andalso al_truthy(xan_proper_list_p(Prod)) andalso al_truthy(xan_proper_list_p(Vars)) andalso (xan_proper_list_len(Vars) =:= xan_proper_list_len(al_cdr(Prod))))) of
                                        true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": " ++ al_str(Hd) ++ " requires (values ...) producer with matching arity")];
                                        false -> xan_let_ok((pr(xan_untyped_safety_list(al_cdr(Prod), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx)))(), xan_untyped_safety_list(Body, xan_mod_bind_syms(Vars, Bvars), xan_del_syms(Vars, Env), Tsigs, Vmap, Sopmap, Fnmap, Ctx))
                                    end;
                                    false -> case ((Hd =:= 'if') andalso ((Alen =:= 2) orelse (Alen =:= 3))) of
                                        true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                        false -> case (((Hd =:= progn) orelse (Hd =:= 'with-arena')) andalso (Alen >= 1)) of
                                            true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                            false -> case ((Hd =:= 'and') orelse (Hd =:= 'or')) of
                                                true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                false -> case ((Hd =:= 'not') andalso (Alen =:= 1)) of
                                                    true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                    false -> case (Hd =:= 'cond') of
                                                        true -> xan_untyped_safety_cond(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                        false -> case ((Hd =:= 'case') andalso (Alen >= 2)) of
                                                            true -> xan_let_ok((ccr(xan_case_validate_clauses(al_cdr(Args), nil)))(sr(xan_untyped_safety_expr(al_car(Args), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx))), xan_untyped_safety_case(al_cdr(Args), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx));
                                                            false -> case ((Hd =:= match) andalso (Alen >= 2)) of
                                                                true -> case (not al_truthy(xan_untyped_match_has_catchall_p(al_cdr(Args), Vmap))) of
                                                                    true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": match requires an unconditional wildcard/variable catch-all clause")];
                                                                    false -> xan_let_ok((sr(xan_untyped_safety_expr(al_car(Args), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx)))(), xan_untyped_safety_match(al_cdr(Args), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx))
                                                                end;
                                                                false -> case maps:is_key(Hd, Tsigs) of
                                                                    true -> Sig = maps:get(Hd, Tsigs, nil),
                                                                    case (al_null(al_at(Sig, 0)) andalso al_null(al_at(Sig, 3)) andalso al_null(al_at(Sig, 8)) andalso (Alen =:= 0)) of
                                                                        true -> [true];
                                                                        false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": cannot call typed/contracted function '" ++ al_str(Hd) ++ "' from untyped function (add type annotations to caller)")]
                                                                    end;
                                                                    false -> case (((Hd =:= null) orelse (Hd =:= pairp) orelse (Hd =:= numberp) orelse (Hd =:= stringp) orelse (Hd =:= symbolp) orelse (Hd =:= vecp) orelse (Hd =:= pvecp) orelse (Hd =:= mapp) orelse (Hd =:= 'i64-vecp') orelse (Hd =:= 'f64-vecp') orelse (Hd =:= 'f32-vecp') orelse (Hd =:= 'i32-vecp') orelse (Hd =:= 'u8-vecp') orelse (Hd =:= str)) andalso (Alen =:= 1)) of
                                                                        true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                        false -> case (((Hd =:= equal) orelse (Hd =:= cons)) andalso (Alen =:= 2)) of
                                                                            true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                            false -> case ((Hd =:= list) orelse (Hd =:= vec)) of
                                                                                true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                false -> case ((Hd =:= map) andalso (al_mod(Alen, 2) == 0)) of
                                                                                    true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                    false -> case (((Hd =:= 'make-map') orelse (Hd =:= 'pvec-empty')) andalso (Alen =:= 0)) of
                                                                                        true -> [true];
                                                                                        false -> case ((Hd =:= f64) andalso (Alen =:= 1) andalso is_number(al_car(Args))) of
                                                                                            true -> [true];
                                                                                            false -> case ((Hd =:= 'fx+') orelse (Hd =:= 'fx-') orelse (Hd =:= 'fx*') orelse (Hd =:= 'fx/') orelse (Hd =:= fxmod) orelse (Hd =:= 'fx<') orelse (Hd =:= 'fx<=') orelse (Hd =:= 'fx>') orelse (Hd =:= 'fx>=') orelse (Hd =:= 'fx=') orelse (Hd =:= fxand) orelse (Hd =:= fxor) orelse (Hd =:= fxxor) orelse (Hd =:= fxshl) orelse (Hd =:= fxshr)) of
                                                                                                true -> case al_truthy(xan_untyped_fx_const_ok_p(Hd, Args)) of
                                                                                                    true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                    false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable fixnum bounds/overflow in (" ++ al_str(Hd) ++ " ...)")]
                                                                                                end;
                                                                                                false -> case ((Hd =:= '+') orelse (Hd =:= '-') orelse (Hd =:= '*') orelse (Hd =:= '/') orelse (Hd =:= mod)) of
                                                                                                    true -> case al_truthy(xan_untyped_int_const_expr_p(Expr)) of
                                                                                                        true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                        false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable integer operands/divisor in (" ++ al_str(Hd) ++ " ...)")]
                                                                                                    end;
                                                                                                    false -> case ((Hd =:= '<') orelse (Hd =:= '<=') orelse (Hd =:= '>') orelse (Hd =:= '>=') orelse (Hd =:= '=')) of
                                                                                                        true -> case ((Alen =:= 2) andalso al_truthy(xan_untyped_int_const_list_p(Args))) of
                                                                                                            true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                            false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable integer comparison in (" ++ al_str(Hd) ++ " ...)")]
                                                                                                        end;
                                                                                                        false -> case ((Hd =:= eq) andalso (Alen =:= 2)) of
                                                                                                            true -> A = al_nth(0, Args),
                                                                                                            B = al_nth(1, Args),
                                                                                                            case (((is_list(A) andalso A =/= []) andalso (al_car(A) =:= quote) andalso is_atom(al_car(al_cdr(A)))) orelse ((is_list(B) andalso B =/= []) andalso (al_car(B) =:= quote) andalso is_atom(al_car(al_cdr(B)))) orelse (A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= []) orelse (A =:= true) orelse (B =:= true) orelse al_truthy(xan_untyped_is_fx_lit(A)) orelse al_truthy(xan_untyped_is_fx_lit(B))) of
                                                                                                                true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": eq on potentially heap/bigint values")]
                                                                                                            end;
                                                                                                            false -> case ((Hd =:= 'i64-vec-make') orelse (Hd =:= 'i32-vec-make') orelse (Hd =:= 'u8-vec-make') orelse (Hd =:= 'f32-vec-make') orelse (Hd =:= 'f64-vec-make')) of
                                                                                                                true -> Vt = case Hd of
                                                                                                                    'i64-vec-make' -> i64vec;
                                                                                                                    'i32-vec-make' -> i32vec;
                                                                                                                    'u8-vec-make' -> u8vec;
                                                                                                                    'f32-vec-make' -> f32vec;
                                                                                                                    _ -> f64vec
                                                                                                                end,
                                                                                                                case ((Alen =:= 2) andalso is_number(al_nth(0, Args)) andalso (al_nth(0, Args) >= 0) andalso (al_nth(0, Args) =< xan_vc_vec_cap_for(Vt)) andalso al_truthy(xan_untyped_elem_const_ok_p(Vt, al_nth(1, Args)))) of
                                                                                                                    true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                    false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable cap/element domain in " ++ al_str(Hd))]
                                                                                                                end;
                                                                                                                false -> case ((Hd =:= 'i64-vec-from-list') orelse (Hd =:= 'i32-vec-from-list') orelse (Hd =:= 'u8-vec-from-list') orelse (Hd =:= 'f32-vec-from-list') orelse (Hd =:= 'f64-vec-from-list')) of
                                                                                                                    true -> case (not al_null(xan_untyped_const_vec_info(Expr, Env))) of
                                                                                                                        true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                        false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable literal list/domain in " ++ al_str(Hd))]
                                                                                                                    end;
                                                                                                                    false -> case ((Hd =:= 'i64-vec-len') orelse (Hd =:= 'i32-vec-len') orelse (Hd =:= 'u8-vec-len') orelse (Hd =:= 'f32-vec-len') orelse (Hd =:= 'f64-vec-len') orelse (Hd =:= 'i64-vec-sum') orelse (Hd =:= 'i32-vec-sum') orelse (Hd =:= 'u8-vec-sum') orelse (Hd =:= 'f32-vec-sum') orelse (Hd =:= 'f64-vec-sum')) of
                                                                                                                        true -> Want = case Hd of
                                                                                                                            AlCase_1 when AlCase_1 =:= 'i64-vec-len'; AlCase_1 =:= 'i64-vec-sum' -> i64vec;
                                                                                                                            AlCase_2 when AlCase_2 =:= 'i32-vec-len'; AlCase_2 =:= 'i32-vec-sum' -> i32vec;
                                                                                                                            AlCase_3 when AlCase_3 =:= 'u8-vec-len'; AlCase_3 =:= 'u8-vec-sum' -> u8vec;
                                                                                                                            AlCase_4 when AlCase_4 =:= 'f32-vec-len'; AlCase_4 =:= 'f32-vec-sum' -> f32vec;
                                                                                                                            _ -> f64vec
                                                                                                                        end,
                                                                                                                        Vi = case (Alen =:= 1) of
                                                                                                                            true -> xan_untyped_const_vec_info(al_nth(0, Args), Env);
                                                                                                                            false -> nil
                                                                                                                        end,
                                                                                                                        case ((not (Vi =:= nil orelse Vi =:= [])) andalso (al_car(Vi) =:= Want)) of
                                                                                                                            true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                            false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable vector type in " ++ al_str(Hd))]
                                                                                                                        end;
                                                                                                                        false -> case ((Hd =:= 'i64-vec-ref') orelse (Hd =:= 'i32-vec-ref') orelse (Hd =:= 'u8-vec-ref') orelse (Hd =:= 'f32-vec-ref') orelse (Hd =:= 'f64-vec-ref')) of
                                                                                                                            true -> Want_1 = case Hd of
                                                                                                                                'i64-vec-ref' -> i64vec;
                                                                                                                                'i32-vec-ref' -> i32vec;
                                                                                                                                'u8-vec-ref' -> u8vec;
                                                                                                                                'f32-vec-ref' -> f32vec;
                                                                                                                                _ -> f64vec
                                                                                                                            end,
                                                                                                                            Vi_1 = case (Alen =:= 2) of
                                                                                                                                true -> xan_untyped_const_vec_info(al_nth(0, Args), Env);
                                                                                                                                false -> nil
                                                                                                                            end,
                                                                                                                            Idx = case (Alen =:= 2) of
                                                                                                                                true -> al_nth(1, Args);
                                                                                                                                false -> nil
                                                                                                                            end,
                                                                                                                            case ((not (Vi_1 =:= nil orelse Vi_1 =:= [])) andalso (al_car(Vi_1) =:= Want_1) andalso is_number(Idx) andalso (Idx >= 0) andalso (Idx < al_cdr(Vi_1))) of
                                                                                                                                true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                                false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable kind/bounds in " ++ al_str(Hd))]
                                                                                                                            end;
                                                                                                                            false -> case ((Hd =:= 'i64-vec-set') orelse (Hd =:= 'i32-vec-set') orelse (Hd =:= 'u8-vec-set') orelse (Hd =:= 'f32-vec-set') orelse (Hd =:= 'f64-vec-set')) of
                                                                                                                                true -> Want_2 = case Hd of
                                                                                                                                    'i64-vec-set' -> i64vec;
                                                                                                                                    'i32-vec-set' -> i32vec;
                                                                                                                                    'u8-vec-set' -> u8vec;
                                                                                                                                    'f32-vec-set' -> f32vec;
                                                                                                                                    _ -> f64vec
                                                                                                                                end,
                                                                                                                                Vi_2 = case (Alen =:= 3) of
                                                                                                                                    true -> xan_untyped_const_vec_info(al_nth(0, Args), Env);
                                                                                                                                    false -> nil
                                                                                                                                end,
                                                                                                                                Idx_1 = case (Alen =:= 3) of
                                                                                                                                    true -> al_nth(1, Args);
                                                                                                                                    false -> nil
                                                                                                                                end,
                                                                                                                                Val = case (Alen =:= 3) of
                                                                                                                                    true -> al_nth(2, Args);
                                                                                                                                    false -> nil
                                                                                                                                end,
                                                                                                                                case ((not (Vi_2 =:= nil orelse Vi_2 =:= [])) andalso (al_car(Vi_2) =:= Want_2) andalso is_number(Idx_1) andalso (Idx_1 >= 0) andalso (Idx_1 < al_cdr(Vi_2)) andalso al_truthy(xan_untyped_elem_const_ok_p(Want_2, Val))) of
                                                                                                                                    true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                                    false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable kind/bounds/domain in " ++ al_str(Hd))]
                                                                                                                                end;
                                                                                                                                false -> case ((Hd =:= 'i32-vec-add') orelse (Hd =:= 'f32-vec-add') orelse (Hd =:= 'f64-vec-add') orelse (Hd =:= 'i32-vec-dot') orelse (Hd =:= 'f32-vec-dot') orelse (Hd =:= 'f64-vec-dot')) of
                                                                                                                                    true -> Want_3 = case Hd of
                                                                                                                                        AlCase_5 when AlCase_5 =:= 'i32-vec-add'; AlCase_5 =:= 'i32-vec-dot' -> i32vec;
                                                                                                                                        AlCase_6 when AlCase_6 =:= 'f32-vec-add'; AlCase_6 =:= 'f32-vec-dot' -> f32vec;
                                                                                                                                        _ -> f64vec
                                                                                                                                    end,
                                                                                                                                    V1 = case (Alen =:= 2) of
                                                                                                                                        true -> xan_untyped_const_vec_info(al_nth(0, Args), Env);
                                                                                                                                        false -> nil
                                                                                                                                    end,
                                                                                                                                    V2 = case (Alen =:= 2) of
                                                                                                                                        true -> xan_untyped_const_vec_info(al_nth(1, Args), Env);
                                                                                                                                        false -> nil
                                                                                                                                    end,
                                                                                                                                    case ((not (V1 =:= nil orelse V1 =:= [])) andalso (not (V2 =:= nil orelse V2 =:= [])) andalso (al_car(V1) =:= Want_3) andalso (al_car(V2) =:= Want_3) andalso (al_cdr(V1) == al_cdr(V2))) of
                                                                                                                                        true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                                        false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable kind/equal lengths in " ++ al_str(Hd))]
                                                                                                                                    end;
                                                                                                                                    false -> case ((Hd =:= 'f32-vec-scale') orelse (Hd =:= 'f64-vec-scale')) of
                                                                                                                                        true -> Want_4 = case (Hd =:= 'f32-vec-scale') of
                                                                                                                                            true -> f32vec;
                                                                                                                                            false -> f64vec
                                                                                                                                        end,
                                                                                                                                        Vi_3 = case (Alen =:= 2) of
                                                                                                                                            true -> xan_untyped_const_vec_info(al_nth(0, Args), Env);
                                                                                                                                            false -> nil
                                                                                                                                        end,
                                                                                                                                        K = case (Alen =:= 2) of
                                                                                                                                            true -> al_nth(1, Args);
                                                                                                                                            false -> nil
                                                                                                                                        end,
                                                                                                                                        case ((not (Vi_3 =:= nil orelse Vi_3 =:= [])) andalso (al_car(Vi_3) =:= Want_4) andalso al_truthy(xan_untyped_f64_lit_p(K))) of
                                                                                                                                            true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                                            false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable kind/float scalar in " ++ al_str(Hd))]
                                                                                                                                        end;
                                                                                                                                        false -> case (Hd =:= 'u8-vec-find') of
                                                                                                                                            true -> Vi_4 = case (Alen =:= 3) of
                                                                                                                                                true -> xan_untyped_const_vec_info(al_nth(0, Args), Env);
                                                                                                                                                false -> nil
                                                                                                                                            end,
                                                                                                                                            B_1 = case (Alen =:= 3) of
                                                                                                                                                true -> al_nth(1, Args);
                                                                                                                                                false -> nil
                                                                                                                                            end,
                                                                                                                                            S = case (Alen =:= 3) of
                                                                                                                                                true -> al_nth(2, Args);
                                                                                                                                                false -> nil
                                                                                                                                            end,
                                                                                                                                            case ((not (Vi_4 =:= nil orelse Vi_4 =:= [])) andalso (al_car(Vi_4) =:= u8vec) andalso is_number(B_1) andalso (B_1 >= 0) andalso (B_1 =< 255) andalso is_number(S) andalso (S >= 0) andalso (S =< al_cdr(Vi_4))) of
                                                                                                                                                true -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
                                                                                                                                                false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unprovable kind/bounds in u8-vec-find")]
                                                                                                                                            end;
                                                                                                                                            false -> case al_truthy(xan_is_typed_vec_op_p(Hd)) of
                                                                                                                                                true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unverified typed vector op " ++ al_str(Hd))];
                                                                                                                                                false -> case (maps:is_key(Hd, Fnmap) andalso (not maps:is_key(Hd, Tsigs)) andalso (not maps:is_key(Hd, Sopmap)) andalso (not maps:is_key(Hd, Vmap))) of
                                                                                                                                                    true -> Fd = maps:get(Hd, Fnmap, nil),
                                                                                                                                                    WantN = xan_proper_list_len(al_at(Fd, 1)),
                                                                                                                                                    case (not (Alen =:= WantN)) of
                                                                                                                                                        true -> [nil | ("Safety error in untyped " ++ Ctx ++ ": arity mismatch calling " ++ al_str(Hd))];
                                                                                                                                                        false -> xan_untyped_safety_list(Args, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx)
                                                                                                                                                    end;
                                                                                                                                                    false -> [nil | ("Safety error in untyped " ++ Ctx ++ ": unverified or potentially trapping op (" ++ al_str(Hd) ++ " ...) requires type annotations")]
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Audit all cond clauses under the untyped safety whitelist.
xan_untyped_safety_cond(Cls, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false -> xan_let_ok((r(xan_untyped_safety_list(al_car(Cls), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx)))(), xan_untyped_safety_cond(al_cdr(Cls), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx))
    end.

%% Audit all case branch bodies under the untyped safety whitelist.
xan_untyped_safety_case(Cls, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false -> xan_let_ok((r(xan_untyped_safety_list(al_cdr(al_car(Cls)), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx)))(), xan_untyped_safety_case(al_cdr(Cls), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx))
    end.

%% Audit match :when guards and bodies under the untyped safety whitelist while tracking shadowed pattern variables.
xan_untyped_safety_match(Cls, Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true];
        false ->
            Sr = xan_split_match_clause(al_car(Cls)),
            Pvars = xan_pat_var_list(al_at(Sr, 1), Vmap, nil),
            Bv1 = xan_mod_bind_syms(Pvars, Bvars),
            Env1 = xan_del_syms(Pvars, Env),
            xan_let_ok((gr(case al_truthy(al_at(Sr, 2)) of
    true -> xan_untyped_safety_expr(al_at(Sr, 3), Bv1, Env1, Tsigs, Vmap, Sopmap, Fnmap, Ctx);
    false -> [true]
end))(br(xan_untyped_safety_list(al_at(Sr, 4), Bv1, Env1, Tsigs, Vmap, Sopmap, Fnmap, Ctx))), xan_untyped_safety_match(al_cdr(Cls), Bvars, Env, Tsigs, Vmap, Sopmap, Fnmap, Ctx))
    end.

%% Verify a law / bidi-law / verify-theorem
xan_vc_verify_law(LawForm, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap) ->
    Lnm = al_nth(1, LawForm),
    Lvars = al_nth(2, LawForm),
    Lhs = al_nth(3, LawForm),
    Rhs = al_nth(4, LawForm),
    case al_truthy(xan_k_check_poly_law(Lvars, Lhs, Rhs)) of
        true -> [true | [1 | 1]];
        false ->
            Pkinds = xan_repeat_kind(xan_proper_list_len(Lvars), int, nil),
            St0 = xan_st_init(),
            Pv = xan_vc_alloc_params(Lvars, Pkinds, 0, St0, #{}, nil, nil, nil),
            St1 = al_at(Pv, 0),
            Env0 = al_at(Pv, 1),
            G0 = al_vec([Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, nil, al_at(Pv, 2), nil, nil, 0, Sopmap]),
            xan_let_ok((sf(xan_vc_prove_pred([equal, Lhs, Rhs], Env0, St1, G0, ("law " ++ al_str(Lnm)))))(), [true | [al_at(sf, 6) | al_at(sf, 7)]])
    end.

%% Build a list repeating a single semantic kind n times (for universally quantified law variables).
xan_repeat_kind(N, K, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xan_repeat_kind(al_wrap((N - 1)), K, [K | Acc])
    end.

%% Return true if any element in a parameter-type list carries an explicit type annotation.
xan_has_any_nonnull_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (not al_null(al_car(Xs))) of
            true -> true;
            false -> xan_has_any_nonnull_p(al_cdr(Xs))
        end
    end.

%% Bind a function's explicit type parameters to distinct opaque (tparam . sym) kinds for parametric verification.
xan_bind_fn_tparams(Tps, M) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> M;
        false -> xan_bind_fn_tparams(al_cdr(Tps), al_put(M, al_car(Tps), [tparam | al_car(Tps)]))
    end.

%% Resolve every parameter type annotation in a typed signature under a type-parameter binding map.
xan_typed_param_kinds_in(Ptypes, Smap, Dmap, TpBind, Acc) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> [true | lists:reverse(Acc)];
        false ->
            K = xan_type_kind(al_car(Ptypes), Smap, Dmap, TpBind),
            case (K =:= nil orelse K =:= []) of
                true -> [nil];
                false -> xan_typed_param_kinds_in(al_cdr(Ptypes), Smap, Dmap, TpBind, [K | Acc])
            end
    end.

%% Build typed signatures table for all fully-typed pure defuns (reject partially-typed signatures!)
xan_try_build_tsig(D, Smap, Dmap, Recursion) ->
    Nm = al_at(D, 0),
    Pnames = al_at(D, 1),
    Ptypes = al_at(D, 2),
    RetTy = al_at(D, 3),
    CapMode = al_at(D, 4),
    Reqs = al_at(D, 6),
    Ens = al_at(D, 7),
    Decs = al_at(D, 8),
    FnTps = al_at(D, 10),
    HasC = ((not (Reqs =:= nil orelse Reqs =:= [])) orelse (not (Ens =:= nil orelse Ens =:= [])) orelse (not (Decs =:= nil orelse Decs =:= []))),
    HasT = case (not (RetTy =:= nil orelse RetTy =:= [])) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xan_has_any_nonnull_p(Ptypes) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (not (FnTps =:= nil orelse FnTps =:= [])) end end,
    case ((CapMode =:= effect) orelse (not (al_truthy(HasC) orelse al_truthy(HasT)))) of
        true -> [true];
        false ->
            TpBind = case (FnTps =:= nil orelse FnTps =:= []) of
                true -> nil;
                false -> xan_bind_fn_tparams(FnTps, #{})
            end,
            RetK = case (RetTy =:= nil orelse RetTy =:= []) of
                true -> nil;
                false -> xan_type_kind(RetTy, Smap, Dmap, TpBind)
            end,
            Pkr = xan_typed_param_kinds_in(Ptypes, Smap, Dmap, TpBind, nil),
            case ((RetK =:= nil orelse RetK =:= []) orelse al_null(al_car(Pkr))) of
                true -> [nil | ("Verification error in " ++ al_str(Nm) ++ ": cannot verify contract or partially-typed/unmodeled signature")];
                false ->
                    Kind = maps:get(Nm, Recursion, nil),
                    [true | al_vec([Pnames, al_cdr(Pkr), RetK, Reqs, Ens, Decs, ((Kind =:= self) orelse (Kind =:= mutual)), (Kind =:= mutual), FnTps, Ptypes, RetTy])]
            end
    end.

%% Build the verified typed-signature table for all fully-typed pure defuns, rejecting partially-typed signatures.
xan_build_tsigs(Defuns, Smap, Dmap, Recursion, Tsigs) ->
    case (Defuns =:= nil orelse Defuns =:= []) of
        true -> [true | Tsigs];
        false ->
            D = al_car(Defuns),
            xan_let_ok((r(xan_try_build_tsig(D, Smap, Dmap, Recursion)))(), begin
    Tsigs1 = case (r =:= nil orelse r =:= []) of
        true -> Tsigs;
        false -> al_put(Tsigs, al_at(D, 0), r)
    end,
    xan_build_tsigs(al_cdr(Defuns), Smap, Dmap, Recursion, Tsigs1)
end)
    end.

%% Audit all pure defuns & laws for purity, caps, hygiene, and match exhaustiveness
xan_audit_all_defuns(Defuns, Allowed, Effects, Dmap, Smap, Vmap) ->
    case (Defuns =:= nil orelse Defuns =:= []) of
        true -> [true];
        false ->
            D = al_car(Defuns),
            Nm = al_at(D, 0),
            CapMode = al_at(D, 4),
            case (CapMode =:= effect) of
                true -> xan_audit_all_defuns(al_cdr(Defuns), Allowed, Effects, Dmap, Smap, Vmap);
                false ->
                    Bnd = xan_mod_bind_syms(al_at(D, 1), #{}),
                    Name = al_str(Nm),
                    Reqs = al_at(D, 6),
                    Ens = al_at(D, 7),
                    Decs = al_at(D, 8),
                    Empty = [true],
                    xan_let_ok((r1(case (Reqs =:= nil orelse Reqs =:= []) of
    true -> Empty;
    false -> xan_audit_expr_list(Reqs, Bnd, ("requires of " ++ Name), Allowed, Effects, Dmap, Smap, Vmap)
end))(r2(case (Ens =:= nil orelse Ens =:= []) of
    true -> Empty;
    false -> xan_audit_expr_list(Ens, al_put(Bnd, result, true), ("ensures of " ++ Name), Allowed, Effects, Dmap, Smap, Vmap)
end), r3(case (Decs =:= nil orelse Decs =:= []) of
    true -> Empty;
    false -> xan_audit_expr_list(Decs, Bnd, ("decreases of " ++ Name), Allowed, Effects, Dmap, Smap, Vmap)
end), r4(xan_audit_expr_list(al_at(D, 9), Bnd, Name, Allowed, Effects, Dmap, Smap, Vmap))), xan_audit_all_defuns(al_cdr(Defuns), Allowed, Effects, Dmap, Smap, Vmap))
            end
    end.

%% Audit all top-level law/bidi-law/verify-theorem forms for duplicate names, purity, and hygiene.
xan_audit_all_laws(Laws, Allowed, Effects, Dmap, Smap, Vmap, Seen) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> [true];
        false ->
            F = al_car(Laws),
            Name = al_nth(1, F),
            Lnm = al_str(Name),
            Bnd = xan_mod_bind_syms(al_nth(2, F), #{}),
            case maps:is_key(Name, Seen) of
                true -> [nil | ("Duplicate law name '" ++ Lnm ++ "'")];
                false -> xan_let_ok((r1(xan_audit_expr(al_nth(3, F), Bnd, ("law " ++ Lnm), Allowed, Effects, Dmap, Smap, Vmap)))(r2(xan_audit_expr(al_nth(4, F), Bnd, ("law " ++ Lnm), Allowed, Effects, Dmap, Smap, Vmap))), xan_audit_all_laws(al_cdr(Laws), Allowed, Effects, Dmap, Smap, Vmap, al_put(Seen, Name, true)))
            end
    end.

%% Verify every pure defun (full certifying VC verification for typed defuns; fail-closed whitelist for untyped).
xan_verify_all_defuns(Defuns, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, Recursion, Specs, Vcs, Certs) ->
    case (Defuns =:= nil orelse Defuns =:= []) of
        true -> [true | al_vec([Specs, Vcs, Certs])];
        false ->
            D = al_car(Defuns),
            Nm = al_at(D, 0),
            CapMode = al_at(D, 4),
            case (CapMode =:= effect) of
                true -> xan_verify_all_defuns(al_cdr(Defuns), Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, Recursion, Specs, Vcs, Certs);
                false -> case maps:is_key(Nm, Tsigs) of
                    true -> xan_let_ok((res(xan_vc_verify_typed_defun(D, maps:get(Nm, Tsigs, nil), Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap)))(), xan_verify_all_defuns(al_cdr(Defuns), Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, Recursion, case al_truthy(al_at(res, 0)) of
    true -> al_wrap((Specs + 1));
    false -> Specs
end, al_wrap((Vcs + al_at(res, 1))), al_wrap((Certs + al_at(res, 2)))));
                    false -> Known = maps:get(Nm, Recursion, nil),
                    Outgoing = case (Known =:= nil orelse Known =:= []) of
                        true -> maps:get(Nm, Cg, nil);
                        false -> nil
                    end,
                    DirectSelf = member(Nm, Outgoing),
                    Next = case ((Outgoing =:= nil orelse Outgoing =:= []) orelse al_truthy(DirectSelf)) of
                        true -> Recursion;
                        false -> xan_cg_scan_root(Nm, Outgoing, Cg, Recursion)
                    end,
                    Kind = case (Known =:= nil orelse Known =:= []) of
                        true -> maps:get(Nm, Next, nil);
                        false -> Known
                    end,
                    case (al_truthy(DirectSelf) orelse (Kind =:= self) orelse (Kind =:= mutual)) of
                        true -> [nil | ("Verification error in " ++ al_str(Nm) ++ ": recursive untyped pure function is not supported (add type annotations and decreases/ADT measure)")];
                        false ->
                            Bvars = xan_mod_bind_syms(al_at(D, 1), #{}),
                            xan_let_ok((sr(xan_untyped_safety_list(al_at(D, 9), Bvars, #{}, Tsigs, Vmap, Sopmap, Fnmap, al_str(Nm))))(), xan_verify_all_defuns(al_cdr(Defuns), Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, Next, Specs, Vcs, Certs))
                    end
                end
            end
    end.

%% Verify every law, bidi-law, and verify-theorem via kernel polynomial equality or certifying LIA/CC VCs.
xan_verify_all_laws(Laws, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, Lcnt, Vcs, Certs) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true -> [true | al_vec([Lcnt, Vcs, Certs])];
        false -> xan_let_ok((vr(xan_vc_verify_law(al_car(Laws), Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap)))(), xan_verify_all_laws(al_cdr(Laws), Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, al_wrap((Lcnt + 1)), al_wrap((Vcs + al_car(vr))), al_wrap((Certs + al_cdr(vr)))))
    end.

%% Normalize one struct/defstruct form's parenthesized field list `(struct S ((f T) ...))` (as emitted by the
%% `newtype` macro) into the flat `(struct S (f T) ...)` shape, mirroring the compiler's field-list reader.
xan_norm_struct_form(F) ->
    case ((is_list(F) andalso F =/= []) andalso ((al_car(F) =:= struct) orelse (al_car(F) =:= defstruct)) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))) andalso al_null(al_cdr(al_cdr(al_cdr(F))))) of
        true ->
            F0 = al_car(al_cdr(al_cdr(F))),
            case ((is_list(F0) andalso F0 =/= []) andalso al_truthy(xan_proper_list_p(F0)) andalso al_pairp(al_car(F0))) of
                true -> [al_car(F) | [al_car(al_cdr(F)) | F0]];
                false -> F
            end;
        false -> F
    end.

%% Apply xan-norm-struct-form to every top-level form and to every form directly inside a module body.
xan_norm_struct_forms(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            xan_norm_struct_forms(al_cdr(Forms), [case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= module) andalso al_pairp(al_cdr(F)) andalso al_truthy(xan_proper_list_p(F))) of
    true -> [module | [al_car(al_cdr(F)) | xan_norm_struct_forms(al_cdr(al_cdr(F)), nil)]];
    false -> xan_norm_struct_form(F)
end | Acc])
    end.

%% Compiler match semantics: a bare top-level `else` clause head is the non-binding catch-all, so it is rewritten to
%% `_` once up front and every later pattern pass treats any remaining `else` as an ordinary binder.
xan_mnorm_clauses(Cls, Racc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | lists:reverse(Racc)];
        false -> case (not (is_list(Cls) andalso Cls =/= [])) of
            true -> [true | xan_rev_append(Racc, Cls)];
            false -> case (al_pairp(al_car(Cls)) andalso is_atom(al_car(al_car(Cls))) andalso (not al_null(al_car(al_car(Cls)))) andalso (string:lowercase(al_str(al_car(al_car(Cls)))) =:= "else")) of
                true -> xan_mnorm_clauses(al_cdr(Cls), [['_' | al_cdr(al_car(Cls))] | Racc]);
                false -> xan_mnorm_clauses(al_cdr(Cls), [al_car(Cls) | Racc])
            end
        end
    end.

%% Normalizes the clause heads of one `match`/`recv-match` form.
xan_mnorm_match_form(E) ->
    case (al_car(E) =:= 'recv-match') of
        true -> xan_let_ok((ncls(xan_mnorm_clauses(al_cdr(E), nil)))(), [true | [al_car(E) | ncls]]);
        false -> case al_pairp(al_cdr(E)) of
            true -> xan_let_ok((ncls(xan_mnorm_clauses(al_cdr(al_cdr(E)), nil)))(), [true | [al_car(E) | [al_car(al_cdr(E)) | ncls]]]);
            false -> [true | E]
        end
    end.

%% Explicit-stack rewriter applying `xan-mnorm-match-form` to every `match`/`recv-match` in an expression tree;
%% quoted data is left untouched. Returns `(t . expr)`.
xan_mnorm_eval(E, Kstk) ->
    case ((not (is_list(E) andalso E =/= [])) orelse (not al_truthy(xan_proper_list_p(E))) orelse (al_car(E) =:= quote) orelse (al_car(E) =:= '__xa_vec_lit') orelse (al_car(E) =:= '__xan_float') orelse (al_car(E) =:= quasiquote)) of
        true -> xan_mnorm_cont([true | E], Kstk);
        false -> R = case ((al_car(E) =:= match) orelse (al_car(E) =:= 'recv-match')) of
            true -> xan_mnorm_match_form(E);
            false -> [true | E]
        end,
        case al_null(al_car(R)) of
            true -> R;
            false -> xan_mnorm_eval(al_car(al_cdr(R)), [al_vec([nil, al_cdr(al_cdr(R))]) | Kstk])
        end
    end.

%% Continuation step of `xan-mnorm-eval` rebuilding normalized lists bottom-up.
xan_mnorm_cont(Res, Kstk) ->
    case al_null(al_car(Res)) of
        true -> Res;
        false -> case (Kstk =:= nil orelse Kstk =:= []) of
            true -> Res;
            false -> Fr = al_car(Kstk),
            Done = [al_cdr(Res) | al_at(Fr, 0)],
            Todo = al_at(Fr, 1),
            case (Todo =:= nil orelse Todo =:= []) of
                true -> xan_mnorm_cont([true | lists:reverse(Done)], al_cdr(Kstk));
                false -> xan_mnorm_eval(al_car(Todo), [al_vec([Done, al_cdr(Todo)]) | al_cdr(Kstk)])
            end
        end
    end.

%% Prepare & audit parsed AST forms -> (cons t (vec smap dmap vmap defuns fnmap laws tsigs cg sopmap recursion)) | (cons nil err)
xan_prepare_forms(RawForms) ->
    xan_let_ok((nforms(xan_mnorm_eval(xan_norm_struct_forms(RawForms, nil), nil)))(flat(xan_flatten_modules(nforms)), forms(xan_expand_thread_forms(flat)), tav(xan_collect_type_arities(forms, #{}, #{}, nil, #{})), norm_amap(xan_validate_and_norm_aliases(al_at(tav, 2), al_at(tav, 0), al_at(tav, 1))), dv(xan_collect_decls(forms, al_at(tav, 0), 'norm-amap', #{}, nil, #{}, #{}, nil, #{}, nil, #{}, #{}, #{}))), begin
    Smap = al_at(dv, 0),
    Snames = al_at(dv, 1),
    Dmap = al_at(dv, 2),
    Vmap = al_at(dv, 3),
    Defuns = al_at(dv, 4),
    Fnmap = al_at(dv, 5),
    Laws = al_at(dv, 6),
    Effects = al_at(dv, 7),
    Allowed = al_at(dv, 8),
    xan_let_ok((a__a1(xan_audit_all_defuns(Defuns, Allowed, Effects, Dmap, Smap, Vmap)))(a__a2(xan_audit_all_laws(Laws, Allowed, Effects, Dmap, Smap, Vmap, #{}))), begin
    Cg = xan_build_cg(Defuns, Fnmap, #{}),
    Recursion = xan_cg_scan_typed(Defuns, Cg, #{}),
    xan_let_ok((tsigs(xan_build_tsigs(Defuns, Smap, Dmap, Recursion, #{})))(), [true | al_vec([Smap, Dmap, Vmap, Defuns, Fnmap, Laws, tsigs, Cg, xan_build_sopmap(Snames, Smap, #{}), Recursion])])
end)
end).

%% Master Verification Entrypoint for parsed AST forms
%% Returns (cons t (vec defun-cnt spec-cnt law-cnt vc-cnt cert-cnt)) | (cons nil err-msg)
xan_verify_forms(RawForms) ->
    xan_let_ok((p(xan_prepare_forms(RawForms)))(), begin
    Smap = al_at(p, 0),
    Dmap = al_at(p, 1),
    Vmap = al_at(p, 2),
    Defuns = al_at(p, 3),
    Fnmap = al_at(p, 4),
    Laws = al_at(p, 5),
    Tsigs = al_at(p, 6),
    Cg = al_at(p, 7),
    Sopmap = al_at(p, 8),
    xan_let_ok((vd(xan_verify_all_defuns(Defuns, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, al_at(p, 9), 0, 0, 0)))(vl(xan_verify_all_laws(Laws, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, 0, 0, 0))), [true | al_vec([xan_proper_list_len(Defuns), al_at(vd, 0), al_at(vl, 0), al_wrap((al_at(vd, 1) + al_at(vl, 1))), al_wrap((al_at(vd, 2) + al_at(vl, 2)))])])
end).

%% Parse an Alien source string with pure try-parse-lisp (failing closed on floats) and run full verification.
% -spec xan_verify_source(string()) -> xan_respair().
xan_verify_source(Src) ->
    xan_let_ok((forms(xan_parse_lisp(Src)))(), xan_verify_forms(forms)).

%% Kernel-Certified Optimizer Equivalence Verification (--equiv-orig <orig.aln> --file <opt.aln>)
%% Recursively normalize a list of subexpressions from fx ops to exact integer ring ops for equiv polynomial checking.
xan_strip_fx_poly_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xan_strip_fx_poly_list(al_cdr(Xs), [xan_strip_fx_poly(al_car(Xs)) | Acc])
    end.

%% Strip verified-safe fx+/fx-/fx*/fxshl into exact ring ops (+, -, *) for kernel polynomial equivalence fallback.
xan_strip_fx_poly(Expr) ->
    case (is_number(Expr) orelse is_atom(Expr)) of
        true -> Expr;
        false -> case ((is_list(Expr) andalso Expr =/= []) andalso al_truthy(xan_proper_list_p(Expr)) andalso is_atom(al_car(Expr))) of
            true -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case ((Hd =:= '+') orelse (Hd =:= 'fx+')) of
                true -> ['+' | xan_strip_fx_poly_list(Args, nil)];
                false -> case ((Hd =:= '-') orelse (Hd =:= 'fx-')) of
                    true -> ['-' | xan_strip_fx_poly_list(Args, nil)];
                    false -> case ((Hd =:= '*') orelse (Hd =:= 'fx*')) of
                        true -> ['*' | xan_strip_fx_poly_list(Args, nil)];
                        false -> case ((Hd =:= fxshl) andalso (xan_proper_list_len(Args) =:= 2) andalso is_number(al_nth(1, Args)) andalso (al_nth(1, Args) >= 0) andalso (al_nth(1, Args) =< 60)) of
                            true -> ['*', xan_strip_fx_poly(al_nth(0, Args)), xan_pow2_loop(al_nth(1, Args), 1)];
                            false -> Expr
                        end
                    end
                end
            end;
            false -> Expr
        end
    end.

%% Verify each optimized exit branch matches an original exit branch's type (an unvalidated result is re-checked by
%% the return guard), fix61 range, and certified value equality.
xan_vc_check_equiv_brs2(Id1, K1, Brs2, RetK, Smap, Dmap, Nm, PolyOk, VcAcc, CertAcc) ->
    case (Brs2 =:= nil orelse Brs2 =:= []) of
        true -> [true | [VcAcc | CertAcc]];
        false ->
            B2 = al_car(Brs2),
            Id2 = al_at(B2, 0),
            K2 = al_at(B2, 1),
            St2 = al_at(B2, 2),
            case (not (al_truthy(xan_kind_guard_compat_p(K2, RetK, nil)) andalso (al_truthy(xan_kind_compat_p(xan_strip_utd(K1), xan_strip_utd(K2))) orelse al_truthy(xan_kind_compat_p(xan_strip_utd(K2), xan_strip_utd(K1)))))) of
                true -> [nil | ("Equivalence failed in " ++ al_str(Nm) ++ ": optimized branch type mismatch")];
                false -> xan_let_ok((st2b(case (not (RetK =:= int)) of
    true -> [true | St2];
    false -> case al_truthy(xan_utd_p(K2)) of
        true -> [true | xan_st_assume_range(St2, Id2, xan_fx_min(), xan_fx_max())];
        false -> xan_vc_prove_range(St2, Id2, xan_fx_min(), xan_fx_max(), ("opt return i64 fix61 in " ++ al_str(Nm)))
    end
end))(), case (xan_strip_utd(K1) =:= int) of
    true -> Eqr = xan_vc_prove_int_eq(st2b, Id1, Id2, ("opt equivalence in " ++ al_str(Nm))),
    case al_truthy(al_car(Eqr)) of
        true -> Sf = al_cdr(Eqr),
        xan_vc_check_equiv_brs2(Id1, K1, al_cdr(Brs2), RetK, Smap, Dmap, Nm, PolyOk, al_wrap((VcAcc + al_at(Sf, 6))), al_wrap((CertAcc + al_at(Sf, 7))));
        false -> case al_truthy(PolyOk) of
            true -> xan_vc_check_equiv_brs2(Id1, K1, al_cdr(Brs2), RetK, Smap, Dmap, Nm, PolyOk, al_wrap((VcAcc + al_wrap((al_at(st2b, 6) + 1)))), al_wrap((CertAcc + al_wrap((al_at(st2b, 7) + 1)))));
            false -> Eqr
        end
    end;
    false -> case (Id1 =:= Id2) of
        true -> xan_vc_check_equiv_brs2(Id1, K1, al_cdr(Brs2), RetK, Smap, Dmap, Nm, PolyOk, al_wrap((VcAcc + al_wrap((al_at(st2b, 6) + 1)))), al_wrap((CertAcc + al_wrap((al_at(st2b, 7) + 1)))));
        false -> case al_truthy(xan_kind_decidable_eq_p(xan_strip_utd(K1), Smap, Dmap, #{})) of
            true -> Dr = xan_st_check_dead(xan_st_add_tne(st2b, Id1, Id2)),
            case (al_car(Dr) =:= dead) of
                true -> xan_vc_check_equiv_brs2(Id1, K1, al_cdr(Brs2), RetK, Smap, Dmap, Nm, PolyOk, al_wrap((VcAcc + al_wrap((al_at(st2b, 6) + 1)))), al_wrap((CertAcc + al_wrap((al_at(st2b, 7) + 1)))));
                false -> case (al_car(Dr) =:= 'kernel-err') of
                    true -> [nil | al_cdr(Dr)];
                    false -> [nil | ("Equivalence failed in " ++ al_str(Nm) ++ ": could not prove optimized value equals original")]
                end
            end;
            false -> [nil | ("Equivalence failed in " ++ al_str(Nm) ++ ": unmodeled float/opaque equivalence")]
        end
    end
end)
            end
    end.

%% For each original exit branch, symbolically run the optimized body in the same path state and prove value equality.
xan_vc_check_equiv_brs1(Brs1, Body2, Env0, GEq, RetK, Smap, Dmap, Nm, PolyOk, VcAcc, CertAcc) ->
    case (Brs1 =:= nil orelse Brs1 =:= []) of
        true -> [true | [VcAcc | CertAcc]];
        false ->
            B1 = al_car(Brs1),
            Id1 = al_at(B1, 0),
            K1 = al_at(B1, 1),
            St1 = al_at(B1, 2),
            case (not al_truthy(xan_kind_guard_compat_p(K1, RetK, nil))) of
                true -> [nil | ("Equivalence failed in " ++ al_str(Nm) ++ ": original branch type mismatch")];
                false ->
                    xan_let_ok((rrng(case (not (RetK =:= int)) of
    true -> [true | St1];
    false -> case al_truthy(xan_utd_p(K1)) of
        true -> [true | xan_st_assume_range(St1, Id1, xan_fx_min(), xan_fx_max())];
        false -> xan_vc_prove_range(St1, Id1, xan_fx_min(), xan_fx_max(), ("orig return i64 fix61 in " ++ al_str(Nm)))
    end
end))(br2(xan_vc_eval_progn(Body2, Env0, rrng, GEq, RetK)), er(xan_vc_check_equiv_brs2(Id1, K1, br2, RetK, Smap, Dmap, Nm, PolyOk, 0, 0))), xan_vc_check_equiv_brs1(al_cdr(Brs1), Body2, Env0, GEq, RetK, Smap, Dmap, Nm, PolyOk, al_wrap((VcAcc + al_car(er))), al_wrap((CertAcc + al_cdr(er)))))
            end
    end.

%% Prove behavioral equivalence between original and optimized function bodies across every requires entry state.
xan_vc_prove_equiv_on_sts(Body1, Body2, Env0, ReqSts, GEq, RetK, Smap, Dmap, Nm, PolyOk, VcAcc, CertAcc) ->
    case (ReqSts =:= nil orelse ReqSts =:= []) of
        true -> [true | [VcAcc | CertAcc]];
        false -> xan_let_ok((br1(xan_vc_eval_progn(Body1, Env0, al_car(ReqSts), GEq, RetK)))(er(xan_vc_check_equiv_brs1(br1, Body2, Env0, GEq, RetK, Smap, Dmap, Nm, PolyOk, 0, 0))), xan_vc_prove_equiv_on_sts(Body1, Body2, Env0, al_cdr(ReqSts), GEq, RetK, Smap, Dmap, Nm, PolyOk, al_wrap((VcAcc + al_car(er))), al_wrap((CertAcc + al_cdr(er)))))
    end.

%% Set up shared symbolic parameters and deterministic uninterpreted callees to prove one rewritten defun equivalent.
xan_vc_prove_defun_equiv(D1, D2, Sig, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap) ->
    Nm = al_at(D1, 0),
    Pnames = al_at(Sig, 0),
    Pkinds = al_at(Sig, 1),
    RetK = al_at(Sig, 2),
    Reqs = al_at(Sig, 3),
    Body1 = al_at(D1, 9),
    Body2 = al_at(D2, 9),
    PolyOk = case (RetK =:= int) of true -> case (is_list(Body1) andalso Body1 =/= []) of true -> case al_null(al_cdr(Body1)) of true -> case (is_list(Body2) andalso Body2 =/= []) of true -> case al_null(al_cdr(Body2)) of true -> xan_k_check_poly_law(Pnames, xan_strip_fx_poly(al_car(Body1)), xan_strip_fx_poly(al_car(Body2))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    St0 = xan_st_init(),
    Pv = xan_vc_alloc_params(Pnames, Pkinds, 0, St0, #{}, nil, nil, true),
    St1 = al_at(Pv, 0),
    Env0 = al_at(Pv, 1),
    Pids = al_at(Pv, 2),
    AdtPs = al_at(Pv, 3),
    GCt = al_vec([Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, nil, Pids, nil, AdtPs, 0, Sopmap]),
    GEq = al_vec([Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, nil, Pids, nil, AdtPs, 4, Sopmap]),
    xan_let_ok((req_sts(xan_vc_assume_preds(Reqs, Env0, [St1], GCt)))(), case ('req-sts' =:= nil orelse 'req-sts' =:= []) of
    true -> [nil | ("Equivalence error in " ++ al_str(Nm) ++ ": requires precondition is unsatisfiable")];
    false -> xan_vc_prove_equiv_on_sts(Body1, Body2, Env0, 'req-sts', GEq, RetK, Smap, Dmap, Nm, PolyOk, 0, 0)
end).

%% Verify that a function's name, parameters, types, capabilities, and contracts are unchanged by optimization.
xan_defun_sig_equal_p(D1, D2) ->
    ((al_at(D1, 0) =:= al_at(D2, 0)) andalso (al_at(D1, 1) =:= al_at(D2, 1)) andalso (al_at(D1, 2) =:= al_at(D2, 2)) andalso (al_at(D1, 3) =:= al_at(D2, 3)) andalso (al_at(D1, 4) =:= al_at(D2, 4)) andalso (al_at(D1, 5) =:= al_at(D2, 5)) andalso (al_at(D1, 6) =:= al_at(D2, 6)) andalso (al_at(D1, 7) =:= al_at(D2, 7)) andalso (al_at(D1, 8) =:= al_at(D2, 8)) andalso (al_at(D1, 10) =:= al_at(D2, 10))).

%% Check signature invariance on every defun and prove semantic equivalence for every defun whose body changed.
xan_verify_opt_equiv_defuns(Ds1, Ds2, P1, P2, RwCnt, VcAcc, CertAcc) ->
    case (Ds1 =:= nil orelse Ds1 =:= []) of
        true -> [true | al_vec([RwCnt, VcAcc, CertAcc])];
        false ->
            D1 = al_car(Ds1),
            D2 = al_car(Ds2),
            Nm = al_at(D1, 0),
            case (not al_truthy(xan_defun_sig_equal_p(D1, D2))) of
                true -> xan_err_cat("Equivalence failed: signature or contract changed for ", al_str(Nm));
                false -> case (al_at(D1, 9) =:= al_at(D2, 9)) of
                    true -> xan_verify_opt_equiv_defuns(al_cdr(Ds1), al_cdr(Ds2), P1, P2, RwCnt, VcAcc, CertAcc);
                    false -> Tsigs1 = al_at(P1, 6),
                    Tsigs2 = al_at(P2, 6),
                    case (al_at(D1, 4) =:= effect) of
                        true -> [nil | ("Equivalence failed in " ++ al_str(Nm) ++ ": cannot prove equivalence of modified effectful function")];
                        false -> case (not (maps:is_key(Nm, Tsigs1) andalso maps:is_key(Nm, Tsigs2))) of
                            true -> [nil | ("Equivalence failed in " ++ al_str(Nm) ++ ": cannot prove equivalence of modified untyped function")];
                            false -> xan_let_ok((eqr(xan_vc_prove_defun_equiv(D1, D2, maps:get(Nm, Tsigs1, nil), al_at(P1, 0), al_at(P1, 1), al_at(P1, 2), al_at(P1, 4), Tsigs1, al_at(P1, 7), al_at(P1, 8))))(), xan_verify_opt_equiv_defuns(al_cdr(Ds1), al_cdr(Ds2), P1, P2, al_wrap((RwCnt + 1)), al_wrap((VcAcc + al_car(eqr))), al_wrap((CertAcc + al_cdr(eqr)))))
                        end
                    end
                end
            end
    end.

%% Verify all defuns and laws in a prepared program AST so all callees are proven total and contract-sound.
xan_verify_prepared_prog(P) ->
    Smap = al_at(P, 0),
    Dmap = al_at(P, 1),
    Vmap = al_at(P, 2),
    Defuns = al_at(P, 3),
    Fnmap = al_at(P, 4),
    Laws = al_at(P, 5),
    Tsigs = al_at(P, 6),
    Cg = al_at(P, 7),
    Sopmap = al_at(P, 8),
    xan_let_ok((vdr(xan_verify_all_defuns(Defuns, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, al_at(P, 9), 0, 0, 0)))(), xan_verify_all_laws(Laws, Smap, Dmap, Vmap, Fnmap, Tsigs, Cg, Sopmap, 0, 0, 0)).

%% Master --equiv-orig driver: verify both original and optimized programs and certify equivalence of every rewrite.
% -spec xan_verify_opt_equiv(string(), string()) -> xan_respair().
xan_verify_opt_equiv(OrigSrc, OptSrc) ->
    xan_let_ok((pr1(xan_parse_lisp(OrigSrc)))(pr2(xan_parse_lisp(OptSrc)), p1r(xan_prepare_forms(pr1)), p2r(xan_prepare_forms(pr2))), begin
    P1 = p1r,
    P2 = p2r,
    Ds1 = al_at(P1, 3),
    Ds2 = al_at(P2, 3),
    case (not (al_at(P1, 0) =:= al_at(P2, 0))) of
        true -> [nil | "Equivalence failed: struct definitions differ between original and optimized"];
        false -> case (not (al_at(P1, 1) =:= al_at(P2, 1))) of
            true -> [nil | "Equivalence failed: data definitions differ between original and optimized"];
            false -> case (not (al_at(P1, 5) =:= al_at(P2, 5))) of
                true -> [nil | "Equivalence failed: law definitions differ between original and optimized"];
                false -> case (not (xan_proper_list_len(Ds1) =:= xan_proper_list_len(Ds2))) of
                    true -> [nil | "Equivalence failed: defun count differs between original and optimized"];
                    false -> xan_let_ok((vp1(xan_verify_prepared_prog(P1)))(vp2(xan_verify_prepared_prog(P2)), v(xan_verify_opt_equiv_defuns(Ds1, Ds2, P1, P2, 0, 0, 0))), [true | al_vec([xan_proper_list_len(Ds1), al_at(v, 0), al_at(v, 1), al_at(v, 2)])])
                end
            end
        end
    end
end).

%% Print a [PASS]/[FAIL] self-test result line and return its boolean outcome.
% !caps: !io
xan_st_report(Name, Pass, Detail) ->
    print((case al_truthy(Pass) of
    true -> "[PASS] ";
    false -> "[FAIL] "
end ++ Name ++ " -- " ++ Detail)),
    Pass.

%% Assert that every adversarial source program in a list is rejected by xan-verify-source.
% -spec xan_st_all_rejected(xan_strlist(), integer()) -> xan_respair().
xan_st_all_rejected(Srcs, Idx) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> [true | Idx];
        false ->
            R = xan_verify_source(al_car(Srcs)),
            case al_null(al_car(R)) of
                true -> xan_st_all_rejected(al_cdr(Srcs), al_wrap((Idx + 1)));
                false -> [nil | ("case #" ++ al_str(Idx) ++ " unexpectedly PASSED: " ++ al_car(Srcs))]
            end
    end.

%% Test 1: Independent Kernel Forgery Rejection (direct attacks on xan-k-check-*)
% !caps: !io
xan_st_kernel_forgeries() ->
    Terms0 = al_put(al_put(al_put(#{}, 0, al_vec([var, "x", int])), 1, al_vec([var, "y", int])), 2, al_vec([mul, 0, 1])),
    Terms1 = al_put(al_put(al_put(al_put(Terms0, 3, al_vec([var, "v", i64vec])), 4, al_vec([app, vlen, [3], int])), 5, al_vec([app, [vset | i64vec], [3, 0, 1], i64vec])), 6, al_vec([app, [vref | i64vec], [5, 0], int])),
    H0 = xan_lin_var_c(0, -1),
    H1 = xan_lin_var_c(1, -1),
    H2 = xan_lin_add(xan_lin_var(0), xan_lin_const(-10)),
    Hyps = [H0, H1, H2],
    A1 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [[comb, [[0 | -1], [2 | -1]]]], 3], 0),
    A2 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [[comb, [[0 | 0]]]], 3], 0),
    A3 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [[comb, [[99 | 1]]]], 3], 0),
    A4 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [['div', 0, 2]], 3], 0),
    A5 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [['div', 0, 0]], 3], 0),
    A6 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [['div', 0, -1]], 3], 0),
    A7 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, nil, 0], 0),
    A8 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [[mccormick, 0, 0, 1]], 3], 0),
    A9 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [['mul-sq', 2]], 3], 0),
    A10 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [split, xan_lin_var(3), 0, [cg, nil, 0], [cg, nil, 0]], 0),
    A11 = xan_k_check_refutation(Hyps, [[0 | 1]], nil, Terms1, ['teq-contra', 0, 1, [hyp]], 0),
    A12 = xan_k_check_teq(Hyps, nil, Terms1, ['vec-ref-set-same', [refl, 0], 4, [cg, nil, 0], [cg, nil, 0]], 6, 1, 0),
    A13 = xan_k_check_poly_law([x, y], ['+', ['*', x, y], 1], ['+', ['*', x, y], 2]),
    A14 = xan_k_check_poly_law([true], true, true),
    A15 = xan_k_check_poly_law([x, x], x, x),
    A16 = xan_k_check_poly_law([x], ['let', [['+', 99]], ['+', 1, 2]], 3),
    A17 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, nil, 100000000000000000000], 0),
    A18 = xan_k_check_refutation(Hyps, nil, nil, Terms1, [cg, [['div', 0, 2] | 99], 0], 0),
    Terms2 = al_put(al_put(al_put(al_put(Terms1, 7, al_vec([var, "f", float])), 8, al_vec([var, "fv", f32vec])), 9, al_vec([app, [vset | f32vec], [8, 0, 7], f32vec])), 10, al_vec([app, [vref | f32vec], [9, 0], float])),
    A19 = xan_k_check_teq(Hyps, nil, Terms2, ['eq-from-lin', [cg, nil, 0], [cg, nil, 0]], 0, 7, 0),
    A20 = xan_k_check_teq(Hyps, nil, Terms2, ['vec-ref-set-same', [refl, 0], 4, [cg, [[comb, [[0 | 1]]]], 3], [cg, [[comb, [[0 | 1]]]], 3]], 10, 7, 0),
    A21 = xan_k_check_refutation(nil, nil, [[0 | 1]], Terms1, ['teq-contra', 100000000000000000000, 1, [refl, 1]], 0),
    A22 = (not (xan_lin_coeff([[0 | 1]], 100000000000000000000) == 0)),
    A23 = al_null(xan_lin_merge_coeffs([[0 | 1]], [[100000000000000000000 | 1]], nil)),
    HOdd1 = xan_lin_add(xan_lin_var_c(0, 2), xan_lin_const(-1)),
    HOdd2 = xan_lin_add(xan_lin_var_c(0, -2), xan_lin_const(1)),
    ValidCg = xan_k_check_refutation([HOdd1, HOdd2], nil, nil, Terms1, [cg, [['div', 0, 2], ['div', 1, 2], [comb, [[2 | 1], [3 | 1]]]], 4], 0),
    ValidD3 = xan_k_check_poly_law([x, y], ['*', y, ['+', x, ['*', x, x]]], ['*', ['+', x, ['*', x, x]], y]),
    AllRej = case (A1 =:= nil orelse A1 =:= []) of true -> case (A2 =:= nil orelse A2 =:= []) of true -> case (A3 =:= nil orelse A3 =:= []) of true -> case (A4 =:= nil orelse A4 =:= []) of true -> case (A5 =:= nil orelse A5 =:= []) of true -> case (A6 =:= nil orelse A6 =:= []) of true -> case (A7 =:= nil orelse A7 =:= []) of true -> case (A8 =:= nil orelse A8 =:= []) of true -> case (A9 =:= nil orelse A9 =:= []) of true -> case (A10 =:= nil orelse A10 =:= []) of true -> case (A11 =:= nil orelse A11 =:= []) of true -> case (A12 =:= nil orelse A12 =:= []) of true -> case (A13 =:= nil orelse A13 =:= []) of true -> case (A14 =:= nil orelse A14 =:= []) of true -> case (A15 =:= nil orelse A15 =:= []) of true -> case (A16 =:= nil orelse A16 =:= []) of true -> case (A17 =:= nil orelse A17 =:= []) of true -> case (A18 =:= nil orelse A18 =:= []) of true -> case (A19 =:= nil orelse A19 =:= []) of true -> case (A20 =:= nil orelse A20 =:= []) of true -> case (A21 =:= nil orelse A21 =:= []) of true -> case (A22 =:= nil orelse A22 =:= []) of true -> case (A23 =:= nil orelse A23 =:= []) of true -> case al_truthy(ValidCg) of true -> ValidD3; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    xan_st_report("kernel-forgeries-rejected", AllRej, case al_truthy(AllRej) of
    true -> "rejected=23/23 valid_cg=t valid_deg3=t";
    false -> "a forged certificate was accepted or valid proof failed"
end).

%% Test 2: Contracts (clamp, abs, max2, half-nonneg, plet, vectors, lists, fdiv-neg, fxshl)
% !caps: !io
xan_st_contracts() ->
    Src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" ++ "  (requires (<= lo hi))\n" ++ "  (ensures (and (>= result lo) (<= result hi)))\n" ++ "  (if (< x lo) lo (if (> x hi) hi x)))\n" ++ "(def abs-val ((x i64)) -> i64\n" ++ "  (requires (> x -1152921504606846976))\n" ++ "  (ensures (>= result 0))\n" ++ "  (if (< x 0) (- 0 x) x))\n" ++ "(def max2 ((a i64) (b i64)) -> i64\n" ++ "  (ensures (and (>= result a) (>= result b)))\n" ++ "  (if (>= a b) a b))\n" ++ "(def half-nonneg ((n i64)) -> i64\n" ++ "  (requires (>= n 0))\n" ++ "  (ensures (>= result 0))\n" ++ "  (/ n 2))\n" ++ "(def div-neg-const () -> i64\n" ++ "  (ensures (and (= result -4) (= (mod 7 -2) -1)))\n" ++ "  (/ 7 -2))\n" ++ "(def plet-contract ((x i64)) -> i64\n" ++ "  (requires (< x 1152921504606846975))\n" ++ "  (ensures (= result (let ((x 1) (y x)) (+ x y))))\n" ++ "  (let ((x 1) (y x)) (+ x y)))\n" ++ "(def sum-empty ((v i64-vec)) -> i64\n" ++ "  (requires (= (i64-vec-len v) 0))\n" ++ "  (ensures (= result 0))\n" ++ "  (i64-vec-sum v))\n" ++ "(def u8-sum-ok ((v u8-vec)) -> i64\n" ++ "  (ensures (>= result 0))\n" ++ "  (u8-vec-sum v))\n" ++ "(def fxshl-ok ((x i64)) -> i64\n" ++ "  (requires (and (>= x -1000) (<= x 1000)))\n" ++ "  (ensures (= result (* x 4)))\n" ++ "  (fxshl x 2))\n" ++ "(def make-len ((n i64)) -> i64\n" ++ "  (requires (and (>= n 0) (<= n 33554432)))\n" ++ "  (ensures (= result n))\n" ++ "  (i64-vec-len (i64-vec-make n 7)))\n" ++ "(def wide-vec-len () -> i64\n" ++ "  (ensures (= result 1))\n" ++ "  (i64-vec-len (i64-vec-set (i64-vec-make 1 9223372036854775807) 0 -9223372036854775808)))\n" ++ "(def set-len ((v i64-vec) (i i64) (x i64)) -> i64\n" ++ "  (requires (and (>= i 0) (< i (i64-vec-len v)) (>= x -1000) (<= x 1000)))\n" ++ "  (ensures (= result (i64-vec-len v)))\n" ++ "  (i64-vec-len (i64-vec-set v i x)))\n" ++ "(def ref-set-same ((v i64-vec) (x i64)) -> i64\n" ++ "  (requires (and (> (i64-vec-len v) 0) (>= x -1000) (<= x 1000)))\n" ++ "  (ensures (= result x))\n" ++ "  (i64-vec-ref (i64-vec-set v 0 x) 0))\n" ++ "(def list-nonneg ((xs (list i64))) -> i64\n" ++ "  (ensures (>= result 0))\n" ++ "  (length xs))\n" ++ "(def list-empty-len ((xs (list i64))) -> i64\n" ++ "  (requires (null xs))\n" ++ "  (ensures (= result 0))\n" ++ "  (len xs))\n" ++ "(def safe-div-mod ((a i64) (d i64)) -> i64\n" ++ "  (requires (> d 0))\n" ++ "  (ensures (and (>= result 0) (< result d)))\n" ++ "  (mod a d))\n" ++ "(def thread-arith ((x i64)) -> i64\n" ++ "  (requires (and (>= x 0) (<= x 1000)))\n" ++ "  (ensures (= result (+ (* x 2) 2)))\n" ++ "  (->> x (+ 1) (* 2)))\n" ++ "(def thread-hygiene ((__th_1 i64)) -> i64\n" ++ "  (requires (and (>= __th_1 0) (<= __th_1 1000)))\n" ++ "  (ensures (= result (+ __th_1 3)))\n" ++ "  (->> __th_1 (+ 1) (+ 2)))\n" ++ "(def thread-inline-ref ((x i64 (and (->> x (<= 0)) (<= x 1000)))) -> (i64 (->> result (<= 2)))\n" ++ "  (->> x (+ 2)))\n" ++ "(def vec-lit-let () -> i64 (ensures (= result 1)) (let ((v #(1 2))) 1))\n" ++ "(def vec-lit-len () -> i64 (ensures (= result 2)) (len #(1 2)))\n" ++ "(def vec-lit-form-len () -> i64 (ensures (= result 2)) (len (__xa_vec_lit 1 \"a\")))\n" ++ "(def vec-lit-empty-len () -> i64 (ensures (= result 0)) (length #()))\n"),
    R = xan_verify_source(Src),
    xan_st_report("contracts-lia-vec-div", al_car(R), case al_truthy(al_car(R)) of
    true ->
        V = al_cdr(R),
        ("defuns=" ++ al_str(al_at(V, 0)) ++ " specs=" ++ al_str(al_at(V, 1)) ++ " vcs=" ++ al_str(al_at(V, 3)) ++ " kernel_certs=" ++ al_str(al_at(V, 4)));
    false -> al_cdr(R)
end).

%% Test 3: ADTs, Structural Induction, Recursive Decreases, Non-Linear McCormick & Lex Decreases
% !caps: !io
xan_st_rec_adt() ->
    Src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" ++ "(def eval-expr ((e Expr)) -> i64\n" ++ "  (ensures (and (>= result -1000000) (<= result 1000000)))\n" ++ "  (match e\n" ++ "    ((Lit n) (if (< n -1000000) -1000000 (if (> n 1000000) 1000000 n)))\n" ++ "    ((Add a b) (let ((s (+ (eval-expr a) (eval-expr b))))\n" ++ "                 (if (< s -1000000) -1000000 (if (> s 1000000) 1000000 s))))))\n" ++ "(def size-expr ((e Expr)) -> i64\n" ++ "  (ensures (and (>= result 1) (<= result 1000000)))\n" ++ "  (match e\n" ++ "    ((Lit _) 1)\n" ++ "    ((Add a b) (let ((s (+ 1 (+ (size-expr a) (size-expr b)))))\n" ++ "                 (if (> s 1000000) 1000000 s)))))\n" ++ "(def is-lit ((e Expr)) -> i64\n" ++ "  (match e ((Lit _) 1) (t 0)))\n" ++ "(def is-add ((e Expr)) -> i64\n" ++ "  (match e ((Add _ _) 1) (else 0)))\n" ++ "(def sum-to ((n i64)) -> i64\n" ++ "  (requires (and (>= n 0) (<= n 1000000)))\n" ++ "  (decreases n)\n" ++ "  (ensures (and (>= result 0) (<= result (* n 1000000))))\n" ++ "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" ++ "(def double-down ((n i64)) -> i64\n" ++ "  (requires (and (>= n 0) (<= n 1000000000)))\n" ++ "  (decreases n)\n" ++ "  (ensures (= result (* 2 n)))\n" ++ "  (if (<= n 0) 0 (+ 2 (double-down (- n 1)))))\n" ++ "(def fact ((n i64)) -> i64\n" ++ "  (requires (and (>= n 0) (<= n 20)))\n" ++ "  (decreases n)\n" ++ "  (ensures (and (>= result 1) (<= result 1000000000)))\n" ++ "  (if (<= n 0) 1 (let ((p (* n (fact (- n 1))))) (if (> p 1000000000) 1000000000 p))))\n" ++ "(def lex-down ((m i64) (n i64)) -> i64\n" ++ "  (requires (and (>= m 0) (>= n 0)))\n" ++ "  (decreases m n)\n" ++ "  (ensures (>= result 0))\n" ++ "  (if (= m 0)\n" ++ "    (if (= n 0) 0 (lex-down 0 (- n 1)))\n" ++ "    (if (= n 0) (lex-down (- m 1) 5) (lex-down m (- n 1)))))\n" ++ "(def sq-nonneg ((x i64)) -> i64\n" ++ "  (requires (and (>= x -100000000) (<= x 100000000)))\n" ++ "  (ensures (>= result 0))\n" ++ "  (* x x))\n" ++ "(data Nat (Z) (S (n Nat)))\n" ++ "(def nat-lex ((a Nat) (b Nat)) -> i64\n" ++ "  (ensures (and (>= result 0) (<= result 1000000)))\n" ++ "  (match a\n" ++ "    (Z (match b (Z 0) ((S b1) (let ((r (+ 1 (nat-lex (Z) b1)))) (if (> r 1000000) 1000000 r)))))\n" ++ "    ((S a1) (let ((r (+ 1 (nat-lex a1 (S b))))) (if (> r 1000000) 1000000 r)))))\n" ++ "(def nl-rsum14 ((v1 i64) (v2 i64) (v3 i64) (v4 i64) (v5 i64) (v6 i64) (v7 i64)\n" ++ "                (v8 i64) (v9 i64) (v10 i64) (v11 i64) (v12 i64) (v13 i64) (v14 i64)) -> i64\n" ++ "  (requires (and (>= v1 0) (>= v2 0) (>= v3 0) (>= v4 0) (>= v5 0) (>= v6 0) (>= v7 0)\n" ++ "                 (>= v8 0) (>= v9 0) (>= v10 0) (>= v11 0) (>= v12 0) (>= v13 0) (>= v14 0)\n" ++ "                 (<= (+ v1 (+ v2 (+ v3 (+ v4 (+ v5 (+ v6 (+ v7 (+ v8 (+ v9 (+ v10 (+ v11 (+ v12 (+ v13 v14))))))))))))) 5)))\n" ++ "  (ensures (<= (* v1 v2) 25))\n" ++ "  (* v1 v2))\n"),
    R = xan_verify_source(Src),
    BadRecs = ["(def buggy-rec ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (+ n (buggy-rec (- n 2)))))", "(def no-dec ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (no-dec (- n 1))))", "(def bad-lex ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (>= result 0)) (if (= m 0) 0 (bad-lex m (+ n 1))))", "(def mut-a ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-b (- n 1)))) (def mut-b ((n i64)) -> i64 (requires (>= n 0)) (ensures (>= result 0)) (if (= n 0) 0 (mut-a (- n 1))))", "(def mut-nc-a ((n i64)) -> i64 (mut-nc-b n)) (def mut-nc-b ((n i64)) -> i64 (mut-nc-a n))", "(data PN (PZ) (PS (n PN))) (def ping-pong ((a PN) (b PN)) -> i64 (ensures (= result 0)) (match a ((PS a1) (ping-pong a1 (PS b))) (PZ (match b ((PS b1) (ping-pong (PS a) b1)) (PZ 0)))))", "(def lex-leak ((m i64) (n i64)) -> i64 (requires (and (>= m 0) (>= n 0))) (decreases m n) (ensures (= result 999)) (if (= m 0) 999 (progn (lex-leak (- m 1) 5) 0)))", "(def self-req ((n i64)) -> i64 (requires (= (self-req n) 999)) (decreases n) (ensures (= result 999)) (if (= n 0) 0 (self-req (- n 1))))", "(def self-ens ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (and (>= result 0) (= (self-ens n) result))) (if (= n 0) 0 (self-ens (- n 1))))", "(def recf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (>= result 0)) (if (= n 0) 0 (recf (- n 1)))) (law recf (n) (recf n) 0)"],
    Br = xan_st_all_rejected(BadRecs, 0),
    Ok = case al_truthy(al_car(R)) of true -> al_car(Br); false -> nil end,
    xan_st_report("adt-rec-decreases-nonlinear", Ok, case al_truthy(Ok) of
    true -> V = al_cdr(R),
    ("specs=" ++ al_str(al_at(V, 1)) ++ " vcs=" ++ al_str(al_at(V, 3)) ++ " kernel_certs=" ++ al_str(al_at(V, 4)) ++ " bad_rec_rejected=" ++ al_str(al_cdr(Br)));
    false -> case al_null(al_car(R)) of
        true -> al_cdr(R);
        false -> al_cdr(Br)
    end
end).

%% A diamond into a singleton recursive component must keep its callers
%% acyclic. A cycle closed through a contract must still be rejected.
% !caps: !io
xan_st_call_graph() ->
    Diamond = xan_verify_source(("(def entry ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (if (= n 0) (left n) (right n)))\n" ++ "(def right ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n" ++ "(def left ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result 0)) (leaf n))\n" ++ "(def leaf ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (ensures (= result 0)) (if (= n 0) 0 (leaf (- n 1))))")),
    Mutual = xan_verify_source(("(def entry ((n i64)) -> i64 (requires (= (middle n) n)) n)\n" ++ "(def leaf ((n i64)) -> i64 (entry n))\n" ++ "(def middle ((n i64)) -> i64 (leaf n))")),
    Self = xan_verify_source("(def entry ((n i64)) -> i64 (decreases n) (ensures (= (entry n) result)) n)"),
    Untyped = xan_verify_source("(def first (n) (second n)) (def second (n) (first n))"),
    Direct = xan_verify_source("(def direct (n) (progn (next n) (direct n))) (def next (n) (leaf n)) (def leaf (n) n)"),
    Ok = case al_truthy(al_car(Diamond)) of true -> case (al_cdr(Diamond) =:= al_vec([4, 4, 0, 45, 32])) of true -> case (not al_truthy(al_car(Mutual))) of true -> case al_truthy(xan_str_contains_p(al_cdr(Mutual), "in entry: mutually recursive typed function")) of true -> case (not al_truthy(al_car(Self))) of true -> case al_truthy(xan_str_contains_p(al_cdr(Self), "inside requires/ensures/decreases")) of true -> case (not al_truthy(al_car(Untyped))) of true -> case al_truthy(xan_str_contains_p(al_cdr(Untyped), "in first: recursive untyped pure function")) of true -> case (not al_truthy(al_car(Direct))) of true -> xan_str_contains_p(al_cdr(Direct), "in direct: recursive untyped pure function"); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    xan_st_report("call-graph-recursion", Ok, case al_truthy(Ok) of
    true -> "diamond certified and typed contract cycles and untyped cycles rejected";
    false -> ("diamond=" ++ al_str(Diamond) ++ " mutual=" ++ al_str(Mutual) ++ " self=" ++ al_str(Self) ++ " untyped=" ++ al_str(Untyped) ++ " direct=" ++ al_str(Direct))
end).

%% Test 4: Modules, Generics, Inline Refinements, Laws, Guards, Or-Pats, Hygiene
% !caps: !io
xan_st_modules_laws_parity() ->
    Src = ("(module math\n" ++ "  (export Option None Some Result Ok Err Box make-Box Box-val add-pos)\n" ++ "  (data (Option a) (None) (Some (val a)))\n" ++ "  (data (Result o e) (Ok (val o)) (Err (msg e)))\n" ++ "  (struct (Box a) (val a))\n" ++ "  (def add-pos ((a i64 (and (> a 0) (< a 1000000000))) (b i64 (and (> b 0) (< b 1000000000)))) -> (i64 (> result 0))\n" ++ "    (+ a b))\n" ++ "  (def box-id ((b (Box i64))) -> (Box i64)\n" ++ "    (make-Box (Box-val b)))\n" ++ "  (law add-zero (x) (+ x 0) x)\n" ++ "  (law factor-dist (a b c) (+ (* a b) (* a c)) (* a (+ b c)))\n" ++ "  (law sq-expand (x) (* (+ x 1) (+ x 1)) (+ (* x x) (+ (* 2 x) 1)))\n" ++ "  (law deg3-comm (x y) (* y (+ x (* x x))) (* (+ x (* x x)) y))\n" ++ "  (law let-shadow (x) (let ((x (+ x 1))) x) (+ x 1)))\n" ++ "(module other (verify-theorem add-zero (x) (+ x 0) x))\n" ++ "(module a__b\n" ++ "  (export SBox make-SBox SBox-x mk-sbox OptD NoneD SomeD optd-or Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v)\n" ++ "  (struct SBox (x i64))\n" ++ "  (struct Sdu__t (v i64))\n" ++ "  (data OptD (NoneD) (SomeD (v i64)))\n" ++ "  (data Ddu (x__y (v i64)) (zdu))\n" ++ "  (def mk-sbox ((v i64 (> v 0))) -> (SBox (> (SBox-x result) 0)) (make-SBox v))\n" ++ "  (def optd-or ((o OptD) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" ++ "    (match o (NoneD d) ((SomeD n) (if (> n 0) n 0)))))\n" ++ "(import a__b :only (OptD NoneD SomeD Ddu x__y zdu Sdu__t make-Sdu__t Sdu__t-v))\n" ++ "(def use-optd ((o OptD)) -> (i64 (>= result 0))\n" ++ "  (match o (NoneD 0) ((SomeD n) (if (> n -1152921504606846976) (if (>= n 0) n (- 0 n)) 0))))\n" ++ "(def use-dunder-var ((d Ddu)) -> i64\n" ++ "  (ensures (>= result 0))\n" ++ "  (match d ((x__y v) (if (>= v 0) v 0)) (zdu 0)))\n" ++ "(def use-dunder-st ((v i64 (> v 0))) -> (Sdu__t (> (Sdu__t-v result) 0)) (make-Sdu__t v))\n" ++ "(module m_\n" ++ "  (export Ts make-Ts Ts-x)\n" ++ "  (struct Ts (x i64)))\n" ++ "(import m_ :only (Ts make-Ts Ts-x))\n" ++ "(def use-m-us ((v i64 (> v 0))) -> (Ts (> (Ts-x result) 0)) (make-Ts v))\n" ++ "(def list-cons-ok () -> (list i64)\n" ++ "  (ensures (= (len result) 2))\n" ++ "  (cons 1 (cons 2 nil)))\n" ++ "(module app\n" ++ "  (import math :as m :only (add-pos))\n" ++ "  (export bumped bumped-th)\n" ++ "  (def inc1 ((x i64 (and (>= x 0) (< x 999999999)))) -> (i64 (>= result 1)) (+ x 1))\n" ++ "  (def bumped ((x i64 (and (> x 0) (< x 999999999)))) -> (i64 (>= result 2))\n" ++ "    (m/add-pos x 1))\n" ++ "  (def bumped-th ((x i64 (and (> x 0) (< x 999999998)))) -> (i64 (>= result 3))\n" ++ "    (->> x inc1 (m/add-pos 1))))\n" ++ "(law thread-law (x) (->> x (+ 1) (* 2)) (+ (* 2 x) 2))\n" ++ "(import math)\n" ++ "(import app :only (bumped))\n" ++ "(def io-logger ((msg str)) -> i64 (!io !fs-ro) (print msg) 0)\n" ++ "(def opt-positive-or ((o (Option i64)) (d i64 (>= d 0))) -> (i64 (>= result 0))\n" ++ "  (match o (None d) ((Some n) :when (> n 0) n) ((Some _) 0)))\n" ++ "(def score-result ((opt (Option (Result i64 str)))) -> (i64 (>= result 0))\n" ++ "  (match opt\n" ++ "    (None 0)\n" ++ "    ((Some (Ok n)) :when (and (> n 10) (< n 1000000)) (* n 2))\n" ++ "    ((Some (Ok n)) :when (> n 0) n)\n" ++ "    ((Some (Ok _)) 0)\n" ++ "    ((Some (Err _msg)) 0)))\n" ++ "(def nested-res ((flag bool) (x i64)) -> (Option (Result i64 str))\n" ++ "  (if flag (Some (Ok x)) (None)))\n" ++ "(def when-fallthrough ((x i64)) -> (i64 (>= result 0))\n" ++ "  (match x (v :when (and (> v 10) (< v 1000000)) (* v 2)) (v :when (> v 0) v) (_ 0)))\n" ++ "(def when-or-test ((x i64)) -> (i64 (>= result 1))\n" ++ "  (match x ((or 1 2) :when (> x 0) (+ x 10)) (_ 1)))\n" ++ "(def caller-bumped ((n i64 (and (> n 0) (< n 999999999)))) -> (i64 (>= result 2)) (bumped n))\n" ++ "(struct Point (x i64) (y i64))\n" ++ "(def pt-pos ((x i64 (> x 0))) -> (Point (> (Point-x result) 0)) (make-Point x 0))\n" ++ "(def raw-i64-ok () -> Point (make-Point (+ 1152921504606846975 10) 0))\n" ++ "(def req-only ((x i64 (> x 0))) -> i64 x)\n" ++ "(def list-ne ((xs list)) -> (list (not (null result))) (requires (not (null xs))) xs)\n" ++ "(def i32-safe-add-len ((a i32-vec) (b i32-vec)) -> i64\n" ++ "  (requires (= (i32-vec-len a) (i32-vec-len b)) (> (i32-vec-len a) 0))\n" ++ "  (ensures (= result (i32-vec-len a)))\n" ++ "  (i32-vec-len (i32-vec-add a b)))\n" ++ "(def u8-safe-find ((v u8-vec) (s i64)) -> i64\n" ++ "  (requires (and (>= s 0) (<= s (u8-vec-len v))))\n" ++ "  (ensures (and (>= result -1) (< result (u8-vec-len v))))\n" ++ "  (u8-vec-find v 65 s))\n" ++ "(def f32-safe-add-len ((a f32-vec) (b f32-vec) (k f64)) -> i64\n" ++ "  (requires (= (f32-vec-len a) (f32-vec-len b)))\n" ++ "  (ensures (= result (f32-vec-len a)))\n" ++ "  (f32-vec-len (f32-vec-scale (f32-vec-add a b) k)))\n" ++ "(def req-pos ((x i64)) -> i64 (requires (and (> x 0) (< x 1000000000))) (ensures (>= result 2)) (+ x 1))\n" ++ "(def use-req-let ((a i64) (b i64)) -> i64\n" ++ "  (requires (and (> a 0) (< a 1000000000) (> b 0) (< b 1000000000))) (ensures (>= result 4))\n" ++ "  (let ((p (req-pos a)) (q (req-pos b))) (+ p q)))\n" ++ "(def use-req-contract ((a i64)) -> i64\n" ++ "  (ensures (= result (if (and (> a 0) (< a 1000000000)) (req-pos a) 1)))\n" ++ "  (if (and (> a 0) (< a 1000000000)) (req-pos a) 1))\n" ++ "(def res-inc ((result i64)) -> i64 (requires (and (>= result 0) (< result 1000000000))) (ensures (>= result 1)) (+ result 1))\n" ++ "(def cond-else ((else bool)) -> i64 (ensures (= result (if else 1 0))) (cond (else 1) (t 0)))\n" ++ "(def string-identity ((s str)) -> str (ensures (equal result s)) s)\n" ++ "(def hy-local ((x-y i64)) -> i64 (ensures (equal result x-y)) (let ((x_y 16)) x-y))\n" ++ "(def hy-contract ((a-b i64)) -> i64 (ensures (let ((a_b 16)) (= result a-b))) a-b)\n" ++ "(def match-or ((x i64)) -> i64 (ensures (or (= result 10) (= result 0))) (match x ((or 1 2) 10) (_ 0)))\n" ++ "(def mb ((x i64)) -> i64 (ensures (>= result 0)) (match (< x 1) (nil 0) (t 1)))\n" ++ "(def bool-truthy-ok ((b bool)) -> i64 (ensures (or (= result 0) (= result 1))) (if b 1 0))\n" ++ "(def bool-ret-ok ((x i64)) -> bool (ensures (or (eq result t) (eq result nil))) (< x 1))\n"),
    R = xan_verify_source(Src),
    xan_st_report("modules-generics-laws-parity", al_car(R), case al_truthy(al_car(R)) of
    true ->
        V = al_cdr(R),
        ("defuns=" ++ al_str(al_at(V, 0)) ++ " specs=" ++ al_str(al_at(V, 1)) ++ " laws=" ++ al_str(al_at(V, 2)) ++ " vcs=" ++ al_str(al_at(V, 3)) ++ " kernel_certs=" ++ al_str(al_at(V, 4)));
    false -> al_cdr(R)
end).

%% Test 5: Pure Integer Gaps (CG cuts + Branch-and-Bound) & SAT Non-False-Pass
% !caps: !io
xan_st_int_gaps() ->
    OkSrc = ("(def odd-eq-even ((x i64)) -> i64\n" ++ "  (ensures (= result 0))\n" ++ "  (if (= (* 2 x) 1) (/ 1 0) 0))\n" ++ "(def diamond-gap ((x i64) (y i64)) -> i64\n" ++ "  (ensures (= result 0))\n" ++ "  (if (and (= (+ x y) 1) (= (- x y) 0)) 999 0))\n" ++ "(def squeeze-int ((x i64)) -> i64\n" ++ "  (requires (and (>= (* 2 x) 3) (<= (* 2 x) 4)))\n" ++ "  (ensures (= result 2))\n" ++ "  x)\n"),
    BadSat = ["(def sat-bad ((x i64) (y i64)) -> i64 (requires (and (= (+ (* 2 x) (* 3 y)) 5) (>= x 1) (>= y 1))) (ensures (= result 999)) 0)", "(def false-clamp ((x i64) (lo i64) (hi i64)) -> i64 (ensures (and (>= result lo) (<= result hi))) (if (< x lo) lo (if (> x hi) hi x)))", "(def false-law-test ((x i64)) -> i64 x) (law bad-add (x) (+ x 1) (+ x 2))", "(law bad-dist (a b c) (* a (+ b c)) (+ (* a b) c))", "(def vacuous-req ((x i64)) -> i64 (requires (and (> x 0) (< x 0))) (ensures (= result 999)) (/ 1 0))", "(def vacuous-gap ((x i64)) -> i64 (requires (= (* 2 x) 1)) (ensures (= result 999)) 0)"],
    R1 = xan_verify_source(OkSrc),
    R2 = xan_st_all_rejected(BadSat, 0),
    Pass = case al_truthy(al_car(R1)) of true -> al_car(R2); false -> nil end,
    xan_st_report("integer-cg-bnb-and-sat", Pass, case al_truthy(Pass) of
    true -> ("int_gap_specs=" ++ al_str(al_at(al_cdr(R1), 1)) ++ " sat_rejected=" ++ al_str(al_cdr(R2)));
    false -> case al_null(al_car(R1)) of
        true -> al_cdr(R1);
        false -> al_cdr(R2)
    end
end).

%% Test 6: Hardening Fail-Closed Suite (60+ adversarial rejection cases matching xa_lean)
% !caps: !io
xan_st_hardening() ->
    RejectSrcs = ["(defun bad-ens (x) (ensures (= result x)) x)", "(def bad ((x i64)) -> i64 (ensures (= result -1)) (car (cons x 0)))", "(def bad-req ((x i64)) -> i64 (requires (> x 0)) (car (cons x 0)))", "(def bad-req-untyped (x) (requires (> x 0)) x)", "(def div0 ((x i64)) -> i64 (ensures (= result 0)) (/ x 0))", "(def mod0 ((x i64)) -> i64 (mod x 0))", "(def fxdiv0 ((x i64)) -> i64 (fx/ x 0))", "(def div-unguarded ((x i64) (y i64)) -> i64 (ensures (= result 0)) (/ x y))", "(def div-shadow ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (ensures (= result 0)) (let ((y 0)) (/ x y)))", "(def bad-rec ((n i64)) -> i64 (ensures (>= result 0)) (if (<= n 0) 0 (bad-rec (- n 1))))", "(def bad-compare ((s str)) -> str (ensures (= result s)) s)", "(def bad-order ((s str)) -> str (requires (<= s s)) s)", "(def bad-measure ((s str)) -> str (decreases s) s)", "(data bad-data (cons (a i64) (b i64)))", "(def bad-truth (t) t)", "(def bad-default () (cond (else 0)))", "(def + ((x i64) (y i64)) -> i64 x)", "(def local-call (+ x) (+ x 1))", "(def local-let (x) (let ((+ x)) (+ x 1)))", "(def local-let-star (x) (let* ((+ x) (y (+ x 1))) y))", "(def local-match (x) (match x ((cons + y) (+ y 1)) (_ 0)))", "(def bad-int-t ((x i64)) -> i64 (ensures (= result 1)) (match x (0 1) (t 2)))", "(defun match-dup (e) (match e ((cons x x) x) (_ 0)))", "(def eq-big () -> bool (ensures result) (eq (+ 1152921504606846975 1) (+ 1152921504606846975 1)))", "(def eq-heap () (let ((p (cons 1 2))) (eq p p)))", "(def fx-big () -> i64 (ensures (< result 0)) (fx+ (+ 1152921504606846975 1) 0))", "(def fx-big-lit () -> i64 (ensures (< result 0)) (fx+ 1152921504606846976 0))", "(def fx-overflow ((x i64)) -> i64 (requires (= x 1152921504606846975)) (ensures (> result 0)) (fx+ x 1))", "(def bad-iv-set ((v i64-vec) (i i64) (x i64)) -> i64 (ensures (= result (i64-vec-len v))) (i64-vec-len (i64-vec-set v i x)))", "(def bad-iv-ref () -> i64 (ensures (= result 0)) (i64-vec-ref (i64-vec-make 2 7) 99))", "(def bad-iv-ref-u () (i64-vec-ref (i64-vec-make 2 7) 99))", "(def bad-iv-neg () -> i64 (ensures (= result 0)) (i64-vec-len (i64-vec-make -5 1)))", "(def bad-iv-big () -> i64 (ensures (= result 1)) (i64-vec-len (i64-vec-make 1 9223372036854775808)))", "(def bad-iv-ret ((v i64-vec)) -> i64 (requires (> (i64-vec-len v) 0)) (i64-vec-ref v 0))", "(def bad-iv-sum ((v i64-vec)) -> i64 (requires (= (i64-vec-len v) 1)) (i64-vec-sum v))", "(def bad-iv-cap ((n i64)) -> i64 (requires (>= n 0)) (ensures (= result n)) (i64-vec-len (i64-vec-make n 7)))", "(def bad-iv-shadow ((v i64-vec) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len v)))) (let ((i 999)) (i64-vec-ref v i)))", "(def bad-i32-ref ((v i32-vec)) -> i64 (ensures (= result 0)) (i32-vec-ref v 999))", "(def bad-i32-set ((v i32-vec) (i i64) (x i64)) -> i64 (ensures (= result (i32-vec-len v))) (i32-vec-len (i32-vec-set v i x)))", "(def bad-i32-add ((a i32-vec) (b i32-vec)) -> i32-vec (i32-vec-add a b))", "(def bad-i32-dot ((a i32-vec) (b i32-vec)) -> i64 (i32-vec-dot a b))", "(def bad-u8-ref ((v u8-vec)) -> i64 (ensures (= result 0)) (u8-vec-ref v 0))", "(def bad-u8-find ((v u8-vec)) -> i64 (ensures (= result -1)) (u8-vec-find v 65 999))", "(def bad-u8-byte ((v u8-vec)) -> i64 (requires (> (u8-vec-len v) 0)) (u8-vec-find v 300 0))", "(def bad-f32-ref ((v f32-vec)) -> f64 (f32-vec-ref v 0))", "(def bad-f32-add ((a f32-vec) (b f32-vec)) -> f32-vec (f32-vec-add a b))", "(def bad-f32-dot ((a f32-vec) (b f32-vec)) -> f64 (f32-vec-dot a b))", "(def bad-f32-sum ((a f32-vec)) -> f64 (f32-vec-sum a))", "(def bad-f32-div0 (x y) (f32-vec-make 4 (/ x y)))", "(def bad-bool-eq-ret ((b bool)) -> bool (ensures (or (eq result t) (eq result nil))) b)", "(def bad-bool-eq-t ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1))", "(def bad-bool-eq-t2 ((b bool)) -> i64 (ensures (= result 1)) (if b (if (eq b t) 1 0) 1)) (def bad-bool-eq-g ((x bool)) -> i64 (bad-bool-eq-t2 x))", "(struct cfg (flag bool) (n i64)) (def bad-bool-field ((c cfg)) -> i64 (ensures (= result 1)) (if (cfg-flag c) (if (eq (cfg-flag c) t) 1 0) 1))", "(data (Opt a) (Non) (Som (val a))) (def bad-bool-payload ((o (Opt bool))) -> i64 (ensures (= result 1)) (match o ((Non) 1) ((Som b) (if b (if (eq b t) 1 0) 1))))", "(def bad-bool-match ((b bool)) -> i64 (ensures (>= result 0)) (match b (nil 0) (t 1)))", "(def bad-bool-and-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (and a b))", "(def bad-bool-or-val ((a bool) (b bool)) -> bool (ensures (or (eq result t) (eq result nil))) (or a b))", "(def bad-guard-bool ((b bool) (x i64)) -> i64 (ensures (= result 0)) (match b (nil 0) (t :when (> x 0) 0)))", "(def bad-guard-bool-u (b) (match b (nil 0) (t :when (> 1 0) 1)))", "(data Opt2 (None2) (Some2 (v i64))) (def bad-guard-adt ((o Opt2)) -> i64 (match o (None2 0) ((Some2 n) :when (> n 0) n)))", "(def bad-bool-inc ((b bool)) -> i64 (match b (nil 0)))", "(def bad-parlet1 ((v i32-vec) (w i32-vec)) -> i64 (requires (> (i32-vec-len v) 0)) (let ((v w) (m (i32-vec-len v))) (i32-vec-ref v 0)))", "(def bad-parlet2 ((v i32-vec) (w i32-vec)) -> i64 (let ((m (i32-vec-len v)) (v w)) (if (< 0 m) (i32-vec-ref v 0) 0)))", "(def bad-parlet-alias ((v i32-vec)) -> i64 (let ((v (i32-vec-make 5 0)) (a v)) (i32-vec-ref a 0)))", "(data Opt3 (None3) (Some3 (v i64))) (def bad-or-t ((x Opt3)) -> i64 (match x ((or None3 t) 1)))", "(data Opt4 (None4) (Some4 (v i64))) (def bad-or-else ((x Opt4)) -> i64 (match x ((or None4 else) 1)))", "(data (NOpt a) (NNone) (NSome (v a))) (data (NRes o e) (NOk (v o)) (NErr (m e))) (def bad-nested-adt ((x (NOpt (NRes i64 str)))) -> i64 (match x (NNone 0) ((NSome (NOk n)) n)))", "(def bad-io-caller ((x i64)) -> i64 (eff x)) (def eff ((x i64)) -> i64 !io (print x) x)", "(def bad-io-ens ((x i64)) -> i64 !io (ensures (> result 0)) 1)", "(def bad-pure ((x i64)) -> i64 !pure x)", "(def bad-cap ((x i64)) -> i64 !bogus x)", "(def bad-bang-ty ((x !i64)) -> i64 x)", "(def bad-unknown-ty ((x BogusTy)) -> i64 0)", "(def bad-dup-let ((x i64)) -> i64 (let ((a 1) (a 2)) a))", "(def bad-dup-parlet ((x i64)) -> i64 (par-let ((a 1) (a 2)) a))", "(def bad-bare-special () if)", "(def eff (x) !io (print x)) (def leak-fn () eff)", "(def leak-bi () sys-exec)", "(def eff (x) !io (print x)) (def leak-par () (let ((eff 1) (y eff)) y))", "(def bad-u8-val ((v !u8-vec)) -> !u8-vec (requires (> (u8-vec-len v) 0)) (u8-vec-set v 0 256))", "(struct CycA (b CycB)) (struct CycB (a CycA))", "(module ../evil (defun f (x) x))", "(module a (export ghost) (defun x () 1))", "(module a (import a) (defun x () 1))", "(module a (import b) (defun f () 1)) (module b (import a) (defun g () 1))", "(module a (export x) (defun x () 1)) (module b (export x) (defun x () 2)) (module c (import a) (import b) (defun y () (x)))", "(module a (export f) (defun f () 1) (defun priv () 2)) (def g () (a/priv))", "(module a (export f) (defun f () 1)) (def g () (a/f))", "(def flt-eq ((x f64)) -> bool (ensures result) (equal x x))", "(def flt-disj () -> i64 (ensures (= result 0)) (if (equal 1.0 1.00) 999 0))", "(def flt-neg0 () -> i64 (ensures (= result 0)) (if (equal -0.0 0.0) 999 0))", "(struct FBox (x f64)) (def fbox-eq ((b FBox)) -> bool (ensures result) (equal b b))", "(def f32-round () -> i64 (ensures (= result 0)) (if (equal (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777216) 0) (f32-vec-ref (f32-vec-set (f32-vec-make 1 0.0) 0 16777217) 0)) 0 1))", "(def f32-bridge ((x i64)) -> i64 (requires (= x 16777217)) (ensures (= result 0)) (let ((v (f32-vec-set (f32-vec-make 1 0.0) 0 x))) (if (equal (f32-vec-ref v 0) 16777217.0) 0 1)))", "(def helper ((x i64)) -> i64 (ensures (= result 42)) 42) (def evil ((helper i64)) -> i64 (ensures (= result 42)) (helper 0))", "(def helper ((x i64)) -> i64 (+ x 1)) (law bad-shadow (helper) (helper 0) 1)", "(def sdiv ((x i64) (y i64)) -> i64 (requires (not (= y 0))) (/ x y)) (def evil-div () (sdiv 10 0))", "(def need-b ((b bool)) -> i64 (ensures (or (= result 1) (= result 2))) (match b (nil 1) (t 2))) (def evil-b () (need-b 42))", "(data NatT (ZT) (ST (n NatT))) (def bad-nt ((x NatT)) -> i64 (match x ((ST t) 1) (ZT 0)))", "(def need-il ((xs (list i64))) -> i64 (len xs)) (def pass-raw ((xs list)) -> i64 (need-il xs))", "(def trick-shadow (x) (let ((v (i64-vec-make 5 0))) (match x (v (i64-vec-ref v 0)))))", "(def trick-kind () (let ((v (u8-vec-make 5 0))) (i64-vec-ref v 0)))", "(def trick-fx (x) (fx* x x))", "(def trick-f64v () (f64-vec-axpy nil nil nil))", "(def trick-bind (x) (let ((v (i64-vec-make 5 0))) (bind (v) (values x) (i64-vec-ref v 0))))", "(def bad-vlen-arity ((v i64-vec)) -> i64 (i64-vec-len v 1))", "(def evil-nan ((fv f32-vec) (xs (list i64))) -> i64 (requires (> (len fv) 0)) (ensures (= result 0)) (let ((l1 (cons (f32-vec-ref fv 0) xs)) (l2 (cons (f32-vec-ref fv 0) xs))) (if (equal l1 l2) 0 1)))", "(def pass-raw-cons ((xs list)) -> (list i64) (cons 1 xs))", "(def evil-length ((v i64-vec)) -> i64 (requires (= (len v) 5)) (ensures (= result 5)) (length v))", "(def evil-len-oob ((v i64-vec)) -> i64 (requires (= (len v) 5)) (i64-vec-ref v (- 9 (length v))))", "(module a__b (export Opt None Some) (data Opt (None) (Some (v i64)))) (import a__b) (def evil ((x Opt)) -> i64 (ensures (= result 999)) (match x (None 999) ((Some v) 0)))", "(struct PointC (x i64)) (def PointC-x ((p PointC)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 0)) (PointC-x (make-PointC 0)))", "(struct PointU (x i64)) (def PointU-with-x ((p PointU) (v i64)) -> PointU (make-PointU 999)) (def evil () -> i64 (ensures (= result 5)) (PointU-x (PointU-with-x (make-PointU 0) 5)))", "(struct PointM (x i64)) (def make-PointM ((x i64)) -> i64 999) (def evil () -> i64 (ensures (= result 0)) (PointM-x (make-PointM 0)))", "(data OptC (NoneC) (SomeC (v i64))) (def SomeC ((x i64)) -> i64 (ensures (= result 999)) 999) (def evil () -> i64 (ensures (= result 5)) (match (SomeC 5) (NoneC 0) ((SomeC v) v)))", "(def bad-at () (at (u8-vec-make 2 7) 99))", "(def bad-put () (put (u8-vec-make 2 7) 0 999))", "(def bad-vref () (vec-ref (vec 1) 99))", "(law bad-trailing (x) (+ x 0) x extra)", "(module m (verify-theorem bad-trailing (x) (+ x 0) x extra))", "(module m (bidi-law bad-tail () 1 1 . extra))", "(module m (law nil () 1 1))", "(verify-theorem t () 1 1)", "(module m (verify-theorem bad-nil-var (nil) 1 1))", "(bidi-law bad-t-var (t) 1 1)", "(law duplicate () 1 1) (verify-theorem duplicate () 2 2)", "(module m (verify-theorem duplicate () 1 1) (bidi-law duplicate () 2 2))", "(module m (def + ((a i64) (b i64)) -> i64 0) (def f ((x i64)) -> i64 (ensures (= result (+ x 1))) (+ x 1)))", "(module m (export +) (def + ((a i64) (b i64)) -> i64 0)) (import m) (def f () -> i64 (+ 1 2))", "(module m (def - ((a i64) (b i64)) -> i64 0) (def f () -> i64 (- 5 1)))", "(module m (def = ((a i64) (b i64)) -> bool t) (def f () -> bool (= 1 2)))", "(module m (struct + (x i64)) (def f () -> i64 0))", "(module m (data D (+ (x i64))) (def f () -> i64 0))", "(def ovf-ret () -> i64 (ensures (> result 0)) (+ 1152921504606846975 1))", "(def ovf-abs ((x i64)) -> i64 (ensures (>= result 0)) (if (< x 0) (- 0 x) x))", "(def id64 ((x i64)) -> i64 x) (def ovf-arg () -> i64 (id64 (+ 1152921504606846975 1)))", "(data OBox (OB (v i64))) (def ovf-adt () -> OBox (OB (+ 1152921504606846975 1)))", "(struct RawS (a i64) (b i64)) (def ovf-raw64 () -> RawS (make-RawS (+ 9223372036854775807 1) 0))", "(struct RawS2 (a i64) (b i64)) (def ovf-raw-read ((p RawS2)) -> i64 (RawS2-a p))", "(struct (GBox a) (v a)) (def ovf-gbox () -> (GBox i64) (make-GBox (+ 1152921504606846975 1)))", "(def ovf-vsum ((v i64-vec)) -> i64 (i64-vec-sum v))", "(def ovf-idot ((a i32-vec) (b i32-vec)) -> i64 (requires (= (i32-vec-len a) (i32-vec-len b))) (i32-vec-dot a b))", "(def bad-fxshl-k ((x i64)) -> i64 (requires (= x 0)) (fxshl x 61))", "(def bad-fxshl-ovf ((x i64)) -> i64 (fxshl x 1))", "(data NOpt (NNone) (NSome (v i64))) (def bare-none () -> NOpt NNone)", "(data NOptU (NNoneU) (NSomeU (v i64))) (def bare-none-u () NNoneU)", "(module m (export D x__y z) (data D (x__y (v i64)) (z))) (import m) (def bad-du ((d D)) -> i64 (ensures (= result 999)) (match d ((x__y v) 0) (z 999)))", "(struct UPt (x i64)) (def bad-u-pt () (UPt-x 42))", "(data UOpt (UNone) (USome (v i64))) (def bad-u-adt () (USome-v 42))", "(def bad-u-get (x) (get x 'a))", "(def bad-u-mput (x) (map-put x 'a 1))", "(def bad-u-car (x) (car x))", "(def bad-u-cdr (x) (cdr x))", "(def bad-u-bind (x) (bind (a b) x a))", "(def bad-u-bind-arity () (bind (a b) (values 1) a))", "(def bad-u-match (x) (match x (0 1)))", "(def bad-u-arith (x) (+ x 1))", "(def bad-u-rec (x) (bad-u-rec x))", "(def bad-u-mut1 (x) (bad-u-mut2 x)) (def bad-u-mut2 (x) (bad-u-mut1 x))", "(def bad-pt ((x i64) y) (+ x 1))", "(def bad-pt2 (x) -> i64 x)", "(def bad-var-cmp ((x i64)) -> bool (< 1 x 10))", "(def bad-var-eq ((x i64) (y i64)) -> bool (= 1 x y))", "(def bad-f32-scale-int ((v f32-vec)) -> f32-vec (f32-vec-scale v 2))", "(def bad-f32-scale-int-u () (f32-vec-scale (f32-vec-make 2 0) 2))", "(def bad-float-lit () -> f64 1.5)", "(def bad-float-lit-u () 1.5)", "(def bad-case-dup ((x i64)) -> i64 (case x (t 1) (else 2)))", "(def bad-case-dup-u (x) (case x (else 1) (t 2)))", "(def f64 ((s str)) -> i64 (len s)) (def caller () (f64 42))", "(def intp ((x i64)) -> i64 (requires (> x 0)) (/ 10 x)) (def caller () (intp 0))", "(def f64 ((s str)) -> i64 (len s)) (def caller () (f32-vec-scale (f32-vec-make 1 0) (f64 2)))", "(module a (export none) (def none ((x i64)) -> i64 x)) (module b (export opt some none) (data opt (some (v i64)) none)) (import a) (import b) (def f ((x opt)) -> i64 (match x (none 0)))", "(def bad-u-makemap () (make-map 'a 1))", "(def bad-th-empty () -> i64 (->>))", "(def bad-th-let () -> i64 (->> 1 (let ((x 2)) x)))", "(def bad-th-and () -> bool (->> t (and t)))", "(def bad-th-lit () -> i64 (->> 1 42))", "(def bad-th-nil-hd () -> i64 (->> 1 (nil 2)))", "(def bad-th-t-hd () -> i64 (->> 1 (t 2)))", "(def bad-th-nil () -> i64 (->> 1 nil))", "(def bad-th-t () -> i64 (->> 1 t))", "(def ->> ((x i64)) -> i64 x)", "(module m (def ->> ((x i64)) -> i64 x))", "(def bad-bare-th () ->>)", "(def bad-sh-th-let ((x i64)) -> i64 (let ((->> 1)) (->> x (+ 1))))", "(def bad-sh-th-param ((->> i64)) -> i64 (->> 1 (+ 2)))", "(def bad-sh-th-lets ((x i64)) -> i64 (let* ((->> 1) (y (->> x (+ 1)))) y))", "(def bad-sh-th-match ((x i64)) -> i64 (match x (->> (->> x (+ 1)))))", "(def bad-th-ovf () -> i64 (ensures (> result 0)) (->> 1152921504606846975 (+ 1)))", "(def bad-th-imp ((x i64)) -> i64 (->> x (+ 1) . 2))", "(module m (export f) (def f 123 456))", "(module m (export f) (def f () 1)) (def g 123 456)", "(module m (export f) (def f () 1)) (def g ((x i64) . 1) 0)", "(module m (export f) (def f () 1)) (struct)", "(module m (export f) (def f () 1)) (data)", "(def bad-vec-len () -> i64 (ensures (= result 3)) (len #(1 2)))", "(def bad-vec-eq () -> bool (equal #(1 2) #(1 2)))", "(def bad-vec-type () -> i64-vec #(1 2))", "(def proc-wait ((x i64)) -> i64 x)", "(def proc-spawn ((x i64)) -> i64 x)"],
    R = xan_st_all_rejected(RejectSrcs, 0),
    Okp = xan_verify_source(("(def proc-item ((x i64)) -> i64 (requires (and (>= x 0) (< x 1000))) (ensures (>= result 1)) (+ x 1))\n" ++ "(def use-proc-item ((x i64)) -> i64 (if (and (>= x 0) (< x 1000)) (proc-item x) 1))\n")),
    Pass = case al_truthy(al_car(R)) of true -> al_car(Okp); false -> nil end,
    xan_st_report("hardening-fail-closed", Pass, case al_truthy(Pass) of
    true -> ("rejected=" ++ al_str(al_cdr(R)) ++ "/" ++ al_str(xan_proper_list_len(RejectSrcs)) ++ " + pure proc-item accepted");
    false -> case al_null(al_car(R)) of
        true -> al_cdr(R);
        false -> ("pure user proc-item rejected: " ++ al_str(al_cdr(Okp)))
    end
end).

%% Test 7: Kernel-Certified Optimizer Equivalence (--equiv-orig)
% !caps: !io
xan_st_opt_equiv() ->
    Ok1 = xan_verify_opt_equiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (ensures (= result (* x 2))) (fxshl x 1))"),
    Ok2 = xan_verify_opt_equiv("(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx+ (fx* x y) (fx* x z)))", "(def dist ((x i64) (y i64) (z i64)) -> i64 (requires (and (>= x -100) (<= x 100) (>= y -100) (<= y 100) (>= z -100) (<= z 100))) (fx* x (fx+ y z)))"),
    Ok3 = xan_verify_opt_equiv("(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ (+ n 0) (sum-to (- n 1)))))", "(def sum-to ((n i64)) -> i64 (requires (and (>= n 0) (<= n 1000))) (decreases n) (ensures (and (>= result 0) (<= result (* n 1000)))) (if (= n 0) 0 (+ n (sum-to (- n 1)))))"),
    Ok4 = xan_verify_opt_equiv("(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h (+ x 0)))", "(def h ((x i64)) -> i64 (requires (< x 1000)) (+ x 1)) (def f ((x i64)) -> i64 (requires (< x 1000)) (h x))"),
    Ok5 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (->> x (+ 1) (* 2)))", "(def f ((x i64)) -> i64 (requires (and (>= x -100) (<= x 100))) (ensures (= result (+ (* 2 x) 2))) (+ (* 2 x) 2))"),
    Bad1 = xan_verify_opt_equiv("(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fx* x 2))", "(def mul2 ((x i64)) -> i64 (requires (and (>= x -1000) (<= x 1000))) (fxshl x 2))"),
    Bad2 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (ensures (= result x)) x)", "(def f ((x i64)) -> i64 x)"),
    Bad3 = xan_verify_opt_equiv("(def e ((x i64)) -> i64 !io (print x) x)", "(def e ((x i64)) -> i64 !io x)"),
    Bad4 = xan_verify_opt_equiv("(def u (x) (if t x 0))", "(def u (x) x)"),
    Bad5 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 (fx* x 1))", "(def f ((x i64)) -> i64 (fxshl x 1))"),
    Bad6 = xan_verify_opt_equiv("(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 (h x))", "(def h ((x i64)) -> i64 (ensures (= result 1)) 2) (def f ((x i64)) -> i64 1)"),
    Bad7 = xan_verify_opt_equiv("(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 (let ((dead (loop x))) 42))", "(def loop ((x i64)) -> i64 (loop x)) (def f ((x i64)) -> i64 42)"),
    Bad8 = xan_verify_opt_equiv("(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))", "(def f ((x i64)) -> i64 x) (law bogus (x) (+ x 1) (+ x 2))"),
    Ok = case al_truthy(al_car(Ok1)) of true -> case al_truthy(al_car(Ok2)) of true -> case al_truthy(al_car(Ok3)) of true -> case al_truthy(al_car(Ok4)) of true -> case al_truthy(al_car(Ok5)) of true -> (al_null(al_car(Bad1)) andalso al_null(al_car(Bad2)) andalso al_null(al_car(Bad3)) andalso al_null(al_car(Bad4)) andalso al_null(al_car(Bad5)) andalso al_null(al_car(Bad6)) andalso al_null(al_car(Bad7)) andalso al_null(al_car(Bad8))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    xan_st_report("opt-equiv-kernel", Ok, case al_truthy(Ok) of
    true -> "valid=5/5 invalid_rejected=8/8";
    false -> case al_null(al_car(Ok1)) of
        true -> ("ok1 failed: " ++ al_cdr(Ok1));
        false -> case al_null(al_car(Ok2)) of
            true -> ("ok2 failed: " ++ al_cdr(Ok2));
            false -> case al_null(al_car(Ok3)) of
                true -> ("ok3 failed: " ++ al_cdr(Ok3));
                false -> case al_null(al_car(Ok4)) of
                    true -> ("ok4 failed: " ++ al_cdr(Ok4));
                    false -> case al_null(al_car(Ok5)) of
                        true -> ("ok5 failed: " ++ al_cdr(Ok5));
                        false -> "an invalid equivalence was unexpectedly accepted"
                    end
                end
            end
        end
    end
end).

%% Test 7: the verifier reads source exactly like the compiler (builtin parse-lisp): |...| symbols, bare-dot pairs, f64 literals.
% !caps: !try
xan_st_reader_agree(Src) ->
    Mine = xan_parse_lisp(Src),
    Ref = al_try(fun() -> parse_lisp(Src) end),
    case (al_at(Ref, 0) =:= ok) of
        true -> case al_truthy(al_car(Mine)) of true -> (al_cdr(Mine) =:= al_at(Ref, 1)); false -> nil end;
        false -> al_null(al_car(Mine))
    end.

%% Self-test verifying exact reader parity with builtin parse-lisp, |...| symbol support, and f64 fail-closed rejection.
% !caps: (!io !try)
xan_st_reader() ->
    Snips = ["(def f (x) (+ x 1))", "(a |b c| d) |;| |\"| |)| |(| 1 -2 a.b 1. .5 +5", "(a . b) (a |.| b) (a . b c) (. a) '. '(x . y) #(. 1) #(|y| 2)", "'|x| ''q (quote |nil|) |nil| nil", "\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)", "(def |a;b| (x) x) ; c", "(a", "\"abc", "(a |b)", ")", "#(a . b)", "'", "(a '(", "|", "|a\\"],
    Agree = xan_st_all_agree(Snips, 0),
    F64Rej = case (not al_truthy(al_car(xan_parse_lisp("(def f () 1.5)")))) of true -> case (not al_truthy(al_car(xan_parse_lisp("(def f () '(2e3))")))) of true -> al_car(xan_parse_lisp("(def f () '|1.5|)")); false -> nil end; false -> nil end,
    BarOk = xan_st_all_rejected_not(["(def |my fn| ((x i64)) -> i64 (ensures (>= result x)) (+ x 0))", "(def g () -> i64 (ensures (= result 1)) (let ((|a;b| 1)) |a;b|))", "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result (+ x 1))) (let ((|x y| (+ x 1))) |x y|))", "(def v1 () #(1 2))", "(def v2 () #(print 1))"], 0),
    BarBad = xan_st_all_rejected(["(def |a b| ((x i64)) -> i64 (ensures (> result x)) x)", "(def g () -> i64 (ensures (= result 2)) (let ((|a;b| 1)) |a;b|))", "(def h ((x i64)) -> i64 (requires (< x 1000)) (ensures (= result 0)) (let ((|x y| (+ x 1))) |x y|))", "(def bad-case (x) (case x ((1 . 2) 1) (else 0)))"], 0),
    Ok = case al_truthy(al_car(Agree)) of true -> case al_truthy(F64Rej) of true -> case al_truthy(al_car(BarOk)) of true -> al_car(BarBad); false -> nil end; false -> nil end; false -> nil end,
    xan_st_report("reader-agrees-with-parse-lisp", Ok, case al_truthy(Ok) of
    true -> "private reader removed: |...| tokens, bare-dot pairs, #(. 1), errors agree with parse-lisp; f64 literals fail closed";
    false ->
        ("snippets=" ++ case al_truthy(al_car(Agree)) of
    true -> "ok";
    false -> al_cdr(Agree)
end ++ " f64=" ++ case al_truthy(F64Rej) of
    true -> "ok";
    false -> "BAD"
end ++ " bar-ok=" ++ case al_truthy(al_car(BarOk)) of
    true -> "ok";
    false -> al_cdr(BarOk)
end ++ " bar-bad=" ++ case al_truthy(al_car(BarBad)) of
    true -> "ok";
    false -> al_cdr(BarBad)
end)
end).

%% Check reader agreement with builtin parse-lisp across every snippet in the edge-case corpus.
% !caps: !try
xan_st_all_agree(Srcs, Idx) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> [true | Idx];
        false -> case al_truthy(xan_st_reader_agree(al_car(Srcs))) of
            true -> xan_st_all_agree(al_cdr(Srcs), al_wrap((Idx + 1)));
            false -> [nil | ("snippet #" ++ al_str(Idx) ++ " disagrees with parse-lisp: " ++ al_car(Srcs))]
        end
    end.

%% Assert that every positive source program in a list passes xan-verify-source.
% -spec xan_st_all_rejected_not(xan_strlist(), integer()) -> xan_respair().
xan_st_all_rejected_not(Srcs, Idx) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> [true | Idx];
        false ->
            R = xan_verify_source(al_car(Srcs)),
            case al_truthy(al_car(R)) of
                true -> xan_st_all_rejected_not(al_cdr(Srcs), al_wrap((Idx + 1)));
                false -> [nil | ("case #" ++ al_str(Idx) ++ " unexpectedly FAILED (" ++ al_str(al_cdr(R)) ++ "): " ++ al_car(Srcs))]
            end
    end.

%% Verify hygienic short-circuiting `or` lowering when user parameters collide with `__xan_or`.
% !caps: !io
xan_st_r5_or_hygiene() ->
    OkSrc = ("(def hygiene-or-false ((__xan_or bool)) -> i64\n" ++ "  (requires (not __xan_or))\n" ++ "  (ensures (= result 0))\n" ++ "  (let ((r (or nil __xan_or))) (if r 1 0)))\n" ++ "(def hygiene-or-true ((__xan_or bool)) -> i64\n" ++ "  (requires __xan_or)\n" ++ "  (ensures (= result 1))\n" ++ "  (let ((r (or nil __xan_or))) (if r 1 0)))\n" ++ "(def hygiene-or-3 ((__xan_or bool) (b bool)) -> i64\n" ++ "  (requires __xan_or)\n" ++ "  (ensures (= result 1))\n" ++ "  (let ((r (or nil b __xan_or))) (if r 1 0)))\n"),
    OkR = xan_verify_source(OkSrc),
    BadSrcs = ["(def capture-or ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil __xan_or))) (if r 1 0)))", "(def oob-via-or ((__xan_or bool)) -> i64 (let ((v (i64-vec-make 1 42)) (r (or nil __xan_or))) (if r (i64-vec-ref v 99) 0)))", "(def capture-or-nested ((__xan_or bool)) -> i64 (ensures (= result 0)) (let ((r (or nil (or nil __xan_or)))) (if r 1 0)))", "(def bad-thread-dm ((x i64)) -> i64 (->> x (defmacro a)))"],
    BadR = xan_st_all_rejected(BadSrcs, 0),
    Ok = case al_truthy(al_car(OkR)) of true -> al_car(BadR); false -> nil end,
    xan_st_report("r5-or-hygiene-fail-closed", Ok, case al_truthy(Ok) of
    true -> "R5-4 hygienic value-position or: capture-or & oob-via-or fail closed, valid __xan_or specs pass";
    false -> case al_null(al_car(OkR)) of
        true -> ("valid hygiene-or failed: " ++ al_cdr(OkR));
        false -> al_cdr(BadR)
    end
end).

%% Test 11: Wave 2 type aliases, polymorphic defs, parameterized/unique containers, and 6 safe stdlib helpers.
% !caps: !io
xan_st_w2_aliases_poly_containers() ->
    OkSrc = ("(type PosInt i64)\n" ++ "(type (BoxVec a) (vec a))\n" ++ "(type ChainA ChainB)\n" ++ "(type ChainB ChainC)\n" ++ "(type ChainC i64)\n" ++ "(type (PairOf a) (pair a a))\n" ++ "(type (Unary a) (fn (a) a))\n" ++ "(type Age PosInt)\n" ++ "(struct Person (name str) (age Age))\n" ++ "(data (Maybe a) (Nothing) (Just (v a)))\n" ++ "(type MaybeInt (Maybe i64))\n" ++ "(type a i64)\n" ++ "(type (WrapA a) (vec a))\n" ++ "(def inc ((x PosInt (and (> x 0) (< x 1000000)))) -> (PosInt (> result 1)) (+ x 1))\n" ++ "(def use-chain ((x ChainA (and (> x 0) (< x 100)))) -> (ChainA (> result 1)) (+ x 1))\n" ++ "(def bv-len ((v (BoxVec i64))) -> (i64 (>= result 0)) (len v))\n" ++ "(def person-age-id ((p Person)) -> Age (Person-age p))\n" ++ "(def maybe-or ((m MaybeInt)) -> i64 (match m (Nothing 0) ((Just n) n)))\n" ++ "(def pair-id ((p (PairOf i64))) -> (PairOf i64) p)\n" ++ "(def fn-id ((f (Unary i64))) -> (fn (i64) i64) f)\n" ++ "(def fn0-id ((f (fn () i64))) -> (fn () i64) f)\n" ++ "(def pv-id ((pv (pvec i64))) -> (pvec i64) pv)\n" ++ "(def uv-len ((v (!vec i64))) -> (i64 (>= result 0)) (len v))\n" ++ "(def um-id ((m (!map str i64))) -> (!map str i64) m)\n" ++ "(def (id a) ((x a)) -> a x)\n" ++ "(def (swap-first a b) ((x a) (y b)) -> a x)\n" ++ "(def (inc-with a) ((x i64 (and (> x 0) (< x 1000))) (tag a)) -> (i64 (> result 1)) (+ x 1))\n" ++ "(def (poly-wrap a) ((v (WrapA a))) -> (vec a) v)\n" ++ "(def call-poly ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result (+ n 1))) (+ (id n) 1))\n" ++ "(def call-swap ((n i64 (and (> n 0) (< n 100))) (s str)) -> (i64 (= result n)) (swap-first n s))\n" ++ "(def s-mget ((m (map str i64)) (k str)) -> i64 (map-get-or m k 0))\n" ++ "(def s-get ((m (!map str i64)) (k str)) -> i64 (get-or m k 0))\n" ++ "(def s-vget ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n" ++ "(def s-pvget ((pv (pvec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))\n" ++ "(def s-lhead ((xs (list i64))) -> i64 (list-head-or xs 0))\n" ++ "(def s-lhead-nil () -> (i64 (= result 42)) (list-head-or nil 42))\n" ++ "(def s-lhead-qnil () -> (i64 (= result 7)) (list-head-or '() 7))\n" ++ "(def s-parse ((s str)) -> vec (try-parse-lisp s))\n" ++ "(def (poly-vget a) ((v (vec a)) (i i64) (d a)) -> a (vec-get-or v i d))\n" ++ "(def (poly-lhead a) ((xs (list a)) (d a)) -> a (list-head-or xs d))\n" ++ "(module tal\n" ++ "  (export PosM BoxM inc-m pid-m)\n" ++ "  (type PosM i64)\n" ++ "  (type (BoxM a) (vec a))\n" ++ "  (def inc-m ((x PosM (and (> x 0) (< x 1000)))) -> (PosM (> result 1)) (+ x 1))\n" ++ "  (def (pid-m a) ((x a)) -> a x))\n" ++ "(import tal :as tm)\n" ++ "(def call-m ((x tm/PosM (and (> x 0) (< x 1000)))) -> (tm/PosM (> result 1)) (tm/inc-m x))\n" ++ "(def box-m-len ((v (tm/BoxM i64))) -> (i64 (>= result 0)) (len v))\n" ++ "(def call-pid-m ((n i64 (and (> n 0) (< n 100)))) -> (i64 (= result n)) (tm/pid-m n))\n" ++ "(struct NomA (lbl str) (x i64))\n" ++ "(type MyNomA NomA)\n" ++ "(def (ok-nom NomA) ((s MyNomA) (tag NomA)) -> i64 (NomA-x s))\n" ++ "(type FBar (|FN| (PosInt) PosInt))\n" ++ "(def use-fbar ((g FBar)) -> (fn (i64) i64) g)\n" ++ "(def (mk-empty a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-empty (- n 1))))\n" ++ "(def get-f64-list () -> (list f64) (mk-empty 0))\n" ++ "(def get-i64-list () -> (list i64) (mk-empty 0))\n" ++ "(def use-poly-inst () -> i64 (ensures (>= result 0)) (let ((fa (get-f64-list)) (ib (get-i64-list))) (len ib)))\n" ++ "(def get-none-f64 () -> (Maybe f64) (Nothing))\n" ++ "(def get-none-i64 () -> (Maybe i64) (Nothing))\n" ++ "(def use-none-inst () -> i64 (ensures (= result 1)) (let ((fa (get-none-f64)) (ib (get-none-i64))) (match ib ((Nothing) 1) ((Just _) 1))))\n" ++ "(module m21 (export Pos21) (type Pos21 str))\n" ++ "(import m21)\n" ++ "(type Pos21 i64)\n" ++ "(def use-m21 ((x Pos21 (and (> x 0) (< x 100)))) -> (Pos21 (> result 1)) (+ x 1))\n" ++ "(module m22 (export Pos22) (type Pos22 i64) (def Pos22 ((x i64)) -> bool (> x 0)))\n" ++ "(import m22)\n" ++ "(def use-m22 ((x Pos22 (and (> x 0) (< x 100)))) -> (Pos22 (Pos22 result)) (+ x 1))\n"),
    OkR = xan_verify_source(OkSrc),
    BadSrcs = ["(type A A)", "(type A B) (type B A)", "(type (A x) (B x)) (type (B y) (A y))", "(type A (list A))", "(type A (fn (i64) A))", "(type (K x) i64) (type C (K C))", "(type (BoxVec a) (vec a)) (def f ((v BoxVec)) -> i64 0)", "(type (BoxVec a) (vec a)) (def f ((v (BoxVec i64 i64))) -> i64 0)", "(type PosInt i64) (def f ((x (PosInt i64))) -> i64 0)", "(type (Empty) i64)", "(type i64 str)", "(type type i64)", "(type !vec i64)", "(type (T i64) i64)", "(type (T a a) (pair a a))", "(type T i64) (struct T (x i64))", "(data D (Mk)) (type D i64)", "(type T i64) (type T str)", "(type NodeRef Node) (struct Node (next NodeRef))", "(type Age64 i64) (struct RawAge (age Age64)) (def bad-raw-alias ((r RawAge)) -> Age64 (RawAge-age r))", "(type UV (!vec i64)) (def f ((x (list UV))) -> i64 0)", "(def bad-bare-type () type)", "(def (f) ((x i64)) -> i64 x)", "(def (f a a) ((x a)) -> a x)", "(def (f i64) ((x i64)) -> i64 x)", "(def (f !a) ((x i64)) -> i64 x)", "(def (f m/a) ((x i64)) -> i64 x)", "(def (bad-swap a b) ((x a) (y b)) -> a y)", "(def (bad-add a) ((x a)) -> a (+ x 1))", "(def (bad-eq a) ((x a)) -> bool (ensures result) (equal x x))", "(def (bad-untyped a) (x) x)", "(def (same a) ((x a) (y a)) -> a x) (def bad ((n i64) (s str)) -> i64 (same n s))", "(def (id a) ((x a)) -> a x) (def bad ((s str)) -> i64 (id s))", "(def bad ((x (!pvec i64))) -> i64 0)", "(def bad ((x (!list i64))) -> i64 0)", "(def bad ((x (!pair i64 str))) -> i64 0)", "(def bad ((x (!i64-vec i64))) -> i64 0)", "(def bad ((x (!vec))) -> i64 0)", "(def bad ((x (!vec i64 i64))) -> i64 0)", "(def bad ((x (!map i64))) -> i64 0)", "(def bad ((x (!map str i64 bool))) -> i64 0)", "(def bad ((x (pvec))) -> i64 0)", "(def bad ((x (pvec i64 str))) -> i64 0)", "(def bad ((x (vec !vec))) -> i64 0)", "(def bad ((x (list (!vec i64)))) -> i64 0)", "(def bad ((x (fn ((!vec i64)) i64))) -> i64 0)", "(def bad ((x (fn (i64) (!vec i64)))) -> i64 0)", "(def bad-pv-len ((pv (pvec i64))) -> i64 (len pv))", "(def bad-pv-as-vec ((pv (pvec i64))) -> (vec i64) pv)", "(def bad ((m (map str i64)) (k str)) -> i64 (ensures (= result 0)) (map-get-or m k 0))", "(def bad ((v (vec i64)) (i i64)) -> i64 (ensures (>= result 0)) (vec-get-or v i 0))", "(def bad ((pv (pvec i64)) (i i64)) -> i64 (ensures (= result 0)) (pvec-get-or pv i 0))", "(def bad ((xs (list i64))) -> i64 (ensures (= result 0)) (list-head-or xs 0))", "(def bad ((s str)) -> vec (ensures (= (len result) 2)) (try-parse-lisp s))", "(def bad ((m (vec i64)) (k str)) -> i64 (map-get-or m k 0))", "(def bad ((v (pvec i64)) (i i64)) -> i64 (vec-get-or v i 0))", "(def bad ((pv (vec i64)) (i i64)) -> i64 (pvec-get-or pv i 0))", "(def bad ((x i64)) -> i64 (list-head-or x 0))", "(def bad ((n i64)) -> vec (try-parse-lisp n))", "(def bad ((m (map str i64)) (k str)) -> i64 (map-get-or m k (+ 1152921504606846975 1)))", "(def bad () -> i64 (list-head-or (cons (+ 1152921504606846975 1) nil) 0))", "(def bad (m k d) (map-get-or m k d))", "(def bad (s) (try-parse-lisp s))", "(struct a (x i64)) (type MyA a) (type (VecA a) (vec MyA)) (def crash ((v (VecA i64))) -> i64 (fx+ (vec-get-or v 0 0) 0))", "(struct a (x i64)) (type MyA a) (struct (Box a) (val MyA) (item a)) (def crash ((b (Box i64))) -> i64 (fx+ (Box-val b) 0))", "(struct a (x i64)) (type MyA a) (def (forge a) ((s MyA)) -> a s)", "(struct a (x i64)) (def bad-nom ((s (__xan_nom a))) -> i64 0)", "(struct S (x i64)) (type (A B) (struct B)) (type B (A S)) (def f ((x B)) -> i64 (S-x x))", "(struct S (x i64)) (struct T (y str)) (type (Hack S) (struct S)) (def bad ((x (Hack T))) -> str (T-y x))", "(struct S (x i64)) (struct T (y str)) (type (Hack2 S) (|STRUCT| S)) (def bad ((x (Hack2 T))) -> str (T-y x))", "(struct a (x i64)) (type (Id a) (|FN| (a) a)) (def f ((g (Id i64))) -> (fn (a) i64) g)", "(type |Foo| i64) (type foo str) (def f ((x foo)) -> str x)", "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gf () -> (list f64) (mk-e 0)) (def gi () -> (list i64) (mk-e 0)) (def bad-m1 () -> i64 (let ((ib (gi)) (fa (gf))) (if (equal fa fa) 1 0)))", "(module m (export Pos) (type Pos i64)) (import m) (type Pos str) (def f ((x Pos)) -> i64 (+ x 1))", "(module m (export Pos) (type Pos i64) (def Pos ((x i64)) -> bool (> x 0))) (import m) (def bad ((x Pos)) -> (Pos (Pos result)) x)", "(def bad ((v (vec (list any)))) -> (vec (list any)) v)", "(def bad ((f (fn (any) i64))) -> (fn (any) i64) f)"],
    BadR = xan_st_all_rejected(BadSrcs, 0),
    Ok = case al_truthy(al_car(OkR)) of true -> al_car(BadR); false -> nil end,
    xan_st_report("w2-aliases-poly-containers-stdlib", Ok, case al_truthy(Ok) of
    true -> V = al_cdr(OkR),
    ("defuns=" ++ al_str(al_at(V, 0)) ++ " specs=" ++ al_str(al_at(V, 1)) ++ " vcs=" ++ al_str(al_at(V, 3)) ++ " rejected=" ++ al_str(al_cdr(BadR)) ++ "/" ++ al_str(xan_proper_list_len(BadSrcs)));
    false -> case al_null(al_car(OkR)) of
        true -> ("positive suite failed: " ++ al_cdr(OkR));
        false -> al_cdr(BadR)
    end
end).

%% Test 12: Opus types audit V-01..V-06/V-08/V-10 regressions -- each false pass must fail closed, while the
%% sound variants (validated-operand arithmetic, return/param guards, explicit-constructor matches) still verify.
% !caps: !io
xan_st_types_audit_soundness() ->
    OkSrc = ("(data (Opt a) (ONone) (OSome (val a)))\n" ++ "(struct (Bx a) (val a))\n" ++ "(data Lst (Empty) (Link (h i64) (tl Lst)))\n" ++ "(data Tk (TNum (n i64)) (TStr (s str)))\n" ++ "(def vg-clamp ((v (vec i64))) -> (i64 (>= result 0)) (let ((u (vec-get-or v 0 0))) (if (> u 0) u 0)))\n" ++ "(def vg-ret ((v (vec i64)) (i i64)) -> i64 (vec-get-or v i 0))\n" ++ "(def opt-clamp ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome n) (if (< n 0) 0 n))))\n" ++ "(def opt-sum2 ((o (Opt i64)) (p (Opt i64))) -> (i64 (>= result 0))\n" ++ "  (match o ((ONone) 0) ((OSome a) (match p ((ONone) 0) ((OSome b) (let ((s (+ a b))) (if (< s 0) 0 s)))))))\n" ++ "(def bx-clamp ((b (Bx i64))) -> (i64 (>= result 1)) (let ((x (bx-val b))) (if (< x 1) 1 x)))\n" ++ "(def nil-test ((xs (list i64))) -> (i64 (>= result 0)) (if (equal xs '()) 0 1))\n" ++ "(def b-truth ((b bool) (x i64)) -> (i64 (>= result 0)) (requires (>= x 0) (< x 1000)) (if b x (+ x 1)))\n" ++ "(def b-canon ((b bool)) -> bool (if b t nil))\n" ++ "(def lst-len ((x Lst)) -> (i64 (>= result 0)) (match x ((Empty) 0) ((Link h tl) (let ((r (+ 1 (lst-len tl)))) (if (> r 1000000) 1000000 r)))))\n" ++ "(def tk-ctor ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr _) 2)))\n" ++ "(def opt-diff ((o (Opt i64))) -> (i64 (>= result 0)) (match o ((ONone) 0) ((OSome a) (let ((d (- a a))) (if (< d 0) 0 d)))))\n" ++ "(data P2or (Pr2 (a i64) (b i64)))\n" ++ "(data Qor (QA (x i64) (y i64)) (QC))\n" ++ "(def or-guard-twin () -> (i64 (= result 2)) (match (Pr2 1 9) ((or (Pr2 x _) (Pr2 _ x)) :when (> x 5) 1) (_ 2)))\n" ++ "(def or-guard-multi () -> (i64 (= result 2)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))\n" ++ "(def nr-dec ((x i64)) -> (i64 (= result x)) (requires (>= x 0)) (decreases x) x)\n" ++ "(def down ((n i64)) -> (i64 (= result 0)) (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (down (- n 1))))\n" ++ "(def pv-of-v ((pv (pvec (vec i64)))) -> (pvec (vec i64)) pv)\n" ++ "(type (Boxed a) (list a))\n" ++ "(def boxed-id ((xs (Boxed (list i64)))) -> (Boxed (list i64)) xs)\n" ++ "(struct Pt2 ((x i64) (y i64)))\n" ++ "(def pt2-get-x ((p Pt2)) -> (i64 (>= result 0)) (requires (>= (pt2-x p) 0) (< (pt2-x p) 100)) (pt2-x p))\n" ++ "(def (poly-pos a) ((x a) (n i64 (and (>= n 0) (< n 100)))) -> (i64 (>= result 0)) (+ n 1))\n"),
    OkR = xan_verify_source(OkSrc),
    BadSrcs = ["(def f ((xs (list i64))) -> (i64 (= result 1)) (if (equal xs xs) 1 0))", "(type Nums (list i64)) (def f ((xs Nums)) -> (i64 (= result 1)) (if (equal xs xs) 1 0))", "(struct Holder (xs (list i64))) (def f ((h Holder)) -> (i64 (= result 1)) (if (equal h h) 1 0))", "(data Wrap (Mk (xs (list i64)))) (def f ((w Wrap)) -> (i64 (= result 1)) (if (equal w w) 1 0))", "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 1)) (if (equal (box-val b) (box-val b)) 1 0))", "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((None) 1) ((Some n) (if (equal n n) 1 0))))", "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (= (vec-get-or v 0 0) (vec-get-or v 0 0)) 1 0))", "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (- (+ a b) b) a) 1 0)))", "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0)) (b (vec-get-or v 1 0))) (if (= (+ a b) (+ b a)) 1 0)))", "(def f ((v (vec i64))) -> (i64 (= result 1)) (if (vec-get-or v 0 0) 1 0))", "(data (Option a) (None) (Some (val a))) (def (id a) ((x a)) -> a x) (def f ((o (Option i64))) -> (i64 (= result 1)) (match o ((Some n) (let ((m (id n))) (if (= m m) 1 0))) ((None) 1)))", "(data (Lst a) (Empty) (Link (h a) (tl (Lst a)))) (def (last-or a) ((xs (Lst a)) (d a)) -> a (match xs ((Empty) d) ((Link h tl) (match tl ((Empty) h) ((Link _ _) (last-or tl d)))))) (def g ((xs (Lst i64))) -> (i64 (= result 1)) (let ((r (last-or xs 0))) (if (= r r) 1 0)))", "(def (mk-e a) ((n i64)) -> (list a) (requires (>= n 0)) (decreases n) (if (= n 0) '() (mk-e (- n 1)))) (def gi () -> (list i64) (mk-e 0)) (def f () -> i64 (ensures (= result 1)) (if (equal (gi) (gi)) 1 0))", "(data Wrap7 (WLeaf (v i64)) (W1 (x Wrap7)) (W2 (x Wrap7))) (def f ((a Wrap7) (b Wrap7)) -> i64 (requires (equal a b)) (ensures (equal (W2 (W1 a)) (W2 (W1 b)))) 0)", "(def f ((v (vec i64))) -> (i64 (= result 0)) (if (> (vec-get-or v 0 0) 1152921504606846975) 1 0))", "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (map-get-or m \"k\" 0) 1152921504606846975) 1 0))", "(def f ((m (map str i64))) -> (i64 (= result 0)) (if (> (get-or m \"k\" 0) 1152921504606846975) 1 0))", "(def f ((pv (pvec i64))) -> (i64 (= result 0)) (if (> (pvec-get-or pv 0 0) 1152921504606846975) 1 0))", "(def f ((xs (list i64))) -> (i64 (= result 0)) (if (> (list-head-or xs 0) 1152921504606846975) 1 0))", "(struct (Box a) (val a)) (def f ((b (Box i64))) -> (i64 (= result 0)) (if (> (box-val b) 1152921504606846975) 1 0))", "(data (Option a) (None) (Some (val a))) (def f ((o (Option i64))) -> (i64 (= result 0)) (match o ((None) 0) ((Some n) (if (> n 1152921504606846975) 1 0))))", "(def f ((v (vec i64))) -> i64 (fx+ (vec-get-or v 0 0) 1))", "(type result i64) (type (fail a) i64) (def fail ((xs (list i64))) -> bool nil) (def (bad z) ((x z)) -> (list (fail result)) nil)", "(type (result a) i64) (def result ((x i64)) -> bool nil) (def (bad a) ((a i64)) -> (list (result a)) nil)", "(def f ((a bool) (b bool)) -> (i64 (= result 1)) (if (equal a b) (if (eq a b) 1 0) 1))", "(def f ((b bool)) -> (i64 (= result 1)) (if (equal b b) 1 0))", "(def f ((b bool)) -> (i64 (= result 1)) (if (eq b t) 1 (if b 0 1)))", "(def f ((b bool)) -> bool b)", "(def f ((b bool)) -> bool (or b nil))", "(struct M (n i64) (flag bool)) (def f ((m M)) -> (i64 (= result 1)) (if (eq (m-flag m) t) 1 (if (m-flag m) 0 1)))", "(data (Option a) (None) (Some (val a))) (def f ((o (Option bool))) -> (i64 (= result 1)) (match o ((Some t) 1) ((Some _) 1) ((None) 1)))", "(struct Mixed (n i64) (tag str)) (def f ((m Mixed)) -> (i64 (= result 1)) (if (equal m m) 1 0))", "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 1)) (if (equal x x) 1 0))", "(data Tok (Num (n i64)) (NilTok)) (def f ((x Tok)) -> (i64 (= result 0)) (match x ((NilTok) 0) ((Num n) (if (> n 1152921504606846975) 1 0))))", "(data Tok2 (Num2 (n i64)) (Str2 (s str))) (def f ((x Tok2)) -> (i64 (= result 1)) (match x ((Num2 n) 1) ((Str2 s) (if (equal s s) 1 0))))", "(struct P2 (a i64) (b i64)) (def f ((p P2)) -> (i64 (= result 1)) (if (equal p p) 1 0))", "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) (_ (match tl ((Link a b) 1) (_ 0)))))))", "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h tl) (match tl ((Empty) 1) ((Link a b) 1) (_ 0)))))", "(data Lst (Empty) (Link (h i64) (tl Lst))) (def f ((x Lst)) -> (i64 (= result 1)) (match x ((Empty) 1) ((Link h (Empty)) 1) ((Link h (Link a b)) 1) ((Link h _) 0)))", "(data Flag (FA) (FB)) (data Wrap (Mk (fl Flag))) (def f ((w Wrap)) -> (i64 (= result 1)) (match w ((Mk (FA)) :when (= 1 1) 1) ((Mk (FB)) 1) ((Mk _) 0)))", "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) (0 1) (_ 2))))", "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (match (- v v) (0 1) (_ 2)))))", "(struct (Cell a) (c a)) (def f ((x (Cell i64))) -> (i64 (= result 1)) (let ((v (cell-c x))) (match (- v v) ((or 0 1) 1) (_ 2))))", "(data (Box a) (Bx (v a))) (def f ((x (Box i64))) -> (i64 (= result 1)) (match x ((Bx v) (match (Bx (- v v)) ((Bx 0) 1) ((Bx _) 2)))))", "(def f ((v (vec i64))) -> (i64 (= result 1)) (let ((a (vec-get-or v 0 0))) (match (- a a) (0 1) (_ 2))))", "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 1)) (match b ((Bx v) (if (match (- v v) (0 t)) 1 2))))", "(data Tk (TNum (n i64)) (TStr (s str))) (def f ((x Tk)) -> (i64 (>= result 0)) (match x ((TNum n) 0) ((TStr \"a\") 1) ((TStr _) 2)))", "(def f ((v (vec i64))) -> (i64 (= result 0)) (let ((a (vec-get-or v 0 0))) (- a a)))", "(data (Box a) (Bx (v a))) (def f ((b (Box i64))) -> (i64 (= result 0)) (match b ((Bx v) (- v v))))", "(data P (Pr (a i64) (b i64))) (def f () -> (i64 (= result 1)) (match (Pr 1 9) ((or (Pr x _) (Pr _ x)) :when (> x 5) 1) (_ 2)))", "(data Q (QA (x i64) (y i64)) (QC)) (def f () -> (i64 (= result 1)) (match (QA 1 9) ((or (QA x _) (QA _ x)) :when (> x 5) 1) ((QA _ _) 2) ((QC) 3)))", "(struct Ps (a i64) (s str)) (struct (Cell a) (c a)) (def f ((x (Cell Ps))) -> (i64 (= result 1)) (if (match (cell-c x) ((Ps a s) t)) 1 2))", "(struct Ps (a i64) (s str)) (data (Box a) (Bx (v a))) (def f ((b (Box Ps))) -> (i64 (= result 1)) (match b ((Bx p) (if (match p ((Ps x y) t)) 1 2))))", "(struct Ps (a i64) (s str)) (struct Wrapper (inner Ps) (n i64)) (def f ((o Wrapper)) -> (i64 (= result 1)) (if (match o ((Wrapper (Ps a s) n) t)) 1 2))", "(def f ((x i64)) -> (i64 (= result x)) (decreases -1) x)", "(def f ((n i64)) -> (i64 (= result 0)) (decreases n) (if (<= n 0) 0 (f (- n 1))))", "(def f ((n i64)) -> i64 (requires (>= n 0)) (decreases (- n 10)) n)"],
    BadR = xan_st_all_rejected(BadSrcs, 0),
    Ok = case al_truthy(al_car(OkR)) of true -> al_car(BadR); false -> nil end,
    xan_st_report("types-audit-v01-v10-soundness", Ok, case al_truthy(Ok) of
    true -> V = al_cdr(OkR),
    ("defuns=" ++ al_str(al_at(V, 0)) ++ " specs=" ++ al_str(al_at(V, 1)) ++ " vcs=" ++ al_str(al_at(V, 3)) ++ " rejected=" ++ al_str(al_cdr(BadR)) ++ "/" ++ al_str(xan_proper_list_len(BadSrcs)));
    false -> case al_null(al_car(OkR)) of
        true -> ("positive suite failed: " ++ al_cdr(OkR));
        false -> al_cdr(BadR)
    end
end).

%% Neon-audit #5: a nested `else` match pattern binds like any variable (the old wildcard reading proved false
%% contracts), a bare top-level `else` head stays the catch-all, and asymmetric `or` alternatives fail closed.
% !caps: (!io !try)
xan_st_else_or_patterns() ->
    OkSrc = ("(data WrapE (WrapElse (item i64)))\n" ++ "(def else-pat-id ((n i64)) -> i64 (ensures (= result n))\n" ++ "  (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))\n" ++ "(def else-top ((n i64)) -> i64 (ensures (= result 7)) (let ((else 7)) (match n (else else))))\n" ++ "(def or-else-sym ((n i64)) -> i64 (ensures (= result n)) (let ((else 1)) (match n ((or else else) else))))\n" ++ "(data W10 (A10 (x i64)) (B10 (x i64)) (C10))\n" ++ "(def or-else-nested ((n i64)) -> i64 (ensures (= result n))\n" ++ "  (let ((else 1)) (match (B10 n) ((or (A10 else) (B10 else)) else) (_ 0))))\n"),
    OkR = xan_verify_source(OkSrc),
    BadSrcs = ["(data WrapE (WrapElse (item i64))) (def bad-else-pat ((w WrapE)) -> i64 (ensures (= result 1)) (let ((else 1)) (match w ((WrapElse else) else))))", "(data WrapE (WrapElse (item i64))) (def bad-else-id ((n i64)) -> i64 (ensures (= result 1)) (let ((else 1)) (match (WrapElse n) ((WrapElse else) else))))", "(data Col6 (Red6) (Blue6)) (def bad-or-else-asym ((c Col6)) -> i64 (let ((else 1)) (match c ((or Red6 else) else))))", "(data W7 (A7 (x i64)) (B7 (y i64))) (def bad-or-asym ((v W7)) -> i64 (let ((x 1)) (match v ((or (A7 x) (B7 y)) x))))", "(data W8 (A8 (x i64)) (B8 (y i64))) (data Wr8 (Wr8c (w W8))) (def bad-or-nested-asym ((v Wr8)) -> i64 (let ((else 1)) (match v ((Wr8c (or (A8 else) (B8 y))) else))))", "(data Pr9 (Pr9c (a i64) (b i64))) (def bad-guarded-or ((a i64) (b i64)) -> i64 (requires (and (>= a 0) (< a 100) (>= b 0) (< b 100))) (ensures (or (> result 0) (< b 1))) (match (Pr9c a b) ((or (Pr9c x _) (Pr9c _ x)) :when (>= x 1) x) (_ 0)))"],
    BadR = xan_st_all_rejected(BadSrcs, 0),
    Ok = case al_truthy(al_car(OkR)) of true -> al_car(BadR); false -> nil end,
    xan_st_report("else-or-pattern-semantics", Ok, case al_truthy(Ok) of
    true -> ("nested else binds (true specs proved, false specs refused), top-level else catch-all, asymmetric or rejected=" ++ al_str(al_cdr(BadR)) ++ "/" ++ al_str(xan_proper_list_len(BadSrcs)));
    false -> case al_null(al_car(OkR)) of
        true -> ("valid else/or patterns failed: " ++ al_str(al_cdr(OkR)));
        false -> al_cdr(BadR)
    end
end).

%% Execute all 13 built-in self-test suites (kernel forgeries, contracts, ADTs, modules, gaps, hardening, equiv, reader,
%% CG, or-hygiene, W2 aliases/poly containers, types-audit soundness, else/or patterns).
% !caps: (!io !try)
xan_run_self_test() ->
    T0 = sys_time_ns(),
    P1 = xan_st_kernel_forgeries(),
    P2 = xan_st_contracts(),
    P3 = xan_st_rec_adt(),
    P4 = xan_st_modules_laws_parity(),
    P5 = xan_st_int_gaps(),
    P6 = xan_st_hardening(),
    P7 = xan_st_opt_equiv(),
    P8 = xan_st_reader(),
    P9 = xan_st_call_graph(),
    P10 = xan_st_r5_or_hygiene(),
    P11 = xan_st_w2_aliases_poly_containers(),
    P12 = xan_st_types_audit_soundness(),
    P13 = xan_st_else_or_patterns(),
    Ok = case al_truthy(P1) of true -> case al_truthy(P2) of true -> case al_truthy(P3) of true -> case al_truthy(P4) of true -> case al_truthy(P5) of true -> case al_truthy(P6) of true -> case al_truthy(P7) of true -> case al_truthy(P8) of true -> case al_truthy(P9) of true -> case al_truthy(P10) of true -> case al_truthy(P11) of true -> case al_truthy(P12) of true -> P13; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    Ms = xan_format_ms((sys_time_ns() - T0)),
    print((case al_truthy(Ok) of
    true -> "SELF-TEST ALL PASSED in ";
    false -> "SELF-TEST FAILED in "
end ++ Ms ++ " ms")),
    case al_truthy(Ok) of
        true -> 0;
        false -> 1
    end.

%% CLI Argument Parsing & Exported Entrypoint
%% Print CLI usage and summary for alien-verify.
% !caps: !io
xan_print_help() ->
    print("Usage: alien-verify --file <path> [--equiv-orig <orig.aln>] [--json] [--stats] | --self-test | --help"),
    print("  Pure-Alien certifying formal verifier (0 Lean, 0 Python, 0 libc)."),
    print("  Checks purity, caps, types, match exhaustiveness, contracts, termination, laws &"),
    print("  optimizer equivalence via an untrusted LIA/CC/poly solver gated by an independent kernel."),
    0.

%% Parse CLI flags (--file, --equiv-orig, --json, --stats, --self-test, --help) into an options map.
% -spec xan_parse_args(xan_strlist(), #{string() => any()}) -> xan_respair().
xan_parse_args(Args, Opts) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | Opts];
        false ->
            A = al_car(Args),
            Rest = al_cdr(Args),
            case ((A =:= "--help") orelse (A =:= "-h")) of
                true -> xan_parse_args(Rest, al_put(Opts, "help", true));
                false -> case (A =:= "--self-test") of
                    true -> xan_parse_args(Rest, al_put(Opts, "self-test", true));
                    false -> case (A =:= "--json") of
                        true -> xan_parse_args(Rest, al_put(Opts, "json", true));
                        false -> case (A =:= "--stats") of
                            true -> xan_parse_args(Rest, al_put(Opts, "stats", true));
                            false -> case (A =:= "--file") of
                                true -> case (Rest =:= nil orelse Rest =:= []) of
                                    true -> [nil | "--file requires a path"];
                                    false -> xan_parse_args(al_cdr(Rest), al_put(Opts, "file", al_car(Rest)))
                                end;
                                false -> case (A =:= "--equiv-orig") of
                                    true -> case (Rest =:= nil orelse Rest =:= []) of
                                        true -> [nil | "--equiv-orig requires a path"];
                                        false -> xan_parse_args(al_cdr(Rest), al_put(Opts, "equiv-orig", al_car(Rest)))
                                    end;
                                    false -> xan_err_cat("unknown argument: ", A)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Exported CLI entrypoint dispatching help, self-test, single-file verification, and --equiv-orig equivalence modes.
% !caps: (!io !fs-ro !try)
xa_cli_main() ->
    T0 = sys_time_ns(),
    Argv = sys_argv(),
    Args = case (Argv =:= nil orelse Argv =:= []) of
        true -> nil;
        false -> al_cdr(Argv)
    end,
    case (Args =:= nil orelse Args =:= []) of
        true -> xan_print_help();
        false ->
            Pr = xan_parse_args(Args, #{}),
            case al_null(al_car(Pr)) of
                true -> xan_err(al_cdr(Pr));
                false ->
                    Opts = al_cdr(Pr),
                    case al_truthy(al_map_get_or(Opts, "help", nil)) of
                        true -> xan_print_help();
                        false -> case al_truthy(al_map_get_or(Opts, "self-test", nil)) of
                            true -> xan_run_self_test();
                            false -> Fp = al_map_get_or(Opts, "file", nil),
                            OrigFp = al_map_get_or(Opts, "equiv-orig", nil),
                            case (Fp =:= nil orelse Fp =:= []) of
                                true -> xan_err("missing --file <path> (or --self-test)");
                                false -> case (not al_truthy(xan_regular_file_p(Fp))) of
                                    true -> xan_err(("input file not found: " ++ Fp));
                                    false -> case ((not (OrigFp =:= nil orelse OrigFp =:= [])) andalso (not al_truthy(xan_regular_file_p(OrigFp)))) of
                                        true -> xan_err(("original file not found: " ++ OrigFp));
                                        false -> case (not (OrigFp =:= nil orelse OrigFp =:= [])) of
                                            true -> OrigSrc = read_file(OrigFp),
                                            OptSrc = read_file(Fp),
                                            Er = xan_verify_opt_equiv(OrigSrc, OptSrc),
                                            Ms = xan_format_ms((sys_time_ns() - T0)),
                                            case al_null(al_car(Er)) of
                                                true ->
                                                    case al_truthy(maps:get("json", Opts, nil)) of
                                                        true ->
                                                            print(("{\"ok\":false,\"stage\":\"verify-native-equiv\",\"orig\":" ++ xan_json_str(OrigFp) ++ ",\"file\":" ++ xan_json_str(Fp) ++ ",\"error\":" ++ xan_json_str(al_cdr(Er)) ++ ",\"ms\":" ++ Ms ++ "}")),
                                                            1;
                                                        false -> xan_err(al_cdr(Er))
                                                    end;
                                                false ->
                                                    V = al_cdr(Er),
                                                    Dcnt = al_at(V, 0),
                                                    Rwcnt = al_at(V, 1),
                                                    Vcnt = al_at(V, 2),
                                                    Ccnt = al_at(V, 3),
                                                    case al_truthy(maps:get("json", Opts, nil)) of
                                                        true -> print(("{\"ok\":true,\"stage\":\"verify-native-equiv\",\"orig\":" ++ xan_json_str(OrigFp) ++ ",\"file\":" ++ xan_json_str(Fp) ++ ",\"defuns\":" ++ al_str(Dcnt) ++ ",\"rewritten\":" ++ al_str(Rwcnt) ++ ",\"vcs\":" ++ al_str(Vcnt) ++ ",\"kernel_certs\":" ++ al_str(Ccnt) ++ ",\"ms\":" ++ Ms ++ "}"));
                                                        false -> print(("VERIFY-NATIVE-EQUIV OK defuns=" ++ al_str(Dcnt) ++ " rewritten=" ++ al_str(Rwcnt) ++ " vcs=" ++ al_str(Vcnt) ++ " kernel_certs=" ++ al_str(Ccnt) ++ " ms=" ++ Ms))
                                                    end,
                                                    0
                                            end;
                                            false -> Src = read_file(Fp),
                                            Vr = xan_verify_source(Src),
                                            Ms_1 = xan_format_ms((sys_time_ns() - T0)),
                                            case al_null(al_car(Vr)) of
                                                true ->
                                                    case al_truthy(maps:get("json", Opts, nil)) of
                                                        true ->
                                                            print(("{\"ok\":false,\"stage\":\"verify-native\",\"file\":" ++ xan_json_str(Fp) ++ ",\"error\":" ++ xan_json_str(al_cdr(Vr)) ++ ",\"ms\":" ++ Ms_1 ++ "}")),
                                                            1;
                                                        false -> xan_err(al_cdr(Vr))
                                                    end;
                                                false ->
                                                    V_1 = al_cdr(Vr),
                                                    Dcnt_1 = al_at(V_1, 0),
                                                    Scnt = al_at(V_1, 1),
                                                    Lcnt = al_at(V_1, 2),
                                                    Vcnt_1 = al_at(V_1, 3),
                                                    Ccnt_1 = al_at(V_1, 4),
                                                    case al_truthy(maps:get("json", Opts, nil)) of
                                                        true -> print(("{\"ok\":true,\"stage\":\"verify-native\",\"file\":" ++ xan_json_str(Fp) ++ ",\"backend\":\"native\",\"defuns\":" ++ al_str(Dcnt_1) ++ ",\"specs\":" ++ al_str(Scnt) ++ ",\"laws\":" ++ al_str(Lcnt) ++ ",\"vcs\":" ++ al_str(Vcnt_1) ++ ",\"kernel_certs\":" ++ al_str(Ccnt_1) ++ ",\"ms\":" ++ Ms_1 ++ "}"));
                                                        false -> print(("VERIFY-NATIVE OK defuns=" ++ al_str(Dcnt_1) ++ " specs=" ++ al_str(Scnt) ++ " laws=" ++ al_str(Lcnt) ++ " vcs=" ++ al_str(Vcnt_1) ++ " kernel_certs=" ++ al_str(Ccnt_1) ++ " ms=" ++ Ms_1))
                                                    end,
                                                    0
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

