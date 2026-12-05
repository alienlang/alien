% [Alien pure view (erlang) | 487 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_euv_push_case/2, xa_euv_sym_in_list_p/2, xa_euv_bnds_has_p/2, xa_euv_push_letstar/4, xa_euv_loop/2, xa_exprs_use_var_p/2, xa_o2_ord_push_letstar/3, xa_o2_collect_rhss/2, xa_o2_inline_banned_head_p/1, xa_o2_inline_ast_loop/6, xa_o2_cc_inc/2, xa_o2_cc_get/2, xa_o2_cc_scan/4, xa_o2_cc_defuns/3, xa_o2_is_var_p/2, xa_o2_slice_call_p/1, xa_o2_simple_imm_p/5, xa_o2_imm_name/1, xa_o2_any_shad_p/4, xa_o2_sc_add_one/2, xa_o2_sc_add_list/2, xa_o2_sc_all_syms_p/1, xa_o2_sc_let_bnds_ok_p/1, xa_o2_sc_seq_comb/2, xa_o2_sc_br_comb/2, xa_o2_sc_seq/11, xa_o2_sc_cond/8, xa_o2_sc_case_cls/10, xa_o2_sc_letstar/10, xa_o2_sc_consumer_p/5, xa_o2_sc_consumer/9, xa_o2_sc_eval/8, xa_o2_sc_form/9, xa_o2_sc_cont/6, xa_o2_srw_list/7, xa_o2_srw_clauses/7, xa_o2_srw_letstar/8, xa_o2_srw_eval/7, xa_o2_srw_consumer/8, xa_o2_srw_form/9, xa_o2_srw_cont/6, xa_o2_is_false_lit_p/1, xa_o2_pure_atom_p/1, xa_o2_pure_atom_lex_p/2, xa_o2_all_pure_lex_p/2, xa_o2_fixnum_lit_p/1, xa_o2_not_call_arg/2, xa_o2_is_true_lit_p/2, xa_o2_simplify_if/4, xa_o2_simplify_fx2/5, xa_o2_simplify_sra/5, xa_o2_const_atom_p/1, xa_o2_shadowed_p/2, xa_o2_bshad_put/2, xa_o2_bshad_names/2, xa_o2_bshad_bnds/2, xa_o2_bshad_fns/2, xa_o2_bshad_loop/2, xa_o2_slice_call_sh/3, xa_o2_simplify_slice_call/5, xa_o2_eq_sym_q/1, xa_o2_const_eq_key/2, xa_o2_simplify_eq/4, xa_o2_simplify_and_loop/3, xa_o2_simplify_and/2, xa_o2_simplify_or_loop/3, xa_o2_simplify_or/2, xa_o2_case_datum_key/1, xa_o2_case_datums_match/2, xa_o2_case_find_loop/2, xa_o2_simplify_case/4, xa_o2_simplify_call/3, xa_o2_simplify_call_core/3, xa_o2_zip_bnds/3, xa_o2_simplify_mvlet/3, xa_o2_wrap_body_exprs/1, xa_o2_let_other_binds_p/4, xa_o2_trapfree_op_p/2, xa_o2_trapfree_pure_p/2, xa_o2_funs_pure_raw_p/5, xa_o2_tf_typ_match_p/4, xa_o2_raw_i64_struct_p/2, xa_o2_raw_i64_ctor_body_p/3, xa_o2_sfenv_init_params/5, xa_o2_sfenv_shadow/2, xa_o2_sf_len_op_p/1, xa_o2_sf_fx_op_p/2, xa_o2_sf_small_int_bi_p/2, xa_o2_sf_cond_exprs/5, xa_o2_sf_eval/6, xa_o2_sf_cont/3, xa_o2_strict_fixnum_p/7, xa_o2_tf_args_match_p/8, xa_o2_tf_fx_op_p/2, xa_o2_tf_len_typ_p/2, xa_o2_tf_safe_bi_p/9, xa_o2_tf_all_fixnum_p/7, xa_o2_tf_cond_kw_p/4, xa_o2_tf_push_xs/5, xa_o2_tf_push_cond/7, xa_o2_tf_push_case/5, xa_o2_tf_bind_let/13, xa_o2_tf_push_letstar/10, xa_o2_tf_loop/8, xa_o2_tf_pure_in_p/6, xa_o2_cse_raw_struct_p/2, xa_o2_cse_boxed_struct_or_adt_p/2, xa_o2_ctx_hasraw_p/1, xa_o2_cse_bi1_p/1, xa_o2_cse_bi2_p/5, xa_o2_cse_op_ok_p/7, xa_o2_cse_args_info/7, xa_o2_cse_other_binds_p/4, xa_o2_cse_any_shad_p/2, xa_o2_cse_push_letstar/5, xa_o2_cse_occurs_loop/3, xa_o2_cse_rw_list/6, xa_o2_cse_rw_clauses/6, xa_o2_cse_rw_letstar/7, xa_o2_cse_rw_eval/6, xa_o2_cse_rw_form/8, xa_o2_cse_rw_cont/5, xa_o2_try_cse_in/11, xa_o2_copy_prop_rhs_p/6, xa_o2_special_head_p/1, xa_o2_copy_prop_sym_name/1, xa_o2_fn_uniq_names/4, xa_o2_uniq_param_names/3, xa_uq_wrap_p/1, xa_o2_uniq_bnds_add/2, xa_o2_uniq_binders_loop/2, xa_o2_uniq_sym_p/2, xa_o2_var_not_bound_loop/2, xa_o2_var_not_bound_in_p/2, xa_o2_subst_list/5, xa_o2_subst_clauses/5, xa_o2_subst_letstar/6, xa_o2_subst_eval/5, xa_o2_noncall_head_p/1, xa_o2_subst_form/7, xa_o2_subst_cont/4, xa_o2_subst_exprs/3, xa_o2_bnd_names_has_p/2, xa_o2_let_bnd_names/2, xa_o2_try_copy_prop_let/9, xa_o2_try_copy_prop_letstar/7, xa_o2_all_trapfree_pure_rhss_p/2, xa_o2_try_sink_slice/7, xa_o2_sra_used_loop/2, xa_o2_sra_used_init/3, xa_o2_sra_fresh_sym/5, xa_o2_sra_mk_syms/8, xa_o2_rw_infer_typ/4, xa_o2_sra_all_typ_p/5, xa_o2_sra_tag_const_p/1, xa_o2_sra_rhs_spec/5, xa_o2_sra_valid_read_p/7, xa_o2_sra_push_check/5, xa_o2_sra_push_cond_chk/5, xa_o2_sra_push_case_chk/5, xa_o2_sra_letstar_chk/6, xa_o2_sra_check_loop/5, xa_o2_sra_repl_val/5, xa_o2_sra_rw_list/9, xa_o2_sra_rw_clauses/9, xa_o2_sra_rw_letstar/10, xa_o2_sra_rw_eval/9, xa_o2_sra_rw_cont/7, xa_o2_try_sra/11, xa_o2_rw_strict_fixnum_p/6, xa_o2_rw_elem_types_loop/5, xa_o2_rw_vec_elem_types/5, xa_o2_rw_bind_let_cvenv/8, xa_o2_rw_bind_let_tenv/5, xa_o2_rw_bind_let_sfenv/8, xa_o2_simplify_let_loop/12, xa_o2_simplify_letstar_loop/7, xa_o2_simplify_let_with/11, xa_o2_rw_list/9, xa_o2_rw_clauses/9, xa_o2_rw_let/10, xa_o2_rw_cond/10, xa_o2_rw_eval/9, xa_o2_rw_cont/5, xa_o2_ctor_param_idx/3, xa_o2_ctor_subst_eval/4, xa_o2_ctor_subst_list/4, xa_o2_ctor_subst_cont/4, xa_o2_quoted_sym_p/1, xa_o2_var_call1_p/3, xa_o2_vec_ref0_p/2, xa_o2_ctor_direct_elems_p/3, xa_o2_ctor_arg_match_p/8, xa_o2_ctor_args_ok_p/8, xa_o2_ctor_all_syms_unshad_p/2, xa_o2_ctor_syms_unshad_tenv_p/3, xa_o2_ctor_no_param_collide_p/2, xa_o2_ctor_body_hygienic_p/5, xa_o2_pred_tail_match_p/3, xa_o2_adt_acc_body_p/3, xa_o2_pred_body_p/3, xa_o2_ctor_local_immut_sym_p/3, xa_o2_ctor_ret_ok_p/9, xa_o2_ctor_field_proven_p/11, xa_o2_try_expand_ctor_call/7, xa_o2_rw_fixpt_pseed/10, xa_o2_rw_defuns_loop_mres/14, xa_o2_is_cdr_of_p/2, xa_o2_lin_push_seq/5, xa_o2_lin_push_all_nontail/4, xa_o2_lin_push_cond/5, xa_o2_lin_push_case/5, xa_o2_lin_find_cdr_alias/4, xa_o2_lin_other_rhss/4, xa_o2_lin_let/5, xa_o2_lin_letstar/5, xa_o2_lin_self_arg_k/3, xa_o2_lin_push_other_args/6, xa_o2_lin_loop/5, xa_o2_lin_if/9, xa_o2_lin_safe_read_p/4, xa_o2_check_linear_body/6, xa_o2_lin_reads_unshadowed_p/1, xa_o2_lin_init_flags/11, xa_o2_body_mentions_spine/3, xa_o2_body_mentions_tbl_loop/2, xa_o2_fbip_body_mask_loop/3, xa_o2_fresh_spine_p/3, xa_o2_lin_merge_ext/5, xa_o2_lin_record_call/6, xa_o2_lin_scan_loop/4, xa_o2_lin_scan_defuns/3, xa_o2_lin_ops_shadowed_p/1, xa_o2_lin_collect_names/3, xa_o2_lin_finalize/4, xa_o2_fresh_vec_p/3, xa_o2_vlin_push_seq/5, xa_o2_vlin_push_nontail/4, xa_o2_vlin_push_other_args/6, xa_o2_vlin_push_cond/5, xa_o2_vlin_push_case/5, xa_o2_vlin_let_bnds_ok_p/1, xa_o2_vlin_letstar_step/6, xa_o2_vlin_safe_read_push/6, xa_o2_vlin_self_arg_k/4, xa_o2_vlin_loop/6, xa_o2_check_vlin_body/7, xa_o2_vlin_init_flags/11, xa_o2_vlin_merge_ext/5, xa_o2_vlin_merge_self/7, xa_o2_vlin_record_call/7, xa_o2_vlin_scan_loop/4, xa_o2_vlin_scan_defuns/3, xa_lintbl_cons/1, xa_lintbl_vec/1, xa_lintbl_map/1, xa_lintbl_rev/1, xa_lintbl_noalloc/1, xa_lintbl_total/1, xa_lintbl_bce/1, xa_o2_vlin_finalize/4, xa_o2_fresh_map_p/3, xa_o2_mlin_push_seq/6, xa_o2_mlin_push_nontail/5, xa_o2_mlin_push_values/5, xa_o2_mlin_push_other_args/6, xa_o2_mlin_push_cond/6, xa_o2_mlin_push_case/6, xa_o2_mlin_letstar_step/7, xa_o2_mlin_safe_read_push/7, xa_o2_mlin_self_arg_k/4, xa_o2_mlin_loop/6, xa_o2_check_mlin_body/7, xa_o2_mlin_init_flags/11, xa_o2_mlin_merge_ext/5, xa_o2_mlin_merge_self/7, xa_o2_mlin_record_call/7, xa_o2_mlin_scan_loop/4, xa_o2_mlin_scan_defuns/3, xa_o2_mlin_finalize/4, xa_o2_rlin_ops_shadowed_p/1, xa_o2_rlin_push_seq/5, xa_o2_rlin_push_nontail/4, xa_o2_rlin_other_args/4, xa_o2_rlin_push_cond/5, xa_o2_rlin_push_case/5, xa_o2_rlin_letstar_step/6, xa_o2_rlin_cons_of_p/3, xa_o2_rlin_rev_of_p/3, xa_o2_rlin_values_split/5, xa_o2_rlin_safe_pred_p/4, xa_o2_rlin_loop/5, xa_o2_check_rlin_body/6, xa_o2_rlin_count_sym/3, xa_o2_rlin_init_flags/10, xa_o2_rlin_push3/4, xa_o2_rlin_push_rhss3/4, xa_o2_rlin_push_cond3/4, xa_o2_rlin_push_case3/4, xa_o2_rlin_scan_letstar/4, xa_o2_rlin_self_pass_p/3, xa_o2_rlin_merge_self/7, xa_o2_rlin_record_call/7, xa_o2_rlin_scan_loop/4, xa_o2_rlin_scan_defuns/3, xa_o2_has_raw_struct_loop/1, xa_o2_has_raw_struct_defuns/2, xa_o2_mod_has_raw_struct_p/1, xa_o2_noalloc_builtin1_p/1, xa_o2_noalloc_builtin2_p/3, xa_o2_noalloc_builtin_p/3, xa_o2_noalloc_push_cond/3, xa_o2_noalloc_push_case/3, xa_o2_noalloc_letstar_step/4, xa_o2_noalloc_body_loop/4, xa_o2_noalloc_body_ok_p/5, xa_o2_mres_build/3, xa_o2_noalloc_seed_with/6, xa_o2_noalloc_fixpt_step/7, xa_o2_noalloc_fixpt/4, xa_o2_compute_noalloc_with/3, xa_o2_total_seed_cands_with/9, xa_o2_total_candset_loop/2, xa_o2_total_cand_ok_p/6, xa_o2_total_prefilter/7, xa_o2_total_round_step/9, xa_o2_total_rounds/7, xa_o2_compute_totaltbl_with/2, xa_o2_ptypes_guard_free_p/1, xa_o2_total_guard_free/4, xa_o2_bce_ctr_typ_p/1, xa_o2_bce_len_op_typ/1, xa_o2_bce_ge0_len_op_p/1, xa_o2_bce_unshad_bi_p/3, xa_o2_bce_avl_true/2, xa_o2_bce_del_key/2, xa_o2_bce_env_shad/1, xa_o2_bce_env_tenv/1, xa_o2_bce_env_ge0/1, xa_o2_bce_env_lelen/1, xa_o2_bce_env_ltbnd/1, xa_o2_bce_env_maxk/1, xa_o2_bce_env_mk/6, xa_o2_bce_pred_typ/1, xa_o2_bce_add_ltbnd/3, xa_o2_bce_add_lelen/3, xa_o2_bce_add_maxk/3, xa_o2_bce_cmp_op/2, xa_o2_bce_fx_cmp_op_p/1, xa_o2_bce_known_fix_p/2, xa_o2_bce_len_call_var/4, xa_o2_bce_narrow_cmp_lt/7, xa_o2_bce_narrow_cmp_eq/6, xa_o2_bce_narrow_push/3, xa_o2_bce_narrow_loop/4, xa_o2_bce_narrow/5, xa_o2_bce_var_bounded_p/2, xa_o2_bce_ltbnd_bounded_p/2, xa_o2_bce_expr_bounded_p/4, xa_o2_bce_add_ge0_pair_p/5, xa_o2_bce_arg_ge0_p/4, xa_o2_bce_expr_lelen_pairs/4, xa_o2_bce_wrap_any_vars/2, xa_o2_bce_lelen_match_vk_p/4, xa_o2_bce_names_to_set/2, xa_o2_bce_filter_lelen_vals/3, xa_o2_bce_filter_ltbnd_vals/3, xa_o2_bce_purge_keys/5, xa_o2_bce_purge_targets_benv/2, xa_o2_bce_clear_names_benv/2, xa_o2_bce_shadow_names_benv/3, xa_o2_bce_bind_one_fact/7, xa_o2_bce_add_lelen_list/3, xa_o2_bce_count_bnd/3, xa_o2_bce_bind_let_facts/7, xa_o2_bce_self_pair_ok_p/5, xa_o2_bce_self_filter_lelen/5, xa_o2_bce_filter_ext_lelen/7, xa_o2_bce_self_lelen_ub_p/5, xa_o2_bce_has_pj_in_pairs_p/3, xa_o2_bce_self_step_ge0_p/7, xa_o2_bce_merge_self_ge0/8, xa_o2_bce_merge_ext_ge0/6, xa_o2_bce_mark_esc/2, xa_o2_bce_flags_all_zero_p/1, xa_o2_bce_record_call/10, xa_o2_bce_push_list/4, xa_o2_bce_push_andor/7, xa_o2_bce_push_cond/7, xa_o2_bce_push_case/4, xa_o2_bce_push_letstar/8, xa_o2_bce_push_list_tbl/5, xa_o2_bce_scan_loop/9, xa_o2_bce_seed_lelen/8, xa_o2_bce_seed_lelen_k/7, xa_o2_bce_seed_ge0/5, xa_o2_bce_any_ge0_p/1, xa_o2_bce_init_cands_with/10, xa_o2_bce_seed_fn_lelen/3, xa_o2_bce_seed_fn_ge0/3, xa_o2_bce_fn_benv0/5, xa_o2_bce_scan_defuns_with/9, xa_o2_bce_run_pass_with/10, xa_o2_bce_changed_names/4, xa_o2_bce_fixpt_dirty_with/11, xa_o2_bce_fixpt_with/11, xa_o2_bce_collect_ge0/3, xa_o2_bce_collect_lelen/3, xa_o2_bce_finalize/4, xa_o2_compute_bcetbl_with/4, xa_o2_fbip_seed_all/13, xa_o2_fbip_union_cands/6, xa_o2_fbip_filter_callers/4, xa_o2_lintbl_fbip/8, xa_o2_lintbl_task/1, xa_o2_compute_lintbl_mres/7, xa_ast_depth_push_vec/4, xa_ast_depth_scan_list/4, xa_ast_depth_loop/2, xa_ast_exceeds_depth_p/2, xa_ast_equal_push_vec/4, xa_ast_equal_step/3, xa_ast_equal_p/2, xa_o2_rw_keep_frec_p/1, xa_o2_rw_build_stubs/3, xa_o2_precompute_noalloc_retcnts/5, xa_o2_rw_collect_items/5, xa_o2_rw_chunk_loop/13, xa_o2_rw_chunk_worker/1, xa_o2_split_names_loop/5, xa_o2_mk_rw_tasks_loop/13, xa_o2_apply_rw_updates_mres/5, xa_o2_merge_rw_vec_mres/7, xa_o2_rw_defuns_par_mres/14, xa_o2_transform_mod_mres_opts/3, xa_o2_str_in_list_p/2, xa_o2_param_mlin_p/3, xa_o2_param_rlin_p/3, xa_o2_pre_cap_guard/2, xa_o2_pre_call_cap_guard/3, xa_o2_pre_let_bnds_ok_p/1, xa_o2_pre_push_letstar/4, xa_o2_pre_push_cond/5, xa_o2_pre_push_case/3, xa_o2_pre_special_call_p/2, xa_o2_pre_check_call/9, xa_o2_pre_loop/5, xa_o2_pre_check_defuns_with/5, xa_o2_pre_seed_ffi_externs/2, xa_o2_precheck_mod_with/2, xa_o2_f64abi_count_f64/4, xa_o2_f64abi_bind_params/4, xa_o2_f64abi_st_raw_f64_nf/2, xa_o2_f64abi_raw_acc_fn_info/4, xa_o2_f64abi_expr_typ/6, xa_o2_f64abi_fixexpr_p/7, xa_o2_f64abi_gpr_arg_ok_p/8, xa_o2_f64abi_push_exprs/2, xa_o2_f64abi_all_f64_loop/8, xa_o2_f64abi_all_f64_p/8, xa_o2_f64abi_nonraw_vec_p/3, xa_o2_f64abi_is_f64_expr_p/8, xa_o2_f64abi_gpr_bi_p/10, xa_o2_f64abi_push_all/6, xa_o2_f64abi_push_seq/6, xa_o2_f64abi_push_andor/5, xa_o2_f64abi_push_cond/7, xa_o2_f64abi_bind_let/11, xa_o2_f64abi_bind_letstar/9, xa_o2_f64abi_push_call_args/9, xa_o2_f64abi_body_loop/8, xa_o2_f64abi_fn_ok_p/6, xa_o2_f64abi_seed/5, xa_o2_f64abi_fixpt_step/9, xa_o2_f64abi_fixpt/6, xa_o2_attach_f64abi/1, xa_o2_mv_last_expr/1, xa_cond_is_default_p/2, xa_case_is_def_head_p/1, xa_o2_mv_push_cond/5, xa_o2_mv_push_case/6, xa_o2_single_ret_opaque_p/1, xa_o2_single_ret_call_target/6, xa_o2_single_ret_call/5, xa_o2_single_ret_push/4, xa_o2_single_ret_loop/3, xa_o2_function_single_ret_p/4]).

%% Pushes `case` clause bodies onto the lexical-aware variable-use stack while skipping datum keys.
xa_euv_push_case(Cls, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_euv_push_case(al_cdr(Cls), xa_rev_prepend(al_cdr(Cl), Stk))
    end.

%% Checks whether a variable name appears in a binder symbol list (`mv-let`/`lambda`) so shadowing stops search.
xa_euv_sym_in_list_p(Syms, Vname) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> nil;
        false -> case (al_str(al_car(Syms)) =:= Vname) of
            true -> true;
            false -> xa_euv_sym_in_list_p(al_cdr(Syms), Vname)
        end
    end.

%% Checks whether a `let` binding list shadows `vname` in its body.
xa_euv_bnds_has_p(Bnds, Vname) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> nil;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso (al_str(xa_mac_bnd_var(B)) =:= Vname)) of
                true -> true;
                false -> xa_euv_bnds_has_p(al_cdr(Bnds), Vname)
            end
    end.

%% Queues `let*` initializer RHSs and body onto the variable-use stack, stopping once a binding shadows `vname`.
xa_euv_push_letstar(Bnds, Body, Stk, Vname) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_rev_prepend(Body, Stk);
        false ->
            B = al_car(Bnds),
            S1 = al_cons(al_nth(1, B), Stk),
            case ((is_list(B) andalso B =/= []) andalso (al_str(xa_mac_bnd_var(B)) =:= Vname)) of
                true -> S1;
                false -> xa_euv_push_letstar(al_cdr(Bnds), Body, S1, Vname)
            end
    end.

%% Lexical-scope-aware explicit-stack scan testing whether `vname` occurs free in any queued expression.
xa_euv_loop(Stk, Vname) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(Expr) of
                true -> case (al_str(Expr) =:= Vname) of
                    true -> true;
                    false -> xa_euv_loop(Rem, Vname)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_euv_loop(Rem, Vname);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_euv_loop(xa_rev_prepend(Expr, Rem), Vname);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_euv_loop(Rem, Vname);
                                false -> case (Hn =:= "let") of
                                    true -> Bnds = al_car(Args),
                                    S1 = xa_push_mc_rhss(Bnds, Rem),
                                    case al_truthy(xa_euv_bnds_has_p(Bnds, Vname)) of
                                        true -> xa_euv_loop(S1, Vname);
                                        false -> xa_euv_loop(xa_rev_prepend(al_cdr(Args), S1), Vname)
                                    end;
                                    false -> case (Hn =:= "let*") of
                                        true -> xa_euv_loop(xa_euv_push_letstar(al_car(Args), al_cdr(Args), Rem, Vname), Vname);
                                        false -> case (Hn =:= "mv-let") of
                                            true -> S1_1 = al_cons(al_nth(1, Args), Rem),
                                            case al_truthy(xa_euv_sym_in_list_p(al_car(Args), Vname)) of
                                                true -> xa_euv_loop(S1_1, Vname);
                                                false -> xa_euv_loop(xa_rev_prepend(al_cdr(al_cdr(Args)), S1_1), Vname)
                                            end;
                                            false -> case (Hn =:= "lambda") of
                                                true -> case al_truthy(xa_euv_sym_in_list_p(al_car(Args), Vname)) of
                                                    true -> xa_euv_loop(Rem, Vname);
                                                    false -> xa_euv_loop(xa_rev_prepend(al_cdr(Args), Rem), Vname)
                                                end;
                                                false -> case (Hn =:= "case") of
                                                    true -> xa_euv_loop(al_cons(al_car(Args), xa_euv_push_case(al_cdr(Args), Rem)), Vname);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_euv_loop(xa_leaf_cond_push(Args, Rem), Vname);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> case (al_str(al_car(Args)) =:= Vname) of
                                                                true -> true;
                                                                false -> xa_euv_loop(al_cons(al_nth(1, Args), Rem), Vname)
                                                            end;
                                                            false -> case (Hn =:= "__xa_uniq") of
                                                                true -> xa_euv_loop(
                                                                    case al_pairp(al_cdr(Args)) of
                                                                        true -> al_cons(al_nth(1, Args), Rem);
                                                                        false -> Rem
                                                                    end,
                                                                    Vname
                                                                );
                                                                false -> case ((Hn =:= "if") orelse
                                                                    (Hn =:= "and") orelse
                                                                    (Hn =:= "or") orelse
                                                                    (Hn =:= "progn") orelse
                                                                    (Hn =:= "__xa_while") orelse
                                                                    (Hn =:= "catch-return") orelse
                                                                    (Hn =:= "return-val") orelse
                                                                    (Hn =:= "values") orelse
                                                                    (Hn =:= "with-arena")) of
                                                                    true -> xa_euv_loop(xa_rev_prepend(Args, Rem), Vname);
                                                                    false -> case (Hn =:= Vname) of
                                                                        true -> true;
                                                                        false -> xa_euv_loop(xa_rev_prepend(Args, Rem), Vname)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Entry point testing whether `vname` is referenced free anywhere in an expression list (respecting shadowing).
xa_exprs_use_var_p(Exprs, Vname) ->
    xa_euv_loop(Exprs, Vname).

%% Queues `let*` initializers with incrementally extended shadowing sets during parameter-use counting.
xa_o2_ord_push_letstar(Bnds, Shad, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(Shad, Stk);
        false ->
            B = al_car(Bnds),
            S1 = al_cons(al_cons(al_nth(1, B), Shad), Stk),
            Nshad = case (is_list(B) andalso B =/= []) of
                true -> xa_avl_put(al_str(xa_mac_bnd_var(B)), true, Shad);
                false -> Shad
            end,
            xa_o2_ord_push_letstar(al_cdr(Bnds), Nshad, S1)
    end.

%% Extracts the ordered list of initializer RHS expressions from a `let` binding list.
xa_o2_collect_rhss(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_o2_collect_rhss(al_cdr(Bnds), al_cons(al_nth(1, al_car(Bnds)), Acc))
    end.

%% Control-flow and dynamic-call heads (`lambda`, `__xa_setq`, `__xa_while`, `with-arena`, `catch-return`,
%% `funcall`) barred from `-O2` inlining.
xa_o2_inline_banned_head_p(Hname) ->
    case ((Hname =:= "lambda") orelse
        (Hname =:= "__xa_setq") orelse
        (Hname =:= "__xa_while") orelse
        (Hname =:= "with-arena")) of
        true -> true;
        false -> ((Hname =:= "catch-return") orelse (Hname =:= "return-val") orelse (Hname =:= "funcall"))
    end.

%% Bounded explicit-stack analyzer counting AST nodes (<=95), self-calls, and user calls for `-O2` inline heuristics.
xa_o2_inline_ast_loop(Stk, Fname, Funs, Nodes, Selfcnt, Ucnt) ->
    case (Nodes > 95) of
        true -> nil;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> [Nodes, Selfcnt, Ucnt];
            false -> Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            Nn = (Nodes + 1),
            case (Nn > 95) of
                true -> nil;
                false -> case is_atom(Expr) of
                    true -> case (al_str(Expr) =:= Fname) of
                        true -> nil;
                        false -> xa_o2_inline_ast_loop(Rem, Fname, Funs, Nn, Selfcnt, Ucnt)
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xa_o2_inline_ast_loop(Rem, Fname, Funs, Nn, Selfcnt, Ucnt);
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> xa_o2_inline_ast_loop(xa_rev_prepend(Expr, Rem), Fname, Funs, Nn, Selfcnt, Ucnt);
                            false ->
                                Hname = al_str(Hd),
                                case (Hname =:= Fname) of
                                    true -> xa_o2_inline_ast_loop(xa_rev_prepend(Args, Rem), Fname, Funs, Nn, (Selfcnt + 1), Ucnt);
                                    false -> case (Hname =:= "__xa_vec_lit") of
                                        true -> nil;
                                        false -> case (Hname =:= "quote") of
                                            true -> case al_truthy(xa_inline_compound_quote_p(Args)) of
                                                true -> nil;
                                                false -> xa_o2_inline_ast_loop(Rem, Fname, Funs, Nn, Selfcnt, Ucnt)
                                            end;
                                            false -> case al_truthy(xa_o2_inline_banned_head_p(Hname)) of
                                                true -> nil;
                                                false -> case ((Hname =:= "let") orelse (Hname =:= "let*")) of
                                                    true -> S1 = xa_push_mc_rhss(al_car(Args), Rem),
                                                    xa_o2_inline_ast_loop(xa_rev_prepend(al_cdr(Args), S1), Fname, Funs, Nn, Selfcnt, Ucnt);
                                                    false -> case (Hname =:= "case") of
                                                        true -> xa_o2_inline_ast_loop(
                                                            al_cons(al_car(Args), xa_ref_scan_push_case(al_cdr(Args), Rem)),
                                                            Fname,
                                                            Funs,
                                                            Nn,
                                                            Selfcnt,
                                                            Ucnt
                                                        );
                                                        false -> case (Hname =:= "mv-let") of
                                                            true -> xa_o2_inline_ast_loop(xa_rev_prepend(al_cdr(Args), Rem), Fname, Funs, Nn, Selfcnt, Ucnt);
                                                            false -> case (Hname =:= "cond") of
                                                                true -> xa_o2_inline_ast_loop(xa_leaf_cond_push(Args, Rem), Fname, Funs, Nn, Selfcnt, Ucnt);
                                                                false -> Nuc = case al_null(xa_sb_get(Hname, Funs)) of
                                                                    true -> Ucnt;
                                                                    false -> (Ucnt + 1)
                                                                end,
                                                                xa_o2_inline_ast_loop(xa_rev_prepend(Args, Rem), Fname, Funs, Nn, Selfcnt, Nuc)
                                                            end
                                                        end
                                                    end
                                                end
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

%% Increments a function's external (non-self) call-site count in the `-O2` inline cost table.
xa_o2_cc_inc(Nm, Cnts) ->
    Hit = xa_sb_get_val(Nm, Cnts),
    xa_sb_put(
        Nm,
        case (Hit =:= nil orelse Hit =:= []) of
            true -> 1;
            false -> (Hit + 1)
        end,
        Cnts
    ).

%% Reads a function's tallied external call-site count (defaulting to 0).
xa_o2_cc_get(Nm, Cnts) ->
    Hit = xa_sb_get_val(Nm, Cnts),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> 0;
        false -> Hit
    end.

%% Explicit-stack call-site counter tallying non-self direct calls to every user function for `-O2` inline budgeting.
xa_o2_cc_scan(Stk, Curfn, Funs, Cnts) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Cnts;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_o2_cc_scan(Rem, Curfn, Funs, Cnts);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_cc_scan(xa_rev_prepend(Expr, Rem), Curfn, Funs, Cnts);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_cc_scan(Rem, Curfn, Funs, Cnts);
                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                    true -> S1 = xa_push_mc_rhss(al_car(Args), Rem),
                                    xa_o2_cc_scan(xa_rev_prepend(al_cdr(Args), S1), Curfn, Funs, Cnts);
                                    false -> case (Hn =:= "case") of
                                        true -> xa_o2_cc_scan(al_cons(al_car(Args), xa_ref_scan_push_case(al_cdr(Args), Rem)), Curfn, Funs, Cnts);
                                        false -> case (Hn =:= "mv-let") of
                                            true -> xa_o2_cc_scan(xa_rev_prepend(al_cdr(Args), Rem), Curfn, Funs, Cnts);
                                            false -> case (Hn =:= "cond") of
                                                true -> xa_o2_cc_scan(xa_leaf_cond_push(Args, Rem), Curfn, Funs, Cnts);
                                                false -> case (Hn =:= "lambda") of
                                                    true -> xa_o2_cc_scan(xa_rev_prepend(al_cdr(Args), Rem), Curfn, Funs, Cnts);
                                                    false -> Ncnts = case ((not (Hn =:= Curfn)) andalso al_truthy(xa_sb_has_p(Hn, Funs))) of
                                                        true -> xa_o2_cc_inc(Hn, Cnts);
                                                        false -> Cnts
                                                    end,
                                                    xa_o2_cc_scan(xa_rev_prepend(Args, Rem), Curfn, Funs, Ncnts)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Aggregates external call-site counts across all functions in the module.
xa_o2_cc_defuns(Names, Funs, Cnts) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Cnts;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            Ncnts = xa_o2_cc_scan(al_nth(3, Frec), Fn, Funs, Cnts),
            xa_o2_cc_defuns(al_cdr(Names), Funs, Ncnts)
    end.

%% Predicate checking whether an AST node is a symbol matching `vname`.
xa_o2_is_var_p(Expr, Vname) ->
    (is_atom(Expr) andalso (al_str(Expr) =:= Vname)).

%% Recognizes a 3-argument `(slice s i j)` call and returns its argument list for slice deforestation analysis.
xa_o2_slice_call_p(Expr) ->
    case al_null((is_list(Expr) andalso Expr =/= [])) of
        true -> nil;
        false ->
            Hd = al_car(Expr),
            case (is_atom(Hd) andalso (al_str(Hd) =:= "slice") andalso (xa_list_len(al_cdr(Expr)) =:= 3)) of
                true -> al_cdr(Expr);
                false -> nil
            end
    end.

%% Verifies a slice operand is a number or an unmutated, non-global lexical variable safe to sink across code.
xa_o2_simple_imm_p(X, Slname, Mset, Globs, Lex) ->
    case is_number(X) of
        true -> true;
        false -> case is_atom(X) of
            true -> Nm = al_str(X),
            case ((Nm =:= Slname) orelse (Nm =:= "t") orelse (Nm =:= "nil")) of
                true -> nil;
                false ->
                    (al_null(al_null(xa_sb_has_p(Nm, Lex))) andalso
                        al_null(xa_sb_has_p(Nm, Mset)) andalso
                        al_null(xa_sb_has_p(string:lowercase(Nm), Globs)))
            end;
            false -> nil
        end
    end.

%% Extracts the string name of a symbol operand (or nil for numeric immediates) for shadowing checks.
xa_o2_imm_name(X) ->
    case is_atom(X) of
        true -> al_str(X);
        false -> nil
    end.

%% Tests whether any of the slice's base string or index variables `(sn in jn)` has been shadowed in `shad`.
xa_o2_any_shad_p(Shad, Sn, In, Jn) ->
    case (al_truthy(Sn) andalso (not al_null(xa_sb_has_p(Sn, Shad)))) of
        true -> true;
        false -> case (al_truthy(In) andalso (not al_null(xa_sb_has_p(In, Shad)))) of
            true -> true;
            false -> case al_truthy(Jn) of true -> (not al_null(xa_sb_has_p(Jn, Shad))); false -> nil end
        end
    end.

%% Adds one newly bound variable name to both the immediate-shadow and op-shadow sets of slice escape analysis.
xa_o2_sc_add_one(Nm, Shads) ->
    al_cons(xa_avl_put(Nm, true, al_car(Shads)), xa_avl_put(Nm, true, al_cdr(Shads))).

%% Adds a list of bound variable symbols to both shadow sets of slice escape analysis.
xa_o2_sc_add_list(Syms, Shads) ->
    al_cons(xa_sym_set_add_list(Syms, al_car(Shads)), xa_sym_set_add_list(Syms, al_cdr(Shads))).

%% Verifies all elements of a binder list are bare symbols before slice escape traversal.
xa_o2_sc_all_syms_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case is_atom(al_car(Xs)) of
            true -> xa_o2_sc_all_syms_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Verifies every `let` binding pair is well-formed with a symbol binder during slice escape analysis.
xa_o2_sc_let_bnds_ok_p(Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso is_atom(xa_mac_bnd_var(B))) of
                true -> xa_o2_sc_let_bnds_ok_p(al_cdr(Bnds));
                false -> nil
            end
    end.

%% Sequentially combines two `(escape-count . must-check-mode)` results, rejecting if escaping uses exceed 1.
xa_o2_sc_seq_comb(R1, R2) ->
    case ((R1 =:= nil orelse R1 =:= []) orelse (R2 =:= nil orelse R2 =:= [])) of
        true -> nil;
        false ->
            Cnt = (al_car(R1) + al_car(R2)),
            case (Cnt > 1) of
                true -> nil;
                false ->
                    M1 = al_cdr(R1),
                    al_cons(Cnt, case (M1 =:= 2) of
    true -> 2;
    false -> case (M1 =:= 1) of
        true -> al_cdr(R2);
        false -> 0
    end
end)
            end
    end.

%% Branch-joins two slice escape results taking max escape count and min must-check guarantee (`0`=may-skip,
%% `1`=not-checked, `2`=must-check).
xa_o2_sc_br_comb(R1, R2) ->
    case ((R1 =:= nil orelse R1 =:= []) orelse (R2 =:= nil orelse R2 =:= [])) of
        true -> nil;
        false ->
            C1 = al_car(R1),
            C2 = al_car(R2),
            M1 = al_cdr(R1),
            M2 = al_cdr(R2),
            al_cons(case (C1 > C2) of
    true -> C1;
    false -> C2
end, case (M1 < M2) of
    true -> M1;
    false -> M2
end)
    end.

%% Evaluates a sequence of subexpressions in slice escape analysis, downgrading must-check mode on non-trap-free calls.
xa_o2_sc_seq(Xs, Acc, Shads, InLam, IsCall, IsTf, Kstk, Slname, Sn, In, Jn) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            Res = case al_truthy(IsCall) of
                true ->
                    al_cons(al_car(Acc), case (al_cdr(Acc) =:= 2) of
    true -> 2;
    false -> case ((al_cdr(Acc) =:= 1) andalso al_truthy(IsTf)) of
        true -> 1;
        false -> 0
    end
end);
                false -> Acc
            end,
            xa_o2_sc_cont(Res, Kstk, Slname, Sn, In, Jn);
        false ->
            xa_o2_sc_eval(
                al_car(Xs),
                Shads,
                InLam,
                al_cons([0, Acc, al_cdr(Xs), Shads, InLam, IsCall, IsTf], Kstk),
                Slname,
                Sn,
                In,
                Jn
            )
    end.

%% Slice escape analysis dispatcher for `cond`, tracking default-clause presence to preserve must-check soundness.
xa_o2_sc_cond(Cls, Shads, InLam, Kstk, Slname, Sn, In, Jn) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_o2_sc_cont(al_cons(0, 1), Kstk, Slname, Sn, In, Jn);
        false ->
            Cl0 = al_car(Cls),
            case al_null((is_list(Cl0) andalso Cl0 =/= [])) of
                true -> nil;
                false ->
                    Isdef = case al_null(al_cdr(Cls)) of
                        true ->
                            xa_cond_is_default_p(al_car(Cl0), xa_avl_get("t", al_cdr(Shads)));
                        false -> nil
                    end,
                    xa_o2_sc_eval(
                        al_car(Cl0),
                        Shads,
                        InLam,
                        al_cons([7, al_cdr(Cl0), al_cdr(Cls), Isdef, Shads, InLam], Kstk),
                        Slname,
                        Sn,
                        In,
                        Jn
                    )
            end
    end.

%% Joins slice escape results across `case` arms, combining with `(0 . 1)` when no default arm guarantees coverage.
xa_o2_sc_case_cls(Cls, Acc, Hasdef, Shads, InLam, Kstk, Slname, Sn, In, Jn) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            Res = case (Acc =:= nil orelse Acc =:= []) of
                true -> al_cons(0, 1);
                false -> case al_truthy(Hasdef) of
                    true -> Acc;
                    false -> xa_o2_sc_br_comb(Acc, al_cons(0, 1))
                end
            end,
            xa_o2_sc_cont(Res, Kstk, Slname, Sn, In, Jn);
        false ->
            Cl0 = al_car(Cls),
            case (al_null((is_list(Cl0) andalso Cl0 =/= [])) orelse al_null(al_pairp(al_cdr(Cl0)))) of
                true -> nil;
                false ->
                    Nd = case Hasdef of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_case_is_def_head_p(al_car(Cl0))
                    end,
                    xa_o2_sc_seq(
                        al_cdr(Cl0),
                        al_cons(0, 1),
                        Shads,
                        InLam,
                        nil,
                        nil,
                        al_cons([10, Acc, al_cdr(Cls), Nd, Shads, InLam], Kstk),
                        Slname,
                        Sn,
                        In,
                        Jn
                    )
            end
    end.

%% Threads sequential binding shadowing and escape counts across `let*` bindings and body during slice analysis.
xa_o2_sc_letstar(Acc, Bnds, Body, Shads, InLam, Kstk, Slname, Sn, In, Jn) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            xa_o2_sc_seq(
                Body,
                al_cons(0, 1),
                Shads,
                InLam,
                nil,
                nil,
                al_cons([4, Acc], Kstk),
                Slname,
                Sn,
                In,
                Jn
            );
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(al_pairp(al_cdr(B0))) orelse
                al_null(is_atom(xa_mac_bnd_var(B0)))) of
                true -> nil;
                false ->
                    Nshads = xa_o2_sc_add_one(al_str(xa_mac_bnd_var(B0)), Shads),
                    xa_o2_sc_eval(
                        al_nth(1, B0),
                        Shads,
                        InLam,
                        al_cons([11, Acc, al_cdr(Bnds), Body, Nshads, InLam], Kstk),
                        Slname,
                        Sn,
                        In,
                        Jn
                    )
            end
    end.

%% Recognizes deforestable slice consumers (`slice-to-symbol`, `slice-to-string`, `sym`, `str`,
%% `map-get`/`get` key, `slice-eq`).
xa_o2_sc_consumer_p(Hn, Args, Slname, ImmShad, OpShad) ->
    case ((not al_null(xa_o2_shadowed_p(Hn, OpShad))) orelse (not al_null(xa_sb_has_p(Slname, ImmShad)))) of
        true -> nil;
        false ->
            Argc = xa_list_len(Args),
            case ((Argc =:= 1) andalso
                ((Hn =:= "slice-to-symbol") orelse
                    (Hn =:= "slice-to-string") orelse
                    (Hn =:= "sym") orelse
                    (Hn =:= "str"))) of
                true -> xa_o2_is_var_p(al_car(Args), Slname);
                false -> case ((Argc =:= 2) andalso ((Hn =:= "map-get") orelse (Hn =:= "get"))) of
                    true -> xa_o2_is_var_p(al_nth(1, Args), Slname);
                    false -> case ((Argc =:= 2) andalso (Hn =:= "slice-eq")) of
                        true -> case xa_o2_is_var_p(al_car(Args), Slname) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xa_o2_is_var_p(al_nth(1, Args), Slname)
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Analyzes a deforestable slice consumer, ensuring `sn`/`in`/`jn` are unshadowed and marking guaranteed
%% bounds-check (`mode=2`).
xa_o2_sc_consumer(Hn, Args, Shads, InLam, Kstk, Slname, Sn, In, Jn) ->
    ImmShad = al_car(Shads),
    case (al_truthy(InLam) orelse al_truthy(xa_o2_any_shad_p(ImmShad, Sn, In, Jn))) of
        true -> nil;
        false -> case ((Hn =:= "slice-to-symbol") orelse
            (Hn =:= "slice-to-string") orelse
            (Hn =:= "sym") orelse
            (Hn =:= "str")) of
            true -> xa_o2_sc_cont(al_cons(0, 2), Kstk, Slname, Sn, In, Jn);
            false -> case ((Hn =:= "map-get") orelse (Hn =:= "get")) of
                true -> xa_o2_sc_eval(al_car(Args), Shads, InLam, al_cons([12], Kstk), Slname, Sn, In, Jn);
                false -> case al_truthy(xa_o2_is_var_p(al_car(Args), Slname)) of
                    true -> xa_o2_sc_eval(al_nth(1, Args), Shads, InLam, al_cons([12], Kstk), Slname, Sn, In, Jn);
                    false -> xa_o2_sc_eval(al_car(Args), Shads, InLam, al_cons([12], Kstk), Slname, Sn, In, Jn)
                end
            end
        end
    end.

%% Explicit-stack slice escape analyzer determining whether a `(slice s i j)` binding can be deforested or
%% sunk to <=1 escaping use.
xa_o2_sc_eval(Expr, Shads, InLam, Kstk, Slname, Sn, In, Jn) ->
    ImmShad = al_car(Shads),
    OpShad = al_cdr(Shads),
    case is_atom(Expr) of
        true -> case ((al_str(Expr) =:= Slname) andalso al_null(xa_sb_has_p(Slname, ImmShad))) of
            true ->
                case (al_truthy(InLam) orelse
                    al_truthy(xa_o2_any_shad_p(ImmShad, Sn, In, Jn)) orelse
                    (not al_null(xa_o2_shadowed_p("slice", OpShad)))) of
                    true -> nil;
                    false -> xa_o2_sc_cont(al_cons(1, 2), Kstk, Slname, Sn, In, Jn)
                end;
            false -> xa_o2_sc_cont(al_cons(0, 1), Kstk, Slname, Sn, In, Jn)
        end;
        false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
            true -> xa_o2_sc_cont(al_cons(0, 1), Kstk, Slname, Sn, In, Jn);
            false -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_o2_sc_seq(Expr, al_cons(0, 1), Shads, InLam, true, nil, Kstk, Slname, Sn, In, Jn);
                false ->
                    Hn = al_str(Hd),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_o2_sc_cont(al_cons(0, 1), Kstk, Slname, Sn, In, Jn);
                        false -> case ((Hn =:= Slname) andalso al_null(xa_sb_has_p(Slname, ImmShad))) of
                            true -> nil;
                            false -> case al_truthy(xa_o2_sc_consumer_p(Hn, Args, Slname, ImmShad, OpShad)) of
                                true -> xa_o2_sc_consumer(Hn, Args, Shads, InLam, Kstk, Slname, Sn, In, Jn);
                                false -> xa_o2_sc_form(Hn, Args, Shads, InLam, Kstk, Slname, Sn, In, Jn)
                            end
                        end
                    end
            end
        end
    end.

%% Special-form dispatcher for `-O2` slice escape analysis across branches, `let*`, `mv-let`, `lambda`, and calls.
xa_o2_sc_form(Hn, Args, Shads, InLam, Kstk, Slname, Sn, In, Jn) ->
    ImmShad = al_car(Shads),
    OpShad = al_cdr(Shads),
    case (Hn =:= "if") of
        true -> Argc = xa_list_len(Args),
        case (Argc =:= 2) of
            true -> xa_o2_sc_eval(
                al_car(Args),
                Shads,
                InLam,
                al_cons([1, al_nth(1, Args), nil, nil, Shads, InLam], Kstk),
                Slname,
                Sn,
                In,
                Jn
            );
            false -> case (Argc =:= 3) of
                true -> xa_o2_sc_eval(
                    al_car(Args),
                    Shads,
                    InLam,
                    al_cons([1, al_nth(1, Args), al_nth(2, Args), true, Shads, InLam], Kstk),
                    Slname,
                    Sn,
                    In,
                    Jn
                );
                false -> nil
            end
        end;
        false -> case (Hn =:= "progn") of
            true -> xa_o2_sc_seq(Args, al_cons(0, 1), Shads, InLam, nil, nil, Kstk, Slname, Sn, In, Jn);
            false -> case ((Hn =:= "and") orelse (Hn =:= "or")) of
                true -> case (Args =:= nil orelse Args =:= []) of
                    true -> xa_o2_sc_cont(al_cons(0, 1), Kstk, Slname, Sn, In, Jn);
                    false -> case al_null(al_cdr(Args)) of
                        true -> xa_o2_sc_eval(al_car(Args), Shads, InLam, Kstk, Slname, Sn, In, Jn);
                        false -> xa_o2_sc_eval(
                            al_car(Args),
                            Shads,
                            InLam,
                            al_cons([6, al_cons(al_sym(Hn), al_cdr(Args)), Shads, InLam], Kstk),
                            Slname,
                            Sn,
                            In,
                            Jn
                        )
                    end
                end;
                false -> case (Hn =:= "cond") of
                    true -> xa_o2_sc_cond(Args, Shads, InLam, Kstk, Slname, Sn, In, Jn);
                    false -> case (Hn =:= "case") of
                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                            true -> nil;
                            false ->
                                xa_o2_sc_eval(
                                    al_car(Args),
                                    Shads,
                                    InLam,
                                    al_cons([9, al_cdr(Args), Shads, InLam], Kstk),
                                    Slname,
                                    Sn,
                                    In,
                                    Jn
                                )
                        end;
                        false -> case (Hn =:= "let") of
                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                al_null(al_pairp(al_cdr(Args))) orelse
                                al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
                                true -> nil;
                                false ->
                                    Bnds = al_car(Args),
                                    Nshads = xa_o2_sc_add_list(xa_o2_let_bnd_names(Bnds, nil), Shads),
                                    xa_o2_sc_seq(
                                        xa_o2_collect_rhss(Bnds, nil),
                                        al_cons(0, 1),
                                        Shads,
                                        InLam,
                                        nil,
                                        nil,
                                        al_cons([5, al_cdr(Args), Nshads, InLam], Kstk),
                                        Slname,
                                        Sn,
                                        In,
                                        Jn
                                    )
                            end;
                            false -> case (Hn =:= "let*") of
                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> nil;
                                    false -> xa_o2_sc_letstar(al_cons(0, 1), al_car(Args), al_cdr(Args), Shads, InLam, Kstk, Slname, Sn, In, Jn)
                                end;
                                false -> case (Hn =:= "mv-let") of
                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                        al_null(al_pairp(al_cdr(Args))) orelse
                                        al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                        al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                        true -> nil;
                                        false ->
                                            Nshads_1 = xa_o2_sc_add_list(al_car(Args), Shads),
                                            xa_o2_sc_eval(
                                                al_nth(1, Args),
                                                Shads,
                                                InLam,
                                                al_cons([5, al_cdr(al_cdr(Args)), Nshads_1, InLam], Kstk),
                                                Slname,
                                                Sn,
                                                In,
                                                Jn
                                            )
                                    end;
                                    false -> case (Hn =:= "lambda") of
                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                            true -> nil;
                                            false ->
                                                Nshads_2 = xa_o2_sc_add_list(al_car(Args), Shads),
                                                xa_o2_sc_seq(
                                                    al_cdr(Args),
                                                    al_cons(0, 1),
                                                    Nshads_2,
                                                    true,
                                                    nil,
                                                    nil,
                                                    al_cons([13], Kstk),
                                                    Slname,
                                                    Sn,
                                                    In,
                                                    Jn
                                                )
                                        end;
                                        false -> case ((Hn =:= "__xa_while") orelse (Hn =:= "with-arena")) of
                                            true -> nil;
                                            false -> case (Hn =:= "__xa_uniq") of
                                                true -> case al_pairp(al_cdr(Args)) of
                                                    true -> xa_o2_sc_eval(al_nth(1, Args), Shads, InLam, Kstk, Slname, Sn, In, Jn);
                                                    false -> nil
                                                end;
                                                false -> case ((Hn =:= "catch-return") orelse (Hn =:= "return-val")) of
                                                    true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                        true -> nil;
                                                        false ->
                                                            xa_o2_sc_seq(
                                                                al_cdr(Args),
                                                                al_cons(0, 1),
                                                                Shads,
                                                                true,
                                                                nil,
                                                                nil,
                                                                al_cons([14], Kstk),
                                                                Slname,
                                                                Sn,
                                                                In,
                                                                Jn
                                                            )
                                                    end;
                                                    false -> case (Hn =:= "__xa_setq") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                            al_null(is_atom(al_car(Args))) orelse
                                                            al_null(al_pairp(al_cdr(Args)))) of
                                                            true -> nil;
                                                            false -> case ((al_str(al_car(Args)) =:= Slname) andalso al_null(xa_sb_has_p(Slname, ImmShad))) of
                                                                true -> nil;
                                                                false -> xa_o2_sc_seq(al_cdr(Args), al_cons(0, 1), Shads, InLam, true, nil, Kstk, Slname, Sn, In, Jn)
                                                            end
                                                        end;
                                                        false -> case (Hn =:= "values") of
                                                            true -> xa_o2_sc_seq(Args, al_cons(0, 1), Shads, InLam, true, true, Kstk, Slname, Sn, In, Jn);
                                                            false -> Istf = case al_null(xa_o2_shadowed_p(Hn, OpShad)) of
                                                                true ->
                                                                    xa_o2_trapfree_op_p(Hn, xa_list_len(Args));
                                                                false -> nil
                                                            end,
                                                            xa_o2_sc_seq(Args, al_cons(0, 1), Shads, InLam, true, Istf, Kstk, Slname, Sn, In, Jn)
                                                        end
                                                    end
                                                end
                                            end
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

%% Continuation machine for `xa-o2-sc-eval` combining sequential and branch `(escape-count . must-check)` summaries.
xa_o2_sc_cont(Val, Kstk, Slname, Sn, In, Jn) ->
    case (Val =:= nil orelse Val =:= []) of
        true -> nil;
        false -> case (Kstk =:= nil orelse Kstk =:= []) of
            true -> Val;
            false -> Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> Nacc = xa_o2_sc_seq_comb(al_nth(1, Fr), Val),
                case (Nacc =:= nil orelse Nacc =:= []) of
                    true -> nil;
                    false ->
                        Todo = al_nth(2, Fr),
                        case (Todo =:= nil orelse Todo =:= []) of
                            true ->
                                Res = case al_truthy(al_nth(5, Fr)) of
                                    true ->
                                        al_cons(al_car(Nacc), case (al_cdr(Nacc) =:= 2) of
    true -> 2;
    false -> case ((al_cdr(Nacc) =:= 1) andalso al_truthy(al_nth(6, Fr))) of
        true -> 1;
        false -> 0
    end
end);
                                    false -> Nacc
                                end,
                                xa_o2_sc_cont(Res, Rem, Slname, Sn, In, Jn);
                            false ->
                                xa_o2_sc_eval(
                                    al_car(Todo),
                                    al_nth(3, Fr),
                                    al_nth(4, Fr),
                                    al_cons([0, Nacc, al_cdr(Todo), al_nth(3, Fr), al_nth(4, Fr), al_nth(5, Fr), al_nth(6, Fr)], Rem),
                                    Slname,
                                    Sn,
                                    In,
                                    Jn
                                )
                        end
                end;
                false -> case (Kind =:= 1) of
                    true -> case al_null(al_nth(3, Fr)) of
                        true ->
                            xa_o2_sc_eval(
                                al_nth(1, Fr),
                                al_nth(4, Fr),
                                al_nth(5, Fr),
                                al_cons([15, Val], Rem),
                                Slname,
                                Sn,
                                In,
                                Jn
                            );
                        false ->
                            xa_o2_sc_eval(
                                al_nth(1, Fr),
                                al_nth(4, Fr),
                                al_nth(5, Fr),
                                al_cons([2, Val, al_nth(2, Fr), al_nth(4, Fr), al_nth(5, Fr)], Rem),
                                Slname,
                                Sn,
                                In,
                                Jn
                            )
                    end;
                    false -> case (Kind =:= 2) of
                        true -> xa_o2_sc_eval(
                            al_nth(2, Fr),
                            al_nth(3, Fr),
                            al_nth(4, Fr),
                            al_cons([3, al_nth(1, Fr), Val], Rem),
                            Slname,
                            Sn,
                            In,
                            Jn
                        );
                        false -> case (Kind =:= 3) of
                            true -> xa_o2_sc_cont(
                                xa_o2_sc_seq_comb(al_nth(1, Fr), xa_o2_sc_br_comb(al_nth(2, Fr), Val)),
                                Rem,
                                Slname,
                                Sn,
                                In,
                                Jn
                            );
                            false -> case (Kind =:= 4) of
                                true -> xa_o2_sc_cont(xa_o2_sc_seq_comb(al_nth(1, Fr), Val), Rem, Slname, Sn, In, Jn);
                                false -> case (Kind =:= 5) of
                                    true -> xa_o2_sc_seq(
                                        al_nth(1, Fr),
                                        al_cons(0, 1),
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        nil,
                                        nil,
                                        al_cons([4, Val], Rem),
                                        Slname,
                                        Sn,
                                        In,
                                        Jn
                                    );
                                    false -> case (Kind =:= 6) of
                                        true -> xa_o2_sc_eval(
                                            al_nth(1, Fr),
                                            al_nth(2, Fr),
                                            al_nth(3, Fr),
                                            al_cons([15, Val], Rem),
                                            Slname,
                                            Sn,
                                            In,
                                            Jn
                                        );
                                        false -> case (Kind =:= 7) of
                                            true -> case al_truthy(al_nth(3, Fr)) of
                                                true ->
                                                    xa_o2_sc_seq(
                                                        al_nth(1, Fr),
                                                        al_cons(0, 1),
                                                        al_nth(4, Fr),
                                                        al_nth(5, Fr),
                                                        nil,
                                                        nil,
                                                        al_cons([4, Val], Rem),
                                                        Slname,
                                                        Sn,
                                                        In,
                                                        Jn
                                                    );
                                                false ->
                                                    xa_o2_sc_seq(
                                                        al_nth(1, Fr),
                                                        al_cons(0, 1),
                                                        al_nth(4, Fr),
                                                        al_nth(5, Fr),
                                                        nil,
                                                        nil,
                                                        al_cons([8, Val, al_nth(2, Fr), al_nth(4, Fr), al_nth(5, Fr)], Rem),
                                                        Slname,
                                                        Sn,
                                                        In,
                                                        Jn
                                                    )
                                            end;
                                            false -> case (Kind =:= 8) of
                                                true -> xa_o2_sc_cond(
                                                    al_nth(2, Fr),
                                                    al_nth(3, Fr),
                                                    al_nth(4, Fr),
                                                    al_cons([3, al_nth(1, Fr), Val], Rem),
                                                    Slname,
                                                    Sn,
                                                    In,
                                                    Jn
                                                );
                                                false -> case (Kind =:= 9) of
                                                    true -> xa_o2_sc_case_cls(
                                                        al_nth(1, Fr),
                                                        nil,
                                                        nil,
                                                        al_nth(2, Fr),
                                                        al_nth(3, Fr),
                                                        al_cons([4, Val], Rem),
                                                        Slname,
                                                        Sn,
                                                        In,
                                                        Jn
                                                    );
                                                    false -> case (Kind =:= 10) of
                                                        true -> Nacc_1 = case al_null(al_nth(1, Fr)) of
                                                            true -> Val;
                                                            false -> xa_o2_sc_br_comb(al_nth(1, Fr), Val)
                                                        end,
                                                        case (Nacc_1 =:= nil orelse Nacc_1 =:= []) of
                                                            true -> nil;
                                                            false ->
                                                                xa_o2_sc_case_cls(
                                                                    al_nth(2, Fr),
                                                                    Nacc_1,
                                                                    al_nth(3, Fr),
                                                                    al_nth(4, Fr),
                                                                    al_nth(5, Fr),
                                                                    Rem,
                                                                    Slname,
                                                                    Sn,
                                                                    In,
                                                                    Jn
                                                                )
                                                        end;
                                                        false -> case (Kind =:= 11) of
                                                            true -> Nacc_2 = xa_o2_sc_seq_comb(al_nth(1, Fr), Val),
                                                            case (Nacc_2 =:= nil orelse Nacc_2 =:= []) of
                                                                true -> nil;
                                                                false ->
                                                                    xa_o2_sc_letstar(
                                                                        Nacc_2,
                                                                        al_nth(2, Fr),
                                                                        al_nth(3, Fr),
                                                                        al_nth(4, Fr),
                                                                        al_nth(5, Fr),
                                                                        Rem,
                                                                        Slname,
                                                                        Sn,
                                                                        In,
                                                                        Jn
                                                                    )
                                                            end;
                                                            false -> case (Kind =:= 12) of
                                                                true -> xa_o2_sc_cont(xa_o2_sc_seq_comb(Val, al_cons(0, 2)), Rem, Slname, Sn, In, Jn);
                                                                false -> case (Kind =:= 13) of
                                                                    true -> xa_o2_sc_cont(al_cons(al_car(Val), 1), Rem, Slname, Sn, In, Jn);
                                                                    false -> case (Kind =:= 14) of
                                                                        true -> xa_o2_sc_cont(al_cons(al_car(Val), 0), Rem, Slname, Sn, In, Jn);
                                                                        false -> xa_o2_sc_cont(
                                                                            xa_o2_sc_seq_comb(al_nth(1, Fr), xa_o2_sc_br_comb(Val, al_cons(0, 1))),
                                                                            Rem,
                                                                            Slname,
                                                                            Sn,
                                                                            In,
                                                                            Jn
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

%% Explicit-stack list rewriter used during `-O2` slice deforestation and slice sinking.
xa_o2_srw_list(Xs, Shads, Kstk, Slname, S, I, J) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_o2_srw_cont(nil, Kstk, Slname, S, I, J);
        false -> xa_o2_srw_eval(al_car(Xs), Shads, al_cons([0, nil, al_cdr(Xs), Shads], Kstk), Slname, S, I, J)
    end.

%% Explicit-stack rewriter substituting slice consumers across `case` clause bodies.
xa_o2_srw_clauses(Cls, Shads, Kstk, Slname, S, I, J) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_o2_srw_cont(nil, Kstk, Slname, S, I, J);
        false ->
            Cl0 = al_car(Cls),
            xa_o2_srw_list(
                al_cdr(Cl0),
                Shads,
                al_cons([4, nil, al_cdr(Cls), al_car(Cl0), Shads], Kstk),
                Slname,
                S,
                I,
                J
            )
    end.

%% Explicit-stack slice rewriter for `let*` threading sequential shadowing across bindings and body.
xa_o2_srw_letstar(Bnds, Body, Shads, Kstk, Slname, S, I, J) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_o2_srw_list(Body, Shads, al_cons([1, ['let*', nil]], Kstk), Slname, S, I, J);
        false ->
            B0 = al_car(Bnds),
            xa_o2_srw_eval(
                al_nth(1, B0),
                Shads,
                al_cons([2, 'let*', nil, al_cdr(Bnds), Body, al_car(B0), Shads, true], Kstk),
                Slname,
                S,
                I,
                J
            )
    end.

%% Explicit-stack `-O2` slice rewriter replacing escaping refs with `(slice s i j)` and consumers with
%% zero-alloc range ops.
xa_o2_srw_eval(Expr, Shads, Kstk, Slname, S, I, J) ->
    ImmShad = al_car(Shads),
    OpShad = al_cdr(Shads),
    case is_atom(Expr) of
        true -> case ((al_str(Expr) =:= Slname) andalso al_null(xa_sb_has_p(Slname, ImmShad))) of
            true -> xa_o2_srw_cont([slice, S, I, J], Kstk, Slname, S, I, J);
            false -> xa_o2_srw_cont(Expr, Kstk, Slname, S, I, J)
        end;
        false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
            true -> xa_o2_srw_cont(Expr, Kstk, Slname, S, I, J);
            false -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_o2_srw_list(Expr, Shads, Kstk, Slname, S, I, J);
                false ->
                    Hn = al_str(Hd),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_o2_srw_cont(Expr, Kstk, Slname, S, I, J);
                        false -> case al_truthy(xa_o2_sc_consumer_p(Hn, Args, Slname, ImmShad, OpShad)) of
                            true -> xa_o2_srw_consumer(Hn, Args, Shads, Kstk, Slname, S, I, J);
                            false -> xa_o2_srw_form(Hd, Hn, Args, Shads, Kstk, Slname, S, I, J)
                        end
                    end
            end
        end
    end.

%% Rewrites a deforestable slice consumer into `__xa_str_range_to_sym`, `__xa_str_range_to_str`,
%% `__xa_map_get_str_range`, or `__xa_str_range_eq`.
xa_o2_srw_consumer(Hn, Args, Shads, Kstk, Slname, S, I, J) ->
    case ((Hn =:= "slice-to-symbol") orelse (Hn =:= "sym")) of
        true -> xa_o2_srw_cont(['__xa_str_range_to_sym', S, I, J], Kstk, Slname, S, I, J);
        false -> case ((Hn =:= "slice-to-string") orelse (Hn =:= "str")) of
            true -> xa_o2_srw_cont(['__xa_str_range_to_str', S, I, J], Kstk, Slname, S, I, J);
            false -> case ((Hn =:= "map-get") orelse (Hn =:= "get")) of
                true -> xa_o2_srw_eval(al_car(Args), Shads, al_cons([6, S, I, J], Kstk), Slname, S, I, J);
                false -> case al_truthy(xa_o2_is_var_p(al_car(Args), Slname)) of
                    true -> xa_o2_srw_eval(al_nth(1, Args), Shads, al_cons([7, S, I, J], Kstk), Slname, S, I, J);
                    false -> xa_o2_srw_eval(al_car(Args), Shads, al_cons([7, S, I, J], Kstk), Slname, S, I, J)
                end
            end
        end
    end.

%% Special-form dispatcher for `-O2` slice sinking/deforestation preserving lexical shadowing across `let*`,
%% `mv-let`, and `lambda`.
xa_o2_srw_form(Hd, Hn, Args, Shads, Kstk, Slname, S, I, J) ->
    case (Hn =:= "let") of
        true -> Bnds = al_car(Args),
        case (Bnds =:= nil orelse Bnds =:= []) of
            true -> xa_o2_srw_list(al_cdr(Args), Shads, al_cons([1, [Hd, nil]], Kstk), Slname, S, I, J);
            false ->
                B0 = al_car(Bnds),
                xa_o2_srw_eval(
                    al_nth(1, B0),
                    Shads,
                    al_cons([2, Hd, nil, al_cdr(Bnds), al_cdr(Args), al_car(B0), Shads, nil], Kstk),
                    Slname,
                    S,
                    I,
                    J
                )
        end;
        false -> case (Hn =:= "let*") of
            true -> xa_o2_srw_letstar(al_car(Args), al_cdr(Args), Shads, Kstk, Slname, S, I, J);
            false -> case (Hn =:= "cond") of
                true -> case (Args =:= nil orelse Args =:= []) of
                    true -> xa_o2_srw_cont([Hd], Kstk, Slname, S, I, J);
                    false ->
                        xa_o2_srw_list(
                            al_car(Args),
                            Shads,
                            [[3, nil, al_cdr(Args), Shads] | al_cons([1, [Hd]], Kstk)],
                            Slname,
                            S,
                            I,
                            J
                        )
                end;
                false -> case (Hn =:= "case") of
                    true -> xa_o2_srw_eval(al_car(Args), Shads, al_cons([5, Hd, al_cdr(Args), Shads], Kstk), Slname, S, I, J);
                    false -> case (Hn =:= "mv-let") of
                        true -> Vars = al_car(Args),
                        Nshads = xa_o2_sc_add_list(Vars, Shads),
                        xa_o2_srw_eval(
                            al_nth(1, Args),
                            Shads,
                            al_cons([8, Vars, al_cdr(al_cdr(Args)), Nshads], Kstk),
                            Slname,
                            S,
                            I,
                            J
                        );
                        false -> case (Hn =:= "lambda") of
                            true -> Nshads_1 = xa_o2_sc_add_list(al_car(Args), Shads),
                            xa_o2_srw_list(al_cdr(Args), Nshads_1, al_cons([1, [Hd, al_car(Args)]], Kstk), Slname, S, I, J);
                            false -> case ((Hn =:= "__xa_setq") orelse (Hn =:= "__xa_uniq")) of
                                true -> xa_o2_srw_list(al_cdr(Args), Shads, al_cons([1, [Hd, al_car(Args)]], Kstk), Slname, S, I, J);
                                false -> xa_o2_srw_list(Args, Shads, al_cons([1, [Hd]], Kstk), Slname, S, I, J)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Continuation handler for `xa-o2-srw-eval` rebuilding rewritten forms and range-specialized
%% `map-get`/`slice-eq` calls.
xa_o2_srw_cont(Val, Kstk, Slname, S, I, J) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> Ndone = al_cons(Val, al_nth(1, Fr)),
                Todo = al_nth(2, Fr),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_o2_srw_cont(lists:reverse(Ndone), Rem, Slname, S, I, J);
                    false ->
                        xa_o2_srw_eval(
                            al_car(Todo),
                            al_nth(3, Fr),
                            al_cons([0, Ndone, al_cdr(Todo), al_nth(3, Fr)], Rem),
                            Slname,
                            S,
                            I,
                            J
                        )
                end;
                false -> case (Kind =:= 1) of
                    true -> xa_o2_srw_cont(xa_append_fast(al_nth(1, Fr), Val), Rem, Slname, S, I, J);
                    false -> case (Kind =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Vsym = al_nth(5, Fr),
                        Ndone_1 = al_cons([Vsym, Val], al_nth(2, Fr)),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Cshads = al_nth(6, Fr),
                        Isstar = al_nth(7, Fr),
                        Bname = al_str(xa_mac_bnd_var([Vsym, nil])),
                        Nshads = case al_truthy(Isstar) of
                            true -> xa_o2_sc_add_one(Bname, Cshads);
                            false -> Cshads
                        end,
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true ->
                                Rbnds = lists:reverse(Ndone_1),
                                Fshads = case al_truthy(Isstar) of
                                    true -> Nshads;
                                    false -> xa_o2_sc_add_list(xa_o2_let_bnd_names(Rbnds, nil), Cshads)
                                end,
                                xa_o2_srw_list(Body, Fshads, al_cons([1, [Hd, Rbnds]], Rem), Slname, S, I, J);
                            false ->
                                Bn = al_car(Btodo),
                                xa_o2_srw_eval(
                                    al_nth(1, Bn),
                                    Nshads,
                                    al_cons([2, Hd, Ndone_1, al_cdr(Btodo), Body, al_car(Bn), Nshads, Isstar], Rem),
                                    Slname,
                                    S,
                                    I,
                                    J
                                )
                        end;
                        false -> case (Kind =:= 3) of
                            true -> Ndone_2 = al_cons(Val, al_nth(1, Fr)),
                            Todo_1 = al_nth(2, Fr),
                            case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                true -> xa_o2_srw_cont(lists:reverse(Ndone_2), Rem, Slname, S, I, J);
                                false ->
                                    xa_o2_srw_list(
                                        al_car(Todo_1),
                                        al_nth(3, Fr),
                                        al_cons([3, Ndone_2, al_cdr(Todo_1), al_nth(3, Fr)], Rem),
                                        Slname,
                                        S,
                                        I,
                                        J
                                    )
                            end;
                            false -> case (Kind =:= 4) of
                                true -> Ncl = al_cons(al_nth(3, Fr), Val),
                                Ndone_3 = al_cons(Ncl, al_nth(1, Fr)),
                                Todo_2 = al_nth(2, Fr),
                                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                    true -> xa_o2_srw_cont(lists:reverse(Ndone_3), Rem, Slname, S, I, J);
                                    false ->
                                        Nxt = al_car(Todo_2),
                                        xa_o2_srw_list(
                                            al_cdr(Nxt),
                                            al_nth(4, Fr),
                                            al_cons([4, Ndone_3, al_cdr(Todo_2), al_car(Nxt), al_nth(4, Fr)], Rem),
                                            Slname,
                                            S,
                                            I,
                                            J
                                        )
                                end;
                                false -> case (Kind =:= 5) of
                                    true -> xa_o2_srw_clauses(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_cons([1, [al_nth(1, Fr), Val]], Rem),
                                        Slname,
                                        S,
                                        I,
                                        J
                                    );
                                    false -> case (Kind =:= 6) of
                                        true -> xa_o2_srw_cont(
                                            ['__xa_map_get_str_range', Val, al_nth(1, Fr), al_nth(2, Fr), al_nth(3, Fr)],
                                            Rem,
                                            Slname,
                                            S,
                                            I,
                                            J
                                        );
                                        false -> case (Kind =:= 7) of
                                            true -> xa_o2_srw_cont(
                                                ['__xa_str_range_eq', al_nth(1, Fr), al_nth(2, Fr), al_nth(3, Fr), Val],
                                                Rem,
                                                Slname,
                                                S,
                                                I,
                                                J
                                            );
                                            false -> xa_o2_srw_list(
                                                al_nth(2, Fr),
                                                al_nth(3, Fr),
                                                al_cons([1, ['mv-let', al_nth(1, Fr), Val]], Rem),
                                                Slname,
                                                S,
                                                I,
                                                J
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

%% Tests whether an AST expression is statically falsy (`nil` or `'nil`).
xa_o2_is_false_lit_p(X) ->
    case (X =:= nil orelse X =:= []) of
        true -> true;
        false ->
            ((is_list(X) andalso X =/= []) andalso
                is_atom(al_car(X)) andalso
                (al_str(al_car(X)) =:= "quote") andalso
                al_null(al_nth(1, X)))
    end.

%% Recognizes syntactically pure atomic expressions (literals, symbols, `quote`, and `__xa_vec_lit`).
xa_o2_pure_atom_p(E) ->
    ((E =:= nil orelse E =:= []) orelse
        is_number(E) orelse
        is_list(E) orelse
        is_atom(E) orelse
        ((is_list(E) andalso E =/= []) andalso
            is_atom(al_car(E)) andalso
            ((al_str(al_car(E)) =:= "quote") orelse (al_str(al_car(E)) =:= "__xa_vec_lit")))).

%% Verifies an atomic expression is pure and (if a symbol) lexically bound or `t`, avoiding unbound-variable traps.
xa_o2_pure_atom_lex_p(E, Lex) ->
    case is_atom(E) of
        true ->
            Nm = al_str(E),
            ((Nm =:= "t") orelse (not al_null(xa_sb_has_p(Nm, Lex))));
        false -> xa_o2_pure_atom_p(E)
    end.

%% Checks that every element in an argument list satisfies `xa-o2-pure-atom-lex-p`.
xa_o2_all_pure_lex_p(Xs, Lex) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xa_o2_pure_atom_lex_p(al_car(Xs), Lex)) of
            true -> xa_o2_all_pure_lex_p(al_cdr(Xs), Lex);
            false -> nil
        end
    end.

%% Tests whether an AST literal is an integer fitting in Alien's 61-bit tagged fixnum range.
xa_o2_fixnum_lit_p(X) ->
    case is_number(X) of true -> xa_fixnum_fits(X); false -> nil end.

%% Extracts the inner operand of an unshadowed 1-arg `(not x)` or `(null x)` call for `if` branch inversion.
xa_o2_not_call_arg(C, Shad) ->
    case ((is_list(C) andalso C =/= []) andalso
        is_atom(al_car(C)) andalso
        al_pairp(al_cdr(C)) andalso
        al_null(al_cdr(al_cdr(C)))) of
        true ->
            Hn = al_str(al_car(C)),
            case (((Hn =:= "not") orelse (Hn =:= "null")) andalso al_null(xa_o2_shadowed_p(Hn, Shad))) of
                true -> al_cdr(C);
                false -> nil
            end;
        false -> nil
    end.

%% Tests whether an AST expression is statically truthy (unshadowed `t`, number, string, vector lit, or non-nil quote).
xa_o2_is_true_lit_p(X, Shad) ->
    case ((al_null(xa_sb_has_p("t", Shad)) andalso (X =:= true)) orelse is_number(X) orelse is_list(X)) of
        true -> true;
        false ->
            ((is_list(X) andalso X =/= []) andalso
                is_atom(al_car(X)) andalso
                ((al_str(al_car(X)) =:= "__xa_vec_lit") orelse
                    ((al_str(al_car(X)) =:= "quote") andalso (not al_null(al_nth(1, X))))))
    end.

%% Bottom-up `-O2` `if` simplifier folding constant conditions and eliminating `(not ...)`/`(null ...)` by
%% swapping branches.
xa_o2_simplify_if(Hd, Args, Argc, Shad) ->
    case (Argc =:= 2) of
        true -> Tst = al_car(Args),
        Thn = al_nth(1, Args),
        case al_truthy(xa_o2_is_true_lit_p(Tst, Shad)) of
            true -> Thn;
            false -> case al_truthy(xa_o2_is_false_lit_p(Tst)) of
                true -> nil;
                false -> Na = xa_o2_not_call_arg(Tst, Shad),
                case (Na =:= nil orelse Na =:= []) of
                    true -> al_cons(Hd, Args);
                    false ->
                        X = al_car(Na),
                        case al_truthy(xa_o2_is_true_lit_p(X, Shad)) of
                            true -> nil;
                            false -> case al_truthy(xa_o2_is_false_lit_p(X)) of
                                true -> Thn;
                                false -> ['if', X, nil, Thn]
                            end
                        end
                end
            end
        end;
        false -> case (Argc =:= 3) of
            true -> Tst_1 = al_car(Args),
            Thn_1 = al_nth(1, Args),
            Els = al_nth(2, Args),
            case al_truthy(xa_o2_is_true_lit_p(Tst_1, Shad)) of
                true -> Thn_1;
                false -> case al_truthy(xa_o2_is_false_lit_p(Tst_1)) of
                    true -> Els;
                    false -> Na_1 = xa_o2_not_call_arg(Tst_1, Shad),
                    case (Na_1 =:= nil orelse Na_1 =:= []) of
                        true -> al_cons(Hd, Args);
                        false ->
                            X_1 = al_car(Na_1),
                            case al_truthy(xa_o2_is_true_lit_p(X_1, Shad)) of
                                true -> Els;
                                false -> case al_truthy(xa_o2_is_false_lit_p(X_1)) of
                                    true -> Thn_1;
                                    false -> ['if', X_1, Els, Thn_1]
                                end
                            end
                    end
                end
            end;
            false -> al_cons(Hd, Args)
        end
    end.

%% Bottom-up `-O2` constant folder for 2-arg `fx*` arithmetic, comparisons, bitwise ops, and overflow-checked shifts.
xa_o2_simplify_fx2(Hd, Hn, A, B, Shad) ->
    case ((Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fx*")) of
        true -> case (al_truthy(xa_o2_fixnum_lit_p(A)) andalso al_truthy(xa_o2_fixnum_lit_p(B))) of
            true ->
                R = case (Hn =:= "fx+") of
                    true -> (A + B);
                    false -> case (Hn =:= "fx-") of
                        true -> (A - B);
                        false -> (A * B)
                    end
                end,
                case al_truthy(xa_fixnum_fits(R)) of
                    true -> R;
                    false -> [Hd, A, B]
                end;
            false -> [Hd, A, B]
        end;
        false -> case ((Hn =:= "fx<") orelse
            (Hn =:= "fx>") orelse
            (Hn =:= "fx<=") orelse
            (Hn =:= "fx>=") orelse
            (Hn =:= "fx=")) of
            true -> case (al_truthy(xa_o2_fixnum_lit_p(A)) andalso al_truthy(xa_o2_fixnum_lit_p(B))) of
                true ->
                    case (Hn =:= "fx<") of
                        true -> case (A < B) of
                            true -> [quote, true];
                            false -> nil
                        end;
                        false -> case (Hn =:= "fx>") of
                            true -> case (A > B) of
                                true -> [quote, true];
                                false -> nil
                            end;
                            false -> case (Hn =:= "fx<=") of
                                true -> case (A =< B) of
                                    true -> [quote, true];
                                    false -> nil
                                end;
                                false -> case (Hn =:= "fx>=") of
                                    true -> case (A >= B) of
                                        true -> [quote, true];
                                        false -> nil
                                    end;
                                    false -> case (A == B) of
                                        true -> [quote, true];
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end;
                false -> [Hd, A, B]
            end;
            false -> case ((Hn =:= "fxand") orelse (Hn =:= "fxor") orelse (Hn =:= "fxxor")) of
                true -> case (al_truthy(xa_o2_fixnum_lit_p(A)) andalso al_truthy(xa_o2_fixnum_lit_p(B))) of
                    true ->
                        R_1 = case (Hn =:= "fxand") of
                            true -> (A band B);
                            false -> case (Hn =:= "fxor") of
                                true -> (A bor B);
                                false -> (A bxor B)
                            end
                        end,
                        case al_truthy(xa_fixnum_fits(R_1)) of
                            true -> R_1;
                            false -> [Hd, A, B]
                        end;
                    false -> [Hd, A, B]
                end;
                false -> case ((Hn =:= "fxshl") orelse (Hn =:= "fxshr")) of
                    true -> case (al_truthy(xa_o2_fixnum_lit_p(A)) andalso
                        al_truthy(xa_o2_fixnum_lit_p(B)) andalso
                        (B >= 0) andalso
                        (B =< 60)) of
                        true ->
                            case (Hn =:= "fxshl") of
                                true ->
                                    R_2 = al_wrap((A bsl (B band 63))),
                                    case (al_truthy(xa_fixnum_fits(R_2)) andalso ((R_2 bsr (B band 63)) =:= A)) of
                                        true -> R_2;
                                        false -> [Hd, A, B]
                                    end;
                                false ->
                                    R_3 = (A bsr (B band 63)),
                                    case al_truthy(xa_fixnum_fits(R_3)) of
                                        true -> R_3;
                                        false -> [Hd, A, B]
                                    end
                            end;
                        false -> [Hd, A, B]
                    end;
                    false -> [Hd, A, B]
                end
            end
        end
    end.

%% Bottom-up `-O2` scalar replacement (SRA): folds `car`/`cdr` of `cons`, `vec-ref`/`at`/raw-ref of
%% constructors, and `vec-len`/`len` when discarded args are pure.
xa_o2_simplify_sra(Hd, Hn, Args, Argc, Shad) ->
    case ((Argc =:= 1) andalso ((Hn =:= "car") orelse (Hn =:= "cdr"))) of
        true -> Inner = al_car(Args),
        case ((is_list(Inner) andalso Inner =/= []) andalso
            is_atom(al_car(Inner)) andalso
            al_null(xa_o2_shadowed_p(al_str(al_car(Inner)), Shad)) andalso
            (al_str(al_car(Inner)) =:= "cons") andalso
            (xa_list_len(al_cdr(Inner)) =:= 2)) of
            true ->
                A = al_nth(1, Inner),
                B = al_nth(2, Inner),
                case (Hn =:= "car") of
                    true -> case al_truthy(xa_o2_pure_atom_lex_p(B, Shad)) of
                        true -> A;
                        false -> al_cons(Hd, Args)
                    end;
                    false -> case al_truthy(xa_o2_pure_atom_lex_p(A, Shad)) of
                        true -> B;
                        false -> al_cons(Hd, Args)
                    end
                end;
            false -> al_cons(Hd, Args)
        end;
        false -> case ((Argc =:= 2) andalso
            ((Hn =:= "vec-ref") orelse
                (Hn =:= "at") orelse
                (Hn =:= "__xa_raw_f64_ref") orelse
                (Hn =:= "__xa_raw_i64_ref"))) of
            true -> Varg = al_car(Args),
            Idx = al_nth(1, Args),
            case ((is_list(Varg) andalso Varg =/= []) andalso
                is_atom(al_car(Varg)) andalso
                al_null(xa_o2_shadowed_p(al_str(al_car(Varg)), Shad)) andalso
                al_truthy(case (Hn =:= "__xa_raw_f64_ref") of
                    true -> (al_str(al_car(Varg)) =:= "__xa_raw_f64_struct");
                    false -> case (Hn =:= "__xa_raw_i64_ref") of
                        true -> (al_str(al_car(Varg)) =:= "__xa_raw_i64_struct");
                        false -> (al_str(al_car(Varg)) =:= "vec")
                    end
                end)) of
                true ->
                    Vargs = al_cdr(Varg),
                    Minidx = case ((Hn =:= "__xa_raw_f64_ref") orelse (Hn =:= "__xa_raw_i64_ref")) of
                        true -> 1;
                        false -> 0
                    end,
                    case (is_number(Idx) andalso
                        (Idx >= Minidx) andalso
                        (Idx < xa_list_len(Vargs)) andalso
                        al_truthy(xa_o2_all_pure_lex_p(Vargs, Shad))) of
                        true -> al_nth(Idx, Vargs);
                        false -> al_cons(Hd, Args)
                    end;
                false -> al_cons(Hd, Args)
            end;
            false -> case ((Argc =:= 1) andalso ((Hn =:= "vec-len") orelse (Hn =:= "len"))) of
                true -> Varg_1 = al_car(Args),
                case ((is_list(Varg_1) andalso Varg_1 =/= []) andalso
                    is_atom(al_car(Varg_1)) andalso
                    al_null(xa_o2_shadowed_p(al_str(al_car(Varg_1)), Shad)) andalso
                    ((al_str(al_car(Varg_1)) =:= "vec") orelse
                        (al_str(al_car(Varg_1)) =:= "__xa_raw_f64_struct") orelse
                        (al_str(al_car(Varg_1)) =:= "__xa_raw_i64_struct"))) of
                    true ->
                        Vargs_1 = al_cdr(Varg_1),
                        case al_truthy(xa_o2_all_pure_lex_p(Vargs_1, Shad)) of
                            true -> xa_list_len(Vargs_1);
                            false -> al_cons(Hd, Args)
                        end;
                    false -> al_cons(Hd, Args)
                end;
                false -> al_cons(Hd, Args)
            end
        end
    end.

%% Recognizes compile-time constant atomic expressions (nil, numbers, strings, `quote`, `__xa_vec_lit`).
xa_o2_const_atom_p(E) ->
    ((E =:= nil orelse E =:= []) orelse
        is_number(E) orelse
        is_list(E) orelse
        ((is_list(E) andalso E =/= []) andalso
            is_atom(al_car(E)) andalso
            ((al_str(al_car(E)) =:= "quote") orelse (al_str(al_car(E)) =:= "__xa_vec_lit")))).

%% Checks whether a builtin/special name is shadowed either lexically (`hn`) or flow-insensitively (`" b:<hn>"`).
xa_o2_shadowed_p(Hn, Shad) ->
    ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not al_null(xa_sb_has_p((" b:" ++ Hn), Shad)))).

%% Builtin-name shadowing, flow-insensitive per function: every parameter / let / let* / mv-let / lambda binder
%% named like a builtin and every user function named like a builtin is recorded under " b:<name>", so no
%% -O2 rewrite or analysis keyed on a builtin name fires where a local or user definition wins (Lisp-1).
%% Marks a builtin name under `" b:<name>"` in the flow-insensitive shadow set if it matches an entry in
%% `xa-builtin-info`.
xa_o2_bshad_put(Nm, Acc) ->
    case al_null(xa_builtin_info(Nm)) of
        true -> Acc;
        false -> xa_avl_put((" b:" ++ Nm), true, Acc)
    end.

%% Records any parameter or binder names that shadow builtins into the `" b:"` shadow set.
xa_o2_bshad_names(Nms, Acc) ->
    case (Nms =:= nil orelse Nms =:= []) of
        true -> Acc;
        false ->
            P = al_car(Nms),
            xa_o2_bshad_names(
                al_cdr(Nms),
                xa_o2_bshad_put(
                    al_str(case (is_list(P) andalso P =/= []) of
                        true -> al_car(P);
                        false -> P
                    end),
                    Acc
                )
            )
    end.

%% Records any `let`/`let*` binding variable names that shadow builtins into the `" b:"` shadow set.
xa_o2_bshad_bnds(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Acc;
        false -> xa_o2_bshad_bnds(al_cdr(Bnds), xa_o2_bshad_put(al_str(xa_mac_bnd_var(al_car(Bnds))), Acc))
    end.

%% Records all top-level user function names that shadow builtins into the `" b:"` shadow set.
xa_o2_bshad_fns(Fnames, Acc) ->
    case (Fnames =:= nil orelse Fnames =:= []) of
        true -> Acc;
        false -> xa_o2_bshad_fns(al_cdr(Fnames), xa_o2_bshad_put(al_str(al_car(Fnames)), Acc))
    end.

%% Explicit-stack scan collecting every local binder in a function body that shadows a builtin name (Lisp-1 hygiene).
xa_o2_bshad_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_o2_bshad_loop(Rem, Acc);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_bshad_loop(xa_rev_prepend(Expr, Rem), Acc);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_bshad_loop(Rem, Acc);
                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                    true -> xa_o2_bshad_loop(
                                        xa_rev_prepend(al_cdr(Args), xa_push_mc_rhss(al_car(Args), Rem)),
                                        xa_o2_bshad_bnds(al_car(Args), Acc)
                                    );
                                    false -> case (Hn =:= "mv-let") of
                                        true -> xa_o2_bshad_loop(
                                            al_cons(al_nth(1, Args), xa_rev_prepend(al_cdr(al_cdr(Args)), Rem)),
                                            xa_o2_bshad_names(al_car(Args), Acc)
                                        );
                                        false -> case (Hn =:= "lambda") of
                                            true -> xa_o2_bshad_loop(xa_rev_prepend(al_cdr(Args), Rem), xa_o2_bshad_names(al_car(Args), Acc));
                                            false -> case (Hn =:= "cond") of
                                                true -> xa_o2_bshad_loop(xa_leaf_cond_push(Args, Rem), Acc);
                                                false -> case (Hn =:= "case") of
                                                    true -> xa_o2_bshad_loop(al_cons(al_car(Args), xa_euv_push_case(al_cdr(Args), Rem)), Acc);
                                                    false -> xa_o2_bshad_loop(xa_rev_prepend(Args, Rem), Acc)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Matches a 3-arg `(slice s i j)` subexpression only when neither the consumer op nor `slice` is shadowed.
xa_o2_slice_call_sh(Expr, Hn, Shad) ->
    case (al_truthy(xa_o2_shadowed_p(Hn, Shad)) orelse al_truthy(xa_o2_shadowed_p("slice", Shad))) of
        true -> nil;
        false -> xa_o2_slice_call_p(Expr)
    end.

%% Fuses immediate `(consumer (slice s i j))` calls directly into zero-allocation `__xa_str_range_*` /
%% `__xa_map_get_str_range` ops.
xa_o2_simplify_slice_call(Hd, Hn, Args, Argc, Shad) ->
    case ((Argc =:= 1) andalso ((Hn =:= "slice-to-symbol") orelse (Hn =:= "sym"))) of
        true -> Sl = xa_o2_slice_call_sh(al_car(Args), Hn, Shad),
        case (Sl =:= nil orelse Sl =:= []) of
            true -> al_cons(Hd, Args);
            false -> al_cons('__xa_str_range_to_sym', Sl)
        end;
        false -> case ((Argc =:= 1) andalso ((Hn =:= "slice-to-string") orelse (Hn =:= "str"))) of
            true -> Sl_1 = xa_o2_slice_call_sh(al_car(Args), Hn, Shad),
            case (Sl_1 =:= nil orelse Sl_1 =:= []) of
                true -> al_cons(Hd, Args);
                false -> al_cons('__xa_str_range_to_str', Sl_1)
            end;
            false -> case ((Argc =:= 2) andalso ((Hn =:= "map-get") orelse (Hn =:= "get"))) of
                true -> Sl_2 = xa_o2_slice_call_sh(al_nth(1, Args), Hn, Shad),
                case (Sl_2 =:= nil orelse Sl_2 =:= []) of
                    true -> al_cons(Hd, Args);
                    false -> ['__xa_map_get_str_range' | al_cons(al_car(Args), Sl_2)]
                end;
                false -> case ((Argc =:= 2) andalso (Hn =:= "slice-eq")) of
                    true -> Sl1 = xa_o2_slice_call_sh(al_car(Args), Hn, Shad),
                    case (al_null((Sl1 =:= nil orelse Sl1 =:= [])) andalso
                        al_truthy(xa_o2_trapfree_pure_p(al_nth(1, Args), Shad))) of
                        true -> xa_append_fast(al_cons('__xa_str_range_eq', Sl1), [al_nth(1, Args)]);
                        false ->
                            Sl2 = xa_o2_slice_call_sh(al_nth(1, Args), Hn, Shad),
                            case (al_null((Sl2 =:= nil orelse Sl2 =:= [])) andalso al_truthy(xa_o2_const_atom_p(al_car(Args)))) of
                                true -> xa_append_fast(al_cons('__xa_str_range_eq', Sl2), [al_car(Args)]);
                                false -> al_cons(Hd, Args)
                            end
                    end;
                    false -> al_cons(Hd, Args)
                end
            end
        end
    end.

%% Extracts the quoted symbol from a 1-arg `(quote sym)` expression, or nil otherwise.
xa_o2_eq_sym_q(E) ->
    case ((is_list(E) andalso E =/= []) andalso
        is_atom(al_car(E)) andalso
        (al_str(al_car(E)) =:= "quote") andalso
        al_pairp(al_cdr(E)) andalso
        al_null(al_cdr(al_cdr(E))) andalso
        is_atom(al_nth(1, E))) of
        true -> al_nth(1, E);
        false -> nil
    end.

%% Normalizes an `eq`-comparable constant (`nil`, unshadowed `t`, fixnum, or quoted nil/symbol/fixnum) into
%% a tagged key.
xa_o2_const_eq_key(E, Shad) ->
    case (E =:= nil orelse E =:= []) of
        true -> al_cons(nil, 0);
        false -> case ((E =:= true) andalso al_null(xa_sb_has_p("t", Shad))) of
            true -> al_cons(sym, "t");
            false -> case (is_number(E) andalso al_truthy(xa_fixnum_fits(E))) of
                true -> al_cons(fix, E);
                false -> case ((is_list(E) andalso E =/= []) andalso
                    is_atom(al_car(E)) andalso
                    (al_str(al_car(E)) =:= "quote") andalso
                    al_pairp(al_cdr(E)) andalso
                    al_null(al_cdr(al_cdr(E)))) of
                    true -> Qv = al_nth(1, E),
                    case (Qv =:= nil orelse Qv =:= []) of
                        true -> al_cons(nil, 0);
                        false -> case is_atom(Qv) of
                            true -> al_cons(sym, string:lowercase(al_str(Qv)));
                            false -> case (is_number(Qv) andalso al_truthy(xa_fixnum_fits(Qv))) of
                                true -> al_cons(fix, Qv);
                                false -> nil
                            end
                        end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Constant-folds `(eq k1 k2)` when both operands normalize to constant `eq` keys.
xa_o2_simplify_eq(Hd, Args, Argc, Shad) ->
    case (not (Argc =:= 2)) of
        true -> al_cons(Hd, Args);
        false ->
            K1 = xa_o2_const_eq_key(al_car(Args), Shad),
            case (K1 =:= nil orelse K1 =:= []) of
                true -> al_cons(Hd, Args);
                false ->
                    K2 = xa_o2_const_eq_key(al_nth(1, Args), Shad),
                    case (K2 =:= nil orelse K2 =:= []) of
                        true -> al_cons(Hd, Args);
                        false -> case (K1 =:= K2) of
                            true -> [quote, true];
                            false -> nil
                        end
                    end
            end
    end.

%% Simplifies `and` operands by dropping constant truthy prefixes and truncating at the first constant `nil`.
xa_o2_simplify_and_loop(Xs, Acc, Shad) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [quote, true];
        false ->
            X = al_car(Xs),
            case al_null(al_cdr(Xs)) of
                true -> case (Acc =:= nil orelse Acc =:= []) of
                    true -> X;
                    false -> al_cons('and', lists:reverse(al_cons(X, Acc)))
                end;
                false -> case al_truthy(xa_o2_is_true_lit_p(X, Shad)) of
                    true -> xa_o2_simplify_and_loop(al_cdr(Xs), Acc, Shad);
                    false -> case al_truthy(xa_o2_is_false_lit_p(X)) of
                        true -> case (Acc =:= nil orelse Acc =:= []) of
                            true -> nil;
                            false -> al_cons('and', lists:reverse(al_cons(nil, Acc)))
                        end;
                        false -> xa_o2_simplify_and_loop(al_cdr(Xs), al_cons(X, Acc), Shad)
                    end
                end
            end
    end.

%% Bottom-up `-O2` short-circuit simplifier for `(and ...)`.
xa_o2_simplify_and(Args, Shad) ->
    xa_o2_simplify_and_loop(Args, nil, Shad).

%% Simplifies `or` operands by dropping constant `nil` prefixes and truncating at the first constant truthy literal.
xa_o2_simplify_or_loop(Xs, Acc, Shad) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            X = al_car(Xs),
            case al_null(al_cdr(Xs)) of
                true -> case (Acc =:= nil orelse Acc =:= []) of
                    true -> X;
                    false -> al_cons('or', lists:reverse(al_cons(X, Acc)))
                end;
                false -> case al_truthy(xa_o2_is_false_lit_p(X)) of
                    true -> xa_o2_simplify_or_loop(al_cdr(Xs), Acc, Shad);
                    false -> case al_truthy(xa_o2_is_true_lit_p(X, Shad)) of
                        true -> case (Acc =:= nil orelse Acc =:= []) of
                            true -> X;
                            false -> al_cons('or', lists:reverse(al_cons(X, Acc)))
                        end;
                        false -> xa_o2_simplify_or_loop(al_cdr(Xs), al_cons(X, Acc), Shad)
                    end
                end
            end
    end.

%% Bottom-up `-O2` short-circuit simplifier for `(or ...)`.
xa_o2_simplify_or(Args, Shad) ->
    xa_o2_simplify_or_loop(Args, nil, Shad).

%% Encodes a `case` clause key datum (nil, fixnum, symbol) into the same tagged key space as `xa-o2-const-eq-key`.
xa_o2_case_datum_key(D) ->
    case (D =:= nil orelse D =:= []) of
        true -> al_cons(nil, 0);
        false -> case (is_number(D) andalso al_truthy(xa_fixnum_fits(D))) of
            true -> al_cons(fix, D);
            false -> case is_atom(D) of
                true -> al_cons(sym, string:lowercase(al_str(D)));
                false -> nil
            end
        end
    end.

%% Checks whether a constant scrutinee key matches any datum in a `case` arm's key list (bailing on unanalyzable keys).
xa_o2_case_datums_match(K, Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> [true];
        false ->
            Dk = xa_o2_case_datum_key(al_car(Ds)),
            case (Dk =:= nil orelse Dk =:= []) of
                true -> nil;
                false -> case (K =:= Dk) of
                    true -> al_cons(true, true);
                    false -> xa_o2_case_datums_match(K, al_cdr(Ds))
                end
            end
    end.

%% Resolves a constant `case` scrutinee against clauses in order to select the matching arm or `else`/`t` default.
xa_o2_case_find_loop(K, Cls) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | [nil]];
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_pairp(al_cdr(Cl)))) of
                true -> nil;
                false ->
                    Hd = al_car(Cl),
                    Body = al_cdr(Cl),
                    case (is_atom(Hd) andalso ((al_str(Hd) =:= "else") orelse (al_str(Hd) =:= "t"))) of
                        true -> al_cons(true, Body);
                        false ->
                            Ds = case (Hd =:= nil orelse Hd =:= []) of
                                true -> nil;
                                false -> case (is_list(Hd) andalso Hd =/= []) of
                                    true -> Hd;
                                    false -> [Hd]
                                end
                            end,
                            Mr = xa_o2_case_datums_match(K, Ds),
                            case (Mr =:= nil orelse Mr =:= []) of
                                true -> nil;
                                false -> case al_truthy(al_cdr(Mr)) of
                                    true -> al_cons(true, Body);
                                    false -> xa_o2_case_find_loop(K, al_cdr(Cls))
                                end
                            end
                    end
            end
    end.

%% Constant-folds `(case const-key ...)` into the selected clause body when `case` is unshadowed and keys
%% are analyzable.
xa_o2_simplify_case(Hd, Keye, Cls, Shad) ->
    case ((Cls =:= nil orelse Cls =:= []) orelse (not al_null(xa_o2_shadowed_p("case", Shad)))) of
        true -> [Hd | al_cons(Keye, Cls)];
        false ->
            K = xa_o2_const_eq_key(Keye, Shad),
            case (K =:= nil orelse K =:= []) of
                true -> [Hd | al_cons(Keye, Cls)];
                false ->
                    Hit = xa_o2_case_find_loop(K, Cls),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> [Hd | al_cons(Keye, Cls)];
                        false -> xa_o2_wrap_body_exprs(al_cdr(Hit))
                    end
            end
    end.

%% Entry point for `-O2` bottom-up call simplification, bypassing non-special calls when the head is shadowed.
xa_o2_simplify_call(Hd, Args, Shad) ->
    Hn = al_str(Hd),
    case (al_null((Hn =:= "if")) andalso
        al_null((Hn =:= "and")) andalso
        al_null((Hn =:= "or")) andalso
        al_truthy(xa_o2_shadowed_p(Hn, Shad))) of
        true -> al_cons(Hd, Args);
        false -> xa_o2_simplify_call_core(Hd, Args, Shad)
    end.

%% Dispatches bottom-up `-O2` simplifications across `if`, `and`, `or`, `eq`, `fx*` folding, SRA, and slice fusion.
xa_o2_simplify_call_core(Hd, Args, Shad) ->
    Hn = al_str(Hd),
    Argc = xa_list_len(Args),
    case (Hn =:= "if") of
        true -> xa_o2_simplify_if(Hd, Args, Argc, Shad);
        false -> case (Hn =:= "and") of
            true -> xa_o2_simplify_and(Args, Shad);
            false -> case (Hn =:= "or") of
                true -> xa_o2_simplify_or(Args, Shad);
                false -> case al_truthy(xa_avl_get(Hn, Shad)) of
                    true -> al_cons(Hd, Args);
                    false -> case (Hn =:= "eq") of
                        true -> xa_o2_simplify_eq(Hd, Args, Argc, Shad);
                        false -> case ((Argc =:= 2) andalso
                            ((Hn =:= "fx+") orelse
                                (Hn =:= "fx-") orelse
                                (Hn =:= "fx*") orelse
                                (Hn =:= "fx<") orelse
                                (Hn =:= "fx>") orelse
                                (Hn =:= "fx<=") orelse
                                (Hn =:= "fx>=") orelse
                                (Hn =:= "fx=") orelse
                                (Hn =:= "fxand") orelse
                                (Hn =:= "fxor") orelse
                                (Hn =:= "fxxor") orelse
                                (Hn =:= "fxshl") orelse
                                (Hn =:= "fxshr"))) of
                            true -> xa_o2_simplify_fx2(Hd, Hn, al_car(Args), al_nth(1, Args), Shad);
                            false -> case ((Hn =:= "car") orelse
                                (Hn =:= "cdr") orelse
                                (Hn =:= "vec-ref") orelse
                                (Hn =:= "at") orelse
                                (Hn =:= "vec-len") orelse
                                (Hn =:= "len") orelse
                                (Hn =:= "__xa_raw_f64_ref") orelse
                                (Hn =:= "__xa_raw_i64_ref")) of
                                true -> xa_o2_simplify_sra(Hd, Hn, Args, Argc, Shad);
                                false -> xa_o2_simplify_slice_call(Hd, Hn, Args, Argc, Shad)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Zips variable names and value expressions into `let` binding pairs for `(mv-let vars (values ...) ...)` lowering.
xa_o2_zip_bnds(Vars, Exprs, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_o2_zip_bnds(al_cdr(Vars), al_cdr(Exprs), al_cons([al_car(Vars), al_car(Exprs)], Acc))
    end.

%% Lowers `(mv-let (v1 ... vn) (values e1 ... en) body...)` with matching arity directly into a plain `let`.
xa_o2_simplify_mvlet(Vars, Prod, Body) ->
    case ((is_list(Prod) andalso Prod =/= []) andalso
        is_atom(al_car(Prod)) andalso
        (al_str(al_car(Prod)) =:= "values")) of
        true ->
            case (xa_list_len(Vars) =:= xa_list_len(al_cdr(Prod))) of
                true -> ['let' | al_cons(xa_o2_zip_bnds(Vars, al_cdr(Prod), nil), Body)];
                false -> ['mv-let' | [Vars | al_cons(Prod, Body)]]
            end;
        false -> ['mv-let' | [Vars | al_cons(Prod, Body)]]
    end.

%% Wraps a list of body forms into `nil`, the lone expression, or `(progn ...)`.
xa_o2_wrap_body_exprs(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_car(Xs);
            false -> al_cons(progn, Xs)
        end
    end.

%% Checks whether any sibling `let` binding other than index `idx` binds `nm` (guarding against
%% duplicate-binder hazards).
xa_o2_let_other_binds_p(Bnds, Idx, Cur, Nm) ->
    case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> case (Bnds =:= nil orelse Bnds =:= []) of
            true -> nil;
            false -> case (Cur =:= Idx) of
                true -> xa_o2_let_other_binds_p(al_cdr(Bnds), Idx, (Cur + 1), Nm);
                false -> case (al_str(xa_mac_bnd_var(al_car(Bnds))) =:= Nm) of
                    true -> true;
                    false -> xa_o2_let_other_binds_p(al_cdr(Bnds), Idx, (Cur + 1), Nm)
                end
            end
        end
    end.

%% Builtins (`list`, `vec`, `cons`, `eq`, type predicates) guaranteed never to raise a runtime error
%% regardless of operand values.
xa_o2_trapfree_op_p(Hn, Argc) ->
    case al_truthy(xa_str_in(Hn, "list", "vec")) of
        true -> true;
        false -> case (Argc =:= 1) of
            true -> xa_str_in(
                Hn,
                "null",
                "not",
                "pairp",
                "symbolp",
                "stringp",
                "numberp",
                "vecp",
                "__xa_plain_vec_p",
                "mapp",
                "f64p",
                "slicep",
                "pidp",
                "futurep"
            );
            false -> case (Argc =:= 3) of
                true -> xa_str_in(Hn, "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p");
                false -> case (Argc =:= 2) of true -> xa_str_in(Hn, "cons", "eq"); false -> nil end
            end
        end
    end.

%% Checks whether an expression is a trap-free pure atom or single-level trap-free builtin call over pure lexical atoms.
xa_o2_trapfree_pure_p(Expr, Lex) ->
    case al_truthy(xa_o2_pure_atom_lex_p(Expr, Lex)) of
        true -> true;
        false -> case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
            true -> Hn = al_str(al_car(Expr)),
            Args = al_cdr(Expr),
            case al_null(xa_o2_shadowed_p(Hn, Lex)) of
                true ->
                    case al_truthy(xa_o2_trapfree_op_p(Hn, xa_list_len(Args))) of
                        true ->
                            xa_o2_all_pure_lex_p(Args, Lex);
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Shared user-function purity check (fid > 0, non-nil body, untraced, cmask = 0, no fncaps, not !dyn).
xa_o2_funs_pure_raw_p(Fname, Funs, Fncaps, Globs, Tfn) ->
    case ((Fname =:= nil orelse Fname =:= []) orelse (al_len(Fname) =:= 0)) of
        true -> nil;
        false -> case al_truthy(xa_trace_matches_p(Tfn, Fname)) of
            true -> nil;
            false -> Frec = xa_sb_get_val(Fname, Funs),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> nil;
                false -> case ((al_car(Frec) =< 0) orelse al_null(al_nth(3, Frec))) of
                    true -> nil;
                    false -> Chit = xa_sb_get(Fname, Fncaps),
                    Cspec = case ((Chit =:= nil orelse Chit =:= []) orelse al_null(al_cdr(Chit))) of
                        true -> nil;
                        false -> al_cdr(Chit)
                    end,
                    Dcaps = case (Cspec =:= nil orelse Cspec =:= []) of
                        true -> nil;
                        false -> al_car(Cspec)
                    end,
                    case (not (Dcaps =:= nil orelse Dcaps =:= [])) of
                        true -> nil;
                        false ->
                            Xhit = case (Globs =:= nil orelse Globs =:= []) of
                                true -> nil;
                                false -> xa_sb_get((" ?xf " ++ string:lowercase(Fname)), Globs)
                            end,
                            case (Xhit =:= nil orelse Xhit =:= []) of
                                true -> true;
                                false -> (is_number(al_cdr(Xhit)) andalso (al_cdr(Xhit) =:= 0))
                            end
                    end
                end
            end
        end
    end.

%% Verifies an inferred argument type satisfies a callee parameter type without risking a runtime type trap.
xa_o2_tf_typ_match_p(Arg, Atyp, Pt, Stypes) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> true;
        false -> case (Atyp =:= Pt) of
            true -> true;
            false -> case ((Pt =:= "vec") andalso
                al_truthy(xa_typ_is_struct_p(Atyp)) andalso
                (not al_null(xa_typ_stypes_rec(Atyp, Stypes)))) of
                true -> true;
                false -> ((Pt =:= "list") andalso ((Atyp =:= "pair") orelse (Arg =:= nil orelse Arg =:= [])))
            end
        end
    end.

%% Checks whether a type denotes a non-generic 1–6 field all-`i64` raw struct (whose fields can hold full
%% 64-bit ints, not just 61-bit fixnums).
xa_o2_raw_i64_struct_p(Tp, Stypes) ->
    case (al_null(is_list(Tp)) orelse
        (Stypes =:= nil orelse Stypes =:= []) orelse
        al_truthy(xa_typ_stypes_generic_p(Tp, Stypes))) of
        true -> nil;
        false ->
            Rec = xa_typ_stypes_rec(Tp, Stypes),
            case ((Rec =:= nil orelse Rec =:= []) orelse (al_car(Rec) < 0)) of
                true -> nil;
                false ->
                    Nf = al_car(Rec),
                    case (Nf >= 1) of
                        true ->
                            case (Nf =< 6) of true -> xa_typ_all_i64_fields_p(al_cdr(Rec)); false -> nil end;
                        false -> nil
                    end
            end
    end.

%% Detects pre-`-O2` generated constructors/updaters of raw-i64 structs whose `i64` parameters may legitimately
%% receive full 64-bit bigints.
xa_o2_raw_i64_ctor_body_p(Fname, Body, Typtbl) ->
    case ((Typtbl =:= nil orelse Typtbl =:= []) orelse (al_len(Fname) =:= 0)) of
        true -> nil;
        false ->
            Ftypes = al_car(Typtbl),
            Stypes = al_car(al_cdr(Typtbl)),
            Fhit = xa_sb_get_val(Fname, Ftypes),
            Rt = case (Fhit =:= nil orelse Fhit =:= []) of
                true -> 0;
                false -> al_cdr(Fhit)
            end,
            case (not al_null(xa_o2_raw_i64_struct_p(Rt, Stypes))) of
                true ->
                    xa_typ_stypes_has_ri64_ctor_p(Fname, Body, Stypes);
                false -> nil
            end
    end.

%% Seeds the strict-61-bit-fixnum environment (`sfenv`) from unmutated `i64` parameters (disabled for
%% raw-i64 struct ctors).
xa_o2_sfenv_init_params(Params, Ptypes, Allowbig, Mset, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Pn = al_str(al_car(Params)),
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            Ok = ((Allowbig =:= nil orelse Allowbig =:= []) andalso
                al_null(xa_sb_has_p(Pn, Mset)) andalso
                (Pt =:= 1)),
            xa_o2_sfenv_init_params(
                al_cdr(Params),
                Rpt,
                Allowbig,
                Mset,
                xa_avl_put(
                    Pn,
                    case al_truthy(Ok) of
                        true -> true;
                        false -> nil
                    end,
                    Acc
                )
            )
    end.

%% Clears strict-fixnum knowledge for newly bound local variables (`mv-let`) in `sfenv`.
xa_o2_sfenv_shadow(Syms, Sfenv) ->
    case ((Syms =:= nil orelse Syms =:= []) orelse al_null((is_list(Syms) andalso Syms =/= []))) of
        true -> Sfenv;
        false ->
            S = al_car(Syms),
            Nsf = case is_atom(S) of
                true -> xa_avl_put(al_str(S), nil, Sfenv);
                false -> case is_list(S) of
                    true -> xa_avl_put(S, nil, Sfenv);
                    false -> Sfenv
                end
            end,
            xa_o2_sfenv_shadow(al_cdr(Syms), Nsf)
    end.

%% Length builtins guaranteed to return a non-negative 61-bit fixnum whenever their argument has the
%% matching container type.
xa_o2_sf_len_op_p(Hn) ->
    xa_str_in(
        Hn,
        "len",
        "string-length",
        "vec-len",
        "map-len",
        "slice-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len"
    ).

%% Fixnum arithmetic/bitwise ops whose outputs remain strict 61-bit fixnums when all operands are strict fixnums.
xa_o2_sf_fx_op_p(Hn, Argc) ->
    case (Hn =:= "fx-") of
        true -> ((Argc =:= 1) orelse (Argc =:= 2));
        false ->
            case (Argc =:= 2) of
                true ->
                    xa_str_in(Hn, "fx+", "fx*", "fxand", "fxor", "fxxor", "fxshl", "fxshr");
                false -> nil
            end
    end.

%% Small-integer element/char-code builtins whose results always fit in a 61-bit tagged fixnum.
xa_o2_sf_small_int_bi_p(Hn, Argc) ->
    case ((Argc =:= 1) andalso (Hn =:= "char-code")) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Argc =:= 2) of
                true ->
                    xa_str_in(Hn, "i32-vec-ref", "u8-vec-ref", "char-code-at", "byte");
                false -> nil
            end
    end.

%% Collects `cond` branch tails up to an unconditional default (`t`/`else`/`otherwise`) for strict-fixnum proof.
xa_o2_sf_cond_exprs(Cls, Lex, Funs, Globs, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse
                al_null(xa_proper_list_p(Cl)) orelse
                al_null(al_pairp(al_cdr(Cl)))) of
                true -> nil;
                false ->
                    Tst = al_car(Cl),
                    Nacc = al_cons(xa_typ_last_expr(al_cdr(Cl)), Acc),
                    case (al_truthy(xa_cond_is_default_p(Tst, xa_avl_get("t", Lex))) orelse
                        al_truthy(xa_o2_tf_cond_kw_p(Tst, Lex, Funs, Globs))) of
                        true -> lists:reverse(Nacc);
                        false -> xa_o2_sf_cond_exprs(al_cdr(Cls), Lex, Funs, Globs, Nacc)
                    end
            end
    end.

%% Explicit-stack analyzer proving an expression is strictly a 61-bit fixnum (never a heap bigint), ensuring
%% `fx*` ops cannot trap.
xa_o2_sf_eval(Expr, Sfenv, Lex, Tenv, Kstk, Sfctx) ->
    case is_number(Expr) of
        true -> xa_o2_sf_cont(xa_fixnum_fits(Expr), Kstk, Sfctx);
        false -> case ((Expr =:= nil orelse Expr =:= []) orelse is_list(Expr) orelse (Expr =:= true)) of
            true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
            false -> case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                Mset = al_nth(3, al_nth(1, Sfctx)),
                xa_o2_sf_cont(
                    case al_null(xa_sb_has_p(Nm, Mset)) of true -> xa_o2_bce_avl_true(Nm, Sfenv); false -> nil end,
                    Kstk,
                    Sfctx
                );
                false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse
                    al_null(xa_proper_list_p(Expr)) orelse
                    al_null(is_atom(al_car(Expr)))) of
                    true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                    false -> Hn = al_str(al_car(Expr)),
                    Args = al_cdr(Expr),
                    Argc = xa_list_len(Args),
                    case (Hn =:= "quote") of
                        true -> xa_o2_sf_cont(
                            case (Argc =:= 1) of
                                true ->
                                    case is_number(al_car(Args)) of true -> xa_fixnum_fits(al_car(Args)); false -> nil end;
                                false -> nil
                            end,
                            Kstk,
                            Sfctx
                        );
                        false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena")) of
                            true -> case (Args =:= nil orelse Args =:= []) of
                                true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                false -> xa_o2_sf_eval(xa_typ_last_expr(Args), Sfenv, Lex, Tenv, Kstk, Sfctx)
                            end;
                            false -> case (Hn =:= "__xa_uniq") of
                                true -> case al_pairp(al_cdr(Args)) of
                                    true -> xa_o2_sf_eval(al_nth(1, Args), Sfenv, Lex, Tenv, Kstk, Sfctx);
                                    false -> xa_o2_sf_cont(nil, Kstk, Sfctx)
                                end;
                                false -> case (Hn =:= "if") of
                                    true -> case (Argc =:= 3) of
                                        true ->
                                            xa_o2_sf_eval(
                                                al_nth(1, Args),
                                                Sfenv,
                                                Lex,
                                                Tenv,
                                                al_cons([0, [al_nth(2, Args)], Sfenv, Lex, Tenv], Kstk),
                                                Sfctx
                                            );
                                        false -> xa_o2_sf_cont(nil, Kstk, Sfctx)
                                    end;
                                    false -> case (Hn =:= "cond") of
                                        true -> Tstate = al_nth(1, Sfctx),
                                        Es = xa_o2_sf_cond_exprs(Args, Lex, al_nth(5, Tstate), al_nth(2, Sfctx), nil),
                                        case (Es =:= nil orelse Es =:= []) of
                                            true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                            false -> xa_o2_sf_eval(al_car(Es), Sfenv, Lex, Tenv, al_cons([0, al_cdr(Es), Sfenv, Lex, Tenv], Kstk), Sfctx)
                                        end;
                                        false -> case (Hn =:= "case") of
                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                false ->
                                                    Es_1 = xa_typ_case_exprs(al_cdr(Args), nil, nil),
                                                    case (Es_1 =:= nil orelse Es_1 =:= []) of
                                                        true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                        false ->
                                                            xa_o2_sf_eval(
                                                                al_car(Es_1),
                                                                Sfenv,
                                                                Lex,
                                                                Tenv,
                                                                al_cons([0, al_cdr(Es_1), Sfenv, Lex, Tenv], Kstk),
                                                                Sfctx
                                                            )
                                                    end
                                            end;
                                            false -> case (Hn =:= "let") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                    al_null(al_pairp(al_cdr(Args))) orelse
                                                    al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
                                                    true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                    false ->
                                                        Bnds = al_car(Args),
                                                        Lastb = xa_typ_last_expr(al_cdr(Args)),
                                                        case (Bnds =:= nil orelse Bnds =:= []) of
                                                            true -> xa_o2_sf_eval(Lastb, Sfenv, Lex, Tenv, Kstk, Sfctx);
                                                            false ->
                                                                B0 = al_car(Bnds),
                                                                V0 = al_str(xa_mac_bnd_var(B0)),
                                                                Rhs0 = al_nth(1, B0),
                                                                xa_o2_sf_eval(
                                                                    Rhs0,
                                                                    Sfenv,
                                                                    Lex,
                                                                    Tenv,
                                                                    al_cons([1, V0, Rhs0, al_cdr(Bnds), Bnds, Lastb, Sfenv, Lex, Tenv, Sfenv, Lex, Tenv], Kstk),
                                                                    Sfctx
                                                                )
                                                        end
                                                end;
                                                false -> case (Hn =:= "let*") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                        al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
                                                        true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                        false ->
                                                            Bnds_1 = al_car(Args),
                                                            Lastb_1 = xa_typ_last_expr(al_cdr(Args)),
                                                            case (Bnds_1 =:= nil orelse Bnds_1 =:= []) of
                                                                true -> xa_o2_sf_eval(Lastb_1, Sfenv, Lex, Tenv, Kstk, Sfctx);
                                                                false ->
                                                                    B0_1 = al_car(Bnds_1),
                                                                    V0_1 = al_str(xa_mac_bnd_var(B0_1)),
                                                                    Rhs0_1 = al_nth(1, B0_1),
                                                                    xa_o2_sf_eval(
                                                                        Rhs0_1,
                                                                        Sfenv,
                                                                        Lex,
                                                                        Tenv,
                                                                        al_cons([2, V0_1, Rhs0_1, al_cdr(Bnds_1), Lastb_1, Sfenv, Lex, Tenv], Kstk),
                                                                        Sfctx
                                                                    )
                                                            end
                                                    end;
                                                    false -> case (Hn =:= "mv-let") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                            al_null(al_pairp(al_cdr(Args))) orelse
                                                            al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                            al_null(xa_proper_list_p(al_car(Args))) orelse
                                                            al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                            true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                            false ->
                                                                Vars = al_car(Args),
                                                                Nsf = xa_o2_sfenv_shadow(Vars, Sfenv),
                                                                Nlex = xa_sym_set_add_list(Vars, Lex),
                                                                Ntenv = xa_typ_env_shadow(Vars, Tenv),
                                                                xa_o2_sf_eval(xa_typ_last_expr(al_cdr(al_cdr(Args))), Nsf, Nlex, Ntenv, Kstk, Sfctx)
                                                        end;
                                                        false -> case ((Hn =:= "or") orelse
                                                            (al_truthy(xa_o2_sf_fx_op_p(Hn, Argc)) andalso
                                                                al_null(xa_sb_has_p(Hn, Lex)) andalso
                                                                al_null(xa_sb_has_p(Hn, al_nth(5, al_nth(1, Sfctx)))))) of
                                                            true -> case (Args =:= nil orelse Args =:= []) of
                                                                true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                                false ->
                                                                    xa_o2_sf_eval(
                                                                        al_car(Args),
                                                                        Sfenv,
                                                                        Lex,
                                                                        Tenv,
                                                                        al_cons([0, al_cdr(Args), Sfenv, Lex, Tenv], Kstk),
                                                                        Sfctx
                                                                    )
                                                            end;
                                                            false -> case (al_truthy(xa_o2_special_head_p(Hn)) orelse (not al_null(xa_sb_has_p(Hn, Lex)))) of
                                                                true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                                false -> Totalset = al_nth(0, Sfctx),
                                                                Tstate_1 = al_nth(1, Sfctx),
                                                                Funs = al_nth(5, Tstate_1),
                                                                Frec = xa_sb_get_val(Hn, Funs),
                                                                case (not (Frec =:= nil orelse Frec =:= [])) of
                                                                    true -> Ftypes = al_nth(1, Tstate_1),
                                                                    Fthit = xa_sb_get_val(Hn, Ftypes),
                                                                    Okfn = case (not (Totalset =:= nil orelse Totalset =:= [])) of
                                                                        true ->
                                                                            case (not (Hn =:= al_car(Tstate_1))) of
                                                                                true ->
                                                                                    case al_truthy(xa_sb_has_p(Hn, Totalset)) of
                                                                                        true ->
                                                                                            ((Argc =:= al_nth(1, Frec)) andalso
                                                                                                (not (Fthit =:= nil orelse Fthit =:= [])) andalso
                                                                                                (al_cdr(Fthit) =:= 1));
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end,
                                                                    xa_o2_sf_cont(Okfn, Kstk, Sfctx);
                                                                    false -> case al_truthy(xa_o2_shadowed_p(Hn, Lex)) of
                                                                        true -> xa_o2_sf_cont(nil, Kstk, Sfctx);
                                                                        false -> case ((Argc =:= 1) andalso al_truthy(xa_o2_sf_len_op_p(Hn))) of
                                                                            true -> xa_o2_sf_cont(xa_o2_tf_len_typ_p(Hn, xa_typ_infer_val(al_car(Args), Tenv, Tstate_1)), Kstk, Sfctx);
                                                                            false -> xa_o2_sf_cont(xa_o2_sf_small_int_bi_p(Hn, Argc), Kstk, Sfctx)
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Continuation handler for `xa-o2-sf-eval` conjoining branch fixnum proofs and tracking `let`/`let*` bindings.
xa_o2_sf_cont(Val, Kstk, Sfctx) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true ->
                    case (Val =:= nil orelse Val =:= []) of
                        true -> xa_o2_sf_cont(nil, Rem, Sfctx);
                        false ->
                            Todo = al_nth(1, Fr),
                            case (Todo =:= nil orelse Todo =:= []) of
                                true -> xa_o2_sf_cont(true, Rem, Sfctx);
                                false ->
                                    xa_o2_sf_eval(
                                        al_car(Todo),
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        al_cons([0, al_cdr(Todo), al_nth(2, Fr), al_nth(3, Fr), al_nth(4, Fr)], Rem),
                                        Sfctx
                                    )
                            end
                    end;
                false ->
                    Tstate = al_nth(1, Sfctx),
                    Mset = al_nth(3, Tstate),
                    case (Kind =:= 1) of
                        true ->
                            Vn = al_nth(1, Fr),
                            Rhs = al_nth(2, Fr),
                            Btodo = al_nth(3, Fr),
                            Allb = al_nth(4, Fr),
                            Lastb = al_nth(5, Fr),
                            Osf = al_nth(6, Fr),
                            Olex = al_nth(7, Fr),
                            Otenv = al_nth(8, Fr),
                            Dupp = (xa_o2_bce_count_bnd(Allb, Vn, 0) > 1),
                            Ismut = (not al_null(xa_sb_has_p(Vn, Mset))),
                            Nsf = xa_avl_put(
                                Vn,
                                case ((Dupp =:= nil orelse Dupp =:= []) andalso
                                    (Ismut =:= nil orelse Ismut =:= []) andalso
                                    al_truthy(Val)) of
                                    true -> true;
                                    false -> nil
                                end,
                                al_nth(9, Fr)
                            ),
                            Nlex = xa_avl_put(Vn, true, al_nth(10, Fr)),
                            Ntenv = xa_avl_put(
                                Vn,
                                case al_truthy(Ismut) of
                                    true -> 0;
                                    false -> xa_typ_infer_val(Rhs, Otenv, Tstate)
                                end,
                                al_nth(11, Fr)
                            ),
                            case (Btodo =:= nil orelse Btodo =:= []) of
                                true -> xa_o2_sf_eval(Lastb, Nsf, Nlex, Ntenv, Rem, Sfctx);
                                false ->
                                    Bn = al_car(Btodo),
                                    Nvn = al_str(xa_mac_bnd_var(Bn)),
                                    Nrhs = al_nth(1, Bn),
                                    xa_o2_sf_eval(
                                        Nrhs,
                                        Osf,
                                        Olex,
                                        Otenv,
                                        al_cons([1, Nvn, Nrhs, al_cdr(Btodo), Allb, Lastb, Osf, Olex, Otenv, Nsf, Nlex, Ntenv], Rem),
                                        Sfctx
                                    )
                            end;
                        false ->
                            Vn_1 = al_nth(1, Fr),
                            Rhs_1 = al_nth(2, Fr),
                            Btodo_1 = al_nth(3, Fr),
                            Lastb_1 = al_nth(4, Fr),
                            Ismut_1 = (not al_null(xa_sb_has_p(Vn_1, Mset))),
                            Nsf_1 = xa_avl_put(
                                Vn_1,
                                case ((Ismut_1 =:= nil orelse Ismut_1 =:= []) andalso al_truthy(Val)) of
                                    true -> true;
                                    false -> nil
                                end,
                                al_nth(5, Fr)
                            ),
                            Nlex_1 = xa_avl_put(Vn_1, true, al_nth(6, Fr)),
                            Ntenv_1 = xa_avl_put(
                                Vn_1,
                                case al_truthy(Ismut_1) of
                                    true -> 0;
                                    false -> xa_typ_infer_val(Rhs_1, al_nth(7, Fr), Tstate)
                                end,
                                al_nth(7, Fr)
                            ),
                            case (Btodo_1 =:= nil orelse Btodo_1 =:= []) of
                                true -> xa_o2_sf_eval(Lastb_1, Nsf_1, Nlex_1, Ntenv_1, Rem, Sfctx);
                                false ->
                                    Bn_1 = al_car(Btodo_1),
                                    Nvn_1 = al_str(xa_mac_bnd_var(Bn_1)),
                                    Nrhs_1 = al_nth(1, Bn_1),
                                    xa_o2_sf_eval(
                                        Nrhs_1,
                                        Nsf_1,
                                        Nlex_1,
                                        Ntenv_1,
                                        al_cons([2, Nvn_1, Nrhs_1, al_cdr(Btodo_1), Lastb_1, Nsf_1, Nlex_1, Ntenv_1], Rem),
                                        Sfctx
                                    )
                            end
                    end
            end
    end.

%% Entry point proving an expression evaluates to a strict 61-bit tagged fixnum under `sfenv`/`tenv`/`totalset`.
xa_o2_strict_fixnum_p(Expr, Sfenv, Lex, Tenv, Tstate, Totalset, Globs) ->
    xa_o2_sf_eval(Expr, Sfenv, Lex, Tenv, nil, [Totalset, Tstate, Globs]).

%% Verifies every call argument satisfies a total callee's parameter types (requiring strict 61-bit fixnum
%% for `i64` params).
xa_o2_tf_args_match_p(Args, Ptypes, Sfenv, Lex, Tenv, Tstate, Totalset, Globs) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false ->
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            A0 = al_car(Args),
            Ok = case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
                true -> true;
                false -> case (Pt =:= 1) of
                    true -> xa_o2_strict_fixnum_p(A0, Sfenv, Lex, Tenv, Tstate, Totalset, Globs);
                    false -> xa_o2_tf_typ_match_p(A0, xa_typ_infer_val(A0, Tenv, Tstate), Pt, al_nth(2, Tstate))
                end
            end,
            case al_truthy(Ok) of
                true -> xa_o2_tf_args_match_p(al_cdr(Args), Rpt, Sfenv, Lex, Tenv, Tstate, Totalset, Globs);
                false -> nil
            end
    end.

%% Fixnum arithmetic, comparison, and bitwise ops that are trap-free when every operand is proven a strict
%% 61-bit fixnum.
xa_o2_tf_fx_op_p(Hn, Argc) ->
    case (Hn =:= "fx-") of
        true -> ((Argc =:= 1) orelse (Argc =:= 2));
        false ->
            case (Argc =:= 2) of
                true ->
                    xa_str_in(
                        Hn,
                        "fx+",
                        "fx*",
                        "fx<",
                        "fx>",
                        "fx<=",
                        "fx>=",
                        "fx=",
                        "fxand",
                        "fxor",
                        "fxxor",
                        "fxshl",
                        "fxshr"
                    );
                false -> nil
            end
    end.

%% Matches each `*-len`/`len` builtin to the container types for which it is guaranteed never to raise a type error.
xa_o2_tf_len_typ_p(Hn, Ty) ->
    xa_str_case(
        Hn,
        ("len")(xa_str_in(Ty, "str", "vec", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "map", "slice")),
        ("string-length")((Ty =:= "str")),
        ("vec-len")((Ty =:= "vec")),
        ("map-len")((Ty =:= "map")),
        ("slice-len")((Ty =:= "slice")),
        ("i64-vec-len")((Ty =:= "i64-vec")),
        ("f64-vec-len")((Ty =:= "f64-vec")),
        ("f32-vec-len")((Ty =:= "f32-vec")),
        ("i32-vec-len")((Ty =:= "i32-vec")),
        t(((Hn =:= "u8-vec-len") andalso (Ty =:= "u8-vec")))
    ).

%% Structural equal may raise when it exceeds the comparison depth limit.
%% Checks whether a builtin call is statically trap-free given its argument types and strict-fixnum proofs
%% (excluding `equal`).
xa_o2_tf_safe_bi_p(Hn, Args, Argc, Sfenv, Lex, Tenv, Tstate, Totalset, Globs) ->
    case al_truthy(xa_o2_trapfree_op_p(Hn, Argc)) of
        true -> true;
        false -> case ((Argc =:= 1) andalso
            al_truthy(xa_str_in(Hn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "functionp"))) of
            true -> true;
            false -> case ((Argc =:= 1) andalso
                al_truthy(xa_o2_tf_len_typ_p(Hn, xa_typ_infer_val(al_car(Args), Tenv, Tstate)))) of
                true -> true;
                false -> case al_truthy(xa_o2_tf_fx_op_p(Hn, Argc)) of
                    true -> xa_o2_tf_all_fixnum_p(Args, Sfenv, Lex, Tenv, Tstate, Totalset, Globs);
                    false -> nil
                end
            end
        end
    end.

%% Verifies every argument in a list is proven a strict 61-bit fixnum via `xa-o2-strict-fixnum-p`.
xa_o2_tf_all_fixnum_p(Args, Sfenv, Lex, Tenv, Tstate, Totalset, Globs) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xa_o2_strict_fixnum_p(al_car(Args), Sfenv, Lex, Tenv, Tstate, Totalset, Globs)) of
            true -> xa_o2_tf_all_fixnum_p(al_cdr(Args), Sfenv, Lex, Tenv, Tstate, Totalset, Globs);
            false -> nil
        end
    end.

%% Recognizes unshadowed `else`/`otherwise` default-clause keywords in `cond` during totality analysis.
xa_o2_tf_cond_kw_p(Tst, Lex, Funs, Globs) ->
    case is_atom(Tst) of
        true ->
            begin
                Nm = al_str(Tst),
                (((Nm =:= "else") orelse (Nm =:= "otherwise")) andalso
                    al_null(xa_sb_has_p(Nm, Lex)) andalso
                    al_null(xa_sb_has_p(Nm, Funs)) andalso
                    al_null(xa_sb_has_p(string:lowercase(Nm), Globs)))
            end;
        false -> nil
    end.

%% Pushes expressions paired with `(lex tenv sfenv)` onto the trap-free/totality analysis stack.
xa_o2_tf_push_xs(Xs, Lex, Tenv, Sfenv, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_tf_push_xs(al_cdr(Xs), Lex, Tenv, Sfenv, al_cons([al_car(Xs), Lex, Tenv, Sfenv], Stk))
    end.

%% Validates and pushes all `cond` test and body expressions onto the trap-free analysis stack.
xa_o2_tf_push_cond(Cls, Lex, Tenv, Sfenv, Funs, Globs, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(xa_proper_list_p(Cl))) of
                true -> nil;
                false ->
                    S1 = case al_truthy(xa_o2_tf_cond_kw_p(al_car(Cl), Lex, Funs, Globs)) of
                        true -> xa_o2_tf_push_xs(al_cdr(Cl), Lex, Tenv, Sfenv, Stk);
                        false -> xa_o2_tf_push_xs(Cl, Lex, Tenv, Sfenv, Stk)
                    end,
                    xa_o2_tf_push_cond(al_cdr(Cls), Lex, Tenv, Sfenv, Funs, Globs, S1)
            end
    end.

%% Validates and pushes all `case` clause bodies onto the trap-free analysis stack.
xa_o2_tf_push_case(Cls, Lex, Tenv, Sfenv, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(xa_proper_list_p(Cl))) of
                true -> nil;
                false ->
                    xa_o2_tf_push_case(
                        al_cdr(Cls),
                        Lex,
                        Tenv,
                        Sfenv,
                        xa_o2_tf_push_xs(al_cdr(Cl), Lex, Tenv, Sfenv, Stk)
                    )
            end
    end.

%% Extends `(lex tenv sfenv)` across `let` bindings and queues initializers for trap-free verification.
xa_o2_tf_bind_let(Bnds, Allb, Olex, Otenv, Osf, Nlex, Ntenv, Nsf, Tstate, Mset, Totalset, Globs, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [true, Nlex, Ntenv, Nsf, Stk];
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(xa_proper_list_p(B0)) orelse
                al_null(al_pairp(al_cdr(B0))) orelse
                (not al_null(al_cdr(al_cdr(B0)))) orelse
                al_null(is_atom(xa_mac_bnd_var(B0)))) of
                true -> nil;
                false ->
                    Vn = al_str(xa_mac_bnd_var(B0)),
                    Rhs = al_nth(1, B0),
                    Ismut = (not al_null(xa_sb_has_p(Vn, Mset))),
                    Isdup = (xa_o2_bce_count_bnd(Allb, Vn, 0) > 1),
                    Vt = case al_truthy(Ismut) of
                        true -> 0;
                        false -> xa_typ_infer_val(Rhs, Otenv, Tstate)
                    end,
                    Vsf = case (al_truthy(Ismut) orelse al_truthy(Isdup)) of
                        true -> nil;
                        false -> xa_o2_strict_fixnum_p(Rhs, Osf, Olex, Otenv, Tstate, Totalset, Globs)
                    end,
                    xa_o2_tf_bind_let(
                        al_cdr(Bnds),
                        Allb,
                        Olex,
                        Otenv,
                        Osf,
                        xa_avl_put(Vn, true, Nlex),
                        xa_avl_put(Vn, Vt, Ntenv),
                        xa_avl_put(
                            Vn,
                            case al_truthy(Vsf) of
                                true -> true;
                                false -> nil
                            end,
                            Nsf
                        ),
                        Tstate,
                        Mset,
                        Totalset,
                        Globs,
                        al_cons([Rhs, Olex, Otenv, Osf], Stk)
                    )
            end
    end.

%% Sequentially extends `(lex tenv sfenv)` across `let*` bindings and queues initializers and body for
%% trap-free verification.
xa_o2_tf_push_letstar(Bnds, Body, Lex, Tenv, Sfenv, Tstate, Mset, Totalset, Globs, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_o2_tf_push_xs(Body, Lex, Tenv, Sfenv, Stk));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(xa_proper_list_p(B0)) orelse
                al_null(al_pairp(al_cdr(B0))) orelse
                (not al_null(al_cdr(al_cdr(B0)))) orelse
                al_null(is_atom(xa_mac_bnd_var(B0)))) of
                true -> nil;
                false ->
                    Vn = al_str(xa_mac_bnd_var(B0)),
                    Rhs = al_nth(1, B0),
                    Ismut = (not al_null(xa_sb_has_p(Vn, Mset))),
                    Vt = case al_truthy(Ismut) of
                        true -> 0;
                        false -> xa_typ_infer_val(Rhs, Tenv, Tstate)
                    end,
                    Vsf = case al_truthy(Ismut) of
                        true -> nil;
                        false -> xa_o2_strict_fixnum_p(Rhs, Sfenv, Lex, Tenv, Tstate, Totalset, Globs)
                    end,
                    xa_o2_tf_push_letstar(
                        al_cdr(Bnds),
                        Body,
                        xa_avl_put(Vn, true, Lex),
                        xa_avl_put(Vn, Vt, Tenv),
                        xa_avl_put(
                            Vn,
                            case al_truthy(Vsf) of
                                true -> true;
                                false -> nil
                            end,
                            Sfenv
                        ),
                        Tstate,
                        Mset,
                        Totalset,
                        Globs,
                        al_cons([Rhs, Lex, Tenv, Sfenv], Stk)
                    )
            end
    end.

%% Explicit-stack totality/trap-free verifier proving an expression cannot raise runtime errors or perform side effects.
xa_o2_tf_loop(Stk, Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Lex = al_nth(1, Top),
            Tenv = al_nth(2, Top),
            Sfenv = al_nth(3, Top),
            case ((Expr =:= nil orelse Expr =:= []) orelse
                is_number(Expr) orelse
                is_list(Expr) orelse
                (Expr =:= true)) of
                true -> xa_o2_tf_loop(Rem, Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset);
                false -> case is_atom(Expr) of
                    true -> Nm = al_str(Expr),
                    case ((Nm =:= "t") orelse (Nm =:= "nil") orelse (not al_null(xa_sb_has_p(Nm, Lex)))) of
                        true -> xa_o2_tf_loop(Rem, Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset);
                        false -> nil
                    end;
                    false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse
                        al_null(xa_proper_list_p(Expr)) orelse
                        al_null(is_atom(al_car(Expr)))) of
                        true -> nil;
                        false -> Hn = al_str(al_car(Expr)),
                        Args = al_cdr(Expr),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> case ((Hn =:= "quote") andalso
                                (al_null((is_list(Args) andalso Args =/= [])) orelse (not al_null(al_cdr(Args))))) of
                                true -> nil;
                                false -> xa_o2_tf_loop(Rem, Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset)
                            end;
                            false -> case ((Hn =:= "progn") orelse (Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "values")) of
                                true -> xa_o2_tf_loop(
                                    xa_o2_tf_push_xs(Args, Lex, Tenv, Sfenv, Rem),
                                    Totalset,
                                    Tstate,
                                    Funs,
                                    Ftypes,
                                    Stypes,
                                    Globs,
                                    Mset
                                );
                                false -> case (Hn =:= "if") of
                                    true -> Argc = xa_list_len(Args),
                                    case ((Argc < 2) orelse (Argc > 3)) of
                                        true -> nil;
                                        false ->
                                            xa_o2_tf_loop(
                                                xa_o2_tf_push_xs(Args, Lex, Tenv, Sfenv, Rem),
                                                Totalset,
                                                Tstate,
                                                Funs,
                                                Ftypes,
                                                Stypes,
                                                Globs,
                                                Mset
                                            )
                                    end;
                                    false -> case (Hn =:= "cond") of
                                        true -> Cr = xa_o2_tf_push_cond(Args, Lex, Tenv, Sfenv, Funs, Globs, Rem),
                                        case (Cr =:= nil orelse Cr =:= []) of
                                            true -> nil;
                                            false -> xa_o2_tf_loop(al_cdr(Cr), Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset)
                                        end;
                                        false -> case (Hn =:= "case") of
                                            true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                true -> nil;
                                                false ->
                                                    Cr_1 = xa_o2_tf_push_case(al_cdr(Args), Lex, Tenv, Sfenv, al_cons([al_car(Args), Lex, Tenv, Sfenv], Rem)),
                                                    case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                        true -> nil;
                                                        false -> xa_o2_tf_loop(al_cdr(Cr_1), Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset)
                                                    end
                                            end;
                                            false -> case (Hn =:= "let") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_proper_list_p(al_car(Args)))) of
                                                    true -> nil;
                                                    false ->
                                                        Lr = xa_o2_tf_bind_let(
                                                            al_car(Args),
                                                            al_car(Args),
                                                            Lex,
                                                            Tenv,
                                                            Sfenv,
                                                            Lex,
                                                            Tenv,
                                                            Sfenv,
                                                            Tstate,
                                                            Mset,
                                                            Totalset,
                                                            Globs,
                                                            Rem
                                                        ),
                                                        case (Lr =:= nil orelse Lr =:= []) of
                                                            true -> nil;
                                                            false ->
                                                                xa_o2_tf_loop(
                                                                    xa_o2_tf_push_xs(al_cdr(Args), al_nth(1, Lr), al_nth(2, Lr), al_nth(3, Lr), al_nth(4, Lr)),
                                                                    Totalset,
                                                                    Tstate,
                                                                    Funs,
                                                                    Ftypes,
                                                                    Stypes,
                                                                    Globs,
                                                                    Mset
                                                                )
                                                        end
                                                end;
                                                false -> case (Hn =:= "let*") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_proper_list_p(al_car(Args)))) of
                                                        true -> nil;
                                                        false ->
                                                            Lr_1 = xa_o2_tf_push_letstar(
                                                                al_car(Args),
                                                                al_cdr(Args),
                                                                Lex,
                                                                Tenv,
                                                                Sfenv,
                                                                Tstate,
                                                                Mset,
                                                                Totalset,
                                                                Globs,
                                                                Rem
                                                            ),
                                                            case (Lr_1 =:= nil orelse Lr_1 =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_tf_loop(al_cdr(Lr_1), Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset)
                                                            end
                                                    end;
                                                    false -> case (Hn =:= "mv-let") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                            al_null(al_pairp(al_cdr(Args))) orelse
                                                            al_null(xa_proper_list_p(al_car(Args))) orelse
                                                            al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                            true -> nil;
                                                            false ->
                                                                Vars = al_car(Args),
                                                                Nlex = xa_sym_set_add_list(Vars, Lex),
                                                                Ntenv = xa_typ_env_shadow(Vars, Tenv),
                                                                Nsf = xa_o2_sfenv_shadow(Vars, Sfenv),
                                                                xa_o2_tf_loop(
                                                                    al_cons([al_nth(1, Args), Lex, Tenv, Sfenv], xa_o2_tf_push_xs(al_cdr(al_cdr(Args)), Nlex, Ntenv, Nsf, Rem)),
                                                                    Totalset,
                                                                    Tstate,
                                                                    Funs,
                                                                    Ftypes,
                                                                    Stypes,
                                                                    Globs,
                                                                    Mset
                                                                )
                                                        end;
                                                        false -> case ((Hn =:= "lambda") orelse
                                                            (Hn =:= "funcall") orelse
                                                            (Hn =:= "apply") orelse
                                                            (Hn =:= "catch-return") orelse
                                                            (Hn =:= "return-val") orelse
                                                            (Hn =:= "with-arena") orelse
                                                            (Hn =:= "__xa_while") orelse
                                                            (Hn =:= "__xa_setq") orelse
                                                            (Hn =:= "__xa_uniq") orelse
                                                            al_truthy(xa_internal_op_name_p(Hn))) of
                                                            true -> nil;
                                                            false -> case (not al_null(xa_sb_has_p(Hn, Lex))) of
                                                                true -> nil;
                                                                false -> Frec = xa_sb_get_val(Hn, Funs),
                                                                Argc_1 = xa_list_len(Args),
                                                                case (not (Frec =:= nil orelse Frec =:= [])) of
                                                                    true -> case ((Totalset =:= nil orelse Totalset =:= []) orelse
                                                                        (Hn =:= al_car(Tstate)) orelse
                                                                        al_null(xa_sb_has_p(Hn, Totalset)) orelse
                                                                        (not (Argc_1 =:= al_nth(1, Frec)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Fthit = xa_sb_get_val(Hn, Ftypes),
                                                                            Ptypes = case (Fthit =:= nil orelse Fthit =:= []) of
                                                                                true -> nil;
                                                                                false -> al_car(Fthit)
                                                                            end,
                                                                            case al_truthy(xa_o2_tf_args_match_p(Args, Ptypes, Sfenv, Lex, Tenv, Tstate, Totalset, Globs)) of
                                                                                true ->
                                                                                    xa_o2_tf_loop(
                                                                                        xa_o2_tf_push_xs(Args, Lex, Tenv, Sfenv, Rem),
                                                                                        Totalset,
                                                                                        Tstate,
                                                                                        Funs,
                                                                                        Ftypes,
                                                                                        Stypes,
                                                                                        Globs,
                                                                                        Mset
                                                                                    );
                                                                                false -> nil
                                                                            end
                                                                    end;
                                                                    false -> case (al_null(xa_o2_shadowed_p(Hn, Lex)) andalso
                                                                        al_truthy(xa_o2_tf_safe_bi_p(Hn, Args, Argc_1, Sfenv, Lex, Tenv, Tstate, Totalset, Globs))) of
                                                                        true -> xa_o2_tf_loop(
                                                                            xa_o2_tf_push_xs(Args, Lex, Tenv, Sfenv, Rem),
                                                                            Totalset,
                                                                            Tstate,
                                                                            Funs,
                                                                            Ftypes,
                                                                            Stypes,
                                                                            Globs,
                                                                            Mset
                                                                        );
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

%% Entry point testing whether an expression is provably pure and trap-free (enabling DCE and CSE/LICM hoisting).
xa_o2_tf_pure_in_p(Expr, Lex, Tenv, Sfenv, Mset, Ctxinfo) ->
    case (Ctxinfo =:= nil orelse Ctxinfo =:= []) of
        true -> xa_o2_trapfree_pure_p(Expr, Lex);
        false ->
            Curfn = al_nth(0, Ctxinfo),
            Funs = al_nth(1, Ctxinfo),
            Typtbl = al_nth(3, Ctxinfo),
            Totalset = xa_nth_safe(4, Ctxinfo),
            Globs = xa_nth_safe(7, Ctxinfo),
            Ftypes = case (Typtbl =:= nil orelse Typtbl =:= []) of
                true -> nil;
                false -> al_car(Typtbl)
            end,
            Stypes = case (Typtbl =:= nil orelse Typtbl =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Typtbl))
            end,
            Tstate = [Curfn, Ftypes, Stypes, Mset, sound, Funs],
            xa_o2_tf_loop([[Expr, Lex, Tenv, Sfenv]], Totalset, Tstate, Funs, Ftypes, Stypes, Globs, Mset)
    end.

%% Dominating Pure-Call & Pure-Read Common Subexpression Elimination (-O2 CSE)
%% Checks whether a type is a non-generic unboxed raw-f64 or raw-i64 struct (which cannot be read via
%% generic `vec-ref` CSE).
xa_o2_cse_raw_struct_p(Tp, Typtbl) ->
    case (al_null(is_list(Tp)) orelse (Typtbl =:= nil orelse Typtbl =:= [])) of
        true -> nil;
        false ->
            Stypes = al_car(al_cdr(Typtbl)),
            case ((Stypes =:= nil orelse Stypes =:= []) orelse al_truthy(xa_typ_stypes_generic_p(Tp, Stypes))) of
                true -> nil;
                false ->
                    Rec = xa_typ_stypes_rec(Tp, Stypes),
                    case ((Rec =:= nil orelse Rec =:= []) orelse (al_car(Rec) < 0)) of
                        true -> nil;
                        false ->
                            case xa_typ_all_f64_fields_p(al_cdr(Rec)) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_typ_all_i64_fields_p(al_cdr(Rec))
                            end
                    end
            end
    end.

%% Checks whether a type is a boxed struct or ADT whose `vec-ref`/`at` reads are pure and safe for `-O2` CSE.
xa_o2_cse_boxed_struct_or_adt_p(Tp, Typtbl) ->
    case (al_null(is_list(Tp)) orelse (Typtbl =:= nil orelse Typtbl =:= [])) of
        true -> nil;
        false ->
            Stypes = al_car(al_cdr(Typtbl)),
            case (Stypes =:= nil orelse Stypes =:= []) of
                true -> nil;
                false ->
                    Rec = xa_typ_stypes_rec(Tp, Stypes),
                    case (not (Rec =:= nil orelse Rec =:= [])) of
                        true ->
                            case (al_car(Rec) < 0) of
                                true -> true;
                                false -> al_null(xa_o2_cse_raw_struct_p(Tp, Typtbl))
                            end;
                        false ->
                            Low = string:lowercase(Tp),
                            Dkey = case ((al_len(Low) >= 5) andalso (al_sub(Low, 0, 5) =:= "data:")) of
                                true -> Low;
                                false -> case ((al_len(Low) >= 7) andalso (al_sub(Low, 0, 7) =:= "struct:")) of
                                    true -> ("data:" ++ al_sub(Low, 7, al_len(Low)));
                                    false -> ("data:" ++ Low)
                                end
                            end,
                            xa_sb_has_p(Dkey, Stypes)
                    end
            end
    end.

%% Queries slot 8 of `ctxinfo` for whether the module defines any raw unboxed structs (conservative `t` if absent).
xa_o2_ctx_hasraw_p(Ctxinfo) ->
    case (xa_list_len(Ctxinfo) < 9) of
        true -> true;
        false -> (not al_null(xa_nth_safe(8, Ctxinfo)))
    end.

%% Unary pure builtins (`*-len`, `car`/`cdr`, predicates, `fx-`) eligible for dominating `-O2` CSE.
xa_o2_cse_bi1_p(Hn) ->
    xa_str_in(
        Hn,
        "len",
        "string-length",
        "vec-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len",
        "slice-len",
        "map-len",
        "car",
        "cdr",
        "cadr",
        "cddr",
        "caar",
        "cdar",
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "vecp",
        "__xa_plain_vec_p",
        "mapp",
        "f64p",
        "slicep",
        "pidp",
        "fx-",
        "i64-vecp",
        "f64-vecp",
        "f32-vecp",
        "i32-vecp",
        "u8-vecp",
        "functionp",
        "futurep"
    ).

%% Binary pure builtins and container reads (`at`/`vec-ref` on boxed types, `map-get`, `fx*`, comparisons)
%% eligible for `-O2` CSE.
xa_o2_cse_bi2_p(Hn, Args, Rtenv, Mset, Ctxinfo) ->
    case (Hn =:= "at") of
        true -> T0 = xa_o2_rw_infer_typ(al_car(Args), Rtenv, Mset, Ctxinfo),
        Hasraw = xa_o2_ctx_hasraw_p(Ctxinfo),
        case xa_str_in(T0, "str", "slice", "i32-vec", "u8-vec", "map") of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case ((T0 =:= "vec") andalso (Hasraw =:= nil orelse Hasraw =:= [])) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_o2_cse_boxed_struct_or_adt_p(T0, al_nth(3, Ctxinfo))
                end
        end;
        false -> case (Hn =:= "vec-ref") of
            true -> T0_1 = xa_o2_rw_infer_typ(al_car(Args), Rtenv, Mset, Ctxinfo),
            Hasraw_1 = xa_o2_ctx_hasraw_p(Ctxinfo),
            case ((T0_1 =:= "vec") andalso (Hasraw_1 =:= nil orelse Hasraw_1 =:= [])) of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    xa_o2_cse_boxed_struct_or_adt_p(T0_1, al_nth(3, Ctxinfo))
            end;
            false -> xa_str_in(
                Hn,
                "char-code-at",
                "byte",
                "i32-vec-ref",
                "u8-vec-ref",
                "map-get",
                "get",
                "map-has",
                "has",
                "fx+",
                "fx-",
                "fx*",
                "fx/",
                "fxmod",
                "fx<",
                "fx>",
                "fx<=",
                "fx>=",
                "fx=",
                "fxand",
                "fxor",
                "fxxor",
                "fxshl",
                "fxshr",
                "eq",
                "equal",
                "<",
                ">",
                "<=",
                ">=",
                "=",
                "bytes-skip-ws",
                "bytes-scan-atom",
                "bytes-u32-at"
            )
        end
    end.

%% Limits `-O2` CSE to scalar, pure non-allocating calls so a temporary cannot drop secondary values.
xa_o2_cse_op_ok_p(Opname, Args, Argc, Oshad, Rtenv, Mset, Ctxinfo) ->
    case ((Ctxinfo =:= nil orelse Ctxinfo =:= []) orelse
        al_truthy(xa_o2_special_head_p(Opname)) orelse
        al_truthy(xa_o2_noncall_head_p(Opname)) orelse
        (not al_null(xa_sb_has_p(Opname, Oshad)))) of
        true -> nil;
        false ->
            Funs = al_nth(1, Ctxinfo),
            Frec = xa_sb_get_val(Opname, Funs),
            case (not (Frec =:= nil orelse Frec =:= [])) of
                true -> case (not (Argc =:= al_nth(1, Frec))) of
                    true -> nil;
                    false -> case al_null(xa_o2_funs_pure_raw_p(
                        Opname,
                        Funs,
                        xa_nth_safe(6, Ctxinfo),
                        xa_nth_safe(7, Ctxinfo),
                        al_nth(2, Ctxinfo)
                    )) of
                        true -> nil;
                        false -> Noalloc0 = xa_nth_safe(5, Ctxinfo),
                        case al_truthy(xa_sb_has_p(Opname, Noalloc0)) of
                            true ->
                                xa_o2_function_single_ret_p(Opname, Funs, al_nth(7, Ctxinfo), xa_nth_safe(9, Ctxinfo));
                            false -> nil
                        end
                    end
                end;
                false -> case al_truthy(xa_o2_shadowed_p(Opname, Oshad)) of
                    true -> nil;
                    false -> Binfo = xa_builtin_info(Opname),
                    case (Binfo =:= nil orelse Binfo =:= []) of
                        true -> nil;
                        false ->
                            Rng = xa_builtin_arity_range(Opname, al_car(Binfo)),
                            case ((Argc < al_car(Rng)) orelse ((al_cdr(Rng) >= 0) andalso (Argc > al_cdr(Rng)))) of
                                true -> nil;
                                false -> case (Argc =:= 1) of
                                    true -> xa_o2_cse_bi1_p(Opname);
                                    false -> case (Argc =:= 2) of
                                        true -> xa_o2_cse_bi2_p(Opname, Args, Rtenv, Mset, Ctxinfo);
                                        false -> ((Argc =:= 3) andalso (Opname =:= "bytes-find-byte"))
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Validates that all arguments to a CSE candidate are unmutated lexical vars or simple literals and
%% collects watched names.
xa_o2_cse_args_info(Args, Vname, Rtenv, Oshad, Mset, Globs, Watched) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(true, Watched);
        false ->
            A = al_car(Args),
            case ((A =:= nil orelse A =:= []) orelse is_list(A) orelse al_truthy(xa_o2_fixnum_lit_p(A))) of
                true -> Nw = case (A =:= nil orelse A =:= []) of
                    true ->
                        case al_null(xa_sb_has_p("nil", Oshad)) of
                            true -> al_cons("nil", Watched);
                            false -> nil
                        end;
                    false -> Watched
                end,
                case ((A =:= nil orelse A =:= []) andalso (not al_null(xa_sb_has_p("nil", Oshad)))) of
                    true -> nil;
                    false -> xa_o2_cse_args_info(al_cdr(Args), Vname, Rtenv, Oshad, Mset, Globs, Nw)
                end;
                false -> case is_atom(A) of
                    true -> Nm = al_str(A),
                    case (Nm =:= "t") of
                        true -> case (not al_null(xa_sb_has_p("t", Oshad))) of
                            true -> nil;
                            false -> xa_o2_cse_args_info(al_cdr(Args), Vname, Rtenv, Oshad, Mset, Globs, al_cons("t", Watched))
                        end;
                        false -> case (Nm =:= "nil") of
                            true -> case (not al_null(xa_sb_has_p("nil", Oshad))) of
                                true -> nil;
                                false -> xa_o2_cse_args_info(al_cdr(Args), Vname, Rtenv, Oshad, Mset, Globs, al_cons("nil", Watched))
                            end;
                            false -> case ((Nm =:= Vname) orelse
                                al_truthy(xa_o2_special_head_p(Nm)) orelse
                                al_truthy(xa_o2_noncall_head_p(Nm)) orelse
                                (not al_null(xa_sb_has_p(Nm, Mset)))) of
                                true -> nil;
                                false -> case (al_null(xa_sb_has_p(Nm, Rtenv)) orelse (not al_null(xa_sb_get(string:lowercase(Nm), Globs)))) of
                                    true -> nil;
                                    false -> xa_o2_cse_args_info(al_cdr(Args), Vname, Rtenv, Oshad, Mset, Globs, al_cons(Nm, Watched))
                                end
                            end
                        end
                    end;
                    false -> case ((is_list(A) andalso A =/= []) andalso
                        is_atom(al_car(A)) andalso
                        (al_str(al_car(A)) =:= "quote") andalso
                        al_pairp(al_cdr(A)) andalso
                        al_null(al_cdr(al_cdr(A)))) of
                        true -> Qv = al_nth(1, A),
                        case ((Qv =:= nil orelse Qv =:= []) orelse
                            is_atom(Qv) orelse
                            is_list(Qv) orelse
                            al_truthy(xa_o2_fixnum_lit_p(Qv))) of
                            true -> xa_o2_cse_args_info(al_cdr(Args), Vname, Rtenv, Oshad, Mset, Globs, Watched);
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Checks whether any sibling parallel `let` binding shadows one of a CSE candidate's watched names.
xa_o2_cse_other_binds_p(Watched, Allb, Idx, Cur) ->
    case (Watched =:= nil orelse Watched =:= []) of
        true -> nil;
        false -> case al_truthy(xa_o2_let_other_binds_p(Allb, Idx, Cur, al_car(Watched))) of
            true -> true;
            false -> xa_o2_cse_other_binds_p(al_cdr(Watched), Allb, Idx, Cur)
        end
    end.

%% Tests whether any variable or operator name in a CSE candidate's watched list is shadowed in `shad`.
xa_o2_cse_any_shad_p(Watched, Shad) ->
    case (Watched =:= nil orelse Watched =:= []) of
        true -> nil;
        false -> case (not al_null(xa_sb_has_p(al_car(Watched), Shad))) of
            true -> true;
            false -> xa_o2_cse_any_shad_p(al_cdr(Watched), Shad)
        end
    end.

%% Queues `let*` RHSs and body for CSE occurrence search, stopping once a sequential binding shadows a watched name.
xa_o2_cse_push_letstar(Bnds, Body, Shad, Stk, Watched) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_push_exprs_with(Shad, Stk, Body);
        false ->
            B0 = al_car(Bnds),
            S1 = al_cons(al_cons(al_nth(1, B0), Shad), Stk),
            Nshad = xa_avl_put(al_str(xa_mac_bnd_var(B0)), true, Shad),
            case al_truthy(xa_o2_cse_any_shad_p(Watched, Nshad)) of
                true -> S1;
                false -> xa_o2_cse_push_letstar(al_cdr(Bnds), Body, Nshad, S1, Watched)
            end
    end.

%% Explicit-stack scan checking whether a dominating CSE RHS expression recurs unshadowed in its scope.
xa_o2_cse_occurs_loop(Stk, Rhs, Watched) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Shad = al_cdr(Top),
            case (al_null((is_list(Expr) andalso Expr =/= [])) orelse
                al_truthy(xa_o2_cse_any_shad_p(Watched, Shad))) of
                true -> xa_o2_cse_occurs_loop(Rem, Rhs, Watched);
                false -> case al_truthy(xa_ast_equal_p(Expr, Rhs)) of
                    true -> true;
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_cse_occurs_loop(xa_push_exprs_with(Shad, Rem, Expr), Rhs, Watched);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_cse_occurs_loop(Rem, Rhs, Watched);
                                false -> case (Hn =:= "let") of
                                    true -> Bnds = al_car(Args),
                                    Nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(Bnds, nil), Shad),
                                    S1 = xa_push_let_rhss(Bnds, Shad, Rem),
                                    S2 = case al_truthy(xa_o2_cse_any_shad_p(Watched, Nshad)) of
                                        true -> S1;
                                        false -> xa_push_exprs_with(Nshad, S1, al_cdr(Args))
                                    end,
                                    xa_o2_cse_occurs_loop(S2, Rhs, Watched);
                                    false -> case (Hn =:= "let*") of
                                        true -> xa_o2_cse_occurs_loop(
                                            xa_o2_cse_push_letstar(al_car(Args), al_cdr(Args), Shad, Rem, Watched),
                                            Rhs,
                                            Watched
                                        );
                                        false -> case (Hn =:= "mv-let") of
                                            true -> Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                            S1_1 = al_cons(al_cons(al_nth(1, Args), Shad), Rem),
                                            S2_1 = case al_truthy(xa_o2_cse_any_shad_p(Watched, Nshad_1)) of
                                                true -> S1_1;
                                                false -> xa_push_exprs_with(Nshad_1, S1_1, al_cdr(al_cdr(Args)))
                                            end,
                                            xa_o2_cse_occurs_loop(S2_1, Rhs, Watched);
                                            false -> case (Hn =:= "lambda") of
                                                true -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                S1_2 = case al_truthy(xa_o2_cse_any_shad_p(Watched, Nshad_2)) of
                                                    true -> Rem;
                                                    false -> xa_push_exprs_with(Nshad_2, Rem, al_cdr(Args))
                                                end,
                                                xa_o2_cse_occurs_loop(S1_2, Rhs, Watched);
                                                false -> case (Hn =:= "cond") of
                                                    true -> xa_o2_cse_occurs_loop(xa_push_cond_clauses(Args, Shad, Rem), Rhs, Watched);
                                                    false -> case (Hn =:= "case") of
                                                        true -> xa_o2_cse_occurs_loop(
                                                            al_cons(al_cons(al_car(Args), Shad), xa_push_case_clauses(al_cdr(Args), Shad, Rem)),
                                                            Rhs,
                                                            Watched
                                                        );
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_o2_cse_occurs_loop(
                                                                case al_pairp(al_cdr(Args)) of
                                                                    true -> al_cons(al_cons(al_nth(1, Args), Shad), Rem);
                                                                    false -> Rem
                                                                end,
                                                                Rhs,
                                                                Watched
                                                            );
                                                            false -> xa_o2_cse_occurs_loop(xa_push_exprs_with(Shad, Rem, Args), Rhs, Watched)
                                                        end
                                                    end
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

%% Explicit-stack CSE list rewriter replacing repeated pure expressions with their dominating binding variable.
xa_o2_cse_rw_list(Xs, Shad, Kstk, Rhs, Repl, Watched) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_o2_cse_rw_cont(nil, Kstk, Rhs, Repl, Watched);
        false -> xa_o2_cse_rw_eval(al_car(Xs), Shad, al_cons([0, nil, al_cdr(Xs), Shad], Kstk), Rhs, Repl, Watched)
    end.

%% Explicit-stack CSE rewriter processing `case` clause bodies while skipping datum keys.
xa_o2_cse_rw_clauses(Cls, Shad, Kstk, Rhs, Repl, Watched) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_o2_cse_rw_cont(nil, Kstk, Rhs, Repl, Watched);
        false ->
            Cl0 = al_car(Cls),
            xa_o2_cse_rw_list(
                al_cdr(Cl0),
                Shad,
                al_cons([4, nil, al_cdr(Cls), al_car(Cl0), Shad], Kstk),
                Rhs,
                Repl,
                Watched
            )
    end.

%% Explicit-stack CSE rewriter for `let*` stopping substitution once any watched name is shadowed.
xa_o2_cse_rw_letstar(Bnds, Body, Shad, Kstk, Rhs, Repl, Watched) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_truthy(xa_o2_cse_any_shad_p(Watched, Shad)) of
                true -> xa_o2_cse_rw_cont(['let*' | al_cons(nil, Body)], Kstk, Rhs, Repl, Watched);
                false -> xa_o2_cse_rw_list(Body, Shad, al_cons([1, ['let*', nil]], Kstk), Rhs, Repl, Watched)
            end;
        false ->
            B0 = al_car(Bnds),
            xa_o2_cse_rw_eval(
                al_nth(1, B0),
                Shad,
                al_cons([2, 'let*', nil, al_cdr(Bnds), Body, al_car(B0), Shad, true], Kstk),
                Rhs,
                Repl,
                Watched
            )
    end.

%% Explicit-stack `-O2` CSE rewriter substituting matching unshadowed subexpressions with the dominating
%% variable `repl`.
xa_o2_cse_rw_eval(Expr, Shad, Kstk, Rhs, Repl, Watched) ->
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse
        al_truthy(xa_o2_cse_any_shad_p(Watched, Shad))) of
        true -> xa_o2_cse_rw_cont(Expr, Kstk, Rhs, Repl, Watched);
        false -> case al_truthy(xa_ast_equal_p(Expr, Rhs)) of
            true -> xa_o2_cse_rw_cont(Repl, Kstk, Rhs, Repl, Watched);
            false -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_o2_cse_rw_list(Expr, Shad, Kstk, Rhs, Repl, Watched);
                false ->
                    Hn = al_str(Hd),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_o2_cse_rw_cont(Expr, Kstk, Rhs, Repl, Watched);
                        false -> xa_o2_cse_rw_form(Hd, Hn, Args, Shad, Kstk, Rhs, Repl, Watched)
                    end
            end
        end
    end.

%% Special-form dispatcher for `-O2` CSE rewriting maintaining shadow sets across `let*`, `mv-let`,
%% `lambda`, and `case`.
xa_o2_cse_rw_form(Hd, Hn, Args, Shad, Kstk, Rhs, Repl, Watched) ->
    case (Hn =:= "let") of
        true -> Bnds = al_car(Args),
        case (Bnds =:= nil orelse Bnds =:= []) of
            true -> xa_o2_cse_rw_list(al_cdr(Args), Shad, al_cons([1, [Hd, nil]], Kstk), Rhs, Repl, Watched);
            false ->
                B0 = al_car(Bnds),
                xa_o2_cse_rw_eval(
                    al_nth(1, B0),
                    Shad,
                    al_cons([2, Hd, nil, al_cdr(Bnds), al_cdr(Args), al_car(B0), Shad, nil], Kstk),
                    Rhs,
                    Repl,
                    Watched
                )
        end;
        false -> case (Hn =:= "let*") of
            true -> xa_o2_cse_rw_letstar(al_car(Args), al_cdr(Args), Shad, Kstk, Rhs, Repl, Watched);
            false -> case (Hn =:= "cond") of
                true -> case (Args =:= nil orelse Args =:= []) of
                    true -> xa_o2_cse_rw_cont([Hd], Kstk, Rhs, Repl, Watched);
                    false ->
                        xa_o2_cse_rw_list(
                            al_car(Args),
                            Shad,
                            [[3, nil, al_cdr(Args), Shad] | al_cons([1, [Hd]], Kstk)],
                            Rhs,
                            Repl,
                            Watched
                        )
                end;
                false -> case (Hn =:= "case") of
                    true -> xa_o2_cse_rw_eval(
                        al_car(Args),
                        Shad,
                        al_cons([5, Hd, al_cdr(Args), Shad], Kstk),
                        Rhs,
                        Repl,
                        Watched
                    );
                    false -> case (Hn =:= "mv-let") of
                        true -> Vars = al_car(Args),
                        Nshad = xa_sym_set_add_list(Vars, Shad),
                        xa_o2_cse_rw_eval(
                            al_nth(1, Args),
                            Shad,
                            al_cons([8, Vars, al_cdr(al_cdr(Args)), Nshad], Kstk),
                            Rhs,
                            Repl,
                            Watched
                        );
                        false -> case (Hn =:= "lambda") of
                            true -> Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                            case al_truthy(xa_o2_cse_any_shad_p(Watched, Nshad_1)) of
                                true -> xa_o2_cse_rw_cont(al_cons(Hd, Args), Kstk, Rhs, Repl, Watched);
                                false -> xa_o2_cse_rw_list(al_cdr(Args), Nshad_1, al_cons([1, [Hd, al_car(Args)]], Kstk), Rhs, Repl, Watched)
                            end;
                            false -> case (Hn =:= "__xa_setq") of
                                true -> xa_o2_cse_rw_list(al_cdr(Args), Shad, al_cons([1, [Hd, al_car(Args)]], Kstk), Rhs, Repl, Watched);
                                false -> xa_o2_cse_rw_list(Args, Shad, al_cons([1, [Hd]], Kstk), Rhs, Repl, Watched)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Continuation machine for `xa-o2-cse-rw-eval` rebuilding rewritten ASTs after CSE substitution.
xa_o2_cse_rw_cont(Val, Kstk, Rhs, Repl, Watched) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> Ndone = al_cons(Val, al_nth(1, Fr)),
                Todo = al_nth(2, Fr),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_o2_cse_rw_cont(lists:reverse(Ndone), Rem, Rhs, Repl, Watched);
                    false ->
                        xa_o2_cse_rw_eval(
                            al_car(Todo),
                            al_nth(3, Fr),
                            al_cons([0, Ndone, al_cdr(Todo), al_nth(3, Fr)], Rem),
                            Rhs,
                            Repl,
                            Watched
                        )
                end;
                false -> case (Kind =:= 1) of
                    true -> xa_o2_cse_rw_cont(xa_append_fast(al_nth(1, Fr), Val), Rem, Rhs, Repl, Watched);
                    false -> case (Kind =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Vsym = al_nth(5, Fr),
                        Ndone_1 = al_cons([Vsym, Val], al_nth(2, Fr)),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Cshad = al_nth(6, Fr),
                        Isstar = al_nth(7, Fr),
                        Nshad = case al_truthy(Isstar) of
                            true -> xa_avl_put(al_str(xa_mac_bnd_var([Vsym, nil])), true, Cshad);
                            false -> Cshad
                        end,
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true ->
                                Rbnds = lists:reverse(Ndone_1),
                                Fshad = case al_truthy(Isstar) of
                                    true -> Nshad;
                                    false -> xa_sym_set_add_list(xa_o2_let_bnd_names(Rbnds, nil), Cshad)
                                end,
                                case al_truthy(xa_o2_cse_any_shad_p(Watched, Fshad)) of
                                    true -> xa_o2_cse_rw_cont([Hd | al_cons(Rbnds, Body)], Rem, Rhs, Repl, Watched);
                                    false -> xa_o2_cse_rw_list(Body, Fshad, al_cons([1, [Hd, Rbnds]], Rem), Rhs, Repl, Watched)
                                end;
                            false ->
                                Bn = al_car(Btodo),
                                xa_o2_cse_rw_eval(
                                    al_nth(1, Bn),
                                    Nshad,
                                    al_cons([2, Hd, Ndone_1, al_cdr(Btodo), Body, al_car(Bn), Nshad, Isstar], Rem),
                                    Rhs,
                                    Repl,
                                    Watched
                                )
                        end;
                        false -> case (Kind =:= 3) of
                            true -> Ndone_2 = al_cons(Val, al_nth(1, Fr)),
                            Todo_1 = al_nth(2, Fr),
                            case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                true -> xa_o2_cse_rw_cont(lists:reverse(Ndone_2), Rem, Rhs, Repl, Watched);
                                false ->
                                    xa_o2_cse_rw_list(
                                        al_car(Todo_1),
                                        al_nth(3, Fr),
                                        al_cons([3, Ndone_2, al_cdr(Todo_1), al_nth(3, Fr)], Rem),
                                        Rhs,
                                        Repl,
                                        Watched
                                    )
                            end;
                            false -> case (Kind =:= 4) of
                                true -> Ncl = al_cons(al_nth(3, Fr), Val),
                                Ndone_3 = al_cons(Ncl, al_nth(1, Fr)),
                                Todo_2 = al_nth(2, Fr),
                                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                    true -> xa_o2_cse_rw_cont(lists:reverse(Ndone_3), Rem, Rhs, Repl, Watched);
                                    false ->
                                        Nxt = al_car(Todo_2),
                                        xa_o2_cse_rw_list(
                                            al_cdr(Nxt),
                                            al_nth(4, Fr),
                                            al_cons([4, Ndone_3, al_cdr(Todo_2), al_car(Nxt), al_nth(4, Fr)], Rem),
                                            Rhs,
                                            Repl,
                                            Watched
                                        )
                                end;
                                false -> case (Kind =:= 5) of
                                    true -> xa_o2_cse_rw_clauses(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_cons([1, [al_nth(1, Fr), Val]], Rem),
                                        Rhs,
                                        Repl,
                                        Watched
                                    );
                                    false -> Vars = al_nth(1, Fr),
                                    Body_1 = al_nth(2, Fr),
                                    Nshad_1 = al_nth(3, Fr),
                                    case al_truthy(xa_o2_cse_any_shad_p(Watched, Nshad_1)) of
                                        true -> xa_o2_cse_rw_cont(['mv-let' | [Vars | al_cons(Val, Body_1)]], Rem, Rhs, Repl, Watched);
                                        false -> xa_o2_cse_rw_list(Body_1, Nshad_1, al_cons([1, ['mv-let', Vars, Val]], Rem), Rhs, Repl, Watched)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Attempts dominating CSE for one `let`/`let*` binding: checks eligibility, verifies recurrence, and
%% rewrites the scope.
xa_o2_try_cse_in(Vname, Rhs, Scope, Allb, Idx, Isstar, Oshad, Rtenv, Mset, Globs, Ctxinfo) ->
    case ((Vname =:= "nil") orelse
        (Vname =:= "t") orelse
        (not al_null(xa_sb_has_p(Vname, Mset))) orelse
        (not al_null(xa_sb_get(string:lowercase(Vname), Globs)))) of
        true -> nil;
        false -> case (al_null((is_list(Rhs) andalso Rhs =/= [])) orelse al_null(is_atom(al_car(Rhs)))) of
            true -> nil;
            false -> Opname = al_str(al_car(Rhs)),
            Args = al_cdr(Rhs),
            Argc = xa_list_len(Args),
            case ((Opname =:= Vname) orelse
                al_null(xa_o2_cse_op_ok_p(Opname, Args, Argc, Oshad, Rtenv, Mset, Ctxinfo))) of
                true -> nil;
                false ->
                    Ai = xa_o2_cse_args_info(Args, Vname, Rtenv, Oshad, Mset, Globs, [Vname, Opname]),
                    case (Ai =:= nil orelse Ai =:= []) of
                        true -> nil;
                        false ->
                            Watched = al_cdr(Ai),
                            case ((Isstar =:= nil orelse Isstar =:= []) andalso
                                al_truthy(xa_o2_cse_other_binds_p(Watched, Allb, Idx, 0))) of
                                true -> nil;
                                false -> case al_truthy(xa_o2_cse_occurs_loop(xa_push_exprs_with(nil, nil, Scope), Rhs, Watched)) of
                                    true -> xa_o2_cse_rw_list(Scope, nil, nil, Rhs, al_sym(Vname), Watched);
                                    false -> nil
                                end
                            end
                    end
            end
        end
    end.

%% Tests whether a binding RHS is a cheap constant (nil, fixnum, quoted sym) or unmutated lexical var safe
%% for copy propagation.
xa_o2_copy_prop_rhs_p(Rhs, Vname, Mset, Globs, Tshad, Lex) ->
    case (Rhs =:= nil orelse Rhs =:= []) of
        true -> true;
        false -> case al_truthy(xa_o2_fixnum_lit_p(Rhs)) of
            true -> true;
            false -> case ((is_list(Rhs) andalso Rhs =/= []) andalso
                is_atom(al_car(Rhs)) andalso
                (al_str(al_car(Rhs)) =:= "quote") andalso
                al_pairp(al_cdr(Rhs)) andalso
                al_null(al_cdr(al_cdr(Rhs))) andalso
                is_atom(al_nth(1, Rhs))) of
                true -> true;
                false -> case is_atom(Rhs) of
                    true -> Yn = al_str(Rhs),
                    case ((Yn =:= "nil") orelse ((Yn =:= "t") andalso (Tshad =:= nil orelse Tshad =:= []))) of
                        true -> true;
                        false -> case ((Yn =:= Vname) orelse al_truthy(xa_o2_special_head_p(Yn))) of
                            true -> nil;
                            false -> (al_null(xa_sb_has_p(Yn, Mset)) andalso
                                al_null(xa_sb_get(string:lowercase(Yn), Globs)) andalso
                                (not al_null(xa_sb_has_p(Yn, Lex))))
                        end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Recognizes core special-form heads that cannot be treated as ordinary variables or call targets in `-O2` rewrites.
xa_o2_special_head_p(Hn) ->
    xa_str_in(
        Hn,
        "if",
        "and",
        "or",
        "progn",
        "__xa_while",
        "catch-return",
        "return-val",
        "values",
        "with-arena",
        "let",
        "let*",
        "cond",
        "case",
        "mv-let",
        "lambda",
        "__xa_setq",
        "quote",
        "__xa_vec_lit",
        "__xa_uniq"
    ).

%% Extracts the variable name of a symbol copy-prop RHS (returning nil for `nil` or non-symbols) for capture checking.
xa_o2_copy_prop_sym_name(Rhs) ->
    case is_atom(Rhs) of
        true ->
            Yn = al_str(Rhs),
            case (Yn =:= "nil") of
                true -> nil;
                false -> Yn
            end;
        false -> nil
    end.

%% Names the `-O2` rewriter must never copy-propagate (ctxinfo slot 10): the function's `!T` parameters (from `utbl`)
%% and every `let`/`let*` binder initialized by a `(__xa_uniq base ...)` cast anywhere in its body (by name).
xa_o2_fn_uniq_names(Fn, Params, Body, Utbl) ->
    Uhit = case (Utbl =:= nil orelse Utbl =:= []) of
        true -> nil;
        false -> xa_uq_utbl_get(Fn, Utbl)
    end,
    Pu = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
        true -> nil;
        false -> al_car(al_cdr(Uhit))
    end,
    xa_o2_uniq_binders_loop([Body], xa_o2_uniq_param_names(Params, Pu, nil)).

%% Adds every parameter whose `utbl` uniqueness slot is non-nil to the unique-name set.
xa_o2_uniq_param_names(Params, Pu, Acc) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Pu =:= nil orelse Pu =:= [])) of
        true -> Acc;
        false ->
            xa_o2_uniq_param_names(
                al_cdr(Params),
                al_cdr(Pu),
                case al_null(al_car(Pu)) of
                    true -> Acc;
                    false -> xa_avl_put(al_str(al_car(Params)), true, Acc)
                end
            )
    end.

%% Recognize a compiler-internal `(__xa_uniq ...)` wrapper marking a uniquely owned FBIP value.
xa_uq_wrap_p(Expr) ->
    ((is_list(Expr) andalso Expr =/= []) andalso
        is_atom(al_car(Expr)) andalso
        (al_str(al_car(Expr)) =:= "__xa_uniq") andalso
        al_pairp(al_cdr(Expr)) andalso
        al_pairp(al_cdr(al_cdr(Expr)))).

%% Adds the binders of a `let`/`let*` binding list whose initializer is a `(__xa_uniq <base> ...)` cast.
xa_o2_uniq_bnds_add(Bnds, Acc) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> Acc;
        false ->
            B = al_car(Bnds),
            xa_o2_uniq_bnds_add(
                al_cdr(Bnds),
                case ((is_list(B) andalso B =/= []) andalso
                    al_pairp(al_cdr(B)) andalso
                    al_truthy(xa_uq_wrap_p(al_nth(1, B))) andalso
                    (not al_null(al_nth(1, al_nth(1, B))))) of
                    true -> xa_avl_put(al_str(xa_mac_bnd_var(B)), true, Acc);
                    false -> Acc
                end
            )
    end.

%% Explicit-stack walk collecting every unique (`__xa_uniq`-initialized) `let`/`let*` binder in a function body.
xa_o2_uniq_binders_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(X) andalso X =/= [])) of
                true -> xa_o2_uniq_binders_loop(Rem, Acc);
                false -> case (is_atom(al_car(X)) andalso
                    ((al_str(al_car(X)) =:= "quote") orelse (al_str(al_car(X)) =:= "__xa_vec_lit"))) of
                    true -> xa_o2_uniq_binders_loop(Rem, Acc);
                    false -> case (is_atom(al_car(X)) andalso
                        ((al_str(al_car(X)) =:= "let") orelse (al_str(al_car(X)) =:= "let*")) andalso
                        al_pairp(al_cdr(X))) of
                        true -> xa_o2_uniq_binders_loop(
                            [al_car(al_cdr(X)) | al_cons(al_cdr(al_cdr(X)), Rem)],
                            xa_o2_uniq_bnds_add(al_car(al_cdr(X)), Acc)
                        );
                        false -> xa_o2_uniq_binders_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Acc)
                    end
                end
            end
    end.

%% Copy-propagating a unique variable would let every later use of its shared alias reach the consumed `!T`
%% value, which codegen still updates in place (`rt_fbip_*`), so such bindings are kept as real copies.
xa_o2_uniq_sym_p(Rhs, Ctxinfo) ->
    case is_atom(Rhs) of
        true ->
            begin
                Uset = xa_nth_safe(10, Ctxinfo),
                ((not (Uset =:= nil orelse Uset =:= [])) andalso (not al_null(xa_sb_has_p(al_str(Rhs), Uset))))
            end;
        false -> nil
    end.

%% Explicit-stack check ensuring a copy-propagated symbol `yn` is never shadowed or mutated inside the target scope.
xa_o2_var_not_bound_loop(Stk, Yn) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_o2_var_not_bound_loop(Rem, Yn);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_var_not_bound_loop(xa_rev_prepend(Expr, Rem), Yn);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_var_not_bound_loop(Rem, Yn);
                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                    true -> case al_truthy(xa_euv_bnds_has_p(al_car(Args), Yn)) of
                                        true -> nil;
                                        false -> xa_o2_var_not_bound_loop(xa_rev_prepend(al_cdr(Args), xa_push_mc_rhss(al_car(Args), Rem)), Yn)
                                    end;
                                    false -> case (Hn =:= "mv-let") of
                                        true -> case al_truthy(xa_euv_sym_in_list_p(al_car(Args), Yn)) of
                                            true -> nil;
                                            false -> xa_o2_var_not_bound_loop(al_cons(al_nth(1, Args), xa_rev_prepend(al_cdr(al_cdr(Args)), Rem)), Yn)
                                        end;
                                        false -> case (Hn =:= "lambda") of
                                            true -> case al_truthy(xa_euv_sym_in_list_p(al_car(Args), Yn)) of
                                                true -> nil;
                                                false -> xa_o2_var_not_bound_loop(xa_rev_prepend(al_cdr(Args), Rem), Yn)
                                            end;
                                            false -> case (Hn =:= "cond") of
                                                true -> xa_o2_var_not_bound_loop(xa_leaf_cond_push(Args, Rem), Yn);
                                                false -> case (Hn =:= "case") of
                                                    true -> xa_o2_var_not_bound_loop(al_cons(al_car(Args), xa_ref_scan_push_case(al_cdr(Args), Rem)), Yn);
                                                    false -> case (Hn =:= "__xa_setq") of
                                                        true -> case ((is_list(Args) andalso Args =/= []) andalso
                                                            is_atom(al_car(Args)) andalso
                                                            (al_str(al_car(Args)) =:= Yn)) of
                                                            true -> nil;
                                                            false ->
                                                                xa_o2_var_not_bound_loop(
                                                                    case al_pairp(al_cdr(Args)) of
                                                                        true -> al_cons(al_nth(1, Args), Rem);
                                                                        false -> Rem
                                                                    end,
                                                                    Yn
                                                                )
                                                        end;
                                                        false -> xa_o2_var_not_bound_loop(xa_rev_prepend(Args, Rem), Yn)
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

%% Capture-avoidance guard verifying `yn` is neither rebound nor assigned anywhere in `exprs`.
xa_o2_var_not_bound_in_p(Exprs, Yn) ->
    xa_o2_var_not_bound_loop(Exprs, Yn).

%% Explicit-stack list substitution helper for `-O2` copy propagation.
xa_o2_subst_list(Xs, Shad, Kstk, Vname, Repl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_o2_subst_cont(nil, Kstk, Vname, Repl);
        false -> xa_o2_subst_eval(al_car(Xs), Shad, al_cons([0, nil, al_cdr(Xs), Shad], Kstk), Vname, Repl)
    end.

%% Explicit-stack substitution helper rewriting `case` clause bodies during `-O2` copy propagation.
xa_o2_subst_clauses(Cls, Shad, Kstk, Vname, Repl) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_o2_subst_cont(nil, Kstk, Vname, Repl);
        false ->
            Cl0 = al_car(Cls),
            xa_o2_subst_list(
                al_cdr(Cl0),
                Shad,
                al_cons([4, nil, al_cdr(Cls), al_car(Cl0), Shad], Kstk),
                Vname,
                Repl
            )
    end.

%% Explicit-stack `let*` substitution helper tracking sequential shadowing during `-O2` copy propagation.
xa_o2_subst_letstar(Bnds, Body, Shad, Kstk, Vname, Repl) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_o2_subst_list(Body, Shad, al_cons([1, ['let*', nil]], Kstk), Vname, Repl);
        false ->
            B0 = al_car(Bnds),
            xa_o2_subst_eval(
                al_nth(1, B0),
                Shad,
                al_cons([2, 'let*', nil, al_cdr(Bnds), Body, al_car(B0), Shad, true], Kstk),
                Vname,
                Repl
            )
    end.

%% Explicit-stack capture-avoiding variable substitution engine replacing unshadowed `vname` with `repl`.
xa_o2_subst_eval(Expr, Shad, Kstk, Vname, Repl) ->
    case is_atom(Expr) of
        true -> case ((al_str(Expr) =:= Vname) andalso al_null(xa_sb_has_p(Vname, Shad))) of
            true -> xa_o2_subst_cont(Repl, Kstk, Vname, Repl);
            false -> xa_o2_subst_cont(Expr, Kstk, Vname, Repl)
        end;
        false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
            true -> xa_o2_subst_cont(Expr, Kstk, Vname, Repl);
            false -> Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_o2_subst_list(Expr, Shad, Kstk, Vname, Repl);
                false ->
                    Hn = al_str(Hd),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_o2_subst_cont(Expr, Kstk, Vname, Repl);
                        false -> xa_o2_subst_form(Hd, Hn, Args, Shad, Kstk, Vname, Repl)
                    end
            end
        end
    end.

%% Identifies control/internal heads (`if`, `progn`, `and`, `or`, `__xa_*`) that are never substituted as
%% call-position variables.
xa_o2_noncall_head_p(Hn) ->
    case xa_str_in(
        Hn,
        "if",
        "progn",
        "and",
        "or",
        "__xa_while",
        "values",
        "with-arena",
        "catch-return",
        "return-val"
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_internal_op_name_p(Hn)
    end.

%% Special-form dispatcher for `-O2` substitution; wraps call-head variable replacements in `(progn repl)`
%% to preserve call syntax.
xa_o2_subst_form(Hd, Hn, Args, Shad, Kstk, Vname, Repl) ->
    case (Hn =:= "let") of
        true -> Bnds = al_car(Args),
        case (Bnds =:= nil orelse Bnds =:= []) of
            true -> xa_o2_subst_list(al_cdr(Args), Shad, al_cons([1, [Hd, nil]], Kstk), Vname, Repl);
            false ->
                B0 = al_car(Bnds),
                xa_o2_subst_eval(
                    al_nth(1, B0),
                    Shad,
                    al_cons([2, Hd, nil, al_cdr(Bnds), al_cdr(Args), al_car(B0), Shad, nil], Kstk),
                    Vname,
                    Repl
                )
        end;
        false -> case (Hn =:= "let*") of
            true -> xa_o2_subst_letstar(al_car(Args), al_cdr(Args), Shad, Kstk, Vname, Repl);
            false -> case (Hn =:= "cond") of
                true -> case (Args =:= nil orelse Args =:= []) of
                    true -> xa_o2_subst_cont([Hd], Kstk, Vname, Repl);
                    false ->
                        xa_o2_subst_list(
                            al_car(Args),
                            Shad,
                            [[3, nil, al_cdr(Args), Shad] | al_cons([1, [Hd]], Kstk)],
                            Vname,
                            Repl
                        )
                end;
                false -> case (Hn =:= "case") of
                    true -> xa_o2_subst_eval(al_car(Args), Shad, al_cons([5, Hd, al_cdr(Args), Shad], Kstk), Vname, Repl);
                    false -> case (Hn =:= "mv-let") of
                        true -> Vars = al_car(Args),
                        Nshad = xa_sym_set_add_list(Vars, Shad),
                        xa_o2_subst_eval(
                            al_nth(1, Args),
                            Shad,
                            al_cons([8, Vars, al_cdr(al_cdr(Args)), Nshad], Kstk),
                            Vname,
                            Repl
                        );
                        false -> case (Hn =:= "lambda") of
                            true -> Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                            xa_o2_subst_list(al_cdr(Args), Nshad_1, al_cons([1, [Hd, al_car(Args)]], Kstk), Vname, Repl);
                            false -> case (Hn =:= "__xa_setq") of
                                true -> xa_o2_subst_list(al_cdr(Args), Shad, al_cons([1, [Hd, al_car(Args)]], Kstk), Vname, Repl);
                                false -> Operator = case ((Hn =:= Vname) andalso
                                    al_null(xa_sb_has_p(Hn, Shad)) andalso
                                    al_null(xa_o2_special_head_p(Hn)) andalso
                                    al_null(xa_o2_noncall_head_p(Hn))) of
                                    true -> [progn, Repl];
                                    false -> Hd
                                end,
                                xa_o2_subst_list(Args, Shad, al_cons([1, [Operator]], Kstk), Vname, Repl)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Continuation handler for `xa-o2-subst-eval` rebuilding substituted lists, bindings, and clauses.
xa_o2_subst_cont(Val, Kstk, Vname, Repl) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> Ndone = al_cons(Val, al_nth(1, Fr)),
                Todo = al_nth(2, Fr),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_o2_subst_cont(lists:reverse(Ndone), Rem, Vname, Repl);
                    false ->
                        xa_o2_subst_eval(
                            al_car(Todo),
                            al_nth(3, Fr),
                            al_cons([0, Ndone, al_cdr(Todo), al_nth(3, Fr)], Rem),
                            Vname,
                            Repl
                        )
                end;
                false -> case (Kind =:= 1) of
                    true -> xa_o2_subst_cont(xa_append_fast(al_nth(1, Fr), Val), Rem, Vname, Repl);
                    false -> case (Kind =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Vsym = al_nth(5, Fr),
                        Ndone_1 = al_cons([Vsym, Val], al_nth(2, Fr)),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Cshad = al_nth(6, Fr),
                        Isstar = al_nth(7, Fr),
                        Nshad = case al_truthy(Isstar) of
                            true -> xa_avl_put(al_str(Vsym), true, Cshad);
                            false -> Cshad
                        end,
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true ->
                                Rbnds = lists:reverse(Ndone_1),
                                Fshad = case al_truthy(Isstar) of
                                    true -> Nshad;
                                    false -> xa_sym_set_add_list(xa_let_bind_names(Rbnds, nil), Cshad)
                                end,
                                xa_o2_subst_list(Body, Fshad, al_cons([1, [Hd, Rbnds]], Rem), Vname, Repl);
                            false ->
                                Bn = al_car(Btodo),
                                xa_o2_subst_eval(
                                    al_nth(1, Bn),
                                    Nshad,
                                    al_cons([2, Hd, Ndone_1, al_cdr(Btodo), Body, al_car(Bn), Nshad, Isstar], Rem),
                                    Vname,
                                    Repl
                                )
                        end;
                        false -> case (Kind =:= 3) of
                            true -> Ndone_2 = al_cons(Val, al_nth(1, Fr)),
                            Todo_1 = al_nth(2, Fr),
                            case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                true -> xa_o2_subst_cont(lists:reverse(Ndone_2), Rem, Vname, Repl);
                                false ->
                                    xa_o2_subst_list(
                                        al_car(Todo_1),
                                        al_nth(3, Fr),
                                        al_cons([3, Ndone_2, al_cdr(Todo_1), al_nth(3, Fr)], Rem),
                                        Vname,
                                        Repl
                                    )
                            end;
                            false -> case (Kind =:= 4) of
                                true -> Ncl = al_cons(al_nth(3, Fr), Val),
                                Ndone_3 = al_cons(Ncl, al_nth(1, Fr)),
                                Todo_2 = al_nth(2, Fr),
                                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                    true -> xa_o2_subst_cont(lists:reverse(Ndone_3), Rem, Vname, Repl);
                                    false ->
                                        Nxt = al_car(Todo_2),
                                        xa_o2_subst_list(
                                            al_cdr(Nxt),
                                            al_nth(4, Fr),
                                            al_cons([4, Ndone_3, al_cdr(Todo_2), al_car(Nxt), al_nth(4, Fr)], Rem),
                                            Vname,
                                            Repl
                                        )
                                end;
                                false -> case (Kind =:= 5) of
                                    true -> xa_o2_subst_clauses(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_cons([1, [al_nth(1, Fr), Val]], Rem),
                                        Vname,
                                        Repl
                                    );
                                    false -> xa_o2_subst_list(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_cons([1, ['mv-let', al_nth(1, Fr), Val]], Rem),
                                        Vname,
                                        Repl
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Top-level entry point substituting `vname -> repl` across a list of expressions.
xa_o2_subst_exprs(Exprs, Vname, Repl) ->
    xa_o2_subst_list(Exprs, nil, nil, Vname, Repl).

%% Tests whether a binding list introduces a binding for `nm`.
xa_o2_bnd_names_has_p(Bnds, Nm) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> nil;
        false -> case (al_str(xa_mac_bnd_var(al_car(Bnds))) =:= Nm) of
            true -> true;
            false -> xa_o2_bnd_names_has_p(al_cdr(Bnds), Nm)
        end
    end.

%% Extracts bound variable symbols from a `let`/`let*` binding list (handling typed binders via `xa-mac-bnd-var`).
xa_o2_let_bnd_names(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_o2_let_bnd_names(al_cdr(Bnds), al_cons(xa_mac_bnd_var(al_car(Bnds)), Acc))
    end.

%% Attempts `-O2` copy/constant propagation for a single parallel `let` binding, respecting shadowing and mutation.
xa_o2_try_copy_prop_let(Vname, Rhs, Allb, Idx, Body, Mset, Globs, Tshad, Lex) ->
    case ((not al_null(xa_sb_has_p(Vname, Mset))) orelse
        al_truthy(xa_o2_let_other_binds_p(Allb, Idx, 0, Vname))) of
        true -> nil;
        false -> case al_null(xa_o2_copy_prop_rhs_p(Rhs, Vname, Mset, Globs, Tshad, Lex)) of
            true -> nil;
            false -> Yn = xa_o2_copy_prop_sym_name(Rhs),
            case ((Yn =:= nil orelse Yn =:= []) orelse
                (al_null(xa_o2_let_other_binds_p(Allb, Idx, 0, Yn)) andalso
                    al_truthy(xa_o2_var_not_bound_in_p(Body, Yn)))) of
                true -> al_cons(true, xa_o2_subst_exprs(Body, Vname, Rhs));
                false -> nil
            end
        end
    end.

%% Attempts `-O2` copy/constant propagation for a `let*` binding into its remaining bindings and body.
xa_o2_try_copy_prop_letstar(Vname, Rhs, Scope, Mset, Globs, Tshad, Lex) ->
    case (not al_null(xa_sb_has_p(Vname, Mset))) of
        true -> nil;
        false -> case al_null(xa_o2_copy_prop_rhs_p(Rhs, Vname, Mset, Globs, Tshad, Lex)) of
            true -> nil;
            false -> Yn = xa_o2_copy_prop_sym_name(Rhs),
            case ((Yn =:= nil orelse Yn =:= []) orelse al_truthy(xa_o2_var_not_bound_in_p(Scope, Yn))) of
                true -> al_cons(true, xa_o2_subst_exprs(Scope, Vname, Rhs));
                false -> nil
            end
        end
    end.

%% Verifies every binding RHS in a list satisfies `xa-o2-trapfree-pure-p`.
xa_o2_all_trapfree_pure_rhss_p(Bnds, Shad) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso
                al_pairp(al_cdr(B)) andalso
                al_truthy(xa_o2_trapfree_pure_p(al_nth(1, B), Shad))) of
                true -> xa_o2_all_trapfree_pure_rhss_p(al_cdr(Bnds), Shad);
                false -> nil
            end
    end.

%% Attempts `-O2` slice deforestation/sinking for `(v (slice s i j))`, prepending `__xa_slice_chk` unless
%% all paths check bounds.
xa_o2_try_sink_slice(Vname, Rhs, Scope, Mset, Globs, RhsShad, BodyShad) ->
    case (not al_null(xa_o2_shadowed_p("slice", RhsShad))) of
        true -> nil;
        false ->
            Sl = xa_o2_slice_call_p(Rhs),
            case (Sl =:= nil orelse Sl =:= []) of
                true -> nil;
                false ->
                    S = al_nth(0, Sl),
                    I = al_nth(1, Sl),
                    J = al_nth(2, Sl),
                    case (al_truthy(xa_o2_simple_imm_p(S, Vname, Mset, Globs, RhsShad)) andalso
                        al_truthy(xa_o2_simple_imm_p(I, Vname, Mset, Globs, RhsShad)) andalso
                        al_truthy(xa_o2_simple_imm_p(J, Vname, Mset, Globs, RhsShad))) of
                        true ->
                            Sn = xa_o2_imm_name(S),
                            In = xa_o2_imm_name(I),
                            Jn = xa_o2_imm_name(J),
                            Shads = al_cons(nil, xa_avl_put(Vname, true, BodyShad)),
                            Sc = xa_o2_sc_seq(Scope, al_cons(0, 1), Shads, nil, nil, nil, nil, Vname, Sn, In, Jn),
                            case ((not (Sc =:= nil orelse Sc =:= [])) andalso (al_car(Sc) =< 1)) of
                                true ->
                                    Rw = xa_o2_srw_list(Scope, Shads, nil, Vname, S, I, J),
                                    case (al_cdr(Sc) =:= 2) of
                                        true -> Rw;
                                        false -> al_cons(['__xa_slice_chk', S, I, J], Rw)
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Explicit-stack symbol collector gathering all existing names in scope so SRA temporaries never collide.
xa_o2_sra_used_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> xa_o2_sra_used_loop(Rem, xa_avl_put(al_str(X), true, Acc));
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_o2_sra_used_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Acc);
                    false -> xa_o2_sra_used_loop(Rem, Acc)
                end
            end
    end.

%% Initializes the collision-avoidance symbol set for `-O2` scalar replacement of aggregates (SRA).
xa_o2_sra_used_init(Exprs, Bnds, Kept) ->
    xa_o2_sra_used_loop([Exprs, Bnds, Kept], nil).

%% Allocates a fresh `__sra_<n>` temporary symbol disjoint from local names, functions, and globals.
xa_o2_sra_fresh_sym(Ctr, Used, Eshad, Funs, Globs) ->
    Nm = ("__sra_" ++ al_str(Ctr)),
    case ((not al_null(xa_sb_has_p(Nm, Used))) orelse
        (not al_null(xa_sb_has_p(Nm, Eshad))) orelse
        (not al_null(xa_sb_get(Nm, Funs))) orelse
        (not al_null(xa_sb_get(Nm, Globs))) orelse
        (not al_null(xa_sb_get(string:lowercase(Nm), Globs)))) of
        true -> xa_o2_sra_fresh_sym((Ctr + 1), Used, Eshad, Funs, Globs);
        false -> [al_sym(Nm) | al_cons((Ctr + 1), xa_avl_put(Nm, true, Used))]
    end.

%% Allocates one `__sra_<n>` binding per field of a scalar-replaced `cons`, `vec`, or raw struct constructor.
xa_o2_sra_mk_syms(Elems, Ctr, Used, Eshad, Funs, Globs, SymsAcc, RevBnds) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> [lists:reverse(SymsAcc), RevBnds, Ctr, Used];
        false ->
            Fr = xa_o2_sra_fresh_sym(Ctr, Used, Eshad, Funs, Globs),
            S = al_car(Fr),
            Nctr = al_car(al_cdr(Fr)),
            Nused = al_cdr(al_cdr(Fr)),
            xa_o2_sra_mk_syms(
                al_cdr(Elems),
                Nctr,
                Nused,
                Eshad,
                Funs,
                Globs,
                al_cons(S, SymsAcc),
                al_cons([S, al_car(Elems)], RevBnds)
            )
    end.

%% Runs gradual type inference inside the `-O2` AST rewriter using the current `tenv`, `mset`, and `ctxinfo`.
xa_o2_rw_infer_typ(Expr, Tenv, Mset, Ctxinfo) ->
    Typtbl = al_nth(3, Ctxinfo),
    Ftypes = case (Typtbl =:= nil orelse Typtbl =:= []) of
        true -> nil;
        false -> al_car(Typtbl)
    end,
    Stypes = case (Typtbl =:= nil orelse Typtbl =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Typtbl))
    end,
    xa_typ_infer_val(Expr, Tenv, [al_nth(0, Ctxinfo), Ftypes, Stypes, Mset, sound, al_nth(1, Ctxinfo)]).

%% Verifies every field expression of a raw-f64/raw-i64 struct has the exact required element type before
%% SRA eliminates its tag check.
xa_o2_sra_all_typ_p(Es, Want, Tenv, Mset, Ctxinfo) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case (xa_o2_rw_infer_typ(al_car(Es), Tenv, Mset, Ctxinfo) =:= Want) of
            true -> xa_o2_sra_all_typ_p(al_cdr(Es), Want, Tenv, Mset, Ctxinfo);
            false -> nil
        end
    end.

%% Verifies slot 0 of a raw struct constructor is a constant quoted symbol or symbol before SRA.
xa_o2_sra_tag_const_p(E) ->
    ((not al_null(xa_o2_eq_sym_q(E))) orelse is_atom(E)).

%% Recognizes an SRA-eligible constructor RHS (`cons`, `vec`, or type-verified raw-f64/raw-i64 struct) and
%% returns its layout spec.
xa_o2_sra_rhs_spec(Rhs, Shad, RhsTenv, Mset, Ctxinfo) ->
    case (al_null((is_list(Rhs) andalso Rhs =/= [])) orelse al_null(is_atom(al_car(Rhs)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Rhs)),
            Args = al_cdr(Rhs),
            case (not al_null(xa_o2_shadowed_p(Hn, Shad))) of
                true -> nil;
                false -> case ((Hn =:= "cons") andalso (xa_list_len(Args) =:= 2)) of
                    true -> [cons, 0, 2, Args];
                    false -> case (Hn =:= "vec") of
                        true -> [vec, 0, xa_list_len(Args), Args];
                        false -> case (Hn =:= "__xa_raw_f64_struct") of
                            true -> Nlen = xa_list_len(Args),
                            case ((Nlen >= 2) andalso
                                (Nlen =< 7) andalso
                                al_truthy(xa_o2_sra_tag_const_p(al_car(Args))) andalso
                                al_truthy(xa_o2_sra_all_typ_p(al_cdr(Args), "f64", RhsTenv, Mset, Ctxinfo))) of
                                true -> ['__xa_raw_f64_struct', 0, Nlen, Args];
                                false -> nil
                            end;
                            false -> case (Hn =:= "__xa_raw_i64_struct") of
                                true -> Nlen_1 = xa_list_len(Args),
                                case ((Nlen_1 >= 2) andalso
                                    (Nlen_1 =< 7) andalso
                                    al_truthy(xa_o2_sra_tag_const_p(al_car(Args))) andalso
                                    al_truthy(xa_o2_sra_all_typ_p(al_cdr(Args), 1, RhsTenv, Mset, Ctxinfo))) of
                                    true -> ['__xa_raw_i64_struct', 0, Nlen_1, Args];
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Checks whether a consumer call on an SRA candidate is a statically in-bounds field read, length, or type predicate.
xa_o2_sra_valid_read_p(Kind, Minidx, N, ElemsOrCnt, Hn, Args, Argc) ->
    case (Kind =:= cons) of
        true -> ((Argc =:= 1) andalso
            ((Hn =:= "car") orelse
                (Hn =:= "cdr") orelse
                (Hn =:= "pairp") orelse
                (Hn =:= "null") orelse
                (Hn =:= "not")));
        false -> case ((Argc =:= 1) andalso ((Hn =:= "vecp") orelse (Hn =:= "null") orelse (Hn =:= "not"))) of
            true -> true;
            false -> case ((Argc =:= 1) andalso ((Hn =:= "vec-len") orelse (Hn =:= "len"))) of
                true -> true;
                false -> case ((Argc =:= 2) andalso ((Hn =:= "vec-ref") orelse (Hn =:= "at"))) of
                    true -> Ci = al_nth(1, Args),
                    (is_number(Ci) andalso (Ci >= Minidx) andalso (Ci < ElemsOrCnt));
                    false -> case (Argc =:= 2) of
                        true ->
                            case (((Kind =:= '__xa_raw_f64_struct') andalso (Hn =:= "__xa_raw_f64_ref")) orelse
                                ((Kind =:= '__xa_raw_i64_struct') andalso (Hn =:= "__xa_raw_i64_ref"))) of
                                true ->
                                    begin
                                        Ci_1 = al_nth(1, Args),
                                        (is_number(Ci_1) andalso (Ci_1 >= 1) andalso (Ci_1 < ElemsOrCnt))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Pushes expressions with `(imm-shad op-shad in-lam)` onto the `-O2` SRA non-escape verifier stack.
xa_o2_sra_push_check(Es, Imm, Op, InLam, Stk) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Stk;
        false -> xa_o2_sra_push_check(al_cdr(Es), Imm, Op, InLam, al_cons([al_car(Es), Imm, Op, InLam], Stk))
    end.

%% Queues all `cond` test and body expressions onto the SRA non-escape check stack.
xa_o2_sra_push_cond_chk(Cls, Imm, Op, InLam, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_sra_push_cond_chk(al_cdr(Cls), Imm, Op, InLam, xa_o2_sra_push_check(Cl, Imm, Op, InLam, Stk));
                false -> xa_o2_sra_push_cond_chk(al_cdr(Cls), Imm, Op, InLam, Stk)
            end
    end.

%% Queues all `case` clause bodies onto the SRA non-escape check stack.
xa_o2_sra_push_case_chk(Cls, Imm, Op, InLam, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    xa_o2_sra_push_case_chk(
                        al_cdr(Cls),
                        Imm,
                        Op,
                        InLam,
                        xa_o2_sra_push_check(al_cdr(Cl), Imm, Op, InLam, Stk)
                    );
                false -> xa_o2_sra_push_case_chk(al_cdr(Cls), Imm, Op, InLam, Stk)
            end
    end.

%% Queues `let*` initializers and body with incrementally updated shadow sets for SRA non-escape checking.
xa_o2_sra_letstar_chk(Bnds, Body, Imm, Op, InLam, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_o2_sra_push_check(Body, Imm, Op, InLam, Stk));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(is_atom(al_car(B0))) orelse
                al_null(al_pairp(al_cdr(B0)))) of
                true -> nil;
                false ->
                    Bnm = al_str(al_car(B0)),
                    Nimm = xa_avl_put(Bnm, true, Imm),
                    Nop = xa_avl_put(Bnm, true, Op),
                    xa_o2_sra_letstar_chk(
                        al_cdr(Bnds),
                        Body,
                        Nimm,
                        Nop,
                        InLam,
                        al_cons([al_nth(1, B0), Imm, Op, InLam], Stk)
                    )
            end
    end.

%% Explicit-stack non-escape check proving an aggregate binding is only used in valid non-escaping reads,
%% predicates, or `if` truthiness.
xa_o2_sra_check_loop(Stk, Vname, Kind, Minidx, Nlen) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Imm = al_nth(1, It),
            Op = al_nth(2, It),
            InLam = al_nth(3, It),
            case is_atom(Expr) of
                true -> case ((al_str(Expr) =:= Vname) andalso al_null(xa_sb_has_p(Vname, Imm))) of
                    true -> nil;
                    false -> xa_o2_sra_check_loop(Rem, Vname, Kind, Minidx, Nlen)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_sra_check_loop(Rem, Vname, Kind, Minidx, Nlen);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_sra_check_loop(xa_o2_sra_push_check(Expr, Imm, Op, InLam, Rem), Vname, Kind, Minidx, Nlen);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_sra_check_loop(Rem, Vname, Kind, Minidx, Nlen);
                                false -> case ((Hn =:= Vname) andalso al_null(xa_sb_has_p(Vname, Imm))) of
                                    true -> nil;
                                    false -> case (Hn =:= "lambda") of
                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                            true -> nil;
                                            false ->
                                                Nimm = xa_sym_set_add_list(al_car(Args), Imm),
                                                Nop = xa_sym_set_add_list(al_car(Args), Op),
                                                xa_o2_sra_check_loop(
                                                    xa_o2_sra_push_check(al_cdr(Args), Nimm, Nop, true, Rem),
                                                    Vname,
                                                    Kind,
                                                    Minidx,
                                                    Nlen
                                                )
                                        end;
                                        false -> case (Hn =:= "let") of
                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
                                                true -> nil;
                                                false ->
                                                    Bnds = al_car(Args),
                                                    Bnames = xa_o2_let_bnd_names(Bnds, nil),
                                                    Nimm_1 = xa_sym_set_add_list(Bnames, Imm),
                                                    Nop_1 = xa_sym_set_add_list(Bnames, Op),
                                                    S1 = xa_o2_sra_push_check(al_cdr(Args), Nimm_1, Nop_1, InLam, Rem),
                                                    xa_o2_sra_check_loop(
                                                        xa_o2_sra_push_check(xa_o2_collect_rhss(Bnds, nil), Imm, Op, InLam, S1),
                                                        Vname,
                                                        Kind,
                                                        Minidx,
                                                        Nlen
                                                    )
                                            end;
                                            false -> case (Hn =:= "let*") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                    true -> nil;
                                                    false ->
                                                        Lr = xa_o2_sra_letstar_chk(al_car(Args), al_cdr(Args), Imm, Op, InLam, Rem),
                                                        case (Lr =:= nil orelse Lr =:= []) of
                                                            true -> nil;
                                                            false -> xa_o2_sra_check_loop(al_cdr(Lr), Vname, Kind, Minidx, Nlen)
                                                        end
                                                end;
                                                false -> case (Hn =:= "mv-let") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                        al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                        al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                        true -> nil;
                                                        false ->
                                                            Nimm_2 = xa_sym_set_add_list(al_car(Args), Imm),
                                                            Nop_2 = xa_sym_set_add_list(al_car(Args), Op),
                                                            S1_1 = xa_o2_sra_push_check(al_cdr(al_cdr(Args)), Nimm_2, Nop_2, InLam, Rem),
                                                            xa_o2_sra_check_loop(al_cons([al_nth(1, Args), Imm, Op, InLam], S1_1), Vname, Kind, Minidx, Nlen)
                                                    end;
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_sra_check_loop(xa_o2_sra_push_cond_chk(Args, Imm, Op, InLam, Rem), Vname, Kind, Minidx, Nlen);
                                                        false -> case (Hn =:= "case") of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                true -> nil;
                                                                false ->
                                                                    xa_o2_sra_check_loop(
                                                                        al_cons([al_car(Args), Imm, Op, InLam], xa_o2_sra_push_case_chk(al_cdr(Args), Imm, Op, InLam, Rem)),
                                                                        Vname,
                                                                        Kind,
                                                                        Minidx,
                                                                        Nlen
                                                                    )
                                                            end;
                                                            false -> case (Hn =:= "__xa_setq") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                    al_null(is_atom(al_car(Args))) orelse
                                                                    al_null(al_pairp(al_cdr(Args)))) of
                                                                    true -> nil;
                                                                    false -> case ((al_str(al_car(Args)) =:= Vname) andalso al_null(xa_sb_has_p(Vname, Imm))) of
                                                                        true -> nil;
                                                                        false -> xa_o2_sra_check_loop(
                                                                            xa_o2_sra_push_check(al_cdr(Args), Imm, Op, InLam, Rem),
                                                                            Vname,
                                                                            Kind,
                                                                            Minidx,
                                                                            Nlen
                                                                        )
                                                                    end
                                                                end;
                                                                false -> Argc = xa_list_len(Args),
                                                                case ((InLam =:= nil orelse InLam =:= []) andalso
                                                                    al_null(xa_sb_has_p(Vname, Imm)) andalso
                                                                    (Hn =:= "if") andalso
                                                                    ((Argc =:= 2) orelse (Argc =:= 3)) andalso
                                                                    al_truthy(xa_o2_is_var_p(al_car(Args), Vname))) of
                                                                    true -> xa_o2_sra_check_loop(
                                                                        xa_o2_sra_push_check(al_cdr(Args), Imm, Op, InLam, Rem),
                                                                        Vname,
                                                                        Kind,
                                                                        Minidx,
                                                                        Nlen
                                                                    );
                                                                    false -> case ((InLam =:= nil orelse InLam =:= []) andalso
                                                                        al_null(xa_sb_has_p(Vname, Imm)) andalso
                                                                        al_null(xa_o2_shadowed_p(Hn, Op)) andalso
                                                                        (is_list(Args) andalso Args =/= []) andalso
                                                                        al_truthy(xa_o2_is_var_p(al_car(Args), Vname)) andalso
                                                                        al_truthy(xa_o2_sra_valid_read_p(Kind, Minidx, Nlen, Nlen, Hn, Args, Argc))) of
                                                                        true -> xa_o2_sra_check_loop(Rem, Vname, Kind, Minidx, Nlen);
                                                                        false -> xa_o2_sra_check_loop(xa_o2_sra_push_check(Args, Imm, Op, InLam, Rem), Vname, Kind, Minidx, Nlen)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Maps each SRA-eligible read (`car`/`cdr`/`vec-ref`/`len`/`pairp`/`vecp`/`null`) to its replacement scalar
%% temp or constant.
xa_o2_sra_repl_val(Hn, Args, Kind, Nlen, Syms) ->
    case (Kind =:= cons) of
        true -> case (Hn =:= "car") of
            true -> al_nth(0, Syms);
            false -> case (Hn =:= "cdr") of
                true -> al_nth(1, Syms);
                false -> case (Hn =:= "pairp") of
                    true -> [quote, true];
                    false -> nil
                end
            end
        end;
        false -> case (Hn =:= "vecp") of
            true -> [quote, true];
            false -> case ((Hn =:= "null") orelse (Hn =:= "not")) of
                true -> nil;
                false -> case ((Hn =:= "vec-len") orelse (Hn =:= "len")) of
                    true -> Nlen;
                    false -> al_nth(al_nth(1, Args), Syms)
                end
            end
        end
    end.

%% Explicit-stack list rewriter replacing reads of a scalar-replaced aggregate with scalar temps or constants.
xa_o2_sra_rw_list(Xs, Imm, Op, Kstk, Vname, Kind, Minidx, Nlen, Syms) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_o2_sra_rw_cont(nil, Kstk, Vname, Kind, Minidx, Nlen, Syms);
        false ->
            xa_o2_sra_rw_eval(
                al_car(Xs),
                Imm,
                Op,
                al_cons([0, nil, al_cdr(Xs), Imm, Op], Kstk),
                Vname,
                Kind,
                Minidx,
                Nlen,
                Syms
            )
    end.

%% Explicit-stack SRA rewriter processing `case` clause bodies.
xa_o2_sra_rw_clauses(Cls, Imm, Op, Kstk, Vname, Kind, Minidx, Nlen, Syms) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_o2_sra_rw_cont(nil, Kstk, Vname, Kind, Minidx, Nlen, Syms);
        false ->
            Cl0 = al_car(Cls),
            xa_o2_sra_rw_list(
                al_cdr(Cl0),
                Imm,
                Op,
                al_cons([4, nil, al_cdr(Cls), al_car(Cl0), Imm, Op], Kstk),
                Vname,
                Kind,
                Minidx,
                Nlen,
                Syms
            )
    end.

%% Explicit-stack SRA rewriter threading shadow sets across `let*` bindings and body.
xa_o2_sra_rw_letstar(Bnds, Body, Imm, Op, Kstk, Vname, Kind, Minidx, Nlen, Syms) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_o2_sra_rw_list(Body, Imm, Op, al_cons([1, ['let*', nil]], Kstk), Vname, Kind, Minidx, Nlen, Syms);
        false ->
            B0 = al_car(Bnds),
            xa_o2_sra_rw_eval(
                al_nth(1, B0),
                Imm,
                Op,
                al_cons([2, 'let*', nil, al_cdr(Bnds), Body, al_car(B0), Imm, Op, true], Kstk),
                Vname,
                Kind,
                Minidx,
                Nlen,
                Syms
            )
    end.

%% Explicit-stack SRA AST rewriter replacing field reads with `__sra_*` temps and `(if v ...)` tests with `(if 't ...)`.
xa_o2_sra_rw_eval(Expr, Imm, Op, Kstk, Vname, Kind, Minidx, Nlen, Syms) ->
    case al_null((is_list(Expr) andalso Expr =/= [])) of
        true -> xa_o2_sra_rw_cont(Expr, Kstk, Vname, Kind, Minidx, Nlen, Syms);
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_o2_sra_rw_list(Expr, Imm, Op, Kstk, Vname, Kind, Minidx, Nlen, Syms);
                false ->
                    Hn = al_str(Hd),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_o2_sra_rw_cont(Expr, Kstk, Vname, Kind, Minidx, Nlen, Syms);
                        false ->
                            Argc = xa_list_len(Args),
                            case (al_null(xa_sb_has_p(Vname, Imm)) andalso
                                al_null(xa_o2_shadowed_p(Hn, Op)) andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_truthy(xa_o2_is_var_p(al_car(Args), Vname)) andalso
                                al_truthy(xa_o2_sra_valid_read_p(Kind, Minidx, Nlen, Nlen, Hn, Args, Argc))) of
                                true -> xa_o2_sra_rw_cont(
                                    xa_o2_sra_repl_val(Hn, Args, Kind, Nlen, Syms),
                                    Kstk,
                                    Vname,
                                    Kind,
                                    Minidx,
                                    Nlen,
                                    Syms
                                );
                                false -> case (al_null(xa_sb_has_p(Vname, Imm)) andalso
                                    (Hn =:= "if") andalso
                                    ((Argc =:= 2) orelse (Argc =:= 3)) andalso
                                    al_truthy(xa_o2_is_var_p(al_car(Args), Vname))) of
                                    true -> xa_o2_sra_rw_list(
                                        al_cdr(Args),
                                        Imm,
                                        Op,
                                        al_cons([1, ['if', [quote, true]]], Kstk),
                                        Vname,
                                        Kind,
                                        Minidx,
                                        Nlen,
                                        Syms
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        case (Bnds =:= nil orelse Bnds =:= []) of
                                            true ->
                                                xa_o2_sra_rw_list(
                                                    al_cdr(Args),
                                                    Imm,
                                                    Op,
                                                    al_cons([1, [Hd, nil]], Kstk),
                                                    Vname,
                                                    Kind,
                                                    Minidx,
                                                    Nlen,
                                                    Syms
                                                );
                                            false ->
                                                B0 = al_car(Bnds),
                                                xa_o2_sra_rw_eval(
                                                    al_nth(1, B0),
                                                    Imm,
                                                    Op,
                                                    al_cons([2, Hd, nil, al_cdr(Bnds), al_cdr(Args), al_car(B0), Imm, Op, nil], Kstk),
                                                    Vname,
                                                    Kind,
                                                    Minidx,
                                                    Nlen,
                                                    Syms
                                                )
                                        end;
                                        false -> case (Hn =:= "let*") of
                                            true -> xa_o2_sra_rw_letstar(al_car(Args), al_cdr(Args), Imm, Op, Kstk, Vname, Kind, Minidx, Nlen, Syms);
                                            false -> case (Hn =:= "cond") of
                                                true -> case (Args =:= nil orelse Args =:= []) of
                                                    true -> xa_o2_sra_rw_cont([Hd], Kstk, Vname, Kind, Minidx, Nlen, Syms);
                                                    false ->
                                                        xa_o2_sra_rw_list(
                                                            al_car(Args),
                                                            Imm,
                                                            Op,
                                                            [[3, nil, al_cdr(Args), Imm, Op] | al_cons([1, [Hd]], Kstk)],
                                                            Vname,
                                                            Kind,
                                                            Minidx,
                                                            Nlen,
                                                            Syms
                                                        )
                                                end;
                                                false -> case (Hn =:= "case") of
                                                    true -> xa_o2_sra_rw_eval(
                                                        al_car(Args),
                                                        Imm,
                                                        Op,
                                                        al_cons([5, Hd, al_cdr(Args), Imm, Op], Kstk),
                                                        Vname,
                                                        Kind,
                                                        Minidx,
                                                        Nlen,
                                                        Syms
                                                    );
                                                    false -> case (Hn =:= "mv-let") of
                                                        true -> Vars = al_car(Args),
                                                        Nimm = xa_sym_set_add_list(Vars, Imm),
                                                        Nop = xa_sym_set_add_list(Vars, Op),
                                                        xa_o2_sra_rw_eval(
                                                            al_nth(1, Args),
                                                            Imm,
                                                            Op,
                                                            al_cons([8, Vars, al_cdr(al_cdr(Args)), Nimm, Nop], Kstk),
                                                            Vname,
                                                            Kind,
                                                            Minidx,
                                                            Nlen,
                                                            Syms
                                                        );
                                                        false -> case (Hn =:= "lambda") of
                                                            true -> Nimm_1 = xa_sym_set_add_list(al_car(Args), Imm),
                                                            Nop_1 = xa_sym_set_add_list(al_car(Args), Op),
                                                            xa_o2_sra_rw_list(
                                                                al_cdr(Args),
                                                                Nimm_1,
                                                                Nop_1,
                                                                al_cons([1, [Hd, al_car(Args)]], Kstk),
                                                                Vname,
                                                                Kind,
                                                                Minidx,
                                                                Nlen,
                                                                Syms
                                                            );
                                                            false -> case (Hn =:= "__xa_setq") of
                                                                true -> xa_o2_sra_rw_list(
                                                                    al_cdr(Args),
                                                                    Imm,
                                                                    Op,
                                                                    al_cons([1, [Hd, al_car(Args)]], Kstk),
                                                                    Vname,
                                                                    Kind,
                                                                    Minidx,
                                                                    Nlen,
                                                                    Syms
                                                                );
                                                                false -> xa_o2_sra_rw_list(Args, Imm, Op, al_cons([1, [Hd]], Kstk), Vname, Kind, Minidx, Nlen, Syms)
                                                            end
                                                        end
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

%% Continuation handler for `xa-o2-sra-rw-eval` rebuilding rewritten forms after scalar replacement.
xa_o2_sra_rw_cont(Val, Kstk, Vname, Kind, Minidx, Nlen, Syms) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Fk = al_car(Fr),
            case (Fk =:= 0) of
                true -> Ndone = al_cons(Val, al_nth(1, Fr)),
                Todo = al_nth(2, Fr),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_o2_sra_rw_cont(lists:reverse(Ndone), Rem, Vname, Kind, Minidx, Nlen, Syms);
                    false ->
                        xa_o2_sra_rw_eval(
                            al_car(Todo),
                            al_nth(3, Fr),
                            al_nth(4, Fr),
                            al_cons([0, Ndone, al_cdr(Todo), al_nth(3, Fr), al_nth(4, Fr)], Rem),
                            Vname,
                            Kind,
                            Minidx,
                            Nlen,
                            Syms
                        )
                end;
                false -> case (Fk =:= 1) of
                    true -> xa_o2_sra_rw_cont(xa_append_fast(al_nth(1, Fr), Val), Rem, Vname, Kind, Minidx, Nlen, Syms);
                    false -> case (Fk =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Vsym = al_nth(5, Fr),
                        Ndone_1 = al_cons([Vsym, Val], al_nth(2, Fr)),
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Cimm = al_nth(6, Fr),
                        Cop = al_nth(7, Fr),
                        Isstar = al_nth(8, Fr),
                        Bnm = al_str(xa_mac_bnd_var([Vsym, nil])),
                        Nimm = case al_truthy(Isstar) of
                            true -> xa_avl_put(Bnm, true, Cimm);
                            false -> Cimm
                        end,
                        Nop = case al_truthy(Isstar) of
                            true -> xa_avl_put(Bnm, true, Cop);
                            false -> Cop
                        end,
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true ->
                                Rbnds = lists:reverse(Ndone_1),
                                Bnames = xa_o2_let_bnd_names(Rbnds, nil),
                                Fimm = case al_truthy(Isstar) of
                                    true -> Nimm;
                                    false -> xa_sym_set_add_list(Bnames, Cimm)
                                end,
                                Fop = case al_truthy(Isstar) of
                                    true -> Nop;
                                    false -> xa_sym_set_add_list(Bnames, Cop)
                                end,
                                xa_o2_sra_rw_list(Body, Fimm, Fop, al_cons([1, [Hd, Rbnds]], Rem), Vname, Kind, Minidx, Nlen, Syms);
                            false ->
                                Bn = al_car(Btodo),
                                xa_o2_sra_rw_eval(
                                    al_nth(1, Bn),
                                    Nimm,
                                    Nop,
                                    al_cons([2, Hd, Ndone_1, al_cdr(Btodo), Body, al_car(Bn), Nimm, Nop, Isstar], Rem),
                                    Vname,
                                    Kind,
                                    Minidx,
                                    Nlen,
                                    Syms
                                )
                        end;
                        false -> case (Fk =:= 3) of
                            true -> Ndone_2 = al_cons(Val, al_nth(1, Fr)),
                            Todo_1 = al_nth(2, Fr),
                            case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                true -> xa_o2_sra_rw_cont(lists:reverse(Ndone_2), Rem, Vname, Kind, Minidx, Nlen, Syms);
                                false ->
                                    xa_o2_sra_rw_list(
                                        al_car(Todo_1),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        al_cons([3, Ndone_2, al_cdr(Todo_1), al_nth(3, Fr), al_nth(4, Fr)], Rem),
                                        Vname,
                                        Kind,
                                        Minidx,
                                        Nlen,
                                        Syms
                                    )
                            end;
                            false -> case (Fk =:= 4) of
                                true -> Ncl = al_cons(al_nth(3, Fr), Val),
                                Ndone_3 = al_cons(Ncl, al_nth(1, Fr)),
                                Todo_2 = al_nth(2, Fr),
                                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                    true -> xa_o2_sra_rw_cont(lists:reverse(Ndone_3), Rem, Vname, Kind, Minidx, Nlen, Syms);
                                    false ->
                                        Nxt = al_car(Todo_2),
                                        xa_o2_sra_rw_list(
                                            al_cdr(Nxt),
                                            al_nth(4, Fr),
                                            al_nth(5, Fr),
                                            al_cons([4, Ndone_3, al_cdr(Todo_2), al_car(Nxt), al_nth(4, Fr), al_nth(5, Fr)], Rem),
                                            Vname,
                                            Kind,
                                            Minidx,
                                            Nlen,
                                            Syms
                                        )
                                end;
                                false -> case (Fk =:= 5) of
                                    true -> xa_o2_sra_rw_clauses(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        al_cons([1, [al_nth(1, Fr), Val]], Rem),
                                        Vname,
                                        Kind,
                                        Minidx,
                                        Nlen,
                                        Syms
                                    );
                                    false -> xa_o2_sra_rw_list(
                                        al_nth(2, Fr),
                                        al_nth(3, Fr),
                                        al_nth(4, Fr),
                                        al_cons([1, ['mv-let', al_nth(1, Fr), Val]], Rem),
                                        Vname,
                                        Kind,
                                        Minidx,
                                        Nlen,
                                        Syms
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Attempts `-O2` SRA on a `cons`/`vec`/raw-struct binding: checks non-escape, allocates scalar temps, and
%% rewrites all reads.
xa_o2_try_sra(Vname, Rhs, Scope, Allb, Kept, Mset, Globs, RhsShad, BodyShad, RhsTenv, Ctxinfo) ->
    case (not al_null(xa_sb_has_p(Vname, Mset))) of
        true -> nil;
        false ->
            Sp = xa_o2_sra_rhs_spec(Rhs, RhsShad, RhsTenv, Mset, Ctxinfo),
            case (Sp =:= nil orelse Sp =:= []) of
                true -> nil;
                false ->
                    Kind = al_nth(0, Sp),
                    Minidx = al_nth(1, Sp),
                    Nlen = al_nth(2, Sp),
                    Elems = al_nth(3, Sp),
                    case al_null(xa_o2_sra_check_loop(
                        xa_o2_sra_push_check(Scope, nil, BodyShad, nil, nil),
                        Vname,
                        Kind,
                        Minidx,
                        Nlen
                    )) of
                        true -> nil;
                        false ->
                            Used = xa_o2_sra_used_init(Scope, Allb, Kept),
                            Funs = case (Ctxinfo =:= nil orelse Ctxinfo =:= []) of
                                true -> nil;
                                false -> al_nth(1, Ctxinfo)
                            end,
                            Mk = xa_o2_sra_mk_syms(Elems, 0, Used, BodyShad, Funs, Globs, nil, nil),
                            Syms = al_nth(0, Mk),
                            RevBnds = al_nth(1, Mk),
                            Rw = xa_o2_sra_rw_list(Scope, nil, BodyShad, nil, Vname, Kind, Minidx, Nlen, Syms),
                            al_cons(RevBnds, Rw)
                    end
            end
    end.

%% Wrapper invoking `xa-o2-strict-fixnum-p` inside the `-O2` AST rewriter from `ctxinfo`.
xa_o2_rw_strict_fixnum_p(Expr, Sfenv, Shad, Tenv, Mset, Ctxinfo) ->
    Curfn = al_nth(0, Ctxinfo),
    Funs = al_nth(1, Ctxinfo),
    Typtbl = al_nth(3, Ctxinfo),
    Totalset = xa_nth_safe(4, Ctxinfo),
    Globs = xa_nth_safe(7, Ctxinfo),
    Ftypes = case (Typtbl =:= nil orelse Typtbl =:= []) of
        true -> nil;
        false -> al_car(Typtbl)
    end,
    Stypes = case (Typtbl =:= nil orelse Typtbl =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Typtbl))
    end,
    Tstate = [Curfn, Ftypes, Stypes, Mset, sound, Funs],
    xa_o2_strict_fixnum_p(Expr, Sfenv, Shad, Tenv, Tstate, Totalset, Globs).

%% Evaluates sound gradual types for each element of a `(vec ...)` constructor expression.
xa_o2_rw_elem_types_loop(Xs, Tenv, Mset, Ctxinfo, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_o2_rw_elem_types_loop(
                al_cdr(Xs),
                Tenv,
                Mset,
                Ctxinfo,
                al_cons(xa_o2_rw_infer_typ(al_car(Xs), Tenv, Mset, Ctxinfo), Acc)
            )
    end.

%% Returns the list of sound element types when `rhs` is an unshadowed `(vec ...)` constructor, else nil.
xa_o2_rw_vec_elem_types(Rhs, Shad, Tenv, Mset, Ctxinfo) ->
    case ((is_list(Rhs) andalso Rhs =/= []) andalso
        is_atom(al_car(Rhs)) andalso
        (al_str(al_car(Rhs)) =:= "vec") andalso
        al_null(xa_o2_shadowed_p("vec", Shad)) andalso
        al_pairp(al_cdr(Rhs))) of
        true -> xa_o2_rw_elem_types_loop(al_cdr(Rhs), Tenv, Mset, Ctxinfo, nil);
        false -> nil
    end.

%% Extends `cvenv` across parallel `let` bindings with sound `(vec ...)` element types for unmutated, non-duplicate bindings.
xa_o2_rw_bind_let_cvenv(Rbnds, Allb, Oshad, Otenv, Ocv, Mset, Ctxinfo, Acc) ->
    case (Rbnds =:= nil orelse Rbnds =:= []) of
        true -> Acc;
        false ->
            B = al_car(Rbnds),
            Bnm = al_str(xa_mac_bnd_var(B)),
            Cv = case ((not al_null(xa_sb_has_p(Bnm, Mset))) orelse (xa_o2_bce_count_bnd(Allb, Bnm, 0) > 1)) of
                true -> nil;
                false -> xa_o2_rw_vec_elem_types(al_nth(1, B), Oshad, Otenv, Mset, Ctxinfo)
            end,
            xa_o2_rw_bind_let_cvenv(
                al_cdr(Rbnds),
                Allb,
                Oshad,
                Otenv,
                Ocv,
                Mset,
                Ctxinfo,
                xa_avl_put(Bnm, Cv, Acc)
            )
    end.

%% Extends `tenv` across parallel `let` bindings with inferred types of unmutated RHSs.
xa_o2_rw_bind_let_tenv(Rbnds, Otenv, Mset, Ctxinfo, Acc) ->
    case (Rbnds =:= nil orelse Rbnds =:= []) of
        true -> Acc;
        false ->
            B = al_car(Rbnds),
            Bnm = al_str(xa_mac_bnd_var(B)),
            Bt = case (not al_null(xa_sb_has_p(Bnm, Mset))) of
                true -> 0;
                false -> xa_o2_rw_infer_typ(al_nth(1, B), Otenv, Mset, Ctxinfo)
            end,
            xa_o2_rw_bind_let_tenv(al_cdr(Rbnds), Otenv, Mset, Ctxinfo, xa_avl_put(Bnm, Bt, Acc))
    end.

%% Extends `sfenv` across parallel `let` bindings with strict-fixnum proofs for unmutated, non-duplicate bindings.
xa_o2_rw_bind_let_sfenv(Rbnds, Allb, Oshad, Otenv, Osf, Mset, Ctxinfo, Acc) ->
    case (Rbnds =:= nil orelse Rbnds =:= []) of
        true -> Acc;
        false ->
            B = al_car(Rbnds),
            Bnm = al_str(xa_mac_bnd_var(B)),
            Ok = case ((not al_null(xa_sb_has_p(Bnm, Mset))) orelse (xa_o2_bce_count_bnd(Allb, Bnm, 0) > 1)) of
                true -> nil;
                false -> xa_o2_rw_strict_fixnum_p(al_nth(1, B), Osf, Oshad, Otenv, Mset, Ctxinfo)
            end,
            xa_o2_rw_bind_let_sfenv(
                al_cdr(Rbnds),
                Allb,
                Oshad,
                Otenv,
                Osf,
                Mset,
                Ctxinfo,
                xa_avl_put(
                    Bnm,
                    case al_truthy(Ok) of
                        true -> true;
                        false -> nil
                    end,
                    Acc
                )
            )
    end.

%% Bottom-up `-O2` optimizer for parallel `let`: tries SRA, slice sinking, copy prop, CSE, and trap-free DCE
%% per binding.
xa_o2_simplify_let_loop(Bnds, Allb, Idx, Body, Mset, Globs, Shad, Bshad, Otenv, Osf, Ctxinfo, Kept) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            Rk = lists:reverse(Kept),
            case (Rk =:= nil orelse Rk =:= []) of
                true -> xa_o2_wrap_body_exprs(Body);
                false -> ['let' | al_cons(Rk, Body)]
            end;
        false ->
            B = al_car(Bnds),
            Vname = al_str(xa_mac_bnd_var(B)),
            Rhs = al_nth(1, B),
            Keep = case al_pairp(al_car(B)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_o2_let_other_binds_p(Allb, Idx, 0, Vname)
            end,
            Sra = case al_truthy(Keep) of
                true -> nil;
                false -> xa_o2_try_sra(Vname, Rhs, Body, Allb, Kept, Mset, Globs, Shad, Bshad, Otenv, Ctxinfo)
            end,
            case (not (Sra =:= nil orelse Sra =:= [])) of
                true ->
                    xa_o2_simplify_let_loop(
                        al_cdr(Bnds),
                        Allb,
                        (Idx + 1),
                        al_cdr(Sra),
                        Mset,
                        Globs,
                        Shad,
                        Bshad,
                        Otenv,
                        Osf,
                        Ctxinfo,
                        xa_append_fast(al_car(Sra), Kept)
                    );
                false ->
                    Sl = case ((Keep =:= nil orelse Keep =:= []) andalso
                        al_truthy(xa_o2_all_trapfree_pure_rhss_p(al_cdr(Bnds), Shad))) of
                        true -> xa_o2_slice_call_p(Rhs);
                        false -> nil
                    end,
                    Rw = case ((Sl =:= nil orelse Sl =:= []) orelse
                        al_truthy(xa_o2_let_other_binds_p(Allb, Idx, 0, Vname)) orelse
                        al_truthy(xa_o2_let_other_binds_p(Allb, Idx, 0, xa_o2_imm_name(al_nth(0, Sl)))) orelse
                        al_truthy(xa_o2_let_other_binds_p(Allb, Idx, 0, xa_o2_imm_name(al_nth(1, Sl)))) orelse
                        al_truthy(xa_o2_let_other_binds_p(Allb, Idx, 0, xa_o2_imm_name(al_nth(2, Sl))))) of
                        true -> nil;
                        false -> xa_o2_try_sink_slice(Vname, Rhs, Body, Mset, Globs, Shad, Bshad)
                    end,
                    case (not (Rw =:= nil orelse Rw =:= [])) of
                        true ->
                            xa_o2_simplify_let_loop(
                                al_cdr(Bnds),
                                Allb,
                                (Idx + 1),
                                Rw,
                                Mset,
                                Globs,
                                Shad,
                                Bshad,
                                Otenv,
                                Osf,
                                Ctxinfo,
                                Kept
                            );
                        false ->
                            Cp = case (al_truthy(Keep) orelse al_truthy(xa_o2_uniq_sym_p(Rhs, Ctxinfo))) of
                                true -> nil;
                                false -> xa_o2_try_copy_prop_let(Vname, Rhs, Allb, Idx, Body, Mset, Globs, xa_sb_has_p("t", Shad), Shad)
                            end,
                            case (not (Cp =:= nil orelse Cp =:= [])) of
                                true ->
                                    xa_o2_simplify_let_loop(
                                        al_cdr(Bnds),
                                        Allb,
                                        (Idx + 1),
                                        al_cdr(Cp),
                                        Mset,
                                        Globs,
                                        Shad,
                                        Bshad,
                                        Otenv,
                                        Osf,
                                        Ctxinfo,
                                        Kept
                                    );
                                false ->
                                    Cse = case al_truthy(Keep) of
                                        true -> nil;
                                        false -> xa_o2_try_cse_in(Vname, Rhs, Body, Allb, Idx, nil, Shad, Otenv, Mset, Globs, Ctxinfo)
                                    end,
                                    case (not (Cse =:= nil orelse Cse =:= [])) of
                                        true -> xa_o2_simplify_let_loop(
                                            al_cdr(Bnds),
                                            Allb,
                                            (Idx + 1),
                                            Cse,
                                            Mset,
                                            Globs,
                                            Shad,
                                            Bshad,
                                            Otenv,
                                            Osf,
                                            Ctxinfo,
                                            al_cons(B, Kept)
                                        );
                                        false -> case ((Keep =:= nil orelse Keep =:= []) andalso
                                            al_null(xa_sb_has_p(Vname, Mset)) andalso
                                            al_truthy(xa_o2_tf_pure_in_p(Rhs, Shad, Otenv, Osf, Mset, Ctxinfo)) andalso
                                            al_null(xa_exprs_use_var_p(Body, Vname))) of
                                            true -> xa_o2_simplify_let_loop(
                                                al_cdr(Bnds),
                                                Allb,
                                                (Idx + 1),
                                                Body,
                                                Mset,
                                                Globs,
                                                Shad,
                                                Bshad,
                                                Otenv,
                                                Osf,
                                                Ctxinfo,
                                                Kept
                                            );
                                            false -> xa_o2_simplify_let_loop(
                                                al_cdr(Bnds),
                                                Allb,
                                                (Idx + 1),
                                                Body,
                                                Mset,
                                                Globs,
                                                Shad,
                                                Bshad,
                                                Otenv,
                                                Osf,
                                                Ctxinfo,
                                                al_cons(B, Kept)
                                            )
                                        end
                                    end
                            end
                    end
            end
    end.

%% Bottom-up `-O2` optimizer for `let*` (right-to-left): tries SRA, slice sinking, copy prop, CSE, and trap-free DCE.
xa_o2_simplify_letstar_loop(Rbnds, Renvs, Curbody, Kept, Mset, Globs, Ctxinfo) ->
    case (Rbnds =:= nil orelse Rbnds =:= []) of
        true ->
            case (Kept =:= nil orelse Kept =:= []) of
                true -> xa_o2_wrap_body_exprs(Curbody);
                false -> ['let*' | al_cons(Kept, Curbody)]
            end;
        false ->
            B = al_car(Rbnds),
            Env = al_car(Renvs),
            Vname = al_str(xa_mac_bnd_var(B)),
            Rhs = al_nth(1, B),
            Scope = case (Kept =:= nil orelse Kept =:= []) of
                true -> Curbody;
                false -> [['let*' | al_cons(Kept, Curbody)]]
            end,
            Shad = al_nth(0, Env),
            RhsTenv = al_nth(1, Env),
            RhsSfenv = al_nth(2, Env),
            Sra = case al_pairp(al_car(B)) of
                true -> nil;
                false -> xa_o2_try_sra(Vname, Rhs, Scope, Rbnds, Kept, Mset, Globs, Shad, Shad, RhsTenv, Ctxinfo)
            end,
            case (not (Sra =:= nil orelse Sra =:= [])) of
                true ->
                    xa_o2_simplify_letstar_loop(
                        al_cdr(Rbnds),
                        al_cdr(Renvs),
                        al_cdr(Sra),
                        lists:reverse(al_car(Sra)),
                        Mset,
                        Globs,
                        Ctxinfo
                    );
                false ->
                    Rw = case al_pairp(al_car(B)) of
                        true -> nil;
                        false -> xa_o2_try_sink_slice(Vname, Rhs, Scope, Mset, Globs, Shad, Shad)
                    end,
                    case (not (Rw =:= nil orelse Rw =:= [])) of
                        true -> xa_o2_simplify_letstar_loop(al_cdr(Rbnds), al_cdr(Renvs), Rw, nil, Mset, Globs, Ctxinfo);
                        false ->
                            Cp = case (al_pairp(al_car(B)) orelse al_truthy(xa_o2_uniq_sym_p(Rhs, Ctxinfo))) of
                                true -> nil;
                                false -> xa_o2_try_copy_prop_letstar(Vname, Rhs, Scope, Mset, Globs, xa_sb_has_p("t", Shad), Shad)
                            end,
                            case (not (Cp =:= nil orelse Cp =:= [])) of
                                true -> xa_o2_simplify_letstar_loop(al_cdr(Rbnds), al_cdr(Renvs), al_cdr(Cp), nil, Mset, Globs, Ctxinfo);
                                false ->
                                    Cse = case al_pairp(al_car(B)) of
                                        true -> nil;
                                        false -> xa_o2_try_cse_in(Vname, Rhs, Scope, Rbnds, 0, true, Shad, RhsTenv, Mset, Globs, Ctxinfo)
                                    end,
                                    case (not (Cse =:= nil orelse Cse =:= [])) of
                                        true -> case (Kept =:= nil orelse Kept =:= []) of
                                            true -> xa_o2_simplify_letstar_loop(al_cdr(Rbnds), al_cdr(Renvs), Cse, [B], Mset, Globs, Ctxinfo);
                                            false ->
                                                xa_o2_simplify_letstar_loop(
                                                    al_cdr(Rbnds),
                                                    al_cdr(Renvs),
                                                    al_cdr(al_cdr(al_car(Cse))),
                                                    al_cons(B, al_car(al_cdr(al_car(Cse)))),
                                                    Mset,
                                                    Globs,
                                                    Ctxinfo
                                                )
                                        end;
                                        false -> case (al_null(al_pairp(al_car(B))) andalso
                                            al_null(xa_sb_has_p(Vname, Mset)) andalso
                                            al_truthy(xa_o2_tf_pure_in_p(Rhs, Shad, RhsTenv, RhsSfenv, Mset, Ctxinfo)) andalso
                                            al_null(xa_exprs_use_var_p(Scope, Vname))) of
                                            true -> xa_o2_simplify_letstar_loop(al_cdr(Rbnds), al_cdr(Renvs), Curbody, Kept, Mset, Globs, Ctxinfo);
                                            false -> xa_o2_simplify_letstar_loop(
                                                al_cdr(Rbnds),
                                                al_cdr(Renvs),
                                                Curbody,
                                                al_cons(B, Kept),
                                                Mset,
                                                Globs,
                                                Ctxinfo
                                            )
                                        end
                                    end
                            end
                    end
            end
    end.

%% Dispatches `-O2` binding-level simplification for `let` vs `let*`, reusing precomputed reversed `let*` env snapshots.
xa_o2_simplify_let_with(Hd, Bnds, Rbnds, Renvs, Body, Mset, Globs, Shad, Otenv, Osf, Ctxinfo) ->
    case (al_str(Hd) =:= "let*") of
        true -> xa_o2_simplify_letstar_loop(Rbnds, Renvs, Body, nil, Mset, Globs, Ctxinfo);
        false ->
            Bshad = xa_sym_set_add_list(xa_o2_let_bnd_names(Bnds, nil), Shad),
            xa_o2_simplify_let_loop(Bnds, Bnds, 0, Body, Mset, Globs, Shad, Bshad, Otenv, Osf, Ctxinfo, nil)
    end.

%% Explicit-stack list driver for `-O2` bottom-up AST simplification and constructor expansion.
xa_o2_rw_list(Xs, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_o2_rw_cont(nil, Kstk, Mset, Globs, Ctxinfo);
        false ->
            xa_o2_rw_eval(
                al_car(Xs),
                Shad,
                Tenv,
                Sfenv,
                Cvenv,
                al_cons(al_vec([0, nil, al_cdr(Xs), Shad, Tenv, Sfenv, Cvenv]), Kstk),
                Mset,
                Globs,
                Ctxinfo
            )
    end.

%% Explicit-stack rewriter simplifying `case` clause bodies while preserving key datums.
xa_o2_rw_clauses(Cls, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_o2_rw_cont(nil, Kstk, Mset, Globs, Ctxinfo);
        false ->
            Cl0 = al_car(Cls),
            xa_o2_rw_list(
                al_cdr(Cl0),
                Shad,
                Tenv,
                Sfenv,
                Cvenv,
                al_cons(al_vec([4, nil, al_cdr(Cls), al_car(Cl0), Shad, Tenv, Sfenv, Cvenv]), Kstk),
                Mset,
                Globs,
                Ctxinfo
            )
    end.

%% Explicit-stack `-O2` rewriter evaluating `let`/`let*` RHSs and threading updated `shad`, `tenv`, `sfenv`, and `cvenv`.
xa_o2_rw_let(Hd, Args, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            xa_o2_rw_list(
                Body,
                Shad,
                Tenv,
                Sfenv,
                Cvenv,
                al_cons(al_vec([9, Hd, nil, Shad, Tenv, Sfenv, nil, nil]), Kstk),
                Mset,
                Globs,
                Ctxinfo
            );
        false ->
            B0 = al_car(Bnds),
            Isstar = (Hd =:= 'let*'),
            xa_o2_rw_eval(
                al_nth(1, B0),
                Shad,
                Tenv,
                Sfenv,
                Cvenv,
                al_cons(al_vec([
                    2,
                    Hd,
                    nil,
                    al_cdr(Bnds),
                    Body,
                    al_car(B0),
                    Shad,
                    Isstar,
                    Shad,
                    Tenv,
                    Tenv,
                    Sfenv,
                    Sfenv,
                    Cvenv,
                    Cvenv,
                    nil
                ]), Kstk),
                Mset,
                Globs,
                Ctxinfo
            )
    end.

%% Explicit-stack `-O2` rewriter simplifying every test and body expression of a `cond` form.
xa_o2_rw_cond(Hd, Args, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_o2_rw_cont([Hd], Kstk, Mset, Globs, Ctxinfo);
        false ->
            xa_o2_rw_list(
                al_car(Args),
                Shad,
                Tenv,
                Sfenv,
                Cvenv,
                al_cons(al_vec([3, nil, al_cdr(Args), Shad, Tenv, Sfenv, Cvenv]), Kstk),
                Mset,
                Globs,
                Ctxinfo
            )
    end.

%% Core explicit-stack `-O2` bottom-up AST rewriter dispatching special forms, shadowing, and simplification.
xa_o2_rw_eval(Expr, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo) ->
    case al_null((is_list(Expr) andalso Expr =/= [])) of
        true -> xa_o2_rw_cont(Expr, Kstk, Mset, Globs, Ctxinfo);
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_o2_rw_list(Expr, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo);
                false ->
                    case Hd of
                        quote -> xa_o2_rw_cont(Expr, Kstk, Mset, Globs, Ctxinfo);
                        AlCase_1 when AlCase_1 =:= 'let'; AlCase_1 =:= 'let*' -> xa_o2_rw_let(Hd, Args, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo);
                        'cond' -> xa_o2_rw_cond(Hd, Args, Shad, Tenv, Sfenv, Cvenv, Kstk, Mset, Globs, Ctxinfo);
                        'mv-let' -> xa_o2_rw_eval(
                            al_nth(1, Args),
                            Shad,
                            Tenv,
                            Sfenv,
                            Cvenv,
                            al_cons(al_vec([
                                6,
                                al_car(Args),
                                al_cdr(al_cdr(Args)),
                                xa_sym_set_add_list(al_car(Args), Shad),
                                xa_typ_env_shadow(al_car(Args), Tenv),
                                xa_o2_sfenv_shadow(al_car(Args), Sfenv),
                                xa_o2_sfenv_shadow(al_car(Args), Cvenv)
                            ]), Kstk),
                            Mset,
                            Globs,
                            Ctxinfo
                        );
                        lambda -> Nshad = xa_sym_set_add_list(al_car(Args), Shad),
                        Ntenv = xa_typ_env_shadow(al_car(Args), Tenv),
                        Nsf = xa_o2_sfenv_shadow(al_car(Args), Sfenv),
                        Ncv = xa_o2_sfenv_shadow(al_car(Args), Cvenv),
                        xa_o2_rw_list(
                            al_cdr(Args),
                            Nshad,
                            Ntenv,
                            Nsf,
                            Ncv,
                            al_cons(al_vec([1, [Hd, al_car(Args)]]), Kstk),
                            Mset,
                            Globs,
                            Ctxinfo
                        );
                        'case' -> xa_o2_rw_eval(
                            al_car(Args),
                            Shad,
                            Tenv,
                            Sfenv,
                            Cvenv,
                            al_cons(al_vec([5, Hd, al_cdr(Args), Shad, Tenv, Sfenv, Cvenv]), Kstk),
                            Mset,
                            Globs,
                            Ctxinfo
                        );
                        _ -> Hn = al_str(Hd),
                        case ((al_len(Hn) > 0) andalso (al_at(Hn, 0) =:= 95)) of
                            true -> case (Hn =:= "__xa_vec_lit") of
                                true -> xa_o2_rw_cont(Expr, Kstk, Mset, Globs, Ctxinfo);
                                false -> case (Hn =:= "__xa_setq") of
                                    true -> xa_o2_rw_list(
                                        al_cdr(Args),
                                        Shad,
                                        Tenv,
                                        Sfenv,
                                        Cvenv,
                                        al_cons(al_vec([1, [Hd, al_car(Args)]]), Kstk),
                                        Mset,
                                        Globs,
                                        Ctxinfo
                                    );
                                    false -> case ((Args =:= nil orelse Args =:= []) orelse
                                        (al_null(al_pairp(al_car(Args))) andalso
                                            (al_null(al_cdr(Args)) orelse
                                                (al_null(al_pairp(al_nth(1, Args))) andalso al_null(al_cdr(al_cdr(Args))))))) of
                                        true ->
                                            C1 = xa_o2_simplify_call(Hd, Args, Shad),
                                            Exp = case ((is_list(C1) andalso C1 =/= []) andalso (al_car(C1) =:= Hd)) of
                                                true -> xa_o2_try_expand_ctor_call(Hn, Args, Shad, Ctxinfo, Tenv, Cvenv, Mset);
                                                false -> nil
                                            end,
                                            xa_o2_rw_cont(
                                                case (Exp =:= nil orelse Exp =:= []) of
                                                    true -> C1;
                                                    false -> al_cdr(Exp)
                                                end,
                                                Kstk,
                                                Mset,
                                                Globs,
                                                Ctxinfo
                                            );
                                        false ->
                                            xa_o2_rw_list(
                                                Args,
                                                Shad,
                                                Tenv,
                                                Sfenv,
                                                Cvenv,
                                                al_cons(al_vec([8, Hd, Shad, Tenv, Cvenv]), Kstk),
                                                Mset,
                                                Globs,
                                                Ctxinfo
                                            )
                                    end
                                end
                            end;
                            false -> case ((Args =:= nil orelse Args =:= []) orelse
                                (al_null(al_pairp(al_car(Args))) andalso
                                    (al_null(al_cdr(Args)) orelse
                                        (al_null(al_pairp(al_nth(1, Args))) andalso al_null(al_cdr(al_cdr(Args))))))) of
                                true -> C1_1 = xa_o2_simplify_call(Hd, Args, Shad),
                                Exp_1 = case ((is_list(C1_1) andalso C1_1 =/= []) andalso (al_car(C1_1) =:= Hd)) of
                                    true -> xa_o2_try_expand_ctor_call(Hn, Args, Shad, Ctxinfo, Tenv, Cvenv, Mset);
                                    false -> nil
                                end,
                                xa_o2_rw_cont(
                                    case (Exp_1 =:= nil orelse Exp_1 =:= []) of
                                        true -> C1_1;
                                        false -> al_cdr(Exp_1)
                                    end,
                                    Kstk,
                                    Mset,
                                    Globs,
                                    Ctxinfo
                                );
                                false -> xa_o2_rw_list(
                                    Args,
                                    Shad,
                                    Tenv,
                                    Sfenv,
                                    Cvenv,
                                    al_cons(al_vec([8, Hd, Shad, Tenv, Cvenv]), Kstk),
                                    Mset,
                                    Globs,
                                    Ctxinfo
                                )
                            end
                        end
                    end
            end
    end.

%% Continuation handler for `xa-o2-rw-eval` applying call simplification, ctor expansion, `let`/`mv-let`/`case` folding.
xa_o2_rw_cont(Val, Kstk, Mset, Globs, Ctxinfo) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_at(Fr, 0),
            case Kind of
                0 -> Ndone = al_cons(Val, al_at(Fr, 1)),
                Todo = al_at(Fr, 2),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_o2_rw_cont(lists:reverse(Ndone), Rem, Mset, Globs, Ctxinfo);
                    false ->
                        xa_o2_rw_eval(
                            al_car(Todo),
                            al_at(Fr, 3),
                            al_at(Fr, 4),
                            al_at(Fr, 5),
                            al_at(Fr, 6),
                            al_cons(al_vec([0, Ndone, al_cdr(Todo), al_at(Fr, 3), al_at(Fr, 4), al_at(Fr, 5), al_at(Fr, 6)]), Rem),
                            Mset,
                            Globs,
                            Ctxinfo
                        )
                end;
                1 -> xa_o2_rw_cont(xa_append_fast(al_at(Fr, 1), Val), Rem, Mset, Globs, Ctxinfo);
                2 -> Hd = al_at(Fr, 1),
                Vsym = al_at(Fr, 5),
                Ndone_1 = al_cons([Vsym, Val], al_at(Fr, 2)),
                Btodo = al_at(Fr, 3),
                Body = al_at(Fr, 4),
                Cshad = al_at(Fr, 6),
                Isstar = al_at(Fr, 7),
                Oshad = al_at(Fr, 8),
                Ctenv = al_at(Fr, 9),
                Otenv = al_at(Fr, 10),
                Csf = al_at(Fr, 11),
                Osf = al_at(Fr, 12),
                Ccv = al_at(Fr, 13),
                Ocv = al_at(Fr, 14),
                Renvs = al_at(Fr, 15),
                Nrenvs = case al_truthy(Isstar) of
                    true -> al_cons([Cshad, Ctenv, Csf], Renvs);
                    false -> Renvs
                end,
                Bnm = case al_truthy(Isstar) of
                    true -> al_str(xa_mac_bnd_var([Vsym, nil]));
                    false -> nil
                end,
                Inm = case al_truthy(Isstar) of true -> (not al_null(xa_sb_has_p(Bnm, Mset))); false -> nil end,
                Nshad = case al_truthy(Isstar) of
                    true -> xa_avl_put(Bnm, true, Cshad);
                    false -> Cshad
                end,
                Ntenv = case al_truthy(Isstar) of
                    true ->
                        xa_avl_put(
                            Bnm,
                            case al_truthy(Inm) of
                                true -> 0;
                                false -> xa_o2_rw_infer_typ(Val, Ctenv, Mset, Ctxinfo)
                            end,
                            Ctenv
                        );
                    false -> Ctenv
                end,
                Nsf = case al_truthy(Isstar) of
                    true ->
                        xa_avl_put(
                            Bnm,
                            case ((Inm =:= nil orelse Inm =:= []) andalso
                                al_truthy(xa_o2_rw_strict_fixnum_p(Val, Csf, Cshad, Ctenv, Mset, Ctxinfo))) of
                                true -> true;
                                false -> nil
                            end,
                            Csf
                        );
                    false -> Csf
                end,
                Ncv = case al_truthy(Isstar) of
                    true ->
                        xa_avl_put(
                            Bnm,
                            case al_truthy(Inm) of
                                true -> nil;
                                false -> xa_o2_rw_vec_elem_types(Val, Cshad, Ctenv, Mset, Ctxinfo)
                            end,
                            Ccv
                        );
                    false -> Ccv
                end,
                case (Btodo =:= nil orelse Btodo =:= []) of
                    true ->
                        Rbnds = case al_truthy(Isstar) of
                            true -> nil;
                            false -> lists:reverse(Ndone_1)
                        end,
                        Fshad = case al_truthy(Isstar) of
                            true -> Nshad;
                            false -> xa_sym_set_add_list(xa_o2_let_bnd_names(Rbnds, nil), Cshad)
                        end,
                        Ftenv = case al_truthy(Isstar) of
                            true -> Ntenv;
                            false -> xa_o2_rw_bind_let_tenv(Rbnds, Otenv, Mset, Ctxinfo, Otenv)
                        end,
                        Fsf = case al_truthy(Isstar) of
                            true -> Nsf;
                            false -> xa_o2_rw_bind_let_sfenv(Rbnds, Rbnds, Oshad, Otenv, Osf, Mset, Ctxinfo, Osf)
                        end,
                        Fcv = case al_truthy(Isstar) of
                            true -> Ncv;
                            false -> xa_o2_rw_bind_let_cvenv(Rbnds, Rbnds, Oshad, Otenv, Ocv, Mset, Ctxinfo, Ocv)
                        end,
                        xa_o2_rw_list(
                            Body,
                            Fshad,
                            Ftenv,
                            Fsf,
                            Fcv,
                            al_cons(al_vec([9, Hd, Rbnds, Oshad, Otenv, Osf, Ndone_1, Nrenvs]), Rem),
                            Mset,
                            Globs,
                            Ctxinfo
                        );
                    false ->
                        Bn = al_car(Btodo),
                        xa_o2_rw_eval(
                            al_nth(1, Bn),
                            Nshad,
                            Ntenv,
                            Nsf,
                            Ncv,
                            al_cons(al_vec([
                                2,
                                Hd,
                                Ndone_1,
                                al_cdr(Btodo),
                                Body,
                                al_car(Bn),
                                Nshad,
                                Isstar,
                                Oshad,
                                Ntenv,
                                Otenv,
                                Nsf,
                                Osf,
                                Ncv,
                                Ocv,
                                Nrenvs
                            ]), Rem),
                            Mset,
                            Globs,
                            Ctxinfo
                        )
                end;
                3 -> Ndone_2 = al_cons(Val, al_at(Fr, 1)),
                Todo_1 = al_at(Fr, 2),
                case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                    true -> xa_o2_rw_cont(al_cons('cond', lists:reverse(Ndone_2)), Rem, Mset, Globs, Ctxinfo);
                    false ->
                        xa_o2_rw_list(
                            al_car(Todo_1),
                            al_at(Fr, 3),
                            al_at(Fr, 4),
                            al_at(Fr, 5),
                            al_at(Fr, 6),
                            al_cons(al_vec([3, Ndone_2, al_cdr(Todo_1), al_at(Fr, 3), al_at(Fr, 4), al_at(Fr, 5), al_at(Fr, 6)]), Rem),
                            Mset,
                            Globs,
                            Ctxinfo
                        )
                end;
                4 -> Ncl = al_cons(al_at(Fr, 3), Val),
                Ndone_3 = al_cons(Ncl, al_at(Fr, 1)),
                Todo_2 = al_at(Fr, 2),
                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                    true -> xa_o2_rw_cont(lists:reverse(Ndone_3), Rem, Mset, Globs, Ctxinfo);
                    false ->
                        Nxt = al_car(Todo_2),
                        xa_o2_rw_list(
                            al_cdr(Nxt),
                            al_at(Fr, 4),
                            al_at(Fr, 5),
                            al_at(Fr, 6),
                            al_at(Fr, 7),
                            al_cons(al_vec([
                                4,
                                Ndone_3,
                                al_cdr(Todo_2),
                                al_car(Nxt),
                                al_at(Fr, 4),
                                al_at(Fr, 5),
                                al_at(Fr, 6),
                                al_at(Fr, 7)
                            ]), Rem),
                            Mset,
                            Globs,
                            Ctxinfo
                        )
                end;
                5 -> xa_o2_rw_clauses(
                    al_at(Fr, 2),
                    al_at(Fr, 3),
                    al_at(Fr, 4),
                    al_at(Fr, 5),
                    al_at(Fr, 6),
                    al_cons(al_vec([10, al_at(Fr, 1), Val, al_at(Fr, 3)]), Rem),
                    Mset,
                    Globs,
                    Ctxinfo
                );
                6 -> xa_o2_rw_list(
                    al_at(Fr, 2),
                    al_at(Fr, 3),
                    al_at(Fr, 4),
                    al_at(Fr, 5),
                    al_at(Fr, 6),
                    al_cons(al_vec([7, al_at(Fr, 1), Val]), Rem),
                    Mset,
                    Globs,
                    Ctxinfo
                );
                7 -> xa_o2_rw_cont(xa_o2_simplify_mvlet(al_at(Fr, 1), al_at(Fr, 2), Val), Rem, Mset, Globs, Ctxinfo);
                8 -> Hd_1 = al_at(Fr, 1),
                Shad = al_at(Fr, 2),
                C1 = xa_o2_simplify_call(Hd_1, Val, Shad),
                Exp = case ((is_list(C1) andalso C1 =/= []) andalso (al_car(C1) =:= Hd_1)) of
                    true -> xa_o2_try_expand_ctor_call(al_str(Hd_1), Val, Shad, Ctxinfo, al_at(Fr, 3), al_at(Fr, 4), Mset);
                    false -> nil
                end,
                xa_o2_rw_cont(
                    case (Exp =:= nil orelse Exp =:= []) of
                        true -> C1;
                        false -> al_cdr(Exp)
                    end,
                    Rem,
                    Mset,
                    Globs,
                    Ctxinfo
                );
                9 -> xa_o2_rw_cont(
                    xa_o2_simplify_let_with(
                        al_at(Fr, 1),
                        al_at(Fr, 2),
                        al_at(Fr, 6),
                        al_at(Fr, 7),
                        Val,
                        Mset,
                        Globs,
                        al_at(Fr, 3),
                        al_at(Fr, 4),
                        al_at(Fr, 5),
                        Ctxinfo
                    ),
                    Rem,
                    Mset,
                    Globs,
                    Ctxinfo
                );
                _ -> xa_o2_rw_cont(
                    xa_o2_simplify_case(al_at(Fr, 1), al_at(Fr, 2), Val, al_at(Fr, 3)),
                    Rem,
                    Mset,
                    Globs,
                    Ctxinfo
                )
            end
    end.

%% Looks up a symbol's 0-based positional index in a constructor/accessor parameter list.
xa_o2_ctor_param_idx(S, Params, Idx) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> nil;
        false -> case (al_str(S) =:= al_str(al_car(Params))) of
            true -> Idx;
            false -> xa_o2_ctor_param_idx(S, al_cdr(Params), (Idx + 1))
        end
    end.

%% Explicit-stack parameter-to-argument substitution used when inlining generated struct/ADT constructors
%% and predicates.
xa_o2_ctor_subst_eval(Expr, Params, Args, Kstk) ->
    case is_atom(Expr) of
        true -> Pi = xa_o2_ctor_param_idx(Expr, Params, 0),
        xa_o2_ctor_subst_cont(
            case (Pi =:= nil orelse Pi =:= []) of
                true -> Expr;
                false -> al_nth(Pi, Args)
            end,
            Kstk,
            Params,
            Args
        );
        false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
            true -> xa_o2_ctor_subst_cont(Expr, Kstk, Params, Args);
            false -> Hd = al_car(Expr),
            case (is_atom(Hd) andalso ((al_str(Hd) =:= "quote") orelse (al_str(Hd) =:= "__xa_vec_lit"))) of
                true -> xa_o2_ctor_subst_cont(Expr, Kstk, Params, Args);
                false -> xa_o2_ctor_subst_list(Expr, Kstk, Params, Args)
            end
        end
    end.

%% Explicit-stack list helper substituting constructor parameters across subexpressions.
xa_o2_ctor_subst_list(Xs, Kstk, Params, Args) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_o2_ctor_subst_cont(nil, Kstk, Params, Args);
        false -> xa_o2_ctor_subst_eval(al_car(Xs), Params, Args, al_cons([nil, al_cdr(Xs)], Kstk))
    end.

%% Continuation step of `xa-o2-ctor-subst-eval` rebuilding substituted lists.
xa_o2_ctor_subst_cont(Val, Kstk, Params, Args) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Ndone = al_cons(Val, al_car(Fr)),
            Todo = al_nth(1, Fr),
            case (Todo =:= nil orelse Todo =:= []) of
                true -> xa_o2_ctor_subst_cont(lists:reverse(Ndone), Rem, Params, Args);
                false -> xa_o2_ctor_subst_eval(al_car(Todo), Params, Args, al_cons([Ndone, al_cdr(Todo)], Rem))
            end
    end.

%% Recognizes a 1-arg `(quote sym)` expression (struct tag marker).
xa_o2_quoted_sym_p(E) ->
    ((is_list(E) andalso E =/= []) andalso
        is_atom(al_car(E)) andalso
        (al_str(al_car(E)) =:= "quote") andalso
        al_pairp(al_cdr(E)) andalso
        al_null(al_cdr(al_cdr(E))) andalso
        is_atom(al_nth(1, E))).

%% Recognizes a unary call `(fnm pname)` inside generated struct/ADT predicate and accessor bodies.
xa_o2_var_call1_p(E, Fnm, Pname) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case is_atom(al_car(E)) of
                true ->
                    case (al_str(al_car(E)) =:= Fnm) of
                        true ->
                            case al_pairp(al_cdr(E)) of
                                true ->
                                    case al_null(al_cdr(al_cdr(E))) of true -> xa_o2_is_var_p(al_nth(1, E), Pname); false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Recognizes `(vec-ref pname 0)` reading the discriminant tag slot inside generated predicate/accessor bodies.
xa_o2_vec_ref0_p(E, Pname) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case is_atom(al_car(E)) of
                true ->
                    case (al_str(al_car(E)) =:= "vec-ref") of
                        true ->
                            case (xa_list_len(al_cdr(E)) =:= 2) of
                                true ->
                                    case al_truthy(xa_o2_is_var_p(al_nth(1, E), Pname)) of
                                        true ->
                                            (al_nth(2, E) =:= 0);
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

%% Verifies a struct/ADT constructor body passes tag slot 0 followed by formal parameters in exact order.
xa_o2_ctor_direct_elems_p(Xs, Params, Idx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> (Params =:= nil orelse Params =:= []);
        false ->
            X = al_car(Xs),
            case ((Idx =:= 0) andalso (is_number(X) orelse al_truthy(xa_o2_quoted_sym_p(X)))) of
                true -> xa_o2_ctor_direct_elems_p(al_cdr(Xs), Params, (Idx + 1));
                false -> case ((is_list(Params) andalso Params =/= []) andalso
                    is_atom(X) andalso
                    (al_str(X) =:= al_str(al_car(Params)))) of
                    true -> xa_o2_ctor_direct_elems_p(al_cdr(Xs), al_cdr(Params), (Idx + 1));
                    false -> nil
                end
            end
    end.

%% Verifies a call-site argument statically matches a constructor/accessor parameter's exact gradual type
%% before inlining.
xa_o2_ctor_arg_match_p(Arg, Pt, Tenv, Mset, Curfn, Ftypes, Stypes, Funs) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> true;
        false ->
            Atyp = xa_typ_eval(Arg, Tenv, nil, [Curfn, Ftypes, Stypes, Mset, sound, Funs]),
            (Atyp =:= Pt)
    end.

%% Verifies every call argument satisfies `xa-o2-ctor-arg-match-p` so inlining skips no required parameter type check.
xa_o2_ctor_args_ok_p(Args, Ptypes, Tenv, Mset, Curfn, Ftypes, Stypes, Funs) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false ->
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            case al_truthy(xa_o2_ctor_arg_match_p(al_car(Args), Pt, Tenv, Mset, Curfn, Ftypes, Stypes, Funs)) of
                true -> xa_o2_ctor_args_ok_p(al_cdr(Args), Rpt, Tenv, Mset, Curfn, Ftypes, Stypes, Funs);
                false -> nil
            end
    end.

%% Checks that every builtin/special name required by an inlined body is unshadowed at the call site.
xa_o2_ctor_all_syms_unshad_p(Names, Shad) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> case al_truthy(xa_o2_shadowed_p(al_car(Names), Shad)) of
            true -> nil;
            false -> xa_o2_ctor_all_syms_unshad_p(al_cdr(Names), Shad)
        end
    end.

%% Checks that names are unshadowed in both `shad` and `tenv` before hygiene-sensitive constructor/predicate expansion.
xa_o2_ctor_syms_unshad_tenv_p(Names, Shad, Tenv) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> case (al_truthy(xa_o2_shadowed_p(al_car(Names), Shad)) orelse
            (not al_null(xa_sb_has_p(al_car(Names), Tenv)))) of
            true -> nil;
            false -> xa_o2_ctor_syms_unshad_tenv_p(al_cdr(Names), Shad, Tenv)
        end
    end.

%% Ensures none of the callee's own parameter names shadow the primitive ops used in its body.
xa_o2_ctor_no_param_collide_p(Names, Params) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> case (not al_null(xa_o2_ctor_param_idx(al_sym(al_car(Names)), Params, 0))) of
            true -> nil;
            false -> xa_o2_ctor_no_param_collide_p(al_cdr(Names), Params)
        end
    end.

%% Verifies all free symbols and required ops in a constructor/accessor/predicate body are unshadowed at the call site.
xa_o2_ctor_body_hygienic_p(B0, Params, Ops, Shad, Tenv) ->
    Bnd = xa_sym_set_add_list(Params, nil),
    Frees = al_cdr(xa_free_vars_loop([al_cons(B0, Bnd)], Shad, nil, nil)),
    case al_truthy(xa_o2_ctor_no_param_collide_p(Ops, Params)) of
        true ->
            case al_truthy(xa_o2_ctor_syms_unshad_tenv_p(Ops, Shad, Tenv)) of
                true ->
                    xa_o2_ctor_syms_unshad_tenv_p(Frees, Shad, Tenv);
                false -> nil
            end;
        false -> nil
    end.

%% Recognizes the `(and (fx= (vec-len x) k) (eq (vec-ref x 0) tag))` shape generated for struct/ADT predicates.
xa_o2_pred_tail_match_p(E, Pname, Numonly) ->
    case (al_null((is_list(E) andalso E =/= [])) orelse
        al_null(is_atom(al_car(E))) orelse
        (not (al_str(al_car(E)) =:= "and"))) of
        true -> nil;
        false ->
            Ea = al_cdr(E),
            case (xa_list_len(Ea) =:= 2) of
                true ->
                    begin
                        C1 = al_nth(0, Ea),
                        C2 = al_nth(1, Ea),
                        case (is_list(C1) andalso C1 =/= []) of
                            true ->
                                case is_atom(al_car(C1)) of
                                    true ->
                                        case (al_str(al_car(C1)) =:= "fx=") of
                                            true ->
                                                case (xa_list_len(al_cdr(C1)) =:= 2) of
                                                    true ->
                                                        case al_truthy(xa_o2_var_call1_p(al_nth(1, C1), "vec-len", Pname)) of
                                                            true ->
                                                                case is_number(al_nth(2, C1)) of
                                                                    true ->
                                                                        case (al_nth(2, C1) >= 1) of
                                                                            true ->
                                                                                case (is_list(C2) andalso C2 =/= []) of
                                                                                    true ->
                                                                                        case is_atom(al_car(C2)) of
                                                                                            true ->
                                                                                                case (al_str(al_car(C2)) =:= "eq") of
                                                                                                    true ->
                                                                                                        case (xa_list_len(al_cdr(C2)) =:= 2) of
                                                                                                            true ->
                                                                                                                case al_truthy(xa_o2_vec_ref0_p(al_nth(1, C2), Pname)) of
                                                                                                                    true ->
                                                                                                                        case al_truthy(Numonly) of
                                                                                                                            true -> is_number(al_nth(2, C2));
                                                                                                                            false -> xa_o2_quoted_sym_p(al_nth(2, C2))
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
                        end
                    end;
                false -> nil
            end
    end.

%% Recognizes the tag-and-length-checked `if` shape generated for ADT variant field accessors.
xa_o2_adt_acc_body_p(B0, Pname, Shad) ->
    case (al_null((is_list(B0) andalso B0 =/= [])) orelse
        al_null(is_atom(al_car(B0))) orelse
        (not (al_str(al_car(B0)) =:= "if"))) of
        true -> nil;
        false ->
            Args = al_cdr(B0),
            case ((not (xa_list_len(Args) =:= 3)) orelse
                al_null(xa_o2_ctor_all_syms_unshad_p(["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"], Shad))) of
                true -> nil;
                false ->
                    Tst = al_nth(0, Args),
                    Thn = al_nth(1, Args),
                    Els = al_nth(2, Args),
                    Eh = case ((is_list(Els) andalso Els =/= []) andalso is_atom(al_car(Els))) of
                        true -> al_str(al_car(Els));
                        false -> ""
                    end,
                    case (is_list(Tst) andalso Tst =/= []) of
                        true ->
                            case is_atom(al_car(Tst)) of
                                true ->
                                    case (al_str(al_car(Tst)) =:= "and") of
                                        true ->
                                            case (xa_list_len(al_cdr(Tst)) =:= 2) of
                                                true ->
                                                    case al_truthy(xa_o2_var_call1_p(al_nth(1, Tst), "vecp", Pname)) of
                                                        true ->
                                                            case al_truthy(xa_o2_pred_tail_match_p(al_nth(2, Tst), Pname, true)) of
                                                                true ->
                                                                    case (is_list(Thn) andalso Thn =/= []) of
                                                                        true ->
                                                                            case is_atom(al_car(Thn)) of
                                                                                true ->
                                                                                    case (al_str(al_car(Thn)) =:= "vec-ref") of
                                                                                        true ->
                                                                                            case (xa_list_len(al_cdr(Thn)) =:= 2) of
                                                                                                true ->
                                                                                                    case al_truthy(xa_o2_is_var_p(al_nth(1, Thn), Pname)) of
                                                                                                        true ->
                                                                                                            (is_number(al_nth(2, Thn)) andalso
                                                                                                                (al_nth(2, Thn) >= 1) andalso
                                                                                                                ((Eh =:= "__xa_b_error") orelse
                                                                                                                    ((Eh =:= "error") andalso al_null(xa_o2_shadowed_p("error", Shad)))) andalso
                                                                                                                (xa_list_len(al_cdr(Els)) =:= 1) andalso
                                                                                                                is_list(al_nth(1, Els)) andalso
                                                                                                                (al_len(al_nth(1, Els)) >= 27) andalso
                                                                                                                (al_sub(al_nth(1, Els), 0, 27) =:= "ADT accessor tag mismatch: "));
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
                    end
            end
    end.

%% Recognizes generated struct (`__xa_raw_*_struct_p` or `and`) and ADT variant (`if`) predicate bodies eligible for AST-level inlining.
xa_o2_pred_body_p(B0, Pname, Shad) ->
    case (al_null((is_list(B0) andalso B0 =/= [])) orelse al_null(is_atom(al_car(B0)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(B0)),
            case ((Hn =:= "__xa_raw_f64_struct_p") orelse (Hn =:= "__xa_raw_i64_struct_p")) of
                true -> case (xa_list_len(al_cdr(B0)) =:= 3) of
                    true ->
                        case al_truthy(xa_o2_is_var_p(al_nth(1, B0), Pname)) of
                            true ->
                                case is_number(al_nth(2, B0)) of
                                    true ->
                                        case (al_nth(2, B0) >= 1) of true -> xa_o2_quoted_sym_p(al_nth(3, B0)); false -> nil end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> case al_null(xa_o2_ctor_all_syms_unshad_p(["and", "if", "vecp", "fx=", "vec-len", "eq", "vec-ref"], Shad)) of
                    true -> nil;
                    false -> case (Hn =:= "and") of
                        true -> case (xa_list_len(al_cdr(B0)) =:= 2) of
                            true ->
                                case (al_truthy(xa_o2_var_call1_p(al_nth(1, B0), "__xa_plain_vec_p", Pname)) orelse
                                    al_truthy(xa_o2_var_call1_p(al_nth(1, B0), "vecp", Pname))) of
                                    true ->
                                        xa_o2_pred_tail_match_p(al_nth(2, B0), Pname, nil);
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> case (Hn =:= "if") of
                            true -> case (xa_list_len(al_cdr(B0)) =:= 3) of
                                true ->
                                    case al_truthy(xa_o2_var_call1_p(al_nth(1, B0), "vecp", Pname)) of
                                        true ->
                                            case al_null(al_nth(3, B0)) of
                                                true ->
                                                    begin
                                                        Sub = al_nth(2, B0),
                                                        case (is_list(Sub) andalso Sub =/= []) of
                                                            true ->
                                                                case is_atom(al_car(Sub)) of
                                                                    true ->
                                                                        case (al_str(al_car(Sub)) =:= "if") of
                                                                            true ->
                                                                                case (xa_list_len(al_cdr(Sub)) =:= 3) of
                                                                                    true ->
                                                                                        case al_null(al_nth(3, Sub)) of
                                                                                            true ->
                                                                                                begin
                                                                                                    C1 = al_nth(1, Sub),
                                                                                                    C2 = al_nth(2, Sub),
                                                                                                    case (is_list(C1) andalso C1 =/= []) of
                                                                                                        true ->
                                                                                                            case is_atom(al_car(C1)) of
                                                                                                                true ->
                                                                                                                    case (al_str(al_car(C1)) =:= "fx=") of
                                                                                                                        true ->
                                                                                                                            case (xa_list_len(al_cdr(C1)) =:= 2) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_o2_var_call1_p(al_nth(1, C1), "vec-len", Pname)) of
                                                                                                                                        true ->
                                                                                                                                            case is_number(al_nth(2, C1)) of
                                                                                                                                                true ->
                                                                                                                                                    case (al_nth(2, C1) >= 1) of
                                                                                                                                                        true ->
                                                                                                                                                            case (is_list(C2) andalso C2 =/= []) of
                                                                                                                                                                true ->
                                                                                                                                                                    case is_atom(al_car(C2)) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (al_str(al_car(C2)) =:= "eq") of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (xa_list_len(al_cdr(C2)) =:= 2) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xa_o2_vec_ref0_p(al_nth(1, C2), Pname)) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    is_number(al_nth(2, C2));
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
                        end
                    end
                end
            end
    end.

%% Checks that an argument is an unmutated local variable so expanding a predicate/accessor evaluates it
%% without side effects.
xa_o2_ctor_local_immut_sym_p(A, Tenv, Mset) ->
    (is_atom(A) andalso
        (not al_null(xa_sb_has_p(al_str(A), Tenv))) andalso
        al_null(xa_sb_has_p(al_str(A), Mset))).

%% Confirms an expanded constructor/accessor expression statically preserves its declared return type
%% under sound type evaluation (never trusting unchecked boxed-struct fields).
xa_o2_ctor_ret_ok_p(Hn, Bh, B0, Params, Ptypes, Rtype, Ftypes, Stypes, Funs) ->
    case ((Rtype =:= nil orelse Rtype =:= []) orelse (Rtype =:= 0) orelse (Rtype =:= "bool")) of
        true -> true;
        false -> case (Bh =:= "vec-ref") of
            true -> nil;
            false -> case ((Bh =:= "__xa_raw_i64_ref") andalso (Rtype =:= 1)) of
                true -> xa_typ_stypes_has_ri64_ref_p(Hn, [B0], Stypes);
                false -> Cenv = xa_typ_env_bind_params(Params, Ptypes, nil),
                (xa_typ_eval(B0, Cenv, nil, [Hn, Ftypes, Stypes, nil, sound, Funs]) =:= Rtype)
            end
        end
    end.

%% Checks whether an accessor's field at `idx` is statically proven to satisfy its declared return type
%% `rtype`, via a trivial return type, an unmutated local constructed via `(vec ...)`, or a direct `(vec ...)`.
xa_o2_ctor_field_proven_p(Arg, Idx, Rtype, Shad, Tenv, Cvenv, Mset, Curfn, Ftypes, Stypes, Funs) ->
    case ((Rtype =:= nil orelse Rtype =:= []) orelse (Rtype =:= 0) orelse (Rtype =:= "bool")) of
        true -> true;
        false -> case is_atom(Arg) of
            true -> case (not al_null(xa_sb_has_p(al_str(Arg), Mset))) of
                true -> nil;
                false ->
                    Ets = xa_sb_get_val(al_str(Arg), Cvenv),
                    ((not (Ets =:= nil orelse Ets =:= [])) andalso
                        (Idx >= 0) andalso
                        (Idx < xa_list_len(Ets)) andalso
                        (al_nth(Idx, Ets) =:= Rtype))
            end;
            false -> case ((is_list(Arg) andalso Arg =/= []) andalso
                is_atom(al_car(Arg)) andalso
                (al_str(al_car(Arg)) =:= "vec") andalso
                al_null(xa_o2_shadowed_p("vec", Shad))) of
                true -> Elems = al_cdr(Arg),
                ((Idx >= 0) andalso
                    (Idx < xa_list_len(Elems)) andalso
                    (xa_typ_eval(al_nth(Idx, Elems), Tenv, nil, [Curfn, Ftypes, Stypes, Mset, sound, Funs]) =:= Rtype));
                false -> nil
            end
        end
    end.

%% Hygienically expands direct calls to generated struct/ADT constructors, accessors, and predicates so
%% `-O2` SRA/CSE can optimize them without dropping required field return guards on forged boxed structs/ADTs.
xa_o2_try_expand_ctor_call(Hn, Args, Shad, Ctxinfo, Tenv, Cvenv, Mset) ->
    Curfn = al_nth(0, Ctxinfo),
    Funs = al_nth(1, Ctxinfo),
    Tfn = al_nth(2, Ctxinfo),
    Typtbl = al_nth(3, Ctxinfo),
    case ((Typtbl =:= nil orelse Typtbl =:= []) orelse
        (Hn =:= Curfn) orelse
        (not al_null(xa_o2_shadowed_p(Hn, Shad))) orelse
        (not al_null(xa_builtin_info(Hn))) orelse
        al_truthy(xa_trace_matches_p(Tfn, Hn))) of
        true -> nil;
        false ->
            Frec = xa_sb_get_val(Hn, Funs),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> nil;
                false ->
                    Arity = al_nth(1, Frec),
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    case ((Body =:= nil orelse Body =:= []) orelse
                        (not al_null(al_cdr(Body))) orelse
                        (not (xa_list_len(Args) =:= Arity))) of
                        true -> nil;
                        false ->
                            B0 = al_car(Body),
                            case (al_null((is_list(B0) andalso B0 =/= [])) orelse al_null(is_atom(al_car(B0)))) of
                                true -> nil;
                                false ->
                                    Bh = al_str(al_car(B0)),
                                    Ftypes = al_car(Typtbl),
                                    Stypes = al_car(al_cdr(Typtbl)),
                                    Fthit = xa_sb_get_val(Hn, Ftypes),
                                    Ptypes = case (Fthit =:= nil orelse Fthit =:= []) of
                                        true -> nil;
                                        false -> al_car(Fthit)
                                    end,
                                    Rtype = case (Fthit =:= nil orelse Fthit =:= []) of
                                        true -> 0;
                                        false -> al_cdr(Fthit)
                                    end,
                                    case (((Bh =:= "vec") orelse
                                            (Bh =:= "__xa_raw_f64_struct") orelse
                                            ((Bh =:= "__xa_raw_i64_struct") andalso
                                                al_truthy(xa_typ_stypes_has_ri64_ctor_p(Hn, Body, Stypes)))) andalso
                                        (not (Fthit =:= nil orelse Fthit =:= [])) andalso
                                        (xa_list_len(Ptypes) =:= Arity) andalso
                                        al_truthy(xa_o2_ctor_direct_elems_p(al_cdr(B0), Params, 0)) andalso
                                        al_truthy(xa_o2_ctor_body_hygienic_p(B0, Params, [Bh], Shad, Tenv)) andalso
                                        al_truthy(xa_o2_ctor_args_ok_p(Args, Ptypes, Tenv, Mset, Curfn, Ftypes, Stypes, Funs)) andalso
                                        al_truthy(xa_o2_ctor_ret_ok_p(Hn, Bh, B0, Params, Ptypes, Rtype, Ftypes, Stypes, Funs))) of
                                        true -> al_cons(expanded, xa_o2_ctor_subst_eval(B0, Params, Args, nil));
                                        false -> case ((Arity =:= 1) andalso
                                            (not (Fthit =:= nil orelse Fthit =:= [])) andalso
                                            (xa_list_len(Ptypes) =:= 1) andalso
                                            al_truthy(xa_o2_ctor_local_immut_sym_p(al_car(Args), Tenv, Mset)) andalso
                                            al_truthy(xa_o2_adt_acc_body_p(B0, al_str(al_car(Params)), Shad)) andalso
                                            al_truthy(xa_o2_ctor_body_hygienic_p(
                                                B0,
                                                Params,
                                                case (al_str(al_car(al_nth(3, B0))) =:= "__xa_b_error") of
                                                    true -> ["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref"];
                                                    false -> ["if", "and", "vecp", "fx=", "vec-len", "eq", "vec-ref", "error"]
                                                end,
                                                Shad,
                                                Tenv
                                            )) andalso
                                            al_truthy(xa_o2_ctor_arg_match_p(al_car(Args), al_car(Ptypes), Tenv, Mset, Curfn, Ftypes, Stypes, Funs)) andalso
                                            al_truthy(xa_o2_ctor_field_proven_p(
                                                al_car(Args),
                                                al_nth(2, al_nth(2, B0)),
                                                Rtype,
                                                Shad,
                                                Tenv,
                                                Cvenv,
                                                Mset,
                                                Curfn,
                                                Ftypes,
                                                Stypes,
                                                Funs
                                            ))) of
                                            true -> al_cons(expanded, xa_o2_ctor_subst_eval(B0, Params, Args, nil));
                                            false -> case ((Arity =:= 1) andalso
                                                (not (Fthit =:= nil orelse Fthit =:= [])) andalso
                                                (xa_list_len(Ptypes) =:= 1) andalso
                                                (xa_list_len(al_cdr(B0)) =:= 2) andalso
                                                ((Bh =:= "vec-ref") orelse (Bh =:= "__xa_raw_f64_ref") orelse (Bh =:= "__xa_raw_i64_ref")) andalso
                                                al_truthy(xa_o2_is_var_p(al_nth(1, B0), al_str(al_car(Params)))) andalso
                                                is_number(al_nth(2, B0)) andalso
                                                (al_nth(2, B0) >= 1) andalso
                                                al_truthy(xa_o2_ctor_body_hygienic_p(B0, Params, [Bh], Shad, Tenv)) andalso
                                                al_truthy(xa_o2_ctor_arg_match_p(al_car(Args), al_car(Ptypes), Tenv, Mset, Curfn, Ftypes, Stypes, Funs)) andalso
                                                (al_truthy(xa_o2_ctor_ret_ok_p(Hn, Bh, B0, Params, Ptypes, Rtype, Ftypes, Stypes, Funs)) orelse
                                                    ((Bh =:= "vec-ref") andalso
                                                        al_truthy(xa_o2_ctor_field_proven_p(
                                                            al_car(Args),
                                                            al_nth(2, B0),
                                                            Rtype,
                                                            Shad,
                                                            Tenv,
                                                            Cvenv,
                                                            Mset,
                                                            Curfn,
                                                            Ftypes,
                                                            Stypes,
                                                            Funs
                                                        ))))) of
                                                true -> [expanded | [al_car(B0), al_car(Args), al_nth(2, B0)]];
                                                false -> case ((Arity =:= 1) andalso
                                                    ((Fthit =:= nil orelse Fthit =:= []) orelse (xa_list_len(Ptypes) =:= 1)) andalso
                                                    al_truthy(xa_o2_ctor_local_immut_sym_p(al_car(Args), Tenv, Mset)) andalso
                                                    al_truthy(xa_o2_pred_body_p(B0, al_str(al_car(Params)), Shad)) andalso
                                                    al_truthy(xa_o2_ctor_body_hygienic_p(
                                                        B0,
                                                        Params,
                                                        [
                                                            "and",
                                                            "if",
                                                            "vecp",
                                                            "__xa_plain_vec_p",
                                                            "__xa_raw_f64_struct_p",
                                                            "__xa_raw_i64_struct_p",
                                                            "fx=",
                                                            "vec-len",
                                                            "eq",
                                                            "vec-ref"
                                                        ],
                                                        Shad,
                                                        Tenv
                                                    )) andalso
                                                    al_truthy(xa_o2_ctor_arg_match_p(
                                                        al_car(Args),
                                                        case (Ptypes =:= nil orelse Ptypes =:= []) of
                                                            true -> 0;
                                                            false -> al_car(Ptypes)
                                                        end,
                                                        Tenv,
                                                        Mset,
                                                        Curfn,
                                                        Ftypes,
                                                        Stypes,
                                                        Funs
                                                    ))) of
                                                    true -> al_cons(expanded, xa_o2_ctor_subst_eval(B0, Params, Args, nil));
                                                    false -> nil
                                                end
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Iterates `-O2` AST rewriting on one function body up to 5 rounds with precomputed parameter shadow set `pseed`, returning `(body . changed-p)`.
xa_o2_rw_fixpt_pseed(Body, Pseed, Funs, Mset, Globs, Ctxinfo, Tenv0, Sfenv0, Iter, Chg) ->
    Nshad = xa_o2_bshad_loop(Body, Pseed),
    Nbody = xa_o2_rw_list(Body, Nshad, Tenv0, Sfenv0, nil, nil, Mset, Globs, Ctxinfo),
    case al_truthy(xa_ast_equal_p(Nbody, Body)) of
        true -> al_cons(Nbody, Chg);
        false -> case (Iter >= 4) of
            true -> al_cons(Nbody, true);
            false -> xa_o2_rw_fixpt_pseed(Nbody, Pseed, Funs, Mset, Globs, Ctxinfo, Tenv0, Sfenv0, (Iter + 1), true)
        end
    end.

%% Rewrites every module function under `-O2`, reusing and updating cached `mres-tbl` entries, and returns `(list updated-funs changed-p updated-mres-tbl)`.
xa_o2_rw_defuns_loop_mres(Names, Funs, Globs, Fseed, Tfn, Typtbl, Totaltbl0, Noalloc0, Fncaps, Hasraw, Retcnts, MresTbl, Chg, Utbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> [Funs, Chg, MresTbl];
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            Params = al_nth(2, Frec),
            Body = al_nth(3, Frec),
            Ft0 = case (Typtbl =:= nil orelse Typtbl =:= []) of
                true -> nil;
                false -> al_car(Typtbl)
            end,
            Fhit = xa_sb_get_val(Fn, Ft0),
            Ptypes = case (Fhit =:= nil orelse Fhit =:= []) of
                true -> nil;
                false -> al_car(Fhit)
            end,
            Mhit = xa_sb_get_val(Fn, MresTbl),
            Mres = case (not (Mhit =:= nil orelse Mhit =:= [])) of
                true -> Mhit;
                false -> xa_analyze_fn_body_with(Params, Body)
            end,
            Mset = al_nth(2, Mres),
            Allowbig = xa_o2_raw_i64_ctor_body_p(Fn, Body, Typtbl),
            Tenv0 = xa_typ_env_bind_params(Params, Ptypes, nil),
            Sfenv0 = xa_o2_sfenv_init_params(Params, Ptypes, Allowbig, Mset, nil),
            Ctxinfo = [
                Fn,
                Funs,
                Tfn,
                Typtbl,
                Totaltbl0,
                Noalloc0,
                Fncaps,
                Globs,
                Hasraw,
                Retcnts,
                xa_o2_fn_uniq_names(Fn, Params, Body, Utbl)
            ],
            Pseed = xa_o2_bshad_names(Params, xa_sym_set_add_list(Params, Fseed)),
            Rw = xa_o2_rw_fixpt_pseed(Body, Pseed, Funs, Mset, Globs, Ctxinfo, Tenv0, Sfenv0, 0, nil),
            Nbody = al_car(Rw),
            Fchg = al_cdr(Rw),
            Nfuns = case al_truthy(Fchg) of
                true -> xa_sb_put(Fn, [al_nth(0, Frec), al_nth(1, Frec), Params, Nbody], Funs);
                false -> Funs
            end,
            Nmres = case al_truthy(Fchg) of
                true -> xa_sb_put(Fn, xa_analyze_fn_body_with(Params, Nbody), MresTbl);
                false -> MresTbl
            end,
            xa_o2_rw_defuns_loop_mres(
                al_cdr(Names),
                Nfuns,
                Globs,
                Fseed,
                Tfn,
                Typtbl,
                Totaltbl0,
                Noalloc0,
                Fncaps,
                Hasraw,
                Retcnts,
                Nmres,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Fchg end,
                Utbl
            )
    end.

%% Recognizes `(cdr vname)` when tracking FBIP linear-spine list traversal.
xa_o2_is_cdr_of_p(Expr, Vname) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true ->
            case is_atom(al_car(Expr)) of
                true ->
                    case (al_str(al_car(Expr)) =:= "cdr") of
                        true ->
                            case (xa_list_len(al_cdr(Expr)) =:= 1) of
                                true ->
                                    xa_o2_is_var_p(al_nth(1, Expr), Vname);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Pushes a sequence onto the FBIP linear-spine verifier stack, passing `tail` only to the final expression.
xa_o2_lin_push_seq(Xs, Tail, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Tail, Active, Shad], Stk);
            false -> xa_o2_lin_push_seq(al_cdr(Xs), Tail, Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
        end
    end.

%% Pushes non-tail expressions onto the FBIP linear-spine verifier stack.
xa_o2_lin_push_all_nontail(Xs, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_lin_push_all_nontail(al_cdr(Xs), Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
    end.

%% Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP linear-spine verifier stack.
xa_o2_lin_push_cond(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false -> case al_null(al_cdr(Cl)) of
                    true -> xa_o2_lin_push_cond(al_cdr(Cls), Tail, Active, Shad, al_cons([al_car(Cl), nil, Active, Shad], Stk));
                    false -> xa_o2_lin_push_cond(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        al_cons([al_car(Cl), nil, Active, Shad], xa_o2_lin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk))
                    )
                end
            end
    end.

%% Validates and pushes `case` clause bodies onto the FBIP linear-spine verifier stack.
xa_o2_lin_push_case(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    xa_o2_lin_push_case(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        xa_o2_lin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk)
                    )
            end
    end.

%% Finds a `let` binding `(tl (cdr active))` that transfers linear-spine ownership from `active` to `tl`.
xa_o2_lin_find_cdr_alias(Bnds, Active, Shad, Idx) ->
    case ((Bnds =:= nil orelse Bnds =:= []) orelse (not al_null(xa_sb_has_p("cdr", Shad)))) of
        true -> nil;
        false ->
            B = al_car(Bnds),
            case al_truthy(xa_o2_is_cdr_of_p(al_nth(1, B), Active)) of
                true -> al_cons(Idx, al_str(xa_mac_bnd_var(B)));
                false -> xa_o2_lin_find_cdr_alias(al_cdr(Bnds), Active, Shad, (Idx + 1))
            end
    end.

%% Collects all `let` RHSs other than the `cdr`-transfer binding for non-tail linearity checking.
xa_o2_lin_other_rhss(Bnds, Skip, Idx, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Idx =:= Skip) of
            true -> xa_o2_lin_other_rhss(al_cdr(Bnds), Skip, (Idx + 1), Acc);
            false -> xa_o2_lin_other_rhss(al_cdr(Bnds), Skip, (Idx + 1), al_cons(al_nth(1, al_car(Bnds)), Acc))
        end
    end.

%% FBIP linear-spine step for `let`: handles ownership transfer via `(tl (cdr active))` when `active` is dead afterward.
xa_o2_lin_let(Args, Tail, Active, Shad, Rem) ->
    case (al_null((is_list(Args) andalso Args =/= [])) orelse
        al_null(al_pairp(al_cdr(Args))) orelse
        al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
        true -> nil;
        false ->
            Bnds = al_car(Args),
            Lbody = al_cdr(Args),
            Nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(Bnds, nil), Shad),
            Ahit = case al_truthy(Active) of
                true -> xa_o2_lin_find_cdr_alias(Bnds, Active, Shad, 0);
                false -> nil
            end,
            case (Ahit =:= nil orelse Ahit =:= []) of
                true ->
                    Isshad = case al_truthy(Active) of
                        true -> xa_o2_bnd_names_has_p(Bnds, Active);
                        false -> nil
                    end,
                    Nact = case al_truthy(Isshad) of
                        true -> nil;
                        false -> Active
                    end,
                    S1 = xa_o2_lin_push_seq(Lbody, Tail, Nact, Nshad, Rem),
                    al_cons(true, xa_o2_lin_push_all_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, S1));
                false ->
                    Aidx = al_car(Ahit),
                    Aname = al_cdr(Ahit),
                    case al_truthy(xa_o2_let_other_binds_p(Bnds, Aidx, 0, Aname)) of
                        true -> nil;
                        false -> case ((not (Aname =:= Active)) andalso al_truthy(xa_exprs_use_var_p(Lbody, Active))) of
                            true -> nil;
                            false -> Orhs = xa_o2_lin_other_rhss(Bnds, Aidx, 0, nil),
                            S1_1 = xa_o2_lin_push_seq(Lbody, Tail, Aname, Nshad, Rem),
                            al_cons(true, xa_o2_lin_push_all_nontail(Orhs, Active, Shad, S1_1))
                        end
                    end
            end
    end.

%% FBIP linear-spine step for `let*`: tracks sequential `cdr` ownership transfer and variable shadowing.
xa_o2_lin_letstar(Args, Tail, Active, Shad, Rem) ->
    case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
        true -> nil;
        false ->
            Bnds = al_car(Args),
            Lbody = al_cdr(Args),
            case (Bnds =:= nil orelse Bnds =:= []) of
                true -> al_cons(true, xa_o2_lin_push_seq(Lbody, Tail, Active, Shad, Rem));
                false ->
                    B0 = al_car(Bnds),
                    case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                        al_null(al_pairp(al_cdr(B0))) orelse
                        al_null(is_atom(xa_mac_bnd_var(B0)))) of
                        true -> nil;
                        false ->
                            V0 = al_str(xa_mac_bnd_var(B0)),
                            Rhs0 = al_nth(1, B0),
                            Rest = al_cdr(Bnds),
                            Rscope = case (Rest =:= nil orelse Rest =:= []) of
                                true -> Lbody;
                                false -> [['let*' | al_cons(Rest, Lbody)]]
                            end,
                            Nshad = xa_avl_put(V0, true, Shad),
                            case (al_truthy(Active) andalso
                                al_null(xa_sb_has_p("cdr", Shad)) andalso
                                al_truthy(xa_o2_is_cdr_of_p(Rhs0, Active))) of
                                true ->
                                    case ((not (V0 =:= Active)) andalso al_truthy(xa_exprs_use_var_p(Rscope, Active))) of
                                        true -> nil;
                                        false -> al_cons(true, xa_o2_lin_push_seq(Rscope, Tail, V0, Nshad, Rem))
                                    end;
                                false ->
                                    Nact = case (al_truthy(Active) andalso (V0 =:= Active)) of
                                        true -> nil;
                                        false -> Active
                                    end,
                                    S1 = xa_o2_lin_push_seq(Rscope, Tail, Nact, Nshad, Rem),
                                    [true | al_cons([Rhs0, nil, Active, Shad], S1)]
                            end
                    end
            end
    end.

%% Classifies parameter `k` in a self-TCO call as pass-through (`0`), `(cons e active)` (`1`), or reusable
%% `(cons e (cdr active))` (`2`).
xa_o2_lin_self_arg_k(Ak, Active, Shad) ->
    case al_truthy(xa_o2_is_var_p(Ak, Active)) of
        true -> [0];
        false -> case (al_null(xa_sb_has_p("cdr", Shad)) andalso al_truthy(xa_o2_is_cdr_of_p(Ak, Active))) of
            true -> [0];
            false -> case ((is_list(Ak) andalso Ak =/= []) andalso
                is_atom(al_car(Ak)) andalso
                (al_str(al_car(Ak)) =:= "cons") andalso
                al_null(xa_sb_has_p("cons", Shad)) andalso
                (xa_list_len(al_cdr(Ak)) =:= 2)) of
                true -> E = al_nth(1, Ak),
                Tl = al_nth(2, Ak),
                case al_truthy(xa_o2_is_var_p(Tl, Active)) of
                    true -> al_cons(1, E);
                    false -> case (al_null(xa_sb_has_p("cdr", Shad)) andalso al_truthy(xa_o2_is_cdr_of_p(Tl, Active))) of
                        true -> al_cons(2, E);
                        false -> nil
                    end
                end;
                false -> nil
            end
        end
    end.

%% Pushes all self-TCO call arguments other than linear parameter `k` as non-tail escape checks.
xa_o2_lin_push_other_args(Args, Idx, K, Active, Shad, Stk) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false -> case (Idx =:= K) of
            true -> xa_o2_lin_push_other_args(al_cdr(Args), (Idx + 1), K, Active, Shad, Stk);
            false -> xa_o2_lin_push_other_args(
                al_cdr(Args),
                (Idx + 1),
                K,
                Active,
                Shad,
                al_cons([al_car(Args), nil, Active, Shad], Stk)
            )
        end
    end.

%% Explicit-stack FBIP linear-spine checker proving a list parameter never escapes and has at least one
%% reusable `(cons e (cdr xs))` self-TCO.
xa_o2_lin_loop(Stk, Fname, Arity, K, HasReuse) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasReuse;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            case is_atom(Expr) of
                true -> case (al_truthy(Active) andalso (al_str(Expr) =:= Active)) of
                    true -> nil;
                    false -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Expr, Active, Shad, Rem), Fname, Arity, K, HasReuse);
                        false ->
                            Hn = al_str(Hd),
                            case (al_truthy(Active) andalso (Hn =:= Active)) of
                                true -> nil;
                                false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                    true -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse);
                                    false -> case (Hn =:= "with-arena") of
                                        true -> case (al_truthy(Active) andalso al_truthy(xa_exprs_use_var_p(Args, Active))) of
                                            true -> nil;
                                            false -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Args, nil, Shad, Rem), Fname, Arity, K, HasReuse)
                                        end;
                                        false -> case (Hn =:= "__xa_uniq") of
                                            true -> xa_o2_lin_loop(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons([al_nth(1, Args), Tail, Active, Shad], Rem);
                                                    false -> Rem
                                                end,
                                                Fname,
                                                Arity,
                                                K,
                                                HasReuse
                                            );
                                            false -> case (Hn =:= "if") of
                                                true -> xa_o2_lin_if(Args, Tail, Active, Shad, Rem, Fname, Arity, K, HasReuse);
                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn")) of
                                                    true -> xa_o2_lin_loop(xa_o2_lin_push_seq(Args, Tail, Active, Shad, Rem), Fname, Arity, K, HasReuse);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> Cr = xa_o2_lin_push_cond(Args, Tail, Active, Shad, Rem),
                                                        case (Cr =:= nil orelse Cr =:= []) of
                                                            true -> nil;
                                                            false -> xa_o2_lin_loop(al_cdr(Cr), Fname, Arity, K, HasReuse)
                                                        end;
                                                        false -> case (Hn =:= "case") of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                true -> nil;
                                                                false ->
                                                                    Cr_1 = xa_o2_lin_push_case(
                                                                        al_cdr(Args),
                                                                        Tail,
                                                                        Active,
                                                                        Shad,
                                                                        al_cons([al_car(Args), nil, Active, Shad], Rem)
                                                                    ),
                                                                    case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_lin_loop(al_cdr(Cr_1), Fname, Arity, K, HasReuse)
                                                                    end
                                                            end;
                                                            false -> case (Hn =:= "let") of
                                                                true -> Lr = xa_o2_lin_let(Args, Tail, Active, Shad, Rem),
                                                                case (Lr =:= nil orelse Lr =:= []) of
                                                                    true -> nil;
                                                                    false -> xa_o2_lin_loop(al_cdr(Lr), Fname, Arity, K, HasReuse)
                                                                end;
                                                                false -> case (Hn =:= "let*") of
                                                                    true -> Lr_1 = xa_o2_lin_letstar(Args, Tail, Active, Shad, Rem),
                                                                    case (Lr_1 =:= nil orelse Lr_1 =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_lin_loop(al_cdr(Lr_1), Fname, Arity, K, HasReuse)
                                                                    end;
                                                                    false -> case (Hn =:= "mv-let") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                            al_null(al_pairp(al_cdr(Args))) orelse
                                                                            al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                                            al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Vars = al_car(Args),
                                                                                Nact = case (al_truthy(Active) andalso al_truthy(xa_euv_sym_in_list_p(Vars, Active))) of
                                                                                    true -> nil;
                                                                                    false -> Active
                                                                                end,
                                                                                Nshad = xa_sym_set_add_list(Vars, Shad),
                                                                                S1 = xa_o2_lin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact, Nshad, Rem),
                                                                                xa_o2_lin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], S1), Fname, Arity, K, HasReuse)
                                                                        end;
                                                                        false -> case (Hn =:= "lambda") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                                true -> nil;
                                                                                false -> case (al_truthy(Active) andalso
                                                                                    (not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                    al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active))) of
                                                                                    true -> nil;
                                                                                    false -> Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                    xa_o2_lin_loop(
                                                                                        xa_o2_lin_push_all_nontail(al_cdr(Args), nil, Nshad_1, Rem),
                                                                                        Fname,
                                                                                        Arity,
                                                                                        K,
                                                                                        HasReuse
                                                                                    )
                                                                                end
                                                                            end;
                                                                            false -> case (Hn =:= "__xa_setq") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                    al_null(is_atom(al_car(Args))) orelse
                                                                                    al_null(al_pairp(al_cdr(Args)))) of
                                                                                    true -> nil;
                                                                                    false -> case (al_truthy(Active) andalso (al_str(al_car(Args)) =:= Active)) of
                                                                                        true -> nil;
                                                                                        false -> xa_o2_lin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], Rem), Fname, Arity, K, HasReuse)
                                                                                    end
                                                                                end;
                                                                                false -> case (al_truthy(Active) andalso al_truthy(xa_o2_lin_safe_read_p(Hn, Args, Active, Shad))) of
                                                                                    true -> xa_o2_lin_loop(Rem, Fname, Arity, K, HasReuse);
                                                                                    false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                        true -> case ((Tail =:= nil orelse Tail =:= []) orelse
                                                                                            (Active =:= nil orelse Active =:= []) orelse
                                                                                            (not (xa_list_len(Args) =:= Arity))) of
                                                                                            true -> nil;
                                                                                            false ->
                                                                                                Akres = xa_o2_lin_self_arg_k(al_nth(K, Args), Active, Shad),
                                                                                                case (Akres =:= nil orelse Akres =:= []) of
                                                                                                    true -> nil;
                                                                                                    false ->
                                                                                                        Kind = al_car(Akres),
                                                                                                        Nreuse = case (Kind =:= 2) of
                                                                                                            true -> true;
                                                                                                            false -> HasReuse
                                                                                                        end,
                                                                                                        S1_1 = xa_o2_lin_push_other_args(Args, 0, K, Active, Shad, Rem),
                                                                                                        S2 = case (Kind =:= 0) of
                                                                                                            true -> S1_1;
                                                                                                            false -> al_cons([al_cdr(Akres), nil, Active, Shad], S1_1)
                                                                                                        end,
                                                                                                        xa_o2_lin_loop(S2, Fname, Arity, K, Nreuse)
                                                                                                end
                                                                                        end;
                                                                                        false -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasReuse)
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% FBIP linear-spine step for 2- and 3-arg `if`, keeping condition non-tail and propagating `tail` to branches.
xa_o2_lin_if(Args, Tail, Active, Shad, Rem, Fname, Arity, K, HasReuse) ->
    Argc = xa_list_len(Args),
    case (Argc =:= 2) of
        true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad], Rem),
        xa_o2_lin_loop(al_cons([al_car(Args), nil, Active, Shad], S1), Fname, Arity, K, HasReuse);
        false -> case (Argc =:= 3) of
            true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad], Rem),
            S2 = al_cons([al_nth(1, Args), Tail, Active, Shad], S1_1),
            xa_o2_lin_loop(al_cons([al_car(Args), nil, Active, Shad], S2), Fname, Arity, K, HasReuse);
            false -> xa_o2_lin_loop(xa_o2_lin_push_all_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasReuse)
        end
    end.

%% Whitelist of non-escaping reads (`car`, `null`, `pairp`) permitted on an active FBIP linear-spine variable.
xa_o2_lin_safe_read_p(Hn, Args, Active, Shad) ->
    case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not (xa_list_len(Args) =:= 1))) of
        true -> nil;
        false ->
            A0 = al_car(Args),
            case (Hn =:= "car") of
                true -> xa_o2_is_var_p(A0, Active);
                false -> case ((Hn =:= "null") orelse (Hn =:= "pairp")) of
                    true -> case xa_o2_is_var_p(A0, Active) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_null(xa_sb_has_p("cdr", Shad)) of
                                true ->
                                    xa_o2_is_cdr_of_p(A0, Active);
                                false -> nil
                            end
                    end;
                    false -> nil
                end
            end
    end.

%% Verifies whether parameter `k` of a function satisfies FBIP linear-spine ownership across its body.
xa_o2_check_linear_body(Fname, Arity, K, Pname, Params, Body) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_lin_loop(xa_o2_lin_push_seq(Body, true, Pname, Shad0, nil), Fname, Arity, K, nil).

%% Ensures `car`, `cdr`, `null`, and `pairp` are unshadowed before certifying a function for FBIP linear-spine reuse.
xa_o2_lin_reads_unshadowed_p(Bs) ->
    (al_null(xa_o2_shadowed_p("car", Bs)) andalso
        al_null(xa_o2_shadowed_p("cdr", Bs)) andalso
        al_null(xa_o2_shadowed_p("null", Bs)) andalso
        al_null(xa_o2_shadowed_p("pairp", Bs))).

%% Computes initial per-parameter FBIP linear-spine candidate flags for unmutated, uncaptured parameters.
xa_o2_lin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Acc, Bs) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case al_null(xa_sb_has_p(Pn, Mset)) of
                true ->
                    case al_null(xa_sb_has_p(Pn, Cset)) of
                        true ->
                            case al_truthy(xa_o2_lin_reads_unshadowed_p(Bs)) of
                                true ->
                                    xa_o2_check_linear_body(Fname, Arity, Idx, Pn, Allparams, Body);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_lin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                al_cons(Flg, Acc),
                Bs
            )
    end.

%% Spine-walking step for `xa-o2-body-mentions-tbl-loop` pushing only nested compound subforms onto `stk`.
xa_o2_body_mentions_spine(E, Stk, Tbl) ->
    case (is_list(E) andalso E =/= []) of
        true -> Hd = al_car(E),
        case is_atom(Hd) of
            true -> case al_truthy(xa_sb_has_p(al_str(Hd), Tbl)) of
                true -> true;
                false -> xa_o2_body_mentions_spine(al_cdr(E), Stk, Tbl)
            end;
            false -> case (is_list(Hd) andalso Hd =/= []) of
                true -> xa_o2_body_mentions_spine(al_cdr(E), al_cons(Hd, Stk), Tbl);
                false -> xa_o2_body_mentions_spine(al_cdr(E), Stk, Tbl)
            end
        end;
        false -> case (is_atom(E) andalso al_truthy(xa_sb_has_p(al_str(E), Tbl))) of
            true -> true;
            false -> xa_o2_body_mentions_tbl_loop(Stk, Tbl)
        end
    end.

%% Fast O(AST) membership scan returning true if any symbol in `stk` appears as a key in `tbl`.
xa_o2_body_mentions_tbl_loop(Stk, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_list(E) andalso E =/= []) of
                true -> xa_o2_body_mentions_spine(E, Rem, Tbl);
                false -> case is_atom(E) of
                    true -> case al_truthy(xa_sb_has_p(al_str(E), Tbl)) of
                        true -> true;
                        false -> xa_o2_body_mentions_tbl_loop(Rem, Tbl)
                    end;
                    false -> xa_o2_body_mentions_tbl_loop(Rem, Tbl)
                end
            end
    end.

%% Explicit-stack single-pass bitmask scan of a function body for FBIP eligibility:
%% bit 0 = self-call `fname`, bit 1 = `cons`, bit 2 = vector-set/`put`/`axpy`, bit 3 = `map-put`/`put`, bit 4 = `reverse`.
%% Walks all sub-forms without skipping `quote`/`__xa_vec_lit` heads so executable `(case k (quote ...))` /
%% `(let ((quote ...)))` forms are never missed; exact FBIP verifiers run next on matching candidates.
xa_o2_fbip_body_mask_loop(Stk, Fname, Mask) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (Mask =:= 31)) of
        true -> Mask;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_o2_fbip_body_mask_loop(Rem, Fname, Mask);
                false ->
                    Hd = al_car(E),
                    case is_atom(Hd) of
                        true ->
                            Hn = al_str(Hd),
                            M1 = case (Hn =:= Fname) of
                                true -> (Mask bor 1);
                                false -> Mask
                            end,
                            M2 = case (Hn =:= "cons") of
                                true -> (M1 bor 2);
                                false -> case (Hn =:= "put") of
                                    true -> (M1 bor 12);
                                    false -> case (Hn =:= "map-put") of
                                        true -> (M1 bor 8);
                                        false -> case (Hn =:= "reverse") of
                                            true -> (M1 bor 16);
                                            false -> case ((Hn =:= "i64-vec-set") orelse
                                                (Hn =:= "vec-set") orelse
                                                (Hn =:= "f64-vec-set") orelse
                                                (Hn =:= "f32-vec-set") orelse
                                                (Hn =:= "i32-vec-set") orelse
                                                (Hn =:= "u8-vec-set") orelse
                                                (Hn =:= "f64-vec-axpy")) of
                                                true -> (M1 bor 4);
                                                false -> M1
                                            end
                                        end
                                    end
                                end
                            end,
                            xa_o2_fbip_body_mask_loop(al_cons(al_cdr(E), Rem), Fname, M2);
                        false -> xa_o2_fbip_body_mask_loop([Hd | al_cons(al_cdr(E), Rem)], Fname, Mask)
                    end
            end
    end.

%% Verifies an external call-site argument builds a freshly owned list spine (`nil`, `list`, or nested
%% `cons` ending in fresh spine).
xa_o2_fresh_spine_p(Expr, Shad, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> ((al_str(Expr) =:= "nil") andalso al_null(xa_sb_has_p("nil", Shad)));
            false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> nil;
                false -> Hd = al_car(Expr),
                case al_null(is_atom(Hd)) of
                    true -> nil;
                    false ->
                        Hn = al_str(Hd),
                        case (Hn =:= "list") of
                            true -> (al_null(xa_sb_has_p("list", Shad)) andalso al_null(xa_sb_get("list", xa_cmod_xcmfuns(Mod))));
                            false -> case (Hn =:= "cons") of
                                true -> case (al_null(xa_sb_has_p("cons", Shad)) andalso
                                    al_null(xa_sb_get("cons", xa_cmod_xcmfuns(Mod))) andalso
                                    al_pairp(al_cdr(Expr)) andalso
                                    al_pairp(al_cdr(al_cdr(Expr))) andalso
                                    al_null(al_cdr(al_cdr(al_cdr(Expr))))) of
                                    true -> xa_o2_fresh_spine_p(al_nth(2, Expr), Shad, Mod);
                                    false -> nil
                                end;
                                false -> case (Hn =:= "quote") of
                                    true -> (al_pairp(al_cdr(Expr)) andalso al_null(al_nth(1, Expr)) andalso al_null(al_cdr(al_cdr(Expr))));
                                    false -> nil
                                end
                            end
                        end
                end
            end
        end
    end.

%% Intersects an external call site's fresh-spine proofs against a callee's FBIP linear-spine parameter flags.
xa_o2_lin_merge_ext(Args, Flags, Shad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_o2_lin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc));
                false -> case al_truthy(xa_o2_fresh_spine_p(al_car(Args), Shad, Mod)) of
                    true -> xa_o2_lin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(1, Acc));
                    false -> xa_o2_lin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc))
                end
            end
    end.

%% Records a direct call site against the FBIP linear-spine table, marking escape on arity mismatch and
%% skipping self-calls.
xa_o2_lin_record_call(Hname, Args, Curfn, Shad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Tbl;
                            false -> Nflags = xa_o2_lin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all external callers pass fresh spines to FBIP
%% linear-spine callees.
xa_o2_lin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Shad = al_cdr(Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_lin_scan_loop(xa_push_exprs_with(Shad, Rem, Expr), Curfn, Mod, Tbl);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_lin_scan_loop(Rem, Curfn, Mod, Tbl);
                                false -> case (Hn =:= "case") of
                                    true -> xa_o2_lin_scan_loop(
                                        al_cons(al_cons(al_car(Args), Shad), xa_push_case_clauses(al_cdr(Args), Shad, Rem)),
                                        Curfn,
                                        Mod,
                                        Tbl
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        S1 = xa_push_let_rhss(Bnds, Shad, Rem),
                                        Nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(Bnds, nil), Shad),
                                        xa_o2_lin_scan_loop(xa_push_exprs_with(Nshad, S1, al_cdr(Args)), Curfn, Mod, Tbl);
                                        false -> case (Hn =:= "let*") of
                                            true -> Res = xa_o2_ord_push_letstar(al_car(Args), Shad, Rem),
                                            xa_o2_lin_scan_loop(xa_push_exprs_with(al_car(Res), al_cdr(Res), al_cdr(Args)), Curfn, Mod, Tbl);
                                            false -> case (Hn =:= "mv-let") of
                                                true -> S1_1 = al_cons(al_cons(al_nth(1, Args), Shad), Rem),
                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                xa_o2_lin_scan_loop(xa_push_exprs_with(Nshad_1, S1_1, al_cdr(al_cdr(Args))), Curfn, Mod, Tbl);
                                                false -> case (Hn =:= "lambda") of
                                                    true -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                    xa_o2_lin_scan_loop(xa_push_exprs_with(Nshad_2, Rem, al_cdr(Args)), Curfn, Mod, Tbl);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_lin_scan_loop(xa_push_cond_clauses(Args, Shad, Rem), Curfn, Mod, Tbl);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_o2_lin_scan_loop(al_cons(al_cons(al_nth(1, Args), Shad), Rem), Curfn, Mod, Tbl);
                                                            false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                                true -> xa_o2_lin_record_call(Hn, Args, Curfn, Shad, Mod, Tbl);
                                                                false -> Tbl
                                                            end,
                                                            xa_o2_lin_scan_loop(xa_push_exprs_with(Shad, Rem, Args), Curfn, Mod, Tbl2)
                                                        end
                                                    end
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

%% Scans every function body in the module to validate external callers of FBIP linear-spine candidates.
xa_o2_lin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_lin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_push_exprs_with(Shad0, nil, Body),
                    Tbl2 = xa_o2_lin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_lin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Rejects FBIP linear-spine analysis module-wide if any user function redefines `car`, `cdr`, `cons`,
%% `null`, or `pairp`.
xa_o2_lin_ops_shadowed_p(Funs) ->
    ((not al_null(xa_sb_get("car", Funs))) orelse
        (not al_null(xa_sb_get("cdr", Funs))) orelse
        (not al_null(xa_sb_get("cons", Funs))) orelse
        (not al_null(xa_sb_get("null", Funs))) orelse
        (not al_null(xa_sb_get("pairp", Funs)))).

%% Collects parameter names whose finalized FBIP linear-ownership flag remained `1`.
xa_o2_lin_collect_names(Params, Flags, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Flags) =:= 1) of
            true -> xa_o2_lin_collect_names(al_cdr(Params), al_cdr(Flags), al_cons(al_str(al_car(Params)), Acc));
            false -> xa_o2_lin_collect_names(al_cdr(Params), al_cdr(Flags), Acc)
        end
    end.

%% Extracts proven linear-spine parameter name lists for called, non-escaped functions into the FBIP table.
xa_o2_lin_finalize(Names, Funs, Rawtbl, Out) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Out;
        false ->
            Fn = al_car(Names),
            Hit = xa_sb_get(Fn, Rawtbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                false ->
                    Ent = al_cdr(Hit),
                    case ((al_nth(0, Ent) =:= 1) andalso (al_nth(1, Ent) =:= 0)) of
                        true ->
                            Params = al_nth(2, al_cdr(xa_sb_get(Fn, Funs))),
                            Pnames = xa_o2_lin_collect_names(Params, al_nth(2, Ent), nil),
                            case (Pnames =:= nil orelse Pnames =:= []) of
                                true -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                                false -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, xa_sb_put(Fn, Pnames, Out))
                            end;
                        false -> xa_o2_lin_finalize(al_cdr(Names), Funs, Rawtbl, Out)
                    end
            end
    end.

%% Verifies an external argument expression allocates a fresh, unaliased vector (`vec`,
%% `*-vec-make`/`from-list`/`set`/`add`/`scale`/`axpy`).
xa_o2_fresh_vec_p(Expr, Shad, Mod) ->
    Uexpr = case ((is_list(Expr) andalso Expr =/= []) andalso
        is_atom(al_car(Expr)) andalso
        (al_str(al_car(Expr)) =:= "__xa_uniq") andalso
        al_pairp(al_cdr(al_cdr(Expr)))) of
        true -> al_nth(2, Expr);
        false -> Expr
    end,
    case (al_null((is_list(Uexpr) andalso Uexpr =/= [])) orelse al_null(is_atom(al_car(Uexpr)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Uexpr)),
            Funs = xa_cmod_xcmfuns(Mod),
            case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not al_null(xa_sb_get(Hn, Funs)))) of
                true -> nil;
                false ->
                    Argc = xa_list_len(al_cdr(Uexpr)),
                    case (Hn =:= "vec") of
                        true -> true;
                        false -> case (Argc =:= 1) of
                            true -> xa_str_in(
                                Hn,
                                "i64-vec-from-list",
                                "f64-vec-from-list",
                                "f32-vec-from-list",
                                "i32-vec-from-list",
                                "u8-vec-from-list"
                            );
                            false -> case (Argc =:= 2) of
                                true -> xa_str_in(
                                    Hn,
                                    "i64-vec-make",
                                    "f64-vec-add",
                                    "f64-vec-mul",
                                    "f64-vec-scale",
                                    "f32-vec-make",
                                    "f32-vec-add",
                                    "f32-vec-scale",
                                    "i32-vec-make",
                                    "i32-vec-add",
                                    "u8-vec-make"
                                );
                                false -> case (Argc =:= 3) of
                                    true -> xa_str_in(
                                        Hn,
                                        "i64-vec-set",
                                        "vec-set",
                                        "f64-vec-set",
                                        "f64-vec-axpy",
                                        "f32-vec-set",
                                        "i32-vec-set",
                                        "u8-vec-set"
                                    );
                                    false -> nil
                                end
                            end
                        end
                    end
            end
    end.

%% Pushes a sequence onto the FBIP flat-vector linear-ownership stack, forwarding `tail` only to the last form.
xa_o2_vlin_push_seq(Xs, Tail, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Tail, Active, Shad], Stk);
            false -> xa_o2_vlin_push_seq(al_cdr(Xs), Tail, Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
        end
    end.

%% Pushes non-tail expressions onto the FBIP flat-vector linear-ownership stack.
xa_o2_vlin_push_nontail(Xs, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_vlin_push_nontail(al_cdr(Xs), Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
    end.

%% Pushes all self-TCO arguments except flat-vector parameter `k` as non-tail non-escape checks.
xa_o2_vlin_push_other_args(Args, Idx, K, Active, Shad, Stk) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false -> case (Idx =:= K) of
            true -> xa_o2_vlin_push_other_args(al_cdr(Args), (Idx + 1), K, Active, Shad, Stk);
            false -> xa_o2_vlin_push_other_args(
                al_cdr(Args),
                (Idx + 1),
                K,
                Active,
                Shad,
                al_cons([al_car(Args), nil, Active, Shad], Stk)
            )
        end
    end.

%% Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP flat-vector linearity stack.
xa_o2_vlin_push_cond(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    S1 = case al_pairp(al_cdr(Cl)) of
                        true -> xa_o2_vlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk);
                        false -> Stk
                    end,
                    xa_o2_vlin_push_cond(al_cdr(Cls), Tail, Active, Shad, al_cons([al_car(Cl), nil, Active, Shad], S1))
            end
    end.

%% Validates and pushes `case` clause bodies onto the FBIP flat-vector linearity stack.
xa_o2_vlin_push_case(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    xa_o2_vlin_push_case(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        xa_o2_vlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk)
                    )
            end
    end.

%% Verifies `let` bindings have bare symbol binders before FBIP flat-vector linearity analysis.
xa_o2_vlin_let_bnds_ok_p(Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso is_atom(al_car(B)) andalso al_pairp(al_cdr(B))) of
                true -> xa_o2_vlin_let_bnds_ok_p(al_cdr(Bnds));
                false -> nil
            end
    end.

%% Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP flat-vector variable.
xa_o2_vlin_letstar_step(Bnds, Lbody, Tail, Active, Shad, Rem) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_o2_vlin_push_seq(Lbody, Tail, Active, Shad, Rem));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(is_atom(al_car(B0))) orelse
                al_null(al_pairp(al_cdr(B0)))) of
                true -> nil;
                false ->
                    V0 = al_str(al_car(B0)),
                    Nact = case (al_truthy(Active) andalso (V0 =:= Active)) of
                        true -> nil;
                        false -> Active
                    end,
                    Nshad = xa_avl_put(V0, true, Shad),
                    xa_o2_vlin_letstar_step(
                        al_cdr(Bnds),
                        Lbody,
                        Tail,
                        Nact,
                        Nshad,
                        al_cons([al_nth(1, B0), nil, Active, Shad], Rem)
                    )
            end
    end.

%% Whitelist of non-escaping vector reads (`*-vec-len`/`sum`/`ref`/`dot`/`find`/`p`, `at`, `len`) allowed on
%% an active FBIP vector.
xa_o2_vlin_safe_read_push(Hn, Args, Active, Shad, Funs, Rem) ->
    case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not al_null(xa_sb_get(Hn, Funs)))) of
        true -> nil;
        false ->
            Argc = xa_list_len(Args),
            case (Argc =:= 1) of
                true -> case (al_truthy(xa_str_in(
                        Hn,
                        "i64-vec-len",
                        "i64-vec-sum",
                        "vec-len",
                        "f64-vec-len",
                        "f64-vec-sum",
                        "f64-vecp",
                        "f32-vec-len",
                        "f32-vec-sum",
                        "f32-vecp",
                        "i32-vec-len",
                        "i32-vec-sum",
                        "i32-vecp",
                        "u8-vec-len",
                        "u8-vec-sum",
                        "u8-vecp",
                        "len",
                        "vecp",
                        "i64-vecp"
                    )) andalso
                    al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                    true -> al_cons(true, Rem);
                    false -> nil
                end;
                false -> case (Argc =:= 2) of
                    true -> case al_truthy(xa_str_in(
                        Hn,
                        "i64-vec-ref",
                        "vec-ref",
                        "f64-vec-ref",
                        "f32-vec-ref",
                        "i32-vec-ref",
                        "u8-vec-ref",
                        "at"
                    )) of
                        true -> case al_truthy(xa_o2_is_var_p(al_car(Args), Active)) of
                            true -> [true | al_cons([al_nth(1, Args), nil, Active, Shad], Rem)];
                            false -> nil
                        end;
                        false -> case al_truthy(xa_str_in(Hn, "f64-vec-dot", "f32-vec-dot", "i32-vec-dot")) of
                            true -> A0 = al_car(Args),
                            A1 = al_nth(1, Args),
                            case al_truthy(xa_o2_is_var_p(A0, Active)) of
                                true -> case al_truthy(xa_o2_is_var_p(A1, Active)) of
                                    true -> al_cons(true, Rem);
                                    false -> [true | al_cons([A1, nil, Active, Shad], Rem)]
                                end;
                                false -> case al_truthy(xa_o2_is_var_p(A1, Active)) of
                                    true -> [true | al_cons([A0, nil, Active, Shad], Rem)];
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end;
                    false -> case ((Argc =:= 3) andalso
                        (Hn =:= "u8-vec-find") andalso
                        al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                        true -> [true | [[al_nth(1, Args), nil, Active, Shad] | al_cons([al_nth(2, Args), nil, Active, Shad], Rem)]];
                        false -> nil
                    end
                end
            end
    end.

%% Recognizes pass-through (`0`) or in-place updatable (`1`: `*-vec-set`, `put`, `f64-vec-axpy`) self-TCO
%% arguments for flat-vector FBIP.
xa_o2_vlin_self_arg_k(Ak, Active, Shad, Funs) ->
    case al_truthy(xa_o2_is_var_p(Ak, Active)) of
        true -> [0];
        false -> case (al_null((is_list(Ak) andalso Ak =/= [])) orelse al_null(is_atom(al_car(Ak)))) of
            true -> nil;
            false -> Op = al_str(al_car(Ak)),
            Args = al_cdr(Ak),
            case ((not al_null(xa_sb_has_p(Op, Shad))) orelse (not al_null(xa_sb_get(Op, Funs)))) of
                true -> nil;
                false -> case (not (xa_list_len(Args) =:= 3)) of
                    true -> nil;
                    false -> case ((Op =:= "i64-vec-set") orelse
                        (Op =:= "vec-set") orelse
                        (Op =:= "f64-vec-set") orelse
                        (Op =:= "put") orelse
                        (Op =:= "f32-vec-set") orelse
                        (Op =:= "i32-vec-set") orelse
                        (Op =:= "u8-vec-set")) of
                        true -> case al_truthy(xa_o2_is_var_p(al_car(Args), Active)) of
                            true -> [1 | [al_nth(1, Args), al_nth(2, Args)]];
                            false -> nil
                        end;
                        false -> case ((Op =:= "f64-vec-axpy") andalso al_truthy(xa_o2_is_var_p(al_nth(2, Args), Active))) of
                            true -> [1 | [al_car(Args), al_nth(1, Args)]];
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Explicit-stack FBIP flat-vector linearity checker proving a vector parameter never escapes and has an
%% in-place self-TCO update.
xa_o2_vlin_loop(Stk, Fname, Arity, K, Funs, HasReuse) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasReuse;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            case is_atom(Expr) of
                true -> case (al_truthy(Active) andalso (al_str(Expr) =:= Active)) of
                    true ->
                        case al_truthy(Tail) of
                            true -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                            false -> nil
                        end;
                    false -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_vlin_loop(xa_o2_vlin_push_nontail(Expr, Active, Shad, Rem), Fname, Arity, K, Funs, HasReuse);
                        false ->
                            Hn = al_str(Hd),
                            case (al_truthy(Active) andalso (Hn =:= Active)) of
                                true -> nil;
                                false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                    true -> xa_o2_vlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                                    false -> case (Hn =:= "with-arena") of
                                        true -> case (al_truthy(Active) andalso al_truthy(xa_exprs_use_var_p(Args, Active))) of
                                            true -> nil;
                                            false -> xa_o2_vlin_loop(xa_o2_vlin_push_nontail(Args, nil, Shad, Rem), Fname, Arity, K, Funs, HasReuse)
                                        end;
                                        false -> case (Hn =:= "__xa_uniq") of
                                            true -> xa_o2_vlin_loop(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons([al_nth(1, Args), Tail, Active, Shad], Rem);
                                                    false -> Rem
                                                end,
                                                Fname,
                                                Arity,
                                                K,
                                                Funs,
                                                HasReuse
                                            );
                                            false -> case (Hn =:= "if") of
                                                true -> Argc = xa_list_len(Args),
                                                case (Argc =:= 2) of
                                                    true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad], Rem),
                                                    xa_o2_vlin_loop(al_cons([al_car(Args), nil, Active, Shad], S1), Fname, Arity, K, Funs, HasReuse);
                                                    false -> case (Argc =:= 3) of
                                                        true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad], Rem),
                                                        S2 = al_cons([al_nth(1, Args), Tail, Active, Shad], S1_1),
                                                        xa_o2_vlin_loop(al_cons([al_car(Args), nil, Active, Shad], S2), Fname, Arity, K, Funs, HasReuse);
                                                        false -> xa_o2_vlin_loop(xa_o2_vlin_push_nontail(Args, Active, Shad, Rem), Fname, Arity, K, Funs, HasReuse)
                                                    end
                                                end;
                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn")) of
                                                    true -> xa_o2_vlin_loop(xa_o2_vlin_push_seq(Args, Tail, Active, Shad, Rem), Fname, Arity, K, Funs, HasReuse);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> Cr = xa_o2_vlin_push_cond(Args, Tail, Active, Shad, Rem),
                                                        case (Cr =:= nil orelse Cr =:= []) of
                                                            true -> nil;
                                                            false -> xa_o2_vlin_loop(al_cdr(Cr), Fname, Arity, K, Funs, HasReuse)
                                                        end;
                                                        false -> case (Hn =:= "case") of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                true -> nil;
                                                                false ->
                                                                    Cr_1 = xa_o2_vlin_push_case(
                                                                        al_cdr(Args),
                                                                        Tail,
                                                                        Active,
                                                                        Shad,
                                                                        al_cons([al_car(Args), nil, Active, Shad], Rem)
                                                                    ),
                                                                    case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_vlin_loop(al_cdr(Cr_1), Fname, Arity, K, Funs, HasReuse)
                                                                    end
                                                            end;
                                                            false -> case (Hn =:= "let") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                    al_null(al_pairp(al_cdr(Args))) orelse
                                                                    al_null(xa_o2_vlin_let_bnds_ok_p(al_car(Args)))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Bnds = al_car(Args),
                                                                        Nact = case (al_truthy(Active) andalso al_truthy(xa_euv_bnds_has_p(Bnds, Active))) of
                                                                            true -> nil;
                                                                            false -> Active
                                                                        end,
                                                                        Nshad = xa_sym_set_add_list(xa_let_bind_names(Bnds, nil), Shad),
                                                                        S1_2 = xa_o2_vlin_push_seq(al_cdr(Args), Tail, Nact, Nshad, Rem),
                                                                        xa_o2_vlin_loop(
                                                                            xa_o2_vlin_push_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, S1_2),
                                                                            Fname,
                                                                            Arity,
                                                                            K,
                                                                            Funs,
                                                                            HasReuse
                                                                        )
                                                                end;
                                                                false -> case (Hn =:= "let*") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Lr = xa_o2_vlin_letstar_step(al_car(Args), al_cdr(Args), Tail, Active, Shad, Rem),
                                                                            case (Lr =:= nil orelse Lr =:= []) of
                                                                                true -> nil;
                                                                                false -> xa_o2_vlin_loop(al_cdr(Lr), Fname, Arity, K, Funs, HasReuse)
                                                                            end
                                                                    end;
                                                                    false -> case (Hn =:= "mv-let") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                            al_null(al_pairp(al_cdr(Args))) orelse
                                                                            al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Nact_1 = case (al_truthy(Active) andalso al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) of
                                                                                    true -> nil;
                                                                                    false -> Active
                                                                                end,
                                                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                S1_3 = xa_o2_vlin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact_1, Nshad_1, Rem),
                                                                                xa_o2_vlin_loop(
                                                                                    al_cons([al_nth(1, Args), nil, Active, Shad], S1_3),
                                                                                    Fname,
                                                                                    Arity,
                                                                                    K,
                                                                                    Funs,
                                                                                    HasReuse
                                                                                )
                                                                        end;
                                                                        false -> case (Hn =:= "lambda") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                (al_truthy(Active) andalso
                                                                                    (not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                    al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active)))) of
                                                                                true -> nil;
                                                                                false ->
                                                                                    Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                    xa_o2_vlin_loop(
                                                                                        xa_o2_vlin_push_nontail(al_cdr(Args), nil, Nshad_2, Rem),
                                                                                        Fname,
                                                                                        Arity,
                                                                                        K,
                                                                                        Funs,
                                                                                        HasReuse
                                                                                    )
                                                                            end;
                                                                            false -> case (Hn =:= "__xa_setq") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                    al_null(is_atom(al_car(Args))) orelse
                                                                                    al_null(al_pairp(al_cdr(Args)))) of
                                                                                    true -> nil;
                                                                                    false -> case (al_truthy(Active) andalso (al_str(al_car(Args)) =:= Active)) of
                                                                                        true -> nil;
                                                                                        false -> xa_o2_vlin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], Rem), Fname, Arity, K, Funs, HasReuse)
                                                                                    end
                                                                                end;
                                                                                false -> Sr = case al_truthy(Active) of
                                                                                    true -> xa_o2_vlin_safe_read_push(Hn, Args, Active, Shad, Funs, Rem);
                                                                                    false -> nil
                                                                                end,
                                                                                case al_null((Sr =:= nil orelse Sr =:= [])) of
                                                                                    true -> xa_o2_vlin_loop(al_cdr(Sr), Fname, Arity, K, Funs, HasReuse);
                                                                                    false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                        true -> case ((Tail =:= nil orelse Tail =:= []) orelse
                                                                                            (Active =:= nil orelse Active =:= []) orelse
                                                                                            (not (xa_list_len(Args) =:= Arity))) of
                                                                                            true -> nil;
                                                                                            false ->
                                                                                                Akres = xa_o2_vlin_self_arg_k(al_nth(K, Args), Active, Shad, Funs),
                                                                                                case (Akres =:= nil orelse Akres =:= []) of
                                                                                                    true -> nil;
                                                                                                    false ->
                                                                                                        Kind = al_car(Akres),
                                                                                                        Nreuse = case (Kind =:= 1) of
                                                                                                            true -> true;
                                                                                                            false -> HasReuse
                                                                                                        end,
                                                                                                        S1_4 = xa_o2_vlin_push_other_args(Args, 0, K, Active, Shad, Rem),
                                                                                                        S2_1 = case (Kind =:= 0) of
                                                                                                            true -> S1_4;
                                                                                                            false -> xa_o2_vlin_push_nontail(al_cdr(Akres), Active, Shad, S1_4)
                                                                                                        end,
                                                                                                        xa_o2_vlin_loop(S2_1, Fname, Arity, K, Funs, Nreuse)
                                                                                                end
                                                                                        end;
                                                                                        false -> xa_o2_vlin_loop(xa_o2_vlin_push_nontail(Args, Active, Shad, Rem), Fname, Arity, K, Funs, HasReuse)
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Verifies whether parameter `k` of a function satisfies FBIP flat-vector linear ownership across its body.
xa_o2_check_vlin_body(Fname, Arity, K, Pname, Params, Body, Funs) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_vlin_loop(xa_o2_vlin_push_seq(Body, true, Pname, Shad0, nil), Fname, Arity, K, Funs, nil).

%% Computes initial per-parameter FBIP flat-vector candidate flags for unmutated, uncaptured parameters.
xa_o2_vlin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Funs, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case al_null(xa_sb_has_p(Pn, Mset)) of
                true ->
                    case al_null(xa_sb_has_p(Pn, Cset)) of
                        true ->
                            xa_o2_check_vlin_body(Fname, Arity, Idx, Pn, Allparams, Body, Funs);
                        false -> nil
                    end;
                false -> nil
            end,
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_vlin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                Funs,
                al_cons(Flg, Acc)
            )
    end.

%% Intersects an external call site's fresh-vector proofs against a callee's flat-vector FBIP parameter flags.
xa_o2_vlin_merge_ext(Args, Flags, Shad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_o2_vlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc));
                false -> case al_truthy(xa_o2_fresh_vec_p(al_car(Args), Shad, Mod)) of
                    true -> xa_o2_vlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(1, Acc));
                    false -> xa_o2_vlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc))
                end
            end
    end.

%% Intersects self-call arguments against flat-vector FBIP flags, accepting fresh vectors or unshadowed
%% parameter pass-through/in-place updates.
xa_o2_vlin_merge_self(Args, Params, Flags, Shad, Lshad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            A0 = al_car(Args),
            Pn = al_str(al_car(Params)),
            case (Flg =:= 0) of
                true -> xa_o2_vlin_merge_self(
                    al_cdr(Args),
                    al_cdr(Params),
                    al_cdr(Flags),
                    Shad,
                    Lshad,
                    Mod,
                    al_cons(0, Acc)
                );
                false -> case (al_truthy(xa_o2_fresh_vec_p(A0, Shad, Mod)) orelse
                    (al_null(xa_sb_has_p(Pn, Lshad)) andalso
                        (not al_null(xa_o2_vlin_self_arg_k(A0, Pn, Shad, xa_cmod_xcmfuns(Mod)))))) of
                    true -> xa_o2_vlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(1, Acc)
                    );
                    false -> xa_o2_vlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(0, Acc)
                    )
                end
            end
    end.

%% Records a direct call site against the flat-vector FBIP table, marking escape on arity mismatch and
%% validating both external and self-calls.
xa_o2_vlin_record_call(Hname, Args, Curfn, Shad, Lshad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Nflags = xa_o2_vlin_merge_self(Args, al_nth(2, Frec), al_nth(2, Ent), Shad, Lshad, Mod, nil),
                            xa_sb_put(Hname, [al_nth(0, Ent), 0, Nflags], Tbl);
                            false -> Nflags_1 = xa_o2_vlin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags_1], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear vectors to
%% flat-vector FBIP callees.
xa_o2_vlin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Shad = al_nth(1, Top),
            Lshad = al_nth(2, Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_vlin_scan_loop(xa_o2_rlin_push3(Expr, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                        false ->
                            case Hd of
                                quote -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                'case' -> xa_o2_vlin_scan_loop(
                                    al_cons([al_car(Args), Shad, Lshad], xa_o2_rlin_push_case3(al_cdr(Args), Shad, Lshad, Rem)),
                                    Curfn,
                                    Mod,
                                    Tbl
                                );
                                'let' -> Bnds = al_car(Args),
                                S1 = xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Rem),
                                Bnames = xa_o2_let_bnd_names(Bnds, nil),
                                Nshad = xa_sym_set_add_list(Bnames, Shad),
                                Nlshad = xa_sym_set_add_list(Bnames, Lshad),
                                xa_o2_vlin_scan_loop(xa_o2_rlin_push3(al_cdr(Args), Nshad, Nlshad, S1), Curfn, Mod, Tbl);
                                'let*' -> Res = xa_o2_rlin_scan_letstar(al_car(Args), Shad, Lshad, Rem),
                                xa_o2_vlin_scan_loop(
                                    xa_o2_rlin_push3(al_cdr(Args), al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)),
                                    Curfn,
                                    Mod,
                                    Tbl
                                );
                                'mv-let' -> S1_1 = al_cons([al_nth(1, Args), Shad, Lshad], Rem),
                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                Nlshad_1 = xa_sym_set_add_list(al_car(Args), Lshad),
                                xa_o2_vlin_scan_loop(
                                    xa_o2_rlin_push3(al_cdr(al_cdr(Args)), Nshad_1, Nlshad_1, S1_1),
                                    Curfn,
                                    Mod,
                                    Tbl
                                );
                                lambda -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                Nlshad_2 = xa_sym_set_add_list(al_car(Args), Lshad),
                                xa_o2_vlin_scan_loop(xa_o2_rlin_push3(al_cdr(Args), Nshad_2, Nlshad_2, Rem), Curfn, Mod, Tbl);
                                'cond' -> xa_o2_vlin_scan_loop(xa_o2_rlin_push_cond3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                                _ -> Hn = al_str(Hd),
                                case ((al_len(Hn) > 0) andalso (al_at(Hn, 0) =:= 95)) of
                                    true ->
                                        case (Hn =:= "__xa_vec_lit") of
                                            true -> xa_o2_vlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                            false -> case (Hn =:= "__xa_setq") of
                                                true -> xa_o2_vlin_scan_loop(al_cons([al_nth(1, Args), Shad, Lshad], Rem), Curfn, Mod, Tbl);
                                                false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                    true -> xa_o2_vlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                                    false -> Tbl
                                                end,
                                                xa_o2_vlin_scan_loop(xa_o2_rlin_push3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2)
                                            end
                                        end;
                                    false ->
                                        Tbl2_1 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                            true -> xa_o2_vlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                            false -> Tbl
                                        end,
                                        xa_o2_vlin_scan_loop(xa_o2_rlin_push3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2_1)
                                end
                            end
                    end
                end
            end
    end.

%% Scans every function body in the module to validate callers of flat-vector FBIP candidates.
xa_o2_vlin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_vlin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_o2_rlin_push3(Body, Shad0, nil, nil),
                    Tbl2 = xa_o2_vlin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_vlin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Extracts the FBIP linear-spine (cons-list) ownership map from slot 0 of `lintbl`.
xa_lintbl_cons(Ltbl) ->
    case (is_list(Ltbl) andalso Ltbl =/= []) of
        true -> al_car(Ltbl);
        false -> nil
    end.

%% Extracts the FBIP flat-vector ownership map from slot 1 of `lintbl`.
xa_lintbl_vec(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso al_pairp(al_cdr(Ltbl))) of
        true -> al_car(al_cdr(Ltbl));
        false -> nil
    end.

%% Extracts the FBIP HAMT map ownership map from slot 2 of `lintbl`.
xa_lintbl_map(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso
        al_pairp(al_cdr(Ltbl)) andalso
        al_pairp(al_cdr(al_cdr(Ltbl)))) of
        true -> al_car(al_cdr(al_cdr(Ltbl)));
        false -> nil
    end.

%% Extracts the FBIP in-place `reverse` ownership map (`rlin`) from slot 3 of `lintbl`.
xa_lintbl_rev(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso
        al_pairp(al_cdr(Ltbl)) andalso
        al_pairp(al_cdr(al_cdr(Ltbl))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Ltbl))))) of
        true -> al_car(al_cdr(al_cdr(al_cdr(Ltbl))));
        false -> nil
    end.

%% Extracts the non-allocating function set (`noalloc`) from slot 4 of `lintbl`.
xa_lintbl_noalloc(Ltbl) ->
    case ((is_list(Ltbl) andalso Ltbl =/= []) andalso
        al_pairp(al_cdr(Ltbl)) andalso
        al_pairp(al_cdr(al_cdr(Ltbl))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Ltbl)))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Ltbl)))))) of
        true -> al_car(al_cdr(al_cdr(al_cdr(al_cdr(Ltbl)))));
        false -> nil
    end.

%% Extracts the total/trap-free pure function set (`totaltbl`) from slot 5 of `lintbl`.
xa_lintbl_total(Lt) ->
    xa_nth_safe(5, Lt).

%% Extracts the inter-procedural bounds-check-elimination table (`bcetbl`) from slot 6 of `lintbl`.
xa_lintbl_bce(Lt) ->
    xa_nth_safe(6, Lt).

%% Extracts proven linear-ownership parameter name lists for called, non-escaped functions (shared by `vlin`
%% and `rlin`).
xa_o2_vlin_finalize(Names, Funs, Rawtbl, Out) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Out;
        false ->
            Fn = al_car(Names),
            Hit = xa_sb_get(Fn, Rawtbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_o2_vlin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                false ->
                    Ent = al_cdr(Hit),
                    case ((al_nth(0, Ent) =:= 1) andalso (al_nth(1, Ent) =:= 0)) of
                        true ->
                            Params = al_nth(2, al_cdr(xa_sb_get(Fn, Funs))),
                            Pnames = xa_o2_lin_collect_names(Params, al_nth(2, Ent), nil),
                            case (Pnames =:= nil orelse Pnames =:= []) of
                                true -> xa_o2_vlin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                                false -> xa_o2_vlin_finalize(al_cdr(Names), Funs, Rawtbl, xa_sb_put(Fn, Pnames, Out))
                            end;
                        false -> xa_o2_vlin_finalize(al_cdr(Names), Funs, Rawtbl, Out)
                    end
            end
    end.

%% Verifies an external call-site argument allocates a fresh empty map (`make-map` or `map`).
xa_o2_fresh_map_p(Expr, Shad, Mod) ->
    Uexpr = case ((is_list(Expr) andalso Expr =/= []) andalso
        is_atom(al_car(Expr)) andalso
        (al_str(al_car(Expr)) =:= "__xa_uniq") andalso
        al_pairp(al_cdr(al_cdr(Expr)))) of
        true -> al_nth(2, Expr);
        false -> Expr
    end,
    case (al_null((is_list(Uexpr) andalso Uexpr =/= [])) orelse
        al_null(is_atom(al_car(Uexpr))) orelse
        (not al_null(al_cdr(Uexpr)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Uexpr)),
            Funs = xa_cmod_xcmfuns(Mod),
            case ((not al_null(xa_sb_has_p(Hn, Shad))) orelse (not al_null(xa_sb_get(Hn, Funs)))) of
                true -> nil;
                false -> ((Hn =:= "make-map") orelse (Hn =:= "map"))
            end
    end.

%% Pushes a sequence onto the FBIP HAMT map linearity stack, forwarding `tail` only to the final expression.
xa_o2_mlin_push_seq(Xs, Tail, Active, Shad, Canread, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Tail, Active, Shad, Canread], Stk);
            false -> xa_o2_mlin_push_seq(
                al_cdr(Xs),
                Tail,
                Active,
                Shad,
                Canread,
                al_cons([al_car(Xs), nil, Active, Shad, Canread], Stk)
            )
        end
    end.

%% Pushes non-tail expressions onto the FBIP HAMT map linearity stack.
xa_o2_mlin_push_nontail(Xs, Active, Shad, Canread, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false ->
            xa_o2_mlin_push_nontail(
                al_cdr(Xs),
                Active,
                Shad,
                Canread,
                al_cons([al_car(Xs), nil, Active, Shad, Canread], Stk)
            )
    end.

%% Allows returning the active HAMT map at most once inside a tail `(values ...)` form without aliasing.
xa_o2_mlin_push_values(Args, Active, Shad, Stk, Seen) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false ->
            A = al_car(Args),
            case ((Seen =:= nil orelse Seen =:= []) andalso al_truthy(xa_o2_is_var_p(A, Active))) of
                true ->
                    xa_o2_mlin_push_values(
                        al_cdr(Args),
                        Active,
                        Shad,
                        al_cons([A, true, Active, Shad, true], Stk),
                        true
                    );
                false -> xa_o2_mlin_push_values(al_cdr(Args), Active, Shad, al_cons([A, nil, Active, Shad, true], Stk), Seen)
            end
    end.

%% Pushes non-linear self-TCO arguments with `canread=nil` so the map cannot be read or leaked in sibling args.
xa_o2_mlin_push_other_args(Args, Idx, K, Active, Shad, Stk) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false -> case (Idx =:= K) of
            true -> xa_o2_mlin_push_other_args(al_cdr(Args), (Idx + 1), K, Active, Shad, Stk);
            false -> xa_o2_mlin_push_other_args(
                al_cdr(Args),
                (Idx + 1),
                K,
                Active,
                Shad,
                al_cons([al_car(Args), nil, Active, Shad, nil], Stk)
            )
        end
    end.

%% Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP HAMT map linearity stack.
xa_o2_mlin_push_cond(Cls, Tail, Active, Shad, Canread, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    S1 = case al_pairp(al_cdr(Cl)) of
                        true -> xa_o2_mlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Canread, Stk);
                        false -> Stk
                    end,
                    xa_o2_mlin_push_cond(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        Canread,
                        al_cons([al_car(Cl), nil, Active, Shad, Canread], S1)
                    )
            end
    end.

%% Validates and pushes `case` clause bodies onto the FBIP HAMT map linearity stack.
xa_o2_mlin_push_case(Cls, Tail, Active, Shad, Canread, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    xa_o2_mlin_push_case(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        Canread,
                        xa_o2_mlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Canread, Stk)
                    )
            end
    end.

%% Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP HAMT map parameter.
xa_o2_mlin_letstar_step(Bnds, Lbody, Tail, Active, Shad, Canread, Rem) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_o2_mlin_push_seq(Lbody, Tail, Active, Shad, Canread, Rem));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(is_atom(al_car(B0))) orelse
                al_null(al_pairp(al_cdr(B0)))) of
                true -> nil;
                false ->
                    V0 = al_str(al_car(B0)),
                    Nact = case (al_truthy(Active) andalso (V0 =:= Active)) of
                        true -> nil;
                        false -> Active
                    end,
                    Nshad = xa_avl_put(V0, true, Shad),
                    xa_o2_mlin_letstar_step(
                        al_cdr(Bnds),
                        Lbody,
                        Tail,
                        Nact,
                        Nshad,
                        Canread,
                        al_cons([al_nth(1, B0), nil, Active, Shad, Canread], Rem)
                    )
            end
    end.

%% Whitelist of non-escaping map reads (`map-len`, `len`, `map-get`, `get`, `map-has`, `has`) allowed when
%% `canread` is true.
xa_o2_mlin_safe_read_push(Hn, Args, Active, Shad, Funs, Canread, Rem) ->
    case ((Canread =:= nil orelse Canread =:= []) orelse
        (not al_null(xa_sb_has_p(Hn, Shad))) orelse
        (not al_null(xa_sb_get(Hn, Funs)))) of
        true -> nil;
        false ->
            Argc = xa_list_len(Args),
            case (Argc =:= 1) of
                true -> case (((Hn =:= "map-len") orelse (Hn =:= "len")) andalso
                    al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                    true -> al_cons(true, Rem);
                    false -> nil
                end;
                false -> case ((Argc =:= 2) andalso
                    ((Hn =:= "map-get") orelse (Hn =:= "get") orelse (Hn =:= "map-has") orelse (Hn =:= "has")) andalso
                    al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                    true -> [true | al_cons([al_nth(1, Args), nil, Active, Shad, nil], Rem)];
                    false -> nil
                end
            end
    end.

%% Recognizes pass-through (`0`) or in-place updatable (`1`: `map-put`/`put`) self-TCO arguments for HAMT map FBIP.
xa_o2_mlin_self_arg_k(Ak, Active, Shad, Funs) ->
    case al_truthy(xa_o2_is_var_p(Ak, Active)) of
        true -> [0];
        false -> case (al_null((is_list(Ak) andalso Ak =/= [])) orelse al_null(is_atom(al_car(Ak)))) of
            true -> nil;
            false -> Op = al_str(al_car(Ak)),
            Args = al_cdr(Ak),
            case ((not al_null(xa_sb_has_p(Op, Shad))) orelse (not al_null(xa_sb_get(Op, Funs)))) of
                true -> nil;
                false -> case (not (xa_list_len(Args) =:= 3)) of
                    true -> nil;
                    false -> case (((Op =:= "map-put") orelse (Op =:= "put")) andalso
                        al_truthy(xa_o2_is_var_p(al_car(Args), Active))) of
                        true -> [1 | [al_nth(1, Args), al_nth(2, Args)]];
                        false -> nil
                    end
                end
            end
        end
    end.

%% Explicit-stack FBIP HAMT map linearity checker proving a map parameter never aliases and has an in-place
%% `map-put` self-TCO.
xa_o2_mlin_loop(Stk, Fname, Arity, K, Funs, HasReuse) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasReuse;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            Canread = al_nth(4, It),
            case is_atom(Expr) of
                true -> case (al_truthy(Active) andalso (al_str(Expr) =:= Active)) of
                    true ->
                        case (al_truthy(Tail) andalso al_truthy(Canread)) of
                            true -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                            false -> nil
                        end;
                    false -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true ->
                            xa_o2_mlin_loop(
                                xa_o2_mlin_push_nontail(Expr, Active, Shad, Canread, Rem),
                                Fname,
                                Arity,
                                K,
                                Funs,
                                HasReuse
                            );
                        false ->
                            Hn = al_str(Hd),
                            case (al_truthy(Active) andalso (Hn =:= Active)) of
                                true -> nil;
                                false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                    true -> xa_o2_mlin_loop(Rem, Fname, Arity, K, Funs, HasReuse);
                                    false -> case (Hn =:= "with-arena") of
                                        true -> case (al_truthy(Active) andalso al_truthy(xa_exprs_use_var_p(Args, Active))) of
                                            true -> nil;
                                            false ->
                                                xa_o2_mlin_loop(
                                                    xa_o2_mlin_push_nontail(Args, nil, Shad, Canread, Rem),
                                                    Fname,
                                                    Arity,
                                                    K,
                                                    Funs,
                                                    HasReuse
                                                )
                                        end;
                                        false -> case (Hn =:= "__xa_uniq") of
                                            true -> xa_o2_mlin_loop(
                                                case al_pairp(al_cdr(Args)) of
                                                    true -> al_cons([al_nth(1, Args), Tail, Active, Shad, Canread], Rem);
                                                    false -> Rem
                                                end,
                                                Fname,
                                                Arity,
                                                K,
                                                Funs,
                                                HasReuse
                                            );
                                            false -> case (Hn =:= "if") of
                                                true -> Argc = xa_list_len(Args),
                                                case (Argc =:= 2) of
                                                    true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad, Canread], Rem),
                                                    xa_o2_mlin_loop(
                                                        al_cons([al_car(Args), nil, Active, Shad, Canread], S1),
                                                        Fname,
                                                        Arity,
                                                        K,
                                                        Funs,
                                                        HasReuse
                                                    );
                                                    false -> case (Argc =:= 3) of
                                                        true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad, Canread], Rem),
                                                        S2 = al_cons([al_nth(1, Args), Tail, Active, Shad, Canread], S1_1),
                                                        xa_o2_mlin_loop(
                                                            al_cons([al_car(Args), nil, Active, Shad, Canread], S2),
                                                            Fname,
                                                            Arity,
                                                            K,
                                                            Funs,
                                                            HasReuse
                                                        );
                                                        false -> xa_o2_mlin_loop(
                                                            xa_o2_mlin_push_nontail(Args, Active, Shad, Canread, Rem),
                                                            Fname,
                                                            Arity,
                                                            K,
                                                            Funs,
                                                            HasReuse
                                                        )
                                                    end
                                                end;
                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or") orelse (Hn =:= "progn")) of
                                                    true -> xa_o2_mlin_loop(
                                                        xa_o2_mlin_push_seq(Args, Tail, Active, Shad, Canread, Rem),
                                                        Fname,
                                                        Arity,
                                                        K,
                                                        Funs,
                                                        HasReuse
                                                    );
                                                    false -> case (Hn =:= "values") of
                                                        true -> case (al_truthy(Tail) andalso al_truthy(Active) andalso al_truthy(Canread)) of
                                                            true ->
                                                                xa_o2_mlin_loop(
                                                                    xa_o2_mlin_push_values(Args, Active, Shad, Rem, nil),
                                                                    Fname,
                                                                    Arity,
                                                                    K,
                                                                    Funs,
                                                                    HasReuse
                                                                );
                                                            false ->
                                                                xa_o2_mlin_loop(
                                                                    xa_o2_mlin_push_nontail(Args, Active, Shad, Canread, Rem),
                                                                    Fname,
                                                                    Arity,
                                                                    K,
                                                                    Funs,
                                                                    HasReuse
                                                                )
                                                        end;
                                                        false -> case (Hn =:= "cond") of
                                                            true -> Cr = xa_o2_mlin_push_cond(Args, Tail, Active, Shad, Canread, Rem),
                                                            case (Cr =:= nil orelse Cr =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_mlin_loop(al_cdr(Cr), Fname, Arity, K, Funs, HasReuse)
                                                            end;
                                                            false -> case (Hn =:= "case") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Cr_1 = xa_o2_mlin_push_case(
                                                                            al_cdr(Args),
                                                                            Tail,
                                                                            Active,
                                                                            Shad,
                                                                            Canread,
                                                                            al_cons([al_car(Args), nil, Active, Shad, Canread], Rem)
                                                                        ),
                                                                        case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                            true -> nil;
                                                                            false -> xa_o2_mlin_loop(al_cdr(Cr_1), Fname, Arity, K, Funs, HasReuse)
                                                                        end
                                                                end;
                                                                false -> case (Hn =:= "let") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                                        al_null(xa_o2_vlin_let_bnds_ok_p(al_car(Args)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Bnds = al_car(Args),
                                                                            Nact = case (al_truthy(Active) andalso al_truthy(xa_euv_bnds_has_p(Bnds, Active))) of
                                                                                true -> nil;
                                                                                false -> Active
                                                                            end,
                                                                            Nshad = xa_sym_set_add_list(xa_let_bind_names(Bnds, nil), Shad),
                                                                            S1_2 = xa_o2_mlin_push_seq(al_cdr(Args), Tail, Nact, Nshad, Canread, Rem),
                                                                            xa_o2_mlin_loop(
                                                                                xa_o2_mlin_push_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, Canread, S1_2),
                                                                                Fname,
                                                                                Arity,
                                                                                K,
                                                                                Funs,
                                                                                HasReuse
                                                                            )
                                                                    end;
                                                                    false -> case (Hn =:= "let*") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Lr = xa_o2_mlin_letstar_step(al_car(Args), al_cdr(Args), Tail, Active, Shad, Canread, Rem),
                                                                                case (Lr =:= nil orelse Lr =:= []) of
                                                                                    true -> nil;
                                                                                    false -> xa_o2_mlin_loop(al_cdr(Lr), Fname, Arity, K, Funs, HasReuse)
                                                                                end
                                                                        end;
                                                                        false -> case (Hn =:= "mv-let") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                                                al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                                                                true -> nil;
                                                                                false ->
                                                                                    Nact_1 = case (al_truthy(Active) andalso al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) of
                                                                                        true -> nil;
                                                                                        false -> Active
                                                                                    end,
                                                                                    Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                    S1_3 = xa_o2_mlin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact_1, Nshad_1, Canread, Rem),
                                                                                    xa_o2_mlin_loop(
                                                                                        al_cons([al_nth(1, Args), nil, Active, Shad, Canread], S1_3),
                                                                                        Fname,
                                                                                        Arity,
                                                                                        K,
                                                                                        Funs,
                                                                                        HasReuse
                                                                                    )
                                                                            end;
                                                                            false -> case (Hn =:= "lambda") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                    (al_truthy(Active) andalso
                                                                                        (not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                        al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active)))) of
                                                                                    true -> nil;
                                                                                    false ->
                                                                                        Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                                        xa_o2_mlin_loop(
                                                                                            xa_o2_mlin_push_nontail(al_cdr(Args), nil, Nshad_2, Canread, Rem),
                                                                                            Fname,
                                                                                            Arity,
                                                                                            K,
                                                                                            Funs,
                                                                                            HasReuse
                                                                                        )
                                                                                end;
                                                                                false -> case (Hn =:= "__xa_setq") of
                                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                        al_null(is_atom(al_car(Args))) orelse
                                                                                        al_null(al_pairp(al_cdr(Args)))) of
                                                                                        true -> nil;
                                                                                        false -> case (al_truthy(Active) andalso (al_str(al_car(Args)) =:= Active)) of
                                                                                            true -> nil;
                                                                                            false -> xa_o2_mlin_loop(
                                                                                                al_cons([al_nth(1, Args), nil, Active, Shad, Canread], Rem),
                                                                                                Fname,
                                                                                                Arity,
                                                                                                K,
                                                                                                Funs,
                                                                                                HasReuse
                                                                                            )
                                                                                        end
                                                                                    end;
                                                                                    false -> Sr = case al_truthy(Active) of
                                                                                        true -> xa_o2_mlin_safe_read_push(Hn, Args, Active, Shad, Funs, Canread, Rem);
                                                                                        false -> nil
                                                                                    end,
                                                                                    case al_null((Sr =:= nil orelse Sr =:= [])) of
                                                                                        true -> xa_o2_mlin_loop(al_cdr(Sr), Fname, Arity, K, Funs, HasReuse);
                                                                                        false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                            true -> case ((Tail =:= nil orelse Tail =:= []) orelse
                                                                                                (Active =:= nil orelse Active =:= []) orelse
                                                                                                (Canread =:= nil orelse Canread =:= []) orelse
                                                                                                (not (xa_list_len(Args) =:= Arity))) of
                                                                                                true -> nil;
                                                                                                false ->
                                                                                                    Akres = xa_o2_mlin_self_arg_k(al_nth(K, Args), Active, Shad, Funs),
                                                                                                    case (Akres =:= nil orelse Akres =:= []) of
                                                                                                        true -> nil;
                                                                                                        false ->
                                                                                                            Kind = al_car(Akres),
                                                                                                            Nreuse = case (Kind =:= 1) of
                                                                                                                true -> true;
                                                                                                                false -> HasReuse
                                                                                                            end,
                                                                                                            S1_4 = xa_o2_mlin_push_other_args(Args, 0, K, Active, Shad, Rem),
                                                                                                            S2_1 = case (Kind =:= 0) of
                                                                                                                true -> S1_4;
                                                                                                                false -> xa_o2_mlin_push_nontail(al_cdr(Akres), Active, Shad, nil, S1_4)
                                                                                                            end,
                                                                                                            xa_o2_mlin_loop(S2_1, Fname, Arity, K, Funs, Nreuse)
                                                                                                    end
                                                                                            end;
                                                                                            false -> xa_o2_mlin_loop(
                                                                                                xa_o2_mlin_push_nontail(Args, Active, Shad, Canread, Rem),
                                                                                                Fname,
                                                                                                Arity,
                                                                                                K,
                                                                                                Funs,
                                                                                                HasReuse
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
                    end
                end
            end
    end.

%% Verifies whether parameter `k` of a function satisfies FBIP HAMT map linear ownership across its body.
xa_o2_check_mlin_body(Fname, Arity, K, Pname, Params, Body, Funs) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_mlin_loop(
        xa_o2_mlin_push_seq(Body, true, Pname, Shad0, true, nil),
        Fname,
        Arity,
        K,
        Funs,
        nil
    ).

%% Computes initial per-parameter FBIP HAMT map candidate flags for unmutated, uncaptured parameters.
xa_o2_mlin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Funs, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case al_null(xa_sb_has_p(Pn, Mset)) of
                true ->
                    case al_null(xa_sb_has_p(Pn, Cset)) of
                        true ->
                            xa_o2_check_mlin_body(Fname, Arity, Idx, Pn, Allparams, Body, Funs);
                        false -> nil
                    end;
                false -> nil
            end,
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_mlin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                Funs,
                al_cons(Flg, Acc)
            )
    end.

%% Intersects an external call site's fresh-map proofs against a callee's HAMT map FBIP parameter flags.
xa_o2_mlin_merge_ext(Args, Flags, Shad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_o2_mlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc));
                false -> case al_truthy(xa_o2_fresh_map_p(al_car(Args), Shad, Mod)) of
                    true -> xa_o2_mlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(1, Acc));
                    false -> xa_o2_mlin_merge_ext(al_cdr(Args), al_cdr(Flags), Shad, Mod, al_cons(0, Acc))
                end
            end
    end.

%% Intersects self-call arguments against HAMT map FBIP flags, accepting fresh maps or unshadowed
%% parameter pass-through/`map-put`/`put` updates.
xa_o2_mlin_merge_self(Args, Params, Flags, Shad, Lshad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            A0 = al_car(Args),
            Pn = al_str(al_car(Params)),
            case (Flg =:= 0) of
                true -> xa_o2_mlin_merge_self(
                    al_cdr(Args),
                    al_cdr(Params),
                    al_cdr(Flags),
                    Shad,
                    Lshad,
                    Mod,
                    al_cons(0, Acc)
                );
                false -> case (al_truthy(xa_o2_fresh_map_p(A0, Shad, Mod)) orelse
                    (al_null(xa_sb_has_p(Pn, Lshad)) andalso
                        (not al_null(xa_o2_mlin_self_arg_k(A0, Pn, Shad, xa_cmod_xcmfuns(Mod)))))) of
                    true -> xa_o2_mlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(1, Acc)
                    );
                    false -> xa_o2_mlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(0, Acc)
                    )
                end
            end
    end.

%% Records a direct call site against the HAMT map FBIP table, marking escape on arity mismatch and
%% validating both external and self-calls.
xa_o2_mlin_record_call(Hname, Args, Curfn, Shad, Lshad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Nflags = xa_o2_mlin_merge_self(Args, al_nth(2, Frec), al_nth(2, Ent), Shad, Lshad, Mod, nil),
                            xa_sb_put(Hname, [al_nth(0, Ent), 0, Nflags], Tbl);
                            false -> Nflags_1 = xa_o2_mlin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags_1], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all callers pass fresh or linear maps to HAMT map FBIP callees.
xa_o2_mlin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Shad = al_nth(1, Top),
            Lshad = al_nth(2, Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_mlin_scan_loop(xa_o2_rlin_push3(Expr, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_mlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                false -> case (Hn =:= "case") of
                                    true -> xa_o2_mlin_scan_loop(
                                        al_cons([al_car(Args), Shad, Lshad], xa_o2_rlin_push_case3(al_cdr(Args), Shad, Lshad, Rem)),
                                        Curfn,
                                        Mod,
                                        Tbl
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        S1 = xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Rem),
                                        Bnames = xa_o2_let_bnd_names(Bnds, nil),
                                        Nshad = xa_sym_set_add_list(Bnames, Shad),
                                        Nlshad = xa_sym_set_add_list(Bnames, Lshad),
                                        xa_o2_mlin_scan_loop(xa_o2_rlin_push3(al_cdr(Args), Nshad, Nlshad, S1), Curfn, Mod, Tbl);
                                        false -> case (Hn =:= "let*") of
                                            true -> Res = xa_o2_rlin_scan_letstar(al_car(Args), Shad, Lshad, Rem),
                                            xa_o2_mlin_scan_loop(
                                                xa_o2_rlin_push3(al_cdr(Args), al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)),
                                                Curfn,
                                                Mod,
                                                Tbl
                                            );
                                            false -> case (Hn =:= "mv-let") of
                                                true -> S1_1 = al_cons([al_nth(1, Args), Shad, Lshad], Rem),
                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                Nlshad_1 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                xa_o2_mlin_scan_loop(
                                                    xa_o2_rlin_push3(al_cdr(al_cdr(Args)), Nshad_1, Nlshad_1, S1_1),
                                                    Curfn,
                                                    Mod,
                                                    Tbl
                                                );
                                                false -> case (Hn =:= "lambda") of
                                                    true -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                    Nlshad_2 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                    xa_o2_mlin_scan_loop(xa_o2_rlin_push3(al_cdr(Args), Nshad_2, Nlshad_2, Rem), Curfn, Mod, Tbl);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_mlin_scan_loop(xa_o2_rlin_push_cond3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_o2_mlin_scan_loop(al_cons([al_nth(1, Args), Shad, Lshad], Rem), Curfn, Mod, Tbl);
                                                            false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                                true -> xa_o2_mlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                                                false -> Tbl
                                                            end,
                                                            xa_o2_mlin_scan_loop(xa_o2_rlin_push3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2)
                                                        end
                                                    end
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

%% Scans every function body in the module to validate callers of HAMT map FBIP candidates.
xa_o2_mlin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_mlin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_o2_rlin_push3(Body, Shad0, nil, nil),
                    Tbl2 = xa_o2_mlin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_mlin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Extracts proven HAMT map linear-ownership parameter lists for called, non-escaped functions.
xa_o2_mlin_finalize(Names, Funs, Rawtbl, Out) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Out;
        false ->
            Fn = al_car(Names),
            Hit = xa_sb_get(Fn, Rawtbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_o2_mlin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                false ->
                    Ent = al_cdr(Hit),
                    case ((al_nth(0, Ent) =:= 1) andalso (al_nth(1, Ent) =:= 0)) of
                        true ->
                            Params = al_nth(2, al_cdr(xa_sb_get(Fn, Funs))),
                            Pnames = xa_o2_lin_collect_names(Params, al_nth(2, Ent), nil),
                            case (Pnames =:= nil orelse Pnames =:= []) of
                                true -> xa_o2_mlin_finalize(al_cdr(Names), Funs, Rawtbl, Out);
                                false -> xa_o2_mlin_finalize(al_cdr(Names), Funs, Rawtbl, xa_sb_put(Fn, Pnames, Out))
                            end;
                        false -> xa_o2_mlin_finalize(al_cdr(Names), Funs, Rawtbl, Out)
                    end
            end
    end.

%% Disables FBIP in-place `reverse` analysis module-wide if any user function shadows `cons`, `reverse`,
%% `null`, `pairp`, `list`, or `values`.
xa_o2_rlin_ops_shadowed_p(Funs) ->
    ((not al_null(xa_sb_get("cons", Funs))) orelse
        (not al_null(xa_sb_get("reverse", Funs))) orelse
        (not al_null(xa_sb_get("null", Funs))) orelse
        (not al_null(xa_sb_get("pairp", Funs))) orelse
        (not al_null(xa_sb_get("list", Funs))) orelse
        (not al_null(xa_sb_get("values", Funs)))).

%% Pushes a sequence onto the FBIP `rlin` stack, passing `tail` only to the last expression.
xa_o2_rlin_push_seq(Xs, Tail, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Tail, Active, Shad], Stk);
            false -> xa_o2_rlin_push_seq(al_cdr(Xs), Tail, Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
        end
    end.

%% Pushes non-tail expressions onto the FBIP `rlin` stack.
xa_o2_rlin_push_nontail(Xs, Active, Shad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_rlin_push_nontail(al_cdr(Xs), Active, Shad, al_cons([al_car(Xs), nil, Active, Shad], Stk))
    end.

%% Collects all arguments of a self-TCO call except the accumulator at parameter index `k`.
xa_o2_rlin_other_args(Args, Idx, K, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Idx =:= K) of
            true -> xa_o2_rlin_other_args(al_cdr(Args), (Idx + 1), K, Acc);
            false -> xa_o2_rlin_other_args(al_cdr(Args), (Idx + 1), K, al_cons(al_car(Args), Acc))
        end
    end.

%% Validates and pushes `cond` tests (non-tail) and clause bodies onto the FBIP `rlin` stack.
xa_o2_rlin_push_cond(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    S1 = case al_pairp(al_cdr(Cl)) of
                        true -> xa_o2_rlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk);
                        false -> Stk
                    end,
                    xa_o2_rlin_push_cond(al_cdr(Cls), Tail, Active, Shad, al_cons([al_car(Cl), nil, Active, Shad], S1))
            end
    end.

%% Validates and pushes `case` clause bodies onto the FBIP `rlin` stack.
xa_o2_rlin_push_case(Cls, Tail, Active, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    xa_o2_rlin_push_case(
                        al_cdr(Cls),
                        Tail,
                        Active,
                        Shad,
                        xa_o2_rlin_push_seq(al_cdr(Cl), Tail, Active, Shad, Stk)
                    )
            end
    end.

%% Sequentially queues `let*` RHSs and tracks shadowing of the active FBIP `rlin` accumulator.
xa_o2_rlin_letstar_step(Bnds, Lbody, Tail, Active, Shad, Rem) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_o2_rlin_push_seq(Lbody, Tail, Active, Shad, Rem));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(is_atom(al_car(B0))) orelse
                al_null(al_pairp(al_cdr(B0)))) of
                true -> nil;
                false ->
                    V0 = al_str(al_car(B0)),
                    Nact = case (al_truthy(Active) andalso (V0 =:= Active)) of
                        true -> nil;
                        false -> Active
                    end,
                    Nshad = xa_avl_put(V0, true, Shad),
                    xa_o2_rlin_letstar_step(
                        al_cdr(Bnds),
                        Lbody,
                        Tail,
                        Nact,
                        Nshad,
                        al_cons([al_nth(1, B0), nil, Active, Shad], Rem)
                    )
            end
    end.

%% Recognizes `(cons elem active)` accumulator extension in a self-TCO call.
xa_o2_rlin_cons_of_p(Expr, Active, Shad) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true ->
            case is_atom(al_car(Expr)) of
                true ->
                    case (al_str(al_car(Expr)) =:= "cons") of
                        true ->
                            case al_null(xa_sb_has_p("cons", Shad)) of
                                true ->
                                    case (xa_list_len(al_cdr(Expr)) =:= 2) of
                                        true ->
                                            xa_o2_is_var_p(al_nth(2, Expr), Active);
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

%% Recognizes `(reverse active)` in tail position for in-place destructive list reversal.
xa_o2_rlin_rev_of_p(Expr, Active, Shad) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true ->
            case is_atom(al_car(Expr)) of
                true ->
                    case (al_str(al_car(Expr)) =:= "reverse") of
                        true ->
                            case al_null(xa_sb_has_p("reverse", Shad)) of
                                true ->
                                    case (xa_list_len(al_cdr(Expr)) =:= 1) of
                                        true ->
                                            xa_o2_is_var_p(al_nth(1, Expr), Active);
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

%% Splits a tail `(values ...)` arg list to verify `(reverse active)` occurs at most once alongside
%% non-aliasing siblings.
xa_o2_rlin_values_split(Args, Active, Shad, Revseen, Others) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Revseen, lists:reverse(Others));
        false ->
            A = al_car(Args),
            case ((Revseen =:= nil orelse Revseen =:= []) andalso
                al_truthy(xa_o2_rlin_rev_of_p(A, Active, Shad))) of
                true -> xa_o2_rlin_values_split(al_cdr(Args), Active, Shad, true, Others);
                false -> xa_o2_rlin_values_split(al_cdr(Args), Active, Shad, Revseen, al_cons(A, Others))
            end
    end.

%% Whitelist of non-escaping predicates (`null`, `pairp`) permitted on an active `rlin` accumulator.
xa_o2_rlin_safe_pred_p(Hn, Args, Active, Shad) ->
    case al_null(xa_sb_has_p(Hn, Shad)) of
        true ->
            case (xa_list_len(Args) =:= 1) of
                true ->
                    case ((Hn =:= "null") orelse (Hn =:= "pairp")) of
                        true ->
                            xa_o2_is_var_p(al_car(Args), Active);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Explicit-stack FBIP `rlin` verifier proving an accumulator is only extended via `cons`, never escapes,
%% and ends in tail `reverse`.
xa_o2_rlin_loop(Stk, Fname, Arity, K, HasRev) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> HasRev;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Tail = al_nth(1, It),
            Active = al_nth(2, It),
            Shad = al_nth(3, It),
            case (Active =:= nil orelse Active =:= []) of
                true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                false -> case is_atom(Expr) of
                    true -> case (al_str(Expr) =:= Active) of
                        true -> nil;
                        false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> xa_o2_rlin_loop(xa_o2_rlin_push_nontail(Expr, Active, Shad, Rem), Fname, Arity, K, HasRev);
                            false ->
                                Hn = al_str(Hd),
                                case (Hn =:= Active) of
                                    true -> nil;
                                    false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                        true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                                        false -> case (Hn =:= "with-arena") of
                                            true -> case al_truthy(xa_exprs_use_var_p(Args, Active)) of
                                                true -> nil;
                                                false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                                            end;
                                            false -> case (Hn =:= "__xa_uniq") of
                                                true -> xa_o2_rlin_loop(
                                                    case al_pairp(al_cdr(Args)) of
                                                        true -> al_cons([al_nth(1, Args), Tail, Active, Shad], Rem);
                                                        false -> Rem
                                                    end,
                                                    Fname,
                                                    Arity,
                                                    K,
                                                    HasRev
                                                );
                                                false -> case (Hn =:= "if") of
                                                    true -> Argc = xa_list_len(Args),
                                                    case (Argc =:= 2) of
                                                        true -> S1 = al_cons([al_nth(1, Args), Tail, Active, Shad], Rem),
                                                        xa_o2_rlin_loop(al_cons([al_car(Args), nil, Active, Shad], S1), Fname, Arity, K, HasRev);
                                                        false -> case (Argc =:= 3) of
                                                            true -> S1_1 = al_cons([al_nth(2, Args), Tail, Active, Shad], Rem),
                                                            S2 = al_cons([al_nth(1, Args), Tail, Active, Shad], S1_1),
                                                            xa_o2_rlin_loop(al_cons([al_car(Args), nil, Active, Shad], S2), Fname, Arity, K, HasRev);
                                                            false -> nil
                                                        end
                                                    end;
                                                    false -> case (Hn =:= "progn") of
                                                        true -> xa_o2_rlin_loop(xa_o2_rlin_push_seq(Args, Tail, Active, Shad, Rem), Fname, Arity, K, HasRev);
                                                        false -> case (Hn =:= "cond") of
                                                            true -> Cr = xa_o2_rlin_push_cond(Args, Tail, Active, Shad, Rem),
                                                            case (Cr =:= nil orelse Cr =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_rlin_loop(al_cdr(Cr), Fname, Arity, K, HasRev)
                                                            end;
                                                            false -> case (Hn =:= "case") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Cr_1 = xa_o2_rlin_push_case(
                                                                            al_cdr(Args),
                                                                            Tail,
                                                                            Active,
                                                                            Shad,
                                                                            al_cons([al_car(Args), nil, Active, Shad], Rem)
                                                                        ),
                                                                        case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                                            true -> nil;
                                                                            false -> xa_o2_rlin_loop(al_cdr(Cr_1), Fname, Arity, K, HasRev)
                                                                        end
                                                                end;
                                                                false -> case (Hn =:= "let") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                        al_null(al_pairp(al_cdr(Args))) orelse
                                                                        al_null(xa_o2_vlin_let_bnds_ok_p(al_car(Args)))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            Bnds = al_car(Args),
                                                                            Bnames = xa_o2_let_bnd_names(Bnds, nil),
                                                                            Nact = case al_truthy(xa_euv_sym_in_list_p(Bnames, Active)) of
                                                                                true -> nil;
                                                                                false -> Active
                                                                            end,
                                                                            Nshad = xa_sym_set_add_list(Bnames, Shad),
                                                                            S1_2 = xa_o2_rlin_push_seq(al_cdr(Args), Tail, Nact, Nshad, Rem),
                                                                            xa_o2_rlin_loop(
                                                                                xa_o2_rlin_push_nontail(xa_o2_collect_rhss(Bnds, nil), Active, Shad, S1_2),
                                                                                Fname,
                                                                                Arity,
                                                                                K,
                                                                                HasRev
                                                                            )
                                                                    end;
                                                                    false -> case (Hn =:= "let*") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Lr = xa_o2_rlin_letstar_step(al_car(Args), al_cdr(Args), Tail, Active, Shad, Rem),
                                                                                case (Lr =:= nil orelse Lr =:= []) of
                                                                                    true -> nil;
                                                                                    false -> xa_o2_rlin_loop(al_cdr(Lr), Fname, Arity, K, HasRev)
                                                                                end
                                                                        end;
                                                                        false -> case (Hn =:= "mv-let") of
                                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                                                al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                                                al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                                true -> nil;
                                                                                false ->
                                                                                    Vars = al_car(Args),
                                                                                    Nact_1 = case al_truthy(xa_euv_sym_in_list_p(Vars, Active)) of
                                                                                        true -> nil;
                                                                                        false -> Active
                                                                                    end,
                                                                                    Nshad_1 = xa_sym_set_add_list(Vars, Shad),
                                                                                    S1_3 = xa_o2_rlin_push_seq(al_cdr(al_cdr(Args)), Tail, Nact_1, Nshad_1, Rem),
                                                                                    xa_o2_rlin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], S1_3), Fname, Arity, K, HasRev)
                                                                            end;
                                                                            false -> case (Hn =:= "lambda") of
                                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                                                    true -> nil;
                                                                                    false -> case ((not al_truthy(xa_euv_sym_in_list_p(al_car(Args), Active))) andalso
                                                                                        al_truthy(xa_exprs_use_var_p(al_cdr(Args), Active))) of
                                                                                        true -> nil;
                                                                                        false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                                                                                    end
                                                                                end;
                                                                                false -> case (Hn =:= "__xa_setq") of
                                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                                        al_null(is_atom(al_car(Args))) orelse
                                                                                        al_null(al_pairp(al_cdr(Args)))) of
                                                                                        true -> nil;
                                                                                        false -> case (al_str(al_car(Args)) =:= Active) of
                                                                                            true -> nil;
                                                                                            false -> xa_o2_rlin_loop(al_cons([al_nth(1, Args), nil, Active, Shad], Rem), Fname, Arity, K, HasRev)
                                                                                        end
                                                                                    end;
                                                                                    false -> case (Hn =:= "__xa_while") of
                                                                                        true -> case al_truthy(xa_exprs_use_var_p(Args, Active)) of
                                                                                            true -> nil;
                                                                                            false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev)
                                                                                        end;
                                                                                        false -> case al_truthy(xa_o2_rlin_safe_pred_p(Hn, Args, Active, Shad)) of
                                                                                            true -> xa_o2_rlin_loop(Rem, Fname, Arity, K, HasRev);
                                                                                            false -> case al_truthy(xa_o2_rlin_rev_of_p(Expr, Active, Shad)) of
                                                                                                true -> case (Tail =:= nil orelse Tail =:= []) of
                                                                                                    true -> nil;
                                                                                                    false -> xa_o2_rlin_loop(Rem, Fname, Arity, K, true)
                                                                                                end;
                                                                                                false -> case ((Hn =:= "values") andalso al_truthy(Tail) andalso al_null(xa_sb_has_p("values", Shad))) of
                                                                                                    true -> Vr = xa_o2_rlin_values_split(Args, Active, Shad, nil, nil),
                                                                                                    case al_truthy(al_car(Vr)) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_exprs_use_var_p(al_cdr(Vr), Active)) of
                                                                                                                true -> nil;
                                                                                                                false -> xa_o2_rlin_loop(xa_o2_rlin_push_nontail(al_cdr(Vr), Active, Shad, Rem), Fname, Arity, K, true)
                                                                                                            end;
                                                                                                        false -> xa_o2_rlin_loop(xa_o2_rlin_push_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasRev)
                                                                                                    end;
                                                                                                    false -> case ((Hn =:= Fname) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                                                                        true -> case ((Tail =:= nil orelse Tail =:= []) orelse (not (xa_list_len(Args) =:= Arity))) of
                                                                                                            true -> nil;
                                                                                                            false ->
                                                                                                                Ak = al_nth(K, Args),
                                                                                                                Others = xa_o2_rlin_other_args(Args, 0, K, nil),
                                                                                                                case al_truthy(xa_o2_is_var_p(Ak, Active)) of
                                                                                                                    true -> case al_truthy(xa_exprs_use_var_p(Others, Active)) of
                                                                                                                        true -> nil;
                                                                                                                        false -> xa_o2_rlin_loop(xa_o2_rlin_push_nontail(Others, Active, Shad, Rem), Fname, Arity, K, HasRev)
                                                                                                                    end;
                                                                                                                    false -> case al_truthy(xa_o2_rlin_cons_of_p(Ak, Active, Shad)) of
                                                                                                                        true -> E = al_nth(1, Ak),
                                                                                                                        case (al_truthy(xa_exprs_use_var_p([E], Active)) orelse
                                                                                                                            al_truthy(xa_exprs_use_var_p(Others, Active))) of
                                                                                                                            true -> nil;
                                                                                                                            false ->
                                                                                                                                xa_o2_rlin_loop(
                                                                                                                                    xa_o2_rlin_push_nontail(al_cons(E, Others), Active, Shad, Rem),
                                                                                                                                    Fname,
                                                                                                                                    Arity,
                                                                                                                                    K,
                                                                                                                                    HasRev
                                                                                                                                )
                                                                                                                        end;
                                                                                                                        false -> nil
                                                                                                                    end
                                                                                                                end
                                                                                                        end;
                                                                                                        false -> xa_o2_rlin_loop(xa_o2_rlin_push_nontail(Args, Active, Shad, Rem), Fname, Arity, K, HasRev)
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Verifies whether parameter `k` qualifies for FBIP in-place `reverse` across its function body.
xa_o2_check_rlin_body(Fname, Arity, K, Pname, Params, Body) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_rlin_loop(xa_o2_rlin_push_seq(Body, true, Pname, Shad0, nil), Fname, Arity, K, nil).

%% Counts occurrences of a parameter name to reject duplicate parameter names in `rlin` candidates.
xa_o2_rlin_count_sym(Pn, Params, Cnt) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Cnt;
        false -> case (al_str(al_car(Params)) =:= Pn) of
            true -> xa_o2_rlin_count_sym(Pn, al_cdr(Params), (Cnt + 1));
            false -> xa_o2_rlin_count_sym(Pn, al_cdr(Params), Cnt)
        end
    end.

%% Computes initial per-parameter `rlin` candidate flags for unique, unmutated, uncaptured parameters.
xa_o2_rlin_init_flags(Fname, Arity, Params, Idx, Allparams, Body, Mset, Cset, Has1, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case al_truthy(Has1) of
                true -> al_cons(true, lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Pn = al_str(al_car(Params)),
            Ok = case (not (Pn =:= "nil")) of
                true ->
                    case (not (Pn =:= "t")) of
                        true ->
                            case al_null(xa_sb_has_p(Pn, Mset)) of
                                true ->
                                    case al_null(xa_sb_has_p(Pn, Cset)) of
                                        true ->
                                            case (xa_o2_rlin_count_sym(Pn, Allparams, 0) =:= 1) of
                                                true ->
                                                    xa_o2_check_rlin_body(Fname, Arity, Idx, Pn, Allparams, Body);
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
            Flg = case al_truthy(Ok) of
                true -> 1;
                false -> 0
            end,
            Nh = case al_truthy(Ok) of
                true -> true;
                false -> Has1
            end,
            xa_o2_rlin_init_flags(
                Fname,
                Arity,
                al_cdr(Params),
                (Idx + 1),
                Allparams,
                Body,
                Mset,
                Cset,
                Nh,
                al_cons(Flg, Acc)
            )
    end.

%% Pushes expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
xa_o2_rlin_push3(Xs, Shad, Lshad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_rlin_push3(al_cdr(Xs), Shad, Lshad, al_cons([al_car(Xs), Shad, Lshad], Stk))
    end.

%% Pushes `let` initializer RHSs paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xa_o2_rlin_push_rhss3(al_cdr(Bnds), Shad, Lshad, al_cons([al_nth(1, B), Shad, Lshad], Stk));
                false -> xa_o2_rlin_push_rhss3(al_cdr(Bnds), Shad, Lshad, Stk)
            end
    end.

%% Pushes all `cond` clause expressions paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
xa_o2_rlin_push_cond3(Cls, Shad, Lshad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_rlin_push_cond3(al_cdr(Cls), Shad, Lshad, xa_o2_rlin_push3(Cl, Shad, Lshad, Stk));
                false -> xa_o2_rlin_push_cond3(al_cdr(Cls), Shad, Lshad, Stk)
            end
    end.

%% Pushes all `case` clause bodies paired with `(shad lshad)` onto the `rlin` call-site scanner stack.
xa_o2_rlin_push_case3(Cls, Shad, Lshad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_rlin_push_case3(al_cdr(Cls), Shad, Lshad, xa_o2_rlin_push3(al_cdr(Cl), Shad, Lshad, Stk));
                false -> xa_o2_rlin_push_case3(al_cdr(Cls), Shad, Lshad, Stk)
            end
    end.

%% Queues `let*` RHSs while extending both `shad` and local-shadow `lshad` for `rlin` call-site scanning.
xa_o2_rlin_scan_letstar(Bnds, Shad, Lshad, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Shad, Lshad, Stk];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> xa_o2_rlin_scan_letstar(al_cdr(Bnds), Shad, Lshad, Stk);
                false ->
                    S1 = al_cons([al_nth(1, B), Shad, Lshad], Stk),
                    Vn = al_str(xa_mac_bnd_var(B)),
                    xa_o2_rlin_scan_letstar(al_cdr(Bnds), xa_avl_put(Vn, true, Shad), xa_avl_put(Vn, true, Lshad), S1)
            end
    end.

%% Tests whether a self-call passes accumulator `pn` directly or via `(cons _ pn)`.
xa_o2_rlin_self_pass_p(Arg, Pn, Shad) ->
    case xa_o2_is_var_p(Arg, Pn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_o2_rlin_cons_of_p(Arg, Pn, Shad)
    end.

%% Intersects self-call arguments against `rlin` flags, accepting fresh spines or unshadowed `pn`/`(cons _
%% pn)` pass-through.
xa_o2_rlin_merge_self(Args, Params, Flags, Shad, Lshad, Mod, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            A0 = al_car(Args),
            Pn = al_str(al_car(Params)),
            case (Flg =:= 0) of
                true -> xa_o2_rlin_merge_self(
                    al_cdr(Args),
                    al_cdr(Params),
                    al_cdr(Flags),
                    Shad,
                    Lshad,
                    Mod,
                    al_cons(0, Acc)
                );
                false -> case (al_truthy(xa_o2_fresh_spine_p(A0, Shad, Mod)) orelse
                    (al_null(xa_sb_has_p(Pn, Lshad)) andalso al_truthy(xa_o2_rlin_self_pass_p(A0, Pn, Shad)))) of
                    true -> xa_o2_rlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(1, Acc)
                    );
                    false -> xa_o2_rlin_merge_self(
                        al_cdr(Args),
                        al_cdr(Params),
                        al_cdr(Flags),
                        Shad,
                        Lshad,
                        Mod,
                        al_cons(0, Acc)
                    )
                end
            end
    end.

%% Records a direct call site against the `rlin` table, verifying fresh spines on external calls and
%% pass-through on self-calls.
xa_o2_rlin_record_call(Hname, Args, Curfn, Shad, Lshad, Mod, Tbl) ->
    Hit = xa_sb_get(Hname, Tbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Tbl;
        false ->
            Ent = al_cdr(Hit),
            case (al_nth(1, Ent) =:= 1) of
                true -> Tbl;
                false ->
                    Frec = al_cdr(xa_sb_get(Hname, xa_cmod_xcmfuns(Mod))),
                    case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                        true -> xa_fp_mark_escape(Hname, Tbl);
                        false -> case (Hname =:= Curfn) of
                            true -> Nflags = xa_o2_rlin_merge_self(Args, al_nth(2, Frec), al_nth(2, Ent), Shad, Lshad, Mod, nil),
                            xa_sb_put(Hname, [al_nth(0, Ent), 0, Nflags], Tbl);
                            false -> Nflags_1 = xa_o2_lin_merge_ext(Args, al_nth(2, Ent), Shad, Mod, nil),
                            xa_sb_put(Hname, [1, 0, Nflags_1], Tbl)
                        end
                    end
            end
    end.

%% Explicit-stack call-site and escape scanner verifying all callers supply freshly owned spines to `rlin` callees.
xa_o2_rlin_scan_loop(Stk, Curfn, Mod, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Shad = al_nth(1, Top),
            Lshad = al_nth(2, Top),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case al_null(xa_sb_has_p(Nm, Shad)) of
                    true -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, xa_fp_mark_escape(Nm, Tbl));
                    false -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_rlin_scan_loop(xa_o2_rlin_push3(Expr, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_rlin_scan_loop(Rem, Curfn, Mod, Tbl);
                                false -> case (Hn =:= "case") of
                                    true -> xa_o2_rlin_scan_loop(
                                        al_cons([al_car(Args), Shad, Lshad], xa_o2_rlin_push_case3(al_cdr(Args), Shad, Lshad, Rem)),
                                        Curfn,
                                        Mod,
                                        Tbl
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> Bnds = al_car(Args),
                                        S1 = xa_o2_rlin_push_rhss3(Bnds, Shad, Lshad, Rem),
                                        Bnames = xa_o2_let_bnd_names(Bnds, nil),
                                        Nshad = xa_sym_set_add_list(Bnames, Shad),
                                        Nlshad = xa_sym_set_add_list(Bnames, Lshad),
                                        xa_o2_rlin_scan_loop(xa_o2_rlin_push3(al_cdr(Args), Nshad, Nlshad, S1), Curfn, Mod, Tbl);
                                        false -> case (Hn =:= "let*") of
                                            true -> Res = xa_o2_rlin_scan_letstar(al_car(Args), Shad, Lshad, Rem),
                                            xa_o2_rlin_scan_loop(
                                                xa_o2_rlin_push3(al_cdr(Args), al_nth(0, Res), al_nth(1, Res), al_nth(2, Res)),
                                                Curfn,
                                                Mod,
                                                Tbl
                                            );
                                            false -> case (Hn =:= "mv-let") of
                                                true -> S1_1 = al_cons([al_nth(1, Args), Shad, Lshad], Rem),
                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                Nlshad_1 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                xa_o2_rlin_scan_loop(
                                                    xa_o2_rlin_push3(al_cdr(al_cdr(Args)), Nshad_1, Nlshad_1, S1_1),
                                                    Curfn,
                                                    Mod,
                                                    Tbl
                                                );
                                                false -> case (Hn =:= "lambda") of
                                                    true -> Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                    Nlshad_2 = xa_sym_set_add_list(al_car(Args), Lshad),
                                                    xa_o2_rlin_scan_loop(xa_o2_rlin_push3(al_cdr(Args), Nshad_2, Nlshad_2, Rem), Curfn, Mod, Tbl);
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_o2_rlin_scan_loop(xa_o2_rlin_push_cond3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_o2_rlin_scan_loop(al_cons([al_nth(1, Args), Shad, Lshad], Rem), Curfn, Mod, Tbl);
                                                            false -> Tbl2 = case al_null(xa_sb_has_p(Hn, Shad)) of
                                                                true -> xa_o2_rlin_record_call(Hn, Args, Curfn, Shad, Lshad, Mod, Tbl);
                                                                false -> Tbl
                                                            end,
                                                            xa_o2_rlin_scan_loop(xa_o2_rlin_push3(Args, Shad, Lshad, Rem), Curfn, Mod, Tbl2)
                                                        end
                                                    end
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

%% Scans every function body in the module to validate callers of FBIP `rlin` candidates.
xa_o2_rlin_scan_defuns(Names, Mod, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Body = al_nth(3, Frec),
            case al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl)) of
                true -> xa_o2_rlin_scan_defuns(al_cdr(Names), Mod, Tbl);
                false ->
                    Shad0 = xa_sym_set_add_list(al_nth(2, Frec), nil),
                    Stk0 = xa_o2_rlin_push3(Body, Shad0, nil, nil),
                    Tbl2 = xa_o2_rlin_scan_loop(Stk0, Fn, Mod, Tbl),
                    xa_o2_rlin_scan_defuns(al_cdr(Names), Mod, Tbl2)
            end
    end.

%% Explicit-stack scan checking whether an AST constructs any unboxed `__xa_raw_f64_struct` or `__xa_raw_i64_struct`.
xa_o2_has_raw_struct_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> Nm = al_str(E),
                case ((Nm =:= "__xa_raw_f64_struct") orelse (Nm =:= "__xa_raw_i64_struct")) of
                    true -> true;
                    false -> xa_o2_has_raw_struct_loop(Rem)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> case (is_atom(al_car(E)) andalso
                        ((al_str(al_car(E)) =:= "quote") orelse (al_str(al_car(E)) =:= "__xa_vec_lit"))) of
                        true -> xa_o2_has_raw_struct_loop(Rem);
                        false -> xa_o2_has_raw_struct_loop([al_car(E) | al_cons(al_cdr(E), Rem)])
                    end;
                    false -> xa_o2_has_raw_struct_loop(Rem)
                end
            end
    end.

%% Scans all module functions to detect whether any raw unboxed struct is constructed.
xa_o2_has_raw_struct_defuns(Names, Funs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false ->
            Frec = al_cdr(xa_sb_get(al_car(Names), Funs)),
            case al_truthy(xa_o2_has_raw_struct_loop(al_nth(3, Frec))) of
                true -> true;
                false -> xa_o2_has_raw_struct_defuns(al_cdr(Names), Funs)
            end
    end.

%% Reports whether the module (or separate `.xao` build) may hold raw unboxed structs, guarding generic
%% `vec-ref` assumptions.
xa_o2_mod_has_raw_struct_p(Mod) ->
    case (al_len(xa_cmod_xcmobjpfx(Mod)) > 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_o2_has_raw_struct_defuns(xa_cmod_xcmfunord(Mod), xa_cmod_xcmfuns(Mod)) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_o2_has_raw_struct_loop(xa_cmod_xcmtops(Mod))
            end
    end.

%% Unary builtins guaranteed never to allocate heap memory or trigger GC.
xa_o2_noalloc_builtin1_p(Hn) ->
    xa_str_in(
        Hn,
        "car",
        "cdr",
        "cadr",
        "cddr",
        "caar",
        "cdar",
        "null",
        "not",
        "pairp",
        "symbolp",
        "stringp",
        "numberp",
        "vecp",
        "__xa_plain_vec_p",
        "mapp",
        "slicep",
        "pidp",
        "f64p",
        "i64-vecp",
        "f64-vecp",
        "f32-vecp",
        "i32-vecp",
        "u8-vecp",
        "functionp",
        "futurep",
        "fx-",
        "string-length",
        "vec-len",
        "map-len",
        "slice-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len",
        "u8-vec-sum",
        "len",
        "length",
        "char-code"
    ).

%% Binary builtins guaranteed never to allocate heap memory (limiting `vec-ref` to slot 0 tag reads where
%% boxing cannot occur).
xa_o2_noalloc_builtin2_p(Hn, Args, Hasraw) ->
    case (Hn =:= "vec-ref") of
        true -> (al_nth(1, Args) =:= 0);
        false ->
            xa_str_in(
                Hn,
                "eq",
                "fx+",
                "fx-",
                "fx*",
                "fx/",
                "fxmod",
                "fx<",
                "fx>",
                "fx<=",
                "fx>=",
                "fx=",
                "fxand",
                "fxor",
                "fxxor",
                "fxshl",
                "fxshr",
                "char-code-at",
                "byte",
                "bytes-skip-ws",
                "bytes-scan-atom",
                "i32-vec-ref",
                "u8-vec-ref"
            )
    end.

%% Dispatches non-allocating builtin checks by arity (1-arg, 2-arg, and 3-arg byte/u8-vec find).
xa_o2_noalloc_builtin_p(Hn, Args, Hasraw) ->
    Argc = xa_list_len(Args),
    case (Argc =:= 1) of
        true -> xa_o2_noalloc_builtin1_p(Hn);
        false -> case (Argc =:= 2) of
            true -> xa_o2_noalloc_builtin2_p(Hn, Args, Hasraw);
            false -> case (Argc =:= 3) of
                true ->
                    xa_str_in(Hn, "bytes-find-byte", "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p");
                false -> nil
            end
        end
    end.

%% Validates and pushes all `cond` test and body expressions onto the `-O2` non-allocating checker stack.
xa_o2_noalloc_push_cond(Cls, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false -> xa_o2_noalloc_push_cond(al_cdr(Cls), Shad, xa_push_exprs_with(Shad, Stk, Cl))
            end
    end.

%% Validates and pushes all `case` clause bodies onto the `-O2` non-allocating checker stack.
xa_o2_noalloc_push_case(Cls, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false -> xa_o2_noalloc_push_case(al_cdr(Cls), Shad, xa_push_exprs_with(Shad, Stk, al_cdr(Cl)))
            end
    end.

%% Sequentially pushes `let*` RHSs and extends `shad` for `-O2` non-allocating body analysis.
xa_o2_noalloc_letstar_step(Bnds, Lbody, Shad, Rem) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> al_cons(true, xa_push_exprs_with(Shad, Rem, Lbody));
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(is_atom(al_car(B0))) orelse
                al_null(al_pairp(al_cdr(B0)))) of
                true -> nil;
                false ->
                    Nshad = xa_avl_put(al_str(al_car(B0)), true, Shad),
                    xa_o2_noalloc_letstar_step(al_cdr(Bnds), Lbody, Nshad, al_cons(al_cons(al_nth(1, B0), Shad), Rem))
            end
    end.

%% Explicit-stack verifier checking that every call in a function body is a non-allocating builtin or in `curset`.
xa_o2_noalloc_body_loop(Stk, Funs, Curset, Hasraw) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Shad = al_cdr(Top),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_o2_noalloc_body_loop(Rem, Funs, Curset, Hasraw);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> nil;
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_o2_noalloc_body_loop(Rem, Funs, Curset, Hasraw);
                                false -> case ((Hn =:= "if") orelse
                                    (Hn =:= "progn") orelse
                                    (Hn =:= "and") orelse
                                    (Hn =:= "or") orelse
                                    (Hn =:= "values") orelse
                                    (Hn =:= "__xa_while")) of
                                    true -> xa_o2_noalloc_body_loop(xa_push_exprs_with(Shad, Rem, Args), Funs, Curset, Hasraw);
                                    false -> case (Hn =:= "cond") of
                                        true -> Cr = xa_o2_noalloc_push_cond(Args, Shad, Rem),
                                        case (Cr =:= nil orelse Cr =:= []) of
                                            true -> nil;
                                            false -> xa_o2_noalloc_body_loop(al_cdr(Cr), Funs, Curset, Hasraw)
                                        end;
                                        false -> case (Hn =:= "case") of
                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                true -> nil;
                                                false ->
                                                    Cr_1 = xa_o2_noalloc_push_case(al_cdr(Args), Shad, al_cons(al_cons(al_car(Args), Shad), Rem)),
                                                    case (Cr_1 =:= nil orelse Cr_1 =:= []) of
                                                        true -> nil;
                                                        false -> xa_o2_noalloc_body_loop(al_cdr(Cr_1), Funs, Curset, Hasraw)
                                                    end
                                            end;
                                            false -> case (Hn =:= "let") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                    al_null(al_pairp(al_cdr(Args))) orelse
                                                    al_null(xa_o2_vlin_let_bnds_ok_p(al_car(Args)))) of
                                                    true -> nil;
                                                    false ->
                                                        Bnds = al_car(Args),
                                                        S1 = xa_push_let_rhss(Bnds, Shad, Rem),
                                                        Nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(Bnds, nil), Shad),
                                                        xa_o2_noalloc_body_loop(xa_push_exprs_with(Nshad, S1, al_cdr(Args)), Funs, Curset, Hasraw)
                                                end;
                                                false -> case (Hn =:= "let*") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                        true -> nil;
                                                        false ->
                                                            Lr = xa_o2_noalloc_letstar_step(al_car(Args), al_cdr(Args), Shad, Rem),
                                                            case (Lr =:= nil orelse Lr =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_noalloc_body_loop(al_cdr(Lr), Funs, Curset, Hasraw)
                                                            end
                                                    end;
                                                    false -> case (Hn =:= "mv-let") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                            al_null(al_pairp(al_cdr(Args))) orelse
                                                            al_null(al_pairp(al_cdr(al_cdr(Args)))) orelse
                                                            al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                                            true -> nil;
                                                            false ->
                                                                Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                S1_1 = xa_push_exprs_with(Nshad_1, al_cons(al_cons(al_nth(1, Args), Shad), Rem), al_cdr(al_cdr(Args))),
                                                                xa_o2_noalloc_body_loop(S1_1, Funs, Curset, Hasraw)
                                                        end;
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                al_null(is_atom(al_car(Args))) orelse
                                                                al_null(al_pairp(al_cdr(Args))) orelse
                                                                (not al_null(al_cdr(al_cdr(Args))))) of
                                                                true -> nil;
                                                                false -> xa_o2_noalloc_body_loop(al_cons(al_cons(al_nth(1, Args), Shad), Rem), Funs, Curset, Hasraw)
                                                            end;
                                                            false -> case ((Hn =:= "lambda") orelse
                                                                (Hn =:= "catch-return") orelse
                                                                (Hn =:= "return-val") orelse
                                                                (Hn =:= "funcall") orelse
                                                                (Hn =:= "apply")) of
                                                                true -> nil;
                                                                false -> case (not al_null(xa_sb_has_p(Hn, Shad))) of
                                                                    true -> nil;
                                                                    false -> Frec = xa_sb_get_val(Hn, Funs),
                                                                    case (not (Frec =:= nil orelse Frec =:= [])) of
                                                                        true -> case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                                                                            true -> nil;
                                                                            false -> case (Curset =:= nil orelse Curset =:= []) of
                                                                                true -> case ((not (al_car(Frec) =:= 0)) andalso (not al_null(al_nth(3, Frec)))) of
                                                                                    true -> xa_o2_noalloc_body_loop(xa_push_exprs_with(Shad, Rem, Args), Funs, Curset, Hasraw);
                                                                                    false -> nil
                                                                                end;
                                                                                false -> case al_truthy(xa_sb_has_p(Hn, Curset)) of
                                                                                    true -> xa_o2_noalloc_body_loop(xa_push_exprs_with(Shad, Rem, Args), Funs, Curset, Hasraw);
                                                                                    false -> nil
                                                                                end
                                                                            end
                                                                        end;
                                                                        false -> case al_truthy(xa_o2_noalloc_builtin_p(Hn, Args, Hasraw)) of
                                                                            true -> xa_o2_noalloc_body_loop(xa_push_exprs_with(Shad, Rem, Args), Funs, Curset, Hasraw);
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

%% Checks whether a function body performs zero heap allocations under the current candidate `noalloc` set.
xa_o2_noalloc_body_ok_p(Params, Body, Funs, Curset, Hasraw) ->
    Shad0 = xa_sym_set_add_list(Params, nil),
    xa_o2_noalloc_body_loop(xa_push_exprs_with(Shad0, nil, Body), Funs, Curset, Hasraw).

%% Builds a per-function `(boxed cset mset)` cache table once for all non-empty function bodies in the module.
xa_o2_mres_build(Names, Funs, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            Body = case (Frec =:= nil orelse Frec =:= []) of
                true -> nil;
                false -> al_nth(3, Frec)
            end,
            case (Body =:= nil orelse Body =:= []) of
                true -> xa_o2_mres_build(al_cdr(Names), Funs, Acc);
                false ->
                    xa_o2_mres_build(
                        al_cdr(Names),
                        Funs,
                        xa_sb_put(Fn, xa_analyze_fn_body_with(al_nth(2, Frec), Body), Acc)
                    )
            end
    end.

%% Optimistically seeds unmutated, uncaptured functions whose bodies use only non-allocating builtins and
%% direct user calls, reusing precomputed `mres-tbl` entries when available.
xa_o2_noalloc_seed_with(Names, Funs, Hasraw, MresTbl, Cands, Candlist) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Cands, Candlist);
        false ->
            Fn = al_car(Names),
            case (al_len(Fn) =:= 0) of
                true -> xa_o2_noalloc_seed_with(al_cdr(Names), Funs, Hasraw, MresTbl, Cands, Candlist);
                false ->
                    Frec = xa_sb_get_val(Fn, Funs),
                    case ((al_car(Frec) =:= 0) orelse al_null(al_nth(3, Frec))) of
                        true -> xa_o2_noalloc_seed_with(al_cdr(Names), Funs, Hasraw, MresTbl, Cands, Candlist);
                        false ->
                            Params = al_nth(2, Frec),
                            Body = al_nth(3, Frec),
                            Mhit = xa_sb_get_val(Fn, MresTbl),
                            Mres = case (not (Mhit =:= nil orelse Mhit =:= [])) of
                                true -> Mhit;
                                false -> xa_analyze_fn_body_with(Params, Body)
                            end,
                            case (al_null(al_car(Mres)) andalso
                                al_null(al_nth(1, Mres)) andalso
                                al_truthy(xa_o2_noalloc_body_ok_p(Params, Body, Funs, nil, Hasraw))) of
                                true ->
                                    xa_o2_noalloc_seed_with(
                                        al_cdr(Names),
                                        Funs,
                                        Hasraw,
                                        MresTbl,
                                        xa_sb_put(Fn, true, Cands),
                                        al_cons(Fn, Candlist)
                                    );
                                false -> xa_o2_noalloc_seed_with(al_cdr(Names), Funs, Hasraw, MresTbl, Cands, Candlist)
                            end
                    end
            end
    end.

%% Prunes any candidate function that calls a callee no longer in the `noalloc` set, tracking whether the set shrank.
xa_o2_noalloc_fixpt_step(Todo, Funs, Curset, Hasraw, Nextset, Nextlist, Changed) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true ->
            case al_truthy(Changed) of
                true -> xa_o2_noalloc_fixpt(Nextlist, Funs, Nextset, Hasraw);
                false -> Curset
            end;
        false ->
            Fn = al_car(Todo),
            Frec = xa_sb_get_val(Fn, Funs),
            case al_truthy(xa_o2_noalloc_body_ok_p(al_nth(2, Frec), al_nth(3, Frec), Funs, Curset, Hasraw)) of
                true ->
                    xa_o2_noalloc_fixpt_step(
                        al_cdr(Todo),
                        Funs,
                        Curset,
                        Hasraw,
                        xa_sb_put(Fn, true, Nextset),
                        al_cons(Fn, Nextlist),
                        Changed
                    );
                false -> xa_o2_noalloc_fixpt_step(al_cdr(Todo), Funs, Curset, Hasraw, Nextset, Nextlist, true)
            end
    end.

%% Greatest-fixpoint loop converging on the exact set of inter-procedurally non-allocating functions.
xa_o2_noalloc_fixpt(Candlist, Funs, Curset, Hasraw) ->
    case (Candlist =:= nil orelse Candlist =:= []) of
        true -> nil;
        false -> xa_o2_noalloc_fixpt_step(Candlist, Funs, Curset, Hasraw, nil, nil, nil)
    end.

%% Top-level `-O2` non-allocating function analysis (`noalloc`) reusing precomputed `mres-tbl` entries.
xa_o2_compute_noalloc_with(Mod, Hasraw, MresTbl) ->
    Sr = xa_o2_noalloc_seed_with(xa_cmod_xcmfunord(Mod), xa_cmod_xcmfuns(Mod), Hasraw, MresTbl, nil, nil),
    xa_o2_noalloc_fixpt(al_cdr(Sr), xa_cmod_xcmfuns(Mod), al_car(Sr), Hasraw).

%% Seeds pure, unmutated, uncaptured functions whose return types match their bodies into the totality worklist,
%% reusing precomputed `mres-tbl` entries when available.
xa_o2_total_seed_cands_with(Names, Funs, Fncaps, Globs, Tfn, Ftypes, Stypes, MresTbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Names),
            case al_null(xa_o2_funs_pure_raw_p(Fn, Funs, Fncaps, Globs, Tfn)) of
                true -> xa_o2_total_seed_cands_with(al_cdr(Names), Funs, Fncaps, Globs, Tfn, Ftypes, Stypes, MresTbl, Acc);
                false ->
                    Frec = xa_sb_get_val(Fn, Funs),
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    case al_null(xa_proper_list_p(Body)) of
                        true -> xa_o2_total_seed_cands_with(al_cdr(Names), Funs, Fncaps, Globs, Tfn, Ftypes, Stypes, MresTbl, Acc);
                        false ->
                            Mhit = xa_sb_get_val(Fn, MresTbl),
                            Mres = case (not (Mhit =:= nil orelse Mhit =:= [])) of
                                true -> Mhit;
                                false -> xa_analyze_fn_body_with(Params, Body)
                            end,
                            case ((not al_null(al_car(Mres))) orelse
                                (not al_null(al_nth(1, Mres))) orelse
                                (not al_null(al_nth(2, Mres)))) of
                                true -> xa_o2_total_seed_cands_with(al_cdr(Names), Funs, Fncaps, Globs, Tfn, Ftypes, Stypes, MresTbl, Acc);
                                false ->
                                    Fhit = xa_sb_get_val(Fn, Ftypes),
                                    Ptypes = case (Fhit =:= nil orelse Fhit =:= []) of
                                        true -> nil;
                                        false -> al_car(Fhit)
                                    end,
                                    Rtype = case (Fhit =:= nil orelse Fhit =:= []) of
                                        true -> 0;
                                        false -> al_cdr(Fhit)
                                    end,
                                    Tenv0 = xa_typ_env_bind_params(Params, Ptypes, nil),
                                    Retok = case ((Rtype =:= nil orelse Rtype =:= []) orelse (Rtype =:= 0) orelse (Rtype =:= "bool")) of
                                        true -> true;
                                        false -> (xa_typ_infer_val(xa_typ_last_expr(Body), Tenv0, [Fn, Ftypes, Stypes, al_nth(2, Mres), sound, Funs]) =:= Rtype)
                                    end,
                                    case (Retok =:= nil orelse Retok =:= []) of
                                        true -> xa_o2_total_seed_cands_with(al_cdr(Names), Funs, Fncaps, Globs, Tfn, Ftypes, Stypes, MresTbl, Acc);
                                        false ->
                                            Lex0 = xa_sym_set_add_list(Params, nil),
                                            Allowbig = xa_o2_raw_i64_ctor_body_p(Fn, Body, [Ftypes, Stypes]),
                                            Sfenv0 = xa_o2_sfenv_init_params(Params, Ptypes, Allowbig, nil, nil),
                                            xa_o2_total_seed_cands_with(
                                                al_cdr(Names),
                                                Funs,
                                                Fncaps,
                                                Globs,
                                                Tfn,
                                                Ftypes,
                                                Stypes,
                                                MresTbl,
                                                al_cons([Fn, Body, Lex0, Tenv0, Sfenv0, Rtype], Acc)
                                            )
                                    end
                            end
                    end
            end
    end.

%% Build a lookup set of all candidate function names for monotonic upper-bound filtering before least-fixpoint iteration.
xa_o2_total_candset_loop(Cands, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> Acc;
        false -> xa_o2_total_candset_loop(al_cdr(Cands), xa_sb_put(al_nth(0, al_car(Cands)), true, Acc))
    end.

%% Test whether one totality candidate is trap-free (and strict-fixnum if returning `i64`) under `tset`.
xa_o2_total_cand_ok_p(It, Tset, Funs, Ftypes, Stypes, Globs) ->
    Fn = al_nth(0, It),
    Body = al_nth(1, It),
    Lex0 = al_nth(2, It),
    Tenv0 = al_nth(3, It),
    Sfenv0 = al_nth(4, It),
    Rtype = al_nth(5, It),
    Tstate = [Fn, Ftypes, Stypes, nil, sound, Funs],
    case al_truthy(xa_o2_tf_loop(
        xa_o2_tf_push_xs(Body, Lex0, Tenv0, Sfenv0, nil),
        Tset,
        Tstate,
        Funs,
        Ftypes,
        Stypes,
        Globs,
        nil
    )) of
        true ->
            case (not (Rtype =:= 1)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_o2_strict_fixnum_p(xa_typ_last_expr(Body), Sfenv0, Lex0, Tenv0, Tstate, Tset, Globs)
            end;
        false -> nil
    end.

%% Single-pass monotonic upper-bound pre-filter: excludes self-calls (via `tstate` `curfn`) and drops every
%% permanently-trapping or self-recursive candidate in one walk instead of up to 8 fixpoint rounds.
xa_o2_total_prefilter(Cands, Candset, Funs, Ftypes, Stypes, Globs, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Cands),
            case al_truthy(xa_o2_total_cand_ok_p(It, Candset, Funs, Ftypes, Stypes, Globs)) of
                true -> xa_o2_total_prefilter(al_cdr(Cands), Candset, Funs, Ftypes, Stypes, Globs, al_cons(It, Acc));
                false -> xa_o2_total_prefilter(al_cdr(Cands), Candset, Funs, Ftypes, Stypes, Globs, Acc)
            end
    end.

%% Promotes candidate functions whose bodies are provably trap-free (and strict-fixnum if returning `i64`)
%% into `totaltbl`.
xa_o2_total_round_step(Todo, Curset, Funs, Ftypes, Stypes, Globs, Nextset, Remcands, Changed) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> [Changed, Nextset, lists:reverse(Remcands)];
        false ->
            It = al_car(Todo),
            Fn = al_nth(0, It),
            case al_truthy(xa_o2_total_cand_ok_p(It, Curset, Funs, Ftypes, Stypes, Globs)) of
                true ->
                    xa_o2_total_round_step(
                        al_cdr(Todo),
                        Curset,
                        Funs,
                        Ftypes,
                        Stypes,
                        Globs,
                        xa_sb_put(Fn, true, Nextset),
                        Remcands,
                        true
                    );
                false ->
                    xa_o2_total_round_step(
                        al_cdr(Todo),
                        Curset,
                        Funs,
                        Ftypes,
                        Stypes,
                        Globs,
                        Nextset,
                        al_cons(It, Remcands),
                        Changed
                    )
            end
    end.

%% Least-fixpoint loop (up to 8 rounds) growing the set of inter-procedurally total, trap-free pure functions.
xa_o2_total_rounds(Todo, Curset, Round, Funs, Ftypes, Stypes, Globs) ->
    case ((Todo =:= nil orelse Todo =:= []) orelse (Round >= 8)) of
        true -> Curset;
        false ->
            Sr = xa_o2_total_round_step(Todo, Curset, Funs, Ftypes, Stypes, Globs, Curset, nil, nil),
            case al_null(al_nth(0, Sr)) of
                true -> al_nth(1, Sr);
                false -> xa_o2_total_rounds(al_nth(2, Sr), al_nth(1, Sr), (Round + 1), Funs, Ftypes, Stypes, Globs)
            end
    end.

%% Top-level `-O2` totality analysis (`totaltbl`) using two-pass self-excluding monotonic upper-bound pre-filtering
%% before least-fixpoint rounds.
xa_o2_compute_totaltbl_with(Mod, MresTbl) ->
    Names = xa_cmod_xcmfunord(Mod),
    Funs = xa_cmod_xcmfuns(Mod),
    Globs = xa_cmod_xcmglobs(Mod),
    Tt = xa_cmod_typtbl(Mod),
    Ftypes = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    Stypes = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    Cands = xa_o2_total_seed_cands_with(
        Names,
        Funs,
        xa_cmod_fncaps(Mod),
        Globs,
        xa_cmod_trace_fn(Mod),
        Ftypes,
        Stypes,
        MresTbl,
        nil
    ),
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false ->
            Candset = xa_o2_total_candset_loop(Cands, nil),
            Viable1 = xa_o2_total_prefilter(Cands, Candset, Funs, Ftypes, Stypes, Globs, nil),
            case (Viable1 =:= nil orelse Viable1 =:= []) of
                true -> nil;
                false ->
                    Candset2 = xa_o2_total_candset_loop(Viable1, nil),
                    Viable2 = xa_o2_total_prefilter(Viable1, Candset2, Funs, Ftypes, Stypes, Globs, nil),
                    case (Viable2 =:= nil orelse Viable2 =:= []) of
                        true -> nil;
                        false -> xa_o2_total_rounds(Viable2, nil, 0, Funs, Ftypes, Stypes, Globs)
                    end
            end
    end.

%% True iff no declared parameter type in `ptypes` carries a runtime guard: absent or `0` is `any`, and `bool`
%% accepts every value, so the compiled entry checks nothing.
xa_o2_ptypes_guard_free_p(Ptypes) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> true;
        false -> case (al_null(al_car(Ptypes)) orelse (al_car(Ptypes) =:= 0) orelse (al_car(Ptypes) =:= "bool")) of
            true -> xa_o2_ptypes_guard_free_p(al_cdr(Ptypes));
            false -> nil
        end
    end.

%% Restricts `totaltbl` to callees whose declared parameters carry no runtime guard. A `--no-typecheck` rewriter
%% runs without a type table, so it cannot match call arguments against parameter guards that every compiled
%% build still emits; a call to a guarded total function stays (its guard may trap) instead of being dropped.
xa_o2_total_guard_free(Names, Totaltbl, Ftypes, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Names),
            Fhit = xa_sb_get_val(Fn, Ftypes),
            Keep = case al_truthy(xa_sb_has_p(Fn, Totaltbl)) of
                true ->
                    xa_o2_ptypes_guard_free_p(
                        case (Fhit =:= nil orelse Fhit =:= []) of
                            true -> nil;
                            false -> al_car(Fhit)
                        end
                    );
                false -> nil
            end,
            xa_o2_total_guard_free(
                al_cdr(Names),
                Totaltbl,
                Ftypes,
                case al_truthy(Keep) of
                    true -> xa_sb_put(Fn, true, Acc);
                    false -> Acc
                end
            )
    end.

%% Recognizes indexed container types (`str`, `vec`, typed numeric vecs, `slice`) tracked by `-O2`
%% bounds-check elimination.
xa_o2_bce_ctr_typ_p(Tp) ->
    ((Tp =:= "str") orelse
        (Tp =:= "vec") orelse
        (Tp =:= "i64-vec") orelse
        (Tp =:= "f64-vec") orelse
        (Tp =:= "f32-vec") orelse
        (Tp =:= "i32-vec") orelse
        (Tp =:= "u8-vec") orelse
        (Tp =:= "slice")).

%% Maps each length builtin to the container type whose length it returns (`"any"` for polymorphic `len`).
xa_o2_bce_len_op_typ(Hn) ->
    case (Hn =:= "len") of
        true -> "any";
        false -> case (Hn =:= "string-length") of
            true -> "str";
            false -> case (Hn =:= "vec-len") of
                true -> "vec";
                false -> case (Hn =:= "i64-vec-len") of
                    true -> "i64-vec";
                    false -> case (Hn =:= "f64-vec-len") of
                        true -> "f64-vec";
                        false -> case (Hn =:= "f32-vec-len") of
                            true -> "f32-vec";
                            false -> case (Hn =:= "i32-vec-len") of
                                true -> "i32-vec";
                                false -> case (Hn =:= "u8-vec-len") of
                                    true -> "u8-vec";
                                    false -> case (Hn =:= "slice-len") of
                                        true -> "slice";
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

%% Identifies length builtins (`*-len`, `string-length`, `map-len`) whose result is guaranteed `>= 0`.
xa_o2_bce_ge0_len_op_p(Hn) ->
    ((not al_null(xa_o2_bce_len_op_typ(Hn))) orelse (Hn =:= "map-len")).

%% Verifies a builtin name is shadowed by neither local binders nor user function definitions during BCE.
xa_o2_bce_unshad_bi_p(Hn, Shad, Funs) ->
    (al_null(xa_sb_has_p(Hn, Shad)) andalso al_null(xa_sb_has_p(Hn, Funs))).

%% Tests whether an AVL map entry exists and stores a non-nil boolean fact.
xa_o2_bce_avl_true(Nm, Set) ->
    (not al_null(xa_sb_get_val(Nm, Set))).

%% Removes a key from a BCE fact map if present and collapses an empty result back to `nil` to keep empty tables canonical.
xa_o2_bce_del_key(M, Nm) ->
    case (M =:= nil orelse M =:= []) of
        true -> nil;
        false -> case maps:is_key(Nm, M) of
            true -> M2 = maps:remove(Nm, M),
            case (al_len(M2) =:= 0) of
                true -> nil;
                false -> M2
            end;
            false -> M
        end
    end.

%% Extracts the shadowed-names AVL set from slot 0 of a BCE refinement environment (`benv`).
xa_o2_bce_env_shad(Benv) ->
    al_nth(0, Benv).

%% Extracts the local gradual type environment from slot 1 of a BCE environment (`benv`).
xa_o2_bce_env_tenv(Benv) ->
    al_nth(1, Benv).

%% Extracts the proven non-negative (`>= 0`) variable set from slot 2 of a BCE environment (`benv`).
xa_o2_bce_env_ge0(Benv) ->
    al_nth(2, Benv).

%% Extracts the `var <= (len ctr)` relation map from slot 3 of a BCE environment (`benv`).
xa_o2_bce_env_lelen(Benv) ->
    al_nth(3, Benv).

%% Extracts the strict upper-bound (`var < bnd`) map from slot 4 of a BCE environment (`benv`).
xa_o2_bce_env_ltbnd(Benv) ->
    al_nth(4, Benv).

%% Extracts the proven constant upper-bound (`var <= k`) map from slot 5 of a BCE environment (`benv`).
xa_o2_bce_env_maxk(Benv) ->
    al_nth(5, Benv).

%% Constructs a 6-slot BCE path-refinement environment `(shad tenv ge0 lelen ltbnd maxk)`.
xa_o2_bce_env_mk(Shad, Tenv, Ge0, Lelen, Ltbnd, Maxk) ->
    [Shad, Tenv, Ge0, Lelen, Ltbnd, Maxk].

%% Maps container type predicates (`stringp`, `vecp`, `*-vecp`, `slicep`) to the container type they refine
%% on true paths.
xa_o2_bce_pred_typ(Hn) ->
    case (Hn =:= "stringp") of
        true -> "str";
        false -> case (Hn =:= "vecp") of
            true -> "vec";
            false -> case (Hn =:= "i64-vecp") of
                true -> "i64-vec";
                false -> case (Hn =:= "f64p") of
                    true -> "f64";
                    false -> case (Hn =:= "f64-vecp") of
                        true -> "f64-vec";
                        false -> case (Hn =:= "f32-vecp") of
                            true -> "f32-vec";
                            false -> case (Hn =:= "i32-vecp") of
                                true -> "i32-vec";
                                false -> case (Hn =:= "u8-vecp") of
                                    true -> "u8-vec";
                                    false -> case (Hn =:= "slicep") of
                                        true -> "slice";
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

%% Records a strict upper-bound relation `nm < bnd` (`('var . v)` or `('len . ctr)`) in `ltbnd`.
xa_o2_bce_add_ltbnd(Nm, Bnd, Ltbnd) ->
    Cur = xa_sb_get_val(Nm, Ltbnd),
    xa_avl_put(Nm, al_cons(Bnd, Cur), Ltbnd).

%% Records that integer variable `nm <= (len vk)` in `lelen`, deduplicating container names.
xa_o2_bce_add_lelen(Nm, Vk, Lelen) ->
    Cur = xa_sb_get_val(Nm, Lelen),
    case al_truthy(xa_str_in_list_p(Vk, Cur)) of
        true -> Lelen;
        false -> xa_avl_put(Nm, al_cons(Vk, Cur), Lelen)
    end.

%% Tightens a variable's proven constant upper bound `nm <= k` in `maxk` when `k` is within safe fixnum limits.
xa_o2_bce_add_maxk(Nm, K, Maxk) ->
    case (al_null(is_number(K)) orelse (K < -1048576) orelse (K > 1000000000)) of
        true -> Maxk;
        false ->
            V = xa_sb_get_val(Nm, Maxk),
            case ((not (V =:= nil orelse V =:= [])) andalso is_number(V) andalso (V =< K)) of
                true -> Maxk;
                false -> xa_avl_put(Nm, K, Maxk)
            end
    end.

%% Normalizes comparison ops (`<`, `<=`, `>`, `>=`, `=`, and `fx*` variants) under branch truth polarity `wt`.
xa_o2_bce_cmp_op(Hn, Wt) ->
    case ((Hn =:= "fx<") orelse (Hn =:= "<")) of
        true -> case al_truthy(Wt) of
            true -> lt;
            false -> ge
        end;
        false -> case ((Hn =:= "fx<=") orelse (Hn =:= "<=")) of
            true -> case al_truthy(Wt) of
                true -> le;
                false -> gt
            end;
            false -> case ((Hn =:= "fx>") orelse (Hn =:= ">")) of
                true -> case al_truthy(Wt) of
                    true -> gt;
                    false -> le
                end;
                false -> case ((Hn =:= "fx>=") orelse (Hn =:= ">=")) of
                    true -> case al_truthy(Wt) of
                        true -> ge;
                        false -> lt
                    end;
                    false -> case (al_truthy(Wt) andalso ((Hn =:= "fx=") orelse (Hn =:= "="))) of
                        true -> eq;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Tests whether a comparison builtin is a fixnum-only `fx*` comparison (which also refines operands to `i64`).
xa_o2_bce_fx_cmp_op_p(Hn) ->
    ((Hn =:= "fx<") orelse
        (Hn =:= "fx<=") orelse
        (Hn =:= "fx>") orelse
        (Hn =:= "fx>=") orelse
        (Hn =:= "fx=")).

%% Checks whether a variable is already proven to be a fixnum (via `tenv=1` or membership in `ge0`).
xa_o2_bce_known_fix_p(Nm, Benv) ->
    case (xa_typ_env_get(Nm, xa_o2_bce_env_tenv(Benv)) =:= 1) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_o2_bce_avl_true(Nm, xa_o2_bce_env_ge0(Benv))
    end.

%% Recognizes an unshadowed `(<len-op> ctr)` call on an unmutated variable and returns `(ctr-type . var-name)`.
xa_o2_bce_len_call_var(Expr, Shad, Funs, Mset) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso
        is_atom(al_car(Expr)) andalso
        al_pairp(al_cdr(Expr)) andalso
        al_null(al_cdr(al_cdr(Expr)))) of
        true ->
            Hn = al_str(al_car(Expr)),
            A0 = al_nth(1, Expr),
            Ltp = xa_o2_bce_len_op_typ(Hn),
            case ((not (Ltp =:= nil orelse Ltp =:= [])) andalso
                al_truthy(xa_o2_bce_unshad_bi_p(Hn, Shad, Funs)) andalso
                is_atom(A0) andalso
                (not (al_str(A0) =:= "t")) andalso
                (not (al_str(A0) =:= "nil")) andalso
                al_null(xa_sb_has_p(al_str(A0), Mset))) of
                true -> al_cons(Ltp, al_str(A0));
                false -> nil
            end;
        false -> nil
    end.

%% Path-refines `benv` from an `e1 < e2` or `e1 <= e2` fact (deriving `ge0`, `maxk`, `lelen`, and `ltbnd`
%% including `len - k`).
xa_o2_bce_narrow_cmp_lt(Cop, Isfx, E1, E2, Benv, Funs, Mset) ->
    Shad = xa_o2_bce_env_shad(Benv),
    Tenv = xa_o2_bce_env_tenv(Benv),
    Ge0 = xa_o2_bce_env_ge0(Benv),
    Lelen = xa_o2_bce_env_lelen(Benv),
    Ltbnd = xa_o2_bce_env_ltbnd(Benv),
    Maxk = xa_o2_bce_env_maxk(Benv),
    case (is_number(E1) andalso al_truthy(xa_fixnum_fits(E1))) of
        true -> case (is_atom(E2) andalso al_null(xa_sb_has_p(al_str(E2), Mset))) of
            true ->
                Nm2 = al_str(E2),
                Ntenv2 = case al_truthy(Isfx) of
                    true -> xa_avl_put(Nm2, 1, Tenv);
                    false -> Tenv
                end,
                Nge2 = case ((al_truthy(Isfx) orelse al_truthy(xa_o2_bce_known_fix_p(Nm2, Benv))) andalso
                    (((Cop =:= lt) andalso (E1 >= -1)) orelse ((Cop =:= le) andalso (E1 >= 0)))) of
                    true -> xa_avl_put(Nm2, true, Ge0);
                    false -> Ge0
                end,
                xa_o2_bce_env_mk(Shad, Ntenv2, Nge2, Lelen, Ltbnd, Maxk);
            false -> Benv
        end;
        false -> case (al_null(is_atom(E1)) orelse (not al_null(xa_sb_has_p(al_str(E1), Mset)))) of
            true -> Benv;
            false -> Nm = al_str(E1),
            Ntenv = case al_truthy(Isfx) of
                true -> xa_avl_put(Nm, 1, Tenv);
                false -> Tenv
            end,
            Isfix = case Isfx of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_o2_bce_known_fix_p(Nm, Benv)
            end,
            case (is_number(E2) andalso al_truthy(xa_fixnum_fits(E2))) of
                true -> Ub = case (Cop =:= lt) of
                    true -> (E2 - 1);
                    false -> E2
                end,
                xa_o2_bce_env_mk(
                    Shad,
                    Ntenv,
                    Ge0,
                    Lelen,
                    Ltbnd,
                    case al_truthy(Isfix) of
                        true -> xa_o2_bce_add_maxk(Nm, Ub, Maxk);
                        false -> Maxk
                    end
                );
                false -> case is_atom(E2) of
                    true -> Nltb = case al_null(xa_sb_has_p(al_str(E2), Mset)) of
                        true -> xa_o2_bce_add_ltbnd(Nm, al_cons(var, al_str(E2)), Ltbnd);
                        false -> Ltbnd
                    end,
                    xa_o2_bce_env_mk(Shad, Ntenv, Ge0, Lelen, Nltb, Maxk);
                    false -> Lc = xa_o2_bce_len_call_var(E2, Shad, Funs, Mset),
                    case (not (Lc =:= nil orelse Lc =:= [])) of
                        true -> Nlel = case al_truthy(Isfix) of
                            true -> xa_o2_bce_add_lelen(Nm, al_cdr(Lc), Lelen);
                            false -> Lelen
                        end,
                        xa_o2_bce_env_mk(
                            Shad,
                            Ntenv,
                            Ge0,
                            Nlel,
                            xa_o2_bce_add_ltbnd(Nm, al_cons(len, al_cdr(Lc)), Ltbnd),
                            Maxk
                        );
                        false -> case ((is_list(E2) andalso E2 =/= []) andalso
                            is_atom(al_car(E2)) andalso
                            (xa_list_len(al_cdr(E2)) =:= 2)) of
                            true -> Rhn = al_str(al_car(E2)),
                            case (((Rhn =:= "fx-") orelse (Rhn =:= "-")) andalso
                                al_truthy(xa_o2_bce_unshad_bi_p(Rhn, Shad, Funs))) of
                                true ->
                                    Ra0 = al_nth(1, E2),
                                    Rk = al_nth(2, E2),
                                    case (is_number(Rk) andalso (Rk >= 0) andalso al_truthy(xa_fixnum_fits(Rk))) of
                                        true ->
                                            Rlc = xa_o2_bce_len_call_var(Ra0, Shad, Funs, Mset),
                                            case (not (Rlc =:= nil orelse Rlc =:= [])) of
                                                true -> Nlel_1 = case al_truthy(Isfix) of
                                                    true -> xa_o2_bce_add_lelen(Nm, al_cdr(Rlc), Lelen);
                                                    false -> Lelen
                                                end,
                                                xa_o2_bce_env_mk(
                                                    Shad,
                                                    Ntenv,
                                                    Ge0,
                                                    Nlel_1,
                                                    xa_o2_bce_add_ltbnd(Nm, al_cons(len, al_cdr(Rlc)), Ltbnd),
                                                    Maxk
                                                );
                                                false -> case (is_atom(Ra0) andalso
                                                    al_null(xa_sb_has_p(al_str(Ra0), Mset)) andalso
                                                    al_truthy(xa_o2_bce_avl_true(al_str(Ra0), Ge0))) of
                                                    true -> xa_o2_bce_env_mk(
                                                        Shad,
                                                        Ntenv,
                                                        Ge0,
                                                        Lelen,
                                                        xa_o2_bce_add_ltbnd(Nm, al_cons(var, al_str(Ra0)), Ltbnd),
                                                        Maxk
                                                    );
                                                    false -> xa_o2_bce_env_mk(Shad, Ntenv, Ge0, Lelen, Ltbnd, Maxk)
                                                end
                                            end;
                                        false -> xa_o2_bce_env_mk(Shad, Ntenv, Ge0, Lelen, Ltbnd, Maxk)
                                    end;
                                false -> xa_o2_bce_env_mk(Shad, Ntenv, Ge0, Lelen, Ltbnd, Maxk)
                            end;
                            false -> xa_o2_bce_env_mk(Shad, Ntenv, Ge0, Lelen, Ltbnd, Maxk)
                        end
                    end
                end
            end
        end
    end.

%% Path-refines `benv` from an `e1 = e2` equality against a non-negative constant or container `(len ctr)`.
xa_o2_bce_narrow_cmp_eq(Isfx, E1, E2, Benv, Funs, Mset) ->
    Shad = xa_o2_bce_env_shad(Benv),
    Tenv = xa_o2_bce_env_tenv(Benv),
    Ge0 = xa_o2_bce_env_ge0(Benv),
    Lelen = xa_o2_bce_env_lelen(Benv),
    Maxk = xa_o2_bce_env_maxk(Benv),
    case (is_atom(E1) andalso
        al_null(xa_sb_has_p(al_str(E1), Mset)) andalso
        is_number(E2) andalso
        (E2 >= 0) andalso
        al_truthy(xa_fixnum_fits(E2))) of
        true -> Nm = al_str(E1),
        Ntenv = case al_truthy(Isfx) of
            true -> xa_avl_put(Nm, 1, Tenv);
            false -> Tenv
        end,
        case (al_truthy(Isfx) orelse al_truthy(xa_o2_bce_known_fix_p(Nm, Benv))) of
            true ->
                xa_o2_bce_env_mk(
                    Shad,
                    Ntenv,
                    xa_avl_put(Nm, true, Ge0),
                    Lelen,
                    xa_o2_bce_env_ltbnd(Benv),
                    xa_o2_bce_add_maxk(Nm, E2, Maxk)
                );
            false -> Benv
        end;
        false -> case (is_atom(E2) andalso
            al_null(xa_sb_has_p(al_str(E2), Mset)) andalso
            is_number(E1) andalso
            (E1 >= 0) andalso
            al_truthy(xa_fixnum_fits(E1))) of
            true -> Nm_1 = al_str(E2),
            Ntenv_1 = case al_truthy(Isfx) of
                true -> xa_avl_put(Nm_1, 1, Tenv);
                false -> Tenv
            end,
            case (al_truthy(Isfx) orelse al_truthy(xa_o2_bce_known_fix_p(Nm_1, Benv))) of
                true ->
                    xa_o2_bce_env_mk(
                        Shad,
                        Ntenv_1,
                        xa_avl_put(Nm_1, true, Ge0),
                        Lelen,
                        xa_o2_bce_env_ltbnd(Benv),
                        xa_o2_bce_add_maxk(Nm_1, E1, Maxk)
                    );
                false -> Benv
            end;
            false -> Lc2 = case (is_atom(E1) andalso al_null(xa_sb_has_p(al_str(E1), Mset))) of
                true -> xa_o2_bce_len_call_var(E2, Shad, Funs, Mset);
                false -> nil
            end,
            case (not (Lc2 =:= nil orelse Lc2 =:= [])) of
                true ->
                    Nm_2 = al_str(E1),
                    Ntenv_2 = case al_truthy(Isfx) of
                        true -> xa_avl_put(Nm_2, 1, Tenv);
                        false -> Tenv
                    end,
                    case (al_truthy(Isfx) orelse al_truthy(xa_o2_bce_known_fix_p(Nm_2, Benv))) of
                        true ->
                            xa_o2_bce_env_mk(
                                Shad,
                                Ntenv_2,
                                xa_avl_put(Nm_2, true, Ge0),
                                xa_o2_bce_add_lelen(Nm_2, al_cdr(Lc2), Lelen),
                                xa_o2_bce_env_ltbnd(Benv),
                                Maxk
                            );
                        false -> Benv
                    end;
                false ->
                    Lc1 = case (is_atom(E2) andalso al_null(xa_sb_has_p(al_str(E2), Mset))) of
                        true -> xa_o2_bce_len_call_var(E1, Shad, Funs, Mset);
                        false -> nil
                    end,
                    case (not (Lc1 =:= nil orelse Lc1 =:= [])) of
                        true ->
                            Nm_3 = al_str(E2),
                            Ntenv_3 = case al_truthy(Isfx) of
                                true -> xa_avl_put(Nm_3, 1, Tenv);
                                false -> Tenv
                            end,
                            case (al_truthy(Isfx) orelse al_truthy(xa_o2_bce_known_fix_p(Nm_3, Benv))) of
                                true ->
                                    xa_o2_bce_env_mk(
                                        Shad,
                                        Ntenv_3,
                                        xa_avl_put(Nm_3, true, Ge0),
                                        xa_o2_bce_add_lelen(Nm_3, al_cdr(Lc1), Lelen),
                                        xa_o2_bce_env_ltbnd(Benv),
                                        Maxk
                                    );
                                false -> Benv
                            end;
                        false -> Benv
                    end
            end
        end
    end.

%% Pushes sub-conditions tagged with truth polarity `wt` onto the BCE branch-refinement worklist.
xa_o2_bce_narrow_push(Xs, Wt, Wl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Wl;
        false -> xa_o2_bce_narrow_push(al_cdr(Xs), Wt, al_cons(al_cons(al_car(Xs), Wt), Wl))
    end.

%% Explicit-stack path-refiner propagating `and`/`or`/`not`, container predicates, and integer comparisons into `benv`.
xa_o2_bce_narrow_loop(Wl, Benv, Funs, Mset) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Benv;
        false ->
            It = al_car(Wl),
            Rem = al_cdr(Wl),
            E = al_car(It),
            Wt = al_cdr(It),
            case (al_null((is_list(E) andalso E =/= [])) orelse al_null(is_atom(al_car(E)))) of
                true -> xa_o2_bce_narrow_loop(Rem, Benv, Funs, Mset);
                false ->
                    Hn = al_str(al_car(E)),
                    Args = al_cdr(E),
                    Shad = xa_o2_bce_env_shad(Benv),
                    case (al_truthy(Wt) andalso (Hn =:= "and")) of
                        true -> xa_o2_bce_narrow_loop(xa_o2_bce_narrow_push(lists:reverse(Args), true, Rem), Benv, Funs, Mset);
                        false -> case ((Wt =:= nil orelse Wt =:= []) andalso (Hn =:= "or")) of
                            true -> xa_o2_bce_narrow_loop(xa_o2_bce_narrow_push(lists:reverse(Args), nil, Rem), Benv, Funs, Mset);
                            false -> case (((Hn =:= "not") orelse (Hn =:= "null")) andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_null(al_cdr(Args)) andalso
                                al_truthy(xa_o2_bce_unshad_bi_p(Hn, Shad, Funs))) of
                                true -> xa_o2_bce_narrow_loop(
                                    al_cons(al_cons(al_car(Args), (Wt =:= nil orelse Wt =:= [])), Rem),
                                    Benv,
                                    Funs,
                                    Mset
                                );
                                false -> case al_null(xa_o2_bce_unshad_bi_p(Hn, Shad, Funs)) of
                                    true -> xa_o2_bce_narrow_loop(Rem, Benv, Funs, Mset);
                                    false -> Pt = case (al_truthy(Wt) andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                                        true -> xa_o2_bce_pred_typ(Hn);
                                        false -> nil
                                    end,
                                    case ((not (Pt =:= nil orelse Pt =:= [])) andalso
                                        is_atom(al_car(Args)) andalso
                                        al_null(xa_sb_has_p(al_str(al_car(Args)), Mset))) of
                                        true -> Nbenv = xa_o2_bce_env_mk(
                                            Shad,
                                            xa_avl_put(al_str(al_car(Args)), Pt, xa_o2_bce_env_tenv(Benv)),
                                            xa_o2_bce_env_ge0(Benv),
                                            xa_o2_bce_env_lelen(Benv),
                                            xa_o2_bce_env_ltbnd(Benv),
                                            xa_o2_bce_env_maxk(Benv)
                                        ),
                                        xa_o2_bce_narrow_loop(Rem, Nbenv, Funs, Mset);
                                        false -> case (xa_list_len(Args) =:= 2) of
                                            true -> Cop = xa_o2_bce_cmp_op(Hn, Wt),
                                            case (Cop =:= nil orelse Cop =:= []) of
                                                true -> xa_o2_bce_narrow_loop(Rem, Benv, Funs, Mset);
                                                false ->
                                                    Isfx = xa_o2_bce_fx_cmp_op_p(Hn),
                                                    Nbenv_1 = case ((Cop =:= lt) orelse (Cop =:= le)) of
                                                        true -> xa_o2_bce_narrow_cmp_lt(Cop, Isfx, al_car(Args), al_nth(1, Args), Benv, Funs, Mset);
                                                        false -> case (Cop =:= gt) of
                                                            true -> xa_o2_bce_narrow_cmp_lt(lt, Isfx, al_nth(1, Args), al_car(Args), Benv, Funs, Mset);
                                                            false -> case (Cop =:= ge) of
                                                                true -> xa_o2_bce_narrow_cmp_lt(le, Isfx, al_nth(1, Args), al_car(Args), Benv, Funs, Mset);
                                                                false -> xa_o2_bce_narrow_cmp_eq(Isfx, al_car(Args), al_nth(1, Args), Benv, Funs, Mset)
                                                            end
                                                        end
                                                    end,
                                                    xa_o2_bce_narrow_loop(Rem, Nbenv_1, Funs, Mset)
                                            end;
                                            false -> xa_o2_bce_narrow_loop(Rem, Benv, Funs, Mset)
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Refines `benv` along the true (`wt=t`) or false (`wt=nil`) branch of a condition expression `tst`.
xa_o2_bce_narrow(Tst, Wt, Benv, Funs, Mset) ->
    xa_o2_bce_narrow_loop([al_cons(Tst, Wt)], Benv, Funs, Mset).

%% Checks whether a variable has an upper bound (`lelen`, `maxk`, or `ltbnd`) preventing `i + k` fixnum overflow.
xa_o2_bce_var_bounded_p(Nm, Benv) ->
    case (al_truthy(xa_o2_bce_avl_true(Nm, xa_o2_bce_env_lelen(Benv))) orelse
        al_truthy(xa_o2_bce_avl_true(Nm, xa_o2_bce_env_maxk(Benv)))) of
        true -> true;
        false ->
            Hit = xa_avl_get(Nm, xa_o2_bce_env_ltbnd(Benv)),
            case ((Hit =:= nil orelse Hit =:= []) orelse al_null(al_cdr(Hit))) of
                true -> nil;
                false -> xa_o2_bce_ltbnd_bounded_p(al_cdr(Hit), Benv)
            end
    end.

%% Checks whether any `ltbnd` target of a variable is a container length or itself upper-bounded in `lelen`/`maxk`.
xa_o2_bce_ltbnd_bounded_p(Bnds, Benv) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> nil;
        false ->
            B = al_car(Bnds),
            case (al_car(B) =:= len) of
                true -> true;
                false ->
                    Bnm = al_cdr(B),
                    case (al_truthy(xa_o2_bce_avl_true(Bnm, xa_o2_bce_env_lelen(Benv))) orelse
                        al_truthy(xa_o2_bce_avl_true(Bnm, xa_o2_bce_env_maxk(Benv)))) of
                        true -> true;
                        false -> xa_o2_bce_ltbnd_bounded_p(al_cdr(Bnds), Benv)
                    end
            end
    end.

%% Checks whether an operand is bounded above (safe fixnum constant, bounded variable, or length call) so `+
%% k` cannot overflow.
xa_o2_bce_expr_bounded_p(Expr, Benv, Funs, Mset) ->
    case is_number(Expr) of
        true -> case al_truthy(xa_fixnum_fits(Expr)) of true -> (Expr =< 1000000000000); false -> nil end;
        false -> case is_atom(Expr) of
            true -> xa_o2_bce_var_bounded_p(al_str(Expr), Benv);
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                al_pairp(al_cdr(Expr)) andalso
                al_null(al_cdr(al_cdr(Expr)))) of
                true -> Hn = al_str(al_car(Expr)),
                case al_truthy(xa_o2_bce_ge0_len_op_p(Hn)) of
                    true ->
                        xa_o2_bce_unshad_bi_p(Hn, xa_o2_bce_env_shad(Benv), Funs);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Proves `(+ a k) >= 0` without fixnum overflow when `a` is non-negative/bounded and `0 <= k <= 1024`.
xa_o2_bce_add_ge0_pair_p(A, K, Benv, Funs, Mset) ->
    case (al_null(is_number(K)) orelse (K < 0) orelse al_null(xa_fixnum_fits(K))) of
        true -> nil;
        false -> case is_number(A) of
            true -> case (A >= 0) of
                true ->
                    case al_truthy(xa_fixnum_fits(A)) of
                        true ->
                            begin
                                S = (A + K),
                                case (S >= 0) of true -> xa_fixnum_fits(S); false -> nil end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
            false -> case (K =< 1024) of
                true ->
                    case al_truthy(xa_o2_bce_expr_bounded_p(A, Benv, Funs, Mset)) of
                        true ->
                            case is_atom(A) of
                                true -> xa_o2_bce_avl_true(al_str(A), xa_o2_bce_env_ge0(Benv));
                                false -> (is_list(A) andalso A =/= [])
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Proves an argument expression is statically `>= 0` (non-negative constant, `ge0` var, length call, or
%% bounded `a + k`).
xa_o2_bce_arg_ge0_p(Expr, Benv, Funs, Mset) ->
    case is_number(Expr) of
        true -> case (Expr >= 0) of true -> xa_fixnum_fits(Expr); false -> nil end;
        false -> case is_atom(Expr) of
            true -> xa_o2_bce_avl_true(al_str(Expr), xa_o2_bce_env_ge0(Benv));
            false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                true -> nil;
                false -> Hn = al_str(al_car(Expr)),
                Args = al_cdr(Expr),
                Argc = xa_list_len(Args),
                case al_null(xa_o2_bce_unshad_bi_p(Hn, xa_o2_bce_env_shad(Benv), Funs)) of
                    true -> nil;
                    false -> case (Argc =:= 1) of
                        true -> xa_o2_bce_ge0_len_op_p(Hn);
                        false -> case ((Argc =:= 2) andalso ((Hn =:= "fx+") orelse (Hn =:= "+"))) of
                            true -> case xa_o2_bce_add_ge0_pair_p(al_car(Args), al_nth(1, Args), Benv, Funs, Mset) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_o2_bce_add_ge0_pair_p(al_nth(1, Args), al_car(Args), Benv, Funs, Mset)
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Collects `(ctr-type . ctr-var)` pairs proving `expr <= (len ctr)` (handling `(len v)`, `lelen` vars, and `x - c`).
xa_o2_bce_expr_lelen_pairs(Expr, Benv, Funs, Mset) ->
    Lc = xa_o2_bce_len_call_var(Expr, xa_o2_bce_env_shad(Benv), Funs, Mset),
    case (not (Lc =:= nil orelse Lc =:= [])) of
        true -> [Lc];
        false -> case is_atom(Expr) of
            true -> Hit = xa_avl_get(al_str(Expr), xa_o2_bce_env_lelen(Benv)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> xa_o2_bce_wrap_any_vars(al_cdr(Hit), nil)
            end;
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                is_atom(al_car(Expr)) andalso
                (xa_list_len(al_cdr(Expr)) =:= 2)) of
                true -> Hn = al_str(al_car(Expr)),
                case (((Hn =:= "fx-") orelse (Hn =:= "-")) andalso
                    al_truthy(xa_o2_bce_unshad_bi_p(Hn, xa_o2_bce_env_shad(Benv), Funs))) of
                    true ->
                        C = al_nth(2, Expr),
                        case (is_number(C) andalso (C >= 0) andalso (C =< 1024)) of
                            true ->
                                A0 = al_nth(1, Expr),
                                Lc0 = xa_o2_bce_len_call_var(A0, xa_o2_bce_env_shad(Benv), Funs, Mset),
                                case (not (Lc0 =:= nil orelse Lc0 =:= [])) of
                                    true -> [Lc0];
                                    false -> case is_atom(A0) of
                                        true -> Hit_1 = xa_avl_get(al_str(A0), xa_o2_bce_env_lelen(Benv)),
                                        case ((not (Hit_1 =:= nil orelse Hit_1 =:= [])) andalso
                                            al_truthy(xa_o2_bce_avl_true(al_str(A0), xa_o2_bce_env_ge0(Benv)))) of
                                            true -> xa_o2_bce_wrap_any_vars(al_cdr(Hit_1), nil);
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
            end
        end
    end.

%% Wraps bare container variable names as `("any" . var)` pairs for uniform `lelen` matching.
xa_o2_bce_wrap_any_vars(Vs, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> Acc;
        false -> xa_o2_bce_wrap_any_vars(al_cdr(Vs), al_cons(al_cons("any", al_car(Vs)), Acc))
    end.

%% Verifies an argument's `lelen` proof matches container argument `vnm` and confirms `vnm` has a valid
%% indexed container type.
xa_o2_bce_lelen_match_vk_p(Pairs, Vnm, PtK, Tenv) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> nil;
        false ->
            P = al_car(Pairs),
            Ltp = al_car(P),
            Lvn = al_cdr(P),
            case (Lvn =:= Vnm) of
                true ->
                    case al_truthy(xa_o2_bce_ctr_typ_p(PtK)) of
                        true -> true;
                        false -> case ((not (Ltp =:= "any")) andalso al_truthy(xa_o2_bce_ctr_typ_p(Ltp))) of
                            true -> true;
                            false -> Thit = xa_avl_get(Vnm, Tenv),
                            case (not (Thit =:= nil orelse Thit =:= [])) of
                                true ->
                                    xa_o2_bce_ctr_typ_p(al_cdr(Thit));
                                false -> nil
                            end
                        end
                    end;
                false -> xa_o2_bce_lelen_match_vk_p(al_cdr(Pairs), Vnm, PtK, Tenv)
            end
    end.

%% Builds an AVL set of shadowed variable names to purge stale relational BCE facts.
xa_o2_bce_names_to_set(Names, Acc) ->
    case ((Names =:= nil orelse Names =:= []) orelse al_null((is_list(Names) andalso Names =/= []))) of
        true -> Acc;
        false ->
            X = al_car(Names),
            Nacc = case is_atom(X) of
                true -> xa_avl_put(al_str(X), true, Acc);
                false -> case is_list(X) of
                    true -> xa_avl_put(X, true, Acc);
                    false -> Acc
                end
            end,
            xa_o2_bce_names_to_set(al_cdr(Names), Nacc)
    end.

%% Removes shadowed container variable names from one variable's `lelen` target list.
xa_o2_bce_filter_lelen_vals(Vs, Badset, Acc) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            V = al_car(Vs),
            xa_o2_bce_filter_lelen_vals(
                al_cdr(Vs),
                Badset,
                case al_null(xa_sb_has_p(V, Badset)) of
                    true -> al_cons(V, Acc);
                    false -> Acc
                end
            )
    end.

%% Removes bounds referencing shadowed variables from one variable's `ltbnd` target list.
xa_o2_bce_filter_ltbnd_vals(Bs, Badset, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Bs),
            xa_o2_bce_filter_ltbnd_vals(
                al_cdr(Bs),
                Badset,
                case al_null(xa_sb_has_p(al_cdr(B), Badset)) of
                    true -> al_cons(B, Acc);
                    false -> Acc
                end
            )
    end.

%% Prunes invalidated variables from each key's `ltbnd` or `lelen` fact list in a BCE map, dropping keys whose entries empty out.
xa_o2_bce_purge_keys(Ks, Tr, Islt, Badset, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            Val = maps:get(K, Tr, nil),
            case (Val =:= nil orelse Val =:= []) of
                true -> xa_o2_bce_purge_keys(al_cdr(Ks), Tr, Islt, Badset, Acc);
                false ->
                    Fval = case al_truthy(Islt) of
                        true -> xa_o2_bce_filter_ltbnd_vals(Val, Badset, nil);
                        false -> xa_o2_bce_filter_lelen_vals(Val, Badset, nil)
                    end,
                    Nacc = case (Fval =:= Val) of
                        true -> Acc;
                        false -> case (Fval =:= nil orelse Fval =:= []) of
                            true -> xa_o2_bce_del_key(Acc, K);
                            false -> xa_avl_put(K, Fval, Acc)
                        end
                    end,
                    xa_o2_bce_purge_keys(al_cdr(Ks), Tr, Islt, Badset, Nacc)
            end
    end.

%% Purges all relational `lelen`/`ltbnd` facts targeting any variable in `names` when those names are rebound.
xa_o2_bce_purge_targets_benv(Names, Benv) ->
    Olel = xa_o2_bce_env_lelen(Benv),
    Oltb = xa_o2_bce_env_ltbnd(Benv),
    case ((Olel =:= nil orelse Olel =:= []) andalso (Oltb =:= nil orelse Oltb =:= [])) of
        true -> Benv;
        false ->
            Badset = xa_o2_bce_names_to_set(Names, nil),
            case (Badset =:= nil orelse Badset =:= []) of
                true -> Benv;
                false ->
                    Nlel = case (Olel =:= nil orelse Olel =:= []) of
                        true -> nil;
                        false -> xa_o2_bce_purge_keys(maps:keys(Olel), Olel, nil, Badset, Olel)
                    end,
                    Nltb = case (Oltb =:= nil orelse Oltb =:= []) of
                        true -> nil;
                        false -> xa_o2_bce_purge_keys(maps:keys(Oltb), Oltb, true, Badset, Oltb)
                    end,
                    case ((Nlel =:= Olel) andalso (Nltb =:= Oltb)) of
                        true -> Benv;
                        false ->
                            xa_o2_bce_env_mk(
                                xa_o2_bce_env_shad(Benv),
                                xa_o2_bce_env_tenv(Benv),
                                xa_o2_bce_env_ge0(Benv),
                                Nlel,
                                Nltb,
                                xa_o2_bce_env_maxk(Benv)
                            )
                    end
            end
    end.

%% Clears all direct `tenv`/`ge0`/`lelen`/`ltbnd`/`maxk` facts for newly bound/shadowed variable names in `benv`.
xa_o2_bce_clear_names_benv(Names, Benv) ->
    case ((Names =:= nil orelse Names =:= []) orelse al_null((is_list(Names) andalso Names =/= []))) of
        true -> Benv;
        false ->
            X = al_car(Names),
            Nm = case is_atom(X) of
                true -> al_str(X);
                false -> case is_list(X) of
                    true -> X;
                    false -> nil
                end
            end,
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_o2_bce_clear_names_benv(al_cdr(Names), Benv);
                false ->
                    Nshad = xa_avl_put(Nm, true, xa_o2_bce_env_shad(Benv)),
                    Ntenv = xa_avl_put(Nm, 0, xa_o2_bce_env_tenv(Benv)),
                    Nge0 = xa_o2_bce_del_key(xa_o2_bce_env_ge0(Benv), Nm),
                    Nlel = xa_o2_bce_del_key(xa_o2_bce_env_lelen(Benv), Nm),
                    Nltb = xa_o2_bce_del_key(xa_o2_bce_env_ltbnd(Benv), Nm),
                    Nmx = xa_o2_bce_del_key(xa_o2_bce_env_maxk(Benv), Nm),
                    xa_o2_bce_clear_names_benv(al_cdr(Names), xa_o2_bce_env_mk(Nshad, Ntenv, Nge0, Nlel, Nltb, Nmx))
            end
    end.

%% Soundly updates `benv` on lexical rebinding by clearing direct facts and purging relational bounds on shadowed names.
xa_o2_bce_shadow_names_benv(Names, Mset, Benv) ->
    xa_o2_bce_purge_targets_benv(Names, xa_o2_bce_clear_names_benv(Names, Benv)).

%% Propagates gradual type, `ge0`, `lelen`, `ltbnd`, and `maxk` facts from an unmutated `let`/`let*` RHS
%% into `cur-benv`.
xa_o2_bce_bind_one_fact(Vn, Rhs, OuterBenv, CurBenv, Tstate, Funs, Mset) ->
    case (not al_null(xa_sb_has_p(Vn, Mset))) of
        true -> CurBenv;
        false ->
            Rt = xa_typ_infer_val(Rhs, xa_o2_bce_env_tenv(OuterBenv), Tstate),
            Ntenv = xa_avl_put(Vn, Rt, xa_o2_bce_env_tenv(CurBenv)),
            Nge0 = case al_truthy(xa_o2_bce_arg_ge0_p(Rhs, OuterBenv, Funs, Mset)) of
                true -> xa_avl_put(Vn, true, xa_o2_bce_env_ge0(CurBenv));
                false -> xa_o2_bce_env_ge0(CurBenv)
            end,
            Ps = xa_o2_bce_expr_lelen_pairs(Rhs, OuterBenv, Funs, Mset),
            Nlel = xa_o2_bce_add_lelen_list(Vn, Ps, xa_o2_bce_env_lelen(CurBenv)),
            Nltb = case (is_atom(Rhs) andalso al_null(xa_sb_has_p(al_str(Rhs), Mset))) of
                true ->
                    Rhit = xa_avl_get(al_str(Rhs), xa_o2_bce_env_ltbnd(OuterBenv)),
                    case ((Rhit =:= nil orelse Rhit =:= []) orelse al_null(al_cdr(Rhit))) of
                        true -> xa_o2_bce_env_ltbnd(CurBenv);
                        false -> xa_avl_put(Vn, al_cdr(Rhit), xa_o2_bce_env_ltbnd(CurBenv))
                    end;
                false -> xa_o2_bce_env_ltbnd(CurBenv)
            end,
            Nmx = case (is_number(Rhs) andalso al_truthy(xa_fixnum_fits(Rhs))) of
                true -> xa_o2_bce_add_maxk(Vn, Rhs, xa_o2_bce_env_maxk(CurBenv));
                false -> case (is_atom(Rhs) andalso al_null(xa_sb_has_p(al_str(Rhs), Mset))) of
                    true -> Mhit = xa_avl_get(al_str(Rhs), xa_o2_bce_env_maxk(OuterBenv)),
                    case ((not (Mhit =:= nil orelse Mhit =:= [])) andalso is_number(al_cdr(Mhit))) of
                        true -> xa_o2_bce_add_maxk(Vn, al_cdr(Mhit), xa_o2_bce_env_maxk(CurBenv));
                        false -> xa_o2_bce_env_maxk(CurBenv)
                    end;
                    false -> xa_o2_bce_env_maxk(CurBenv)
                end
            end,
            xa_o2_bce_env_mk(xa_o2_bce_env_shad(CurBenv), Ntenv, Nge0, Nlel, Nltb, Nmx)
    end.

%% Inserts every container variable from a list of `lelen` pairs into `vn`'s `lelen` entry.
xa_o2_bce_add_lelen_list(Vn, Ps, Lelen) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Lelen;
        false -> xa_o2_bce_add_lelen_list(Vn, al_cdr(Ps), xa_o2_bce_add_lelen(Vn, al_cdr(al_car(Ps)), Lelen))
    end.

%% Counts occurrences of variable `nm` in a `let` binding list to guard against duplicate-binder unsoundness.
xa_o2_bce_count_bnd(Bnds, Nm, Cnt) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Cnt;
        false -> case (al_str(xa_mac_bnd_var(al_car(Bnds))) =:= Nm) of
            true -> xa_o2_bce_count_bnd(al_cdr(Bnds), Nm, (Cnt + 1));
            false -> xa_o2_bce_count_bnd(al_cdr(Bnds), Nm, Cnt)
        end
    end.

%% Propagates BCE facts across all non-duplicate parallel `let` bindings.
xa_o2_bce_bind_let_facts(Bnds, Allb, OuterBenv, CurBenv, Tstate, Funs, Mset) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> CurBenv;
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse al_null(al_pairp(al_cdr(B0)))) of
                true -> xa_o2_bce_bind_let_facts(al_cdr(Bnds), Allb, OuterBenv, CurBenv, Tstate, Funs, Mset);
                false ->
                    Vn = al_str(xa_mac_bnd_var(B0)),
                    Nb = case (xa_o2_bce_count_bnd(Allb, Vn, 0) > 1) of
                        true -> CurBenv;
                        false -> xa_o2_bce_bind_one_fact(Vn, al_nth(1, B0), OuterBenv, CurBenv, Tstate, Funs, Mset)
                    end,
                    xa_o2_bce_bind_let_facts(al_cdr(Bnds), Allb, OuterBenv, Nb, Tstate, Funs, Mset)
            end
    end.

%% Checks that a self-recursive call passes both bound parameter `j` and container parameter `k` unchanged
%% and unshadowed.
xa_o2_bce_self_pair_ok_p(Args, Pnames, J, K, Pshad) ->
    Pnj = al_nth(J, Pnames),
    Pnk = al_nth(K, Pnames),
    Aj = al_nth(J, Args),
    Ak = al_nth(K, Args),
    (is_atom(Aj) andalso
        (al_str(Aj) =:= Pnj) andalso
        al_null(xa_sb_has_p(Pnj, Pshad)) andalso
        is_atom(Ak) andalso
        (al_str(Ak) =:= Pnk) andalso
        al_null(xa_sb_has_p(Pnk, Pshad))).

%% Retains only `(j . k)` `lelen` candidate pairs that a self-recursive call preserves unchanged.
xa_o2_bce_self_filter_lelen(Pairs, Args, Pnames, Pshad, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pr = al_car(Pairs),
            case al_truthy(xa_o2_bce_self_pair_ok_p(Args, Pnames, al_car(Pr), al_cdr(Pr), Pshad)) of
                true -> xa_o2_bce_self_filter_lelen(al_cdr(Pairs), Args, Pnames, Pshad, al_cons(Pr, Acc));
                false -> xa_o2_bce_self_filter_lelen(al_cdr(Pairs), Args, Pnames, Pshad, Acc)
            end
    end.

%% Filters `(j . k)` `lelen` candidate pairs against an external call site's proven `arg_j <= (len arg_k)` facts.
xa_o2_bce_filter_ext_lelen(Pairs, Args, Ptypes, Benv, Funs, Mset, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pr = al_car(Pairs),
            J = al_car(Pr),
            K = al_cdr(Pr),
            Ak = al_nth(K, Args),
            Ok = case is_atom(Ak) of
                true ->
                    begin
                        Vnm = al_str(Ak),
                        case (not (Vnm =:= "t")) of
                            true ->
                                case (not (Vnm =:= "nil")) of
                                    true ->
                                        case al_null(xa_sb_has_p(Vnm, Mset)) of
                                            true ->
                                                begin
                                                    Ps = xa_o2_bce_expr_lelen_pairs(al_nth(J, Args), Benv, Funs, Mset),
                                                    PtK = case (Ptypes =:= nil orelse Ptypes =:= []) of
                                                        true -> 0;
                                                        false -> al_nth(K, Ptypes)
                                                    end,
                                                    xa_o2_bce_lelen_match_vk_p(Ps, Vnm, PtK, xa_o2_bce_env_tenv(Benv))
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
            case al_truthy(Ok) of
                true -> xa_o2_bce_filter_ext_lelen(al_cdr(Pairs), Args, Ptypes, Benv, Funs, Mset, al_cons(Pr, Acc));
                false -> xa_o2_bce_filter_ext_lelen(al_cdr(Pairs), Args, Ptypes, Benv, Funs, Mset, Acc)
            end
    end.

%% Verifies an incremented loop index `i + k` is guarded by `i < (len ctr)` or `i < bound_j` for a proven `lelen` pair.
xa_o2_bce_self_lelen_ub_p(Ltb, Pshad, Ge0, Lepairs, Pnames) ->
    case (Ltb =:= nil orelse Ltb =:= []) of
        true -> nil;
        false ->
            B = al_car(Ltb),
            case (al_car(B) =:= len) of
                true ->
                    case (al_truthy(xa_str_in_list_p(al_cdr(B), Pnames)) andalso al_null(xa_sb_has_p(al_cdr(B), Pshad))) of
                        true -> true;
                        false -> xa_o2_bce_self_lelen_ub_p(al_cdr(Ltb), Pshad, Ge0, Lepairs, Pnames)
                    end;
                false ->
                    Bj = al_cdr(B),
                    case (al_null(xa_sb_has_p(Bj, Pshad)) andalso
                        al_truthy(xa_o2_bce_avl_true(Bj, Ge0)) andalso
                        al_truthy(xa_o2_bce_has_pj_in_pairs_p(Bj, Pnames, Lepairs))) of
                        true -> true;
                        false -> xa_o2_bce_self_lelen_ub_p(al_cdr(Ltb), Pshad, Ge0, Lepairs, Pnames)
                    end
            end
    end.

%% Checks whether parameter name `pj` is the upper-bound variable of any active `(j . k)` `lelen` pair.
xa_o2_bce_has_pj_in_pairs_p(Pj, Pnames, Lepairs) ->
    case (Lepairs =:= nil orelse Lepairs =:= []) of
        true -> nil;
        false ->
            Pr = al_car(Lepairs),
            case (al_nth(al_car(Pr), Pnames) =:= Pj) of
                true -> true;
                false -> xa_o2_bce_has_pj_in_pairs_p(Pj, Pnames, al_cdr(Lepairs))
            end
    end.

%% Proves a self-recursive step `(fx+ i k)` (`1 <= k <= 1024`) stays `>= 0` without overflow because `i` is
%% `ge0` and upper-bounded.
xa_o2_bce_self_step_ge0_p(Arg, Pn, Pshad, Benv, Lepairs, Funs, Pnames) ->
    case (al_null((is_list(Arg) andalso Arg =/= [])) orelse al_null(is_atom(al_car(Arg)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Arg)),
            Args = al_cdr(Arg),
            case ((not (xa_list_len(Args) =:= 2)) orelse
                al_null(xa_o2_bce_unshad_bi_p(Hn, xa_o2_bce_env_shad(Benv), Funs))) of
                true -> nil;
                false -> case ((Hn =:= "fx+") orelse (Hn =:= "+")) of
                    true -> A0 = al_car(Args),
                    A1 = al_nth(1, Args),
                    K = case (is_atom(A0) andalso (al_str(A0) =:= Pn) andalso al_null(xa_sb_has_p(Pn, Pshad))) of
                        true -> A1;
                        false -> case (is_atom(A1) andalso (al_str(A1) =:= Pn) andalso al_null(xa_sb_has_p(Pn, Pshad))) of
                            true -> A0;
                            false -> nil
                        end
                    end,
                    case (is_number(K) andalso (K >= 1) andalso (K =< 1024)) of
                        true ->
                            Lhit = xa_avl_get(Pn, xa_o2_bce_env_ltbnd(Benv)),
                            Ge0 = xa_o2_bce_env_ge0(Benv),
                            case (not (Lhit =:= nil orelse Lhit =:= [])) of
                                true ->
                                    case al_truthy(xa_o2_bce_avl_true(Pn, Ge0)) of
                                        true ->
                                            xa_o2_bce_self_lelen_ub_p(al_cdr(Lhit), Pshad, Ge0, Lepairs, Pnames);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Intersects `ge0` parameter flags on a self-recursive call, allowing unchanged pass-through, `>= 0` const,
%% or guarded `i + k` steps.
xa_o2_bce_merge_self_ge0(Flags, Args, Pnames, Pshad, Benv, Lepairs, Funs, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true ->
                    xa_o2_bce_merge_self_ge0(
                        al_cdr(Flags),
                        al_cdr(Args),
                        Pnames,
                        Pshad,
                        Benv,
                        Lepairs,
                        Funs,
                        al_cons(0, Acc)
                    );
                false ->
                    A0 = al_car(Args),
                    Pn = al_car(Pnames),
                    Ok = case (is_atom(A0) andalso (al_str(A0) =:= Pn) andalso al_null(xa_sb_has_p(Pn, Pshad))) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case case is_number(A0) of
                                true ->
                                    case (A0 >= 0) of true -> xa_fixnum_fits(A0); false -> nil end;
                                false -> nil
                            end of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xa_o2_bce_self_step_ge0_p(A0, Pn, Pshad, Benv, Lepairs, Funs, Pnames)
                            end
                    end,
                    xa_o2_bce_merge_self_ge0(
                        al_cdr(Flags),
                        al_cdr(Args),
                        al_cdr(Pnames),
                        Pshad,
                        Benv,
                        Lepairs,
                        Funs,
                        al_cons(case al_truthy(Ok) of
                            true -> 1;
                            false -> 0
                        end, Acc)
                    )
            end
    end.

%% Intersects `ge0` parameter flags on an external call site using `xa-o2-bce-arg-ge0-p`.
xa_o2_bce_merge_ext_ge0(Flags, Args, Benv, Funs, Mset, Acc) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Flg = al_car(Flags),
            case (Flg =:= 0) of
                true -> xa_o2_bce_merge_ext_ge0(al_cdr(Flags), al_cdr(Args), Benv, Funs, Mset, al_cons(0, Acc));
                false ->
                    Ok = xa_o2_bce_arg_ge0_p(al_car(Args), Benv, Funs, Mset),
                    xa_o2_bce_merge_ext_ge0(
                        al_cdr(Flags),
                        al_cdr(Args),
                        Benv,
                        Funs,
                        Mset,
                        al_cons(case al_truthy(Ok) of
                            true -> 1;
                            false -> 0
                        end, Acc)
                    )
            end
    end.

%% Marks a function as escaped (first-class value or arity mismatch) in the BCE table, clearing all its
%% range invariants.
xa_o2_bce_mark_esc(Nm, Tbl) ->
    Ent = xa_sb_get_val(Nm, Tbl),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> Tbl;
        false -> case al_truthy(al_nth(0, Ent)) of
            true -> Tbl;
            false -> xa_sb_put(Nm, [true, al_nth(1, Ent), nil, nil], Tbl)
        end
    end.

%% Return true if every flag in a BCE `ge0` flag list is already `0`.
xa_o2_bce_flags_all_zero_p(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false -> case (al_car(Fs) =:= 1) of
            true -> nil;
            false -> xa_o2_bce_flags_all_zero_p(al_cdr(Fs))
        end
    end.

%% Records a direct call site against the BCE table in `lelen`, `ge0`, or `both` mode for fixpoint convergence.
xa_o2_bce_record_call(Hn, Args, Curfn, Mode, Benv, Pshad, Mset, Funs, Finfo, Tbl) ->
    Ent = xa_sb_get_val(Hn, Tbl),
    case (Ent =:= nil orelse Ent =:= []) of
        true -> Tbl;
        false -> case al_truthy(al_nth(0, Ent)) of
            true -> Tbl;
            false -> Frec = xa_sb_get_val(Hn, Funs),
            case (not (xa_list_len(Args) =:= al_nth(1, Frec))) of
                true -> xa_o2_bce_mark_esc(Hn, Tbl);
                false ->
                    Olel = al_nth(2, Ent),
                    Oge0 = al_nth(3, Ent),
                    Oseen = al_nth(1, Ent),
                    case (al_truthy(Oseen) andalso
                        (Olel =:= nil orelse Olel =:= []) andalso
                        al_truthy(xa_o2_bce_flags_all_zero_p(Oge0))) of
                        true -> Tbl;
                        false ->
                            Fi = xa_sb_get_val(Hn, Finfo),
                            Pnames = al_nth(0, Fi),
                            Ptypes = al_nth(1, Fi),
                            case (Mode =:= both) of
                                true -> Nlel = case (Olel =:= nil orelse Olel =:= []) of
                                    true -> nil;
                                    false -> case (Hn =:= Curfn) of
                                        true -> xa_o2_bce_self_filter_lelen(Olel, Args, Pnames, Pshad, nil);
                                        false -> xa_o2_bce_filter_ext_lelen(Olel, Args, Ptypes, Benv, Funs, Mset, nil)
                                    end
                                end,
                                Nge0 = case (Hn =:= Curfn) of
                                    true -> xa_o2_bce_merge_self_ge0(Oge0, Args, Pnames, Pshad, Benv, Nlel, Funs, nil);
                                    false -> xa_o2_bce_merge_ext_ge0(Oge0, Args, Benv, Funs, Mset, nil)
                                end,
                                Nseen = case Oseen of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        (not (Hn =:= Curfn))
                                end,
                                xa_sb_put(Hn, [nil, Nseen, Nlel, Nge0], Tbl);
                                false -> case (Mode =:= lelen) of
                                    true -> Nlel_1 = case (Olel =:= nil orelse Olel =:= []) of
                                        true -> nil;
                                        false -> case (Hn =:= Curfn) of
                                            true -> xa_o2_bce_self_filter_lelen(Olel, Args, Pnames, Pshad, nil);
                                            false -> xa_o2_bce_filter_ext_lelen(Olel, Args, Ptypes, Benv, Funs, Mset, nil)
                                        end
                                    end,
                                    Nseen_1 = case Oseen of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            (not (Hn =:= Curfn))
                                    end,
                                    xa_sb_put(Hn, [nil, Nseen_1, Nlel_1, Oge0], Tbl);
                                    false -> Nge0_1 = case (Hn =:= Curfn) of
                                        true -> xa_o2_bce_merge_self_ge0(Oge0, Args, Pnames, Pshad, Benv, Olel, Funs, nil);
                                        false -> xa_o2_bce_merge_ext_ge0(Oge0, Args, Benv, Funs, Mset, nil)
                                    end,
                                    Nseen_2 = case Oseen of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            (not (Hn =:= Curfn))
                                    end,
                                    xa_sb_put(Hn, [nil, Nseen_2, Olel, Nge0_1], Tbl)
                                end
                            end
                    end
            end
        end
    end.

%% Pushes expressions paired with `(benv pshad)` onto the BCE call-site scanner stack.
xa_o2_bce_push_list(Xs, Benv, Pshad, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_bce_push_list(al_cdr(Xs), Benv, Pshad, al_cons([al_car(Xs), Benv, Pshad], Stk))
    end.

%% Pushes `and`/`or` operands onto the BCE stack, refining `benv` across short-circuiting left-to-right conditions.
xa_o2_bce_push_andor(Args, Isand, Benv, Pshad, Funs, Mset, Stk) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Args)) of
            true -> al_cons([al_car(Args), Benv, Pshad], Stk);
            false -> A0 = al_car(Args),
            Nb = xa_o2_bce_narrow(A0, Isand, Benv, Funs, Mset),
            xa_o2_bce_push_andor(al_cdr(Args), Isand, Nb, Pshad, Funs, Mset, al_cons([A0, Benv, Pshad], Stk))
        end
    end.

%% Pushes `cond` clauses onto the BCE stack, refining each body with its test true and later clauses with
%% earlier tests false.
xa_o2_bce_push_cond(Cls, Benv, Pshad, Funs, Globs, Mset, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xa_o2_bce_push_cond(al_cdr(Cls), Benv, Pshad, Funs, Globs, Mset, Stk);
                false ->
                    Tst = al_car(Cl),
                    Cbody = al_cdr(Cl),
                    Isdef = xa_o2_tf_cond_kw_p(Tst, xa_o2_bce_env_shad(Benv), Funs, Globs),
                    Tbenv = case al_truthy(Isdef) of
                        true -> Benv;
                        false -> xa_o2_bce_narrow(Tst, true, Benv, Funs, Mset)
                    end,
                    Nbenv = case (al_truthy(Isdef) orelse
                        al_truthy(xa_cond_is_default_p(Tst, xa_avl_get("t", xa_o2_bce_env_shad(Benv))))) of
                        true -> Benv;
                        false -> xa_o2_bce_narrow(Tst, nil, Benv, Funs, Mset)
                    end,
                    S1 = xa_o2_bce_push_list(Cbody, Tbenv, Pshad, Stk),
                    S2 = case al_truthy(Isdef) of
                        true -> S1;
                        false -> al_cons([Tst, Benv, Pshad], S1)
                    end,
                    xa_o2_bce_push_cond(al_cdr(Cls), Nbenv, Pshad, Funs, Globs, Mset, S2)
            end
    end.

%% Pushes `case` clause bodies onto the BCE call-site scanner stack.
xa_o2_bce_push_case(Cls, Benv, Pshad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            S1 = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_bce_push_list(al_cdr(Cl), Benv, Pshad, Stk);
                false -> Stk
            end,
            xa_o2_bce_push_case(al_cdr(Cls), Benv, Pshad, S1)
    end.

%% Sequentially pushes `let*` RHSs, shadowing and propagating BCE facts into each subsequent binding and body.
xa_o2_bce_push_letstar(Bnds, Lbody, Benv, Pshad, Tstate, Funs, Mset, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_o2_bce_push_list(Lbody, Benv, Pshad, Stk);
        false ->
            B0 = al_car(Bnds),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse
                al_null(al_pairp(al_cdr(B0))) orelse
                al_null(is_atom(xa_mac_bnd_var(B0)))) of
                true -> xa_o2_bce_push_letstar(al_cdr(Bnds), Lbody, Benv, Pshad, Tstate, Funs, Mset, Stk);
                false ->
                    Vsym = xa_mac_bnd_var(B0),
                    Vn = al_str(Vsym),
                    Rhs = al_nth(1, B0),
                    S1 = al_cons([Rhs, Benv, Pshad], Stk),
                    B1 = xa_o2_bce_shadow_names_benv([Vsym], Mset, Benv),
                    Nb0 = xa_o2_bce_bind_one_fact(Vn, Rhs, Benv, B1, Tstate, Funs, Mset),
                    Nb = xa_o2_bce_purge_targets_benv([Vn], Nb0),
                    xa_o2_bce_push_letstar(al_cdr(Bnds), Lbody, Nb, xa_avl_put(Vn, true, Pshad), Tstate, Funs, Mset, S1)
            end
    end.

%% Pushes only compound expressions and symbols present in `tbl` onto the BCE call-site scanner stack.
xa_o2_bce_push_list_tbl(Xs, Benv, Pshad, Tbl, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false ->
            X = al_car(Xs),
            xa_o2_bce_push_list_tbl(
                al_cdr(Xs),
                Benv,
                Pshad,
                Tbl,
                case ((is_list(X) andalso X =/= []) orelse
                    (is_atom(X) andalso al_truthy(xa_sb_has_p(al_str(X), Tbl)))) of
                    true -> al_cons([X, Benv, Pshad], Stk);
                    false -> Stk
                end
            )
    end.

%% Explicit-stack BCE call-site scanner tracking flow-sensitive `>= 0` and `< (len c)` facts across `if`, `cond`,
%% `and`/`or`, `let`/`let*`, and `while`.
xa_o2_bce_scan_loop(Stk, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Tbl;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, Top),
            Benv = al_nth(1, Top),
            Pshad = al_nth(2, Top),
            Shad = xa_o2_bce_env_shad(Benv),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                case (al_truthy(xa_sb_has_p(Nm, Tbl)) andalso al_null(xa_sb_has_p(Nm, Shad))) of
                    true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, xa_o2_bce_mark_esc(Nm, Tbl));
                    false -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl)
                end;
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true ->
                            xa_o2_bce_scan_loop(
                                xa_o2_bce_push_list_tbl(Expr, Benv, Pshad, Tbl, Rem),
                                Curfn,
                                Mode,
                                Tstate,
                                Funs,
                                Globs,
                                Mset,
                                Finfo,
                                Tbl
                            );
                        false ->
                            case Hd of
                                quote -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                'if' -> Argc = xa_list_len(Args),
                                case ((Argc < 2) orelse (Argc > 3)) of
                                    true ->
                                        xa_o2_bce_scan_loop(
                                            xa_o2_bce_push_list_tbl(Args, Benv, Pshad, Tbl, Rem),
                                            Curfn,
                                            Mode,
                                            Tstate,
                                            Funs,
                                            Globs,
                                            Mset,
                                            Finfo,
                                            Tbl
                                        );
                                    false ->
                                        Tst = al_car(Args),
                                        S1 = case (Argc =:= 3) of
                                            true ->
                                                E2 = al_nth(2, Args),
                                                case ((is_list(E2) andalso E2 =/= []) orelse
                                                    (is_atom(E2) andalso al_truthy(xa_sb_has_p(al_str(E2), Tbl)))) of
                                                    true -> al_cons([E2, xa_o2_bce_narrow(Tst, nil, Benv, Funs, Mset), Pshad], Rem);
                                                    false -> Rem
                                                end;
                                            false -> Rem
                                        end,
                                        E1 = al_nth(1, Args),
                                        S2 = case ((is_list(E1) andalso E1 =/= []) orelse
                                            (is_atom(E1) andalso al_truthy(xa_sb_has_p(al_str(E1), Tbl)))) of
                                            true -> al_cons([E1, xa_o2_bce_narrow(Tst, true, Benv, Funs, Mset), Pshad], S1);
                                            false -> S1
                                        end,
                                        xa_o2_bce_scan_loop(
                                            case ((is_list(Tst) andalso Tst =/= []) orelse
                                                (is_atom(Tst) andalso al_truthy(xa_sb_has_p(al_str(Tst), Tbl)))) of
                                                true -> al_cons([Tst, Benv, Pshad], S2);
                                                false -> S2
                                            end,
                                            Curfn,
                                            Mode,
                                            Tstate,
                                            Funs,
                                            Globs,
                                            Mset,
                                            Finfo,
                                            Tbl
                                        )
                                end;
                                'and' -> xa_o2_bce_scan_loop(
                                    xa_o2_bce_push_andor(Args, true, Benv, Pshad, Funs, Mset, Rem),
                                    Curfn,
                                    Mode,
                                    Tstate,
                                    Funs,
                                    Globs,
                                    Mset,
                                    Finfo,
                                    Tbl
                                );
                                'or' -> xa_o2_bce_scan_loop(
                                    xa_o2_bce_push_andor(Args, nil, Benv, Pshad, Funs, Mset, Rem),
                                    Curfn,
                                    Mode,
                                    Tstate,
                                    Funs,
                                    Globs,
                                    Mset,
                                    Finfo,
                                    Tbl
                                );
                                'cond' -> xa_o2_bce_scan_loop(
                                    xa_o2_bce_push_cond(Args, Benv, Pshad, Funs, Globs, Mset, Rem),
                                    Curfn,
                                    Mode,
                                    Tstate,
                                    Funs,
                                    Globs,
                                    Mset,
                                    Finfo,
                                    Tbl
                                );
                                'case' -> S1_1 = case (is_list(Args) andalso Args =/= []) of
                                    true -> al_cons([al_car(Args), Benv, Pshad], xa_o2_bce_push_case(al_cdr(Args), Benv, Pshad, Rem));
                                    false -> Rem
                                end,
                                xa_o2_bce_scan_loop(S1_1, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                'let' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                    al_null(al_pairp(al_cdr(Args))) orelse
                                    al_null(xa_o2_sc_let_bnds_ok_p(al_car(Args)))) of
                                    true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                    false ->
                                        Bnds = al_car(Args),
                                        Bnames = xa_o2_let_bnd_names(Bnds, nil),
                                        B1 = xa_o2_bce_shadow_names_benv(Bnames, Mset, Benv),
                                        Nb0 = xa_o2_bce_bind_let_facts(Bnds, Bnds, Benv, B1, Tstate, Funs, Mset),
                                        Nb = xa_o2_bce_purge_targets_benv(Bnames, Nb0),
                                        S1_2 = xa_o2_bce_push_list_tbl(al_cdr(Args), Nb, xa_sym_set_add_list(Bnames, Pshad), Tbl, Rem),
                                        xa_o2_bce_scan_loop(
                                            xa_o2_bce_push_list_tbl(xa_o2_collect_rhss(Bnds, nil), Benv, Pshad, Tbl, S1_2),
                                            Curfn,
                                            Mode,
                                            Tstate,
                                            Funs,
                                            Globs,
                                            Mset,
                                            Finfo,
                                            Tbl
                                        )
                                end;
                                'let*' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                    true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                    false ->
                                        xa_o2_bce_scan_loop(
                                            xa_o2_bce_push_letstar(al_car(Args), al_cdr(Args), Benv, Pshad, Tstate, Funs, Mset, Rem),
                                            Curfn,
                                            Mode,
                                            Tstate,
                                            Funs,
                                            Globs,
                                            Mset,
                                            Finfo,
                                            Tbl
                                        )
                                end;
                                'mv-let' -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                    al_null(al_pairp(al_cdr(Args))) orelse
                                    al_null(xa_proper_list_p(al_car(Args))) orelse
                                    al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                    true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                    false ->
                                        Vars = al_car(Args),
                                        Nb_1 = xa_o2_bce_shadow_names_benv(Vars, Mset, Benv),
                                        S1_3 = al_cons([al_nth(1, Args), Benv, Pshad], xa_o2_bce_push_list_tbl(al_cdr(al_cdr(Args)), Nb_1, xa_sym_set_add_list(Vars, Pshad), Tbl, Rem)),
                                        xa_o2_bce_scan_loop(S1_3, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl)
                                end;
                                lambda -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                    al_null(xa_proper_list_p(al_car(Args))) orelse
                                    al_null(xa_o2_sc_all_syms_p(al_car(Args)))) of
                                    true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                    false ->
                                        Ps = al_car(Args),
                                        Nb_2 = xa_o2_bce_shadow_names_benv(Ps, Mset, Benv),
                                        xa_o2_bce_scan_loop(
                                            xa_o2_bce_push_list_tbl(al_cdr(Args), Nb_2, xa_sym_set_add_list(Ps, Pshad), Tbl, Rem),
                                            Curfn,
                                            Mode,
                                            Tstate,
                                            Funs,
                                            Globs,
                                            Mset,
                                            Finfo,
                                            Tbl
                                        )
                                end;
                                _ -> Hn = al_str(Hd),
                                case ((al_len(Hn) > 0) andalso (al_at(Hn, 0) =:= 95)) of
                                    true ->
                                        case (Hn =:= "__xa_vec_lit") of
                                            true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                            false -> case (Hn =:= "__xa_while") of
                                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                    true -> xa_o2_bce_scan_loop(Rem, Curfn, Mode, Tstate, Funs, Globs, Mset, Finfo, Tbl);
                                                    false ->
                                                        S1_4 = xa_o2_bce_push_list_tbl(
                                                            al_cdr(Args),
                                                            xa_o2_bce_narrow(al_car(Args), true, Benv, Funs, Mset),
                                                            Pshad,
                                                            Tbl,
                                                            Rem
                                                        ),
                                                        xa_o2_bce_scan_loop(
                                                            al_cons([al_car(Args), Benv, Pshad], S1_4),
                                                            Curfn,
                                                            Mode,
                                                            Tstate,
                                                            Funs,
                                                            Globs,
                                                            Mset,
                                                            Finfo,
                                                            Tbl
                                                        )
                                                end;
                                                false -> case ((Hn =:= "__xa_setq") orelse (Hn =:= "__xa_uniq")) of
                                                    true -> xa_o2_bce_scan_loop(
                                                        case al_pairp(al_cdr(Args)) of
                                                            true -> al_cons([al_nth(1, Args), Benv, Pshad], Rem);
                                                            false -> Rem
                                                        end,
                                                        Curfn,
                                                        Mode,
                                                        Tstate,
                                                        Funs,
                                                        Globs,
                                                        Mset,
                                                        Finfo,
                                                        Tbl
                                                    );
                                                    false -> Tbl2 = case (al_truthy(xa_sb_has_p(Hn, Tbl)) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                                        true -> xa_o2_bce_record_call(Hn, Args, Curfn, Mode, Benv, Pshad, Mset, Funs, Finfo, Tbl);
                                                        false -> Tbl
                                                    end,
                                                    xa_o2_bce_scan_loop(
                                                        xa_o2_bce_push_list_tbl(Args, Benv, Pshad, Tbl2, Rem),
                                                        Curfn,
                                                        Mode,
                                                        Tstate,
                                                        Funs,
                                                        Globs,
                                                        Mset,
                                                        Finfo,
                                                        Tbl2
                                                    )
                                                end
                                            end
                                        end;
                                    false ->
                                        Tbl2_1 = case (al_truthy(xa_sb_has_p(Hn, Tbl)) andalso al_null(xa_sb_has_p(Hn, Shad))) of
                                            true -> xa_o2_bce_record_call(Hn, Args, Curfn, Mode, Benv, Pshad, Mset, Funs, Finfo, Tbl);
                                            false -> Tbl
                                        end,
                                        xa_o2_bce_scan_loop(
                                            xa_o2_bce_push_list_tbl(Args, Benv, Pshad, Tbl2_1, Rem),
                                            Curfn,
                                            Mode,
                                            Tstate,
                                            Funs,
                                            Globs,
                                            Mset,
                                            Finfo,
                                            Tbl2_1
                                        )
                                end
                            end
                    end
                end
            end
    end.

%% Generates all candidate `(bound-param-idx . ctr-param-idx)` `lelen` pairs for unmutated parameters of a
%% `def-` function.
xa_o2_bce_seed_lelen(Pnames, Ptypes, Idx, Allnames, Alltypes, Mset, Seen, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pn = al_car(Pnames),
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            Okj = ((not (Pn =:= "nil")) andalso
                (not (Pn =:= "t")) andalso
                al_null(xa_sb_has_p(Pn, Seen)) andalso
                al_null(xa_sb_has_p(Pn, Mset)) andalso
                ((Pt =:= 0) orelse (Pt =:= 1))),
            Nacc = case al_truthy(Okj) of
                true -> xa_o2_bce_seed_lelen_k(Idx, Pn, Allnames, Alltypes, 0, Mset, Acc);
                false -> Acc
            end,
            xa_o2_bce_seed_lelen(
                al_cdr(Pnames),
                Rpt,
                (Idx + 1),
                Allnames,
                Alltypes,
                Mset,
                xa_avl_put(Pn, true, Seen),
                Nacc
            )
    end.

%% Pairs candidate bound parameter `j` with every distinct unmutated container-compatible parameter `k`.
xa_o2_bce_seed_lelen_k(J, Pnj, Klist, Ktypes, K, Mset, Acc) ->
    case (Klist =:= nil orelse Klist =:= []) of
        true -> Acc;
        false ->
            Pnk = al_car(Klist),
            Ptk = case (Ktypes =:= nil orelse Ktypes =:= []) of
                true -> 0;
                false -> al_car(Ktypes)
            end,
            Rptk = case (Ktypes =:= nil orelse Ktypes =:= []) of
                true -> nil;
                false -> al_cdr(Ktypes)
            end,
            Okk = case (not (J =:= K)) of
                true ->
                    case (not (Pnk =:= "nil")) of
                        true ->
                            case (not (Pnk =:= "t")) of
                                true ->
                                    case al_null(xa_sb_has_p(Pnk, Mset)) of
                                        true ->
                                            case (Ptk =:= 0) of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    xa_o2_bce_ctr_typ_p(Ptk)
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_o2_bce_seed_lelen_k(
                J,
                Pnj,
                al_cdr(Klist),
                Rptk,
                (K + 1),
                Mset,
                case al_truthy(Okk) of
                    true -> al_cons(al_cons(J, K), Acc);
                    false -> Acc
                end
            )
    end.

%% Initializes per-parameter `ge0` candidate flags (`1` for unique unmutated `any`/`i64` params, `0` otherwise).
xa_o2_bce_seed_ge0(Pnames, Ptypes, Mset, Seen, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pn = al_car(Pnames),
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            Ok = ((not (Pn =:= "nil")) andalso
                (not (Pn =:= "t")) andalso
                al_null(xa_sb_has_p(Pn, Seen)) andalso
                al_null(xa_sb_has_p(Pn, Mset)) andalso
                ((Pt =:= 0) orelse (Pt =:= 1))),
            xa_o2_bce_seed_ge0(
                al_cdr(Pnames),
                Rpt,
                Mset,
                xa_avl_put(Pn, true, Seen),
                al_cons(case al_truthy(Ok) of
                    true -> 1;
                    false -> 0
                end, Acc)
            )
    end.

%% Returns `t` if any entry in a BCE `ge0` flag list is `1` (candidate non-negative parameter).
xa_o2_bce_any_ge0_p(Flags) ->
    case (Flags =:= nil orelse Flags =:= []) of
        true -> nil;
        false -> case (al_car(Flags) =:= 1) of
            true -> true;
            false -> xa_o2_bce_any_ge0_p(al_cdr(Flags))
        end
    end.

%% Seeds untraced, non-exported `defun-local` functions with initial `lelen` and `ge0` candidate invariants for BCE,
%% skipping functions with no candidate facts and reusing precomputed `mres-tbl` entries when available.
xa_o2_bce_init_cands_with(Names, Mod, Hasexps, Expset, Tfn, Funs, Ftypes, MresTbl, Finfo, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Finfo, Tbl);
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            case (Frec =:= nil orelse Frec =:= []) of
                true ->
                    xa_o2_bce_init_cands_with(
                        al_cdr(Names),
                        Mod,
                        Hasexps,
                        Expset,
                        Tfn,
                        Funs,
                        Ftypes,
                        MresTbl,
                        Finfo,
                        Tbl
                    );
                false ->
                    Fid = al_car(Frec),
                    Arity = al_nth(1, Frec),
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    Lhit = xa_sb_get(Fn, xa_cmod_xcmlocals(Mod)),
                    Isloc = case (not (Lhit =:= nil orelse Lhit =:= [])) of true -> al_cdr(Lhit); false -> nil end,
                    Isexp = (not al_null(xa_sb_has_p(Fn, Expset))),
                    case ((Isloc =:= nil orelse Isloc =:= []) orelse
                        al_truthy(Isexp) orelse
                        (Fid =< 0) orelse
                        (Arity =< 0) orelse
                        (Body =:= nil orelse Body =:= []) orelse
                        al_truthy(xa_trace_matches_p(Tfn, Fn)) orelse
                        (Fn =:= "xa-std-lparen") orelse
                        (Fn =:= "xa-std-rparen")) of
                        true ->
                            xa_o2_bce_init_cands_with(
                                al_cdr(Names),
                                Mod,
                                Hasexps,
                                Expset,
                                Tfn,
                                Funs,
                                Ftypes,
                                MresTbl,
                                Finfo,
                                Tbl
                            );
                        false ->
                            Mhit = xa_sb_get_val(Fn, MresTbl),
                            Mres = case (not (Mhit =:= nil orelse Mhit =:= [])) of
                                true -> Mhit;
                                false -> xa_analyze_fn_body_with(Params, Body)
                            end,
                            Mset = al_nth(2, Mres),
                            Pnames = xa_param_names_list(Params, nil),
                            Fthit = xa_sb_get_val(Fn, Ftypes),
                            Ptypes = case (Fthit =:= nil orelse Fthit =:= []) of
                                true -> nil;
                                false -> al_car(Fthit)
                            end,
                            Le0 = xa_o2_bce_seed_lelen(Pnames, Ptypes, 0, Pnames, Ptypes, Mset, nil, nil),
                            Ge0 = xa_o2_bce_seed_ge0(Pnames, Ptypes, Mset, nil, nil),
                            case ((Le0 =:= nil orelse Le0 =:= []) andalso al_null(xa_o2_bce_any_ge0_p(Ge0))) of
                                true ->
                                    xa_o2_bce_init_cands_with(
                                        al_cdr(Names),
                                        Mod,
                                        Hasexps,
                                        Expset,
                                        Tfn,
                                        Funs,
                                        Ftypes,
                                        MresTbl,
                                        Finfo,
                                        Tbl
                                    );
                                false ->
                                    Shad0 = xa_sym_set_add_list(Params, nil),
                                    Tenv0 = xa_typ_env_bind_params(Params, Ptypes, nil),
                                    Nfinfo = xa_sb_put(Fn, [Pnames, Ptypes, Mset, Shad0, Tenv0], Finfo),
                                    Ntbl = xa_sb_put(Fn, [nil, nil, Le0, Ge0], Tbl),
                                    xa_o2_bce_init_cands_with(
                                        al_cdr(Names),
                                        Mod,
                                        Hasexps,
                                        Expset,
                                        Tfn,
                                        Funs,
                                        Ftypes,
                                        MresTbl,
                                        Nfinfo,
                                        Ntbl
                                    )
                            end
                    end
            end
    end.

%% Populates a function's entry `benv` `lelen` map from its currently proven `(j . k)` parameter pairs.
xa_o2_bce_seed_fn_lelen(Pairs, Pnames, Lelen) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Lelen;
        false ->
            Pr = al_car(Pairs),
            xa_o2_bce_seed_fn_lelen(
                al_cdr(Pairs),
                Pnames,
                xa_o2_bce_add_lelen(al_nth(al_car(Pr), Pnames), al_nth(al_cdr(Pr), Pnames), Lelen)
            )
    end.

%% Populates a function's entry `benv` `ge0` set from its currently proven `ge0` parameter flags.
xa_o2_bce_seed_fn_ge0(Pnames, Flags, Ge0) ->
    case ((Pnames =:= nil orelse Pnames =:= []) orelse (Flags =:= nil orelse Flags =:= [])) of
        true -> Ge0;
        false -> case (al_car(Flags) =:= 1) of
            true -> xa_o2_bce_seed_fn_ge0(al_cdr(Pnames), al_cdr(Flags), xa_avl_put(al_car(Pnames), true, Ge0));
            false -> xa_o2_bce_seed_fn_ge0(al_cdr(Pnames), al_cdr(Flags), Ge0)
        end
    end.

%% Constructs a function's entry BCE environment (`benv`) combining parameter types with current
%% inter-procedural `ge0`/`lelen` proofs.
xa_o2_bce_fn_benv0(Fn, Funs, Ftypes, Tbl, Finfo) ->
    Fi = xa_sb_get_val(Fn, Finfo),
    case (not (Fi =:= nil orelse Fi =:= [])) of
        true ->
            Pnames = al_nth(0, Fi),
            Shad0 = al_nth(3, Fi),
            Tenv0 = al_nth(4, Fi),
            Ent = xa_sb_get_val(Fn, Tbl),
            case ((Ent =:= nil orelse Ent =:= []) orelse al_truthy(al_nth(0, Ent))) of
                true -> xa_o2_bce_env_mk(Shad0, Tenv0, nil, nil, nil, nil);
                false ->
                    Ge0 = xa_o2_bce_seed_fn_ge0(Pnames, al_nth(3, Ent), nil),
                    Lelen = xa_o2_bce_seed_fn_lelen(al_nth(2, Ent), Pnames, nil),
                    xa_o2_bce_env_mk(Shad0, Tenv0, Ge0, Lelen, nil, nil)
            end;
        false ->
            Frec = xa_sb_get_val(Fn, Funs),
            Params = al_nth(2, Frec),
            Fthit = xa_sb_get_val(Fn, Ftypes),
            Ptypes = case (Fthit =:= nil orelse Fthit =:= []) of
                true -> nil;
                false -> al_car(Fthit)
            end,
            Shad0_1 = xa_sym_set_add_list(Params, nil),
            Tenv0_1 = xa_typ_env_bind_params(Params, Ptypes, nil),
            xa_o2_bce_env_mk(Shad0_1, Tenv0_1, nil, nil, nil, nil)
    end.

%% Runs one BCE call-site/escape scan sweep across function bodies mentioning any BCE candidate, reusing `mres-tbl`.
xa_o2_bce_scan_defuns_with(Names, Mode, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            Body = al_nth(3, Frec),
            case ((Body =:= nil orelse Body =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Body, Tbl))) of
                true -> xa_o2_bce_scan_defuns_with(al_cdr(Names), Mode, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl);
                false ->
                    Params = al_nth(2, Frec),
                    Fi = xa_sb_get_val(Fn, Finfo),
                    Mset = case (not (Fi =:= nil orelse Fi =:= [])) of
                        true -> al_nth(2, Fi);
                        false -> case (not al_null(xa_sb_get_val(Fn, MresTbl))) of
                            true -> al_nth(2, xa_sb_get_val(Fn, MresTbl));
                            false -> al_nth(2, xa_analyze_fn_body_with(Params, Body))
                        end
                    end,
                    Benv0 = xa_o2_bce_fn_benv0(Fn, Funs, Ftypes, Tbl, Finfo),
                    Tstate = [Fn, Ftypes, Stypes, Mset, sound, Funs],
                    Ntbl = xa_o2_bce_scan_loop(
                        xa_o2_bce_push_list(Body, Benv0, nil, nil),
                        Fn,
                        Mode,
                        Tstate,
                        Funs,
                        Globs,
                        Mset,
                        Finfo,
                        Tbl
                    ),
                    xa_o2_bce_scan_defuns_with(al_cdr(Names), Mode, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Ntbl)
            end
    end.

%% Executes one full BCE analysis sweep across all module functions and top-level forms with optional `mres-tbl`.
xa_o2_bce_run_pass_with(Names, Tops, Mode, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl) ->
    T1 = xa_o2_bce_scan_defuns_with(Names, Mode, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl),
    case ((Tops =:= nil orelse Tops =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Tops, T1))) of
        true -> T1;
        false ->
            Tmset = xa_typ_scan_mset_loop(Tops, nil),
            Benv0 = xa_o2_bce_env_mk(nil, nil, nil, nil, nil, nil),
            Tstate = ["", Ftypes, Stypes, Tmset, sound, Funs],
            xa_o2_bce_scan_loop(
                xa_o2_bce_push_list(Tops, Benv0, nil, nil),
                "",
                Mode,
                Tstate,
                Funs,
                Globs,
                Tmset,
                Finfo,
                T1
            )
    end.

%% Diffs two BCE summary tables over the function list and returns names whose entry-env facts (`esc`, `lelen`, `ge0`)
%% actually changed (ignoring the `called` bit, which does not affect `xa-o2-bce-fn-benv0`).
xa_o2_bce_changed_names(Names, T1, T2, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Names),
            H1 = xa_sb_get_val(Fn, T1),
            H2 = xa_sb_get_val(Fn, T2),
            case ((H1 =:= H2) orelse
                ((not (H1 =:= nil orelse H1 =:= [])) andalso
                    (not (H2 =:= nil orelse H2 =:= [])) andalso
                    (al_nth(0, H1) =:= al_nth(0, H2)) andalso
                    (al_nth(2, H1) =:= al_nth(2, H2)) andalso
                    (al_nth(3, H1) =:= al_nth(3, H2)))) of
                true -> xa_o2_bce_changed_names(al_cdr(Names), T1, T2, Acc);
                false -> xa_o2_bce_changed_names(al_cdr(Names), T1, T2, al_cons(Fn, Acc))
            end
    end.

%% Iterates BCE inter-procedural analysis over only the dirty function subset (up to 64 rounds), reusing `mres-tbl`.
xa_o2_bce_fixpt_dirty_with(Allnames, Dirty, Mode, Round, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl) ->
    case (Round >= 64) of
        true -> nil;
        false ->
            Ntbl = xa_o2_bce_scan_defuns_with(Dirty, Mode, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl),
            Ndirty = xa_o2_bce_changed_names(Allnames, Tbl, Ntbl, nil),
            case (Ndirty =:= nil orelse Ndirty =:= []) of
                true -> Ntbl;
                false ->
                    xa_o2_bce_fixpt_dirty_with(
                        Allnames,
                        Ndirty,
                        Mode,
                        (Round + 1),
                        Funs,
                        Globs,
                        Ftypes,
                        Stypes,
                        Finfo,
                        MresTbl,
                        Ntbl
                    )
            end
    end.

%% Iterates `xa-o2-bce-run-pass-with` up to 64 rounds until inter-procedural `ge0`/`lelen` invariants stabilize.
xa_o2_bce_fixpt_with(Names, Tops, Mode, Round, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl) ->
    case (Round >= 64) of
        true -> nil;
        false ->
            Ntbl = xa_o2_bce_run_pass_with(Names, Tops, Mode, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl),
            Dirty = xa_o2_bce_changed_names(Names, Tbl, Ntbl, nil),
            case (Dirty =:= nil orelse Dirty =:= []) of
                true -> Ntbl;
                false ->
                    xa_o2_bce_fixpt_dirty_with(
                        Names,
                        Dirty,
                        Mode,
                        (Round + 1),
                        Funs,
                        Globs,
                        Ftypes,
                        Stypes,
                        Finfo,
                        MresTbl,
                        Ntbl
                    )
            end
    end.

%% Extracts parameter names whose finalized BCE `ge0` flag remained `1`.
xa_o2_bce_collect_ge0(Pnames, Flags, Acc) ->
    case ((Pnames =:= nil orelse Pnames =:= []) orelse (Flags =:= nil orelse Flags =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_o2_bce_collect_ge0(
                al_cdr(Pnames),
                al_cdr(Flags),
                case (al_car(Flags) =:= 1) of
                    true -> al_cons(al_car(Pnames), Acc);
                    false -> Acc
                end
            )
    end.

%% Maps finalized `(bound-idx . ctr-idx)` BCE `lelen` pairs into `(bound-name . ctr-name)` pairs.
xa_o2_bce_collect_lelen(Pnames, Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pr = al_car(Pairs),
            xa_o2_bce_collect_lelen(
                Pnames,
                al_cdr(Pairs),
                al_cons(al_cons(al_nth(al_car(Pr), Pnames), al_nth(al_cdr(Pr), Pnames)), Acc)
            )
    end.

%% Builds the final `bcetbl` mapping called, non-escaped local functions to `(ge0-params . lelen-pairs)`.
xa_o2_bce_finalize(Names, Tbl, Finfo, Out) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Out;
        false ->
            Fn = al_car(Names),
            Ent = xa_sb_get_val(Fn, Tbl),
            case (Ent =:= nil orelse Ent =:= []) of
                true -> xa_o2_bce_finalize(al_cdr(Names), Tbl, Finfo, Out);
                false -> case (al_truthy(al_nth(0, Ent)) orelse al_null(al_nth(1, Ent))) of
                    true -> xa_o2_bce_finalize(al_cdr(Names), Tbl, Finfo, Out);
                    false -> Pnames = al_nth(0, xa_sb_get_val(Fn, Finfo)),
                    Ge0s = xa_o2_bce_collect_ge0(Pnames, al_nth(3, Ent), nil),
                    Lelens = xa_o2_bce_collect_lelen(Pnames, al_nth(2, Ent), nil),
                    case ((Ge0s =:= nil orelse Ge0s =:= []) andalso (Lelens =:= nil orelse Lelens =:= [])) of
                        true -> xa_o2_bce_finalize(al_cdr(Names), Tbl, Finfo, Out);
                        false -> xa_o2_bce_finalize(al_cdr(Names), Tbl, Finfo, xa_sb_put(Fn, al_cons(Ge0s, Lelens), Out))
                    end
                end
            end
    end.

%% Top-level `-O2` inter-procedural BCE analysis reusing precomputed `expset` and `mres-tbl`.
xa_o2_compute_bcetbl_with(Mod, Hasexps, Expset, MresTbl) ->
    Names = xa_cmod_xcmfunord(Mod),
    Funs = xa_cmod_xcmfuns(Mod),
    Globs = xa_cmod_xcmglobs(Mod),
    Tt = xa_cmod_typtbl(Mod),
    Ftypes = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    Stypes = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    Sr = xa_o2_bce_init_cands_with(
        Names,
        Mod,
        Hasexps,
        Expset,
        xa_cmod_trace_fn(Mod),
        Funs,
        Ftypes,
        MresTbl,
        nil,
        nil
    ),
    Finfo = al_car(Sr),
    Tbl0 = al_cdr(Sr),
    case (Tbl0 =:= nil orelse Tbl0 =:= []) of
        true -> nil;
        false ->
            Tops = xa_cmod_xcmtops(Mod),
            Tbl1 = xa_o2_bce_fixpt_with(Names, Tops, both, 0, Funs, Globs, Ftypes, Stypes, Finfo, MresTbl, Tbl0),
            case (Tbl1 =:= nil orelse Tbl1 =:= []) of
                true -> nil;
                false -> xa_o2_bce_finalize(Names, Tbl1, Finfo, nil)
            end
    end.

%% Single-pass bitmask-filtered FBIP candidate seeder populating `cons`, `vec`, `map`, and `rev` candidate tables
%% simultaneously while reusing `fseed` and cached `mres-tbl`.
xa_o2_fbip_seed_all(Names, Mod, Funs, Hasexps, Expset, Fseed, DoC, DoR, MresTbl, C0, V0, M0, R0) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> [C0, V0, M0, R0];
        false ->
            Fn = al_car(Names),
            case al_null(xa_fp_can_seed_p(Fn, Mod, Hasexps, Expset)) of
                true ->
                    xa_o2_fbip_seed_all(
                        al_cdr(Names),
                        Mod,
                        Funs,
                        Hasexps,
                        Expset,
                        Fseed,
                        DoC,
                        DoR,
                        MresTbl,
                        C0,
                        V0,
                        M0,
                        R0
                    );
                false ->
                    Frec = xa_sb_get_val(Fn, Funs),
                    Arity = al_nth(1, Frec),
                    case (Arity =:= 0) of
                        true ->
                            xa_o2_fbip_seed_all(
                                al_cdr(Names),
                                Mod,
                                Funs,
                                Hasexps,
                                Expset,
                                Fseed,
                                DoC,
                                DoR,
                                MresTbl,
                                C0,
                                V0,
                                M0,
                                R0
                            );
                        false ->
                            Params = al_nth(2, Frec),
                            Body = al_nth(3, Frec),
                            Mask = xa_o2_fbip_body_mask_loop(Body, Fn, 0),
                            NeedC = case al_truthy(DoC) of true -> ((Mask band 3) =:= 3); false -> nil end,
                            NeedV = ((Mask band 5) =:= 5),
                            NeedM = ((Mask band 9) =:= 9),
                            NeedR = case al_truthy(DoR) of true -> (not ((Mask band 16) =:= 0)); false -> nil end,
                            case al_null(case NeedC of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case NeedV of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            case NeedM of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> NeedR end
                                    end
                            end) of
                                true ->
                                    xa_o2_fbip_seed_all(
                                        al_cdr(Names),
                                        Mod,
                                        Funs,
                                        Hasexps,
                                        Expset,
                                        Fseed,
                                        DoC,
                                        DoR,
                                        MresTbl,
                                        C0,
                                        V0,
                                        M0,
                                        R0
                                    );
                                false ->
                                    Mhit = xa_sb_get_val(Fn, MresTbl),
                                    Mres = case (not (Mhit =:= nil orelse Mhit =:= [])) of
                                        true -> Mhit;
                                        false -> xa_analyze_fn_body_with(Params, Body)
                                    end,
                                    Cset = al_nth(1, Mres),
                                    Mset = al_nth(2, Mres),
                                    Nc = case al_truthy(NeedC) of
                                        true ->
                                            Bs = xa_o2_bshad_loop(Body, xa_o2_bshad_names(Params, Fseed)),
                                            Fres = xa_o2_lin_init_flags(Fn, Arity, Params, 0, Params, Body, Mset, Cset, nil, nil, Bs),
                                            case (Fres =:= nil orelse Fres =:= []) of
                                                true -> C0;
                                                false -> xa_sb_put(Fn, [0, 0, al_cdr(Fres)], C0)
                                            end;
                                        false -> C0
                                    end,
                                    Nv = case al_truthy(NeedV) of
                                        true ->
                                            Fres_1 = xa_o2_vlin_init_flags(Fn, Arity, Params, 0, Params, Body, Mset, Cset, nil, Funs, nil),
                                            case (Fres_1 =:= nil orelse Fres_1 =:= []) of
                                                true -> V0;
                                                false -> xa_sb_put(Fn, [0, 0, al_cdr(Fres_1)], V0)
                                            end;
                                        false -> V0
                                    end,
                                    Nm = case al_truthy(NeedM) of
                                        true ->
                                            Fres_2 = xa_o2_mlin_init_flags(Fn, Arity, Params, 0, Params, Body, Mset, Cset, nil, Funs, nil),
                                            case (Fres_2 =:= nil orelse Fres_2 =:= []) of
                                                true -> M0;
                                                false -> xa_sb_put(Fn, [0, 0, al_cdr(Fres_2)], M0)
                                            end;
                                        false -> M0
                                    end,
                                    Nr = case al_truthy(NeedR) of
                                        true ->
                                            Fres_3 = xa_o2_rlin_init_flags(Fn, Arity, Params, 0, Params, Body, Mset, Cset, nil, nil),
                                            case (Fres_3 =:= nil orelse Fres_3 =:= []) of
                                                true -> R0;
                                                false -> xa_sb_put(Fn, [0, 0, al_cdr(Fres_3)], R0)
                                            end;
                                        false -> R0
                                    end,
                                    xa_o2_fbip_seed_all(
                                        al_cdr(Names),
                                        Mod,
                                        Funs,
                                        Hasexps,
                                        Expset,
                                        Fseed,
                                        DoC,
                                        DoR,
                                        MresTbl,
                                        Nc,
                                        Nv,
                                        Nm,
                                        Nr
                                    )
                            end
                    end
            end
    end.

%% Build union lookup table of all seeded FBIP candidates (`ccand`, `vcand`, `mcand`, `rcand`) for single-pass caller filtering.
xa_o2_fbip_union_cands(Names, Ccand, Vcand, Mcand, Rcand, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Names),
            case ((al_truthy(Ccand) andalso al_truthy(xa_sb_has_p(Fn, Ccand))) orelse
                (al_truthy(Vcand) andalso al_truthy(xa_sb_has_p(Fn, Vcand))) orelse
                (al_truthy(Mcand) andalso al_truthy(xa_sb_has_p(Fn, Mcand))) orelse
                (al_truthy(Rcand) andalso al_truthy(xa_sb_has_p(Fn, Rcand)))) of
                true -> xa_o2_fbip_union_cands(al_cdr(Names), Ccand, Vcand, Mcand, Rcand, xa_sb_put(Fn, true, Acc));
                false -> xa_o2_fbip_union_cands(al_cdr(Names), Ccand, Vcand, Mcand, Rcand, Acc)
            end
    end.

%% Pre-filter module functions once to those whose body mentions any FBIP candidate, avoiding up to 4 full-module AST scans.
xa_o2_fbip_filter_callers(Names, Funs, UnionTbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            Body = case (Frec =:= nil orelse Frec =:= []) of
                true -> nil;
                false -> al_nth(3, Frec)
            end,
            case ((not (Body =:= nil orelse Body =:= [])) andalso
                al_truthy(xa_o2_body_mentions_tbl_loop(Body, UnionTbl))) of
                true -> xa_o2_fbip_filter_callers(al_cdr(Names), Funs, UnionTbl, al_cons(Fn, Acc));
                false -> xa_o2_fbip_filter_callers(al_cdr(Names), Funs, UnionTbl, Acc)
            end
    end.

%% FBIP linearity tables `(ctbl vtbl mtbl rtbl)` from unified single-pass seeding and caller pre-filtering, reusing the
%% precomputed `fseed`/`mres-tbl`.
xa_o2_lintbl_fbip(Mod, Names, Funs, Tops, Hasexps, Expset, Fseed, MresTbl) ->
    DoC = al_null(xa_o2_lin_ops_shadowed_p(Funs)),
    DoR = al_null(xa_o2_rlin_ops_shadowed_p(Funs)),
    Seeds = xa_o2_fbip_seed_all(Names, Mod, Funs, Hasexps, Expset, Fseed, DoC, DoR, MresTbl, nil, nil, nil, nil),
    Ccand = al_nth(0, Seeds),
    Vcand = al_nth(1, Seeds),
    Mcand = al_nth(2, Seeds),
    Rcand = al_nth(3, Seeds),
    NActive = al_wrap((case (Ccand =:= nil orelse Ccand =:= []) of
    true -> 0;
    false -> 1
end + al_wrap((case (Vcand =:= nil orelse Vcand =:= []) of
    true -> 0;
    false -> 1
end + al_wrap((case (Mcand =:= nil orelse Mcand =:= []) of
    true -> 0;
    false -> 1
end + case (Rcand =:= nil orelse Rcand =:= []) of
    true -> 0;
    false -> 1
end)))))),
    ScanNames = case (NActive >= 2) of
        true ->
            xa_o2_fbip_filter_callers(
                Names,
                Funs,
                xa_o2_fbip_union_cands(Names, Ccand, Vcand, Mcand, Rcand, nil),
                nil
            );
        false -> Names
    end,
    Ctbl = case (Ccand =:= nil orelse Ccand =:= []) of
        true -> nil;
        false ->
            T1 = xa_o2_lin_scan_defuns(ScanNames, Mod, Ccand),
            T2 = case ((Tops =:= nil orelse Tops =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Tops, T1))) of
                true -> T1;
                false -> xa_o2_lin_scan_loop(xa_push_exprs_with(nil, nil, Tops), "", Mod, T1)
            end,
            xa_o2_lin_finalize(Names, Funs, T2, nil)
    end,
    Vtbl = case (Vcand =:= nil orelse Vcand =:= []) of
        true -> nil;
        false ->
            T1_1 = xa_o2_vlin_scan_defuns(ScanNames, Mod, Vcand),
            T2_1 = case ((Tops =:= nil orelse Tops =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Tops, T1_1))) of
                true -> T1_1;
                false -> xa_o2_vlin_scan_loop(xa_o2_rlin_push3(Tops, nil, nil, nil), "", Mod, T1_1)
            end,
            xa_o2_vlin_finalize(Names, Funs, T2_1, nil)
    end,
    Mtbl = case (Mcand =:= nil orelse Mcand =:= []) of
        true -> nil;
        false ->
            T1_2 = xa_o2_mlin_scan_defuns(ScanNames, Mod, Mcand),
            T2_2 = case ((Tops =:= nil orelse Tops =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Tops, T1_2))) of
                true -> T1_2;
                false -> xa_o2_mlin_scan_loop(xa_o2_rlin_push3(Tops, nil, nil, nil), "", Mod, T1_2)
            end,
            xa_o2_mlin_finalize(Names, Funs, T2_2, nil)
    end,
    Rtbl = case (Rcand =:= nil orelse Rcand =:= []) of
        true -> nil;
        false ->
            T1_3 = xa_o2_rlin_scan_defuns(ScanNames, Mod, Rcand),
            T2_3 = case ((Tops =:= nil orelse Tops =:= []) orelse al_null(xa_o2_body_mentions_tbl_loop(Tops, T1_3))) of
                true -> T1_3;
                false -> xa_o2_rlin_scan_loop(xa_o2_rlin_push3(Tops, nil, nil, nil), "", Mod, T1_3)
            end,
            xa_o2_vlin_finalize(Names, Funs, T2_3, nil)
    end,
    [Ctbl, Vtbl, Mtbl, Rtbl].

%% `pmap-vec` worker running one independent `-O2` lintbl analysis: the FBIP tables, `noalloc`, `totaltbl`, the
%% bounds-check table, or a no-op filler (`nil`) that keeps the wave at the pool's 4-task minimum.
xa_o2_lintbl_task(Task) ->
    Tag = al_car(Task),
    A = al_cdr(Task),
    case (Tag =:= fbip) of
        true -> xa_o2_lintbl_fbip(
            al_nth(0, A),
            al_nth(1, A),
            al_nth(2, A),
            al_nth(3, A),
            al_nth(4, A),
            al_nth(5, A),
            al_nth(6, A),
            al_nth(7, A)
        );
        false -> case (Tag =:= na) of
            true -> xa_o2_compute_noalloc_with(al_nth(0, A), al_nth(1, A), al_nth(2, A));
            false -> case (Tag =:= tt) of
                true -> xa_o2_compute_totaltbl_with(al_nth(0, A), al_nth(1, A));
                false -> case (Tag =:= bce) of
                    true -> xa_o2_compute_bcetbl_with(al_nth(0, A), al_nth(1, A), al_nth(2, A), al_nth(3, A));
                    false -> nil
                end
            end
        end
    end.

%% Builds the 7-table `-O2` inter-procedural analysis bundle (FBIP linearity, `noalloc`, `totaltbl`, `bcetbl`),
%% using unified single-pass FBIP seeding and caller pre-filtering, precomputed `fseed`/`hasraw`/`mres-tbl`, and reusing
%% `noalloc`/`totaltbl` when AST rewriting made no changes. The analyses are mutually independent, so non-sandbox
%% modules with >=32 defs run them as one 4-task `pmap-vec` wave (in sequential order, so traps keep their precedence).
xa_o2_compute_lintbl_mres(Mod, Reuse, Noalloc0, Totaltbl0, Fseed, Hasraw, MresTbl) ->
    Names = xa_cmod_xcmfunord(Mod),
    Funs = xa_cmod_xcmfuns(Mod),
    Tops = xa_cmod_xcmtops(Mod),
    Exps = xa_cmod_xcmexports(Mod),
    Hasexps = al_null((Exps =:= nil orelse Exps =:= [])),
    Expset = xa_fp_build_exp_set(Exps, nil),
    ParP = (al_null(xa_cmod_sandbox_p(Mod)) andalso (xa_list_len(Names) >= 32)),
    Rv = case al_truthy(ParP) of
        true ->
            pmap_vec(
                fun xa_o2_lintbl_task/1,
                al_vec([
                    [fbip, Mod, Names, Funs, Tops, Hasexps, Expset, Fseed, MresTbl],
                    case al_truthy(Reuse) of
                        true -> [nop];
                        false -> [na, Mod, Hasraw, MresTbl]
                    end,
                    case al_truthy(Reuse) of
                        true -> [nop];
                        false -> [tt, Mod, MresTbl]
                    end,
                    [bce, Mod, Hasexps, Expset, MresTbl]
                ])
            );
        false -> nil
    end,
    Fb = case al_truthy(ParP) of
        true -> al_at(Rv, 0);
        false -> xa_o2_lintbl_fbip(Mod, Names, Funs, Tops, Hasexps, Expset, Fseed, MresTbl)
    end,
    Ctbl = al_nth(0, Fb),
    Vtbl = al_nth(1, Fb),
    Mtbl = al_nth(2, Fb),
    Rtbl = al_nth(3, Fb),
    Noalloc = case al_truthy(Reuse) of
        true -> Noalloc0;
        false -> case al_truthy(ParP) of
            true -> al_at(Rv, 1);
            false -> xa_o2_compute_noalloc_with(Mod, Hasraw, MresTbl)
        end
    end,
    Totaltbl = case al_truthy(Reuse) of
        true -> Totaltbl0;
        false -> case al_truthy(ParP) of
            true -> al_at(Rv, 2);
            false -> xa_o2_compute_totaltbl_with(Mod, MresTbl)
        end
    end,
    Bcetbl = case al_truthy(ParP) of
        true -> al_at(Rv, 3);
        false -> xa_o2_compute_bcetbl_with(Mod, Hasexps, Expset, MresTbl)
    end,
    case ((Ctbl =:= nil orelse Ctbl =:= []) andalso
        (Vtbl =:= nil orelse Vtbl =:= []) andalso
        (Mtbl =:= nil orelse Mtbl =:= []) andalso
        (Rtbl =:= nil orelse Rtbl =:= []) andalso
        (Noalloc =:= nil orelse Noalloc =:= []) andalso
        (Totaltbl =:= nil orelse Totaltbl =:= []) andalso
        (Bcetbl =:= nil orelse Bcetbl =:= [])) of
        true -> nil;
        false -> [Ctbl, Vtbl, Mtbl, Rtbl, Noalloc, Totaltbl, Bcetbl]
    end.

%% Push all elements of a vector onto the depth-check worklist at depth `d`.
xa_ast_depth_push_vec(V, I, D, Stk) ->
    case (I < 0) of
        true -> Stk;
        false -> xa_ast_depth_push_vec(V, al_wrap((I - 1)), D, al_cons(al_cons(al_at(V, I), D), Stk))
    end.

%% Walk a list spine iteratively at depth `d` (matching `rt_msg_encode`/`rt_w2p_enc_val` spine encoding),
%% pushing nested pair/vector elements at depth `d + 1` onto `stk`.
xa_ast_depth_scan_list(Xs, D, Lim, Stk) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> Hd = al_car(Xs),
        case ((is_list(Hd) andalso Hd =/= []) orelse (is_tuple(Hd) andalso element(1, Hd) =:= al_vec)) of
            true ->
                case (D >= Lim) of
                    true -> true;
                    false -> xa_ast_depth_scan_list(al_cdr(Xs), D, Lim, al_cons(al_cons(Hd, al_wrap((D + 1))), Stk))
                end;
            false -> xa_ast_depth_scan_list(al_cdr(Xs), D, Lim, Stk)
        end;
        false -> case (is_tuple(Xs) andalso element(1, Xs) =:= al_vec) of
            true -> case (D >= Lim) of
                true -> true;
                false -> xa_ast_depth_loop(al_cons(al_cons(Xs, al_wrap((D + 1))), Stk), Lim)
            end;
            false -> xa_ast_depth_loop(Stk, Lim)
        end
    end.

%% Explicit-stack traversal checking whether an S-expression / vector tree exceeds `lim` IPC nesting depth.
xa_ast_depth_loop(Stk, Lim) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            X = al_car(It),
            D = al_cdr(It),
            case (D > Lim) of
                true -> true;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_ast_depth_scan_list(X, D, Lim, Rem);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> case (D >= Lim) of
                            true -> true;
                            false -> xa_ast_depth_loop(xa_ast_depth_push_vec(X, al_wrap((al_len(X) - 1)), al_wrap((D + 1)), Rem), Lim)
                        end;
                        false -> xa_ast_depth_loop(Rem, Lim)
                    end
                end
            end
    end.

%% Return true if `x` exceeds `lim` nesting depth (matching `pmap-vec` IPC's spine-iterative encoding).
xa_ast_exceeds_depth_p(X, Lim) ->
    case ((is_list(X) andalso X =/= []) orelse (is_tuple(X) andalso element(1, X) =:= al_vec)) of
        true -> xa_ast_depth_loop([al_cons(X, 0)], Lim);
        false -> nil
    end.

%% Pushes element pairs of two equal-length vectors onto the AST equality worklist.
xa_ast_equal_push_vec(A, B, I, Stk) ->
    case (I < 0) of
        true -> Stk;
        false -> xa_ast_equal_push_vec(A, B, al_wrap((I - 1)), al_cons(al_cons(al_at(A, I), al_at(B, I)), Stk))
    end.

%% Explicit-stack structural equality step for arbitrarily deep ASTs, avoiding runtime `equal`'s 512-level cap.
xa_ast_equal_step(A, B, Stk) ->
    case (A =:= B) of
        true -> case is_float(A) of
            true -> case (A =:= B) of
                true ->
                    case (Stk =:= nil orelse Stk =:= []) of
                        true -> true;
                        false -> xa_ast_equal_step(al_car(al_car(Stk)), al_cdr(al_car(Stk)), al_cdr(Stk))
                    end;
                false -> nil
            end;
            false -> case (Stk =:= nil orelse Stk =:= []) of
                true -> true;
                false -> xa_ast_equal_step(al_car(al_car(Stk)), al_cdr(al_car(Stk)), al_cdr(Stk))
            end
        end;
        false -> case ((is_list(A) andalso A =/= []) andalso (is_list(B) andalso B =/= [])) of
            true -> Ha = al_car(A),
            Hb = al_car(B),
            Ta = al_cdr(A),
            Tb = al_cdr(B),
            case (Ha =:= Hb) of
                true -> case is_float(Ha) of
                    true ->
                        case (Ha =:= Hb) of
                            true -> xa_ast_equal_step(Ta, Tb, Stk);
                            false -> nil
                        end;
                    false -> xa_ast_equal_step(Ta, Tb, Stk)
                end;
                false -> case (((is_list(Ha) andalso Ha =/= []) andalso (is_list(Hb) andalso Hb =/= [])) orelse
                    ((is_tuple(Ha) andalso element(1, Ha) =:= al_vec) andalso
                        (is_tuple(Hb) andalso element(1, Hb) =:= al_vec))) of
                    true -> case ((Ta =:= nil orelse Ta =:= []) andalso (Tb =:= nil orelse Tb =:= [])) of
                        true -> xa_ast_equal_step(Ha, Hb, Stk);
                        false -> xa_ast_equal_step(Ha, Hb, al_cons(al_cons(Ta, Tb), Stk))
                    end;
                    false -> case ((is_list(Ha) andalso Ha =/= []) orelse
                        (is_list(Hb) andalso Hb =/= []) orelse
                        (is_tuple(Ha) andalso element(1, Ha) =:= al_vec) orelse
                        (is_tuple(Hb) andalso element(1, Hb) =:= al_vec)) of
                        true -> nil;
                        false -> case (Ha =:= Hb) of
                            true -> xa_ast_equal_step(Ta, Tb, Stk);
                            false -> nil
                        end
                    end
                end
            end;
            false -> case ((is_tuple(A) andalso element(1, A) =:= al_vec) andalso
                (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                true -> Na = al_len(A),
                case (not (Na =:= al_len(B))) of
                    true -> nil;
                    false ->
                        Nstk = xa_ast_equal_push_vec(A, B, al_wrap((Na - 1)), Stk),
                        case (Nstk =:= nil orelse Nstk =:= []) of
                            true -> true;
                            false -> xa_ast_equal_step(al_car(al_car(Nstk)), al_cdr(al_car(Nstk)), al_cdr(Nstk))
                        end
                end;
                false -> case ((is_list(A) andalso A =/= []) orelse
                    (is_list(B) andalso B =/= []) orelse
                    (is_tuple(A) andalso element(1, A) =:= al_vec) orelse
                    (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                    true -> nil;
                    false -> case (A =:= B) of
                        true -> case (Stk =:= nil orelse Stk =:= []) of
                            true -> true;
                            false -> xa_ast_equal_step(al_car(al_car(Stk)), al_cdr(al_car(Stk)), al_cdr(Stk))
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Structural equality for AST expressions and bodies of arbitrary depth without hitting `equal`'s 512-level cap.
xa_ast_equal_p(A, B) ->
    xa_ast_equal_step(A, B, nil).

%% Decide whether a function's 1-expression body may be inlined by `xa-o2-try-inline-ctor-acc` or `xa-typ-fn-returns-raw-i64-p`
%% so `stub-funs` retains it verbatim for parallel `-O2` workers while stripping all other function bodies.
xa_o2_rw_keep_frec_p(Frec) ->
    Body = al_nth(3, Frec),
    case ((Body =:= nil orelse Body =:= []) orelse (not al_null(al_cdr(Body)))) of
        true -> nil;
        false ->
            B0 = al_car(Body),
            case (al_null((is_list(B0) andalso B0 =/= [])) orelse al_null(is_atom(al_car(B0)))) of
                true -> nil;
                false ->
                    Bh = al_str(al_car(B0)),
                    Arity = al_nth(1, Frec),
                    Params = al_nth(2, Frec),
                    case ((Bh =:= "vec") orelse
                        (Bh =:= "__xa_raw_f64_struct") orelse
                        (Bh =:= "__xa_raw_i64_struct") orelse
                        (Bh =:= "vec-ref") orelse
                        (Bh =:= "__xa_raw_f64_ref") orelse
                        (Bh =:= "__xa_raw_i64_ref")) of
                        true -> al_null(xa_ast_exceeds_depth_p(Body, 200));
                        false -> case ((Arity =:= 1) andalso
                            (is_list(Params) andalso Params =/= []) andalso
                            is_atom(al_car(Params)) andalso
                            (al_truthy(xa_o2_adt_acc_body_p(B0, al_str(al_car(Params)), nil)) orelse
                                al_truthy(xa_o2_pred_body_p(B0, al_str(al_car(Params)), nil)))) of
                            true -> al_null(xa_ast_exceeds_depth_p(Body, 200));
                            false -> nil
                        end
                    end
            end
    end.

%% Build a compact stub function table for parallel `-O2` rewrite workers (keeping inlineable ctor/acc/pred bodies,
%% stripping all other AST bodies to `(list 0)` so IPC never ships the full module AST to every worker).
xa_o2_rw_build_stubs(Names, Funs, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> xa_o2_rw_build_stubs(al_cdr(Names), Funs, Acc);
                false ->
                    Stub = case al_truthy(xa_o2_rw_keep_frec_p(Frec)) of
                        true -> Frec;
                        false ->
                            [
                                al_car(Frec),
                                al_nth(1, Frec),
                                nil,
                                case al_null(al_nth(3, Frec)) of
                                    true -> nil;
                                    false -> [0]
                                end
                            ]
                    end,
                    xa_o2_rw_build_stubs(al_cdr(Names), Funs, xa_sb_put(Fn, Stub, Acc))
            end
    end.

%% Precompute single-return status (`1` vs `2`) for every `noalloc0` function so parallel CSE never needs callee AST bodies.
xa_o2_precompute_noalloc_retcnts(Names, Noalloc0, Funs, Globs, Retcnts) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Retcnts;
        false ->
            Fn = al_car(Names),
            case (al_truthy(xa_sb_has_p(Fn, Noalloc0)) andalso al_null(xa_sb_get_val(Fn, Retcnts))) of
                true ->
                    V = case al_truthy(xa_o2_function_single_ret_p(Fn, Funs, Globs, Retcnts)) of
                        true -> 1;
                        false -> 2
                    end,
                    xa_o2_precompute_noalloc_retcnts(al_cdr(Names), Noalloc0, Funs, Globs, xa_sb_put(Fn, V, Retcnts));
                false -> xa_o2_precompute_noalloc_retcnts(al_cdr(Names), Noalloc0, Funs, Globs, Retcnts)
            end
    end.

%% Partition functions into depth-safe `(fn frec mres)` items (<=200) for parallel `-O2` rewriting and `deep` names for sequential fallback.
xa_o2_rw_collect_items(Names, Funs, MresTbl, Safe, Deep) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(lists:reverse(Safe), lists:reverse(Deep));
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            Body = case (Frec =:= nil orelse Frec =:= []) of
                true -> nil;
                false -> al_nth(3, Frec)
            end,
            case ((Frec =:= nil orelse Frec =:= []) orelse (Body =:= nil orelse Body =:= [])) of
                true -> xa_o2_rw_collect_items(al_cdr(Names), Funs, MresTbl, Safe, Deep);
                false -> case al_truthy(xa_ast_exceeds_depth_p(Body, 200)) of
                    true -> xa_o2_rw_collect_items(al_cdr(Names), Funs, MresTbl, Safe, al_cons(Fn, Deep));
                    false -> xa_o2_rw_collect_items(
                        al_cdr(Names),
                        Funs,
                        MresTbl,
                        al_cons([Fn, Frec, xa_sb_get_val(Fn, MresTbl)], Safe),
                        Deep
                    )
                end
            end
    end.

%% Worker running `-O2` AST rewrites over one chunk of `(fn frec mres)` items using compact `stub-funs` and computing
%% updated `mres` in parallel; returns `(fn nfrec nmres)` or `(deep . fn)` for >200-deep rewritten bodies.
xa_o2_rw_chunk_loop(Items, Stubs, Globs, Fseed, Tfn, Typtbl, Totaltbl0, Noalloc0, Fncaps, Hasraw, Retcnts, Utbl, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Items),
            Fn = al_nth(0, It),
            Frec = al_nth(1, It),
            Mhit = al_nth(2, It),
            Params = al_nth(2, Frec),
            Body = al_nth(3, Frec),
            Ft0 = case (Typtbl =:= nil orelse Typtbl =:= []) of
                true -> nil;
                false -> al_car(Typtbl)
            end,
            Fhit = xa_sb_get_val(Fn, Ft0),
            Ptypes = case (Fhit =:= nil orelse Fhit =:= []) of
                true -> nil;
                false -> al_car(Fhit)
            end,
            Mset = al_nth(2, case (not (Mhit =:= nil orelse Mhit =:= [])) of
    true -> Mhit;
    false -> xa_analyze_fn_body_with(Params, Body)
end),
            Allowbig = xa_o2_raw_i64_ctor_body_p(Fn, Body, Typtbl),
            Tenv0 = xa_typ_env_bind_params(Params, Ptypes, nil),
            Sfenv0 = xa_o2_sfenv_init_params(Params, Ptypes, Allowbig, Mset, nil),
            Ctxinfo = [
                Fn,
                Stubs,
                Tfn,
                Typtbl,
                Totaltbl0,
                Noalloc0,
                Fncaps,
                Globs,
                Hasraw,
                Retcnts,
                xa_o2_fn_uniq_names(Fn, Params, Body, Utbl)
            ],
            Pseed = xa_o2_bshad_names(Params, xa_sym_set_add_list(Params, Fseed)),
            Rw = xa_o2_rw_fixpt_pseed(Body, Pseed, Stubs, Mset, Globs, Ctxinfo, Tenv0, Sfenv0, 0, nil),
            Nbody = al_car(Rw),
            Fchg = al_cdr(Rw),
            Nacc = case al_truthy(Fchg) of
                true ->
                    case al_truthy(xa_ast_exceeds_depth_p(Nbody, 200)) of
                        true -> al_cons(al_cons(deep, Fn), Acc);
                        false ->
                            Nfrec = [al_nth(0, Frec), al_nth(1, Frec), Params, Nbody],
                            Nmres = xa_analyze_fn_body_with(Params, Nbody),
                            al_cons([Fn, Nfrec, Nmres], Acc)
                    end;
                false -> Acc
            end,
            xa_o2_rw_chunk_loop(
                al_cdr(Items),
                Stubs,
                Globs,
                Fseed,
                Tfn,
                Typtbl,
                Totaltbl0,
                Noalloc0,
                Fncaps,
                Hasraw,
                Retcnts,
                Utbl,
                Nacc
            )
    end.

%% `pmap-vec` worker entry rewriting one slice of functions under `-O2`.
xa_o2_rw_chunk_worker(Task) ->
    xa_o2_rw_chunk_loop(
        al_nth(0, Task),
        al_nth(1, Task),
        al_nth(2, Task),
        al_nth(3, Task),
        al_nth(4, Task),
        al_nth(5, Task),
        al_nth(6, Task),
        al_nth(7, Task),
        al_nth(8, Task),
        al_nth(9, Task),
        al_nth(10, Task),
        al_nth(11, Task),
        nil
    ).

%% Split a name list into `k` contiguous slices for parallel `-O2` AST rewriting.
xa_o2_split_names_loop(Names, Remk, Q, R, Acc) ->
    case (Remk =< 0) of
        true -> lists:reverse(Acc);
        false ->
            Sz = al_wrap((Q + case (R > 0) of
    true -> 1;
    false -> 0
end)),
            Sp = xa_take_drop(Names, Sz, nil),
            xa_o2_split_names_loop(
                al_cdr(Sp),
                al_wrap((Remk - 1)),
                Q,
                case (R > 0) of
                    true -> al_wrap((R - 1));
                    false -> 0
                end,
                al_cons(al_car(Sp), Acc)
            )
    end.

%% Build a vector of parallel worker tasks from split `(fn frec mres)` chunks and compact `stub-funs`.
xa_o2_mk_rw_tasks_loop(Chunks, Stubs, Globs, Fseed, Tfn, Typtbl, Totaltbl0, Noalloc0, Fncaps, Hasraw, Retcnts, Utbl, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_o2_mk_rw_tasks_loop(
                al_cdr(Chunks),
                Stubs,
                Globs,
                Fseed,
                Tfn,
                Typtbl,
                Totaltbl0,
                Noalloc0,
                Fncaps,
                Hasraw,
                Retcnts,
                Utbl,
                al_cons([
                    al_car(Chunks),
                    Stubs,
                    Globs,
                    Fseed,
                    Tfn,
                    Typtbl,
                    Totaltbl0,
                    Noalloc0,
                    Fncaps,
                    Hasraw,
                    Retcnts,
                    Utbl
                ], Acc)
            )
    end.

%% Apply one worker's `(fn nfrec nmres)` updates onto `funs` and `mres`, collecting `(deep . fn)` names for sequential fallback.
xa_o2_apply_rw_updates_mres(Upds, Funs, Mres, Chg, Deep) ->
    case (Upds =:= nil orelse Upds =:= []) of
        true -> [Funs, Chg, Deep, Mres];
        false ->
            U = al_car(Upds),
            case (al_car(U) =:= deep) of
                true -> xa_o2_apply_rw_updates_mres(al_cdr(Upds), Funs, Mres, true, al_cons(al_cdr(U), Deep));
                false ->
                    Fn = al_nth(0, U),
                    Nfrec = al_nth(1, U),
                    Wmr = al_nth(2, U),
                    Nmres = case (Mres =:= nil orelse Mres =:= []) of
                        true -> nil;
                        false -> xa_sb_put(Fn, Wmr, Mres)
                    end,
                    xa_o2_apply_rw_updates_mres(al_cdr(Upds), xa_sb_put(Fn, Nfrec, Funs), Nmres, true, Deep)
            end
    end.

%% Merge all parallel `-O2` worker update lists into `funs` and `mres` in deterministic chunk order.
xa_o2_merge_rw_vec_mres(ResVec, Idx, N, Funs, Mres, Chg, Deep) ->
    case (Idx >= N) of
        true -> [Funs, Chg, lists:reverse(Deep), Mres];
        false ->
            Pr = xa_o2_apply_rw_updates_mres(al_at(ResVec, Idx), Funs, Mres, Chg, Deep),
            xa_o2_merge_rw_vec_mres(
                ResVec,
                al_wrap((Idx + 1)),
                N,
                al_nth(0, Pr),
                al_nth(3, Pr),
                al_nth(1, Pr),
                al_nth(2, Pr)
            )
    end.

%% Run `-O2` AST rewrites across all functions (parallelizing via `pmap-vec` with compact `stub-funs` and 4/8/16 workers
%% for non-sandbox modules with >=160 defs), reusing and updating `mres-tbl` and returning `(list funs chg mres1)`.
%% The two paths are not interchangeable: the sequential loop lets later functions see earlier rewritten bodies (e.g.
%% generated constructors/accessors), while workers see the original stubs, so moving this threshold changes `-O2` code.
xa_o2_rw_defuns_par_mres(Names, Funs, Globs, Fseed, Tfn, Typtbl, Totaltbl0, Noalloc0, Fncaps, Hasraw, Retcnts, MresTbl, Sb, Utbl) ->
    N = xa_list_len(Names),
    case ((Sb =:= nil orelse Sb =:= []) andalso (N >= 160)) of
        true ->
            Pr = xa_o2_rw_collect_items(Names, Funs, MresTbl, nil, nil),
            Safe = al_car(Pr),
            Deep0 = al_cdr(Pr),
            Ns = xa_list_len(Safe),
            case (Ns < 80) of
                true ->
                    xa_o2_rw_defuns_loop_mres(
                        Names,
                        Funs,
                        Globs,
                        Fseed,
                        Tfn,
                        Typtbl,
                        Totaltbl0,
                        Noalloc0,
                        Fncaps,
                        Hasraw,
                        Retcnts,
                        MresTbl,
                        nil,
                        Utbl
                    );
                false ->
                    Stubs = xa_o2_rw_build_stubs(Names, Funs, nil),
                    Retcnts1 = case (Noalloc0 =:= nil orelse Noalloc0 =:= []) of
                        true -> Retcnts;
                        false -> xa_o2_precompute_noalloc_retcnts(Names, Noalloc0, Funs, Globs, Retcnts)
                    end,
                    Nw = case (Ns >= 640) of
                        true -> 16;
                        false -> case (Ns >= 320) of
                            true -> 8;
                            false -> 4
                        end
                    end,
                    Chunks = xa_o2_split_names_loop(Safe, Nw, al_wrap(al_div(Ns, Nw)), al_mod(Ns, Nw), nil),
                    Tasks = xa_o2_mk_rw_tasks_loop(
                        Chunks,
                        Stubs,
                        Globs,
                        Fseed,
                        Tfn,
                        Typtbl,
                        Totaltbl0,
                        Noalloc0,
                        Fncaps,
                        Hasraw,
                        Retcnts1,
                        Utbl,
                        nil
                    ),
                    ResVec = pmap_vec(fun xa_o2_rw_chunk_worker/1, Tasks),
                    Mr = xa_o2_merge_rw_vec_mres(ResVec, 0, al_len(ResVec), Funs, MresTbl, nil, nil),
                    Funs1 = al_nth(0, Mr),
                    Chg1 = al_nth(1, Mr),
                    Deep = xa_append_fast(Deep0, al_nth(2, Mr)),
                    Mres1 = al_nth(3, Mr),
                    case (Deep =:= nil orelse Deep =:= []) of
                        true -> [Funs1, Chg1, Mres1];
                        false ->
                            xa_o2_rw_defuns_loop_mres(
                                Deep,
                                Funs1,
                                Globs,
                                Fseed,
                                Tfn,
                                Typtbl,
                                Totaltbl0,
                                Noalloc0,
                                Fncaps,
                                Hasraw,
                                Retcnts1,
                                Mres1,
                                Chg1,
                                Utbl
                            )
                    end
            end;
        false ->
            xa_o2_rw_defuns_loop_mres(
                Names,
                Funs,
                Globs,
                Fseed,
                Tfn,
                Typtbl,
                Totaltbl0,
                Noalloc0,
                Fncaps,
                Hasraw,
                Retcnts,
                MresTbl,
                nil,
                Utbl
            )
    end.

%% Top-level `-O2` AST optimization driver reusing precomputed `mres0` (also after a stripping pass that left the function
%% table and order untouched), optionally skipping redundant generic pre-check when callers already ran
%% `xa-o2-precheck-types-with`, and returning `(list mod2 rwchg mres1)`.
xa_o2_transform_mod_mres_opts(Mod0, Mres0, SkipGchk) ->
    Tt0 = xa_cmod_typtbl(Mod0),
    St0 = case (Tt0 =:= nil orelse Tt0 =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt0))
    end,
    Notc = (not al_null(xa_nth_safe(6, xa_cmod_cflags(Mod0)))),
    Hasgen0 = case xa_cmod_strict_types_p(Mod0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (St0 =:= nil orelse St0 =:= [])) of
                true ->
                    case xa_sb_has_p(" ?has_gen", St0) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case case al_truthy(xa_sb_has_p(" ?has_ho_strong", St0)) of
                                true ->
                                    ((not al_truthy(xa_typ_table_empty_p(Tt0))) orelse al_null(xa_cmod_sandbox_p(Mod0)));
                                false -> nil
                            end of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case al_truthy(xa_sb_has_p(" ?has_ho", St0)) of
                                        true ->
                                            (not al_truthy(xa_typ_table_empty_p(Tt0)));
                                        false -> nil
                                    end
                            end
                    end;
                false -> nil
            end
    end,
    _Gchk = case ((SkipGchk =:= nil orelse SkipGchk =:= []) andalso
        (Notc =:= nil orelse Notc =:= []) andalso
        al_truthy(Hasgen0) andalso
        al_null(xa_sb_has_p(" ?o2_transformed", St0))) of
        true -> xa_infer_types_mod_opts(xa_infer_fixparams_with(Mod0, Mres0), true, nil);
        false -> nil
    end,
    Mod = xa_strip_let_ann_mod(Mod0),
    Names = xa_cmod_xcmfunord(Mod),
    Funs0 = xa_cmod_xcmfuns(Mod),
    Sb = xa_cmod_sandbox_p(Mod),
    Mr0 = case ((not (Mres0 =:= nil orelse Mres0 =:= [])) andalso
        ((Mod =:= Mod0) orelse
            ((Funs0 =:= xa_cmod_xcmfuns(Mod0)) andalso (Names =:= xa_cmod_xcmfunord(Mod0))))) of
        true -> Mres0;
        false -> xa_o2_mres_build(Names, Funs0, nil)
    end,
    Fseed = xa_o2_bshad_fns(Names, nil),
    Totaltbl0 = xa_o2_compute_totaltbl_with(Mod, Mr0),
    RwTotal = case al_truthy(Notc) of
        true ->
            Tt = xa_cmod_typtbl(Mod),
            xa_o2_total_guard_free(
                Names,
                Totaltbl0,
                case (Tt =:= nil orelse Tt =:= []) of
                    true -> nil;
                    false -> al_car(Tt)
                end,
                nil
            );
        false -> Totaltbl0
    end,
    Hasraw = xa_o2_mod_has_raw_struct_p(Mod),
    Sr0 = xa_o2_noalloc_seed_with(Names, Funs0, Hasraw, Mr0, nil, nil),
    Noalloc0 = xa_o2_noalloc_fixpt(al_cdr(Sr0), Funs0, al_car(Sr0), Hasraw),
    Rwr = xa_o2_rw_defuns_par_mres(
        Names,
        Funs0,
        xa_cmod_xcmglobs(Mod),
        Fseed,
        xa_cmod_trace_fn(Mod),
        case al_truthy(Notc) of
            true -> nil;
            false -> xa_cmod_typtbl(Mod)
        end,
        RwTotal,
        Noalloc0,
        xa_cmod_fncaps(Mod),
        Hasraw,
        xa_nth_safe(5, xa_cmod_cflags(Mod)),
        Mr0,
        Sb,
        xa_cmod_utbl(Mod)
    ),
    Nfuns = al_nth(0, Rwr),
    Rwchg = al_nth(1, Rwr),
    Mres1 = al_nth(2, Rwr),
    V = al_cdr(al_cdr(al_cdr(Mod))),
    Mod1a = case al_truthy(Rwchg) of
        true -> xa_cmod_with_v(Mod, al_put(V, 0, Nfuns));
        false -> Mod
    end,
    Tt1 = xa_cmod_typtbl(Mod1a),
    St1 = case (Tt1 =:= nil orelse Tt1 =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt1))
    end,
    Mod1 = case ((not (St1 =:= nil orelse St1 =:= [])) andalso al_truthy(Hasgen0)) of
        true -> xa_cmod_set_typtbl(Mod1a, [al_car(Tt1), xa_sb_put(" ?o2_transformed", true, St1)]);
        false -> Mod1a
    end,
    Lintbl = xa_o2_compute_lintbl_mres(
        Mod1,
        (Rwchg =:= nil orelse Rwchg =:= []),
        Noalloc0,
        Totaltbl0,
        Fseed,
        Hasraw,
        Mres1
    ),
    Mod2 = xa_cmod_set_lintbl(
        xa_cmod_set_o2(
            Mod1,
            [true, nil, xa_cmod_typtbl(Mod1), xa_cmod_cflags(Mod1), xa_cmod_retguard(Mod1), xa_cmod_extra(Mod1)]
        ),
        Lintbl
    ),
    [Mod2, Rwchg, Mres1].

%% Linear string membership test used when querying FBIP linear-ownership parameter lists.
% -spec xa_o2_str_in_list_p(string(), xa_comp_ana_str_list()) -> boolean().
xa_o2_str_in_list_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Xs)) of
            true -> true;
            false -> xa_o2_str_in_list_p(S, al_cdr(Xs))
        end
    end.

%% Queries whether a function parameter is certified for FBIP in-place HAMT map updates in `lintbl`.
xa_o2_param_mlin_p(Fname, Pname, Mod) ->
    Mtbl = xa_lintbl_map(xa_cmod_lintbl(Mod)),
    case (Mtbl =:= nil orelse Mtbl =:= []) of
        true -> nil;
        false ->
            Hit = xa_sb_get_val(Fname, Mtbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> xa_o2_str_in_list_p(Pname, Hit)
            end
    end.

%% Queries whether a function parameter is certified for FBIP in-place destructive `reverse` in `lintbl`.
xa_o2_param_rlin_p(Fname, Pname, Mod) ->
    Rtbl = xa_lintbl_rev(xa_cmod_lintbl(Mod)),
    case (Rtbl =:= nil orelse Rtbl =:= []) of
        true -> nil;
        false ->
            Hit = xa_sb_get_val(Fname, Rtbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> xa_o2_str_in_list_p(Pname, Hit)
            end
    end.

%% Enforces static `--caps` permission for a builtin during `-O2` precheck to match `-O1` codegen rejections.
xa_o2_pre_cap_guard(Hname, Cspec) ->
    case (Cspec =:= nil orelse Cspec =:= []) of
        true -> true;
        false ->
            Rc = xa_op_required_cap(Hname),
            case ((not (Rc =:= nil orelse Rc =:= [])) andalso al_null(xa_cap_allowed_p(Rc, al_cdr(Cspec)))) of
                true -> error(("Capability error in codegen: " ++ (Hname ++ (" requires capability " ++ Rc))));
                false -> true
            end
    end.

%% `xa-o2-pre-cap-guard` for a direct builtin call, using its call-site capability (`xa-op-call-required-cap`).
xa_o2_pre_call_cap_guard(Hname, Args, Cspec) ->
    case (Cspec =:= nil orelse Cspec =:= []) of
        true -> true;
        false ->
            Rc = xa_op_call_required_cap(Hname, Args),
            case ((not (Rc =:= nil orelse Rc =:= [])) andalso al_null(xa_cap_allowed_p(Rc, al_cdr(Cspec)))) of
                true -> error(("Capability error in codegen: " ++ (Hname ++ (" requires capability " ++ Rc))));
                false -> true
            end
    end.

%% Validates `let`/`let*` binding lists are proper lists of 2-element `(sym expr)` pairs during `-O2` precheck.
xa_o2_pre_let_bnds_ok_p(Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> nil;
            false -> B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso
                al_truthy(xa_proper_list_p(B)) andalso
                is_atom(al_car(B)) andalso
                al_pairp(al_cdr(B)) andalso
                al_null(al_cdr(al_cdr(B)))) of
                true -> xa_o2_pre_let_bnds_ok_p(al_cdr(Bnds));
                false -> nil
            end
        end
    end.

%% Queues `let*` RHSs and body with sequentially extended lexical scope for `-O2` precheck.
xa_o2_pre_push_letstar(Bnds, Body, Lex, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_push_exprs_with(Lex, Stk, Body);
        false ->
            B = al_car(Bnds),
            S1 = al_cons(al_cons(al_nth(1, B), Lex), Stk),
            xa_o2_pre_push_letstar(al_cdr(Bnds), Body, xa_avl_put(al_str(al_car(B)), true, Lex), S1)
    end.

%% Validates `cond` clauses and queues expressions up to the first unconditional catch-all (`t`/`else`/`otherwise`).
xa_o2_pre_push_cond(Cls, Lex, Funs, Globs, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(xa_proper_list_p(Cl))) of
                true -> error("Malformed cond clause");
                false ->
                    Tst = al_car(Cl),
                    Iscatch = case ((Tst =:= true) andalso al_null(xa_sb_has_p("t", Lex))) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case ((Tst =:= 'else') orelse (Tst =:= otherwise)) of
                                true ->
                                    xa_o2_tf_cond_kw_p(Tst, Lex, Funs, Globs);
                                false -> nil
                            end
                    end,
                    case al_truthy(Iscatch) of
                        true -> xa_push_exprs_with(Lex, Stk, al_cdr(Cl));
                        false -> xa_o2_pre_push_cond(al_cdr(Cls), Lex, Funs, Globs, xa_push_exprs_with(Lex, Stk, Cl))
                    end
            end
    end.

%% Validates `case` clauses and queues bodies up to the first default arm (`else`/`t`) during `-O2` precheck.
xa_o2_pre_push_case(Cls, Lex, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(xa_proper_list_p(Cl))) of
                true -> error("Malformed case clause");
                false ->
                    S1 = xa_push_exprs_with(Lex, Stk, al_cdr(Cl)),
                    case al_truthy(xa_case_is_def_head_p(al_car(Cl))) of
                        true -> S1;
                        false -> xa_o2_pre_push_case(al_cdr(Cls), Lex, S1)
                    end
            end
    end.

%% Whitelist of compiler-synthesized internal range/paren/subtag helpers accepted by `-O2` precheck at fixed arities.
xa_o2_pre_special_call_p(Hn, Argc) ->
    (((Hn =:= "xa-std-lparen") andalso (Argc =:= 0)) orelse
        ((Hn =:= "xa-std-rparen") andalso (Argc =:= 0)) orelse
        ((Hn =:= "__xa_plain_vec_p") andalso (Argc =:= 1)) orelse
        ((Hn =:= "__xa_raw_f64_struct_p") andalso (Argc =:= 3)) orelse
        ((Hn =:= "__xa_raw_i64_struct_p") andalso (Argc =:= 3)) orelse
        ((Hn =:= "__xa_str_range_to_sym") andalso (Argc =:= 3)) orelse
        ((Hn =:= "__xa_str_range_to_str") andalso (Argc =:= 3)) orelse
        ((Hn =:= "__xa_slice_chk") andalso (Argc =:= 3)) orelse
        ((Hn =:= "__xa_map_get_str_range") andalso (Argc =:= 4)) orelse
        ((Hn =:= "__xa_str_range_eq") andalso (Argc =:= 4))).

%% Validates call arity (<=1030 args), capability permission, and binding existence for `-O2` == `-O1` error parity.
xa_o2_pre_check_call(Hn, Args, Argc, Lex, Rem, Funs, Globs, Cspec, Intop) ->
    case ((Hn =:= "__xa_par_vec") orelse
        (Hn =:= "__xa_par_ref") orelse
        (Hn =:= "__xa_par_run") orelse
        (Hn =:= "__xa_future") orelse
        (Hn =:= "__xa_ffi_cb")) of
        true -> _Ac = case (Hn =:= "__xa_par_vec") of
            true -> true;
            false -> case (Hn =:= "__xa_par_ref") of
                true -> xa_arity_check(Hn, al_cons(2, 2), Argc);
                false -> case (Hn =:= "__xa_ffi_cb") of
                    true -> xa_o2_pre_cap_guard(Hn, Cspec),
                    xa_arity_check(Hn, al_cons(3, 3), Argc);
                    false -> xa_arity_check(Hn, al_cons(1, 1), Argc)
                end
            end
        end,
        xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
        false -> case (not al_null(xa_sb_has_p(Hn, Lex))) of
            true -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
            false -> case al_truthy(xa_o2_pre_special_call_p(Hn, Argc)) of
                true -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
                false -> Fhit = xa_sb_get(Hn, Funs),
                case al_null((Fhit =:= nil orelse Fhit =:= [])) of
                    true ->
                        Frec = al_cdr(Fhit),
                        Ar = al_nth(1, Frec),
                        _Ac_1 = case (Ar < 0) of
                            true -> true;
                            false -> xa_arity_check(Hn, al_cons(Ar, Ar), Argc)
                        end,
                        case (Argc > 1030) of
                            true -> error("Too many call arguments (max 1030)");
                            false -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop)
                        end;
                    false ->
                        Bn = xa_bi_name(Hn),
                        Binfo = xa_builtin_info(Bn),
                        case al_null((Binfo =:= nil orelse Binfo =:= [])) of
                            true -> _Cg = xa_o2_pre_call_cap_guard(Bn, Args, Cspec),
                            _Ac_2 = xa_arity_check(Bn, xa_builtin_arity_range(Bn, al_car(Binfo)), Argc),
                            xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
                            false -> case ((Hn =:= "t") orelse (Hn =:= "nil")) of
                                true -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
                                false -> error(("Unbound variable: " ++ Hn))
                            end
                        end
                end
            end
        end
    end.

%% Single-pass explicit-stack validator matching every `-O1` compile-time rejection before `-O2` DCE/folding
%% can erase dead errors.
xa_o2_pre_loop(Stk, Funs, Globs, Cspec, Intop) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Lex = al_cdr(Top),
            case ((Expr =:= nil orelse Expr =:= []) orelse
                is_number(Expr) orelse
                is_list(Expr) orelse
                (Expr =:= true)) of
                true -> xa_o2_pre_loop(Rem, Funs, Globs, Cspec, Intop);
                false -> case is_atom(Expr) of
                    true -> Nm = al_str(Expr),
                    case (al_truthy(xa_sb_has_p(Nm, Lex)) orelse
                        (Nm =:= "t") orelse
                        (Nm =:= "nil") orelse
                        al_truthy(xa_sb_has_p(Nm, Funs))) of
                        true -> xa_o2_pre_loop(Rem, Funs, Globs, Cspec, Intop);
                        false ->
                            Bn = xa_bi_name(Nm),
                            case (not al_null(xa_builtin_info(Bn))) of
                                true ->
                                    _Cg = xa_o2_pre_cap_guard(Bn, Cspec),
                                    xa_o2_pre_loop(Rem, Funs, Globs, Cspec, Intop);
                                false -> error(("Unbound variable: " ++ Nm))
                            end
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xa_o2_pre_loop(Rem, Funs, Globs, Cspec, Intop);
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        Argc = xa_chk_plen(Args, 0),
                        case (Argc < 0) of
                            true -> error("Malformed form: improper list");
                            false -> case al_null(is_atom(Hd)) of
                                true -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Expr), Funs, Globs, Cspec, Intop);
                                false -> case Hd of
                                    quote -> case (not (Argc =:= 1)) of
                                        true -> error("Malformed quote form");
                                        false -> xa_o2_pre_loop(Rem, Funs, Globs, Cspec, Intop)
                                    end;
                                    'if' -> case ((Argc < 2) orelse (Argc > 3)) of
                                        true -> error("Malformed if form");
                                        false -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop)
                                    end;
                                    'let' -> case ((Argc < 1) orelse al_null(xa_o2_pre_let_bnds_ok_p(al_car(Args)))) of
                                        true -> error("Malformed let form");
                                        false ->
                                            Bnds = al_car(Args),
                                            S1 = xa_push_let_rhss(Bnds, Lex, Rem),
                                            Nlex = xa_sym_set_add_list(xa_o2_let_bnd_names(Bnds, nil), Lex),
                                            xa_o2_pre_loop(xa_push_exprs_with(Nlex, S1, al_cdr(Args)), Funs, Globs, Cspec, Intop)
                                    end;
                                    'let*' -> case ((Argc < 1) orelse al_null(xa_o2_pre_let_bnds_ok_p(al_car(Args)))) of
                                        true -> error("Malformed let* form");
                                        false ->
                                            xa_o2_pre_loop(
                                                xa_o2_pre_push_letstar(al_car(Args), al_cdr(Args), Lex, Rem),
                                                Funs,
                                                Globs,
                                                Cspec,
                                                Intop
                                            )
                                    end;
                                    'mv-let' -> case ((Argc < 2) orelse al_null(xa_proper_list_p(al_car(Args)))) of
                                        true -> error("Malformed mv-let form");
                                        false ->
                                            _Idok = xa_pure_id_chk(al_car(Args)),
                                            Pns = xa_pure_param_names(al_car(Args), nil),
                                            Nlex_1 = xa_sym_set_add_list(Pns, Lex),
                                            xa_o2_pre_loop(
                                                al_cons(al_cons(al_nth(1, Args), Lex), xa_push_exprs_with(Nlex_1, Rem, al_cdr(al_cdr(Args)))),
                                                Funs,
                                                Globs,
                                                Cspec,
                                                Intop
                                            )
                                    end;
                                    lambda -> case ((Argc < 1) orelse al_null(xa_proper_list_p(al_car(Args)))) of
                                        true -> error("Malformed lambda form");
                                        false -> case (xa_list_len(al_car(Args)) > 1030) of
                                            true -> error("Too many function parameters (max 1030)");
                                            false -> _Idok_1 = xa_pure_id_chk(al_car(Args)),
                                            Lh = xa_parse_lambda_hdr(Args),
                                            Pns_1 = al_nth(1, Lh),
                                            Lbody = al_nth(4, Lh),
                                            _Lmc = case al_truthy(Intop) of
                                                true -> xa_analyze_fn_body_with(xa_append_fast(Pns_1, xa_avl_keys_stk([Lex], nil)), Lbody);
                                                false -> nil
                                            end,
                                            case (al_truthy(Intop) andalso al_null(al_null(al_car(_Lmc)))) of
                                                true -> error("Pure error: TAG_CELL mutable closure box is not supported");
                                                false ->
                                                    Nlex_2 = xa_sym_set_add_list(Pns_1, Lex),
                                                    xa_o2_pre_loop(xa_push_exprs_with(Nlex_2, Rem, Lbody), Funs, Globs, Cspec, Intop)
                                            end
                                        end
                                    end;
                                    'case' -> case (Argc < 1) of
                                        true -> error("Malformed case form");
                                        false ->
                                            xa_o2_pre_loop(
                                                xa_o2_pre_push_case(al_cdr(Args), Lex, al_cons(al_cons(al_car(Args), Lex), Rem)),
                                                Funs,
                                                Globs,
                                                Cspec,
                                                Intop
                                            )
                                    end;
                                    'cond' -> xa_o2_pre_loop(xa_o2_pre_push_cond(Args, Lex, Funs, Globs, Rem), Funs, Globs, Cspec, Intop);
                                    setq -> error("Pure error: Alien is strictly pure; setq is not supported");
                                    while -> error("Pure error: Alien is strictly pure; while is not supported");
                                    defvar -> error("Pure error: Alien is strictly pure; defvar is not supported");
                                    'return-val' -> xa_o2_pre_loop(
                                        case (is_list(Args) andalso Args =/= []) of
                                            true -> al_cons(al_cons(al_car(Args), Lex), Rem);
                                            false -> Rem
                                        end,
                                        Funs,
                                        Globs,
                                        Cspec,
                                        Intop
                                    );
                                    AlCase_1 when AlCase_1 =:= progn; AlCase_1 =:= 'and'; AlCase_1 =:= 'or'; AlCase_1 =:= values; AlCase_1 =:= 'with-arena'; AlCase_1 =:= 'catch-return' -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
                                    _ -> Hn = al_str(Hd),
                                    case ((al_len(Hn) > 0) andalso (al_at(Hn, 0) =:= 95)) of
                                        true ->
                                            case (Hn =:= "__xa_vec_lit") of
                                                true -> xa_o2_pre_loop(Rem, Funs, Globs, Cspec, Intop);
                                                false -> case (Hn =:= "__xa_contract_fail") of
                                                    true -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
                                                    false -> case (Hn =:= "__xa_contract_nonnegative") of
                                                        true -> _Ac = xa_arity_check(">=", al_cons(2, 2), Argc),
                                                        xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop);
                                                        false -> case ((Hn =:= "__xa_raw_f64_struct") orelse (Hn =:= "__xa_raw_i64_struct")) of
                                                            true -> case (Argc < 1) of
                                                                true -> error(("Malformed " ++ Hn));
                                                                false -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, al_cdr(Args)), Funs, Globs, Cspec, Intop)
                                                            end;
                                                            false -> case ((Hn =:= "__xa_raw_f64_ref") orelse (Hn =:= "__xa_raw_i64_ref")) of
                                                                true -> case (not (Argc =:= 2)) of
                                                                    true -> error(("Malformed " ++ Hn));
                                                                    false -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop)
                                                                end;
                                                                false -> case (Hn =:= "__xa_plain_vec_p") of
                                                                    true -> case (not (Argc =:= 1)) of
                                                                        true -> error("Malformed __xa_plain_vec_p");
                                                                        false -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop)
                                                                    end;
                                                                    false -> case ((Hn =:= "__xa_raw_f64_struct_p") orelse (Hn =:= "__xa_raw_i64_struct_p")) of
                                                                        true -> case (not (Argc =:= 3)) of
                                                                            true -> error(("Malformed " ++ Hn));
                                                                            false -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop)
                                                                        end;
                                                                        false -> case (Hn =:= "__xa_lam_ret") of
                                                                            true -> case ((not (Argc =:= 1)) orelse al_null(is_list(al_car(Args)))) of
                                                                                true -> error("Malformed __xa_lam_ret");
                                                                                false -> xa_o2_pre_loop(Rem, Funs, Globs, Cspec, Intop)
                                                                            end;
                                                                            false -> case (Hn =:= "__xa_setq") of
                                                                                true -> case ((not (Argc =:= 2)) orelse al_null(is_atom(al_car(Args)))) of
                                                                                    true -> error("Malformed __xa_setq form");
                                                                                    false ->
                                                                                        Vnm = al_str(al_car(Args)),
                                                                                        case al_null(xa_sb_has_p(Vnm, Lex)) of
                                                                                            true -> error(("Pure error: __xa_setq requires unboxed local slot: " ++ Vnm));
                                                                                            false -> xa_o2_pre_loop(al_cons(al_cons(al_nth(1, Args), Lex), Rem), Funs, Globs, Cspec, Intop)
                                                                                        end
                                                                                end;
                                                                                false -> case (Hn =:= "__xa_uniq") of
                                                                                    true -> case ((Argc < 2) orelse (Argc > 3)) of
                                                                                        true -> error("Malformed __xa_uniq form");
                                                                                        false -> xa_o2_pre_loop(al_cons(al_cons(al_nth(1, Args), Lex), Rem), Funs, Globs, Cspec, Intop)
                                                                                    end;
                                                                                    false -> case (Hn =:= "__xa_while") of
                                                                                        true -> case (Argc < 1) of
                                                                                            true -> error("Malformed __xa_while form");
                                                                                            false -> xa_o2_pre_loop(xa_push_exprs_with(Lex, Rem, Args), Funs, Globs, Cspec, Intop)
                                                                                        end;
                                                                                        false -> xa_o2_pre_check_call(Hn, Args, Argc, Lex, Rem, Funs, Globs, Cspec, Intop)
                                                                                    end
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
                                        false -> xa_o2_pre_check_call(Hn, Args, Argc, Lex, Rem, Funs, Globs, Cspec, Intop)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Validates parameter counts (<=1030), form shapes, `TAG_CELL` bans, and bodies for all module functions in
%% `-O2` precheck, reusing precomputed `mres-tbl` entries when available.
xa_o2_pre_check_defuns_with(Names, Funs, Globs, Cspec, MresTbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> xa_o2_pre_check_defuns_with(al_cdr(Names), Funs, Globs, Cspec, MresTbl);
                false ->
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    case (Body =:= nil orelse Body =:= []) of
                        true -> xa_o2_pre_check_defuns_with(al_cdr(Names), Funs, Globs, Cspec, MresTbl);
                        false -> case (xa_list_len(Params) > 1030) of
                            true -> error("Too many function parameters (max 1030)");
                            false -> case (al_null(xa_proper_list_p(Params)) orelse
                                al_null(xa_o2_sc_all_syms_p(Params)) orelse
                                al_null(xa_proper_list_p(Body))) of
                                true -> error(("Malformed defun form: " ++ Fn));
                                false -> Mhit = xa_sb_get_val(Fn, MresTbl),
                                Mc = case (not (Mhit =:= nil orelse Mhit =:= [])) of
                                    true -> Mhit;
                                    false -> xa_analyze_fn_body_with(Params, Body)
                                end,
                                case al_null(al_null(al_car(Mc))) of
                                    true -> error("Pure error: TAG_CELL mutable closure box is not supported");
                                    false ->
                                        Lex0 = xa_sym_set_add_list(Params, nil),
                                        _Ok = xa_o2_pre_loop(xa_push_exprs_with(Lex0, nil, Body), Funs, Globs, Cspec, nil),
                                        xa_o2_pre_check_defuns_with(al_cdr(Names), Funs, Globs, Cspec, MresTbl)
                                end
                            end
                        end
                    end
            end
    end.

%% Seed -O2 pre-check function table with (extern-c ...) declarations so FFI calls validate arity cleanly.
xa_o2_pre_seed_ffi_externs(Exts, Funs) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> Funs;
        false ->
            D = al_car(Exts),
            Anm = xa_ffi_ext_alien_name(D),
            Ar = xa_ffi_list_len(xa_ffi_ext_params(D)),
            xa_o2_pre_seed_ffi_externs(al_cdr(Exts), xa_sb_put(Anm, [nil, Ar], Funs))
    end.

%% Entry point running `-O1`-equivalent compile-time validation reusing precomputed `mres-tbl`.
xa_o2_precheck_mod_with(Mod, MresTbl) ->
    Gord = xa_cmod_xcmglobord(Mod),
    case (not (Gord =:= nil orelse Gord =:= [])) of
        true -> error(("Pure error: mutable globals are not supported: " ++ al_cdr(al_car(Gord))));
        false ->
            Ffi = xa_cmod_ffi(Mod),
            Exts = case (is_list(Ffi) andalso Ffi =/= []) of
                true -> al_car(Ffi);
                false -> nil
            end,
            Funs = xa_o2_pre_seed_ffi_externs(Exts, xa_cmod_xcmfuns(Mod)),
            Globs = xa_cmod_xcmglobs(Mod),
            Cspec = xa_cmod_caps(Mod),
            _Ok1 = xa_o2_pre_check_defuns_with(xa_cmod_xcmfunord(Mod), Funs, Globs, Cspec, MresTbl),
            _Ok2 = xa_o2_pre_loop(xa_push_exprs_with(nil, nil, xa_cmod_xcmtops(Mod)), Funs, Globs, Cspec, true),
            Mod
    end.

%% Verifies a function has unique non-reserved parameter names and 1–4 `f64`-typed parameters for `$f64` ABI
%% eligibility.
xa_o2_f64abi_count_f64(Params, Ptypes, Seen, Nf64) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> ((Nf64 >= 1) andalso (Nf64 =< 4));
        false ->
            P = al_str(al_car(Params)),
            case ((P =:= "nil") orelse (P =:= "t") orelse (not al_null(xa_sb_has_p(P, Seen)))) of
                true -> nil;
                false ->
                    Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                        true -> 0;
                        false -> al_car(Ptypes)
                    end,
                    Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                        true -> nil;
                        false -> al_cdr(Ptypes)
                    end,
                    case (Pt =:= "f64") of
                        true ->
                            case (Nf64 >= 4) of
                                true -> nil;
                                false -> xa_o2_f64abi_count_f64(al_cdr(Params), Rpt, xa_avl_put(P, true, Seen), (Nf64 + 1))
                            end;
                        false -> xa_o2_f64abi_count_f64(al_cdr(Params), Rpt, xa_avl_put(P, true, Seen), Nf64)
                    end
            end
    end.

%% Initializes `kenv` (`f64` vs `gpr` register class) and `tenv` from a function's formal parameters.
xa_o2_f64abi_bind_params(Params, Ptypes, Kenv, Tenv) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(Kenv, Tenv);
        false ->
            P = al_str(al_car(Params)),
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            xa_o2_f64abi_bind_params(
                al_cdr(Params),
                Rpt,
                xa_avl_put(
                    P,
                    case (Pt =:= "f64") of
                        true -> f64;
                        false -> gpr
                    end,
                    Kenv
                ),
                xa_avl_put(P, Pt, Tenv)
            )
    end.

%% Returns the field count (1–6) if a concrete struct uses unboxed raw-f64 layout, else `0`.
xa_o2_f64abi_st_raw_f64_nf(St, Stypes) ->
    case al_truthy(xa_typ_stypes_generic_p(St, Stypes)) of
        true -> 0;
        false ->
            Rec = xa_typ_stypes_rec(St, Stypes),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> 0;
                false ->
                    Nf = al_car(Rec),
                    case ((Nf >= 1) andalso (Nf =< 6) andalso al_truthy(xa_typ_all_f64_fields_p(al_cdr(Rec)))) of
                        true -> Nf;
                        false -> 0
                    end
            end
    end.

%% Recognizes 1-arg generated `__xa_raw_f64_ref` struct accessors and returns `(struct-type . field-idx)`
%% for inline `$f64` lowering.
xa_o2_f64abi_raw_acc_fn_info(Hn, Funs, Ftypes, Stypes) ->
    Frec = xa_sb_get_val(Hn, Funs),
    case (Frec =:= nil orelse Frec =:= []) of
        true -> nil;
        false ->
            Ps = al_nth(2, Frec),
            Bd = al_nth(3, Frec),
            case ((is_list(Ps) andalso Ps =/= []) andalso
                al_null(al_cdr(Ps)) andalso
                (is_list(Bd) andalso Bd =/= []) andalso
                al_null(al_cdr(Bd))) of
                true ->
                    B0 = al_car(Bd),
                    case ((is_list(B0) andalso B0 =/= []) andalso
                        is_atom(al_car(B0)) andalso
                        (xa_list_len(al_cdr(B0)) =:= 2)) of
                        true ->
                            Bh = al_str(al_car(B0)),
                            Ba0 = al_nth(1, B0),
                            Ci = al_nth(2, B0),
                            case ((Bh =:= "__xa_raw_f64_ref") andalso
                                is_atom(Ba0) andalso
                                (al_str(Ba0) =:= al_str(al_car(Ps))) andalso
                                is_number(Ci) andalso
                                (Ci >= 1) andalso
                                (Ci =< 6)) of
                                true ->
                                    Fthit = xa_sb_get_val(Hn, Ftypes),
                                    Pt = case (Fthit =:= nil orelse Fthit =:= []) of
                                        true -> 0;
                                        false -> al_car(Fthit)
                                    end,
                                    case (is_list(Pt) andalso (xa_o2_f64abi_st_raw_f64_nf(Pt, Stypes) >= Ci)) of
                                        true -> al_cons(Pt, Ci);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Infers an expression's gradual type during `$f64` dual-entry ABI verification.
xa_o2_f64abi_expr_typ(Expr, Tenv, Ftypes, Stypes, Funs, Fn) ->
    xa_typ_eval(Expr, Tenv, nil, [Fn, Ftypes, Stypes, nil, sound, Funs]).

%% Verifies an expression evaluates to a tagged fixnum in a GPR during `$f64` ABI checking.
xa_o2_f64abi_fixexpr_p(Expr, Kenv, Tenv, Ftypes, Stypes, Funs, Fn) ->
    case (is_number(Expr) andalso al_truthy(xa_fixnum_fits(Expr))) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> Nm = al_str(Expr),
            ((al_cdr(xa_avl_get(Nm, Kenv)) =:= gpr) andalso (al_cdr(xa_avl_get(Nm, Tenv)) =:= 1));
            false -> (xa_o2_f64abi_expr_typ(Expr, Tenv, Ftypes, Stypes, Funs, Fn) =:= 1)
        end
    end.

%% Verifies a GPR argument expression matches a `$f64` callee's non-`f64` parameter type.
xa_o2_f64abi_gpr_arg_ok_p(Arg, Pt, Kenv, Tenv, Ftypes, Stypes, Funs, Fn) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> true;
        false -> case (Pt =:= 1) of
            true -> xa_o2_f64abi_fixexpr_p(Arg, Kenv, Tenv, Ftypes, Stypes, Funs, Fn);
            false -> At = xa_o2_f64abi_expr_typ(Arg, Tenv, Ftypes, Stypes, Funs, Fn),
            case (Pt =:= "vec") of
                true -> case (At =:= "vec") of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case al_truthy(xa_typ_is_struct_p(At)) of
                            true ->
                                (not al_null(xa_typ_stypes_rec(At, Stypes)));
                            false -> nil
                        end
                end;
                false -> case (Pt =:= "list") of
                    true -> ((At =:= "list") orelse
                        (At =:= "pair") orelse
                        (Arg =:= nil orelse Arg =:= []) orelse
                        ((is_list(Arg) andalso Arg =/= []) andalso
                            is_atom(al_car(Arg)) andalso
                            (al_str(al_car(Arg)) =:= "quote") andalso
                            al_null(al_nth(1, Arg))));
                    false -> (At =:= Pt)
                end
            end
        end
    end.

%% Pushes a list of subexpressions onto the `$f64` ABI check worklist without native recursion.
xa_o2_f64abi_push_exprs(Xs, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_o2_f64abi_push_exprs(al_cdr(Xs), al_cons(al_car(Xs), Stk))
    end.

%% Explicit-stack verifier confirming every queued expression evaluates to an unboxed `f64` under `$f64` ABI rules.
xa_o2_f64abi_all_f64_loop(Stk, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(Expr) of
                true -> case (al_cdr(xa_avl_get(al_str(Expr), Kenv)) =:= f64) of
                    true -> xa_o2_f64abi_all_f64_loop(Rem, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset);
                    false -> nil
                end;
                false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                    true -> nil;
                    false -> Hn = al_str(al_car(Expr)),
                    Args = al_cdr(Expr),
                    Argc = xa_list_len(Args),
                    case (not al_null(xa_sb_has_p(Hn, Kenv))) of
                        true -> nil;
                        false -> case ((Hn =:= "progn") orelse (Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "cond")) of
                            true -> case (xa_o2_f64abi_expr_typ(Expr, Tenv, Ftypes, Stypes, Funs, Fn) =:= "f64") of
                                true -> xa_o2_f64abi_all_f64_loop(Rem, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset);
                                false -> nil
                            end;
                            false -> case ((Hn =:= "if") andalso (Argc =:= 3)) of
                                true -> xa_o2_f64abi_all_f64_loop(
                                    xa_o2_f64abi_push_exprs(al_cdr(Args), Rem),
                                    Kenv,
                                    Tenv,
                                    Ftypes,
                                    Stypes,
                                    Funs,
                                    Fn,
                                    Curset
                                );
                                false -> Frec = xa_sb_get_val(Hn, Funs),
                                case (not (Frec =:= nil orelse Frec =:= [])) of
                                    true -> case ((Argc =:= al_nth(1, Frec)) andalso
                                        (al_truthy(xa_sb_has_p(Hn, Curset)) orelse
                                            (not al_null(xa_o2_f64abi_raw_acc_fn_info(Hn, Funs, Ftypes, Stypes))))) of
                                        true -> xa_o2_f64abi_all_f64_loop(Rem, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset);
                                        false -> nil
                                    end;
                                    false -> case ((Argc >= 2) andalso ((Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "/"))) of
                                        true -> xa_o2_f64abi_all_f64_loop(
                                            xa_o2_f64abi_push_exprs(Args, Rem),
                                            Kenv,
                                            Tenv,
                                            Ftypes,
                                            Stypes,
                                            Funs,
                                            Fn,
                                            Curset
                                        );
                                        false -> case (((Argc =:= 1) andalso ((Hn =:= "f64") orelse (Hn =:= "f64sqrt"))) orelse
                                            ((Argc =:= 2) andalso
                                                ((Hn =:= "f64+") orelse (Hn =:= "f64-") orelse (Hn =:= "f64*") orelse (Hn =:= "f64/"))) orelse
                                            ((Argc =:= 2) andalso
                                                (Hn =:= "__xa_raw_f64_ref") andalso
                                                is_number(al_nth(1, Args)) andalso
                                                (al_nth(1, Args) >= 1) andalso
                                                (al_nth(1, Args) =< xa_o2_f64abi_st_raw_f64_nf(
                                                    xa_o2_f64abi_expr_typ(al_car(Args), Tenv, Ftypes, Stypes, Funs, Fn),
                                                    Stypes
                                                ))) orelse
                                            ((Argc =:= 2) andalso
                                                ((Hn =:= "f64-vec-ref") orelse (Hn =:= "at")) andalso
                                                (xa_o2_f64abi_expr_typ(al_car(Args), Tenv, Ftypes, Stypes, Funs, Fn) =:= "f64-vec"))) of
                                            true -> xa_o2_f64abi_all_f64_loop(Rem, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset);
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

%% Verifies every expression in an argument list evaluates to an unboxed `f64` under `$f64` ABI rules.
xa_o2_f64abi_all_f64_p(Args, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset) ->
    xa_o2_f64abi_all_f64_loop(Args, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset).

%% Verifies a vector or struct type is boxed (not a raw-f64/raw-i64 struct) so `vec-ref`/`at` stays
%% allocation-free in `$f64` bodies.
xa_o2_f64abi_nonraw_vec_p(At, Stypes, Hasraw) ->
    case (At =:= "vec") of
        true -> (Hasraw =:= nil orelse Hasraw =:= []);
        false -> case (is_list(At) andalso al_truthy(xa_typ_is_struct_p(At))) of
            true -> case al_truthy(xa_typ_stypes_generic_p(At, Stypes)) of
                true -> true;
                false ->
                    Rec = xa_typ_stypes_rec(At, Stypes),
                    case (Rec =:= nil orelse Rec =:= []) of
                        true -> nil;
                        false ->
                            Nf = al_car(Rec),
                            case (Nf < 0) of
                                true -> true;
                                false ->
                                    (not ((Nf >= 1) andalso
    (Nf =< 6) andalso
    (al_truthy(xa_typ_all_f64_fields_p(al_cdr(Rec))) orelse
        al_truthy(xa_typ_all_i64_fields_p(al_cdr(Rec))))))
                            end
                    end
            end;
            false -> nil
        end
    end.

%% Decides whether an expression produces an unboxed `f64` (`xmm`) value under the `$f64` ABI rules.
xa_o2_f64abi_is_f64_expr_p(Expr, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset) ->
    xa_o2_f64abi_all_f64_loop([Expr], Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset).

%% Builtins that execute strictly in GPRs without boxing or clobbering `$f64` dual-entry invariants.
xa_o2_f64abi_gpr_bi_p(Hn, Args, Argc, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Hasraw) ->
    case (Argc =:= 1) of
        true -> xa_str_in(
            Hn,
            "fx-",
            "not",
            "null",
            "car",
            "cdr",
            "pairp",
            "symbolp",
            "stringp",
            "numberp",
            "vecp",
            "__xa_plain_vec_p",
            "mapp",
            "slicep",
            "f64p",
            "i64-vecp",
            "f64-vecp",
            "f32-vecp",
            "i32-vecp",
            "u8-vecp",
            "string-length",
            "vec-len",
            "f64-vec-len",
            "i64-vec-len",
            "f32-vec-len",
            "i32-vec-len",
            "u8-vec-len",
            "u8-vec-sum",
            "slice-len",
            "len"
        );
        false -> case (Argc =:= 2) of
            true -> case xa_str_in(
                Hn,
                "fx+",
                "fx-",
                "fx*",
                "fx/",
                "fxmod",
                "fxand",
                "fxor",
                "fxxor",
                "fxshl",
                "fxshr",
                "fx<",
                "fx>",
                "fx<=",
                "fx>=",
                "fx=",
                "eq",
                "u8-vec-ref",
                "i32-vec-ref",
                "char-code-at",
                "byte"
            ) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case case (Hn =:= "vec-ref") of
                        true ->
                            begin
                                At = xa_o2_f64abi_expr_typ(al_car(Args), Tenv, Ftypes, Stypes, Funs, Fn),
                                xa_o2_f64abi_nonraw_vec_p(At, Stypes, Hasraw)
                            end;
                        false -> nil
                    end of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Hn =:= "at") of
                                true ->
                                    begin
                                        At_1 = xa_o2_f64abi_expr_typ(al_car(Args), Tenv, Ftypes, Stypes, Funs, Fn),
                                        case xa_str_in(At_1, "u8-vec", "i32-vec", "str", "slice", "list", "pair") of
                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                            _ ->
                                                xa_o2_f64abi_nonraw_vec_p(At_1, Stypes, Hasraw)
                                        end
                                    end;
                                false -> nil
                            end
                    end
            end;
            false -> ((Argc =:= 3) andalso (Hn =:= "u8-vec-find"))
        end
    end.

%% Pushes expressions with uniform demand (`f64`/`gpr`/`cond`/`stmt`) onto the `$f64` ABI body checker stack.
xa_o2_f64abi_push_all(Xs, Dem, Tail, Kenv, Tenv, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false ->
            xa_o2_f64abi_push_all(
                al_cdr(Xs),
                Dem,
                Tail,
                Kenv,
                Tenv,
                al_cons([al_car(Xs), Dem, Tail, Kenv, Tenv], Stk)
            )
    end.

%% Pushes a sequence onto the `$f64` ABI stack, demanding `stmt` for intermediate forms and `dem` for the final form.
xa_o2_f64abi_push_seq(Xs, Dem, Tail, Kenv, Tenv, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Dem, Tail, Kenv, Tenv], Stk);
            false -> xa_o2_f64abi_push_seq(
                al_cdr(Xs),
                Dem,
                Tail,
                Kenv,
                Tenv,
                al_cons([al_car(Xs), stmt, nil, Kenv, Tenv], Stk)
            )
        end
    end.

%% Pushes `and`/`or` operands onto the `$f64` ABI stack with `cond` demand on prefix tests.
xa_o2_f64abi_push_andor(Xs, Dem, Kenv, Tenv, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons([al_car(Xs), Dem, nil, Kenv, Tenv], Stk);
            false -> xa_o2_f64abi_push_andor(
                al_cdr(Xs),
                Dem,
                Kenv,
                Tenv,
                al_cons([al_car(Xs), 'cond', nil, Kenv, Tenv], Stk)
            )
        end
    end.

%% Validates `cond` clauses for `$f64` ABI, requiring an unconditional default clause when `dem` is `f64`.
xa_o2_f64abi_push_cond(Cls, Dem, Tail, Kenv, Tenv, Stk, Hasdef) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            case ((Dem =:= f64) andalso (Hasdef =:= nil orelse Hasdef =:= [])) of
                true -> nil;
                false -> al_cons(true, Stk)
            end;
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_pairp(al_cdr(Cl)))) of
                true -> nil;
                false ->
                    Isdef = xa_cond_is_default_p(al_car(Cl), xa_avl_get("t", Kenv)),
                    S1 = xa_o2_f64abi_push_seq(al_cdr(Cl), Dem, Tail, Kenv, Tenv, Stk),
                    S2 = case al_truthy(Isdef) of
                        true -> S1;
                        false -> al_cons([al_car(Cl), 'cond', nil, Kenv, Tenv], S1)
                    end,
                    xa_o2_f64abi_push_cond(
                        al_cdr(Cls),
                        Dem,
                        Tail,
                        Kenv,
                        Tenv,
                        S2,
                        case Hasdef of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case al_truthy(Isdef) of true -> al_null(al_cdr(Cls)); false -> nil end
                        end
                    )
            end
    end.

%% Classifies parallel `let` bindings into `f64` vs `gpr` register classes and queues their RHSs for `$f64`
%% ABI checking.
xa_o2_f64abi_bind_let(Bnds, Okv, Otenv, Ckv, Ctenv, Stk, Ftypes, Stypes, Funs, Fn, Curset) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Ckv, Ctenv, Stk];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse
                al_null(is_atom(al_car(B))) orelse
                al_null(al_pairp(al_cdr(B))) orelse
                (not al_null(al_cdr(al_cdr(B))))) of
                true -> nil;
                false ->
                    Vnm = al_str(al_car(B)),
                    case ((Vnm =:= "nil") orelse (Vnm =:= "t")) of
                        true -> nil;
                        false ->
                            Rhs = al_nth(1, B),
                            Isf = xa_o2_f64abi_is_f64_expr_p(Rhs, Okv, Otenv, Ftypes, Stypes, Funs, Fn, Curset),
                            Rdem = case al_truthy(Isf) of
                                true -> f64;
                                false -> gpr
                            end,
                            Rt = case al_truthy(Isf) of
                                true -> "f64";
                                false -> xa_o2_f64abi_expr_typ(Rhs, Otenv, Ftypes, Stypes, Funs, Fn)
                            end,
                            xa_o2_f64abi_bind_let(
                                al_cdr(Bnds),
                                Okv,
                                Otenv,
                                xa_avl_put(Vnm, Rdem, Ckv),
                                xa_avl_put(Vnm, Rt, Ctenv),
                                al_cons([Rhs, Rdem, nil, Okv, Otenv], Stk),
                                Ftypes,
                                Stypes,
                                Funs,
                                Fn,
                                Curset
                            )
                    end
            end
    end.

%% Sequentially classifies `let*` bindings into `f64` vs `gpr` register classes and queues their RHSs.
xa_o2_f64abi_bind_letstar(Bnds, Ckv, Ctenv, Stk, Ftypes, Stypes, Funs, Fn, Curset) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Ckv, Ctenv, Stk];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse
                al_null(is_atom(al_car(B))) orelse
                al_null(al_pairp(al_cdr(B))) orelse
                (not al_null(al_cdr(al_cdr(B))))) of
                true -> nil;
                false ->
                    Vnm = al_str(al_car(B)),
                    case ((Vnm =:= "nil") orelse (Vnm =:= "t")) of
                        true -> nil;
                        false ->
                            Rhs = al_nth(1, B),
                            Isf = xa_o2_f64abi_is_f64_expr_p(Rhs, Ckv, Ctenv, Ftypes, Stypes, Funs, Fn, Curset),
                            Rdem = case al_truthy(Isf) of
                                true -> f64;
                                false -> gpr
                            end,
                            Rt = case al_truthy(Isf) of
                                true -> "f64";
                                false -> xa_o2_f64abi_expr_typ(Rhs, Ctenv, Ftypes, Stypes, Funs, Fn)
                            end,
                            xa_o2_f64abi_bind_letstar(
                                al_cdr(Bnds),
                                xa_avl_put(Vnm, Rdem, Ckv),
                                xa_avl_put(Vnm, Rt, Ctenv),
                                al_cons([Rhs, Rdem, nil, Ckv, Ctenv], Stk),
                                Ftypes,
                                Stypes,
                                Funs,
                                Fn,
                                Curset
                            )
                    end
            end
    end.

%% Validates and queues arguments to a `$f64` ABI callee, demanding `f64` or type-checked `gpr` per parameter.
xa_o2_f64abi_push_call_args(Args, Ptypes, Kenv, Tenv, Stk, Ftypes, Stypes, Funs, Fn) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(true, Stk);
        false ->
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            case (Pt =:= "f64") of
                true -> xa_o2_f64abi_push_call_args(
                    al_cdr(Args),
                    Rpt,
                    Kenv,
                    Tenv,
                    al_cons([al_car(Args), f64, nil, Kenv, Tenv], Stk),
                    Ftypes,
                    Stypes,
                    Funs,
                    Fn
                );
                false -> case al_truthy(xa_o2_f64abi_gpr_arg_ok_p(al_car(Args), Pt, Kenv, Tenv, Ftypes, Stypes, Funs, Fn)) of
                    true -> xa_o2_f64abi_push_call_args(
                        al_cdr(Args),
                        Rpt,
                        Kenv,
                        Tenv,
                        al_cons([al_car(Args), gpr, nil, Kenv, Tenv], Stk),
                        Ftypes,
                        Stypes,
                        Funs,
                        Fn
                    );
                    false -> nil
                end
            end
    end.

%% Explicit-stack verifier confirming a function body can execute completely unboxed under the `$f64`
%% dual-entry calling convention.
xa_o2_f64abi_body_loop(Stk, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_nth(0, It),
            Dem = al_nth(1, It),
            Tail = al_nth(2, It),
            Kenv = al_nth(3, It),
            Tenv = al_nth(4, It),
            case ((Expr =:= nil orelse Expr =:= []) orelse (Expr =:= true)) of
                true -> case (Dem =:= f64) of
                    true -> nil;
                    false -> xa_o2_f64abi_body_loop(Rem, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw)
                end;
                false -> case is_number(Expr) of
                    true -> case ((not (Dem =:= f64)) andalso al_truthy(xa_fixnum_fits(Expr))) of
                        true -> xa_o2_f64abi_body_loop(Rem, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw);
                        false -> nil
                    end;
                    false -> case is_atom(Expr) of
                        true -> Nm = al_str(Expr),
                        Khit = xa_avl_get(Nm, Kenv),
                        case (Khit =:= nil orelse Khit =:= []) of
                            true ->
                                case ((not (Dem =:= f64)) andalso ((Nm =:= "t") orelse (Nm =:= "nil"))) of
                                    true -> xa_o2_f64abi_body_loop(Rem, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw);
                                    false -> nil
                                end;
                            false ->
                                Kd = al_cdr(Khit),
                                case (Kd =:= f64) of
                                    true -> case ((Dem =:= f64) orelse (Dem =:= stmt)) of
                                        true -> xa_o2_f64abi_body_loop(Rem, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw);
                                        false -> nil
                                    end;
                                    false -> case (Dem =:= f64) of
                                        true -> nil;
                                        false -> xa_o2_f64abi_body_loop(Rem, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw)
                                    end
                                end
                        end;
                        false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                            true -> nil;
                            false -> Hn = al_str(al_car(Expr)),
                            Args = al_cdr(Expr),
                            Argc = xa_list_len(Args),
                            case (Hn =:= "quote") of
                                true -> case (Dem =:= f64) of
                                    true -> nil;
                                    false ->
                                        Qv = al_car(Args),
                                        case ((Qv =:= nil orelse Qv =:= []) orelse
                                            is_atom(Qv) orelse
                                            (is_number(Qv) andalso al_truthy(xa_fixnum_fits(Qv)))) of
                                            true -> xa_o2_f64abi_body_loop(Rem, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw);
                                            false -> nil
                                        end
                                end;
                                false -> case (Hn =:= "if") of
                                    true -> case ((Dem =:= f64) andalso (not (Argc =:= 3))) of
                                        true -> nil;
                                        false -> case ((Argc < 2) orelse (Argc > 3)) of
                                            true -> nil;
                                            false -> S1 = case (Argc =:= 3) of
                                                true -> al_cons([al_nth(2, Args), Dem, Tail, Kenv, Tenv], Rem);
                                                false -> Rem
                                            end,
                                            S2 = al_cons([al_nth(1, Args), Dem, Tail, Kenv, Tenv], S1),
                                            S3 = al_cons([al_car(Args), 'cond', nil, Kenv, Tenv], S2),
                                            xa_o2_f64abi_body_loop(S3, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw)
                                        end
                                    end;
                                    false -> case (Hn =:= "progn") of
                                        true -> case (Args =:= nil orelse Args =:= []) of
                                            true ->
                                                case (Dem =:= f64) of
                                                    true -> nil;
                                                    false -> xa_o2_f64abi_body_loop(Rem, Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw)
                                                end;
                                            false ->
                                                xa_o2_f64abi_body_loop(
                                                    xa_o2_f64abi_push_seq(Args, Dem, Tail, Kenv, Tenv, Rem),
                                                    Fn,
                                                    Arity,
                                                    Ftypes,
                                                    Stypes,
                                                    Funs,
                                                    Curset,
                                                    Hasraw
                                                )
                                        end;
                                        false -> case ((Hn =:= "and") orelse (Hn =:= "or")) of
                                            true -> case (Dem =:= f64) of
                                                true -> nil;
                                                false ->
                                                    Ad = case (Dem =:= stmt) of
                                                        true -> 'cond';
                                                        false -> Dem
                                                    end,
                                                    xa_o2_f64abi_body_loop(
                                                        xa_o2_f64abi_push_andor(Args, Ad, Kenv, Tenv, Rem),
                                                        Fn,
                                                        Arity,
                                                        Ftypes,
                                                        Stypes,
                                                        Funs,
                                                        Curset,
                                                        Hasraw
                                                    )
                                            end;
                                            false -> case (Hn =:= "cond") of
                                                true -> Cr = xa_o2_f64abi_push_cond(Args, Dem, Tail, Kenv, Tenv, Rem, nil),
                                                case (Cr =:= nil orelse Cr =:= []) of
                                                    true -> nil;
                                                    false -> xa_o2_f64abi_body_loop(al_cdr(Cr), Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw)
                                                end;
                                                false -> case (Hn =:= "let") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                        true -> nil;
                                                        false ->
                                                            Lr = xa_o2_f64abi_bind_let(al_car(Args), Kenv, Tenv, Kenv, Tenv, Rem, Ftypes, Stypes, Funs, Fn, Curset),
                                                            case (Lr =:= nil orelse Lr =:= []) of
                                                                true -> nil;
                                                                false ->
                                                                    xa_o2_f64abi_body_loop(
                                                                        xa_o2_f64abi_push_seq(al_cdr(Args), Dem, Tail, al_nth(0, Lr), al_nth(1, Lr), al_nth(2, Lr)),
                                                                        Fn,
                                                                        Arity,
                                                                        Ftypes,
                                                                        Stypes,
                                                                        Funs,
                                                                        Curset,
                                                                        Hasraw
                                                                    )
                                                            end
                                                    end;
                                                    false -> case (Hn =:= "let*") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                            true -> nil;
                                                            false ->
                                                                Lr_1 = xa_o2_f64abi_bind_letstar(al_car(Args), Kenv, Tenv, Rem, Ftypes, Stypes, Funs, Fn, Curset),
                                                                case (Lr_1 =:= nil orelse Lr_1 =:= []) of
                                                                    true -> nil;
                                                                    false ->
                                                                        xa_o2_f64abi_body_loop(
                                                                            xa_o2_f64abi_push_seq(al_cdr(Args), Dem, Tail, al_nth(0, Lr_1), al_nth(1, Lr_1), al_nth(2, Lr_1)),
                                                                            Fn,
                                                                            Arity,
                                                                            Ftypes,
                                                                            Stypes,
                                                                            Funs,
                                                                            Curset,
                                                                            Hasraw
                                                                        )
                                                                end
                                                        end;
                                                        false -> case (not al_null(xa_sb_has_p(Hn, Kenv))) of
                                                            true -> nil;
                                                            false -> Cfrec = xa_sb_get_val(Hn, Funs),
                                                            case (not (Cfrec =:= nil orelse Cfrec =:= [])) of
                                                                true -> case (not (Argc =:= al_nth(1, Cfrec))) of
                                                                    true -> nil;
                                                                    false -> case (al_truthy(xa_sb_has_p(Hn, Curset)) andalso ((Dem =:= f64) orelse (Dem =:= stmt))) of
                                                                        true -> Cfhit = xa_sb_get_val(Hn, Ftypes),
                                                                        Cpt = case (Cfhit =:= nil orelse Cfhit =:= []) of
                                                                            true -> nil;
                                                                            false -> al_car(Cfhit)
                                                                        end,
                                                                        Pr = xa_o2_f64abi_push_call_args(Args, Cpt, Kenv, Tenv, Rem, Ftypes, Stypes, Funs, Fn),
                                                                        case (Pr =:= nil orelse Pr =:= []) of
                                                                            true -> nil;
                                                                            false -> xa_o2_f64abi_body_loop(al_cdr(Pr), Fn, Arity, Ftypes, Stypes, Funs, Curset, Hasraw)
                                                                        end;
                                                                        false -> Rai = xa_o2_f64abi_raw_acc_fn_info(Hn, Funs, Ftypes, Stypes),
                                                                        case ((Dem =:= f64) andalso
                                                                            (not (Rai =:= nil orelse Rai =:= [])) andalso
                                                                            al_truthy(xa_o2_f64abi_gpr_arg_ok_p(al_car(Args), al_car(Rai), Kenv, Tenv, Ftypes, Stypes, Funs, Fn))) of
                                                                            true ->
                                                                                xa_o2_f64abi_body_loop(
                                                                                    al_cons([al_car(Args), gpr, nil, Kenv, Tenv], Rem),
                                                                                    Fn,
                                                                                    Arity,
                                                                                    Ftypes,
                                                                                    Stypes,
                                                                                    Funs,
                                                                                    Curset,
                                                                                    Hasraw
                                                                                );
                                                                            false -> nil
                                                                        end
                                                                    end
                                                                end;
                                                                false -> case (Dem =:= f64) of
                                                                    true -> case ((Argc =:= 1) andalso (Hn =:= "f64sqrt")) of
                                                                        true -> xa_o2_f64abi_body_loop(
                                                                            al_cons([al_car(Args), f64, nil, Kenv, Tenv], Rem),
                                                                            Fn,
                                                                            Arity,
                                                                            Ftypes,
                                                                            Stypes,
                                                                            Funs,
                                                                            Curset,
                                                                            Hasraw
                                                                        );
                                                                        false -> case ((Argc =:= 1) andalso (Hn =:= "f64")) of
                                                                            true -> case al_truthy(xa_o2_f64abi_is_f64_expr_p(al_car(Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset)) of
                                                                                true -> xa_o2_f64abi_body_loop(
                                                                                    al_cons([al_car(Args), f64, nil, Kenv, Tenv], Rem),
                                                                                    Fn,
                                                                                    Arity,
                                                                                    Ftypes,
                                                                                    Stypes,
                                                                                    Funs,
                                                                                    Curset,
                                                                                    Hasraw
                                                                                );
                                                                                false -> case al_truthy(xa_o2_f64abi_fixexpr_p(al_car(Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn)) of
                                                                                    true -> xa_o2_f64abi_body_loop(
                                                                                        al_cons([al_car(Args), gpr, nil, Kenv, Tenv], Rem),
                                                                                        Fn,
                                                                                        Arity,
                                                                                        Ftypes,
                                                                                        Stypes,
                                                                                        Funs,
                                                                                        Curset,
                                                                                        Hasraw
                                                                                    );
                                                                                    false -> nil
                                                                                end
                                                                            end;
                                                                            false -> case ((Argc =:= 2) andalso
                                                                                ((Hn =:= "f64+") orelse (Hn =:= "f64-") orelse (Hn =:= "f64*") orelse (Hn =:= "f64/"))) of
                                                                                true -> xa_o2_f64abi_body_loop(
                                                                                    [[al_car(Args), f64, nil, Kenv, Tenv] | al_cons([al_nth(1, Args), f64, nil, Kenv, Tenv], Rem)],
                                                                                    Fn,
                                                                                    Arity,
                                                                                    Ftypes,
                                                                                    Stypes,
                                                                                    Funs,
                                                                                    Curset,
                                                                                    Hasraw
                                                                                );
                                                                                false -> case ((Argc >= 2) andalso ((Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "/"))) of
                                                                                    true -> case ((Argc =:= 2) orelse (Hn =:= "+") orelse (Hn =:= "*")) of
                                                                                        true ->
                                                                                            xa_o2_f64abi_body_loop(
                                                                                                xa_o2_f64abi_push_all(Args, f64, nil, Kenv, Tenv, Rem),
                                                                                                Fn,
                                                                                                Arity,
                                                                                                Ftypes,
                                                                                                Stypes,
                                                                                                Funs,
                                                                                                Curset,
                                                                                                Hasraw
                                                                                            );
                                                                                        false -> nil
                                                                                    end;
                                                                                    false -> case ((Argc =:= 2) andalso (Hn =:= "__xa_raw_f64_ref")) of
                                                                                        true -> Ci = al_nth(1, Args),
                                                                                        case (is_number(Ci) andalso (Ci >= 1) andalso (Ci =< 6)) of
                                                                                            true ->
                                                                                                At = xa_o2_f64abi_expr_typ(al_car(Args), Tenv, Ftypes, Stypes, Funs, Fn),
                                                                                                case (is_list(At) andalso (xa_o2_f64abi_st_raw_f64_nf(At, Stypes) >= Ci)) of
                                                                                                    true ->
                                                                                                        xa_o2_f64abi_body_loop(
                                                                                                            al_cons([al_car(Args), gpr, nil, Kenv, Tenv], Rem),
                                                                                                            Fn,
                                                                                                            Arity,
                                                                                                            Ftypes,
                                                                                                            Stypes,
                                                                                                            Funs,
                                                                                                            Curset,
                                                                                                            Hasraw
                                                                                                        );
                                                                                                    false -> nil
                                                                                                end;
                                                                                            false -> nil
                                                                                        end;
                                                                                        false -> case ((Argc =:= 2) andalso
                                                                                            ((Hn =:= "f64-vec-ref") orelse
                                                                                                ((Hn =:= "at") andalso
                                                                                                    (xa_o2_f64abi_expr_typ(al_car(Args), Tenv, Ftypes, Stypes, Funs, Fn) =:= "f64-vec"))) andalso
                                                                                            (xa_o2_f64abi_expr_typ(al_car(Args), Tenv, Ftypes, Stypes, Funs, Fn) =:= "f64-vec") andalso
                                                                                            al_truthy(xa_o2_f64abi_fixexpr_p(al_nth(1, Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn))) of
                                                                                            true -> xa_o2_f64abi_body_loop(
                                                                                                [[al_car(Args), gpr, nil, Kenv, Tenv] | al_cons([al_nth(1, Args), gpr, nil, Kenv, Tenv], Rem)],
                                                                                                Fn,
                                                                                                Arity,
                                                                                                Ftypes,
                                                                                                Stypes,
                                                                                                Funs,
                                                                                                Curset,
                                                                                                Hasraw
                                                                                            );
                                                                                            false -> nil
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end;
                                                                    false -> case ((Argc =:= 2) andalso ((Hn =:= "f64<") orelse (Hn =:= "f64>") orelse (Hn =:= "f64="))) of
                                                                        true -> xa_o2_f64abi_body_loop(
                                                                            [[al_car(Args), f64, nil, Kenv, Tenv] | al_cons([al_nth(1, Args), f64, nil, Kenv, Tenv], Rem)],
                                                                            Fn,
                                                                            Arity,
                                                                            Ftypes,
                                                                            Stypes,
                                                                            Funs,
                                                                            Curset,
                                                                            Hasraw
                                                                        );
                                                                        false -> case ((Argc =:= 2) andalso ((Hn =:= "<") orelse (Hn =:= ">") orelse (Hn =:= "="))) of
                                                                            true -> case (al_truthy(xa_o2_f64abi_is_f64_expr_p(al_car(Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset)) andalso
                                                                                al_truthy(xa_o2_f64abi_is_f64_expr_p(al_nth(1, Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Curset))) of
                                                                                true -> xa_o2_f64abi_body_loop(
                                                                                    [[al_car(Args), f64, nil, Kenv, Tenv] | al_cons([al_nth(1, Args), f64, nil, Kenv, Tenv], Rem)],
                                                                                    Fn,
                                                                                    Arity,
                                                                                    Ftypes,
                                                                                    Stypes,
                                                                                    Funs,
                                                                                    Curset,
                                                                                    Hasraw
                                                                                );
                                                                                false -> case (al_truthy(xa_o2_f64abi_fixexpr_p(al_car(Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn)) andalso
                                                                                    al_truthy(xa_o2_f64abi_fixexpr_p(al_nth(1, Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn))) of
                                                                                    true -> xa_o2_f64abi_body_loop(
                                                                                        [[al_car(Args), gpr, nil, Kenv, Tenv] | al_cons([al_nth(1, Args), gpr, nil, Kenv, Tenv], Rem)],
                                                                                        Fn,
                                                                                        Arity,
                                                                                        Ftypes,
                                                                                        Stypes,
                                                                                        Funs,
                                                                                        Curset,
                                                                                        Hasraw
                                                                                    );
                                                                                    false -> nil
                                                                                end
                                                                            end;
                                                                            false -> case ((Argc =:= 2) andalso ((Hn =:= "<=") orelse (Hn =:= ">="))) of
                                                                                true -> case (al_truthy(xa_o2_f64abi_fixexpr_p(al_car(Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn)) andalso
                                                                                    al_truthy(xa_o2_f64abi_fixexpr_p(al_nth(1, Args), Kenv, Tenv, Ftypes, Stypes, Funs, Fn))) of
                                                                                    true ->
                                                                                        xa_o2_f64abi_body_loop(
                                                                                            [[al_car(Args), gpr, nil, Kenv, Tenv] | al_cons([al_nth(1, Args), gpr, nil, Kenv, Tenv], Rem)],
                                                                                            Fn,
                                                                                            Arity,
                                                                                            Ftypes,
                                                                                            Stypes,
                                                                                            Funs,
                                                                                            Curset,
                                                                                            Hasraw
                                                                                        );
                                                                                    false -> nil
                                                                                end;
                                                                                false -> case al_truthy(xa_o2_f64abi_gpr_bi_p(Hn, Args, Argc, Kenv, Tenv, Ftypes, Stypes, Funs, Fn, Hasraw)) of
                                                                                    true -> xa_o2_f64abi_body_loop(
                                                                                        xa_o2_f64abi_push_all(Args, gpr, nil, Kenv, Tenv, Rem),
                                                                                        Fn,
                                                                                        Arity,
                                                                                        Ftypes,
                                                                                        Stypes,
                                                                                        Funs,
                                                                                        Curset,
                                                                                        Hasraw
                                                                                    );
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
    end.

%% Checks whether a candidate function body satisfies `$f64` dual-entry ABI rules against `curset`.
xa_o2_f64abi_fn_ok_p(Fn, Ftypes, Stypes, Funs, Curset, Hasraw) ->
    Frec = xa_sb_get_val(Fn, Funs),
    Arity = al_nth(1, Frec),
    Params = al_nth(2, Frec),
    Body = al_nth(3, Frec),
    Fhit = xa_sb_get_val(Fn, Ftypes),
    Ptypes = case (Fhit =:= nil orelse Fhit =:= []) of
        true -> nil;
        false -> al_car(Fhit)
    end,
    Ep = xa_o2_f64abi_bind_params(Params, Ptypes, nil, nil),
    xa_o2_f64abi_body_loop(
        xa_o2_f64abi_push_seq(Body, f64, true, al_car(Ep), al_cdr(Ep), nil),
        Fn,
        Arity,
        Ftypes,
        Stypes,
        Funs,
        Curset,
        Hasraw
    ).

%% Optimistically seeds unmutated, uncaptured `f64`-returning functions (1–6 params, 1–4 `f64` params) for
%% `$f64` ABI fixpoint.
xa_o2_f64abi_seed(Names, Funs, Ftypes, Cands, Candlist) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Cands, Candlist);
        false ->
            Fn = al_car(Names),
            case (al_len(Fn) =:= 0) of
                true -> xa_o2_f64abi_seed(al_cdr(Names), Funs, Ftypes, Cands, Candlist);
                false ->
                    Frec = xa_sb_get_val(Fn, Funs),
                    Arity = al_nth(1, Frec),
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    Fhit = xa_sb_get_val(Fn, Ftypes),
                    case ((al_car(Frec) =:= 0) orelse
                        (Body =:= nil orelse Body =:= []) orelse
                        (Arity < 1) orelse
                        (Arity > 6) orelse
                        (Fhit =:= nil orelse Fhit =:= []) orelse
                        (not (al_cdr(Fhit) =:= "f64"))) of
                        true -> xa_o2_f64abi_seed(al_cdr(Names), Funs, Ftypes, Cands, Candlist);
                        false -> case al_null(xa_o2_f64abi_count_f64(Params, al_car(Fhit), nil, 0)) of
                            true -> xa_o2_f64abi_seed(al_cdr(Names), Funs, Ftypes, Cands, Candlist);
                            false -> Mres = xa_analyze_fn_body_with(Params, Body),
                            case (al_null(al_car(Mres)) andalso al_null(al_nth(1, Mres)) andalso al_null(al_nth(2, Mres))) of
                                true -> xa_o2_f64abi_seed(al_cdr(Names), Funs, Ftypes, xa_sb_put(Fn, true, Cands), al_cons(Fn, Candlist));
                                false -> xa_o2_f64abi_seed(al_cdr(Names), Funs, Ftypes, Cands, Candlist)
                            end
                        end
                    end
            end
    end.

%% Prunes any `$f64` ABI candidate whose body fails verification under the current surviving set.
xa_o2_f64abi_fixpt_step(Todo, Ftypes, Stypes, Funs, Curset, Hasraw, Nextset, Nextlist, Changed) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true ->
            case al_truthy(Changed) of
                true -> xa_o2_f64abi_fixpt(Nextlist, Ftypes, Stypes, Funs, Nextset, Hasraw);
                false -> Curset
            end;
        false ->
            Fn = al_car(Todo),
            case al_truthy(xa_o2_f64abi_fn_ok_p(Fn, Ftypes, Stypes, Funs, Curset, Hasraw)) of
                true ->
                    xa_o2_f64abi_fixpt_step(
                        al_cdr(Todo),
                        Ftypes,
                        Stypes,
                        Funs,
                        Curset,
                        Hasraw,
                        xa_sb_put(Fn, true, Nextset),
                        al_cons(Fn, Nextlist),
                        Changed
                    );
                false -> xa_o2_f64abi_fixpt_step(al_cdr(Todo), Ftypes, Stypes, Funs, Curset, Hasraw, Nextset, Nextlist, true)
            end
    end.

%% Greatest-fixpoint loop converging on the set of functions eligible for unboxed `$f64` cross-call entry points.
xa_o2_f64abi_fixpt(Candlist, Ftypes, Stypes, Funs, Curset, Hasraw) ->
    case (Candlist =:= nil orelse Candlist =:= []) of
        true -> nil;
        false -> xa_o2_f64abi_fixpt_step(Candlist, Ftypes, Stypes, Funs, Curset, Hasraw, nil, nil, nil)
    end.

%% Computes the `$f64` dual-entry ABI table (when whole-program `-O2`, untraced, non-sandbox, no
%% contracts/retguard) and stores it in `lintbl` slot 7.
xa_o2_attach_f64abi(Mod) ->
    case (al_null(xa_cmod_o2_p(Mod)) orelse
        (not (al_len(xa_cmod_xcmobjpfx(Mod)) =:= 0)) orelse
        (not al_null(xa_cmod_xcmprof(Mod))) orelse
        al_truthy(xa_cmod_sandbox_p(Mod)) orelse
        al_truthy(begin
            Tfn = xa_cmod_trace_fn(Mod),
            case (Tfn =:= nil orelse Tfn =:= []) of
                true -> nil;
                false -> (al_len(Tfn) > 0)
            end
        end) orelse
        al_truthy(xa_cmod_contracts_p(Mod)) orelse
        (not al_null(xa_cmod_retguard(Mod)))) of
        true -> Mod;
        false ->
            Tt = xa_cmod_typtbl(Mod),
            Ft = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(Tt)
            end,
            St = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Tt))
            end,
            Hasraw = xa_o2_mod_has_raw_struct_p(Mod),
            Sr = xa_o2_f64abi_seed(xa_cmod_xcmfunord(Mod), xa_cmod_xcmfuns(Mod), Ft, nil, nil),
            F64t = xa_o2_f64abi_fixpt(al_cdr(Sr), Ft, St, xa_cmod_xcmfuns(Mod), al_car(Sr), Hasraw),
            case (F64t =:= nil orelse F64t =:= []) of
                true -> Mod;
                false ->
                    Lt = xa_cmod_lintbl(Mod),
                    Nlt = [
                        xa_lintbl_cons(Lt),
                        xa_lintbl_vec(Lt),
                        xa_lintbl_map(Lt),
                        xa_lintbl_rev(Lt),
                        xa_lintbl_noalloc(Lt),
                        xa_lintbl_total(Lt),
                        xa_lintbl_bce(Lt),
                        F64t
                    ],
                    xa_cmod_set_lintbl(Mod, Nlt)
            end
    end.

%% Returns the tail (result-producing) expression of a non-empty sequence for multi-value return analysis.
xa_o2_mv_last_expr(Xs) ->
    case al_null(al_cdr(Xs)) of
        true -> al_car(Xs);
        false -> xa_o2_mv_last_expr(al_cdr(Xs))
    end.

%% Recognizes an unshadowed `t` catch-all test in a `cond` clause.
xa_cond_is_default_p(Test, ShadowT) ->
    ((Test =:= true) andalso (ShadowT =:= nil orelse ShadowT =:= [])).

%% Recognizes an `else` or `t` default arm head in a `case` form.
xa_case_is_def_head_p(Hd) ->
    case al_null(is_atom(Hd)) of
        true -> nil;
        false ->
            Nm = al_str(Hd),
            ((Nm =:= "else") orelse (Nm =:= "t"))
    end.

%% Queues `cond` clause tail expressions for exact multi-value checking, failing if the final clause lacks a
%% `t` default.
xa_o2_mv_push_cond(Cls, Curfn, Depth, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_pairp(al_cdr(Cl)))) of
                true -> nil;
                false ->
                    Nstk = al_cons([xa_o2_mv_last_expr(al_cdr(Cl)), Curfn, Depth, Shad], Stk),
                    case al_null(al_cdr(Cls)) of
                        true ->
                            case al_truthy(xa_cond_is_default_p(al_car(Cl), xa_avl_get("t", Shad))) of
                                true -> al_cons(true, Nstk);
                                false -> nil
                            end;
                        false -> xa_o2_mv_push_cond(al_cdr(Cls), Curfn, Depth, Shad, Nstk)
                    end
            end
    end.

%% Queues `case` clause tail expressions for exact multi-value checking, failing if no `else`/`t` default arm exists.
xa_o2_mv_push_case(Cls, Hasdef, Curfn, Depth, Shad, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true ->
            case al_truthy(Hasdef) of
                true -> al_cons(true, Stk);
                false -> nil
            end;
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_pairp(al_cdr(Cl)))) of
                true -> nil;
                false ->
                    Isdef = case Hasdef of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_case_is_def_head_p(al_car(Cl))
                    end,
                    Nstk = al_cons([xa_o2_mv_last_expr(al_cdr(Cl)), Curfn, Depth, Shad], Stk),
                    xa_o2_mv_push_case(al_cdr(Cls), Isdef, Curfn, Depth, Shad, Nstk)
            end
    end.

%% Single-value return inference for undeclared callees: true when every tail
%% leaf of the (transitively inlined) body yields exactly one value. Forms that
%% may return several values (funcall, apply, nonlocal returns, ...) and
%% unknown shapes fail closed.
%% Forms (`funcall`, `apply`, `catch-return`, `return-val`) treated as opaque/multi-value in single-return inference.
xa_o2_single_ret_opaque_p(Hn) ->
    Bn = xa_bi_name(Hn),
    ((Bn =:= "funcall") orelse
        (Bn =:= "apply") orelse
        (Bn =:= "catch-return") orelse
        (Bn =:= "return-val")).

%% Checks whether a direct or known-fn indirect call in tail position provably returns 1 value using
%% declared arity or transitive body inspection with cycle guard.
xa_o2_single_ret_call_target(Hn, CheckArity, Argc, Stk, Seen, Tables) ->
    Frec = xa_sb_get_val(Hn, al_car(Tables)),
    Declared = xa_sb_get_val(Hn, al_nth(2, Tables)),
    case (Frec =:= nil orelse Frec =:= []) of
        true -> case (not al_truthy(xa_sb_has_p(string:lowercase(Hn), al_nth(1, Tables)))) of
            true ->
                case al_truthy(xa_builtin_info(xa_bi_name(Hn))) of
                    true ->
                        xa_o2_single_ret_loop(Stk, Seen, Tables);
                    false -> nil
                end;
            false -> nil
        end;
        false -> case (not (Declared =:= nil orelse Declared =:= [])) of
            true -> case (Declared =:= 1) of
                true -> xa_o2_single_ret_loop(Stk, Seen, Tables);
                false -> nil
            end;
            false -> case (not al_null(xa_sb_has_p(Hn, Seen))) of
                true -> xa_o2_single_ret_loop(Stk, Seen, Tables);
                false -> case (((CheckArity =:= nil orelse CheckArity =:= []) orelse (Argc =:= al_nth(1, Frec))) andalso
                    al_pairp(al_nth(3, Frec))) of
                    true -> xa_o2_single_ret_loop(
                        al_cons([xa_o2_mv_last_expr(al_nth(3, Frec)), Hn, 0, xa_sym_set_add_list(al_nth(2, Frec), nil)], Stk),
                        xa_avl_put(Hn, true, Seen),
                        Tables
                    );
                    false -> nil
                end
            end
        end
    end.

%% Checks whether a direct call in tail position provably returns 1 value using declared arity or transitive
%% body inspection with cycle guard.
xa_o2_single_ret_call(Hn, Args, Stk, Seen, Tables) ->
    xa_o2_single_ret_call_target(Hn, true, xa_list_len(Args), Stk, Seen, Tables).

%% Check every operand that short-circuit evaluation may return.
xa_o2_single_ret_push(Args, Curfn, Shad, Stk) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Stk;
        false -> xa_o2_single_ret_push(al_cdr(Args), Curfn, Shad, al_cons([al_car(Args), Curfn, 0, Shad], Stk))
    end.

%% Explicit-stack verifier proving every tail leaf of an undeclared callee returns exactly one value
%% (failing closed on opaque ops).
xa_o2_single_ret_loop(Stk, Seen, Tables) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Item = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Item),
            Curfn = al_nth(1, Item),
            Shad = al_nth(3, Item),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_o2_single_ret_loop(Rem, Seen, Tables);
                false -> case al_null(is_atom(al_car(Expr))) of
                    true -> nil;
                    false -> Hn = al_str(al_car(Expr)),
                    Bn = xa_bi_name(Hn),
                    Args = al_cdr(Expr),
                    case (not al_null(xa_sb_has_p(Hn, Shad))) of
                        true -> nil;
                        false -> case ((Hn =:= "quote") orelse (Hn =:= "lambda")) of
                            true -> xa_o2_single_ret_loop(Rem, Seen, Tables);
                            false -> case (Hn =:= "values") of
                                true -> case (xa_list_len(Args) =:= 1) of
                                    true -> xa_o2_single_ret_loop(Rem, Seen, Tables);
                                    false -> nil
                                end;
                                false -> case (Hn =:= "__xa_uniq") of
                                    true -> case al_pairp(al_cdr(Args)) of
                                        true -> xa_o2_single_ret_loop(al_cons([al_nth(1, Args), Curfn, 0, Shad], Rem), Seen, Tables);
                                        false -> nil
                                    end;
                                    false -> case (((Bn =:= "funcall") orelse (Bn =:= "apply")) andalso al_null(xa_sb_has_p(Hn, al_car(Tables)))) of
                                        true -> case ((is_list(Args) andalso Args =/= []) andalso
                                            is_atom(al_car(Args)) andalso
                                            (not al_null(al_car(Args))) andalso
                                            (not (al_car(Args) =:= true))) of
                                            true ->
                                                Tnm = al_str(al_car(Args)),
                                                Ta = xa_bi_alias_p(Tnm),
                                                Tb = case al_truthy(Ta) of
                                                    true -> xa_bi_name(Tnm);
                                                    false -> Tnm
                                                end,
                                                case ((Tb =:= "funcall") orelse (Tb =:= "apply")) of
                                                    true -> nil;
                                                    false -> case ((not al_truthy(Ta)) andalso (not al_null(xa_sb_has_p(Tb, Shad)))) of
                                                        true -> nil;
                                                        false -> case al_truthy(Ta) of
                                                            true -> case (not al_null(xa_builtin_info(Tb))) of
                                                                true -> xa_o2_single_ret_loop(Rem, Seen, Tables);
                                                                false -> nil
                                                            end;
                                                            false -> case al_truthy(xa_sb_has_p(Tb, al_car(Tables))) of
                                                                true -> xa_o2_single_ret_call_target(Tb, nil, 0, Rem, Seen, Tables);
                                                                false -> case ((not al_truthy(xa_sb_has_p(string:lowercase(Tb), al_nth(1, Tables)))) andalso
                                                                    (not al_null(xa_builtin_info(Tb)))) of
                                                                    true -> xa_o2_single_ret_loop(Rem, Seen, Tables);
                                                                    false -> nil
                                                                end
                                                            end
                                                        end
                                                    end
                                                end;
                                            false -> nil
                                        end;
                                        false -> case (al_truthy(xa_o2_single_ret_opaque_p(Hn)) andalso al_null(xa_sb_has_p(Hn, al_car(Tables)))) of
                                            true -> nil;
                                            false -> case (Hn =:= "if") of
                                                true -> case al_null(al_pairp(al_cdr(Args))) of
                                                    true -> nil;
                                                    false ->
                                                        S1 = case al_pairp(al_cdr(al_cdr(Args))) of
                                                            true -> al_cons([al_nth(2, Args), Curfn, 0, Shad], Rem);
                                                            false -> Rem
                                                        end,
                                                        S2 = al_cons([al_nth(1, Args), Curfn, 0, Shad], S1),
                                                        xa_o2_single_ret_loop(S2, Seen, Tables)
                                                end;
                                                false -> case ((Hn =:= "and") orelse (Hn =:= "or")) of
                                                    true -> xa_o2_single_ret_loop(xa_o2_single_ret_push(Args, Curfn, Shad, Rem), Seen, Tables);
                                                    false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena")) of
                                                        true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                            true -> xa_o2_single_ret_loop(Rem, Seen, Tables);
                                                            false -> xa_o2_single_ret_loop(al_cons([xa_o2_mv_last_expr(Args), Curfn, 0, Shad], Rem), Seen, Tables)
                                                        end;
                                                        false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                            true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                true -> nil;
                                                                false ->
                                                                    Nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(al_car(Args), nil), Shad),
                                                                    xa_o2_single_ret_loop(
                                                                        al_cons([xa_o2_mv_last_expr(al_cdr(Args)), Curfn, 0, Nshad], Rem),
                                                                        Seen,
                                                                        Tables
                                                                    )
                                                            end;
                                                            false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse
                                                                    al_null(al_pairp(al_cdr(Args))) orelse
                                                                    al_null(al_pairp(al_cdr(al_cdr(Args))))) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                                        xa_o2_single_ret_loop(
                                                                            al_cons([xa_o2_mv_last_expr(al_cdr(al_cdr(Args))), Curfn, 0, Nshad_1], Rem),
                                                                            Seen,
                                                                            Tables
                                                                        )
                                                                end;
                                                                false -> case (Hn =:= "cond") of
                                                                    true -> Res = xa_o2_mv_push_cond(Args, Curfn, 0, Shad, Rem),
                                                                    case (Res =:= nil orelse Res =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_single_ret_loop(al_cdr(Res), Seen, Tables)
                                                                    end;
                                                                    false -> case (Hn =:= "case") of
                                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                            true -> nil;
                                                                            false ->
                                                                                Res_1 = xa_o2_mv_push_case(al_cdr(Args), nil, Curfn, 0, Shad, Rem),
                                                                                case (Res_1 =:= nil orelse Res_1 =:= []) of
                                                                                    true -> nil;
                                                                                    false -> xa_o2_single_ret_loop(al_cdr(Res_1), Seen, Tables)
                                                                                end
                                                                        end;
                                                                        false -> case (Hn =:= "->>") of
                                                                            true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                                true -> nil;
                                                                                false -> case al_null(al_cdr(Args)) of
                                                                                    true -> xa_o2_single_ret_loop(al_cons([al_car(Args), Curfn, 0, Shad], Rem), Seen, Tables);
                                                                                    false -> Ls = xa_o2_mv_last_expr(al_cdr(Args)),
                                                                                    case is_atom(Ls) of
                                                                                        true -> Lhn = al_str(Ls),
                                                                                        case ((not al_null(xa_sb_has_p(Lhn, Shad))) orelse
                                                                                            (al_truthy(xa_o2_single_ret_opaque_p(Lhn)) andalso al_null(xa_sb_has_p(Lhn, al_car(Tables))))) of
                                                                                            true -> nil;
                                                                                            false -> xa_o2_single_ret_call_target(Lhn, nil, 0, Rem, Seen, Tables)
                                                                                        end;
                                                                                        false -> case ((is_list(Ls) andalso Ls =/= []) andalso is_atom(al_car(Ls))) of
                                                                                            true -> Lhn_1 = al_str(al_car(Ls)),
                                                                                            case ((not al_null(xa_sb_has_p(Lhn_1, Shad))) orelse
                                                                                                (al_truthy(xa_o2_single_ret_opaque_p(Lhn_1)) andalso
                                                                                                    al_null(xa_sb_has_p(Lhn_1, al_car(Tables))))) of
                                                                                                true -> nil;
                                                                                                false -> xa_o2_single_ret_call_target(Lhn_1, nil, 0, Rem, Seen, Tables)
                                                                                            end;
                                                                                            false -> nil
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end;
                                                                            false -> xa_o2_single_ret_call(Hn, Args, Rem, Seen, Tables)
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Proves a direct call can replace its primary value with a scalar temporary without losing secondary values.
xa_o2_function_single_ret_p(Callee, Funs, Globs, Retcnts) ->
    Declared = xa_sb_get_val(Callee, Retcnts),
    Frec = xa_sb_get_val(Callee, Funs),
    case (Declared =:= 1) of
        true -> true;
        false -> case (not (Declared =:= nil orelse Declared =:= [])) of
            true -> nil;
            false -> case ((Frec =:= nil orelse Frec =:= []) orelse al_null(al_pairp(al_nth(3, Frec)))) of
                true -> nil;
                false -> xa_o2_single_ret_loop(
                    [[xa_o2_mv_last_expr(al_nth(3, Frec)), Callee, 0, xa_sym_set_add_list(al_nth(2, Frec), nil)]],
                    xa_avl_put(Callee, true, nil),
                    [Funs, Globs, Retcnts]
                )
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

