% [Alien pure view (erlang) | 821 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_emit_seq/2, xa_emit_prof_exit_in/2, xa_clear_mv_if2/2, xa_cg_emit_type_guard/6, xa_cg_scalar_return_p/2, xa_cg_tail_guard_code/2, xa_cg_callee_covers_retguard_p/3, xa_cg_call_tail_mode/4, xa_finish_tail/3, xa_emit_load_loc/3, xa_emit_read_var/3, xa_emit_store_loc/3, xa_glob_lbl_of/3, xa_cg_quote_into/3, xa_cg_quote/4, xa_cg_var_into/4, xa_cg_arity_guard_fn/4, xa_cg_arity_guard_bi/4, xa_cg_cap_guard/3, xa_cg_var_fun_into/4, xa_cg_var_builtin_into/3, xa_cg_var/4, xa_atom_p/1, xa_atom_in_p/2, xa_all_atoms_in_p/2, xa_emit_atom_into/4, xa_cg_reg_atom/2, xa_cg_callee_saved_p/1, xa_cg_atom_pure_p/2, xa_cg_pair_args/4, xa_env_has_xmm_p/1, xa_o2_typed_i64vecref_p/3, xa_o2_typed_pvecref_p/5, xa_cg_fx_tree_loop/4, xa_cg_fx_tree_p/3, xa_cg_pick_alu_treg/1, xa_cg_r10_free_loop/4, xa_cg_r10_free_e2_p/3, xa_cg_expr_fx/3, xa_cg_pair_args_fx/4, xa_cg_pair_args_alu_fx/4, xa_cg_pair_args_alu/4, xa_cg_pair_args_atom/4, xa_cg_pair_args_bothatom/4, xa_cg_arena_depth/1, xa_uq_fix_extend/4, xa_uq_shadow_fix1/2, xa_uq_shadow_fix_vars/2, xa_cg_unique_base/2, xa_cg_fresh_prod_base/2, xa_cg_chain_upd_idx/2, xa_cg_unique_expr_base/3, xa_cg_fbip_put_lbl/1, xa_cg_fbip_3arg_lbl/4, xa_arena_last_form/1, xa_arena_mv_join/2, xa_arena_mv_kind_loop/2, xa_arena_exit_kind/2, xa_cg_with_arena/4, xa_cg_arena_clear_slots/3, xa_cg_arena_clear_regs/2, xa_cg_expr/4, xa_cg_seq/4, xa_cg_if/4, xa_cg_if_full/6, xa_ctx_with_fix/2, xa_narrow_pred_type/1, xa_bce_var_stamp/2, xa_bce_stamp_ok_p/3, xa_bce_len_builtin_p/1, xa_bce_len_arg/3, xa_bce_add_ge0/3, xa_bce_add_ltlen/4, xa_bce_add_ltvar/4, xa_bce_stamp_eq_p/2, xa_bce_add_minlen/4, xa_bce_minlen_for_n_loop/5, xa_bce_add_geconst/4, xa_bce_apply_n_geconst/5, xa_bce_add_le_pair/6, xa_bce_add_leneq/5, xa_bce_add_lelen/5, xa_bce_add_ltconst/4, xa_bce_copy_lelen_loop/6, xa_bce_off_plus_k/3, xa_bce_add_offltlen/6, xa_bce_add_offltvar/6, xa_bce_rhs_len_minus_k/4, xa_bce_cmp_op/2, xa_bce_apply_lt/5, xa_bce_apply_le/5, xa_bce_apply_eq/5, xa_bce_apply_cmp/6, xa_bce_push_list/3, xa_bce_add_nonnil/3, xa_bce_nonnil_p/2, xa_bce_add_bvec/3, xa_bce_bvec_p/3, xa_narrow_carcdr_p/1, xa_narrow_uncond_unary_p/1, xa_narrow_uncond_bin_p/1, xa_narrow_must_carcdr_loop/4, xa_narrow_fix_loop/4, xa_narrow_ctx_for_test/3, xa_narrow_ctx_for_false/3, xa_bce_name_in_bnds_p/2, xa_bce_name_in_pairs_p/2, xa_bce_add_bnd_read_pair/3, xa_bce_inherit_off_loop/7, xa_bce_add_bnd_chk/8, xa_bce_add_bnd/7, xa_bce_narrow_let_loop/6, xa_bce_narrow_let/5, xa_bce_ge0_p/3, xa_bce_n_has_v_loop/4, xa_bce_n_has_any_len_p/3, xa_bce_var_bounded_loop/4, xa_bce_var_bounded_p/3, xa_bce_ltvar_matches_v_loop/5, xa_bce_off_inbounds_loop/6, xa_bce_inbounds_p/4, xa_cg_vecp_split_scan/4, xa_cg_if_vecp_split_var/4, xa_cg_if_vecp_split/7, xa_cg_if_branch/6, xa_cg_if_cmov_imm/8, xa_cg_if_cmov_imm_finish/7, xa_cg_if_cmov_pair/8, xa_cg_if_cmov_tagp/7, xa_cg_if_cmov_tagp_finish/6, xa_cg_if_cmov_eq/7, xa_cg_if_cmov_fxcmp/9, xa_cg_if_cmov_cmp/9, xa_cg_if_atom_sym/6, xa_cg_if_atom_try/6, xa_cg_if_tail_alt/4, xa_type_last_expr/1, xa_expr_type_bind_let/5, xa_expr_type_bind_letstar/3, xa_expr_type_qval/1, xa_expr_type_vec_fields_ok/6, xa_expr_type_vec/3, xa_expr_type_vecset_ret/4, xa_expr_type_vecset/3, xa_expr_type_vecref/4, xa_expr_type_at/3, xa_expr_type_put/3, xa_expr_type_int/3, xa_all_f64_p/3, xa_expr_type_poly/5, xa_raw_f64_struct_type/3, xa_expr_type_call/4, xa_expr_type_if/3, xa_expr_type_cond_loop/4, xa_expr_type_cond/3, xa_expr_type/3, xa_expr_fixnum_builtin_p/5, xa_expr_fixnum_p/3, xa_expr_fixnum_qval_p/1, xa_expr_fixnum_divmod_p/3, xa_fix_flag/5, xa_o2_reg_bit/1, xa_int_in_list_p/2, xa_o2_live_reg_mask/4, xa_o2_add_dead_regs/4, xa_o2_reclaim_tail_regs_mask/4, xa_o2_reclaim_tail_regs/3, xa_o2_acc_reg_mask/2, xa_bnds_rhss/2, xa_ctx_with_freeregs/2, xa_ctx_with_env/2, xa_all_eq_f64_p/1, xa_raw_f64_struct_p/2, xa_all_eq_i64_p/1, xa_raw_i64_struct_p/2, xa_raw_struct_p/2, xa_adt_type_p/2, xa_boxed_vec_type_p/2, xa_env_uses_reg_p/2, xa_loc_eq_p/2, xa_o2_pick_scratch_reg/1, xa_o2_nonneg_fixlit_p/1, xa_o2_cf_wrap_nontail/2, xa_o2_cf2_push_nontail/3, xa_o2_cf2_push_seq/4, xa_o2_cf2_push_bnds/3, xa_o2_cf2_letstar_step/4, xa_o2_cf2_cond_loop/4, xa_o2_cf2_case_loop/4, xa_o2_cf2_builtin/8, xa_bnds_any_boxed_p/2, xa_acc_any_boxed_p/2, xa_o2_cf_ext_loop/5, xa_o2_cf_loop_ext_regs/4, xa_o2_cf_push_list/3, xa_o2_cf_push_bnds/3, xa_o2_cf_letstar_step/4, xa_o2_cf_cond_loop/3, xa_o2_cf_case_datums_p/1, xa_o2_cf_case_loop/3, xa_o2_cf_fxop_p/2, xa_o2_cf_pred_p/1, xa_o2_cf_push_fxargs/5, xa_o2_cf_builtin_p/6, xa_o2_callfree_loop/2, xa_o2_callfree_exprs_p/3, xa_env_add_acc_sibs/3, xa_env_add_bnd_sibs/3, xa_pick_free_scratch_pair/3, xa_cg_let_scratch_res/9, xa_cg_let_scratch_ok_p/9, xa_cg_let_pick_scratch/9, xa_cg_let_eval/8, xa_ctx_reserve_reg/2, xa_cg_let_eval_scratch/12, xa_cg_let_eval_reclaim/9, xa_cg_let_eval_reg/12, xa_cg_let_eval_reg_atom/13, xa_cg_let_bind/3, xa_cg_let_bind_direct/6, xa_cg_let/4, xa_o2_reg_live_in_env_p/4, xa_o2_scratch_reg_free_p/5, xa_pick_free_scratch_pair_dead/6, xa_cg_letstar_live_to_body_p/3, xa_cg_letstar_live_prefix_loop/4, xa_cg_atomic_call_rhs_p/3, xa_list_init_last/2, xa_cg_letstar_scratch_res/8, xa_cg_letstar_scratch_ok_p/8, xa_cg_letstar_pick_scratch/10, xa_cg_letstar_loop/7, xa_cg_letstar_scratch/11, xa_cg_letstar_reclaim/8, xa_cg_letstar_reg/11, xa_cg_letstar_reg_atom/11, xa_cg_letstar/4, xa_cg_and/4, xa_cg_and_tail_end/3, xa_cg_and_loop/5, xa_cg_or/4, xa_cg_or_loop/5, xa_cg_cond/4, xa_cg_kw_free_p/3, xa_cg_cond_loop/5, xa_cg_cond_vecp_split/9, xa_cg_cond_fused/8, xa_cg_cond_tclause/4, xa_cg_cond_body/4, xa_cg_cond_jmpdone/3, xa_cg_setq/4, xa_cg_emit_sandbox_fuel/1, xa_cg_while/4, xa_cg_catch/4, xa_catch_sub_tail/1, xa_cg_catch_finish/3, xa_cg_returnval/3, xa_cg_returnval_nil_in/2, xa_make_fvar_specs/3, xa_cg_lambda/4, xa_cg_fill_cloenv/4, xa_cg_vec/4, xa_cg_call/5, xa_cg_bi_alias_call/5, xa_cg_charstr/4, xa_cg_eval_args_to_slots/4, xa_cg_eval_args_rev_slots/4, xa_arg_reg/1, xa_cg_load_call_regs_from/4, xa_cg_store_extra_args_from/4, xa_cg_setup_extra_args_from/3, xa_cg_self_move_direct/4, xa_self_unchanged_p/4, xa_self_collect_changed/5, xa_emit_store_loc_cold/3, xa_fbip_cdr_self_p/4, xa_fbip_cons_cdr_match/5, xa_cg_self_store_fbip/4, xa_o2_vlin_put_rtlbl/3, xa_o2_vlin_match/5, xa_o2_mlin_match/5, xa_o2_lin_match_any/5, xa_cg_self_store_vlin/4, xa_cg_self_store_param/5, xa_self_claim_param_reg/2, xa_cg_self_store_expr/4, xa_parlocs_has_kind3_p/1, xa_self_split_k3/3, xa_self_k3_all_unboxable_p/4, xa_cg_self_k3_eval_xmm/4, xa_cg_self_k3_copy_xmm/3, xa_self_collect_guards/7, xa_cg_emit_self_loc_guard/3, xa_cg_emit_self_guards/2, xa_cg_self_pop_k3_or_gpr/2, xa_cg_self_move_k3_or_gpr/4, xa_cg_self_tco_k3_fallback/4, xa_cg_self_tco_k3/4, xa_cg_self_tco_gpr_body/3, xa_cg_self_tco_smart/3, xa_cg_self_tco1_body/3, xa_env_vars_at_loc/5, xa_expr_uses_any_var_p/2, xa_expr_conflicts_loc_p/4, xa_cg_self_tco2_body/4, xa_cg_self_tco2_seq_body/8, xa_self_extract_args/2, xa_self_extract_locs/2, xa_self_items_conflict_loc_p/4, xa_self_pick_peel/4, xa_cg_self_tco_multi_body/3, xa_cg_self_push_args/3, xa_cg_self_pop_locs/2, xa_o2_all_type_p/4, xa_o2_len_safe_type_p/2, xa_o2_spill_fx_op_p/2, xa_o2_spill_num_op_p/2, xa_o2_spill_f64_op_p/2, xa_o2_spill_pred_op_p/2, xa_o2_spill_safe_op_p/5, xa_o2_spill_safe_loop/2, xa_o2_spill_safe_exprs_p/3, xa_o2_spill_safe_expr_p/3, xa_o2_truly_pure_exprs_p/3, xa_o2_truly_pure_expr_p/3, xa_vlin_is_last_chg_p/2, xa_vlin_args_pure_p/4, xa_vlin_spill_reorder_ok_p/4, xa_self_split_vlin/5, xa_self_has_vlin_or_mlin_p/3, xa_self_vp_conflicts_after_p/3, xa_cg_self_eval_chg_to_slots/5, xa_cg_self_tco_spill_std/5, xa_cg_self_tco_spill_body/3, xa_emit_tail_guard_jmp_to/3, xa_cg_defun_finish/4, xa_cg_defun_call1/5, xa_cg_atom_reads_reg_p/3, xa_cg_atom_call_safe_p/2, xa_cg_find_nonatom_idx/4, xa_cg_leading_call_safe_p/4, xa_cg_load_fast_atoms/5, xa_cg_defun_call_fast/6, xa_cg_inline_eval_args/6, xa_cg_inline_arg_sym/8, xa_cg_inline_arg_expr/8, xa_cg_inline_arg_reg/10, xa_cg_inline_arg_reg_atom/11, xa_inline_fix_env/6, xa_cg_inline_call_expr/6, xa_cg_inline_call_branch/7, xa_cg_defun_call/6, xa_ptypes_has_guard_p/1, xa_trace_active_p/1, xa_nil_lit_p/2, xa_arg_typed_match_p/5, xa_args_unchecked_ok_p/5, xa_inline_args_typed_ok_p/4, xa_call_u_lbl/6, xa_cg_defun_try_inline/7, xa_f64abi_count_parts/3, xa_f64abi_call_args_unbox_ok_p/5, xa_cg_save_xmms_loop/3, xa_cg_rest_xmms_loop/3, xa_cg_load_f64_rsp_loop/4, xa_cg_load_gpr_rbp_loop/4, xa_cg_f64abi_eval_call_args/8, xa_cg_f64abi_call_emit/9, xa_cg_defun_call_direct/7, xa_cg_defun_call0/5, xa_emit_tail_jmp_to/2, xa_cg_indirect_call/5, xa_cg_indirect_tail/5, xa_cg_ind_tail_extra/3, xa_cg_ind_tail_xloop/4, xa_cg_ind_tail_regs/4, xa_eq_only_sym_lit_p/2, xa_eq_only_lit_p/2, xa_eq_only_qval_p/1, xa_small_eq_imm/2, xa_small_eq_qimm/1, xa_pow2_exp_loop/2, xa_pow2_exp/1, xa_inv_cc/1, xa_pick_cc/2, xa_unshadowed_builtin_p/3, xa_cg_branch/5, xa_cg_branch_f64_cmp/8, xa_cg_branch_user_or_fallback/7, xa_cg_branch_flip/5, xa_cg_branch_const/5, xa_cg_branch_sym/5, xa_cg_branch_fallback/5, xa_cg_branch_and/5, xa_cg_branch_and_false_loop/4, xa_cg_branch_and_true_loop/5, xa_cg_branch_or/5, xa_cg_branch_or_true_loop/4, xa_cg_branch_or_false_loop/5, xa_cg_branch_tagp/6, xa_cg_branch_nump_on/5, xa_cg_branch_nump_true_to/3, xa_cg_branch_eq/6, xa_cg_branch_eq_imm/6, xa_cg_branch_equal/6, xa_cg_branch_eq_str0/5, xa_cg_branch_eq_str0_false_to/3, xa_cg_branch_eq_cstr/6, xa_cg_branch_eq_cstr_true_with/5, xa_cg_branch_eq_ch1/6, xa_cg_branch_eq_ch1_false_against/4, xa_cmp_callee/1, xa_cg_branch_cmp/7, xa_cg_branch_cmp_fast/6, xa_cg_branch_cmp_imm/6, xa_cg_branch_cmp_imm_fast/6, xa_f64_left_fold/3, xa_cg_f64_arith_fold/5, xa_cg_poly_len/5, xa_cg_poly_at/4, xa_cg_poly_put/4, xa_cg_poly_str/5, xa_cg_poly_sym/5, xa_cg_poly_int/5, xa_cg_builtin_poly_f64/6, xa_cg_builtin_poly/6, xa_cg_builtin/6, xa_cg_builtin_checked/7, xa_cg_inline_map_get_has/5, xa_cg_inline_veclen_on/4, xa_cg_inline_i64veclen_on/4, xa_cg_i64vec_tag5_chk/4, xa_cg_inline_pveclen_on/7, xa_cg_pvec_tag5_chk/5, xa_cg_inline_pvecref_body_o2/7, xa_cg_inline_pvecref_over/8, xa_cg_inline_i64vecref_body_o2/7, xa_cg_inline_i64vecref_fx_over/4, xa_cg_inline_i64vecref_over/4, xa_f64_safe_fixexpr_loop/3, xa_f64_safe_fixexpr_p/3, xa_f64_struct_vecref_p/4, xa_f64_struct_acc_idx/4, xa_f64_unboxable_op_p/6, xa_f64_unboxable_p/4, xa_pnames_find_idx/3, xa_env_count_name/3, xa_verified_raw_struct_param_p/5, xa_cg_raw_verified_ref/6, xa_cg_f64_load_raw_field/5, xa_cg_f64_unboxed_op/5, xa_cg_f64_unboxed/4, xa_cg_f64_vecref_unboxed/5, xa_cg_f64_box_xmm0/1, xa_f64_builtin_name_p/1, xa_cg_f64_cmp_val/6, xa_cg_f64_builtin/7, xa_cg_apply_spread_args/2, xa_cg_apply_direct_fn_p/3, xa_cg_apply_builtin_over/4, xa_cg_apply_tail/5, xa_cg_fixed0/4, xa_cg_fixed1/5, xa_cg_fixed1_atom/5, xa_cg_fixed2/5, xa_cg_atom_pure_local_p/2, xa_cg_load3_args/5, xa_cg_inline_fbip_i64vecset/6, xa_cg_fixed3/5, xa_cg_fixed4/5, xa_cg_fixed4_atoms/8, xa_cg_variadic_builtin/5, xa_cg_variadic0/4, xa_cg_carcdr_step/3, xa_cg_carcdr_step_nonnil/3, xa_cg_inline_carcdr/6, xa_cg_inline_carcdr2/8, xa_cg_try_inline_nth_over/4, xa_cg_nth_cdr_steps/3, xa_cg_inline_nth/5, xa_emit_bool_cmov/2, xa_emit_bool_cmov_cold/2, xa_cg_inline_null_on/4, xa_static_type_kind/2, xa_static_tagp_fold/4, xa_static_nump_fold/3, xa_static_tag5p_fold/4, xa_cg_emit_static_bool/4, xa_cg_inline_tagp/5, xa_cg_inline_nump_on/4, xa_cg_str_tag_chk_rax/2, xa_cg_str_tag_chk_rdi/2, xa_cg_cat1/4, xa_cg_inline_strlen_on/4, xa_cg_rax_str_chk/3, xa_cg_inline_charcode_on/4, xa_cg_inline_sref_over/4, xa_o2_cons_call_p/3, xa_cg_cons2_batch/7, xa_cg_inline_cons_over/4, xa_all_atoms_p/1, xa_cg_batch_list_fill/4, xa_cg_batch_list_last_at/2, xa_cg_inline_list_batch/5, xa_cg_inline_list/4, xa_cg_list_cons_loop_from/3, xa_cg_vec_alloc_bump/3, xa_cg_vec_fill_atoms/4, xa_cg_vec_fill_slots/5, xa_cg_inline_vec/5, xa_raw_f64_all_unboxable_p/4, xa_cg_raw_f64_eval_xmm/4, xa_cg_raw_struct_alloc/4, xa_cg_raw_f64_struct_alloc/3, xa_cg_raw_f64_store_xmm/3, xa_cg_raw_f64_store_slots/4, xa_cg_raw_f64_struct/4, xa_cg_emit_raw_vec_chk/4, xa_cg_emit_raw_vecref_cold/4, xa_cg_raw_checked_ref/5, xa_cg_raw_f64_ref/4, xa_cg_raw_i64_unbox_rax/3, xa_cg_raw_i64_store_atoms/4, xa_cg_raw_i64_store_slots/5, xa_cg_raw_i64_struct/4, xa_cg_raw_i64_box_rax/2, xa_cg_raw_i64_ref/4, xa_cg_inline_eq_over/4, xa_cg_inline_eq_imm/5, xa_cg_inline_equal_over/4, xa_cg_inline_cmp/5, xa_cg_inline_cmp_fast/6, xa_cg_inline_cmp_imm/6, xa_cg_inline_cmp_imm_fast/6, xa_small_fix_imm_p/1, xa_bit_len_loop/2, xa_pow2_n_loop/2, xa_cg_arith_divmod/6, xa_cg_fold_divmod/6, xa_cg_divmod_pow2/7, xa_cg_divmod_pow2_fast/7, xa_cg_divmod_pow2_body/4, xa_cg_div_pow2_body/2, xa_cg_mod_pow2_mask/2, xa_cg_divmod_posconst/6, xa_cg_divmod_posconst_fast/6, xa_cg_opt_sar_rdx/2, xa_cg_divmod_posconst_body/3, xa_cg_magic_mod_tail_by/2, xa_cg_magic_div_tail_by/2, xa_cg_divmod_finish_cold/5, xa_cg_num1_checked/4, xa_cg_arith_add/4, xa_cg_add2/5, xa_cg_fold_const/4, xa_cg_arith_sub/4, xa_cg_sub2/5, xa_cg_arith_mul/4, xa_mul_const_ok_p/1, xa_cg_mul2/5, xa_cg_mul2_fast_on/5, xa_cg_mul_const_on/5, xa_cg_mul_const_fast_on/5, xa_cg_mul_const_body/3, xa_cg_addsub_imm/7, xa_cg_addsub_imm_fast/7, xa_cg_binfix/7, xa_cg_binfix_fast/7, xa_mv_root_off/1, xa_cg_values_finish/4, xa_cg_values_finish_mv/3, xa_cg_values_finish_tail/3, xa_cg_values_finish_leaf/3, xa_cg_values_load_regs_from/4, xa_cg_values_load_extra_from/5, xa_cg_values/4, xa_cg_values2_atom/5, xa_cg_values1/4, xa_cg_mvlet_val_reg/1, xa_cg_mvlet_load_into/3, xa_cg_mvlet_store_one/3, xa_cg_mvlet_exact_src/1, xa_cg_mvlet_emit_slot/4, xa_cg_mvlet_emit_reg/4, xa_cg_mvlet_store_loop/6, xa_cg_mvlet_store_reg/9, xa_cg_mvlet_finish/10, xa_cg_mvlet_exact/6, xa_cg_mvlet_tls/6, xa_cg_mvlet/4, xa_case_norm_datums/1, xa_case_dense_add_keys/3, xa_case_scan_dense/5, xa_case_emit_jtbl_data/6, xa_case_emit_arms/6, xa_cg_case_sub_min/2, xa_cg_case_jtbl/9, xa_cg_case_def_body/4, xa_cg_case_cmp_one/5, xa_cg_case_cmp_imm/4, xa_cg_case_cmp_eqreg/3, xa_cg_case_cmp_list/5, xa_cg_case_chain_loop/6, xa_symcase_add_keys/3, xa_case_scan_sym/5, xa_symcase_byte_at/2, xa_symcase_key/3, xa_symcase_cands_loop/3, xa_symcase_clamp_cands_loop/3, xa_symcase_find_sels3/4, xa_symcase_take/3, xa_symcase_pair_keys/5, xa_symcase_find_sels2/4, xa_symcase_find_sels1/3, xa_symcase_key3/4, xa_symcase_pair_keys3/6, xa_symcase_find_sels/3, xa_symcase_next_pow2/2, xa_symcase_try_slots/5, xa_symcase_try_shifts/4, xa_symcase_try_mults/4, xa_symcase_try_ms/4, xa_symcase_solve/4, xa_symcase_intern_all/3, xa_symcase_emit_load_byte/2, xa_symcase_emit_key_build/4, xa_symcase_emit_symtbl/5, xa_symcase_emit_jtbl/6, xa_cg_case_symjtbl/10, xa_cg_case_try_sym/5, xa_cg_case/4, xa_cg_case_empty/4, xa_cg_branch_tag5p/6, xa_cg_branch_tag5p_false/4, xa_cg_inline_tag5p/5, xa_cg_inline_tag5len/6, xa_cg_inline_tag5len_off/7, xa_cg_vecref_idx_tag/3, xa_cg_vecref_tag5_chk_ex/5, xa_cg_vecref_tag5_chk/4, xa_cg_inline_vecref_over/4, xa_cg_inline_vecref_const/5, xa_cg_cca_str_chk/3, xa_cg_cca_idx_chk/3, xa_cg_inline_cca_over/4, xa_cg_inline_bytes_skip_ws_over/4, xa_cg_inline_bytes_at_body/9, xa_cg_inline_bytes_at_over/6, xa_cg_sliceref_tag_chk/2, xa_cg_sliceref_idx_chk/2, xa_cg_sliceref_neg_adj/2, xa_cg_inline_sliceref_over/4, xa_cg_chk_fix_reg/3, xa_cg_chk_fix2/3, xa_cg_chk_fix_alu/3, xa_cg_branch_fx_cmp/7, xa_cg_inline_fxcmp/5, xa_cg_inline_fxneg_on/4, xa_cg_inline_fxbin_alu/7, xa_cg_inline_fxaddsub/7, xa_cg_inline_fx_riop/6, xa_cg_inline_fxbit/7, xa_cg_inline_fxmul_on/5, xa_cg_inline_fxmul_const_on/5, xa_cg_inline_fxdivmod/6, xa_cg_inline_fxshl_on/5, xa_cg_inline_fxshl_const_on/5, xa_cg_inline_fxshr_on/5, xa_cg_inline_fxshr_const_on/5, xa_cg_inline_fxshr_fast/4, xa_licm_in_set_p/2, xa_licm_inv_init/4, xa_licm_drop_self_args/4, xa_licm_inv_loop/6, xa_licm_inv_params/5, xa_licm_safe_fix_loop/5, xa_licm_verified_f64_acc_p/6, xa_licm_trapfree_loop/5, xa_licm_hoistable_p/5, xa_licm_cand_has_p/2, xa_licm_inv_param_p/4, xa_licm_gpr_fix_loop/5, xa_licm_gpr_len_ok_p/7, xa_licm_gpr_acc_idx/4, xa_licm_gpr_struct_ref_ok_p/6, xa_licm_arg_inv_or_lit_p/4, xa_licm_args_inv_or_lit_p/4, xa_licm_fixnum_lit_p/1, xa_licm_verified_fixnum_arg_p/3, xa_licm_qval_matches_ptype_p/2, xa_licm_local_type_matches_p/3, xa_licm_arg_matches_ptype_p/5, xa_licm_call_args_match_ptypes_p/5, xa_licm_pure_call_type/8, xa_licm_gpr_cand_type/7, xa_licm_push_seq_rev/3, xa_licm_push_seq/3, xa_licm_let_rhss_rev/2, xa_licm_letstar_rev/3, xa_licm_push_pairs/2, xa_licm_push_case_rev/3, xa_licm_push_cond_rev/3, xa_licm_push_form/4, xa_licm_collect_loop/9, xa_licm_collect_cands/4, xa_licm_all_syms_unshad_loop/2, xa_str_is_licm_p/1, xa_str_list_mentions_licm_p/1, xa_expr_mentions_licm_loop/1, xa_expr_mentions_licm_p/1, xa_licm_find_cand/4, xa_licm_subst_list/4, xa_licm_subst_clauses/4, xa_licm_subst_let/5, xa_licm_subst_cond/5, xa_licm_subst_eval/4, xa_licm_subst_cont/3, xa_licm_subst_seq/2, xa_licm_assign_locs/4, xa_licm_extract_exprs/2, xa_licm_emit_preheader/4, xa_licm_bind_ctx/4, xa_o2_unroll_step_dir/4, xa_o2_unroll_cmp_dir/6, xa_o2_unroll_flip_op/1, xa_o2_unroll_param_loc/2, xa_o2_unroll_lim_ok/4, xa_o2_unroll_match_self/4, xa_o2_unroll_try_orient/7, xa_o2_unroll_all_regs_p/1, xa_o2_unroll_other_chg/3, xa_o2_unroll_gpr_op_ok_p/5, xa_o2_unroll_safe_gpr_loop/2, xa_o2_unroll_safe_f64_loop/3, xa_o2_unroll_safe_expr_p/4, xa_o2_unroll_all_safe_p/3, xa_o2_unroll_other_use_i_p/2, xa_o2_unroll_pick_limreg/1, xa_o2_unroll_drop_reg/3, xa_o2_tight_sse_op/5, xa_o2_tight_xmm_collect/5, xa_cg_tight_xmm_chain_emit/4, xa_cg_tight_direct_gpr/3, xa_cg_tight_one_step/4, xa_cg_tight_repeat_step/8, xa_cg_tight_4steps/7, xa_cg_tight_cmp_jcc/6, xa_cg_tight_entry_guard/6, xa_cg_tight_preheader/7, xa_cg_tight_4back/6, xa_cg_tight_emit_loop/10, xa_o2_unroll_analyze/5, xa_o2_tight_push_list/3, xa_o2_tight_push_bnds/3, xa_o2_tight_push_cond/3, xa_o2_tight_push_case/3, xa_o2_tight_max_lets_loop/2, xa_o2_tight_max_lets/1, xa_cg_tight_tco_emit_if_ok/8, xa_cg_tight_tco_try/3, xa_cg_tight_tco_seq/4, xa_f64abi_emit_load_slot/3, xa_f64abi_emit_store_slot/3, xa_f64abi_emit_load_xmm/3, xa_f64abi_emit_store_xmm/3, xa_f64abi_ctx_retlbl/1, xa_f64abi_ctx_thunks/1, xa_f64abi_ctx_add_thunk/3, xa_f64abi_ctx_merge/2, xa_f64abi_ctx_merge_open/2, xa_f64abi_finish_ret/3, xa_f64abi_atom_ok_p/2, xa_f64abi_pair_args/4, xa_f64abi_fixed1/4, xa_f64abi_fixed2/5, xa_f64abi_fixed3/6, xa_f64abi_all_f64_p/3, xa_f64abi_rt_let_extend/5, xa_f64abi_rt_cond_f64_p/3, xa_f64abi_rt_is_f64_p/3, xa_f64abi_has_call_loop/3, xa_cg_f64abi_alloc_locs/3, xa_cg_f64abi_in_eval_args/6, xa_cg_f64abi_load_xmm_list/3, xa_cg_f64abi_load_gpr_list/3, xa_cg_f64abi_save_xmms/3, xa_cg_f64abi_rest_xmms/3, xa_cg_f64abi_call_other/6, xa_cg_f64abi_self_eval_chg/4, xa_cg_f64abi_self_copy_chg/4, xa_cg_f64abi_self_tco/3, xa_cg_f64abi_bind_let_eval/5, xa_cg_f64abi_bind_let_apply_loop/6, xa_cg_f64abi_bind_let_apply/5, xa_cg_f64abi_bind_letstar/3, xa_cg_f64abi_emit_f64_seq/5, xa_cg_f64abi_emit_f64_cond/5, xa_cg_f64abi_emit_f64_cond_loop/6, xa_cg_f64abi_vecref/5, xa_cg_f64abi_emit_f64_op/5, xa_cg_f64abi_emit_f64/5, xa_cg_f64abi_branch_and/5, xa_cg_f64abi_branch_and_false/4, xa_cg_f64abi_branch_and_true/5, xa_cg_f64abi_branch_or/5, xa_cg_f64abi_branch_or_true/4, xa_cg_f64abi_branch_or_false/5, xa_cg_f64abi_branch_f64cmp/7, xa_cg_f64abi_branch/5, xa_cg_f64abi_emit_gpr_seq/3, xa_cg_f64abi_emit_andor/4, xa_cg_f64abi_emit_andor_loop/5, xa_cg_f64abi_emit_gpr_cond/3, xa_cg_f64abi_emit_gpr_cond_loop/4, xa_cg_f64abi_gpr_pvecref/8, xa_cg_f64abi_emit_gpr_form/3, xa_cg_f64abi_emit_gpr/3, xa_f64abi_safe_fixed_bi_p/2, xa_cg_f64abi_emit_gpr_bi/5, xa_cg_f64abi_seq/4, xa_cg_f64abi_fn/4]).
-export_type([xa_comp_expr_reg_list/0, xa_comp_expr_str_list/0, xa_comp_expr_pair_list/2]).

%% Expression-codegen type aliases (Wave 1+2 parameterized containers).
-type xa_comp_expr_reg_list() :: list(integer()).

-type xa_comp_expr_str_list() :: list(string()).

-type xa_comp_expr_pair_list(A, B) :: list({A, B}).

%% Discovered pure macro (via alien-fmt --discover-macros)
%% Convenience macro that rewinds the slot cursor on the context returned in the car of a codegen result pair.
% @macro
xa_ctx_restore_car(Saved, Res) ->
    ['xa-ctx-restore-slot', Saved, [car, Res]].

%% Append a single encoded IR instruction into the current compilation module's code buffer.
xa_emit_seq(Mod, Ins) ->
    xa_cmod_emit(Ins, Mod).

%% Emit RDTSC function-exit cycle accounting before a non-leaf return when profiling instrumentation is enabled.
xa_emit_prof_exit_in(Ctx, Mod) ->
    case al_null(xa_cmod_xcmprof(Mod)) of
        true -> Mod;
        false ->
            Fn = xa_fnctx_xfcfn(Ctx),
            case (al_len(Fn) =:= 0) of
                true -> Mod;
                false ->
                    Frec = xa_sb_get_val(Fn, xa_cmod_xcmfuns(Mod)),
                    case (Frec =:= nil orelse Frec =:= []) of
                        true -> Mod;
                        false ->
                            Fid = al_car(Frec),
                            Tlbl = xa_cat3("xpc_", al_str(Fid), "_t"),
                            xa_emit(Mod, mov_rr(11, 0), mov_rm(10, 4, 0), mov_mr(4, 0, 2), rdtsc(), shl_ri(2, 32), or_rr(0, 2), sub_rr(0, 10), mov_rrip(10, Tlbl), add_rr(10, 0), mov_ripr(Tlbl, 10), mov_rm(2, 4, 0), mov_rr(0, 11))
                    end
            end
    end.

%% Zero the thread-local multi-value frame marker (gs:[224]) when a single-value expression sits in mv-let tail mode.
xa_clear_mv_if2(Intail, Mod) ->
    case (not (Intail =:= 2)) of
        true -> Mod;
        false ->
            M1 = xa_emit(Mod, mov_ri(11, 0)),
            xa_emit(M1, mov_gsr(224, 11))
    end.

%% Emit a runtime type guard check against a register, bypassing untyped or boolean annotations.
xa_cg_emit_type_guard(Pt, Reg, Scr, Scr2, Allowbig, Mod) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> Mod;
        false ->
            Lp = xa_cmod_label(".Ltg", Mod),
            Lok = al_car(Lp),
            Mod1 = al_cdr(Lp),
            Nc = xa_emit_type_guard_core(Pt, Reg, Scr, Scr2, Lok, Allowbig, Mod1, xa_cmod_xcmcode(Mod1)),
            [Nc | al_cdr(Mod1)]
    end.

%% Check whether the current function is declared to return exactly one value (scalar return contract).
xa_cg_scalar_return_p(Ctx, Mod) ->
    (xa_cmod_declared_retcnt(xa_fnctx_xfcfn(Ctx), Mod) =:= 1).

%% Map legacy return-guard + scalar-return flag to rt_tail_guard descriptor code:
%% nil (plain tail jump), 0..16 (O(1)-stack trampoline), or 'unsupported (struct/ADT guard).
xa_cg_tail_guard_code(Rg, ScalarP) ->
    case (Rg =:= nil orelse Rg =:= []) of
        true -> case al_truthy(ScalarP) of
            true -> 0;
            false -> nil
        end;
        false -> case (Rg =:= 1) of
            true -> 1;
            false -> case (Rg =:= "f64") of
                true -> 2;
                false -> case (Rg =:= "str") of
                    true -> 3;
                    false -> case (Rg =:= "sym") of
                        true -> 4;
                        false -> case (Rg =:= "pair") of
                            true -> 5;
                            false -> case (Rg =:= "list") of
                                true -> 6;
                                false -> case (Rg =:= "vec") of
                                    true -> 7;
                                    false -> case (Rg =:= "map") of
                                        true -> 8;
                                        false -> case (Rg =:= "fn") of
                                            true -> 9;
                                            false -> case (Rg =:= "slice") of
                                                true -> 10;
                                                false -> case (Rg =:= "pid") of
                                                    true -> 11;
                                                    false -> case (Rg =:= "i64-vec") of
                                                        true -> 12;
                                                        false -> case (Rg =:= "f64-vec") of
                                                            true -> 13;
                                                            false -> case (Rg =:= "f32-vec") of
                                                                true -> 14;
                                                                false -> case (Rg =:= "i32-vec") of
                                                                    true -> 15;
                                                                    false -> case (Rg =:= "u8-vec") of
                                                                        true -> 16;
                                                                        false -> unsupported
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% True when a direct callee already enforces caller's return type guard `rg` itself.
xa_cg_callee_covers_retguard_p(Callee, Rg, Mod) ->
    case (Rg =:= nil orelse Rg =:= []) of
        true -> true;
        false ->
            Crt = xa_typ_fn_ret(Callee, Mod),
            case ((Crt =:= Rg) andalso (xa_cmod_declared_retcnt(Callee, Mod) =:= 1)) of
                true ->
                    case (Rg =:= 1) of
                        true ->
                            Frec = xa_sb_get_val(Callee, xa_cmod_xcmfuns(Mod)),
                            ((not (Frec =:= nil orelse Frec =:= [])) andalso al_null(xa_body_is_raw_i64_ref_p(al_nth(3, Frec))));
                        false -> true
                    end;
                false -> nil
            end
    end.

%% Classify a direct tail call as `'tail-jmp` (covered single-return) or `'scalar-tail` (needs truncation/guard).
xa_cg_call_tail_mode(Callee, Intail, Ctx, Mod) ->
    case (not (Intail =:= true)) of
        true -> Intail;
        false ->
            Rg = xa_cmod_retguard(Mod),
            NeedTrunc = case al_truthy(xa_cg_scalar_return_p(Ctx, Mod)) of true -> (not al_truthy(xa_o2_callee_single_ret_p(Callee, Mod))); false -> nil end,
            NeedRg = ((not (Rg =:= nil orelse Rg =:= [])) andalso (not al_truthy(xa_cg_callee_covers_retguard_p(Callee, Rg, Mod)))),
            case ((NeedTrunc =:= nil orelse NeedTrunc =:= []) andalso (NeedRg =:= nil orelse NeedRg =:= [])) of
                true -> 'tail-jmp';
                false -> 'scalar-tail'
            end
    end.

%% Finalize expression codegen in tail or mv-let mode by clearing MV state, checking return guards, and emitting epilogue/ret.
xa_finish_tail(Intail, Ctx, Mod) ->
    case (Intail =:= 2) of
        true -> xa_clear_mv_if2(2, Mod);
        false -> case al_null((Intail =:= true)) of
            true -> Mod;
            false -> Rg = xa_cmod_retguard(Mod),
            M0 = case al_truthy(xa_cg_scalar_return_p(Ctx, Mod)) of
                true -> xa_clear_mv_if2(2, Mod);
                false -> Mod
            end,
            Mg = case (Rg =:= nil orelse Rg =:= []) of
                true -> M0;
                false -> xa_cg_emit_type_guard(Rg, 0, 11, 10, nil, M0)
            end,
            case al_truthy(xa_fnctx_xfcleaf(Ctx)) of
                true -> xa_emit(Mg, ret());
                false ->
                    Mp = xa_emit_prof_exit_in(Ctx, Mg),
                    Nc = xa_rt_epi_onto(xa_cmod_xcmcode(Mp)),
                    xa_cmod_upd(Mp, ':code', Nc)
            end
        end
    end.

%% Load a lexical binding from its register, stack frame slot, raw-sp slot, or closure environment slot into a target register.
xa_emit_load_loc(Loc, Reg, Mod) ->
    Kind = al_car(Loc),
    Idx = al_nth(1, Loc),
    case (Kind =:= 0) of
        true -> xa_emit(Mod, mov_rr(Reg, Idx));
        false -> case (Kind =:= 1) of
            true -> xa_emit(Mod, mov_rm(Reg, 5, xa_slot_off(Idx)));
            false -> case (Kind =:= 4) of
                true -> xa_emit(Mod, mov_rm(Reg, 4, (Idx * 8)));
                false -> I8 = (Idx * 8),
                Off = (36 + I8),
                Mod2 = xa_emit(Mod, mov_rm(Reg, 5, -40)),
                xa_emit(Mod2, mov_rm(Reg, Reg, Off))
            end
        end
    end.

%% Read a lexical variable into a general-purpose register, boxing unboxed XMM f64 locals on the fly.
xa_emit_read_var(Loc, Reg, Mod) ->
    case (al_car(Loc) =:= 3) of
        true ->
            M1 = xa_emit(Mod, movsd_xx(0, al_nth(1, Loc))),
            M2 = xa_cg_f64_box_xmm0(M1),
            case (Reg =:= 0) of
                true -> M2;
                false -> xa_emit(M2, mov_rr(Reg, 0))
            end;
        false -> xa_emit_load_loc(Loc, Reg, Mod)
    end.

%% Store a register value into a mutable lexical binding's register, frame slot, or sp-relative slot.
xa_emit_store_loc(Loc, Reg, Mod) ->
    Kind = al_car(Loc),
    Idx = al_nth(1, Loc),
    case (Kind =:= 0) of
        true -> xa_emit(Mod, mov_rr(Idx, Reg));
        false -> case (Kind =:= 2) of
            true -> error("Compiler error: unboxed closure slot store");
            false -> case (Kind =:= 4) of
                true -> xa_emit(Mod, mov_mr(4, (Idx * 8), Reg));
                false -> xa_emit(Mod, mov_mr(5, xa_slot_off(Idx), Reg))
            end
        end
    end.

%% Resolve the data label for a top-level global variable slot in standalone or XAO mode.
xa_glob_lbl_of(Gid, Gname, Mod) ->
    case (al_len(xa_cmod_xcmobjpfx(Mod)) =:= 0) of
        true -> ("xg_" ++ al_str(Gid));
        false -> ("xg:" ++ Gname)
    end.

%% Materialize any quoted datum into a register, using immediate encodings for atoms and interned quote slots for aggregates.
xa_cg_quote_into(Qval, Reg, Mod) ->
    case (Qval =:= nil orelse Qval =:= []) of
        true -> xa_emit(Mod, mov_ri(Reg, 7));
        false -> case is_number(Qval) of
            true -> xa_cg_int_into(Qval, Reg, Mod);
            false -> case is_list(Qval) of
                true -> xa_cg_str_into(Qval, Reg, Mod);
                false -> case is_atom(Qval) of
                    true -> xa_cg_sym_lit_into(al_str(Qval), Reg, Mod);
                    false -> Pair = xa_cmod_add_quote(Qval, Mod),
                    Qid = al_car(Pair),
                    Mod2 = al_cdr(Pair),
                    Lbl = xa_obj_sym("xq_", Qid, Mod2),
                    xa_emit(Mod2, mov_rrip(Reg, Lbl))
                end
            end
        end
    end.

%% Compile a `(quote ...)` expression into rax and apply tail-position finalization.
xa_cg_quote(Qval, Intail, Ctx, Mod) ->
    _Th1 = Mod,
    _Th2 = xa_clear_mv_if2(Intail, _Th1),
    _Th3 = xa_cg_quote_into(Qval, 0, _Th2),
    _Th4 = xa_finish_tail(Intail, Ctx, _Th3),
    [Ctx | _Th4].

%% Load a variable reference into a target register, resolving locals, `__xa_b_` builtin aliases, `t`/`nil`, functions, and builtins.
xa_cg_var_into(Vname, Reg, Ctx, Mod) ->
    Loc = xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx)),
    case al_null((Loc =:= nil orelse Loc =:= [])) of
        true -> xa_emit_read_var(Loc, Reg, Mod);
        false -> case al_truthy(xa_bi_alias_p(Vname)) of
            true -> Bn = al_sub(Vname, 7, al_len(Vname)),
            Binfo = xa_builtin_info(Bn),
            case al_null((Binfo =:= nil orelse Binfo =:= [])) of
                true -> xa_cg_var_builtin_into(al_nth(2, Binfo), Reg, xa_cg_cap_guard(Bn, Ctx, Mod));
                false -> error(("Unbound variable: " ++ Vname))
            end;
            false -> case (Vname =:= "t") of
                true -> xa_emit(Mod, mov_rrip(Reg, "rt_val_t"));
                false -> case (Vname =:= "nil") of
                    true -> xa_emit(Mod, mov_ri(Reg, 7));
                    false -> Frec = xa_sb_get_val(Vname, xa_cmod_xcmfuns(Mod)),
                    case (not (Frec =:= nil orelse Frec =:= [])) of
                        true -> xa_cg_var_fun_into(al_car(Frec), Vname, Reg, Mod);
                        false ->
                            Binfo_1 = xa_builtin_info(Vname),
                            case al_null((Binfo_1 =:= nil orelse Binfo_1 =:= [])) of
                                true -> xa_cg_var_builtin_into(al_nth(2, Binfo_1), Reg, xa_cg_cap_guard(Vname, Ctx, Mod));
                                false -> error(("Unbound variable: " ++ Vname))
                            end
                    end
                end
            end
        end
    end.

%% Direct calls must pass exactly the callee's parameters (missing arguments would otherwise be taken from whatever
%% the argument registers still hold). Checked before any inlining / fast-path decision, identically at -O1 and -O2.
xa_cg_arity_guard_fn(Hname, Frec, Args, Mod) ->
    Ar = al_nth(1, Frec),
    case (Ar < 0) of
        true -> Mod;
        false ->
            Ok = xa_arity_check(Hname, [Ar | Ar], xa_list_len(Args)),
            Mod
    end.

%% Enforce compile-time builtin call arity against the builtin's allowed range before any fast-path lowering.
xa_cg_arity_guard_bi(Hname, Binfo, Args, Mod) ->
    Ok = xa_arity_check(Hname, xa_builtin_arity_range(Hname, al_car(Binfo)), xa_list_len(Args)),
    Mod.

%% Defense in depth: codegen itself refuses to emit a capability-gated builtin that the (pre-/post-optimizer)
%% capability walk did not allow, so an optimizer bug can never turn into a capability bypass.
xa_cg_cap_guard(Hname, Ctx, Mod) ->
    Cspec = xa_cmod_caps(Mod),
    case (Cspec =:= nil orelse Cspec =:= []) of
        true -> Mod;
        false ->
            Rc = xa_op_required_cap(Hname),
            case ((not (Rc =:= nil orelse Rc =:= [])) andalso al_null(xa_cap_allowed_p(Rc, al_cdr(Cspec)))) of
                true -> error(("Capability error in codegen: " ++ (Hname ++ (" requires capability " ++ Rc))));
                false -> Mod
            end
    end.

%% Load a tagged first-class closure pointer (tag 4) for a top-level user function into a register.
xa_cg_var_fun_into(Fid, Fname, Reg, Mod) ->
    Lbl = xa_clo_lbl_of(Fid, Fname, Mod),
    Mod2 = xa_emit(Mod, lea_rip(Reg, Lbl)),
    xa_emit(Mod2, add_ri(Reg, 4)).

%% Load a tagged first-class closure pointer (tag 4) for a runtime builtin stub into a register.
xa_cg_var_builtin_into(Clbl, Reg, Mod) ->
    Mod2 = xa_emit(Mod, lea_rip(Reg, Clbl)),
    xa_emit(Mod2, add_ri(Reg, 4)).

%% Compile a variable reference expression into rax and finish tail handling.
xa_cg_var(Vname, Intail, Ctx, Mod) ->
    _Th1 = Mod,
    _Th2 = xa_clear_mv_if2(Intail, _Th1),
    _Th3 = xa_cg_var_into(Vname, 0, Ctx, _Th2),
    _Th4 = xa_finish_tail(Intail, Ctx, _Th3),
    [Ctx | _Th4].

%% Predicate for side-effect-free atomic expressions (literals, symbols, quotes, vector literals) evaluable without clobbering temporaries.
xa_atom_p(Expr) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> true;
        false -> case is_number(Expr) of
            true -> true;
            false -> case is_list(Expr) of
                true -> true;
                false -> case is_atom(Expr) of
                    true -> true;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> true;
                        false -> Hd = al_car(Expr),
                        case (is_atom(Hd) andalso (al_str(Hd) =:= "quote")) of
                            true -> true;
                            false -> case (is_atom(Hd) andalso (al_str(Hd) =:= "__xa_vec_lit")) of
                                true -> true;
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Context-aware atomic predicate that excludes unboxed XMM f64 locals because reading them allocates a heap box.
xa_atom_in_p(Expr, Ctx) ->
    case is_atom(Expr) of
        true ->
            Loc = xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)),
            case (al_null((Loc =:= nil orelse Loc =:= [])) andalso (al_car(Loc) =:= 3)) of
                true -> nil;
                false -> true
            end;
        false -> xa_atom_p(Expr)
    end.

%% Check that every expression in a list is context-atomically evaluable without clobbering calls.
xa_all_atoms_in_p(Xs, Ctx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_null(xa_atom_in_p(al_car(Xs), Ctx)) of
            true -> nil;
            false -> xa_all_atoms_in_p(al_cdr(Xs), Ctx)
        end
    end.

%% Emit code to load an atomic expression directly into a chosen register without touching stack spill slots.
xa_emit_atom_into(Expr, Reg, Ctx, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> xa_emit(Mod, mov_ri(Reg, 7));
        false -> case is_number(Expr) of
            true -> xa_cg_int_into(Expr, Reg, Mod);
            false -> case is_list(Expr) of
                true -> xa_cg_str_into(Expr, Reg, Mod);
                false -> case is_atom(Expr) of
                    true -> xa_cg_var_into(al_str(Expr), Reg, Ctx, Mod);
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xa_emit(Mod, mov_ri(Reg, 7));
                        false -> Hd = al_car(Expr),
                        case (is_atom(Hd) andalso (al_str(Hd) =:= "__xa_vec_lit")) of
                            true -> xa_cg_quote_into(Expr, Reg, Mod);
                            false -> xa_cg_quote_into(al_nth(1, Expr), Reg, Mod)
                        end
                    end
                end
            end
        end
    end.

%% Return the GPR id (non-rax) holding an immutable, unboxed lexical symbol in `ctx`, or `nil`.
xa_cg_reg_atom(Expr, Ctx) ->
    case al_null(is_atom(Expr)) of
        true -> nil;
        false ->
            Sname = al_str(Expr),
            Loc = xa_lex_lookup(Sname, xa_fnctx_xfcenv(Ctx)),
            case (al_null((Loc =:= nil orelse Loc =:= [])) andalso (al_car(Loc) =:= 0) andalso (al_nth(2, Loc) =:= 0) andalso (not (al_nth(1, Loc) =:= 0)) andalso al_null(xa_avl_get(Sname, xa_fnctx_xfcboxed(Ctx))) andalso al_null(xa_avl_get(Sname, xa_fnctx_xfcmut(Ctx)))) of
                true -> al_nth(1, Loc);
                false -> nil
            end
    end.

%% Check whether a register id is callee-saved (`rbx`=3, `r14`=14, `r15`=15).
xa_cg_callee_saved_p(R) ->
    ((R =:= 3) orelse (R =:= 14) orelse (R =:= 15)).

%% Test whether an atomic expression is pure and immutable across subexpression evaluation.
xa_cg_atom_pure_p(Expr, Ctx) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> true;
        false -> case is_number(Expr) of
            true -> true;
            false -> case is_list(Expr) of
                true -> true;
                false -> case is_atom(Expr) of
                    true -> Sname = al_str(Expr),
                    (al_null(xa_avl_get(Sname, xa_fnctx_xfcmut(Ctx))) andalso al_null(xa_avl_get(Sname, xa_fnctx_xfcboxed(Ctx))));
                    false -> case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso (al_str(al_car(Expr)) =:= "quote")) of
                        true -> true;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Evaluate a two-argument expression pair into rdi (7) and rsi (6), spilling the first only when both operands are non-atomic.
xa_cg_pair_args(E1, E2, Ctx, Mod) ->
    case al_truthy(xa_atom_in_p(E2, Ctx)) of
        true -> xa_cg_pair_args_atom(E1, E2, Ctx, Mod);
        false -> case (al_truthy(xa_atom_in_p(E1, Ctx)) andalso al_truthy(xa_cg_atom_pure_p(E1, Ctx))) of
            true -> Saved = xa_fnctx_xfcslot(Ctx),
            R2 = xa_cg_expr(E2, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R2),
            _Th1 = xa_emit(al_cdr(R2), mov_rr(6, 0)),
            _Th2 = xa_emit_atom_into(E1, 7, Ctx1, _Th1),
            [Ctx1 | _Th2];
            false -> Saved_1 = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slot(Ctx),
            S0 = al_car(Sp),
            Ctx1_1 = al_cdr(Sp),
            R1 = xa_cg_expr(E1, nil, Ctx1_1, Mod),
            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1_1), R1),
            M1 = xa_emit(al_cdr(R1), mov_mr(5, xa_slot_off(S0), 0)),
            R2_1 = xa_cg_expr(E2, nil, Ctx2, M1),
            Ctx3 = xa_ctx_restore_car(Saved_1, R2_1),
            [Ctx3 | xa_emit(xa_emit(al_cdr(R2_1), mov_rr(6, 0)), mov_rm(7, 5, xa_slot_off(S0)))]
        end
    end.

%% Check whether any active lexical binding in `env` lives in an unboxed XMM register (`kind 3`).
xa_env_has_xmm_p(Env) ->
    case (Env =:= nil orelse Env =:= []) of
        true -> nil;
        false -> case (al_car(al_cdr(al_car(Env))) =:= 3) of
            true -> true;
            false -> xa_env_has_xmm_p(al_cdr(Env))
        end
    end.

%% Match an `-O2` typed `(i64-vec-ref v i)` or `(at v i)` where `v` is proven `i64-vec` and `i` is a fixnum.
xa_o2_typed_i64vecref_p(Expr, Ctx, Mod) ->
    case al_truthy(xa_cmod_o2_p(Mod)) of true -> case (is_list(Expr) andalso Expr =/= []) of true -> case is_atom(al_car(Expr)) of true -> begin
        Hn = al_str(al_car(Expr)),
        Args = al_cdr(Expr),
        case ((Hn =:= "i64-vec-ref") orelse (Hn =:= "at")) of true -> case (xa_list_len(Args) =:= 2) of true -> case al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) of true -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "i64-vec") of true -> xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod); false -> nil end; false -> nil end; false -> nil end; false -> nil end
    end; false -> nil end; false -> nil end; false -> nil end.

%% Match an `-O2` typed `u8-vec-ref`/`i32-vec-ref` or `(at v i)` on `u8-vec`/`i32-vec` with a fixnum index.
xa_o2_typed_pvecref_p(Hn, Args, Argc, Ctx, Mod) ->
    case al_truthy(xa_cmod_o2_p(Mod)) of true -> case (Argc =:= 2) of true -> case (((Hn =:= "u8-vec-ref") andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "u8-vec")) orelse ((Hn =:= "i32-vec-ref") andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "i32-vec")) orelse ((Hn =:= "at") andalso al_truthy(begin
    Vt = xa_expr_type(al_car(Args), Ctx, Mod),
    ((Vt =:= "u8-vec") orelse (Vt =:= "i32-vec"))
end))) of true -> xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod); false -> nil end; false -> nil end; false -> nil end.

%% Tail-recursive worklist verifier proving an expression tree consists solely of atoms and pure inline `fx*` or zero-call typed-load ops.
xa_cg_fx_tree_loop(Wl, Steps, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case (Steps =< 0) of
            true -> nil;
            false -> Expr = al_car(Wl),
            Rem = al_cdr(Wl),
            case al_truthy(xa_atom_in_p(Expr, Ctx)) of
                true -> xa_cg_fx_tree_loop(Rem, (Steps - 1), Ctx, Mod);
                false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                    true -> nil;
                    false -> Hn = al_str(al_car(Expr)),
                    Args = al_cdr(Expr),
                    Argc = xa_list_len(Args),
                    case al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) of
                        true -> nil;
                        false -> case ((Argc =:= 1) andalso (Hn =:= "fx-")) of
                            true -> A0 = al_car(Args),
                            case al_truthy(xa_o2_typed_i64vecref_p(A0, Ctx, Mod)) of
                                true -> xa_cg_fx_tree_loop([al_car(al_cdr(A0)) | [al_nth(1, al_cdr(A0)) | Rem]], (Steps - 1), Ctx, Mod);
                                false -> xa_cg_fx_tree_loop([A0 | Rem], (Steps - 1), Ctx, Mod)
                            end;
                            false -> case ((Argc =:= 2) andalso ((Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fx*") orelse (Hn =:= "fxand") orelse (Hn =:= "fxor") orelse (Hn =:= "fxxor") orelse (Hn =:= "fxshl") orelse (Hn =:= "fxshr"))) of
                                true -> A1 = al_car(Args),
                                A2 = al_nth(1, Args),
                                W1 = case al_truthy(xa_o2_typed_i64vecref_p(A2, Ctx, Mod)) of
                                    true -> [al_car(al_cdr(A2)) | [al_nth(1, al_cdr(A2)) | Rem]];
                                    false -> [A2 | Rem]
                                end,
                                W2 = case (al_truthy(xa_atom_in_p(A2, Ctx)) andalso al_truthy(xa_o2_typed_i64vecref_p(A1, Ctx, Mod))) of
                                    true -> [al_car(al_cdr(A1)) | [al_nth(1, al_cdr(A1)) | W1]];
                                    false -> [A1 | W1]
                                end,
                                xa_cg_fx_tree_loop(W2, (Steps - 1), Ctx, Mod);
                                false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso (Argc =:= 2) andalso (Hn =:= "bytes-u32-at")) of
                                    true -> xa_cg_fx_tree_loop([al_car(Args) | [al_nth(1, Args) | Rem]], (Steps - 1), Ctx, Mod);
                                    false -> case al_truthy(xa_o2_typed_pvecref_p(Hn, Args, Argc, Ctx, Mod)) of
                                        true -> xa_cg_fx_tree_loop([al_car(Args) | [al_nth(1, Args) | Rem]], (Steps - 1), Ctx, Mod);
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

%% Test whether an expression is a bounded pure `fx*` tree (or direct typed `i64-vec` load) safe while holding a temporary in `r10`/`r9`/`r11`.
xa_cg_fx_tree_p(Expr, Ctx, Mod) ->
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
        true -> nil;
        false -> case al_truthy(xa_o2_typed_i64vecref_p(Expr, Ctx, Mod)) of
            true -> xa_cg_fx_tree_loop([al_car(al_cdr(Expr)), al_nth(1, al_cdr(Expr))], 16, Ctx, Mod);
            false -> xa_cg_fx_tree_loop([Expr], 16, Ctx, Mod)
        end
    end.

%% Pick the first unused temporary scratch register from `(r10, r9, r11)` not occupied in `env`.
xa_cg_pick_alu_treg(Env) ->
    case al_null(xa_env_uses_reg_p(Env, 10)) of
        true -> 10;
        false -> case al_null(xa_env_uses_reg_p(Env, 9)) of
            true -> 9;
            false -> case al_null(xa_env_uses_reg_p(Env, 11)) of
                true -> 11;
                false -> nil
            end
        end
    end.

%% Tail-recursive worklist verifier proving an expression compiles via atomic/linear `fx*` or zero-call typed-load ops without touching `r10`.
xa_cg_r10_free_loop(Wl, Steps, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case (Steps =< 0) of
            true -> nil;
            false -> Expr = al_car(Wl),
            Rem = al_cdr(Wl),
            case al_truthy(xa_atom_in_p(Expr, Ctx)) of
                true -> xa_cg_r10_free_loop(Rem, (Steps - 1), Ctx, Mod);
                false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                    true -> nil;
                    false -> Hn = al_str(al_car(Expr)),
                    Args = al_cdr(Expr),
                    Argc = xa_list_len(Args),
                    case al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) of
                        true -> nil;
                        false -> case ((Argc =:= 1) andalso (Hn =:= "fx-")) of
                            true -> A0 = al_car(Args),
                            case al_truthy(xa_o2_typed_i64vecref_p(A0, Ctx, Mod)) of
                                true -> xa_cg_r10_free_loop([al_car(al_cdr(A0)) | [al_nth(1, al_cdr(A0)) | Rem]], (Steps - 1), Ctx, Mod);
                                false -> xa_cg_r10_free_loop([A0 | Rem], (Steps - 1), Ctx, Mod)
                            end;
                            false -> case ((Argc =:= 2) andalso ((Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fx*") orelse (Hn =:= "fxand") orelse (Hn =:= "fxor") orelse (Hn =:= "fxxor") orelse (Hn =:= "fxshl") orelse (Hn =:= "fxshr"))) of
                                true -> A1 = al_car(Args),
                                A2 = al_nth(1, Args),
                                case al_truthy(xa_atom_in_p(A2, Ctx)) of
                                    true -> case al_truthy(xa_o2_typed_i64vecref_p(A1, Ctx, Mod)) of
                                        true -> xa_cg_r10_free_loop([al_car(al_cdr(A1)) | [al_nth(1, al_cdr(A1)) | Rem]], (Steps - 1), Ctx, Mod);
                                        false -> xa_cg_r10_free_loop([A1 | Rem], (Steps - 1), Ctx, Mod)
                                    end;
                                    false -> case (al_truthy(xa_atom_in_p(A1, Ctx)) andalso al_truthy(xa_cg_atom_pure_p(A1, Ctx))) of
                                        true -> case al_truthy(xa_o2_typed_i64vecref_p(A2, Ctx, Mod)) of
                                            true -> xa_cg_r10_free_loop([al_car(al_cdr(A2)) | [al_nth(1, al_cdr(A2)) | Rem]], (Steps - 1), Ctx, Mod);
                                            false -> xa_cg_r10_free_loop([A2 | Rem], (Steps - 1), Ctx, Mod)
                                        end;
                                        false -> nil
                                    end
                                end;
                                false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso (Argc =:= 2) andalso (Hn =:= "bytes-u32-at")) of
                                    true -> xa_cg_r10_free_loop([al_car(Args) | [al_nth(1, Args) | Rem]], (Steps - 1), Ctx, Mod);
                                    false -> case al_truthy(xa_o2_typed_pvecref_p(Hn, Args, Argc, Ctx, Mod)) of
                                        true -> xa_cg_r10_free_loop([al_car(Args) | [al_nth(1, Args) | Rem]], (Steps - 1), Ctx, Mod);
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

%% Test whether an expression compiles via linear `fx*` or zero-call typed-load ops without clobbering `r10`.
xa_cg_r10_free_e2_p(Expr, Ctx, Mod) ->
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
        true -> nil;
        false -> xa_cg_r10_free_loop([Expr], 8, Ctx, Mod)
    end.

%% Evaluate an expression into rax, using zero-call direct-trap fixnum loading for `-O2` typed `i64-vec` indexing.
xa_cg_expr_fx(Expr, Ctx, Mod) ->
    case al_truthy(xa_o2_typed_i64vecref_p(Expr, Ctx, Mod)) of
        true -> xa_cg_inline_i64vecref_fx_over(al_cdr(Expr), nil, Ctx, Mod);
        false -> xa_cg_expr(Expr, nil, Ctx, Mod)
    end.

%% Evaluate a two-argument expression pair into rdi (7) and rsi (6) for fixnum-only ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
xa_cg_pair_args_fx(E1, E2, Ctx, Mod) ->
    case al_truthy(xa_atom_in_p(E2, Ctx)) of
        true -> case al_truthy(xa_atom_in_p(E1, Ctx)) of
            true ->
                _Th1 = Mod,
                _Th2 = xa_emit_atom_into(E1, 7, Ctx, _Th1),
                _Th3 = xa_emit_atom_into(E2, 6, Ctx, _Th2),
                [Ctx | _Th3];
            false ->
                Saved = xa_fnctx_xfcslot(Ctx),
                R1 = xa_cg_expr_fx(E1, Ctx, Mod),
                Ctx1 = xa_ctx_restore_car(Saved, R1),
                _Th1_1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
                _Th2_1 = xa_emit_atom_into(E2, 6, Ctx1, _Th1_1),
                [Ctx1 | _Th2_1]
        end;
        false -> case (al_truthy(xa_atom_in_p(E1, Ctx)) andalso al_truthy(xa_cg_atom_pure_p(E1, Ctx))) of
            true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
            R2 = xa_cg_expr_fx(E2, Ctx, Mod),
            Ctx1_1 = xa_ctx_restore_car(Saved_1, R2),
            _Th1_2 = xa_emit(al_cdr(R2), mov_rr(6, 0)),
            _Th2_2 = xa_emit_atom_into(E1, 7, Ctx1_1, _Th1_2),
            [Ctx1_1 | _Th2_2];
            false -> Saved_2 = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slot(Ctx),
            S0 = al_car(Sp),
            Ctx1_2 = al_cdr(Sp),
            R1_1 = xa_cg_expr(E1, nil, Ctx1_2, Mod),
            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1_2), R1_1),
            M1 = xa_emit(al_cdr(R1_1), mov_mr(5, xa_slot_off(S0), 0)),
            R2_1 = xa_cg_expr_fx(E2, Ctx2, M1),
            Ctx3 = xa_ctx_restore_car(Saved_2, R2_1),
            [Ctx3 | xa_emit(xa_emit(al_cdr(R2_1), mov_rr(6, 0)), mov_rm(7, 5, xa_slot_off(S0)))]
        end
    end.

%% Evaluate a two-argument pair into rax (0) and rsi (6) for binary fixnum ALU ops, eliding BigInt boxing on terminal typed `i64-vec` loads.
xa_cg_pair_args_alu_fx(E1, E2, Ctx, Mod) ->
    case al_truthy(xa_atom_in_p(E2, Ctx)) of
        true -> case al_truthy(xa_atom_in_p(E1, Ctx)) of
            true ->
                _Th1 = Mod,
                _Th2 = xa_emit_atom_into(E1, 0, Ctx, _Th1),
                _Th3 = xa_emit_atom_into(E2, 6, Ctx, _Th2),
                [Ctx | _Th3];
            false ->
                Saved = xa_fnctx_xfcslot(Ctx),
                R1 = xa_cg_expr_fx(E1, Ctx, Mod),
                Ctx1 = xa_ctx_restore_car(Saved, R1),
                M1 = xa_emit_atom_into(E2, 6, Ctx1, al_cdr(R1)),
                [Ctx1 | M1]
        end;
        false -> case (al_truthy(xa_atom_in_p(E1, Ctx)) andalso al_truthy(xa_cg_atom_pure_p(E1, Ctx))) of
            true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
            R2 = xa_cg_expr_fx(E2, Ctx, Mod),
            Ctx1_1 = xa_ctx_restore_car(Saved_1, R2),
            _Th1_1 = xa_emit(al_cdr(R2), mov_rr(6, 0)),
            _Th2_1 = xa_emit_atom_into(E1, 0, Ctx1_1, _Th1_1),
            [Ctx1_1 | _Th2_1];
            false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx)) andalso al_null(xa_env_uses_reg_p(xa_fnctx_xfcenv(Ctx), 10)) andalso al_truthy(case al_truthy(xa_o2_typed_i64vecref_p(E2, Ctx, Mod)) of
    true -> xa_cg_r10_free_loop([al_car(al_cdr(E2)), al_nth(1, al_cdr(E2))], 8, Ctx, Mod);
    false -> xa_cg_r10_free_e2_p(E2, Ctx, Mod)
end)) of
                true -> Saved_2 = xa_fnctx_xfcslot(Ctx),
                R1_1 = xa_cg_expr(E1, nil, Ctx, Mod),
                Ctx1_2 = xa_ctx_restore_car(Saved_2, R1_1),
                M1_1 = xa_emit(al_cdr(R1_1), mov_rr(10, 0)),
                R2_1 = xa_cg_expr_fx(E2, Ctx1_2, M1_1),
                Ctx2 = xa_ctx_restore_car(Saved_2, R2_1),
                [Ctx2 | xa_emit(xa_emit(al_cdr(R2_1), mov_rr(6, 0)), mov_rr(0, 10))];
                false -> Saved_3 = xa_fnctx_xfcslot(Ctx),
                Sp = xa_ctx_alloc_slot(Ctx),
                S0 = al_car(Sp),
                Ctx1_3 = al_cdr(Sp),
                R1_2 = xa_cg_expr(E1, nil, Ctx1_3, Mod),
                Ctx2_1 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1_3), R1_2),
                M1_2 = xa_emit(al_cdr(R1_2), mov_mr(5, xa_slot_off(S0), 0)),
                R2_2 = xa_cg_expr_fx(E2, Ctx2_1, M1_2),
                Ctx3 = xa_ctx_restore_car(Saved_3, R2_2),
                [Ctx3 | xa_emit(xa_emit(al_cdr(R2_2), mov_rr(6, 0)), mov_rm(0, 5, xa_slot_off(S0)))]
            end
        end
    end.

%% Evaluate a two-argument pair directly into rax (0) and rsi (6) for binary ALU operations without mov-rr 0 7 trampolines.
xa_cg_pair_args_alu(E1, E2, Ctx, Mod) ->
    case al_truthy(xa_atom_in_p(E2, Ctx)) of
        true -> case al_truthy(xa_atom_in_p(E1, Ctx)) of
            true ->
                _Th1 = Mod,
                _Th2 = xa_emit_atom_into(E1, 0, Ctx, _Th1),
                _Th3 = xa_emit_atom_into(E2, 6, Ctx, _Th2),
                [Ctx | _Th3];
            false ->
                Saved = xa_fnctx_xfcslot(Ctx),
                R1 = xa_cg_expr(E1, nil, Ctx, Mod),
                Ctx1 = xa_ctx_restore_car(Saved, R1),
                M1 = xa_emit_atom_into(E2, 6, Ctx1, al_cdr(R1)),
                [Ctx1 | M1]
        end;
        false -> case (al_truthy(xa_atom_in_p(E1, Ctx)) andalso al_truthy(xa_cg_atom_pure_p(E1, Ctx))) of
            true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
            R2 = xa_cg_expr(E2, nil, Ctx, Mod),
            Ctx1_1 = xa_ctx_restore_car(Saved_1, R2),
            _Th1_1 = xa_emit(al_cdr(R2), mov_rr(6, 0)),
            _Th2_1 = xa_emit_atom_into(E1, 0, Ctx1_1, _Th1_1),
            [Ctx1_1 | _Th2_1];
            false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx)) andalso al_null(xa_env_uses_reg_p(xa_fnctx_xfcenv(Ctx), 10)) andalso al_truthy(xa_cg_r10_free_e2_p(E2, Ctx, Mod))) of
                true -> Saved_2 = xa_fnctx_xfcslot(Ctx),
                R1_1 = xa_cg_expr(E1, nil, Ctx, Mod),
                Ctx1_2 = xa_ctx_restore_car(Saved_2, R1_1),
                M1_1 = xa_emit(al_cdr(R1_1), mov_rr(10, 0)),
                R2_1 = xa_cg_expr(E2, nil, Ctx1_2, M1_1),
                Ctx2 = xa_ctx_restore_car(Saved_2, R2_1),
                [Ctx2 | xa_emit(xa_emit(al_cdr(R2_1), mov_rr(6, 0)), mov_rr(0, 10))];
                false -> Saved_3 = xa_fnctx_xfcslot(Ctx),
                Sp = xa_ctx_alloc_slot(Ctx),
                S0 = al_car(Sp),
                Ctx1_3 = al_cdr(Sp),
                R1_2 = xa_cg_expr(E1, nil, Ctx1_3, Mod),
                Ctx2_1 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1_3), R1_2),
                M1_2 = xa_emit(al_cdr(R1_2), mov_mr(5, xa_slot_off(S0), 0)),
                R2_2 = xa_cg_expr(E2, nil, Ctx2_1, M1_2),
                Ctx3 = xa_ctx_restore_car(Saved_3, R2_2),
                [Ctx3 | xa_emit(xa_emit(al_cdr(R2_2), mov_rr(6, 0)), mov_rm(0, 5, xa_slot_off(S0)))]
            end
        end
    end.

%% Fast path for evaluating a binary argument pair into rdi/rsi when the second operand is atomic.
xa_cg_pair_args_atom(E1, E2, Ctx, Mod) ->
    case al_truthy(xa_atom_p(E1)) of
        true -> xa_cg_pair_args_bothatom(E1, E2, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(E1, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            _Th1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
            _Th2 = xa_emit_atom_into(E2, 6, Ctx1, _Th1),
            [Ctx1 | _Th2]
    end.

%% Fast path that loads two atomic operands directly into rdi and rsi without temporaries.
xa_cg_pair_args_bothatom(E1, E2, Ctx, Mod) ->
    _Th1 = Mod,
    _Th2 = xa_emit_atom_into(E1, 7, Ctx, _Th1),
    _Th3 = xa_emit_atom_into(E2, 6, Ctx, _Th2),
    [Ctx | _Th3].

%% Read the current lexical `with-arena` nesting depth tracked in the fixnum/type environment.
xa_cg_arena_depth(Ctx) ->
    D = xa_lex_lookup("__xa_arena_depth", xa_fnctx_xfcfix(Ctx)),
    case is_number(D) of
        true -> D;
        false -> 0
    end.

%% Record or clear FBIP unique-ownership metadata (tagged with arena depth) for a newly bound variable.
xa_uq_fix_extend(Vn, Rhs, Adepth, Fix) ->
    K = ("__u:" ++ Vn),
    case al_truthy(xa_uq_wrap_p(Rhs)) of
        true -> [[K | [al_car(al_cdr(Rhs)) | Adepth]] | Fix];
        false -> case al_null(xa_lex_lookup(K, Fix)) of
            true -> Fix;
            false -> [[K] | Fix]
        end
    end.

%% Invalidate any outer FBIP unique-ownership entry when a variable name is shadowed.
xa_uq_shadow_fix1(Vn, Fix) ->
    K = ("__u:" ++ Vn),
    case al_null(xa_lex_lookup(K, Fix)) of
        true -> Fix;
        false -> [[K] | Fix]
    end.

%% Invalidate outer FBIP unique-ownership entries for a list of newly bound parameter or pattern names.
xa_uq_shadow_fix_vars(Vars, Fix) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Fix;
        false -> xa_uq_shadow_fix_vars(al_cdr(Vars), xa_uq_shadow_fix1(al_str(al_car(Vars)), Fix))
    end.

%% Return the FBIP container kind of a uniquely owned immutable local variable if it belongs to the current arena depth.
xa_cg_unique_base(Expr, Ctx) ->
    case al_null(is_atom(Expr)) of
        true -> nil;
        false ->
            Vn = al_str(Expr),
            case ((not al_null(xa_avl_get(Vn, xa_fnctx_xfcmut(Ctx)))) orelse (not al_null(xa_avl_get(Vn, xa_fnctx_xfcboxed(Ctx))))) of
                true -> nil;
                false ->
                    Ent = xa_lex_lookup(("__u:" ++ Vn), xa_fnctx_xfcfix(Ctx)),
                    case ((is_list(Ent) andalso Ent =/= []) andalso (al_cdr(Ent) =:= xa_cg_arena_depth(Ctx))) of
                        true -> al_car(Ent);
                        false -> nil
                    end
            end
    end.

%% Identify builtins that always allocate a fresh unique container (vec, map, or typed numeric vec) eligible for FBIP reuse.
xa_cg_fresh_prod_base(Hn, Argc) ->
    case (Hn =:= "vec") of
        true -> "vec";
        false -> case (((Hn =:= "make-map") orelse (Hn =:= "map")) andalso (Argc =:= 0)) of
            true -> "map";
            false -> case (((Argc =:= 2) andalso (Hn =:= "i64-vec-make")) orelse ((Argc =:= 1) andalso (Hn =:= "i64-vec-from-list"))) of
                true -> "i64-vec";
                false -> case (((Argc =:= 1) andalso (Hn =:= "f64-vec-from-list")) orelse ((Argc =:= 2) andalso ((Hn =:= "f64-vec-add") orelse (Hn =:= "f64-vec-mul") orelse (Hn =:= "f64-vec-scale")))) of
                    true -> "f64-vec";
                    false -> case (((Argc =:= 1) andalso (Hn =:= "f32-vec-from-list")) orelse ((Argc =:= 2) andalso ((Hn =:= "f32-vec-make") orelse (Hn =:= "f32-vec-add") orelse (Hn =:= "f32-vec-scale")))) of
                        true -> "f32-vec";
                        false -> case (((Argc =:= 1) andalso (Hn =:= "i32-vec-from-list")) orelse ((Argc =:= 2) andalso ((Hn =:= "i32-vec-make") orelse (Hn =:= "i32-vec-add")))) of
                            true -> "i32-vec";
                            false -> case (((Argc =:= 1) andalso (Hn =:= "u8-vec-from-list")) orelse ((Argc =:= 2) andalso (Hn =:= "u8-vec-make"))) of
                                true -> "u8-vec";
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return the target container argument index for functional update builtins that preserve uniqueness along update chains.
xa_cg_chain_upd_idx(Hn, Argc) ->
    case ((Argc =:= 3) andalso (Hn =:= "f64-vec-axpy")) of
        true -> 2;
        false -> case ((Argc =:= 3) andalso ((Hn =:= "put") orelse (Hn =:= "vec-set") orelse (Hn =:= "i64-vec-set") orelse (Hn =:= "f64-vec-set") orelse (Hn =:= "f32-vec-set") orelse (Hn =:= "i32-vec-set") orelse (Hn =:= "u8-vec-set") orelse (Hn =:= "map-put"))) of
            true -> 0;
            false -> -1
        end
    end.

%% Infer whether an expression yields a uniquely owned container (via local ownership, unique-returning callees, or fresh/chained ops).
xa_cg_unique_expr_base(Expr, Ctx, Mod) ->
    case is_atom(Expr) of
        true -> xa_cg_unique_base(Expr, Ctx);
        false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
            true -> nil;
            false -> Hn = al_str(al_car(Expr)),
            Args = al_cdr(Expr),
            case (Hn =:= "__xa_uniq") of
                true -> case al_pairp(al_cdr(Args)) of
                    true -> xa_cg_unique_expr_base(al_nth(1, Args), Ctx, Mod);
                    false -> nil
                end;
                false -> case (not al_null(xa_lex_lookup(Hn, xa_fnctx_xfcenv(Ctx)))) of
                    true -> nil;
                    false -> Uhit = xa_uq_utbl_get(Hn, xa_cmod_utbl(Mod)),
                    case (not (Uhit =:= nil orelse Uhit =:= [])) of
                        true -> case (al_null(al_cdr(Uhit)) orelse al_null(al_cdr(al_cdr(Uhit)))) of
                            true -> nil;
                            false -> al_cdr(al_cdr(Uhit))
                        end;
                        false -> case al_truthy(xa_sb_has_p(Hn, xa_cmod_xcmfuns(Mod))) of
                            true -> nil;
                            false -> Argc = xa_list_len(Args),
                            Fp = xa_cg_fresh_prod_base(Hn, Argc),
                            case (not (Fp =:= nil orelse Fp =:= [])) of
                                true -> Fp;
                                false ->
                                    Ui = xa_cg_chain_upd_idx(Hn, Argc),
                                    case (Ui >= 0) of
                                        true -> xa_cg_unique_expr_base(al_nth(Ui, Args), Ctx, Mod);
                                        false -> nil
                                    end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Map a uniquely owned container kind to its in-place FBIP runtime update entry point.
xa_cg_fbip_put_lbl(Ubase) ->
    case (Ubase =:= "map") of
        true -> "rt_fbip_map_put";
        false -> case (Ubase =:= "i64-vec") of
            true -> "rt_fbip_i64_vec_set";
            false -> case (Ubase =:= "f64-vec") of
                true -> "rt_fbip_f64_vec_set";
                false -> case (Ubase =:= "f32-vec") of
                    true -> "rt_fbip_f32_vec_set";
                    false -> case (Ubase =:= "i32-vec") of
                        true -> "rt_fbip_i32_vec_set";
                        false -> case (Ubase =:= "u8-vec") of
                            true -> "rt_fbip_u8_vec_set";
                            false -> case (Ubase =:= "vec") of
                                true -> "rt_fbip_vec_set";
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Select an in-place FBIP runtime entry point for 3-argument vector/map update builtins when the target is provably unique.
xa_cg_fbip_3arg_lbl(Hname, Args, Ctx, Mod) ->
    case (Hname =:= "f64-vec-axpy") of
        true -> case (not al_null(xa_cg_unique_expr_base(al_nth(2, Args), Ctx, Mod))) of
            true -> "rt_fbip_f64_vec_axpy";
            false -> nil
        end;
        false -> case (((Hname =:= "vec-set") orelse (Hname =:= "i64-vec-set") orelse (Hname =:= "f64-vec-set") orelse (Hname =:= "f32-vec-set") orelse (Hname =:= "i32-vec-set") orelse (Hname =:= "u8-vec-set") orelse (Hname =:= "map-put")) andalso (not al_null(xa_cg_unique_expr_base(al_car(Args), Ctx, Mod)))) of
            true -> case (Hname =:= "vec-set") of
                true -> "rt_fbip_vec_set";
                false -> case (Hname =:= "i64-vec-set") of
                    true -> "rt_fbip_i64_vec_set";
                    false -> case (Hname =:= "f64-vec-set") of
                        true -> "rt_fbip_f64_vec_set";
                        false -> case (Hname =:= "f32-vec-set") of
                            true -> "rt_fbip_f32_vec_set";
                            false -> case (Hname =:= "i32-vec-set") of
                                true -> "rt_fbip_i32_vec_set";
                                false -> case (Hname =:= "u8-vec-set") of
                                    true -> "rt_fbip_u8_vec_set";
                                    false -> "rt_fbip_map_put"
                                end
                            end
                        end
                    end
                end
            end;
            false -> nil
        end
    end.

%% Return the final expression in a sequence of forms to inspect a `with-arena` body's result shape.
xa_arena_last_form(Forms) ->
    case ((Forms =:= nil orelse Forms =:= []) orelse al_null((is_list(Forms) andalso Forms =/= []))) of
        true -> nil;
        false -> case al_null(al_cdr(Forms)) of
            true -> al_car(Forms);
            false -> xa_arena_last_form(al_cdr(Forms))
        end
    end.

%% Join two multi-value exit classifications (`single`, `mv`, `dyn`) across control-flow branches.
xa_arena_mv_join(Cur, Prev) ->
    case (Prev =:= nil orelse Prev =:= []) of
        true -> Cur;
        false -> case (Cur =:= Prev) of
            true -> Cur;
            false -> dyn
        end
    end.

%% Iteratively classify whether a `with-arena` body exits with a single value, multiple values, or dynamically unknown arity.
xa_arena_mv_kind_loop(Stk, Kind) ->
    case (Kind =:= dyn) of
        true -> dyn;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> case (Kind =:= nil orelse Kind =:= []) of
                true -> single;
                false -> Kind
            end;
            false -> E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_arena_mv_kind_loop(Rem, xa_arena_mv_join(single, Kind));
                false -> case al_null(is_atom(al_car(E))) of
                    true -> dyn;
                    false -> Hn = al_str(al_car(E)),
                    Eargs = al_cdr(E),
                    case (Hn =:= "values") of
                        true -> Nv = xa_list_len(Eargs),
                        xa_arena_mv_kind_loop(Rem, xa_arena_mv_join(case (Nv >= 2) of
    true -> mv;
    false -> single
end, Kind));
                        false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena")) of
                            true -> case (Eargs =:= nil orelse Eargs =:= []) of
                                true -> xa_arena_mv_kind_loop(Rem, xa_arena_mv_join(single, Kind));
                                false -> xa_arena_mv_kind_loop([xa_arena_last_form(Eargs) | Rem], Kind)
                            end;
                            false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                true -> Body = case (is_list(Eargs) andalso Eargs =/= []) of
                                    true -> al_cdr(Eargs);
                                    false -> nil
                                end,
                                case (Body =:= nil orelse Body =:= []) of
                                    true -> xa_arena_mv_kind_loop(Rem, xa_arena_mv_join(single, Kind));
                                    false -> xa_arena_mv_kind_loop([xa_arena_last_form(Body) | Rem], Kind)
                                end;
                                false -> case (Hn =:= "mv-let") of
                                    true -> Body_1 = case ((is_list(Eargs) andalso Eargs =/= []) andalso al_pairp(al_cdr(Eargs))) of
                                        true -> al_cdr(al_cdr(Eargs));
                                        false -> nil
                                    end,
                                    case (Body_1 =:= nil orelse Body_1 =:= []) of
                                        true -> xa_arena_mv_kind_loop(Rem, xa_arena_mv_join(single, Kind));
                                        false -> xa_arena_mv_kind_loop([xa_arena_last_form(Body_1) | Rem], Kind)
                                    end;
                                    false -> case (Hn =:= "__xa_uniq") of
                                        true -> Inner = case al_pairp(al_cdr(Eargs)) of
                                            true -> al_nth(1, Eargs);
                                            false -> nil
                                        end,
                                        xa_arena_mv_kind_loop([Inner | Rem], Kind);
                                        false -> case (Hn =:= "if") of
                                            true -> Thn = case al_pairp(al_cdr(Eargs)) of
                                                true -> al_nth(1, Eargs);
                                                false -> nil
                                            end,
                                            Els = case al_pairp(al_cdr(al_cdr(Eargs))) of
                                                true -> al_nth(2, Eargs);
                                                false -> nil
                                            end,
                                            xa_arena_mv_kind_loop([Thn | [Els | Rem]], Kind);
                                            false -> case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "lambda")) of
                                                true -> xa_arena_mv_kind_loop(Rem, xa_arena_mv_join(single, Kind));
                                                false -> dyn
                                            end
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

%% Decide whether a `with-arena` block can use single-value exit, multi-value exit, or a runtime MV check.
xa_arena_exit_kind(Args, Intail) ->
    case (Intail =:= 3) of
        true -> mv;
        false -> case ((Intail =:= true) orelse (Intail =:= 2)) of
            true -> case (Args =:= nil orelse Args =:= []) of
                true -> single;
                false -> xa_arena_mv_kind_loop([xa_arena_last_form(Args)], nil)
            end;
            false -> single
        end
    end.

%% Compile `(with-arena ...)`: enter the arena, compile body at incremented depth, scrub dead roots, and evacuate results on exit.
xa_cg_with_arena(Args, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Savedfix = xa_fnctx_xfcfix(Ctx),
    Subt = xa_catch_sub_tail(Intail),
    Ekind = xa_arena_exit_kind(Args, Intail),
    M0 = xa_clear_mv_if2(Subt, xa_emit(Mod, call("rt_arena_enter"))),
    Actx = xa_ctx_with_fix(Ctx, [["__xa_arena_depth" | (xa_cg_arena_depth(Ctx) + 1)] | Savedfix]),
    Rb = xa_cg_seq(Args, Subt, Actx, M0),
    Ctx1 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rb), Savedfix),
    M1 = xa_emit(al_cdr(Rb), mov_rr(7, 0)),
    M2 = xa_cg_arena_clear_regs(xa_fnctx_xfcfreeregs(Ctx1), xa_cg_arena_clear_slots(xa_fnctx_xfcslot(Ctx1), xa_fnctx_xfcmaxslot(al_car(Rb)), xa_emit(M1, mov_ri(0, 7)))),
    M3 = case (Ekind =:= mv) of
        true -> xa_emit(M2, call("rt_arena_exit_mv"));
        false -> case (Ekind =:= single) of
            true -> xa_emit(M2, mov_ri(11, 0), mov_gsr(224, 11), call("rt_arena_exit"));
            false -> Lsvp = xa_cmod_label(".Laesv_", M2),
            Lsv = al_car(Lsvp),
            Ldnp = xa_cmod_label(".Laedn_", al_cdr(Lsvp)),
            Ldn = al_car(Ldnp),
            xa_emit(al_cdr(Ldnp), mov_rgs(11, 224), cmp_rr(11, 4), jcc("ne", Lsv), mov_rgs(11, 216), cmp_ri(11, 1), jcc("le", Lsv), call("rt_arena_exit_mv"), jmp(Ldn), label(Lsv), mov_ri(11, 0), mov_gsr(224, 11), call("rt_arena_exit"), label(Ldn))
        end
    end,
    xa_cg_catch_finish(Intail, Ctx1, M3).

%% Zero dead frame slots with nil (7) before `rt_arena_exit` so stale pointers into the dying arena are not scanned by GC.
xa_cg_arena_clear_slots(S, Mx, Mod) ->
    case (S >= Mx) of
        true -> Mod;
        false -> xa_cg_arena_clear_slots((S + 1), Mx, xa_emit(Mod, mov_mr(5, xa_slot_off(S), 0)))
    end.

%% Scrub free callee-saved registers with nil (7) before `rt_arena_exit` to prevent stale arena references during evacuation.
xa_cg_arena_clear_regs(Regs, Mod) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Mod;
        false -> xa_cg_arena_clear_regs(al_cdr(Regs), xa_emit(Mod, mov_ri(al_car(Regs), 7)))
    end.

%% Main expression codegen dispatcher handling literals, variables, special forms, purity rejections, and function/builtin calls.
xa_cg_expr(Expr, Intail, Ctx, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(xa_clear_mv_if2(Intail, Mod), mov_ri(0, 7)))];
        false -> case is_number(Expr) of
            true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_cg_int(Expr, xa_clear_mv_if2(Intail, Mod)))];
            false -> case is_list(Expr) of
                true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_cg_str(Expr, xa_clear_mv_if2(Intail, Mod)))];
                false -> case is_atom(Expr) of
                    true -> xa_cg_var(al_str(Expr), Intail, Ctx, Mod);
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(xa_clear_mv_if2(Intail, Mod), mov_ri(0, 7)))];
                        false -> Hd = al_car(Expr),
                        Args = al_cdr(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> xa_cg_indirect_call(Hd, Args, Intail, Ctx, Mod);
                            false ->
                                Hname = al_str(Hd),
                                case (Hname =:= "__xa_contract_fail") of
                                    true -> xa_cg_variadic_builtin("rt_b_error", Args, Intail, Ctx, Mod);
                                    false -> case (Hname =:= "__xa_contract_nonnegative") of
                                        true -> xa_cg_builtin(">=", xa_builtin_info(">="), Args, Intail, Ctx, Mod);
                                        false -> case (Hname =:= "quote") of
                                            true -> xa_cg_quote(al_car(Args), Intail, Ctx, Mod);
                                            false -> case (Hname =:= "__xa_vec_lit") of
                                                true -> xa_cg_quote(Expr, Intail, Ctx, Mod);
                                                false -> case (Hname =:= "__xa_raw_f64_struct") of
                                                    true -> xa_cg_raw_f64_struct(Args, Intail, Ctx, Mod);
                                                    false -> case (Hname =:= "__xa_raw_f64_ref") of
                                                        true -> xa_cg_raw_f64_ref(Args, Intail, Ctx, Mod);
                                                        false -> case (Hname =:= "__xa_raw_i64_struct") of
                                                            true -> xa_cg_raw_i64_struct(Args, Intail, Ctx, Mod);
                                                            false -> case (Hname =:= "__xa_raw_i64_ref") of
                                                                true -> xa_cg_raw_i64_ref(Args, Intail, Ctx, Mod);
                                                                false -> case (Hname =:= "if") of
                                                                    true -> xa_cg_if(Args, Intail, Ctx, Mod);
                                                                    false -> case (Hname =:= "let") of
                                                                        true -> xa_cg_let(Args, Intail, Ctx, Mod);
                                                                        false -> case (Hname =:= "let*") of
                                                                            true -> xa_cg_letstar(Args, Intail, Ctx, Mod);
                                                                            false -> case (Hname =:= "values") of
                                                                                true -> xa_cg_values(Args, Intail, Ctx, Mod);
                                                                                false -> case (Hname =:= "mv-let") of
                                                                                    true -> xa_cg_mvlet(Args, Intail, Ctx, Mod);
                                                                                    false -> case (Hname =:= "case") of
                                                                                        true -> xa_cg_case(Args, Intail, Ctx, Mod);
                                                                                        false -> case (Hname =:= "progn") of
                                                                                            true -> xa_cg_seq(Args, Intail, Ctx, Mod);
                                                                                            false -> case (Hname =:= "with-arena") of
                                                                                                true -> xa_cg_with_arena(Args, Intail, Ctx, Mod);
                                                                                                false -> case (Hname =:= "__xa_uniq") of
                                                                                                    true -> xa_cg_expr(case al_pairp(al_cdr(Args)) of
    true -> al_nth(1, Args);
    false -> nil
end, Intail, Ctx, Mod);
                                                                                                    false -> case (Hname =:= "and") of
                                                                                                        true -> xa_cg_and(Args, Intail, Ctx, Mod);
                                                                                                        false -> case (Hname =:= "or") of
                                                                                                            true -> xa_cg_or(Args, Intail, Ctx, Mod);
                                                                                                            false -> case (Hname =:= "cond") of
                                                                                                                true -> xa_cg_cond(Args, Intail, Ctx, Mod);
                                                                                                                false -> case (Hname =:= "__xa_setq") of
                                                                                                                    true -> xa_cg_setq(Args, Intail, Ctx, Mod);
                                                                                                                    false -> case (Hname =:= "__xa_while") of
                                                                                                                        true -> xa_cg_while(Args, Intail, Ctx, Mod);
                                                                                                                        false -> case (Hname =:= "setq") of
                                                                                                                            true -> error("Pure error: Alien is strictly pure; setq is not supported");
                                                                                                                            false -> case (Hname =:= "while") of
                                                                                                                                true -> error("Pure error: Alien is strictly pure; while is not supported");
                                                                                                                                false -> case (Hname =:= "catch-return") of
                                                                                                                                    true -> xa_cg_catch(Args, Intail, Ctx, Mod);
                                                                                                                                    false -> case (Hname =:= "return-val") of
                                                                                                                                        true -> xa_cg_returnval(Args, Ctx, Mod);
                                                                                                                                        false -> case (Hname =:= "lambda") of
                                                                                                                                            true -> xa_cg_lambda(Args, Intail, Ctx, Mod);
                                                                                                                                            false -> case (Hname =:= "defvar") of
                                                                                                                                                true -> error("Pure error: Alien is strictly pure; defvar is not supported");
                                                                                                                                                false -> xa_cg_call(Hname, Args, Intail, Ctx, Mod)
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Compile an implicit `progn` sequence, discarding intermediate values and forwarding tail mode only to the last form.
xa_cg_seq(Forms, Intail, Ctx, Mod) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_ri(0, 7)))];
        false -> case al_null(al_cdr(Forms)) of
            true -> xa_cg_expr(al_car(Forms), Intail, Ctx, Mod);
            false -> Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(al_car(Forms), nil, Ctx, Mod),
            Ctx2 = xa_ctx_restore_car(Saved, R1),
            xa_cg_seq(al_cdr(Forms), Intail, Ctx2, al_cdr(R1))
        end
    end.

%% Entry point for compiling `(if test then [else])`, supplying `nil` when the else branch is omitted.
xa_cg_if(Args, Intail, Ctx, Mod) ->
    Tst = al_car(Args),
    Thn = al_nth(1, Args),
    Haselse = al_null(al_null(al_cdr(al_cdr(Args)))),
    case al_truthy(Haselse) of
        true -> xa_cg_if_full(Tst, Thn, al_nth(2, Args), Intail, Ctx, Mod);
        false -> xa_cg_if_full(Tst, Thn, nil, Intail, Ctx, Mod)
    end.

%% Dispatch `(if ...)` to branchless CMOV selection when both arms are atomic, or to full conditional branching otherwise.
xa_cg_if_full(Tst, Thn, Els, Intail, Ctx, Mod) ->
    case (al_truthy(xa_atom_in_p(Thn, Ctx)) andalso al_truthy(xa_atom_in_p(Els, Ctx))) of
        true -> xa_cg_if_atom_try(Tst, Thn, Els, Intail, Ctx, Mod);
        false -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod)
    end.

%% Return a copy of the function context with an updated flow-sensitive type/BCE fact table.
xa_ctx_with_fix(Ctx, Fix) ->
    xa_fnctx_upd(Ctx, ':fix', Fix).

%% Map a single-argument type-predicate builtin name to the narrowed runtime type tag it proves on the true branch.
xa_narrow_pred_type(Hn) ->
    case (Hn =:= "pairp") of
        true -> "pair";
        false -> case (Hn =:= "vecp") of
            true -> "vec";
            false -> case (Hn =:= "stringp") of
                true -> "str";
                false -> case (Hn =:= "mapp") of
                    true -> "map";
                    false -> case (Hn =:= "slicep") of
                        true -> "slice";
                        false -> case (Hn =:= "i64-vecp") of
                            true -> "i64-vec";
                            false -> case (Hn =:= "f32-vecp") of
                                true -> "f32-vec";
                                false -> case (Hn =:= "i32-vecp") of
                                    true -> "i32-vec";
                                    false -> case (Hn =:= "u8-vecp") of
                                        true -> "u8-vec";
                                        false -> case (Hn =:= "f64p") of
                                            true -> "f64";
                                            false -> case (Hn =:= "f64-vecp") of
                                                true -> "f64-vec";
                                                false -> case (Hn =:= "symbolp") of
                                                    true -> "sym";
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

%% Build a shadowing-safe identity stamp `(loc shadow-depth)` for an immutable local variable used in bounds-check elimination.
xa_bce_var_stamp(Vname, Ctx) ->
    Loc = xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx)),
    case ((Loc =:= nil orelse Loc =:= []) orelse (not al_null(xa_avl_get(Vname, xa_fnctx_xfcmut(Ctx)))) orelse (not al_null(xa_avl_get(Vname, xa_fnctx_xfcboxed(Ctx))))) of
        true -> nil;
        false -> [Loc, xa_env_count_name(Vname, xa_fnctx_xfcenv(Ctx), 0)]
    end.

%% Verify that a recorded BCE variable stamp still refers to the exact same unshadowed lexical binding.
xa_bce_stamp_ok_p(Vname, Stamp, Ctx) ->
    case (Stamp =:= nil orelse Stamp =:= []) of
        true -> nil;
        false ->
            Cur = xa_bce_var_stamp(Vname, Ctx),
            case (not (Cur =:= nil orelse Cur =:= [])) of true -> case al_truthy(xa_loc_eq_p(al_car(Cur), al_car(Stamp))) of true -> (al_nth(1, Cur) =:= al_nth(1, Stamp)); false -> nil end; false -> nil end
    end.

%% Recognize length-query builtins (`len`, `vec-len`, `string-length`, typed-vec/slice len) usable in BCE facts.
xa_bce_len_builtin_p(Hn) ->
    ((Hn =:= "len") orelse (Hn =:= "string-length") orelse (Hn =:= "vec-len") orelse (Hn =:= "i64-vec-len") orelse (Hn =:= "f64-vec-len") orelse (Hn =:= "f32-vec-len") orelse (Hn =:= "i32-vec-len") orelse (Hn =:= "u8-vec-len") orelse (Hn =:= "slice-len")).

%% Extract the target container variable name from an unshadowed unary length call `(len v)` for BCE tracking.
xa_bce_len_arg(Expr, Ctx, Mod) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso al_pairp(al_cdr(Expr)) andalso al_null(al_cdr(al_cdr(Expr)))) of
        true ->
            Hn = al_str(al_car(Expr)),
            case (al_truthy(xa_bce_len_builtin_p(Hn)) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) andalso is_atom(al_nth(1, Expr))) of
                true -> al_str(al_nth(1, Expr));
                false -> nil
            end;
        false -> nil
    end.

%% Record a flow-sensitive BCE fact proving a local variable is a non-negative integer (`>= 0`).
xa_bce_add_ge0(Vname, Fix, Ctx) ->
    St = xa_bce_var_stamp(Vname, Ctx),
    case (St =:= nil orelse St =:= []) of
        true -> Fix;
        false -> [[[bce_ge0 | Vname] | St] | Fix]
    end.

%% Record a BCE fact proving index variable `i < (len v)` for a stamped pair of immutable locals.
xa_bce_add_ltlen(Iname, Vname, Fix, Ctx) ->
    Ist = xa_bce_var_stamp(Iname, Ctx),
    Vst = xa_bce_var_stamp(Vname, Ctx),
    case ((Ist =:= nil orelse Ist =:= []) orelse (Vst =:= nil orelse Vst =:= [])) of
        true -> Fix;
        false -> [[[bce_ltlen | [Iname | Vname]] | [Ist | Vst]] | Fix]
    end.

%% Record a relational BCE fact proving `i < n` between two stamped immutable locals.
xa_bce_add_ltvar(Iname, Nname, Fix, Ctx) ->
    Ist = xa_bce_var_stamp(Iname, Ctx),
    Nst = xa_bce_var_stamp(Nname, Ctx),
    case ((Ist =:= nil orelse Ist =:= []) orelse (Nst =:= nil orelse Nst =:= [])) of
        true -> Fix;
        false -> [[[bce_ltvar | [Iname | Nname]] | [Ist | Nst]] | Fix]
    end.

%% Compare two BCE variable stamps for identical lexical location and shadowing depth.
xa_bce_stamp_eq_p(S1, S2) ->
    case (not (S1 =:= nil orelse S1 =:= [])) of true -> case (not (S2 =:= nil orelse S2 =:= [])) of true -> case al_truthy(xa_loc_eq_p(al_car(S1), al_car(S2))) of true -> (al_nth(1, S1) =:= al_nth(1, S2)); false -> nil end; false -> nil end; false -> nil end.

%% Record a constant lower bound on a container's length (`len v >= k`), keeping the strongest known bound.
xa_bce_add_minlen(Vname, K, Fix, Ctx) ->
    case (al_null(is_number(K)) orelse (K < 1) orelse (K > 1000000)) of
        true -> Fix;
        false ->
            Vst = xa_bce_var_stamp(Vname, Ctx),
            case (Vst =:= nil orelse Vst =:= []) of
                true -> Fix;
                false ->
                    Key = [bce_minlen | Vname],
                    Old = xa_lex_lookup(Key, Fix),
                    Nk = case ((not (Old =:= nil orelse Old =:= [])) andalso al_truthy(xa_bce_stamp_ok_p(Vname, al_car(Old), Ctx)) andalso (al_cdr(Old) > K)) of
                        true -> al_cdr(Old);
                        false -> K
                    end,
                    [[Key | [Vst | Nk]] | Fix]
            end
    end.

%% Propagate a constant lower bound on variable `n` to all containers known to satisfy `n <= len v`.
xa_bce_minlen_for_n_loop(Nname, K, Scan, Fix, Ctx) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> Fix;
        false ->
            Ent = al_car(Scan),
            Ek = al_car(Ent),
            case ((is_list(Ek) andalso Ek =/= []) andalso ((al_car(Ek) =:= bce_leneq) orelse (al_car(Ek) =:= bce_lelen)) andalso (al_cdr(Ek) =:= Nname)) of
                true ->
                    Val = al_cdr(Ent),
                    Vn = al_nth(1, Val),
                    Nf = case (al_truthy(xa_bce_stamp_ok_p(Nname, al_nth(0, Val), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Vn, al_nth(2, Val), Ctx))) of
                        true -> xa_bce_add_minlen(Vn, K, Fix, Ctx);
                        false -> Fix
                    end,
                    xa_bce_minlen_for_n_loop(Nname, K, al_cdr(Scan), Nf, Ctx);
                false -> xa_bce_minlen_for_n_loop(Nname, K, al_cdr(Scan), Fix, Ctx)
            end
    end.

%% Record `n >= k` for a stamped variable and propagate resulting minimum-length facts to linked containers.
xa_bce_add_geconst(Nname, K, Fix, Ctx) ->
    case (al_null(is_number(K)) orelse (K < 1) orelse (K > 1000000)) of
        true -> Fix;
        false ->
            Nst = xa_bce_var_stamp(Nname, Ctx),
            case (Nst =:= nil orelse Nst =:= []) of
                true -> Fix;
                false ->
                    Key = [bce_geconst | Nname],
                    Old = xa_lex_lookup(Key, Fix),
                    Nk = case ((not (Old =:= nil orelse Old =:= [])) andalso al_truthy(xa_bce_stamp_ok_p(Nname, al_car(Old), Ctx)) andalso (al_cdr(Old) > K)) of
                        true -> al_cdr(Old);
                        false -> K
                    end,
                    F1 = [[Key | [Nst | Nk]] | Fix],
                    xa_bce_minlen_for_n_loop(Nname, Nk, F1, F1, Ctx)
            end
    end.

%% Apply any existing `n >= k` fact to derive a minimum-length bound when linking `n` to a container's length.
xa_bce_apply_n_geconst(Nname, Nst, Vname, Fix, Ctx) ->
    Gc = xa_lex_lookup([bce_geconst | Nname], Fix),
    case ((not (Gc =:= nil orelse Gc =:= [])) andalso al_truthy(xa_bce_stamp_eq_p(al_car(Gc), Nst))) of
        true -> xa_bce_add_minlen(Vname, al_cdr(Gc), Fix, Ctx);
        false -> Fix
    end.

%% Record a `bce_leneq` or `bce_lelen` link relating a variable to a container's length and propagate constant bounds.
xa_bce_add_le_pair(Tag, Nname, Vname, Nst, Fix, Ctx) ->
    Vst = xa_bce_var_stamp(Vname, Ctx),
    case ((Nst =:= nil orelse Nst =:= []) orelse (Vst =:= nil orelse Vst =:= [])) of
        true -> Fix;
        false ->
            F1 = [[[Tag | Nname] | [Nst, Vname, Vst]] | Fix],
            xa_bce_apply_n_geconst(Nname, Nst, Vname, F1, Ctx)
    end.

%% Record that a local variable equals `(len v)` for BCE bound propagation.
xa_bce_add_leneq(Nname, Vname, Nst, Fix, Ctx) ->
    xa_bce_add_le_pair(bce_leneq, Nname, Vname, Nst, Fix, Ctx).

%% Record that a local variable is bounded above by `(len v)` for BCE bound propagation.
xa_bce_add_lelen(Nname, Vname, Nst, Fix, Ctx) ->
    xa_bce_add_le_pair(bce_lelen, Nname, Vname, Nst, Fix, Ctx).

%% Record a constant upper bound `i < k` for a stamped local variable to prove fixnum range safety.
xa_bce_add_ltconst(Iname, K, Fix, Ctx) ->
    case (al_null(is_number(K)) orelse (K < 1) orelse (K > 1000000)) of
        true -> Fix;
        false ->
            Ist = xa_bce_var_stamp(Iname, Ctx),
            case (Ist =:= nil orelse Ist =:= []) of
                true -> Fix;
                false -> [[[bce_ltconst | Iname] | [Ist | K]] | Fix]
            end
    end.

%% Transitively copy `src <= len v` facts to `dst` when a branch proves `dst <= src`.
xa_bce_copy_lelen_loop(Dst, Dstst, Src, Scan, Fix, Ctx) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> Fix;
        false ->
            Ent = al_car(Scan),
            Ek = al_car(Ent),
            case ((is_list(Ek) andalso Ek =/= []) andalso ((al_car(Ek) =:= bce_leneq) orelse (al_car(Ek) =:= bce_lelen)) andalso (al_cdr(Ek) =:= Src)) of
                true ->
                    Val = al_cdr(Ent),
                    Vn = al_nth(1, Val),
                    Nf = case (al_truthy(xa_bce_stamp_ok_p(Src, al_nth(0, Val), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Vn, al_nth(2, Val), Ctx))) of
                        true -> xa_bce_add_lelen(Dst, Vn, Dstst, Fix, Ctx);
                        false -> Fix
                    end,
                    xa_bce_copy_lelen_loop(Dst, Dstst, Src, al_cdr(Scan), Nf, Ctx);
                false -> xa_bce_copy_lelen_loop(Dst, Dstst, Src, al_cdr(Scan), Fix, Ctx)
            end
    end.

%% Match an index-plus-small-offset expression `(+ i k)` or `(fx+ i k)` (`1 <= k <= 16`) for offset-BCE proofs.
xa_bce_off_plus_k(Expr, Ctx, Mod) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso (xa_list_len(al_cdr(Expr)) =:= 2)) of
        true ->
            Hn = al_str(al_car(Expr)),
            case (((Hn =:= "fx+") orelse (Hn =:= "+")) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                true ->
                    A0 = al_nth(1, Expr),
                    A1 = al_nth(2, Expr),
                    Isfx = (Hn =:= "fx+"),
                    case (is_atom(A0) andalso is_number(A1) andalso (A1 >= 1) andalso (A1 =< 16)) of
                        true -> [Isfx, al_str(A0), A1];
                        false -> case (is_number(A0) andalso (A0 >= 1) andalso (A0 =< 16) andalso is_atom(A1)) of
                            true -> [Isfx, al_str(A1), A0];
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Record an offset BCE fact proving `i + k < len v` for loop unrolling and adjacent-element accesses.
xa_bce_add_offltlen(Iname, Vname, K, Isfx, Fix, Ctx) ->
    Ist = xa_bce_var_stamp(Iname, Ctx),
    Vst = xa_bce_var_stamp(Vname, Ctx),
    case ((Ist =:= nil orelse Ist =:= []) orelse (Vst =:= nil orelse Vst =:= [])) of
        true -> Fix;
        false -> [[[bce_offltlen | [Iname, Vname, K]] | [Ist, Vst, Isfx]] | Fix]
    end.

%% Record a relational offset BCE fact proving `i + k < n`.
xa_bce_add_offltvar(Iname, Nname, K, Isfx, Fix, Ctx) ->
    Ist = xa_bce_var_stamp(Iname, Ctx),
    Nst = xa_bce_var_stamp(Nname, Ctx),
    case ((Ist =:= nil orelse Ist =:= []) orelse (Nst =:= nil orelse Nst =:= [])) of
        true -> Fix;
        false -> [[[bce_offltvar | [Iname, Nname, K]] | [Ist, Nst, Isfx]] | Fix]
    end.

%% Match `(- (len v) k)` or `(- n k)` on the RHS of a comparison so `<` / `<=` still proves in-bounds access.
xa_bce_rhs_len_minus_k(Expr, Fix, Ctx, Mod) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso (xa_list_len(al_cdr(Expr)) =:= 2)) of
        true ->
            Hn = al_str(al_car(Expr)),
            case (((Hn =:= "fx-") orelse (Hn =:= "-")) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                true ->
                    A0 = al_nth(1, Expr),
                    K = al_nth(2, Expr),
                    case (is_number(K) andalso (K >= 1) andalso (K =< 1000000)) of
                        true ->
                            Lv = xa_bce_len_arg(A0, Ctx, Mod),
                            case (not (Lv =:= nil orelse Lv =:= [])) of
                                true -> [len | Lv];
                                false -> case (is_atom(A0) andalso al_truthy(xa_bce_ge0_p(al_str(A0), Fix, Ctx))) of
                                    true -> [var | al_str(A0)];
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Normalize a comparison builtin and branch polarity (true/false) into a canonical relational operator (`lt`/`le`/`gt`/`ge`/`eq`).
xa_bce_cmp_op(Hn, Wt) ->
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

%% Harvest BCE facts (`>= 0`, `< len`, `< var`, `< const`, `i+k < len`, minlen) from a strict `<` condition.
xa_bce_apply_lt(E1, E2, Fix, Ctx, Mod) ->
    case (is_number(E1) andalso al_truthy(xa_fixnum_fits(E1))) of
        true -> case ((E1 >= -1) andalso is_atom(E2)) of
            true ->
                F1 = xa_bce_add_ge0(al_str(E2), Fix, Ctx),
                case ((E1 >= 0) andalso (E1 < 1000000)) of
                    true -> xa_bce_add_geconst(al_str(E2), (E1 + 1), F1, Ctx);
                    false -> F1
                end;
            false ->
                Lv = case (E1 >= 0) of
                    true -> xa_bce_len_arg(E2, Ctx, Mod);
                    false -> nil
                end,
                case (Lv =:= nil orelse Lv =:= []) of
                    true -> Fix;
                    false -> xa_bce_add_minlen(Lv, (E1 + 1), Fix, Ctx)
                end
        end;
        false -> case is_atom(E1) of
            true -> Inm = al_str(E1),
            Lv_1 = xa_bce_len_arg(E2, Ctx, Mod),
            case (not (Lv_1 =:= nil orelse Lv_1 =:= [])) of
                true -> Ist = xa_bce_var_stamp(Inm, Ctx),
                xa_bce_add_lelen(Inm, Lv_1, Ist, xa_bce_add_ltlen(Inm, Lv_1, Fix, Ctx), Ctx);
                false -> case is_atom(E2) of
                    true -> xa_bce_add_ltvar(Inm, al_str(E2), Fix, Ctx);
                    false -> case (is_number(E2) andalso (E2 >= 1) andalso (E2 =< 1000000)) of
                        true -> xa_bce_add_ltconst(Inm, E2, Fix, Ctx);
                        false -> Mk = xa_bce_rhs_len_minus_k(E2, Fix, Ctx, Mod),
                        case (Mk =:= nil orelse Mk =:= []) of
                            true -> Fix;
                            false -> case (al_car(Mk) =:= len) of
                                true -> Ist_1 = xa_bce_var_stamp(Inm, Ctx),
                                xa_bce_add_lelen(Inm, al_cdr(Mk), Ist_1, xa_bce_add_ltlen(Inm, al_cdr(Mk), Fix, Ctx), Ctx);
                                false -> xa_bce_add_ltvar(Inm, al_cdr(Mk), Fix, Ctx)
                            end
                        end
                    end
                end
            end;
            false -> Okp = xa_bce_off_plus_k(E1, Ctx, Mod),
            case (Okp =:= nil orelse Okp =:= []) of
                true -> Fix;
                false ->
                    Isfx = al_nth(0, Okp),
                    Inm_1 = al_nth(1, Okp),
                    K = al_nth(2, Okp),
                    Lv_2 = xa_bce_len_arg(E2, Ctx, Mod),
                    case (not (Lv_2 =:= nil orelse Lv_2 =:= [])) of
                        true -> xa_bce_add_offltlen(Inm_1, Lv_2, K, Isfx, Fix, Ctx);
                        false -> case is_atom(E2) of
                            true -> xa_bce_add_offltvar(Inm_1, al_str(E2), K, Isfx, Fix, Ctx);
                            false -> Fix
                        end
                    end
            end
        end
    end.

%% Harvest BCE facts (`>= 0`, `<= len`, transitive `<=`, minlen, `< const`) from a non-strict `<=` condition.
xa_bce_apply_le(E1, E2, Fix, Ctx, Mod) ->
    case (is_number(E1) andalso al_truthy(xa_fixnum_fits(E1))) of
        true -> case ((E1 >= 0) andalso is_atom(E2)) of
            true ->
                F1 = xa_bce_add_ge0(al_str(E2), Fix, Ctx),
                case ((E1 >= 1) andalso (E1 =< 1000000)) of
                    true -> xa_bce_add_geconst(al_str(E2), E1, F1, Ctx);
                    false -> F1
                end;
            false ->
                Lv = case (E1 >= 1) of
                    true -> xa_bce_len_arg(E2, Ctx, Mod);
                    false -> nil
                end,
                case (Lv =:= nil orelse Lv =:= []) of
                    true -> Fix;
                    false -> xa_bce_add_minlen(Lv, E1, Fix, Ctx)
                end
        end;
        false -> case is_atom(E1) of
            true -> Inm = al_str(E1),
            Lv_1 = xa_bce_len_arg(E2, Ctx, Mod),
            case (not (Lv_1 =:= nil orelse Lv_1 =:= [])) of
                true -> xa_bce_add_lelen(Inm, Lv_1, xa_bce_var_stamp(Inm, Ctx), Fix, Ctx);
                false -> case is_atom(E2) of
                    true -> xa_bce_copy_lelen_loop(Inm, xa_bce_var_stamp(Inm, Ctx), al_str(E2), Fix, Fix, Ctx);
                    false -> case (is_number(E2) andalso (E2 >= 0) andalso (E2 < 1000000)) of
                        true -> xa_bce_add_ltconst(Inm, (E2 + 1), Fix, Ctx);
                        false -> Mk = xa_bce_rhs_len_minus_k(E2, Fix, Ctx, Mod),
                        case (Mk =:= nil orelse Mk =:= []) of
                            true -> Fix;
                            false -> case (al_car(Mk) =:= len) of
                                true -> Ist = xa_bce_var_stamp(Inm, Ctx),
                                xa_bce_add_lelen(Inm, al_cdr(Mk), Ist, xa_bce_add_ltlen(Inm, al_cdr(Mk), Fix, Ctx), Ctx);
                                false -> xa_bce_add_ltvar(Inm, al_cdr(Mk), Fix, Ctx)
                            end
                        end
                    end
                end
            end;
            false -> Fix
        end
    end.

%% Harvest non-negativity, constant lower bounds, and `n == len v` facts from an equality guard.
xa_bce_apply_eq(E1, E2, Fix, Ctx, Mod) ->
    case (is_atom(E1) andalso is_number(E2) andalso (E2 >= 0) andalso al_truthy(xa_fixnum_fits(E2))) of
        true -> F1 = xa_bce_add_ge0(al_str(E1), Fix, Ctx),
        case ((E2 >= 1) andalso (E2 =< 1000000)) of
            true -> xa_bce_add_geconst(al_str(E1), E2, F1, Ctx);
            false -> F1
        end;
        false -> case (is_atom(E2) andalso is_number(E1) andalso (E1 >= 0) andalso al_truthy(xa_fixnum_fits(E1))) of
            true -> F1_1 = xa_bce_add_ge0(al_str(E2), Fix, Ctx),
            case ((E1 >= 1) andalso (E1 =< 1000000)) of
                true -> xa_bce_add_geconst(al_str(E2), E1, F1_1, Ctx);
                false -> F1_1
            end;
            false -> Lv2 = case is_atom(E1) of
                true -> xa_bce_len_arg(E2, Ctx, Mod);
                false -> nil
            end,
            case (not (Lv2 =:= nil orelse Lv2 =:= [])) of
                true ->
                    Nst = xa_bce_var_stamp(al_str(E1), Ctx),
                    xa_bce_add_leneq(al_str(E1), Lv2, Nst, xa_bce_add_ge0(al_str(E1), Fix, Ctx), Ctx);
                false ->
                    Lv1 = case is_atom(E2) of
                        true -> xa_bce_len_arg(E1, Ctx, Mod);
                        false -> nil
                    end,
                    case (not (Lv1 =:= nil orelse Lv1 =:= [])) of
                        true ->
                            Nst_1 = xa_bce_var_stamp(al_str(E2), Ctx),
                            xa_bce_add_leneq(al_str(E2), Lv1, Nst_1, xa_bce_add_ge0(al_str(E2), Fix, Ctx), Ctx);
                        false -> Fix
                    end
            end
        end
    end.

%% Extract BCE bounds facts from an unshadowed binary comparison predicate under the given branch polarity.
xa_bce_apply_cmp(Hn, Args, Wt, Fix, Ctx, Mod) ->
    case ((not (xa_list_len(Args) =:= 2)) orelse al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
        true -> Fix;
        false ->
            Cop = xa_bce_cmp_op(Hn, Wt),
            case (Cop =:= nil orelse Cop =:= []) of
                true -> Fix;
                false ->
                    E1 = al_car(Args),
                    E2 = al_nth(1, Args),
                    case (Cop =:= lt) of
                        true -> xa_bce_apply_lt(E1, E2, Fix, Ctx, Mod);
                        false -> case (Cop =:= gt) of
                            true -> xa_bce_apply_lt(E2, E1, Fix, Ctx, Mod);
                            false -> case (Cop =:= le) of
                                true -> xa_bce_apply_le(E1, E2, Fix, Ctx, Mod);
                                false -> case (Cop =:= ge) of
                                    true -> xa_bce_apply_le(E2, E1, Fix, Ctx, Mod);
                                    false -> xa_bce_apply_eq(E1, E2, Fix, Ctx, Mod)
                                end
                            end
                        end
                    end
            end
    end.

%% Push a list of sub-conditions with a shared truth polarity onto the flow-narrowing worklist.
% -spec xa_bce_push_list(list(A), B, xa_comp_expr_pair_list(A, B)) -> xa_comp_expr_pair_list(A, B).
xa_bce_push_list(Xs, Wt, Wl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Wl;
        false -> xa_bce_push_list(al_cdr(Xs), Wt, [[al_car(Xs) | Wt] | Wl])
    end.

%% Record a flow-sensitive fact proving an immutable unboxed local variable is non-nil (`!= 7`).
xa_bce_add_nonnil(Vname, Fix, Ctx) ->
    St = xa_bce_var_stamp(Vname, Ctx),
    case (St =:= nil orelse St =:= []) of
        true -> Fix;
        false -> [[[bce_nonnil | Vname] | St] | Fix]
    end.

%% Check whether an expression is a stamped local variable currently proven non-nil (`!= 7`).
xa_bce_nonnil_p(Expr, Ctx) ->
    Fix = xa_fnctx_xfcfix(Ctx),
    case (al_null(is_atom(Expr)) orelse (Fix =:= nil orelse Fix =:= [])) of
        true -> nil;
        false ->
            Vn = al_str(Expr),
            St = xa_lex_lookup([bce_nonnil | Vn], Fix),
            case (not (St =:= nil orelse St =:= [])) of true -> xa_bce_stamp_ok_p(Vn, St, Ctx); false -> nil end
    end.

%% Record a flow-sensitive fact proving an immutable unboxed local variable is a boxed vector (tag 5, subtag 104).
xa_bce_add_bvec(Vname, Fix, Ctx) ->
    St = xa_bce_var_stamp(Vname, Ctx),
    case (St =:= nil orelse St =:= []) of
        true -> Fix;
        false -> [[[bce_bvec | Vname] | St] | Fix]
    end.

%% Check whether an expression is a stamped local variable proven to be a boxed vector (subtag 104) under `-O2`.
xa_bce_bvec_p(Expr, Ctx, Mod) ->
    case (al_null(xa_cmod_o2_p(Mod)) orelse al_null(is_atom(Expr))) of
        true -> nil;
        false ->
            Fix = xa_fnctx_xfcfix(Ctx),
            case (Fix =:= nil orelse Fix =:= []) of
                true -> nil;
                false ->
                    Vn = al_str(Expr),
                    St = xa_lex_lookup([bce_bvec | Vn], Fix),
                    case (not (St =:= nil orelse St =:= [])) of true -> xa_bce_stamp_ok_p(Vn, St, Ctx); false -> nil end
            end
    end.

%% Check whether a builtin name is an unshadowed unary car/cdr accessor whose success on a non-nil value proves `pair`.
xa_narrow_carcdr_p(Hn) ->
    ((Hn =:= "car") orelse (Hn =:= "cdr") orelse (Hn =:= "caar") orelse (Hn =:= "cadr") orelse (Hn =:= "cdar") orelse (Hn =:= "cddr")).

%% Check whether a builtin name is a unary predicate/accessor whose argument evaluates unconditionally.
xa_narrow_uncond_unary_p(Hn) ->
    ((Hn =:= "not") orelse (Hn =:= "null") orelse (Hn =:= "pairp") orelse (Hn =:= "symbolp") orelse (Hn =:= "numberp") orelse (Hn =:= "stringp") orelse (Hn =:= "vecp") orelse (Hn =:= "mapp")).

%% Check whether a builtin name is a binary comparison/arithmetic op whose both operands evaluate unconditionally.
xa_narrow_uncond_bin_p(Hn) ->
    ((Hn =:= "eq") orelse (Hn =:= "equal") orelse (Hn =:= "=") orelse (Hn =:= "<") orelse (Hn =:= ">") orelse (Hn =:= "<=") orelse (Hn =:= ">=") orelse (Hn =:= "fx=") orelse (Hn =:= "fx<") orelse (Hn =:= "fx>") orelse (Hn =:= "fx<=") orelse (Hn =:= "fx>=") orelse (Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fx*")).

%% Tail-recursively narrow non-nil locals to `pair` when a test unconditionally evaluates `(car/cdr v)` before branching.
xa_narrow_must_carcdr_loop(Wl, Fix, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Fix;
        false ->
            E = al_car(Wl),
            Rem = al_cdr(Wl),
            case (al_null((is_list(E) andalso E =/= [])) orelse al_null(is_atom(al_car(E)))) of
                true -> xa_narrow_must_carcdr_loop(Rem, Fix, Ctx, Mod);
                false ->
                    Hn = al_str(al_car(E)),
                    Args = al_cdr(E),
                    case (al_truthy(xa_narrow_carcdr_p(Hn)) andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                        true -> A0 = al_car(Args),
                        Nfix = case (is_atom(A0) andalso al_truthy(xa_bce_nonnil_p(A0, Ctx))) of
                            true ->
                                Vn = al_str(A0),
                                Cur = xa_lex_lookup(Vn, Fix),
                                case ((Cur =:= nil orelse Cur =:= []) orelse (Cur =:= 0)) of
                                    true -> [[Vn | "pair"] | Fix];
                                    false -> Fix
                                end;
                            false -> Fix
                        end,
                        xa_narrow_must_carcdr_loop([A0 | Rem], Nfix, Ctx, Mod);
                        false -> case (((Hn =:= "and") orelse (Hn =:= "or")) andalso (is_list(Args) andalso Args =/= [])) of
                            true -> xa_narrow_must_carcdr_loop([al_car(Args) | Rem], Fix, Ctx, Mod);
                            false -> case (al_truthy(xa_narrow_uncond_unary_p(Hn)) andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                                true -> xa_narrow_must_carcdr_loop([al_car(Args) | Rem], Fix, Ctx, Mod);
                                false -> case (al_truthy(xa_narrow_uncond_bin_p(Hn)) andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_null(al_cdr(al_cdr(Args))) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                                    true -> xa_narrow_must_carcdr_loop([al_car(Args) | [al_nth(1, Args) | Rem]], Fix, Ctx, Mod);
                                    false -> xa_narrow_must_carcdr_loop(Rem, Fix, Ctx, Mod)
                                end
                            end
                        end
                    end
            end
    end.

%% Worklist pass that decomposes `and`/`or`/`not`/`null`, type predicates, and comparisons to narrow types and BCE facts.
xa_narrow_fix_loop(Wl, Fix, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Fix;
        false ->
            Item = al_car(Wl),
            Rem = al_cdr(Wl),
            E = case (is_list(Item) andalso Item =/= []) of
                true -> al_car(Item);
                false -> Item
            end,
            Wt = case (is_list(Item) andalso Item =/= []) of
                true -> al_cdr(Item);
                false -> true
            end,
            case (al_truthy(Wt) andalso is_atom(E) andalso (not (E =:= true)) andalso (not (E =:= nil orelse E =:= []))) of
                true -> Vn = al_str(E),
                Cur = xa_lex_lookup(Vn, Fix),
                Nfix = case ((Cur =:= nil orelse Cur =:= []) orelse (Cur =:= 0)) of
                    true -> xa_bce_add_nonnil(Vn, Fix, Ctx);
                    false -> Fix
                end,
                xa_narrow_fix_loop(Rem, Nfix, Ctx, Mod);
                false -> case (al_null((is_list(E) andalso E =/= [])) orelse al_null(is_atom(al_car(E)))) of
                    true -> xa_narrow_fix_loop(Rem, Fix, Ctx, Mod);
                    false -> Hn = al_str(al_car(E)),
                    Args = al_cdr(E),
                    case (al_truthy(Wt) andalso (Hn =:= "and")) of
                        true -> xa_narrow_fix_loop(xa_bce_push_list(lists:reverse(Args), true, Rem), Fix, Ctx, Mod);
                        false -> case ((Wt =:= nil orelse Wt =:= []) andalso (Hn =:= "or")) of
                            true -> xa_narrow_fix_loop(xa_bce_push_list(lists:reverse(Args), nil, Rem), Fix, Ctx, Mod);
                            false -> case (((Hn =:= "not") orelse (Hn =:= "null")) andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                                true -> xa_narrow_fix_loop([[al_car(Args) | (Wt =:= nil orelse Wt =:= [])] | Rem], Fix, Ctx, Mod);
                                false -> Nt = case (al_truthy(Wt) andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                                    true -> xa_narrow_pred_type(Hn);
                                    false -> nil
                                end,
                                case ((not (Nt =:= nil orelse Nt =:= [])) andalso is_atom(al_car(Args))) of
                                    true ->
                                        Vn_1 = al_str(al_car(Args)),
                                        Nfix_1 = case (al_null(al_null(xa_lex_lookup(Vn_1, xa_fnctx_xfcenv(Ctx)))) andalso al_null(xa_avl_get(Vn_1, xa_fnctx_xfcmut(Ctx))) andalso al_truthy(begin
    Cur_1 = xa_lex_lookup(Vn_1, Fix),
    ((Cur_1 =:= nil orelse Cur_1 =:= []) orelse (Cur_1 =:= 0))
end)) of
                                            true -> [[Vn_1 | Nt] | Fix];
                                            false -> Fix
                                        end,
                                        xa_narrow_fix_loop(Rem, Nfix_1, Ctx, Mod);
                                    false -> xa_narrow_fix_loop(Rem, xa_bce_apply_cmp(Hn, Args, Wt, Fix, Ctx, Mod), Ctx, Mod)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Derive a narrowed context carrying type and BCE facts implied when a branch test evaluates truthy.
xa_narrow_ctx_for_test(Tst, Ctx, Mod) ->
    Oldfix = xa_fnctx_xfcfix(Ctx),
    Fix1 = xa_narrow_fix_loop([[Tst | true]], Oldfix, Ctx, Mod),
    Newfix = case ((is_list(Tst) andalso Tst =/= []) andalso (not (Oldfix =:= nil orelse Oldfix =:= []))) of
        true -> xa_narrow_must_carcdr_loop([Tst], Fix1, Ctx, Mod);
        false -> Fix1
    end,
    case (Newfix =:= Oldfix) of
        true -> Ctx;
        false -> xa_ctx_with_fix(Ctx, Newfix)
    end.

%% Derive a narrowed context carrying BCE facts implied when a branch test evaluates falsy.
xa_narrow_ctx_for_false(Tst, Ctx, Mod) ->
    Oldfix = xa_fnctx_xfcfix(Ctx),
    Fix1 = xa_narrow_fix_loop([[Tst]], Oldfix, Ctx, Mod),
    Newfix = case ((is_list(Tst) andalso Tst =/= []) andalso (not (Oldfix =:= nil orelse Oldfix =:= []))) of
        true -> xa_narrow_must_carcdr_loop([Tst], Fix1, Ctx, Mod);
        false -> Fix1
    end,
    case (Newfix =:= Oldfix) of
        true -> Ctx;
        false -> xa_ctx_with_fix(Ctx, Newfix)
    end.

%% Check whether a variable name appears among a list of `let` binding pairs (used to detect shadowing).
xa_bce_name_in_bnds_p(Nm, Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> nil;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso is_atom(al_car(B)) andalso (al_str(al_car(B)) =:= Nm)) of
                true -> true;
                false -> xa_bce_name_in_bnds_p(Nm, al_cdr(Bnds))
            end
    end.

%% Check whether a variable name appears in a list of normalized binding tuples.
xa_bce_name_in_pairs_p(Nm, Pairs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Pairs)) =:= Nm) of
            true -> true;
            false -> xa_bce_name_in_pairs_p(Nm, al_cdr(Pairs))
        end
    end.

%% Detect an unshadowed indexed container read `(at/byte/vec-ref v i)` whose success proves `i < len v` afterward.
xa_bce_add_bnd_read_pair(Urhs, Ctx, Mod) ->
    case (al_null((is_list(Urhs) andalso Urhs =/= [])) orelse al_null(is_atom(al_car(Urhs))) orelse (not (xa_list_len(al_cdr(Urhs)) =:= 2))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Urhs)),
            case al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) of
                true -> nil;
                false ->
                    A0 = al_nth(1, Urhs),
                    A1 = al_nth(2, Urhs),
                    case (al_null(is_atom(A0)) orelse al_null(is_atom(A1))) of
                        true -> nil;
                        false -> case ((Hn =:= "byte") orelse (Hn =:= "char-code-at") orelse (Hn =:= "vec-ref") orelse (Hn =:= "i64-vec-ref") orelse (Hn =:= "f64-vec-ref") orelse (Hn =:= "f32-vec-ref") orelse (Hn =:= "i32-vec-ref") orelse (Hn =:= "u8-vec-ref")) of
                            true -> [al_str(A1) | al_str(A0)];
                            false -> case (Hn =:= "at") of
                                true -> T0 = xa_expr_type(A0, Ctx, Mod),
                                case ((T0 =:= "str") orelse (T0 =:= "vec") orelse (T0 =:= "i64-vec") orelse (T0 =:= "f64-vec") orelse (T0 =:= "f32-vec") orelse (T0 =:= "i32-vec") orelse (T0 =:= "u8-vec") orelse al_truthy(xa_boxed_vec_type_p(T0, Mod))) of
                                    true -> [al_str(A1) | al_str(A0)];
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Transfer `i + k < len v` / `i + k < n` facts onto a new local bound to `i + k` when `i` is non-negative and bounded.
xa_bce_inherit_off_loop(Vname, Vst, Iname, K, Scan, Fix, CtxRhs) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> Fix;
        false ->
            Ent = al_car(Scan),
            Ek = al_car(Ent),
            case (is_list(Ek) andalso Ek =/= []) of
                true ->
                    case ((al_car(Ek) =:= bce_offltlen) andalso al_pairp(al_cdr(Ek)) andalso (al_nth(0, al_cdr(Ek)) =:= Iname)) of
                        true -> Kd = al_cdr(Ek),
                        Kp = al_nth(2, Kd),
                        Val = al_cdr(Ent),
                        Nf = case ((Kp >= K) andalso al_truthy(xa_bce_stamp_ok_p(Iname, al_nth(0, Val), CtxRhs)) andalso al_truthy(xa_bce_stamp_ok_p(al_nth(1, Kd), al_nth(1, Val), CtxRhs)) andalso (al_null(al_nth(2, Val)) orelse al_truthy(xa_bce_var_bounded_p(Iname, xa_fnctx_xfcfix(CtxRhs), CtxRhs)))) of
                            true -> [[[bce_lelen | Vname] | [Vst, al_nth(1, Kd), al_nth(1, Val)]] | [[[bce_ltlen | [Vname | al_nth(1, Kd)]] | [Vst | al_nth(1, Val)]] | Fix]];
                            false -> Fix
                        end,
                        xa_bce_inherit_off_loop(Vname, Vst, Iname, K, al_cdr(Scan), Nf, CtxRhs);
                        false -> case ((al_car(Ek) =:= bce_offltvar) andalso al_pairp(al_cdr(Ek)) andalso (al_nth(0, al_cdr(Ek)) =:= Iname)) of
                            true -> Kd_1 = al_cdr(Ek),
                            Kp_1 = al_nth(2, Kd_1),
                            Val_1 = al_cdr(Ent),
                            Nf_1 = case ((Kp_1 >= K) andalso al_truthy(xa_bce_stamp_ok_p(Iname, al_nth(0, Val_1), CtxRhs)) andalso al_truthy(xa_bce_stamp_ok_p(al_nth(1, Kd_1), al_nth(1, Val_1), CtxRhs)) andalso (al_null(al_nth(2, Val_1)) orelse al_truthy(xa_bce_var_bounded_p(Iname, xa_fnctx_xfcfix(CtxRhs), CtxRhs)))) of
                                true -> [[[bce_ltvar | [Vname | al_nth(1, Kd_1)]] | [Vst | al_nth(1, Val_1)]] | Fix];
                                false -> Fix
                            end,
                            xa_bce_inherit_off_loop(Vname, Vst, Iname, K, al_cdr(Scan), Nf_1, CtxRhs);
                            false -> xa_bce_inherit_off_loop(Vname, Vst, Iname, K, al_cdr(Scan), Fix, CtxRhs)
                        end
                    end;
                false -> xa_bce_inherit_off_loop(Vname, Vst, Iname, K, al_cdr(Scan), Fix, CtxRhs)
            end
    end.

%% Augment the fix/BCE table on a new local binding from non-negative literals, `(len v)`, successful reads, or `i + k` offsets.
xa_bce_add_bnd_chk(Vname, Loc, Rhs, CtxRhs, CurEnv, CurFix, Shadp, Mod) ->
    Fix0 = xa_uq_fix_extend(Vname, Rhs, xa_cg_arena_depth(CtxRhs), CurFix),
    Urhs = case al_truthy(xa_uq_wrap_p(Rhs)) of
        true -> al_nth(1, al_cdr(Rhs));
        false -> Rhs
    end,
    Chkctx = xa_ctx_with_fix(xa_ctx_with_env(CtxRhs, CurEnv), Fix0),
    Vst = xa_bce_var_stamp(Vname, Chkctx),
    case (Vst =:= nil orelse Vst =:= []) of
        true -> Fix0;
        false -> case (is_number(Urhs) andalso (Urhs >= 0) andalso al_truthy(xa_fixnum_fits(Urhs))) of
            true -> [[[bce_ge0 | Vname] | Vst] | Fix0];
            false -> Lv = xa_bce_len_arg(Urhs, CtxRhs, Mod),
            case (not (Lv =:= nil orelse Lv =:= [])) of
                true ->
                    F1 = [[[bce_ge0 | Vname] | Vst] | Fix0],
                    case al_truthy(Shadp) of
                        true -> F1;
                        false -> xa_bce_add_leneq(Vname, Lv, Vst, F1, CtxRhs)
                    end;
                false ->
                    Rp = xa_bce_add_bnd_read_pair(Urhs, CtxRhs, Mod),
                    case (not (Rp =:= nil orelse Rp =:= [])) of
                        true -> xa_bce_add_ltlen(al_car(Rp), al_cdr(Rp), Fix0, CtxRhs);
                        false ->
                            Okp = xa_bce_off_plus_k(Urhs, CtxRhs, Mod),
                            case (Okp =:= nil orelse Okp =:= []) of
                                true -> Fix0;
                                false ->
                                    Inm = al_nth(1, Okp),
                                    K = al_nth(2, Okp),
                                    Rfix = xa_fnctx_xfcfix(CtxRhs),
                                    case ((xa_lex_lookup(Inm, Rfix) =:= 1) andalso al_truthy(xa_bce_ge0_p(Inm, Rfix, CtxRhs)) andalso (al_null(al_nth(0, Okp)) orelse al_truthy(xa_bce_var_bounded_p(Inm, Rfix, CtxRhs)))) of
                                        true ->
                                            F1_1 = [[[bce_ge0 | Vname] | Vst] | Fix0],
                                            xa_bce_inherit_off_loop(Vname, Vst, Inm, K, Rfix, F1_1, CtxRhs);
                                        false -> Fix0
                                    end
                            end
                    end
            end
        end
    end.

%% Convenience wrapper around `xa-bce-add-bnd-chk` when the bound length source is not shadowed in the same `let`.
xa_bce_add_bnd(Vname, Loc, Rhs, CtxRhs, CurEnv, CurFix, Mod) ->
    xa_bce_add_bnd_chk(Vname, Loc, Rhs, CtxRhs, CurEnv, CurFix, nil, Mod).

%% Iteratively propagate BCE and FBIP uniqueness facts for all parallel `let` bindings while respecting mutual shadowing.
xa_bce_narrow_let_loop(Bnds, Allbnds, Origctx, Origfix, Ctx, Mod) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Ctx;
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B)))) of
                true -> xa_bce_narrow_let_loop(al_cdr(Bnds), Allbnds, Origctx, Origfix, Ctx, Mod);
                false ->
                    Vn = al_str(al_car(B)),
                    case al_truthy(xa_bce_name_in_bnds_p(Vn, al_cdr(Bnds))) of
                        true -> xa_bce_narrow_let_loop(al_cdr(Bnds), Allbnds, Origctx, Origfix, Ctx, Mod);
                        false ->
                            Loc = xa_lex_lookup(Vn, xa_fnctx_xfcenv(Ctx)),
                            Rhsctx = xa_ctx_with_fix(Origctx, Origfix),
                            Rhs = al_nth(1, B),
                            Urhs = case al_truthy(xa_uq_wrap_p(Rhs)) of
                                true -> al_nth(1, al_cdr(Rhs));
                                false -> Rhs
                            end,
                            Lv = xa_bce_len_arg(Urhs, Rhsctx, Mod),
                            Shadp = case (Lv =:= nil orelse Lv =:= []) of
                                true -> nil;
                                false -> xa_bce_name_in_bnds_p(Lv, Allbnds)
                            end,
                            Nfix = xa_bce_add_bnd_chk(Vn, Loc, Rhs, Rhsctx, xa_fnctx_xfcenv(Ctx), xa_fnctx_xfcfix(Ctx), Shadp, Mod),
                            xa_bce_narrow_let_loop(al_cdr(Bnds), Allbnds, Origctx, Origfix, xa_ctx_with_fix(Ctx, Nfix), Mod)
                    end
            end
    end.

%% Entry point to enrich a `let` body context with BCE and uniqueness facts derived from all binding RHS expressions.
xa_bce_narrow_let(Bnds, Origctx, Origfix, Ctx, Mod) ->
    xa_bce_narrow_let_loop(Bnds, Bnds, Origctx, Origfix, Ctx, Mod).

%% Query whether a local variable has a valid unshadowed BCE proof of non-negativity (`>= 0`).
xa_bce_ge0_p(Iname, Fix, Ctx) ->
    St = xa_lex_lookup([bce_ge0 | Iname], Fix),
    xa_bce_stamp_ok_p(Iname, St, Ctx).

%% Check whether variable `n` is proven to satisfy `n == len v` or `n <= len v` for target container `v`.
xa_bce_n_has_v_loop(Nname, Vname, Scan, Ctx) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Scan),
            Ek = al_car(Ent),
            case ((is_list(Ek) andalso Ek =/= []) andalso ((al_car(Ek) =:= bce_leneq) orelse (al_car(Ek) =:= bce_lelen)) andalso (al_cdr(Ek) =:= Nname)) of
                true ->
                    Val = al_cdr(Ent),
                    case ((al_nth(1, Val) =:= Vname) andalso al_truthy(xa_bce_stamp_ok_p(Nname, al_nth(0, Val), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Vname, al_nth(2, Val), Ctx))) of
                        true -> true;
                        false -> xa_bce_n_has_v_loop(Nname, Vname, al_cdr(Scan), Ctx)
                    end;
                false -> xa_bce_n_has_v_loop(Nname, Vname, al_cdr(Scan), Ctx)
            end
    end.

%% Check whether a variable has any valid upper bound (container length or constant) preventing fixnum overflow on `+ k`.
xa_bce_n_has_any_len_p(Nname, Scan, Ctx) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Scan),
            Ek = al_car(Ent),
            case (is_list(Ek) andalso Ek =/= []) of
                true ->
                    Tag = al_car(Ek),
                    case (((Tag =:= bce_leneq) orelse (Tag =:= bce_lelen)) andalso (al_cdr(Ek) =:= Nname)) of
                        true -> Val = al_cdr(Ent),
                        case (al_truthy(xa_bce_stamp_ok_p(Nname, al_nth(0, Val), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(al_nth(1, Val), al_nth(2, Val), Ctx))) of
                            true -> true;
                            false -> xa_bce_n_has_any_len_p(Nname, al_cdr(Scan), Ctx)
                        end;
                        false -> case ((Tag =:= bce_ltlen) andalso al_pairp(al_cdr(Ek)) andalso (al_car(al_cdr(Ek)) =:= Nname)) of
                            true -> Val_1 = al_cdr(Ent),
                            case (al_truthy(xa_bce_stamp_ok_p(Nname, al_car(Val_1), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(al_cdr(al_cdr(Ek)), al_cdr(Val_1), Ctx))) of
                                true -> true;
                                false -> xa_bce_n_has_any_len_p(Nname, al_cdr(Scan), Ctx)
                            end;
                            false -> case ((Tag =:= bce_ltconst) andalso (al_cdr(Ek) =:= Nname)) of
                                true -> case al_truthy(xa_bce_stamp_ok_p(Nname, al_car(al_cdr(Ent)), Ctx)) of
                                    true -> true;
                                    false -> xa_bce_n_has_any_len_p(Nname, al_cdr(Scan), Ctx)
                                end;
                                false -> xa_bce_n_has_any_len_p(Nname, al_cdr(Scan), Ctx)
                            end
                        end
                    end;
                false -> xa_bce_n_has_any_len_p(Nname, al_cdr(Scan), Ctx)
            end
    end.

%% Scan BCE facts to prove a variable has a small upper bound (direct length, constant, or via a bounded variable).
xa_bce_var_bounded_loop(Iname, Scan, Allfix, Ctx) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Scan),
            Ek = al_car(Ent),
            case (is_list(Ek) andalso Ek =/= []) of
                true ->
                    Tag = al_car(Ek),
                    case (((Tag =:= bce_leneq) orelse (Tag =:= bce_lelen)) andalso (al_cdr(Ek) =:= Iname)) of
                        true -> Val = al_cdr(Ent),
                        case (al_truthy(xa_bce_stamp_ok_p(Iname, al_nth(0, Val), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(al_nth(1, Val), al_nth(2, Val), Ctx))) of
                            true -> true;
                            false -> xa_bce_var_bounded_loop(Iname, al_cdr(Scan), Allfix, Ctx)
                        end;
                        false -> case ((Tag =:= bce_ltlen) andalso al_pairp(al_cdr(Ek)) andalso (al_car(al_cdr(Ek)) =:= Iname)) of
                            true -> Val_1 = al_cdr(Ent),
                            case (al_truthy(xa_bce_stamp_ok_p(Iname, al_car(Val_1), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(al_cdr(al_cdr(Ek)), al_cdr(Val_1), Ctx))) of
                                true -> true;
                                false -> xa_bce_var_bounded_loop(Iname, al_cdr(Scan), Allfix, Ctx)
                            end;
                            false -> case ((Tag =:= bce_ltconst) andalso (al_cdr(Ek) =:= Iname)) of
                                true -> case al_truthy(xa_bce_stamp_ok_p(Iname, al_car(al_cdr(Ent)), Ctx)) of
                                    true -> true;
                                    false -> xa_bce_var_bounded_loop(Iname, al_cdr(Scan), Allfix, Ctx)
                                end;
                                false -> case ((Tag =:= bce_ltvar) andalso al_pairp(al_cdr(Ek)) andalso (al_car(al_cdr(Ek)) =:= Iname)) of
                                    true -> Nnm = al_cdr(al_cdr(Ek)),
                                    Pair = al_cdr(Ent),
                                    case (al_truthy(xa_bce_stamp_ok_p(Iname, al_car(Pair), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Nnm, al_cdr(Pair), Ctx)) andalso al_truthy(xa_bce_n_has_any_len_p(Nnm, Allfix, Ctx))) of
                                        true -> true;
                                        false -> xa_bce_var_bounded_loop(Iname, al_cdr(Scan), Allfix, Ctx)
                                    end;
                                    false -> xa_bce_var_bounded_loop(Iname, al_cdr(Scan), Allfix, Ctx)
                                end
                            end
                        end
                    end;
                false -> xa_bce_var_bounded_loop(Iname, al_cdr(Scan), Allfix, Ctx)
            end
    end.

%% Predicate proving an index variable is bounded above so `fx+ i k` cannot wrap around fixnum limits.
xa_bce_var_bounded_p(Iname, Fix, Ctx) ->
    xa_bce_var_bounded_loop(Iname, Fix, Fix, Ctx).

%% Prove `i < len v` transitively by matching `i < n` against a recorded `n <= len v` fact.
xa_bce_ltvar_matches_v_loop(Vname, Iname, Scan, Allfix, Ctx) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Scan),
            K = al_car(Ent),
            case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= bce_ltvar) andalso al_pairp(al_cdr(K)) andalso (al_car(al_cdr(K)) =:= Iname)) of
                true ->
                    Nnm = al_cdr(al_cdr(K)),
                    Pair = al_cdr(Ent),
                    case (al_truthy(xa_bce_stamp_ok_p(Iname, al_car(Pair), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Nnm, al_cdr(Pair), Ctx)) andalso al_truthy(xa_bce_n_has_v_loop(Nnm, Vname, Allfix, Ctx))) of
                        true -> true;
                        false -> xa_bce_ltvar_matches_v_loop(Vname, Iname, al_cdr(Scan), Allfix, Ctx)
                    end;
                false -> xa_bce_ltvar_matches_v_loop(Vname, Iname, al_cdr(Scan), Allfix, Ctx)
            end
    end.

%% Prove `i + k < len v` from `bce_offltlen` or transitive `bce_offltvar` facts with stronger-or-equal offset.
xa_bce_off_inbounds_loop(Vname, Iname, K, Scan, Allfix, Ctx) ->
    case (Scan =:= nil orelse Scan =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Scan),
            Ek = al_car(Ent),
            case (is_list(Ek) andalso Ek =/= []) of
                true ->
                    Tag = al_car(Ek),
                    case ((Tag =:= bce_offltlen) andalso al_pairp(al_cdr(Ek)) andalso (al_nth(0, al_cdr(Ek)) =:= Iname)) of
                        true -> Kd = al_cdr(Ek),
                        Val = al_cdr(Ent),
                        case ((al_nth(1, Kd) =:= Vname) andalso (al_nth(2, Kd) >= K) andalso al_truthy(xa_bce_stamp_ok_p(Iname, al_nth(0, Val), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Vname, al_nth(1, Val), Ctx)) andalso (al_null(al_nth(2, Val)) orelse al_truthy(xa_bce_var_bounded_p(Iname, Allfix, Ctx)))) of
                            true -> true;
                            false -> xa_bce_off_inbounds_loop(Vname, Iname, K, al_cdr(Scan), Allfix, Ctx)
                        end;
                        false -> case ((Tag =:= bce_offltvar) andalso al_pairp(al_cdr(Ek)) andalso (al_nth(0, al_cdr(Ek)) =:= Iname)) of
                            true -> Kd_1 = al_cdr(Ek),
                            Nnm = al_nth(1, Kd_1),
                            Val_1 = al_cdr(Ent),
                            case ((al_nth(2, Kd_1) >= K) andalso al_truthy(xa_bce_stamp_ok_p(Iname, al_nth(0, Val_1), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Nnm, al_nth(1, Val_1), Ctx)) andalso (al_null(al_nth(2, Val_1)) orelse al_truthy(xa_bce_var_bounded_p(Iname, Allfix, Ctx))) andalso al_truthy(xa_bce_n_has_v_loop(Nnm, Vname, Allfix, Ctx))) of
                                true -> true;
                                false -> xa_bce_off_inbounds_loop(Vname, Iname, K, al_cdr(Scan), Allfix, Ctx)
                            end;
                            false -> xa_bce_off_inbounds_loop(Vname, Iname, K, al_cdr(Scan), Allfix, Ctx)
                        end
                    end;
                false -> xa_bce_off_inbounds_loop(Vname, Iname, K, al_cdr(Scan), Allfix, Ctx)
            end
    end.

%% Top-level BCE query proving a container access `(v, i)` is provably in-bounds for constant, variable, or `i + k` indices.
xa_bce_inbounds_p(Vexpr, Iexpr, Ctx, Mod) ->
    case al_null(is_atom(Vexpr)) of
        true -> nil;
        false ->
            Vname = al_str(Vexpr),
            case al_null(xa_bce_var_stamp(Vname, Ctx)) of
                true -> nil;
                false ->
                    Fix = xa_fnctx_xfcfix(Ctx),
                    case (is_number(Iexpr) andalso (Iexpr >= 0) andalso (Iexpr =< 1000000)) of
                        true -> Ml = xa_lex_lookup([bce_minlen | Vname], Fix),
                        case (not (Ml =:= nil orelse Ml =:= [])) of true -> case al_truthy(xa_bce_stamp_ok_p(Vname, al_car(Ml), Ctx)) of true -> (Iexpr < al_cdr(Ml)); false -> nil end; false -> nil end;
                        false -> case is_atom(Iexpr) of
                            true -> case al_null(xa_expr_fixnum_p(Iexpr, Ctx, Mod)) of
                                true -> nil;
                                false ->
                                    Iname = al_str(Iexpr),
                                    case al_null(xa_bce_ge0_p(Iname, Fix, Ctx)) of
                                        true -> nil;
                                        false ->
                                            Lt = xa_lex_lookup([bce_ltlen | [Iname | Vname]], Fix),
                                            case ((not (Lt =:= nil orelse Lt =:= [])) andalso al_truthy(xa_bce_stamp_ok_p(Iname, al_car(Lt), Ctx)) andalso al_truthy(xa_bce_stamp_ok_p(Vname, al_cdr(Lt), Ctx))) of
                                                true -> true;
                                                false -> xa_bce_ltvar_matches_v_loop(Vname, Iname, Fix, Fix, Ctx)
                                            end
                                    end
                            end;
                            false -> Okp = xa_bce_off_plus_k(Iexpr, Ctx, Mod),
                            case (Okp =:= nil orelse Okp =:= []) of
                                true -> nil;
                                false ->
                                    Iname_1 = al_nth(1, Okp),
                                    K = al_nth(2, Okp),
                                    case (al_null(xa_lex_lookup(Iname_1, xa_fnctx_xfcenv(Ctx))) orelse (not (xa_lex_lookup(Iname_1, Fix) =:= 1))) of
                                        true -> nil;
                                        false -> case al_null(xa_bce_ge0_p(Iname_1, Fix, Ctx)) of
                                            true -> nil;
                                            false -> xa_bce_off_inbounds_loop(Vname, Iname_1, K, Fix, Fix, Ctx)
                                        end
                                    end
                            end
                        end
                    end
            end
    end.

%% Tail-recursively count AST pairs and `vec-len`/`vec-ref`/`at`/`len` uses of `vn` inside `thn` to gate `-O2` `vecp` splitting.
xa_cg_vecp_split_scan(Wl, Vn, Pairs, Uses) ->
    case (Pairs > 200) of
        true -> nil;
        false -> case (Wl =:= nil orelse Wl =:= []) of
            true -> (Uses >= 2);
            false -> E = al_car(Wl),
            Rem = al_cdr(Wl),
            case (is_list(E) andalso E =/= []) of
                true ->
                    Hd = al_car(E),
                    Tl = al_cdr(E),
                    Isvop = case is_atom(Hd) of true -> case (is_list(Tl) andalso Tl =/= []) of true -> case is_atom(al_car(Tl)) of true -> case (al_str(al_car(Tl)) =:= Vn) of true -> begin
                        Hn = al_str(Hd),
                        ((Hn =:= "vec-len") orelse (Hn =:= "vec-ref") orelse (Hn =:= "len") orelse (Hn =:= "at"))
                    end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
                    xa_cg_vecp_split_scan([Hd | [Tl | Rem]], Vn, (Pairs + 1), case al_truthy(Isvop) of
    true -> (Uses + 1);
    false -> Uses
end);
                false -> xa_cg_vecp_split_scan(Rem, Vn, Pairs, Uses)
            end
        end
    end.

%% Extract immutable unboxed local symbol `v` when `tst` is `(vecp v)` eligible for `-O2` subtag-104 fast-path splitting.
xa_cg_if_vecp_split_var(Tst, Thn, Ctx, Mod) ->
    case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_lex_lookup('__vecp_nosplit', xa_fnctx_xfcfix(Ctx))) andalso (is_list(Tst) andalso Tst =/= []) andalso is_atom(al_car(Tst)) andalso (al_str(al_car(Tst)) =:= "vecp") andalso al_pairp(al_cdr(Tst)) andalso al_null(al_cdr(al_cdr(Tst))) andalso is_atom(al_nth(1, Tst)) andalso al_truthy(xa_unshadowed_builtin_p("vecp", Ctx, Mod))) of
        true ->
            V = al_nth(1, Tst),
            case (al_truthy(xa_atom_in_p(V, Ctx)) andalso al_null(xa_static_tag5p_fold(104, V, Ctx, Mod)) andalso (not al_null(xa_bce_var_stamp(al_str(V), Ctx))) andalso al_truthy(xa_cg_vecp_split_scan([Thn], al_str(V), 0, 0))) of
                true -> V;
                false -> nil
            end;
        false -> nil
    end.

%% Compile `(if (vecp v) thn els)` with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
xa_cg_if_vecp_split(V, Tst, Thn, Els, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Lp1 = xa_cmod_label(".Le", Mod),
    Lels = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lvr", al_cdr(Lp1)),
    Lraw = al_car(Lp2),
    Lp3 = xa_cmod_label(".Lvt", al_cdr(Lp2)),
    Lrawthn = al_car(Lp3),
    M0 = xa_emit_atom_into(V, 0, Ctx, al_cdr(Lp3)),
    M1 = xa_emit(M0, lea_rm(1, 0, -5), test_ri(1, 7), jcc("ne", Lels), mov_rm(1, 0, -5), and_ri(1, 248), cmp_ri(1, 104), jcc("ne", Lraw)),
    CtxThn = xa_narrow_ctx_for_test(Tst, Ctx, M1),
    FixNs = [['__vecp_nosplit' | true] | xa_fnctx_xfcfix(CtxThn)],
    CtxBvec = xa_ctx_with_fix(CtxThn, xa_bce_add_bvec(al_str(V), FixNs, CtxThn)),
    Rthn = xa_cg_expr(Thn, Intail, CtxBvec, M1),
    Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rthn), xa_fnctx_xfcfix(Ctx)),
    case (Intail =:= true) of
        true ->
            Mraw = xa_emit(al_cdr(Rthn), label(Lraw), cmp_ri(1, 120), jcc("e", Lrawthn), cmp_ri(1, 152), jcc("ne", Lels), label(Lrawthn)),
            CtxRaw = xa_ctx_with_fix(Ctx2, FixNs),
            Rraw = xa_cg_expr(Thn, Intail, CtxRaw, Mraw),
            Ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rraw), xa_fnctx_xfcfix(Ctx)),
            CtxEls = xa_narrow_ctx_for_false(Tst, Ctx3, al_cdr(Rraw)),
            Rels = xa_cg_if_tail_alt(Els, Lels, CtxEls, al_cdr(Rraw)),
            [xa_ctx_with_fix(al_car(Rels), xa_fnctx_xfcfix(Ctx)) | al_cdr(Rels)];
        false ->
            Ldp = xa_cmod_label(".Ld", al_cdr(Rthn)),
            Ldone = al_car(Ldp),
            Mraw_1 = xa_emit(al_cdr(Ldp), jmp(Ldone), label(Lraw), cmp_ri(1, 120), jcc("e", Lrawthn), cmp_ri(1, 152), jcc("ne", Lels), label(Lrawthn)),
            CtxRaw_1 = xa_ctx_with_fix(Ctx2, FixNs),
            Rraw_1 = xa_cg_expr(Thn, Intail, CtxRaw_1, Mraw_1),
            Ctx3_1 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rraw_1), xa_fnctx_xfcfix(Ctx)),
            M2 = xa_emit(al_cdr(Rraw_1), jmp(Ldone), label(Lels)),
            CtxEls_1 = xa_narrow_ctx_for_false(Tst, Ctx3_1, M2),
            Rels_1 = xa_cg_expr(Els, Intail, CtxEls_1, M2),
            Ctx4 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rels_1), xa_fnctx_xfcfix(Ctx)),
            [Ctx4 | xa_emit(al_cdr(Rels_1), label(Ldone))]
    end.

%% Compile `(if ...)` with conditional jump, applying flow-sensitive type/BCE narrowing separately to then and else arms.
xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod) ->
    Vsplit = xa_cg_if_vecp_split_var(Tst, Thn, Ctx, Mod),
    case (not (Vsplit =:= nil orelse Vsplit =:= [])) of
        true -> xa_cg_if_vecp_split(Vsplit, Tst, Thn, Els, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Lepair = xa_cmod_label(".Le", Mod),
            Lels = al_car(Lepair),
            Mod2 = al_cdr(Lepair),
            Rtst = xa_cg_branch(Tst, nil, Lels, Ctx, Mod2),
            Ctx1 = xa_ctx_restore_car(Saved, Rtst),
            Mod5 = al_cdr(Rtst),
            CtxThn = xa_narrow_ctx_for_test(Tst, Ctx1, Mod5),
            Rthn = xa_cg_expr(Thn, Intail, CtxThn, Mod5),
            Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rthn), xa_fnctx_xfcfix(Ctx1)),
            Mod6 = al_cdr(Rthn),
            CtxEls = xa_narrow_ctx_for_false(Tst, Ctx2, Mod6),
            case (Intail =:= true) of
                true ->
                    Res = xa_cg_if_tail_alt(Els, Lels, CtxEls, Mod6),
                    [xa_ctx_with_fix(al_car(Res), xa_fnctx_xfcfix(Ctx1)) | al_cdr(Res)];
                false ->
                    Ldpair = xa_cmod_label(".Ld", Mod6),
                    Ldone = al_car(Ldpair),
                    Mod7 = al_cdr(Ldpair),
                    Mod8 = xa_emit(Mod7, jmp(Ldone)),
                    Mod9 = xa_emit(Mod8, label(Lels)),
                    Rels = xa_cg_expr(Els, Intail, CtxEls, Mod9),
                    Ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rels), xa_fnctx_xfcfix(Ctx1)),
                    Mod10 = xa_emit(al_cdr(Rels), label(Ldone)),
                    [Ctx3 | Mod10]
            end
    end.

%% Emit branchless CMOV selection comparing an expression against a small immediate.
xa_cg_if_cmov_imm(Expr, Imm, Cc, Thn, Els, Intail, Ctx, Mod) ->
    case al_truthy(xa_atom_p(Expr)) of
        true -> xa_cg_if_cmov_imm_finish(xa_emit_atom_into(Expr, 7, Ctx, Mod), Imm, Cc, Thn, Els, Intail, Ctx);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Expr, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
            xa_cg_if_cmov_imm_finish(M1, Imm, Cc, Thn, Els, Intail, Ctx1)
    end.

%% Emit the atomic-arm loads, `cmp reg, imm`, and `cmovcc` sequence for immediate-tested branchless `if`.
xa_cg_if_cmov_imm_finish(M1, Imm, Cc, Thn, Els, Intail, Ctx) ->
    [Ctx | xa_emit(M1, xa_emit_atom_into(Els, 0, Ctx), xa_emit_atom_into(Thn, 1, Ctx), cmp_ri(7, Imm), cmovcc(Cc, 0, 1), xa_finish_tail(Intail, Ctx))].

%% Emit branchless CMOV selection comparing two evaluated operands in rdi/rsi.
xa_cg_if_cmov_pair(Cc, E1, E2, Thn, Els, Intail, Ctx, Mod) ->
    Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
    Ctx1 = al_car(Pr),
    _Th1 = Pr,
    _Th2 = al_cdr(_Th1),
    _Th3 = xa_emit_atom_into(Els, 0, Ctx1, _Th2),
    _Th4 = xa_emit_atom_into(Thn, 1, Ctx1, _Th3),
    _Th5 = xa_cmod_emit([22, 7, 6], _Th4),
    _Th6 = xa_cmod_emit([76, Cc, 0, 1], _Th5),
    _Th7 = xa_finish_tail(Intail, Ctx1, _Th6),
    [Ctx1 | _Th7].

%% Emit branchless CMOV selection testing a 3-bit low runtime value tag on an expression.
xa_cg_if_cmov_tagp(Tag, Expr, Thn, Els, Intail, Ctx, Mod) ->
    case al_truthy(xa_atom_p(Expr)) of
        true -> xa_cg_if_cmov_tagp_finish(Tag, xa_emit_atom_into(Expr, 7, Ctx, Mod), Thn, Els, Intail, Ctx);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Expr, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
            xa_cg_if_cmov_tagp_finish(Tag, M1, Thn, Els, Intail, Ctx1)
    end.

%% Emit the low-tag subtraction/test and `cmovcc` sequence for tag-predicate branchless `if`.
xa_cg_if_cmov_tagp_finish(Tag, M1, Thn, Els, Intail, Ctx) ->
    [Ctx | xa_emit(M1, lea_rm(7, 7, (0 - Tag)), xa_emit_atom_into(Els, 0, Ctx), xa_emit_atom_into(Thn, 1, Ctx), test_ri(7, 7), cmovcc("e", 0, 1), xa_finish_tail(Intail, Ctx))].

%% Compile branchless CMOV for `(eq a b)`, folding small immediate operands to avoid register-register comparisons.
xa_cg_if_cmov_eq(E1, E2, Thn, Els, Intail, Ctx, Mod) ->
    Imm2 = xa_small_eq_imm(E2, Ctx),
    case al_null((Imm2 =:= nil orelse Imm2 =:= [])) of
        true -> xa_cg_if_cmov_imm(E1, al_cdr(Imm2), "e", Thn, Els, Intail, Ctx, Mod);
        false ->
            Imm1 = xa_small_eq_imm(E1, Ctx),
            case al_null((Imm1 =:= nil orelse Imm1 =:= [])) of
                true -> xa_cg_if_cmov_imm(E2, al_cdr(Imm1), "e", Thn, Els, Intail, Ctx, Mod);
                false -> xa_cg_if_cmov_pair("e", E1, E2, Thn, Els, Intail, Ctx, Mod)
            end
    end.

%% Compile branchless CMOV for fixnum comparisons (`fx<`, `fx=`, etc.) when operands are proven fixnums.
xa_cg_if_cmov_fxcmp(Cc, Tst, E1, E2, Thn, Els, Intail, Ctx, Mod) ->
    case (al_truthy(xa_small_fix_imm_p(E2)) andalso al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod))) of
        true -> xa_cg_if_cmov_imm(E1, (E2 * 8), Cc, Thn, Els, Intail, Ctx, Mod);
        false -> case (al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(E2, Ctx, Mod))) of
            true -> xa_cg_if_cmov_pair(Cc, E1, E2, Thn, Els, Intail, Ctx, Mod);
            false -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod)
        end
    end.

%% Compile branchless CMOV for generic numeric comparisons when operands are proven fixnums, else fall back to branching.
xa_cg_if_cmov_cmp(Cc, Tst, E1, E2, Thn, Els, Intail, Ctx, Mod) ->
    case (al_truthy(xa_small_fix_imm_p(E2)) andalso al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod))) of
        true -> xa_cg_if_cmov_imm(E1, (E2 * 8), Cc, Thn, Els, Intail, Ctx, Mod);
        false -> case (al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(E2, Ctx, Mod))) of
            true -> xa_cg_if_cmov_pair(Cc, E1, E2, Thn, Els, Intail, Ctx, Mod);
            false -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod)
        end
    end.

%% Compile branchless CMOV for a bare symbol test against `nil` (7), avoiding literal `t`/`nil`.
xa_cg_if_atom_sym(Tst, Thn, Els, Intail, Ctx, Mod) ->
    Vname = al_str(Tst),
    Loc = xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx)),
    case ((Loc =:= nil orelse Loc =:= []) andalso ((Vname =:= "t") orelse (Vname =:= "nil"))) of
        true -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod);
        false -> xa_cg_if_cmov_imm(Tst, 7, "ne", Thn, Els, Intail, Ctx, Mod)
    end.

%% Match simple predicates and comparisons in `(if ...)` with atomic arms to lower into branchless CMOV instructions.
xa_cg_if_atom_try(Tst, Thn, Els, Intail, Ctx, Mod) ->
    case is_atom(Tst) of
        true -> xa_cg_if_atom_sym(Tst, Thn, Els, Intail, Ctx, Mod);
        false -> case al_null((is_list(Tst) andalso Tst =/= [])) of
            true -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod);
            false -> Hd = al_car(Tst),
            Args = al_cdr(Tst),
            case al_null(is_atom(Hd)) of
                true -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod);
                false ->
                    Hname = al_str(Hd),
                    case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
                        true -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod);
                        false ->
                            Argc = xa_list_len(Args),
                            case ((Argc =:= 1) andalso ((Hname =:= "null") orelse (Hname =:= "not"))) of
                                true -> xa_cg_if_cmov_imm(al_car(Args), 7, "e", Thn, Els, Intail, Ctx, Mod);
                                false -> case ((Argc =:= 1) andalso (Hname =:= "pairp")) of
                                    true -> xa_cg_if_cmov_tagp(1, al_car(Args), Thn, Els, Intail, Ctx, Mod);
                                    false -> case ((Argc =:= 1) andalso (Hname =:= "stringp")) of
                                        true -> xa_cg_if_cmov_tagp(2, al_car(Args), Thn, Els, Intail, Ctx, Mod);
                                        false -> case ((Argc =:= 1) andalso (Hname =:= "symbolp")) of
                                            true -> xa_cg_if_cmov_tagp(3, al_car(Args), Thn, Els, Intail, Ctx, Mod);
                                            false -> case ((Argc =:= 1) andalso (Hname =:= "functionp")) of
                                                true -> xa_cg_if_cmov_tagp(4, al_car(Args), Thn, Els, Intail, Ctx, Mod);
                                                false -> case ((Argc =:= 2) andalso (Hname =:= "eq")) of
                                                    true -> xa_cg_if_cmov_eq(al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "equal") andalso (al_truthy(xa_eq_only_lit_p(al_nth(1, Args), Ctx)) orelse al_truthy(xa_eq_only_lit_p(al_car(Args), Ctx)))) of
                                                        true -> xa_cg_if_cmov_eq(al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "fx<")) of
                                                            true -> xa_cg_if_cmov_fxcmp("l", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "fx>")) of
                                                                true -> xa_cg_if_cmov_fxcmp("g", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "fx<=")) of
                                                                    true -> xa_cg_if_cmov_fxcmp("le", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "fx>=")) of
                                                                        true -> xa_cg_if_cmov_fxcmp("ge", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "fx=")) of
                                                                            true -> xa_cg_if_cmov_fxcmp("e", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "<")) of
                                                                                true -> xa_cg_if_cmov_cmp("l", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= ">")) of
                                                                                    true -> xa_cg_if_cmov_cmp("g", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "<=")) of
                                                                                        true -> xa_cg_if_cmov_cmp("le", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= ">=")) of
                                                                                            true -> xa_cg_if_cmov_cmp("ge", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "=")) of
                                                                                                true -> xa_cg_if_cmov_cmp("e", Tst, al_car(Args), al_nth(1, Args), Thn, Els, Intail, Ctx, Mod);
                                                                                                false -> xa_cg_if_branch(Tst, Thn, Els, Intail, Ctx, Mod)
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Emit the else label and tail-compile the else branch when the then arm already returned.
xa_cg_if_tail_alt(Els, Lels, Ctx, Mod) ->
    Mod2 = xa_emit(Mod, label(Lels)),
    xa_cg_expr(Els, true, Ctx, Mod2).

%% Return the final expression of a non-empty body sequence for static type inference.
xa_type_last_expr(Forms) ->
    case al_null(al_cdr(Forms)) of
        true -> al_car(Forms);
        false -> xa_type_last_expr(al_cdr(Forms))
    end.

%% Extend a context's static type map with inferred types of parallel `let` bindings for downstream type inference.
xa_expr_type_bind_let(Bnds, Origctx, Env, Fix, Mod) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_fnctx_upd(Origctx, ':env', Env, ':fix', Fix);
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B)))) of
                true -> xa_expr_type_bind_let(al_cdr(Bnds), Origctx, Env, Fix, Mod);
                false ->
                    Vn = al_str(al_car(B)),
                    Ismut = al_null(al_null(xa_avl_get(Vn, xa_fnctx_xfcmut(Origctx)))),
                    Vt = case al_truthy(Ismut) of
                        true -> 0;
                        false -> xa_expr_type(al_nth(1, B), Origctx, Mod)
                    end,
                    Nenv = [[Vn | [0, 0, 0]] | Env],
                    Nfix = [[Vn | Vt] | Fix],
                    xa_expr_type_bind_let(al_cdr(Bnds), Origctx, Nenv, Nfix, Mod)
            end
    end.

%% Sequentially extend a context's static type map across `let*` bindings for downstream type inference.
xa_expr_type_bind_letstar(Bnds, Ctx, Mod) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Ctx;
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B)))) of
                true -> xa_expr_type_bind_letstar(al_cdr(Bnds), Ctx, Mod);
                false ->
                    Vn = al_str(al_car(B)),
                    Ismut = al_null(al_null(xa_avl_get(Vn, xa_fnctx_xfcmut(Ctx)))),
                    Vt = case al_truthy(Ismut) of
                        true -> 0;
                        false -> xa_expr_type(al_nth(1, B), Ctx, Mod)
                    end,
                    Nenv = [[Vn | [0, 0, 0]] | xa_fnctx_xfcenv(Ctx)],
                    Nfix = [[Vn | Vt] | xa_fnctx_xfcfix(Ctx)],
                    Nctx = xa_fnctx_upd(Ctx, ':env', Nenv, ':fix', Nfix),
                    xa_expr_type_bind_letstar(al_cdr(Bnds), Nctx, Mod)
            end
    end.

%% Infer the static runtime type tag of a quoted literal datum (fixnum `1`, `str`, `sym`, `f64`, or dynamic `0`).
xa_expr_type_qval(Qv) ->
    case is_number(Qv) of
        true -> case al_truthy(xa_fixnum_fits(Qv)) of
            true -> 1;
            false -> 0
        end;
        false -> case is_list(Qv) of
            true -> "str";
            false -> case is_atom(Qv) of
                true -> "sym";
                false -> case is_float(Qv) of
                    true -> "f64";
                    false -> 0
                end
            end
        end
    end.

%% Verify every field argument of a candidate `(vec '__struct_foo ...)` statically matches its declared field type.
xa_expr_type_vec_fields_ok(Es, St, Idx, Nf, Ctx, Mod) ->
    case ((Es =:= nil orelse Es =:= []) orelse (Idx > Nf)) of
        true -> true;
        false ->
            Ft = xa_typ_struct_field_type(St, Idx, Mod),
            case ((Ft =:= nil orelse Ft =:= []) orelse (Ft =:= 0) orelse (Ft =:= "bool") orelse (xa_expr_type(al_car(Es), Ctx, Mod) =:= Ft)) of
                true -> xa_expr_type_vec_fields_ok(al_cdr(Es), St, (Idx + 1), Nf, Ctx, Mod);
                false -> nil
            end
    end.

%% Recognize `(vec '__struct_foo ...)` struct constructors and infer their concrete `struct:foo` type when arity and field types match.
xa_expr_type_vec(Args, Ctx, Mod) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_car(Args)) andalso is_atom(al_car(al_car(Args))) andalso (al_str(al_car(al_car(Args))) =:= "quote") andalso al_pairp(al_cdr(al_car(Args))) andalso al_null(al_cdr(al_cdr(al_car(Args)))) andalso is_atom(al_nth(1, al_car(Args)))) of
        true ->
            Qs = string:lowercase(al_str(al_nth(1, al_car(Args)))),
            case ((al_len(Qs) >= 10) andalso (al_sub(Qs, 0, 9) =:= "__struct_")) of
                true ->
                    St = ("struct:" ++ al_sub(Qs, 9, al_len(Qs))),
                    Nf = xa_typ_struct_nf(St, Mod),
                    case (is_number(Nf) andalso (xa_list_len(Args) =:= (Nf + 1)) andalso al_null(xa_raw_f64_struct_p(St, Mod)) andalso al_null(xa_raw_i64_struct_p(St, Mod)) andalso al_truthy(xa_expr_type_vec_fields_ok(al_cdr(Args), St, 1, Nf, Ctx, Mod))) of
                        true -> St;
                        false -> "vec"
                    end;
                false -> "vec"
            end;
        false -> "vec"
    end.

%% Preserve a concrete struct type across `(vec-set s idx val)` when the updated field value satisfies the struct's field type.
xa_expr_type_vecset_ret(Vt, Args, Ctx, Mod) ->
    case (is_list(Vt) andalso is_number(xa_typ_struct_nf(Vt, Mod))) of
        true ->
            Nf = xa_typ_struct_nf(Vt, Mod),
            case (al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args))) andalso is_number(al_nth(1, Args)) andalso (al_nth(1, Args) >= 1) andalso (al_nth(1, Args) =< Nf)) of
                true ->
                    case al_truthy(xa_raw_f64_struct_p(Vt, Mod)) of
                        true -> case (xa_expr_type(al_nth(2, Args), Ctx, Mod) =:= "f64") of
                            true -> Vt;
                            false -> "vec"
                        end;
                        false -> case al_truthy(xa_raw_i64_struct_p(Vt, Mod)) of
                            true -> case (xa_expr_type(al_nth(2, Args), Ctx, Mod) =:= 1) of
                                true -> Vt;
                                false -> "vec"
                            end;
                            false -> Ft = xa_typ_struct_field_type(Vt, al_nth(1, Args), Mod),
                            case ((Ft =:= 0) orelse (xa_expr_type(al_nth(2, Args), Ctx, Mod) =:= Ft)) of
                                true -> Vt;
                                false -> "vec"
                            end
                        end
                    end;
                false -> "vec"
            end;
        false -> "vec"
    end.

%% Infer the return type of a `vec-set` call from its target vector/struct expression.
xa_expr_type_vecset(Args, Ctx, Mod) ->
    xa_expr_type_vecset_ret(xa_expr_type(al_car(Args), Ctx, Mod), Args, Ctx, Mod).

%% Infer `f64` when `vec-ref` reads a valid field from a raw all-f64 struct.
xa_expr_type_vecref(Vexpr, Idx, Ctx, Mod) ->
    Vt = xa_expr_type(Vexpr, Ctx, Mod),
    case (is_list(Vt) andalso al_truthy(xa_raw_f64_struct_p(Vt, Mod))) of
        true ->
            Nf = xa_typ_struct_nf(Vt, Mod),
            case (is_number(Nf) andalso (Idx >= 1) andalso (Idx =< Nf)) of
                true -> "f64";
                false -> 0
            end;
        false -> 0
    end.

%% Infer the element type returned by polymorphic `(at container idx)`, leaving packed i64 reads potentially boxed.
xa_expr_type_at(Args, Ctx, Mod) ->
    Ct = xa_expr_type(al_car(Args), Ctx, Mod),
    case ((Ct =:= "str") orelse (Ct =:= "slice") orelse (Ct =:= "i32-vec") orelse (Ct =:= "u8-vec")) of
        true -> 1;
        false -> case ((Ct =:= "f64-vec") orelse (Ct =:= "f32-vec")) of
            true -> "f64";
            false -> case (is_list(Ct) andalso al_truthy(xa_raw_f64_struct_p(Ct, Mod)) andalso is_number(al_nth(1, Args)) andalso (al_nth(1, Args) >= 1)) of
                true -> Nf = xa_typ_struct_nf(Ct, Mod),
                case (is_number(Nf) andalso (al_nth(1, Args) =< Nf)) of
                    true -> "f64";
                    false -> 0
                end;
                false -> 0
            end
        end
    end.

%% Infer the container type returned by polymorphic `(put container k v)` across maps, typed vectors, and structs.
xa_expr_type_put(Args, Ctx, Mod) ->
    Ct = xa_expr_type(al_car(Args), Ctx, Mod),
    case (Ct =:= "map") of
        true -> "map";
        false -> case (Ct =:= "i64-vec") of
            true -> "i64-vec";
            false -> case (Ct =:= "f64-vec") of
                true -> "f64-vec";
                false -> case (Ct =:= "f32-vec") of
                    true -> "f32-vec";
                    false -> case (Ct =:= "i32-vec") of
                        true -> "i32-vec";
                        false -> case (Ct =:= "u8-vec") of
                            true -> "u8-vec";
                            false -> case ((Ct =:= "vec") orelse (is_list(Ct) andalso is_number(xa_typ_struct_nf(Ct, Mod)))) of
                                true -> xa_expr_type_vecset_ret(Ct, Args, Ctx, Mod);
                                false -> 0
                            end
                        end
                    end
                end
            end
        end
    end.

%% Infer fixnum type `1` for `(int x)` when its argument is already statically known to be a fixnum.
xa_expr_type_int(Args, Ctx, Mod) ->
    At = xa_expr_type(al_car(Args), Ctx, Mod),
    case (At =:= 1) of
        true -> 1;
        false -> 0
    end.

%% Check whether every argument expression in a call is statically inferred as `f64`.
xa_all_f64_p(Args, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "f64") of
            true -> xa_all_f64_p(al_cdr(Args), Ctx, Mod);
            false -> nil
        end
    end.

%% Infer return types for polymorphic and overloaded builtins (`len`, `at`, `put`, `cat`, f64 arithmetic, etc.).
xa_expr_type_poly(Hname, Args, Argc, Ctx, Mod) ->
    case ((Argc =:= 1) andalso (Hname =:= "len")) of
        true -> 1;
        false -> case ((Argc =:= 2) andalso (Hname =:= "byte")) of
            true -> 1;
            false -> case (Hname =:= "cat") of
                true -> "str";
                false -> case ((Argc =:= 3) andalso (Hname =:= "sub")) of
                    true -> "str";
                    false -> case ((Argc =:= 1) andalso (Hname =:= "str")) of
                        true -> "str";
                        false -> case ((Argc =:= 1) andalso (Hname =:= "sym")) of
                            true -> "sym";
                            false -> case ((Argc =:= 2) andalso (Hname =:= "has")) of
                                true -> "bool";
                                false -> case ((Argc =:= 2) andalso (Hname =:= "del")) of
                                    true -> "map";
                                    false -> case ((Argc =:= 2) andalso (Hname =:= "at")) of
                                        true -> xa_expr_type_at(Args, Ctx, Mod);
                                        false -> case ((Argc =:= 3) andalso (Hname =:= "put")) of
                                            true -> xa_expr_type_put(Args, Ctx, Mod);
                                            false -> case ((Argc =:= 1) andalso (Hname =:= "int")) of
                                                true -> xa_expr_type_int(Args, Ctx, Mod);
                                                false -> case ((((Argc =:= 2) andalso ((Hname =:= "+") orelse (Hname =:= "-") orelse (Hname =:= "*") orelse (Hname =:= "/"))) orelse ((Argc >= 3) andalso ((Hname =:= "+") orelse (Hname =:= "*") orelse (Hname =:= "-")))) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
                                                    true -> "f64";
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

%% Infer the concrete `struct:<name>` type of an internal `__xa_raw_f64_struct` or `__xa_raw_i64_struct` constructor call.
xa_raw_f64_struct_type(Hname, Args, Mod) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_car(Args)) andalso is_atom(al_car(al_car(Args))) andalso (al_str(al_car(al_car(Args))) =:= "quote") andalso al_pairp(al_cdr(al_car(Args))) andalso al_null(al_cdr(al_cdr(al_car(Args)))) andalso is_atom(al_nth(1, al_car(Args)))) of
        true ->
            Qs = string:lowercase(al_str(al_nth(1, al_car(Args)))),
            case ((al_len(Qs) >= 10) andalso (al_sub(Qs, 0, 9) =:= "__struct_")) of
                true ->
                    St = ("struct:" ++ al_sub(Qs, 9, al_len(Qs))),
                    Nf = xa_typ_struct_nf(St, Mod),
                    case (is_number(Nf) andalso (xa_list_len(Args) =:= (Nf + 1)) andalso al_truthy(case (Hname =:= "__xa_raw_f64_struct") of
    true -> xa_raw_f64_struct_p(St, Mod);
    false -> xa_raw_i64_struct_p(St, Mod)
end)) of
                        true -> St;
                        false -> 0
                    end;
                false -> 0
            end;
        false -> 0
    end.

%% Infer the static result type of a function or builtin call using module return-type summaries and builtin rules.
xa_expr_type_call(Hname, Args, Ctx, Mod) ->
    case ((Hname =:= "__xa_par_vec") orelse (Hname =:= "__xa_par_run")) of
        true -> "vec";
        false -> case ((Hname =:= "__xa_par_ref") orelse (Hname =:= "__xa_future")) of
            true -> 0;
            false -> case al_null(al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx)))) of
                true -> 0;
                false -> case ((Hname =:= "xa-std-lparen") orelse (Hname =:= "xa-std-rparen")) of
                    true -> "str";
                    false -> case (Hname =:= "__xa_str_range_to_sym") of
                        true -> "sym";
                        false -> case (Hname =:= "__xa_str_range_to_str") of
                            true -> "str";
                            false -> case ((Hname =:= "__xa_raw_f64_struct") orelse (Hname =:= "__xa_raw_i64_struct")) of
                                true -> xa_raw_f64_struct_type(Hname, Args, Mod);
                                false -> case (Hname =:= "__xa_raw_f64_ref") of
                                    true -> "f64";
                                    false -> case (Hname =:= "__xa_raw_i64_ref") of
                                        true -> 0;
                                        false -> case al_truthy(xa_sb_has_p(Hname, xa_cmod_xcmfuns(Mod))) of
                                            true -> Rt = xa_typ_fn_ret(Hname, Mod),
                                            case (Rt =:= nil orelse Rt =:= []) of
                                                true -> 0;
                                                false -> case ((Rt =:= 1) andalso al_truthy(xa_fn_returns_raw_i64_p(Hname, Mod))) of
                                                    true -> 0;
                                                    false -> Rt
                                                end
                                            end;
                                            false -> Hname_1 = xa_bi_name(Hname),
                                            case al_null(xa_builtin_info(Hname_1)) of
                                                true -> 0;
                                                false ->
                                                    Argc = xa_list_len(Args),
                                                    Prt = xa_expr_type_poly(Hname_1, Args, Argc, Ctx, Mod),
                                                    case al_null((Prt =:= nil orelse Prt =:= [])) of
                                                        true -> Prt;
                                                        false -> case ((Hname_1 =:= "cons") andalso (Argc =:= 2)) of
                                                            true -> "pair";
                                                            false -> case ((Hname_1 =:= "list") andalso (Argc > 0)) of
                                                                true -> "list";
                                                                false -> case (Hname_1 =:= "vec") of
                                                                    true -> case (Argc >= 1) of
                                                                        true -> xa_expr_type_vec(Args, Ctx, Mod);
                                                                        false -> "vec"
                                                                    end;
                                                                    false -> case ((Hname_1 =:= "vec-set") andalso (Argc >= 1)) of
                                                                        true -> xa_expr_type_vecset(Args, Ctx, Mod);
                                                                        false -> case ((Hname_1 =:= "f64-vec-set") andalso (Argc =:= 3)) of
                                                                            true -> "f64-vec";
                                                                            false -> case ((Hname_1 =:= "vec-ref") andalso (Argc =:= 2) andalso is_number(al_nth(1, Args)) andalso (al_nth(1, Args) >= 1)) of
                                                                                true -> xa_expr_type_vecref(al_car(Args), al_nth(1, Args), Ctx, Mod);
                                                                                false -> case (Hname_1 =:= "f64->int") of
                                                                                    true -> 0;
                                                                                    false -> case ((Argc =:= 2) andalso ((Hname_1 =:= "/") orelse (Hname_1 =:= "mod"))) of
                                                                                        true -> case al_truthy(xa_expr_fixnum_divmod_p(Args, Ctx, Mod)) of
                                                                                            true -> 1;
                                                                                            false ->
                                                                                                Rt_1 = xa_typ_builtin_ret(Hname_1, Argc),
                                                                                                case (Rt_1 =:= nil orelse Rt_1 =:= []) of
                                                                                                    true -> 0;
                                                                                                    false -> Rt_1
                                                                                                end
                                                                                        end;
                                                                                        false -> Rt_2 = xa_typ_builtin_ret(Hname_1, Argc),
                                                                                        case ((not (Rt_2 =:= nil orelse Rt_2 =:= [])) andalso (not (Rt_2 =:= 0))) of
                                                                                            true -> Rt_2;
                                                                                            false -> case al_truthy(xa_expr_fixnum_builtin_p(Hname_1, Args, Argc, Ctx, Mod)) of
                                                                                                true -> 1;
                                                                                                false -> 0
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                            end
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

%% Infer the static type of `(if ...)` when both then and else branches agree on the exact same type.
xa_expr_type_if(Args, Ctx, Mod) ->
    case (xa_list_len(Args) =:= 3) of
        true ->
            T1 = xa_expr_type(al_nth(1, Args), Ctx, Mod),
            T2 = xa_expr_type(al_nth(2, Args), Ctx, Mod),
            case (T1 =:= T2) of
                true -> T1;
                false -> 0
            end;
        false -> 0
    end.

%% Join branch result types across `cond` clauses, requiring a catch-all clause and identical non-dynamic branch types.
xa_expr_type_cond_loop(Cls, Acc, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> 0;
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_cdr(Cl))) of
                true -> 0;
                false ->
                    Tst = al_car(Cl),
                    Bty = xa_expr_type(xa_type_last_expr(al_cdr(Cl)), Ctx, Mod),
                    case (Bty =:= 0) of
                        true -> 0;
                        false ->
                            Nacc = case (Acc =:= -1) of
                                true -> Bty;
                                false -> case (Acc =:= Bty) of
                                    true -> Acc;
                                    false -> 0
                                end
                            end,
                            case (Nacc =:= 0) of
                                true -> 0;
                                false -> case (((Tst =:= true) andalso al_null(xa_lex_lookup("t", xa_fnctx_xfcenv(Ctx)))) orelse ((Tst =:= 'else') andalso al_truthy(xa_cg_kw_free_p("else", Ctx, Mod))) orelse ((Tst =:= otherwise) andalso al_truthy(xa_cg_kw_free_p("otherwise", Ctx, Mod)))) of
                                    true -> Nacc;
                                    false -> xa_expr_type_cond_loop(al_cdr(Cls), Nacc, Ctx, Mod)
                                end
                            end
                    end
            end
    end.

%% Entry point to infer a uniform static result type for a `cond` expression.
xa_expr_type_cond(Cls, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> 0;
        false -> xa_expr_type_cond_loop(Cls, -1, Ctx, Mod)
    end.

%% Flow-sensitive static expression type inferrer returning `1` (fixnum), type-name string, or `0` (dynamic/unknown).
xa_expr_type(Expr, Ctx, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> 0;
        false -> case is_float(Expr) of
            true -> "f64";
            false -> case is_number(Expr) of
                true -> case al_truthy(xa_fixnum_fits(Expr)) of
                    true -> 1;
                    false -> 0
                end;
                false -> case is_list(Expr) of
                    true -> "str";
                    false -> case is_atom(Expr) of
                        true -> Vname = al_str(Expr),
                        case al_null(xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx))) of
                            true -> 0;
                            false ->
                                Hit = xa_lex_lookup(Vname, xa_fnctx_xfcfix(Ctx)),
                                case (Hit =:= nil orelse Hit =:= []) of
                                    true -> 0;
                                    false -> Hit
                                end
                        end;
                        false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                            true -> 0;
                            false -> Hd = al_car(Expr),
                            case al_null(is_atom(Hd)) of
                                true -> 0;
                                false ->
                                    Hname = al_str(Hd),
                                    Args = al_cdr(Expr),
                                    case (Hname =:= "quote") of
                                        true -> case (is_list(Args) andalso Args =/= []) of
                                            true -> xa_expr_type_qval(al_car(Args));
                                            false -> 0
                                        end;
                                        false -> case (Hname =:= "__xa_vec_lit") of
                                            true -> "vec";
                                            false -> case (Hname =:= "if") of
                                                true -> xa_expr_type_if(Args, Ctx, Mod);
                                                false -> case (Hname =:= "cond") of
                                                    true -> xa_expr_type_cond(Args, Ctx, Mod);
                                                    false -> case ((Hname =:= "progn") orelse (Hname =:= "with-arena")) of
                                                        true -> case (Args =:= nil orelse Args =:= []) of
                                                            true -> 0;
                                                            false -> xa_expr_type(xa_type_last_expr(Args), Ctx, Mod)
                                                        end;
                                                        false -> case (Hname =:= "__xa_uniq") of
                                                            true -> case al_pairp(al_cdr(Args)) of
                                                                true -> xa_expr_type(al_nth(1, Args), Ctx, Mod);
                                                                false -> 0
                                                            end;
                                                            false -> case (Hname =:= "let") of
                                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                    true -> 0;
                                                                    false ->
                                                                        Ctx2 = xa_expr_type_bind_let(al_car(Args), Ctx, xa_fnctx_xfcenv(Ctx), xa_fnctx_xfcfix(Ctx), Mod),
                                                                        xa_expr_type(xa_type_last_expr(al_cdr(Args)), Ctx2, Mod)
                                                                end;
                                                                false -> case (Hname =:= "let*") of
                                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                                        true -> 0;
                                                                        false ->
                                                                            Ctx2_1 = xa_expr_type_bind_letstar(al_car(Args), Ctx, Mod),
                                                                            xa_expr_type(xa_type_last_expr(al_cdr(Args)), Ctx2_1, Mod)
                                                                    end;
                                                                    false -> xa_expr_type_call(Hname, Args, Ctx, Mod)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Determine whether a builtin call is guaranteed to return a tagged fixnum (never promoting to a bignum).
xa_expr_fixnum_builtin_p(Hname, Args, Argc, Ctx, Mod) ->
    case ((Argc =:= 1) andalso ((Hname =:= "string-length") orelse (Hname =:= "len"))) of
        true -> true;
        false -> case ((Argc =:= 1) andalso (Hname =:= "char-code")) of
            true -> true;
            false -> case ((Argc =:= 1) andalso (Hname =:= "length")) of
                true -> true;
                false -> case ((Argc =:= 1) andalso (Hname =:= "vec-len")) of
                    true -> true;
                    false -> case ((Argc =:= 1) andalso ((Hname =:= "map-len") orelse (Hname =:= "i64-vec-len") orelse (Hname =:= "f32-vec-len") orelse (Hname =:= "i32-vec-len") orelse (Hname =:= "u8-vec-len") orelse (Hname =:= "u8-vec-sum"))) of
                        true -> true;
                        false -> case ((Argc =:= 2) andalso ((Hname =:= "char-code-at") orelse (Hname =:= "byte") orelse (Hname =:= "bytes-u32-at") orelse (Hname =:= "i32-vec-ref") orelse (Hname =:= "u8-vec-ref"))) of
                            true -> true;
                            false -> case ((Argc =:= 2) andalso (Hname =:= "at")) of
                                true -> (xa_expr_type_at(Args, Ctx, Mod) =:= 1);
                                false -> case ((Argc =:= 1) andalso (Hname =:= "int")) of
                                    true -> (xa_expr_type_int(Args, Ctx, Mod) =:= 1);
                                    false -> case ((Argc =:= 3) andalso ((Hname =:= "string-find") orelse (Hname =:= "u8-vec-find"))) of
                                        true -> true;
                                        false -> case ((Hname =:= "fx+") orelse (Hname =:= "fx-") orelse (Hname =:= "fx*") orelse (Hname =:= "fx/") orelse (Hname =:= "fxmod")) of
                                            true -> true;
                                            false -> case ((Hname =:= "fxand") orelse (Hname =:= "fxor") orelse (Hname =:= "fxxor") orelse (Hname =:= "fxshl") orelse (Hname =:= "fxshr")) of
                                                true -> true;
                                                false -> case ((Hname =:= "bytes-skip-ws") orelse (Hname =:= "bytes-scan-atom") orelse (Hname =:= "bytes-find-byte") orelse (Hname =:= "slice-len") orelse (Hname =:= "slice-ref") orelse (Hname =:= "f64-vec-len") orelse al_truthy(nil)) of
                                                    true -> true;
                                                    false -> case ((Hname =:= "f64->int") orelse (Hname =:= "__xa_raw_i64_ref")) of
                                                        true -> nil;
                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "/")) of
                                                            true -> xa_expr_fixnum_divmod_p(Args, Ctx, Mod);
                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "mod")) of
                                                                true -> xa_expr_fixnum_divmod_p(Args, Ctx, Mod);
                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "vec-ref") andalso is_number(al_nth(1, Args)) andalso (al_nth(1, Args) >= 1)) of
                                                                    true -> (al_null(xa_raw_i64_struct_p(xa_expr_type(al_car(Args), Ctx, Mod), Mod)) andalso (xa_expr_type_vecref(al_car(Args), al_nth(1, Args), Ctx, Mod) =:= 1));
                                                                    false -> (xa_typ_builtin_ret(Hname, Argc) =:= 1)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Predicate checking whether an expression is statically guaranteed to evaluate to a tagged fixnum.
xa_expr_fixnum_p(Expr, Ctx, Mod) ->
    case is_number(Expr) of
        true -> xa_fixnum_fits(Expr);
        false -> case is_atom(Expr) of
            true -> (xa_lex_lookup(al_str(Expr), xa_fnctx_xfcfix(Ctx)) =:= 1);
            false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> nil;
                false -> Hd = al_car(Expr),
                case al_null(is_atom(Hd)) of
                    true -> nil;
                    false ->
                        Hname = al_str(Hd),
                        case (Hname =:= "quote") of
                            true -> xa_expr_fixnum_qval_p(al_nth(1, Expr));
                            false -> case ((Hname =:= "if") orelse (Hname =:= "cond") orelse (Hname =:= "let") orelse (Hname =:= "let*") orelse (Hname =:= "progn") orelse (Hname =:= "with-arena") orelse (Hname =:= "__xa_uniq")) of
                                true -> (xa_expr_type(Expr, Ctx, Mod) =:= 1);
                                false -> case al_null(al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx)))) of
                                    true -> nil;
                                    false -> case al_truthy(xa_sb_has_p(Hname, xa_cmod_xcmfuns(Mod))) of
                                        true -> ((xa_typ_fn_ret(Hname, Mod) =:= 1) andalso al_null(xa_fn_returns_raw_i64_p(Hname, Mod)));
                                        false -> Hname_1 = xa_bi_name(Hname),
                                        case al_null(xa_builtin_info(Hname_1)) of
                                            true -> nil;
                                            false ->
                                                Args = al_cdr(Expr),
                                                xa_expr_fixnum_builtin_p(Hname_1, Args, xa_list_len(Args), Ctx, Mod)
                                        end
                                    end
                                end
                            end
                        end
                end
            end
        end
    end.

%% Check whether a quoted datum is a number that fits within the tagged fixnum range.
xa_expr_fixnum_qval_p(Qv) ->
    case is_number(Qv) of
        true -> xa_fixnum_fits(Qv);
        false -> nil
    end.

%% Prove `(/ a d)` or `(mod a d)` stays a fixnum when `a` is a fixnum and `d` is a positive 32-bit integer literal.
xa_expr_fixnum_divmod_p(Args, Ctx, Mod) ->
    D = al_nth(1, Args),
    case al_null(is_number(D)) of
        true -> nil;
        false -> case ((D < 1) orelse (D > 2147483647)) of
            true -> nil;
            false -> xa_expr_fixnum_p(al_car(Args), Ctx, Mod)
        end
    end.

%% Compute the static type entry to record for a new binding, conservatively returning `0` for boxed or mutable variables.
xa_fix_flag(Isbox, Ismut, Rhs, Ctx, Mod) ->
    case (al_truthy(Isbox) orelse al_truthy(Ismut)) of
        true -> 0;
        false -> xa_expr_type(Rhs, Ctx, Mod)
    end.

%% Map callee-saved register ids (`rbx`=3, `r14`=14, `r15`=15) to their 3-bit liveness bitmask positions.
% -spec xa_o2_reg_bit(integer()) -> integer().
xa_o2_reg_bit(R) ->
    case (R =:= 3) of
        true -> 1;
        false -> case (R =:= 14) of
            true -> 2;
            false -> case (R =:= 15) of
                true -> 4;
                false -> 0
            end
        end
    end.

%% Membership test for an integer register id in a list.
% -spec xa_int_in_list_p(integer(), xa_comp_expr_reg_list()) -> boolean().
xa_int_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> true;
            false -> xa_int_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Compute the bitmask of callee-saved registers (`rbx`/`r14`/`r15`) holding lexical variables still referenced in remaining expressions.
xa_o2_live_reg_mask(Env, Remexprs, Seen, Mask) ->
    case (Env =:= nil orelse Env =:= []) of
        true -> Mask;
        false -> case (Mask =:= 7) of
            true -> 7;
            false -> Ent = al_car(Env),
            Vname = al_car(Ent),
            case al_null(is_list(Vname)) of
                true -> Loc = al_cdr(Ent),
                case (al_car(Loc) =:= 0) of
                    true -> xa_o2_live_reg_mask(al_cdr(Env), Remexprs, Seen, (Mask bor xa_o2_reg_bit(al_nth(1, Loc))));
                    false -> xa_o2_live_reg_mask(al_cdr(Env), Remexprs, Seen, Mask)
                end;
                false -> case al_null(al_null(xa_avl_get(Vname, Seen))) of
                    true -> xa_o2_live_reg_mask(al_cdr(Env), Remexprs, Seen, Mask);
                    false -> Nseen = xa_avl_put(Vname, true, Seen),
                    Loc_1 = al_cdr(Ent),
                    case (al_car(Loc_1) =:= 0) of
                        true ->
                            Bit = xa_o2_reg_bit(al_nth(1, Loc_1)),
                            case ((not (Bit =:= 0)) andalso al_truthy(xa_exprs_use_var_p(Remexprs, Vname))) of
                                true -> xa_o2_live_reg_mask(al_cdr(Env), Remexprs, Nseen, (Mask bor Bit));
                                false -> xa_o2_live_reg_mask(al_cdr(Env), Remexprs, Nseen, Mask)
                            end;
                        false -> xa_o2_live_reg_mask(al_cdr(Env), Remexprs, Nseen, Mask)
                    end
                end
            end
        end
    end.

%% Append callee-saved registers not present in the live bitmask to the available free-register pool.
% -spec xa_o2_add_dead_regs(xa_comp_expr_reg_list(), integer(), xa_comp_expr_reg_list(), xa_comp_expr_reg_list()) -> xa_comp_expr_reg_list().
xa_o2_add_dead_regs(Cands, Mask, Freeregs, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> xa_append_fast(Freeregs, lists:reverse(Acc));
        false ->
            R = al_car(Cands),
            Bit = xa_o2_reg_bit(R),
            case (((Mask band Bit) =:= 0) andalso al_null(xa_int_in_list_p(R, Freeregs))) of
                true -> xa_o2_add_dead_regs(al_cdr(Cands), Mask, Freeregs, [R | Acc]);
                false -> xa_o2_add_dead_regs(al_cdr(Cands), Mask, Freeregs, Acc)
            end
    end.

%% Reclaim dead callee-saved registers for reuse in `-O2` tail-position `let` bindings, respecting an already-claimed mask.
xa_o2_reclaim_tail_regs_mask(Env, Freeregs, Remexprs, Initmask) ->
    Mask = xa_o2_live_reg_mask(Env, Remexprs, nil, Initmask),
    case (Mask =:= 7) of
        true -> Freeregs;
        false -> xa_o2_add_dead_regs([3, 14, 15], Mask, Freeregs, nil)
    end.

%% Reclaim dead callee-saved registers with an empty initial reserved mask.
xa_o2_reclaim_tail_regs(Env, Freeregs, RemExprs) ->
    xa_o2_reclaim_tail_regs_mask(Env, Freeregs, RemExprs, 0).

%% Collect the register bitmask already assigned to earlier bindings in an in-progress `let` accumulator.
xa_o2_acc_reg_mask(Acc, Mask) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Mask;
        false ->
            Loc = al_nth(1, al_car(Acc)),
            case (al_car(Loc) =:= 0) of
                true -> xa_o2_acc_reg_mask(al_cdr(Acc), (Mask bor xa_o2_reg_bit(al_nth(1, Loc))));
                false -> xa_o2_acc_reg_mask(al_cdr(Acc), Mask)
            end
    end.

%% Extract the RHS expressions from a list of `let` binding pairs for liveness and call-free analysis.
xa_bnds_rhss(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_bnds_rhss(al_cdr(Bnds), [al_nth(1, al_car(Bnds)) | Acc])
    end.

%% Return a copy of the function context with an updated free callee-saved register list.
xa_ctx_with_freeregs(Ctx, Freeregs) ->
    xa_fnctx_upd(Ctx, ':freeregs', Freeregs).

%% Return a copy of the function context with an updated lexical environment alist.
xa_ctx_with_env(Ctx, Env) ->
    xa_fnctx_upd(Ctx, ':env', Env).

%% Check whether every field type in a struct descriptor is `f64`.
xa_all_eq_f64_p(Ts) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false -> case (al_car(Ts) =:= "f64") of
            true -> xa_all_eq_f64_p(al_cdr(Ts));
            false -> nil
        end
    end.

%% Predicate identifying non-generic structs with 1-6 all-`f64` fields eligible for unboxed raw-f64 representation.
xa_raw_f64_struct_p(Sname, Mod) ->
    case (al_null(is_list(Sname)) orelse al_truthy(xa_typ_struct_generic_p(Sname, Mod))) of
        true -> nil;
        false ->
            Rec = xa_typ_struct_rec(Sname, Mod),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false ->
                    Nf = al_car(Rec),
                    case ((Nf >= 1) andalso (Nf =< 6)) of
                        true -> xa_all_eq_f64_p(al_cdr(Rec));
                        false -> nil
                    end
            end
    end.

%% Check whether every field type in a struct descriptor is fixnum (`1`) or `i64`.
xa_all_eq_i64_p(Ts) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false -> case ((al_car(Ts) =:= 1) orelse (al_car(Ts) =:= "i64")) of
            true -> xa_all_eq_i64_p(al_cdr(Ts));
            false -> nil
        end
    end.

%% Predicate identifying non-generic structs with 1-6 all-`i64` fields eligible for unboxed raw-i64 representation.
xa_raw_i64_struct_p(Sname, Mod) ->
    case (al_null(is_list(Sname)) orelse al_truthy(xa_typ_struct_generic_p(Sname, Mod))) of
        true -> nil;
        false ->
            Rec = xa_typ_struct_rec(Sname, Mod),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false ->
                    Nf = al_car(Rec),
                    case ((Nf >= 1) andalso (Nf =< 6)) of
                        true -> xa_all_eq_i64_p(al_cdr(Rec));
                        false -> nil
                    end
            end
    end.

%% Check whether a struct type uses either the raw all-f64 or raw all-i64 unboxed heap layout.
xa_raw_struct_p(Sname, Mod) ->
    case xa_raw_f64_struct_p(Sname, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_raw_i64_struct_p(Sname, Mod) end.

%% Check whether a type name denotes a registered algebraic data type (`data`).
xa_adt_type_p(Ty, Mod) ->
    case is_list(Ty) of
        true -> al_null(al_null(xa_typ_data_rec(Ty, Mod)));
        false -> nil
    end.

%% Check whether a type is a tagged vector-backed aggregate (ADT or non-raw struct) supporting inline vector length/field ops.
xa_boxed_vec_type_p(Ty, Mod) ->
    case al_null(is_list(Ty)) of
        true -> nil;
        false -> case al_truthy(xa_adt_type_p(Ty, Mod)) of
            true -> true;
            false -> (is_number(xa_typ_struct_nf(Ty, Mod)) andalso al_null(xa_raw_struct_p(Ty, Mod)))
        end
    end.

%% Check whether any active lexical binding in an environment currently occupies a specific register.
xa_env_uses_reg_p(Env, R) ->
    case (Env =:= nil orelse Env =:= []) of
        true -> nil;
        false ->
            Loc = al_cdr(al_car(Env)),
            case ((al_car(Loc) =:= 0) andalso (al_nth(1, Loc) =:= R)) of
                true -> true;
                false -> xa_env_uses_reg_p(al_cdr(Env), R)
            end
    end.

%% Compare two lexical location tuples `(kind index extra)` for equality.
xa_loc_eq_p(L1, L2) ->
    ((al_car(L1) =:= al_car(L2)) andalso (al_nth(1, L1) =:= al_nth(1, L2)) andalso (al_nth(2, L1) =:= al_nth(2, L2))).

%% Pick the first unused caller-saved scratch register from `r8`, `r9`, `r11` for a call-free `-O2` binding.
xa_o2_pick_scratch_reg(Env) ->
    case al_null(xa_env_uses_reg_p(Env, 8)) of
        true -> 8;
        false -> case al_null(xa_env_uses_reg_p(Env, 9)) of
            true -> 9;
            false -> case al_null(xa_env_uses_reg_p(Env, 11)) of
                true -> 11;
                false -> nil
            end
        end
    end.

%% Check whether an expression is a non-negative fixnum literal (used to know whether `char-code-at` needs dynamic register `r8`).
xa_o2_nonneg_fixlit_p(Expr) ->
    case is_number(Expr) of true -> case (Expr >= 0) of true -> xa_fixnum_fits(Expr); false -> nil end; false -> nil end.

%% Tag worklist `(expr . ctx)` items as non-tail for the extended call-free/self-TCO analyzer.
xa_o2_cf_wrap_nontail(Items, Rem) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Rem;
        false ->
            It = al_car(Items),
            xa_o2_cf_wrap_nontail(al_cdr(Items), [[al_car(It), al_cdr(It), nil] | Rem])
    end.

%% Push a list of non-tail expressions onto the extended call-free analysis worklist.
xa_o2_cf2_push_nontail(Es, Ctx, Wl) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Wl;
        false -> xa_o2_cf2_push_nontail(al_cdr(Es), Ctx, [[al_car(Es), Ctx, nil] | Wl])
    end.

%% Push an expression sequence onto the extended call-free worklist, preserving tail flag only on the final expression.
xa_o2_cf2_push_seq(Es, Ctx, Tail, Wl) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Wl;
        false -> case al_null(al_cdr(Es)) of
            true -> [[al_car(Es), Ctx, Tail] | Wl];
            false -> xa_o2_cf2_push_seq(al_cdr(Es), Ctx, Tail, [[al_car(Es), Ctx, nil] | Wl])
        end
    end.

%% Push parallel `let` binding RHS expressions as non-tail items onto the extended call-free worklist.
xa_o2_cf2_push_bnds(Bnds, Ctx, Wl) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [true | Wl];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B))) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> nil;
                false -> xa_o2_cf2_push_bnds(al_cdr(Bnds), Ctx, [[al_nth(1, B), Ctx, nil] | Wl])
            end
    end.

%% Walk `let*` bindings for extended call-free analysis, threading inferred types while queuing each RHS.
xa_o2_cf2_letstar_step(Bnds, Curctx, Mod, Wl) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Curctx | Wl];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B))) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> nil;
                false ->
                    Vn = al_str(al_car(B)),
                    Ismut = al_null(al_null(xa_avl_get(Vn, xa_fnctx_xfcmut(Curctx)))),
                    Vt = case al_truthy(Ismut) of
                        true -> 0;
                        false -> xa_expr_type(al_nth(1, B), Curctx, Mod)
                    end,
                    Nenv = [[Vn | [0, 0, 0]] | xa_fnctx_xfcenv(Curctx)],
                    Nfix = [[Vn | Vt] | xa_fnctx_xfcfix(Curctx)],
                    Nctx = xa_ctx_with_fix(xa_ctx_with_env(Curctx, Nenv), Nfix),
                    xa_o2_cf2_letstar_step(al_cdr(Bnds), Nctx, Mod, [[al_nth(1, B), Curctx, nil] | Wl])
            end
    end.

%% Queue all tests and clause bodies of a `cond` expression onto the extended call-free worklist.
xa_o2_cf2_cond_loop(Cls, Ctx, Tail, Wl) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | Wl];
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> nil;
            false -> Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    Tst = al_car(Cl),
                    Isdef = xa_cond_is_default_p(Tst, xa_lex_lookup("t", xa_fnctx_xfcenv(Ctx))),
                    Wl1 = case al_truthy(Isdef) of
                        true -> Wl;
                        false -> [[Tst, Ctx, nil] | Wl]
                    end,
                    xa_o2_cf2_cond_loop(al_cdr(Cls), Ctx, Tail, xa_o2_cf2_push_seq(al_cdr(Cl), Ctx, Tail, Wl1))
            end
        end
    end.

%% Validate that a `case` form uses only immediate/symbol datums and queue its clause bodies for extended call-free analysis.
xa_o2_cf2_case_loop(Cls, Ctx, Tail, Wl) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | Wl];
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> nil;
            false -> Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    Hd = al_car(Cl),
                    case al_truthy(xa_case_is_def_head_p(Hd)) of
                        true -> xa_o2_cf2_case_loop(al_cdr(Cls), Ctx, Tail, xa_o2_cf2_push_seq(al_cdr(Cl), Ctx, Tail, Wl));
                        false -> case al_null(xa_o2_cf_case_datums_p(xa_case_norm_datums(Hd))) of
                            true -> nil;
                            false -> xa_o2_cf2_case_loop(al_cdr(Cls), Ctx, Tail, xa_o2_cf2_push_seq(al_cdr(Cl), Ctx, Tail, Wl))
                        end
                    end
            end
        end
    end.

%% Check whether a builtin compiles without clobbering caller-saved scratch registers, flagging `'dyn-cca` when `r8` is needed.
xa_o2_cf2_builtin(Hname, Args, Argc, Ctx, Mod, Allowcca, Mode, Rem) ->
    Br = xa_o2_cf_builtin_p(Hname, Args, Argc, Ctx, Mod, nil),
    case al_null((Br =:= nil orelse Br =:= [])) of
        true -> [Mode | xa_o2_cf_wrap_nontail(al_cdr(Br), Rem)];
        false -> case (al_truthy(Allowcca) andalso (Argc =:= 2) andalso ((Hname =:= "byte") orelse (Hname =:= "char-code-at") orelse (Hname =:= "at")) andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "str") andalso al_truthy(xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod))) of
            true -> Nmode = case al_truthy(xa_o2_nonneg_fixlit_p(al_nth(1, Args))) of
                true -> Mode;
                false -> 'dyn-cca'
            end,
            [Nmode | [[al_car(Args), Ctx, nil] | [[al_nth(1, Args), Ctx, nil] | Rem]]];
            false -> nil
        end
    end.

%% Check whether any binding in a `let`/`let*` list requires a heap-allocated mutable/captured cell.
xa_bnds_any_boxed_p(Bnds, Boxed) ->
    case ((Bnds =:= nil orelse Bnds =:= []) orelse (Boxed =:= nil orelse Boxed =:= [])) of
        true -> nil;
        false -> case al_null((is_list(Bnds) andalso Bnds =/= [])) of
            true -> true;
            false -> B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B)))) of
                true -> true;
                false -> case al_null(al_null(xa_avl_get(al_str(al_car(B)), Boxed))) of
                    true -> true;
                    false -> xa_bnds_any_boxed_p(al_cdr(Bnds), Boxed)
                end
            end
        end
    end.

%% Check whether any accumulated `let` binding requires heap boxing.
xa_acc_any_boxed_p(Acc, Boxed) ->
    case ((Acc =:= nil orelse Acc =:= []) orelse (Boxed =:= nil orelse Boxed =:= [])) of
        true -> nil;
        false -> case al_null(al_null(xa_avl_get(al_car(al_car(Acc)), Boxed))) of
            true -> true;
            false -> xa_acc_any_boxed_p(al_cdr(Acc), Boxed)
        end
    end.

%% Extended call-free worklist analyzer proving a region (including self tail-loops) makes no runtime calls that clobber scratch regs.
xa_o2_cf_ext_loop(Wl, Selffn, Allowcca, Mod, Mode) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Mode;
        false ->
            Item = al_car(Wl),
            Rem = al_cdr(Wl),
            Expr = al_nth(0, Item),
            Ctx = al_nth(1, Item),
            Tail = al_nth(2, Item),
            case ((Expr =:= nil orelse Expr =:= []) orelse is_number(Expr) orelse is_list(Expr)) of
                true -> xa_o2_cf_ext_loop(Rem, Selffn, Allowcca, Mod, Mode);
                false -> case is_atom(Expr) of
                    true -> Loc = xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)),
                    case (al_null((Loc =:= nil orelse Loc =:= [])) andalso (al_car(Loc) =:= 3)) of
                        true -> nil;
                        false -> xa_o2_cf_ext_loop(Rem, Selffn, Allowcca, Mod, Mode)
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xa_o2_cf_ext_loop(Rem, Selffn, Allowcca, Mod, Mode);
                        false -> Hd = al_car(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> nil;
                            false ->
                                Hname = al_str(Hd),
                                Args = al_cdr(Expr),
                                case ((Hname =:= "quote") orelse (Hname =:= "__xa_vec_lit")) of
                                    true -> xa_o2_cf_ext_loop(Rem, Selffn, Allowcca, Mod, Mode);
                                    false -> case (Hname =:= "__xa_uniq") of
                                        true -> xa_o2_cf_ext_loop(case al_pairp(al_cdr(Args)) of
    true -> [[al_nth(1, Args), Ctx, Tail] | Rem];
    false -> Rem
end, Selffn, Allowcca, Mod, Mode);
                                        false -> case ((Hname =:= "and") orelse (Hname =:= "or") orelse (Hname =:= "progn")) of
                                            true -> xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(Args, Ctx, Tail, Rem), Selffn, Allowcca, Mod, Mode);
                                            false -> case (Hname =:= "if") of
                                                true -> Argc = xa_list_len(Args),
                                                case ((Argc < 2) orelse (Argc > 3)) of
                                                    true -> nil;
                                                    false ->
                                                        CtxThn = xa_narrow_ctx_for_test(al_car(Args), Ctx, Mod),
                                                        Wl1 = [[al_car(Args), Ctx, nil] | [[al_nth(1, Args), CtxThn, Tail] | Rem]],
                                                        Wl2 = case (Argc =:= 3) of
                                                            true -> [[al_nth(2, Args), Ctx, Tail] | Wl1];
                                                            false -> Wl1
                                                        end,
                                                        xa_o2_cf_ext_loop(Wl2, Selffn, Allowcca, Mod, Mode)
                                                end;
                                                false -> case (Hname =:= "let") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse al_truthy(xa_bnds_any_boxed_p(al_car(Args), xa_fnctx_xfcboxed(Ctx)))) of
                                                        true -> nil;
                                                        false ->
                                                            Pr = xa_o2_cf2_push_bnds(al_car(Args), Ctx, Rem),
                                                            case (Pr =:= nil orelse Pr =:= []) of
                                                                true -> nil;
                                                                false ->
                                                                    Ctx2 = xa_expr_type_bind_let(al_car(Args), Ctx, xa_fnctx_xfcenv(Ctx), xa_fnctx_xfcfix(Ctx), Mod),
                                                                    xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(al_cdr(Args), Ctx2, Tail, al_cdr(Pr)), Selffn, Allowcca, Mod, Mode)
                                                            end
                                                    end;
                                                    false -> case (Hname =:= "let*") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse al_truthy(xa_bnds_any_boxed_p(al_car(Args), xa_fnctx_xfcboxed(Ctx)))) of
                                                            true -> nil;
                                                            false ->
                                                                Pr_1 = xa_o2_cf2_letstar_step(al_car(Args), Ctx, Mod, Rem),
                                                                case (Pr_1 =:= nil orelse Pr_1 =:= []) of
                                                                    true -> nil;
                                                                    false -> xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(al_cdr(Args), al_car(Pr_1), Tail, al_cdr(Pr_1)), Selffn, Allowcca, Mod, Mode)
                                                                end
                                                        end;
                                                        false -> case (Hname =:= "cond") of
                                                            true -> Pr_2 = xa_o2_cf2_cond_loop(Args, Ctx, Tail, Rem),
                                                            case (Pr_2 =:= nil orelse Pr_2 =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_cf_ext_loop(al_cdr(Pr_2), Selffn, Allowcca, Mod, Mode)
                                                            end;
                                                            false -> case (Hname =:= "case") of
                                                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Pr_3 = xa_o2_cf2_case_loop(al_cdr(Args), Ctx, Tail, [[al_car(Args), Ctx, nil] | Rem]),
                                                                        case (Pr_3 =:= nil orelse Pr_3 =:= []) of
                                                                            true -> nil;
                                                                            false -> xa_o2_cf_ext_loop(al_cdr(Pr_3), Selffn, Allowcca, Mod, Mode)
                                                                        end
                                                                end;
                                                                false -> case ((Hname =:= "values") andalso (Tail =:= true) andalso (xa_list_len(Args) =< 8) andalso al_null(xa_lex_lookup("values", xa_fnctx_xfcenv(Ctx)))) of
                                                                    true -> xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(Args, Ctx, Rem), Selffn, Allowcca, Mod, Mode);
                                                                    false -> Argc_1 = xa_list_len(Args),
                                                                    case ((al_len(Selffn) > 0) andalso (Hname =:= Selffn) andalso (Tail =:= true) andalso al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx))) andalso (Argc_1 =:= xa_list_len(xa_fnctx_xfcparams(Ctx)))) of
                                                                        true -> xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(Args, Ctx, Rem), Selffn, Allowcca, Mod, Mode);
                                                                        false -> case ((Tail =:= true) andalso (xa_fnctx_xfcinlinedepth(Ctx) =:= 0) andalso (xa_cg_arena_depth(Ctx) =:= 0) andalso al_null(xa_cmod_xcmprof(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx)) andalso al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx))) andalso al_truthy(begin
    Frec = xa_sb_get_val(Hname, xa_cmod_xcmfuns(Mod)),
    ((not (Frec =:= nil orelse Frec =:= [])) andalso (Argc_1 =:= al_nth(1, Frec)) andalso al_null(xa_o2_fn_f64abi_p(Hname, Mod)) andalso ((xa_cmod_declared_retcnt(Hname, Mod) =:= 1) orelse al_null(xa_sb_get(Hname, xa_cmod_xcminline(Mod)))))
end)) of
                                                                            true -> xa_o2_cf_ext_loop(xa_o2_cf2_push_nontail(Args, Ctx, Rem), Selffn, Allowcca, Mod, Mode);
                                                                            false -> case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
                                                                                true -> nil;
                                                                                false -> Br = xa_o2_cf2_builtin(Hname, Args, Argc_1, Ctx, Mod, Allowcca, Mode, Rem),
                                                                                case (Br =:= nil orelse Br =:= []) of
                                                                                    true -> nil;
                                                                                    false -> xa_o2_cf_ext_loop(al_cdr(Br), Selffn, Allowcca, Mod, al_car(Br))
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Return the extended register pool (`rbx/r14/r15` plus caller-saved `r11/r9/[r8]`) safe to allocate in a call-free self-TCO loop.
xa_o2_cf_loop_ext_regs(Fname, Body, Ctx, Mod) ->
    Res = xa_o2_cf_ext_loop(xa_o2_cf2_push_seq(Body, Ctx, true, nil), Fname, true, Mod, safe),
    case (Res =:= nil orelse Res =:= []) of
        true -> nil;
        false -> case (Res =:= 'dyn-cca') of
            true -> [3, 14, 15, 11, 9];
            false -> [3, 14, 15, 11, 9, 8]
        end
    end.

%% Push expressions with a shared context onto the basic call-free analysis worklist.
% -spec xa_o2_cf_push_list(list(A), B, xa_comp_expr_pair_list(A, B)) -> xa_comp_expr_pair_list(A, B).
xa_o2_cf_push_list(Es, Ctx, Wl) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Wl;
        false -> xa_o2_cf_push_list(al_cdr(Es), Ctx, [[al_car(Es) | Ctx] | Wl])
    end.

%% Push `let` binding RHS expressions onto the basic call-free analysis worklist.
xa_o2_cf_push_bnds(Bnds, Ctx, Wl) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [true | Wl];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B))) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> nil;
                false -> xa_o2_cf_push_bnds(al_cdr(Bnds), Ctx, [[al_nth(1, B) | Ctx] | Wl])
            end
    end.

%% Thread static types through `let*` bindings while queuing RHS forms for basic call-free analysis.
xa_o2_cf_letstar_step(Bnds, Curctx, Mod, Wl) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Curctx | Wl];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B))) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> nil;
                false ->
                    Vn = al_str(al_car(B)),
                    Ismut = al_null(al_null(xa_avl_get(Vn, xa_fnctx_xfcmut(Curctx)))),
                    Vt = case al_truthy(Ismut) of
                        true -> 0;
                        false -> xa_expr_type(al_nth(1, B), Curctx, Mod)
                    end,
                    Nenv = [[Vn | [0, 0, 0]] | xa_fnctx_xfcenv(Curctx)],
                    Nfix = [[Vn | Vt] | xa_fnctx_xfcfix(Curctx)],
                    Nctx = xa_ctx_with_fix(xa_ctx_with_env(Curctx, Nenv), Nfix),
                    xa_o2_cf_letstar_step(al_cdr(Bnds), Nctx, Mod, [[al_nth(1, B) | Curctx] | Wl])
            end
    end.

%% Queue non-default `cond` tests and clause bodies onto the basic call-free analysis worklist.
xa_o2_cf_cond_loop(Cls, Ctx, Wl) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | Wl];
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> nil;
            false -> Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    Tst = al_car(Cl),
                    Isdef = xa_cond_is_default_p(Tst, xa_lex_lookup("t", xa_fnctx_xfcenv(Ctx))),
                    Wl1 = case al_truthy(Isdef) of
                        true -> Wl;
                        false -> [[Tst | Ctx] | Wl]
                    end,
                    xa_o2_cf_cond_loop(al_cdr(Cls), Ctx, xa_o2_cf_push_list(al_cdr(Cl), Ctx, Wl1))
            end
        end
    end.

%% Verify that all `case` datums are nil, symbols, or fixnums so comparison needs no runtime helper call.
xa_o2_cf_case_datums_p(Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case al_null((is_list(Ds) andalso Ds =/= [])) of
            true -> nil;
            false -> D = al_car(Ds),
            case ((D =:= nil orelse D =:= []) orelse is_atom(D) orelse (is_number(D) andalso al_truthy(xa_fixnum_fits(D)))) of
                true -> xa_o2_cf_case_datums_p(al_cdr(Ds));
                false -> nil
            end
        end
    end.

%% Validate `case` datums and queue clause bodies for basic call-free analysis.
xa_o2_cf_case_loop(Cls, Ctx, Wl) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [true | Wl];
        false -> case al_null((is_list(Cls) andalso Cls =/= [])) of
            true -> nil;
            false -> Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> nil;
                false ->
                    Hd = al_car(Cl),
                    case al_truthy(xa_case_is_def_head_p(Hd)) of
                        true -> xa_o2_cf_case_loop(al_cdr(Cls), Ctx, xa_o2_cf_push_list(al_cdr(Cl), Ctx, Wl));
                        false -> case al_null(xa_o2_cf_case_datums_p(xa_case_norm_datums(Hd))) of
                            true -> nil;
                            false -> xa_o2_cf_case_loop(al_cdr(Cls), Ctx, xa_o2_cf_push_list(al_cdr(Cl), Ctx, Wl))
                        end
                    end
            end
        end
    end.

%% Recognize fixnum arithmetic, comparison, and bitwise builtins that emit inline instructions with no runtime calls.
xa_o2_cf_fxop_p(Hname, Argc) ->
    case ((Hname =:= "fx-") andalso ((Argc =:= 1) orelse (Argc =:= 2))) of
        true -> true;
        false -> case (not (Argc =:= 2)) of
            true -> nil;
            false -> ((Hname =:= "fx+") orelse (Hname =:= "fx*") orelse (Hname =:= "fx<") orelse (Hname =:= "fx<=") orelse (Hname =:= "fx>") orelse (Hname =:= "fx>=") orelse (Hname =:= "fx=") orelse (Hname =:= "fxand") orelse (Hname =:= "fxor") orelse (Hname =:= "fxxor") orelse (Hname =:= "fxshl") orelse (Hname =:= "fxshr"))
        end
    end.

%% Recognize inline type-predicate builtins that never emit runtime calls.
xa_o2_cf_pred_p(Hname) ->
    ((Hname =:= "null") orelse (Hname =:= "not") orelse (Hname =:= "pairp") orelse (Hname =:= "symbolp") orelse (Hname =:= "stringp") orelse (Hname =:= "numberp") orelse (Hname =:= "vecp") orelse (Hname =:= "mapp") orelse (Hname =:= "slicep") orelse (Hname =:= "f64p") orelse (Hname =:= "f64-vecp") orelse (Hname =:= "i64-vecp") orelse (Hname =:= "f32-vecp") orelse (Hname =:= "i32-vecp") orelse (Hname =:= "u8-vecp")).

%% Queue arguments of a fixnum builtin for call-free analysis, unwrapping zero-call terminal typed `i64-vec` loads.
xa_o2_cf_push_fxargs(Args, Argc, Ctx, Mod, Wl) ->
    case (Argc =:= 1) of
        true ->
            E1 = al_car(Args),
            case al_truthy(xa_o2_typed_i64vecref_p(E1, Ctx, Mod)) of
                true -> xa_o2_cf_push_list(al_cdr(E1), Ctx, Wl);
                false -> [[E1 | Ctx] | Wl]
            end;
        false ->
            E1_1 = al_car(Args),
            E2 = al_nth(1, Args),
            Wl1 = case al_truthy(xa_o2_typed_i64vecref_p(E2, Ctx, Mod)) of
                true -> xa_o2_cf_push_list(al_cdr(E2), Ctx, Wl);
                false -> [[E2 | Ctx] | Wl]
            end,
            case (al_truthy(xa_atom_in_p(E2, Ctx)) andalso al_truthy(xa_o2_typed_i64vecref_p(E1_1, Ctx, Mod))) of
                true -> xa_o2_cf_push_list(al_cdr(E1_1), Ctx, Wl1);
                false -> [[E1_1 | Ctx] | Wl1]
            end
    end.

%% Check whether a builtin call compiles completely inline (call-free) under current inferred argument types.
xa_o2_cf_builtin_p(Hname, Args, Argc, Ctx, Mod, Wl) ->
    case al_truthy(xa_o2_cf_fxop_p(Hname, Argc)) of
        true -> [true | xa_o2_cf_push_fxargs(Args, Argc, Ctx, Mod, Wl)];
        false -> case al_truthy(xa_o2_typed_pvecref_p(Hname, Args, Argc, Ctx, Mod)) of
            true -> [true | xa_o2_cf_push_list(Args, Ctx, Wl)];
            false -> case ((Argc =:= 2) andalso (Hname =:= "eq")) of
                true -> [true | xa_o2_cf_push_list(Args, Ctx, Wl)];
                false -> case ((Argc =:= 1) andalso al_truthy(xa_o2_cf_pred_p(Hname))) of
                    true -> [true | xa_o2_cf_push_list(Args, Ctx, Wl)];
                    false -> case ((Argc =:= 1) andalso (Hname =:= "string-length")) of
                        true -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "str") of
                            true -> [true | [[al_car(Args) | Ctx] | Wl]];
                            false -> nil
                        end;
                        false -> case ((Argc =:= 1) andalso (Hname =:= "vec-len")) of
                            true -> Vt = xa_expr_type(al_car(Args), Ctx, Mod),
                            case al_truthy(xa_boxed_vec_type_p(Vt, Mod)) of
                                true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                false -> nil
                            end;
                            false -> case ((Argc =:= 1) andalso (Hname =:= "i64-vec-len")) of
                                true -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "i64-vec") of
                                    true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                    false -> nil
                                end;
                                false -> case ((Argc =:= 1) andalso (Hname =:= "f32-vec-len")) of
                                    true -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "f32-vec") of
                                        true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                        false -> nil
                                    end;
                                    false -> case ((Argc =:= 1) andalso (Hname =:= "i32-vec-len")) of
                                        true -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "i32-vec") of
                                            true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                            false -> nil
                                        end;
                                        false -> case ((Argc =:= 1) andalso (Hname =:= "u8-vec-len")) of
                                            true -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "u8-vec") of
                                                true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                                false -> nil
                                            end;
                                            false -> case ((Argc =:= 1) andalso (Hname =:= "len")) of
                                                true -> Xt = xa_expr_type(al_car(Args), Ctx, Mod),
                                                case ((Xt =:= "str") orelse (Xt =:= "i64-vec") orelse (Xt =:= "f32-vec") orelse (Xt =:= "i32-vec") orelse (Xt =:= "u8-vec") orelse al_truthy(xa_boxed_vec_type_p(Xt, Mod))) of
                                                    true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                                    false -> nil
                                                end;
                                                false -> case ((Argc =:= 1) andalso ((Hname =:= "car") orelse (Hname =:= "cdr"))) of
                                                    true -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= "pair") of
                                                        true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                                        false -> nil
                                                    end;
                                                    false -> case ((Argc =:= 2) andalso ((Hname =:= "vec-ref") orelse (Hname =:= "at"))) of
                                                        true -> Vt_1 = xa_expr_type(al_car(Args), Ctx, Mod),
                                                        Nf = case is_list(Vt_1) of
                                                            true -> xa_typ_struct_nf(Vt_1, Mod);
                                                            false -> nil
                                                        end,
                                                        case ((is_number(Nf) andalso al_null(xa_raw_struct_p(Vt_1, Mod)) andalso is_number(al_nth(1, Args)) andalso (al_nth(1, Args) >= 0) andalso (al_nth(1, Args) =< Nf)) orelse (al_truthy(xa_adt_type_p(Vt_1, Mod)) andalso (al_nth(1, Args) =:= 0))) of
                                                            true -> [true | [[al_car(Args) | Ctx] | Wl]];
                                                            false -> nil
                                                        end;
                                                        false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso (Argc =:= 2) andalso (Hname =:= "bytes-u32-at")) of
                                                            true -> [true | xa_o2_cf_push_list(Args, Ctx, Wl)];
                                                            false -> case ((Argc =:= 2) andalso ((Hname =:= "<") orelse (Hname =:= "<=") orelse (Hname =:= ">") orelse (Hname =:= ">=") orelse (Hname =:= "=")) andalso al_truthy(xa_expr_fixnum_p(al_car(Args), Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod))) of
                                                                true -> [true | xa_o2_cf_push_list(Args, Ctx, Wl)];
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

%% Worklist analyzer verifying an expression subtree emits zero function or runtime-helper calls.
xa_o2_callfree_loop(Wl, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            Item = al_car(Wl),
            Rem = al_cdr(Wl),
            Expr = al_car(Item),
            Ctx = al_cdr(Item),
            case ((Expr =:= nil orelse Expr =:= []) orelse is_number(Expr) orelse is_list(Expr)) of
                true -> xa_o2_callfree_loop(Rem, Mod);
                false -> case is_atom(Expr) of
                    true -> Loc = xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)),
                    case (al_null((Loc =:= nil orelse Loc =:= [])) andalso (al_car(Loc) =:= 3)) of
                        true -> nil;
                        false -> xa_o2_callfree_loop(Rem, Mod)
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> xa_o2_callfree_loop(Rem, Mod);
                        false -> Hd = al_car(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> nil;
                            false ->
                                Hname = al_str(Hd),
                                Args = al_cdr(Expr),
                                case ((Hname =:= "quote") orelse (Hname =:= "__xa_vec_lit")) of
                                    true -> xa_o2_callfree_loop(Rem, Mod);
                                    false -> case (Hname =:= "__xa_uniq") of
                                        true -> xa_o2_callfree_loop(case al_pairp(al_cdr(Args)) of
    true -> [[al_nth(1, Args) | Ctx] | Rem];
    false -> Rem
end, Mod);
                                        false -> case ((Hname =:= "and") orelse (Hname =:= "or") orelse (Hname =:= "progn")) of
                                            true -> xa_o2_callfree_loop(xa_o2_cf_push_list(Args, Ctx, Rem), Mod);
                                            false -> case (Hname =:= "if") of
                                                true -> Argc = xa_list_len(Args),
                                                case ((Argc < 2) orelse (Argc > 3)) of
                                                    true -> nil;
                                                    false ->
                                                        CtxThn = xa_narrow_ctx_for_test(al_car(Args), Ctx, Mod),
                                                        Wl1 = [[al_car(Args) | Ctx] | [[al_nth(1, Args) | CtxThn] | Rem]],
                                                        Wl2 = case (Argc =:= 3) of
                                                            true -> [[al_nth(2, Args) | Ctx] | Wl1];
                                                            false -> Wl1
                                                        end,
                                                        xa_o2_callfree_loop(Wl2, Mod)
                                                end;
                                                false -> case (Hname =:= "let") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse al_truthy(xa_bnds_any_boxed_p(al_car(Args), xa_fnctx_xfcboxed(Ctx)))) of
                                                        true -> nil;
                                                        false ->
                                                            Pr = xa_o2_cf_push_bnds(al_car(Args), Ctx, Rem),
                                                            case (Pr =:= nil orelse Pr =:= []) of
                                                                true -> nil;
                                                                false ->
                                                                    Ctx2 = xa_expr_type_bind_let(al_car(Args), Ctx, xa_fnctx_xfcenv(Ctx), xa_fnctx_xfcfix(Ctx), Mod),
                                                                    xa_o2_callfree_loop(xa_o2_cf_push_list(al_cdr(Args), Ctx2, al_cdr(Pr)), Mod)
                                                            end
                                                    end;
                                                    false -> case (Hname =:= "let*") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args))) orelse al_truthy(xa_bnds_any_boxed_p(al_car(Args), xa_fnctx_xfcboxed(Ctx)))) of
                                                            true -> nil;
                                                            false ->
                                                                Pr_1 = xa_o2_cf_letstar_step(al_car(Args), Ctx, Mod, Rem),
                                                                case (Pr_1 =:= nil orelse Pr_1 =:= []) of
                                                                    true -> nil;
                                                                    false -> xa_o2_callfree_loop(xa_o2_cf_push_list(al_cdr(Args), al_car(Pr_1), al_cdr(Pr_1)), Mod)
                                                                end
                                                        end;
                                                        false -> case (Hname =:= "cond") of
                                                            true -> Pr_2 = xa_o2_cf_cond_loop(Args, Ctx, Rem),
                                                            case (Pr_2 =:= nil orelse Pr_2 =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_callfree_loop(al_cdr(Pr_2), Mod)
                                                            end;
                                                            false -> case (Hname =:= "case") of
                                                                true -> case al_null((is_list(Args) andalso Args =/= [])) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Pr_3 = xa_o2_cf_case_loop(al_cdr(Args), Ctx, [[al_car(Args) | Ctx] | Rem]),
                                                                        case (Pr_3 =:= nil orelse Pr_3 =:= []) of
                                                                            true -> nil;
                                                                            false -> xa_o2_callfree_loop(al_cdr(Pr_3), Mod)
                                                                        end
                                                                end;
                                                                false -> case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
                                                                    true -> nil;
                                                                    false -> Br = xa_o2_cf_builtin_p(Hname, Args, xa_list_len(Args), Ctx, Mod, Rem),
                                                                    case (Br =:= nil orelse Br =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_o2_callfree_loop(al_cdr(Br), Mod)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Entry point testing whether a list of expressions compiles without any function or runtime calls.
xa_o2_callfree_exprs_p(Exprs, Ctx, Mod) ->
    xa_o2_callfree_loop(xa_o2_cf_push_list(Exprs, Ctx, nil), Mod).

%% Add already-evaluated `let` sibling names as opaque entries so scratch-register call-free checks respect shadowing.
xa_env_add_acc_sibs(Acc, Env, Fix) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> [Env | Fix];
        false ->
            Aname = al_car(al_car(Acc)),
            xa_env_add_acc_sibs(al_cdr(Acc), [[Aname | [0, 0, 0]] | Env], [[Aname | 0] | Fix])
    end.

%% Add remaining `let` binding names as opaque entries to preserve shadowing during call-free analysis.
xa_env_add_bnd_sibs(Bnds, Env, Fix) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Env | Fix];
        false ->
            B = al_car(Bnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B)))) of
                true -> xa_env_add_bnd_sibs(al_cdr(Bnds), Env, Fix);
                false ->
                    Bn = al_str(al_car(B)),
                    xa_env_add_bnd_sibs(al_cdr(Bnds), [[Bn | [0, 0, 0]] | Env], [[Bn | 0] | Fix])
            end
    end.

%% Find `(first-free . first-non8)` unused candidate scratch registers in one scan so call-free analysis runs at most once.
xa_pick_free_scratch_pair(Cands, Env, FirstFree) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> [FirstFree];
        false ->
            R = al_car(Cands),
            case al_null(xa_env_uses_reg_p(Env, R)) of
                true ->
                    Ff = case (FirstFree =:= nil orelse FirstFree =:= []) of
                        true -> R;
                        false -> FirstFree
                    end,
                    case (not (R =:= 8)) of
                        true -> [Ff | R];
                        false -> xa_pick_free_scratch_pair(al_cdr(Cands), Env, Ff)
                    end;
                false -> xa_pick_free_scratch_pair(al_cdr(Cands), Env, FirstFree)
            end
    end.

%% Run call-free analysis once for a `let` binding's remaining scope, returning `nil`, `'dyn-cca`, or `'safe`.
xa_cg_let_scratch_res(Vname, Isfix, Sreg, Acc, Rembnds, Body, Outerctx, Tailo2, Mod) ->
    Boxed = xa_fnctx_xfcboxed(Outerctx),
    case ((not al_null(xa_avl_get(Vname, Boxed))) orelse al_truthy(xa_acc_any_boxed_p(Acc, Boxed)) orelse al_truthy(xa_bnds_any_boxed_p(Rembnds, Boxed))) of
        true -> nil;
        false ->
            Wl1 = xa_o2_cf2_push_nontail(xa_bnds_rhss(Rembnds, nil), Outerctx, nil),
            P1 = xa_env_add_acc_sibs(lists:reverse(Acc), xa_fnctx_xfcenv(Outerctx), xa_fnctx_xfcfix(Outerctx)),
            Nenv1 = [[Vname | [0, Sreg, 0]] | al_car(P1)],
            Nfix1 = [[Vname | Isfix] | al_cdr(P1)],
            P2 = xa_env_add_bnd_sibs(Rembnds, Nenv1, Nfix1),
            Chkctx = xa_ctx_with_fix(xa_ctx_with_env(Outerctx, al_car(P2)), al_cdr(P2)),
            Wl2 = xa_o2_cf2_push_seq(Body, Chkctx, Tailo2, Wl1),
            Selffn = case (al_truthy(Tailo2) andalso (al_len(xa_fnctx_xfcbodylbl(Outerctx)) > 0)) of
                true -> xa_fnctx_xfcfn(Outerctx);
                false -> ""
            end,
            xa_o2_cf_ext_loop(Wl2, Selffn, true, Mod, safe)
    end.

%% Prove it is safe to home a `let` variable in a caller-saved scratch register (`r8`/`r9`/`r11`) across remaining RHSs and body.
xa_cg_let_scratch_ok_p(Vname, Isfix, Sreg, Acc, Rembnds, Body, Outerctx, Tailo2, Mod) ->
    case (Sreg =:= nil orelse Sreg =:= []) of
        true -> nil;
        false ->
            Res = xa_cg_let_scratch_res(Vname, Isfix, Sreg, Acc, Rembnds, Body, Outerctx, Tailo2, Mod),
            case (Res =:= nil orelse Res =:= []) of
                true -> nil;
                false -> case ((Sreg =:= 8) andalso (Res =:= 'dyn-cca')) of
                    true -> nil;
                    false -> true
                end
            end
    end.

%% Choose the first free caller-saved scratch register proven safe for a `let` binding across the remaining scope.
xa_cg_let_pick_scratch(Cands, Vname, Isfix, Acc, Rembnds, Body, Outerctx, Tailo2, Mod) ->
    Fp = xa_pick_free_scratch_pair(Cands, xa_fnctx_xfcenv(Outerctx), nil),
    Ff = al_car(Fp),
    Fn8 = al_cdr(Fp),
    case (Ff =:= nil orelse Ff =:= []) of
        true -> nil;
        false ->
            Res = xa_cg_let_scratch_res(Vname, Isfix, Ff, Acc, Rembnds, Body, Outerctx, Tailo2, Mod),
            case (Res =:= nil orelse Res =:= []) of
                true -> nil;
                false -> case (Res =:= 'dyn-cca') of
                    true -> Fn8;
                    false -> Ff
                end
            end
    end.

%% Evaluate parallel `let` binding RHSs into callee-saved regs, reclaimed tail regs, call-free scratch regs, or stack spill slots.
xa_cg_let_eval(Bnds, Outerctx, Ctx, Mod, Acc, Tailo2, Allowscr, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [lists:reverse(Acc), Ctx, Mod];
        false ->
            B = al_car(Bnds),
            Vname = al_str(al_car(B)),
            Rhs = al_nth(1, B),
            Fregs = xa_fnctx_xfcfreeregs(Ctx),
            Isbox = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfcboxed(Ctx)))),
            Ismut = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfcmut(Ctx)))),
            case (al_null((Fregs =:= nil orelse Fregs =:= [])) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= [])) of
                true -> xa_cg_let_eval_reg(Vname, Rhs, al_car(Fregs), al_cdr(Fregs), al_cdr(Bnds), Outerctx, Ctx, Mod, Acc, Tailo2, Allowscr, Body);
                false -> case (al_truthy(Tailo2) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= [])) of
                    true -> xa_cg_let_eval_reclaim(Vname, Rhs, al_cdr(Bnds), Outerctx, Ctx, Mod, Acc, Allowscr, Body);
                    false -> Iscapt = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfccapt(Ctx)))),
                    Isfix = xa_fix_flag(Isbox, Ismut, Rhs, Outerctx, Mod),
                    Sreg = case (al_truthy(Allowscr) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= []) andalso (Iscapt =:= nil orelse Iscapt =:= [])) of
                        true -> xa_cg_let_pick_scratch([8, 9, 11], Vname, Isfix, Acc, al_cdr(Bnds), Body, Outerctx, Tailo2, Mod);
                        false -> nil
                    end,
                    case al_null((Sreg =:= nil orelse Sreg =:= [])) of
                        true -> xa_cg_let_eval_scratch(Vname, Rhs, Isfix, Sreg, al_cdr(Bnds), Outerctx, Ctx, Mod, Acc, Tailo2, Allowscr, Body);
                        false ->
                            Sp = xa_ctx_alloc_slot(Ctx),
                            Sl = al_car(Sp),
                            Ctx1 = al_cdr(Sp),
                            Evctx = xa_fnctx_upd(Outerctx, ':slot', xa_fnctx_xfcslot(Ctx1), ':maxslot', xa_fnctx_xfcmaxslot(Ctx1), ':freeregs', xa_fnctx_xfcfreeregs(Ctx1)),
                            Rr = xa_cg_expr(Rhs, nil, Evctx, Mod),
                            Ctx2 = xa_fnctx_upd(Ctx1, ':maxslot', xa_fnctx_xfcmaxslot(al_car(Rr))),
                            Mod2 = xa_emit(al_cdr(Rr), mov_mr(5, xa_slot_off(Sl), 0)),
                            Loc = [1, Sl, 0],
                            Ent = [Vname, Loc, Isfix],
                            xa_cg_let_eval(al_cdr(Bnds), Outerctx, Ctx2, Mod2, [Ent | Acc], Tailo2, Allowscr, Body)
                    end
                end
            end
    end.

%% Insert an unforgeable non-string placeholder binding into the context env to prevent inner allocations from reusing a claimed register.
xa_ctx_reserve_reg(Ctx, Reg) ->
    xa_ctx_with_env(Ctx, [['__xa_reg_rsv' | [0, Reg, 0]] | xa_fnctx_xfcenv(Ctx)]).

%% Evaluate a `let` binding RHS directly into a proven-safe caller-saved scratch register and reserve it in outerctx.
xa_cg_let_eval_scratch(Vname, Rhs, Isfix, Sreg, Rembnds, Outerctx, Ctx, Mod, Acc, Tailo2, Allowscr, Body) ->
    Evctx = xa_fnctx_upd(Outerctx, ':slot', xa_fnctx_xfcslot(Ctx), ':maxslot', xa_fnctx_xfcmaxslot(Ctx), ':freeregs', xa_fnctx_xfcfreeregs(Ctx)),
    Ev = case al_truthy(xa_atom_p(Rhs)) of
        true -> [xa_fnctx_xfcmaxslot(Ctx) | xa_emit_atom_into(Rhs, Sreg, Evctx, Mod)];
        false ->
            Rr = xa_cg_expr(Rhs, nil, Evctx, Mod),
            [xa_fnctx_xfcmaxslot(al_car(Rr)) | xa_emit(al_cdr(Rr), mov_rr(Sreg, 0))]
    end,
    Ctx2 = xa_fnctx_upd(Ctx, ':maxslot', al_car(Ev)),
    Outerctx2 = xa_ctx_reserve_reg(Outerctx, Sreg),
    Ent = [Vname, [0, Sreg, 0], Isfix],
    xa_cg_let_eval(Rembnds, Outerctx2, Ctx2, al_cdr(Ev), [Ent | Acc], Tailo2, Allowscr, Body).

%% Evaluate a tail-position `-O2` `let` binding and place it into a reclaimed dead callee-saved register, scratch register, or stack slot.
xa_cg_let_eval_reclaim(Vname, Rhs, Rembnds, Outerctx, Ctx, Mod, Acc, Allowscr, Body) ->
    Isfix = xa_fix_flag(nil, nil, Rhs, Outerctx, Mod),
    Evctx = xa_fnctx_upd(Outerctx, ':slot', xa_fnctx_xfcslot(Ctx), ':maxslot', xa_fnctx_xfcmaxslot(Ctx), ':freeregs', xa_fnctx_xfcfreeregs(Ctx)),
    Ev = case al_truthy(xa_atom_p(Rhs)) of
        true -> [xa_fnctx_xfcmaxslot(Ctx) | xa_emit_atom_into(Rhs, 0, Evctx, Mod)];
        false ->
            Rr = xa_cg_expr(Rhs, nil, Evctx, Mod),
            [xa_fnctx_xfcmaxslot(al_car(Rr)) | al_cdr(Rr)]
    end,
    Mx = al_car(Ev),
    Mod1 = al_cdr(Ev),
    Remexprs = xa_append_fast(xa_bnds_rhss(Rembnds, nil), Body),
    Accmask = xa_o2_acc_reg_mask(Acc, 0),
    Nfregs = xa_o2_reclaim_tail_regs_mask(xa_fnctx_xfcenv(Outerctx), nil, Remexprs, Accmask),
    case al_null((Nfregs =:= nil orelse Nfregs =:= [])) of
        true ->
            Reg = al_car(Nfregs),
            Ctx2 = xa_fnctx_upd(Ctx, ':maxslot', Mx, ':freeregs', al_cdr(Nfregs)),
            Outerctx2 = xa_ctx_reserve_reg(Outerctx, Reg),
            Mod2 = xa_emit(Mod1, mov_rr(Reg, 0)),
            Ent = [Vname, [0, Reg, 0], Isfix],
            xa_cg_let_eval(Rembnds, Outerctx2, Ctx2, Mod2, [Ent | Acc], true, Allowscr, Body);
        false ->
            Iscapt = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfccapt(Ctx)))),
            Sreg = case (al_truthy(Allowscr) andalso (Iscapt =:= nil orelse Iscapt =:= [])) of
                true -> xa_cg_let_pick_scratch([8, 9, 11], Vname, Isfix, Acc, Rembnds, Body, Outerctx, true, Mod1);
                false -> nil
            end,
            case al_null((Sreg =:= nil orelse Sreg =:= [])) of
                true ->
                    Ctx2_1 = xa_fnctx_upd(Ctx, ':maxslot', Mx, ':freeregs', nil),
                    Outerctx2_1 = xa_ctx_reserve_reg(Outerctx, Sreg),
                    Mod2_1 = xa_emit(Mod1, mov_rr(Sreg, 0)),
                    Ent_1 = [Vname, [0, Sreg, 0], Isfix],
                    xa_cg_let_eval(Rembnds, Outerctx2_1, Ctx2_1, Mod2_1, [Ent_1 | Acc], true, Allowscr, Body);
                false ->
                    Ctxm = xa_fnctx_upd(Ctx, ':maxslot', Mx, ':freeregs', nil),
                    Sp = xa_ctx_alloc_slot(Ctxm),
                    Sl = al_car(Sp),
                    Ctx2_2 = al_cdr(Sp),
                    Mod2_2 = xa_emit(Mod1, mov_mr(5, xa_slot_off(Sl), 0)),
                    Ent_2 = [Vname, [1, Sl, 0], Isfix],
                    xa_cg_let_eval(Rembnds, Outerctx, Ctx2_2, Mod2_2, [Ent_2 | Acc], true, Allowscr, Body)
            end
    end.

%% Evaluate a `let` binding RHS into a free callee-saved register, dispatching to the atomic fast path when possible.
xa_cg_let_eval_reg(Vname, Rhs, Reg, Remregs, Rembnds, Outerctx, Ctx, Mod, Acc, Tailo2, Allowscr, Body) ->
    Evctx = xa_fnctx_upd(Outerctx, ':slot', xa_fnctx_xfcslot(Ctx), ':maxslot', xa_fnctx_xfcmaxslot(Ctx), ':freeregs', xa_fnctx_xfcfreeregs(Ctx)),
    case al_truthy(xa_atom_p(Rhs)) of
        true -> xa_cg_let_eval_reg_atom(Vname, Rhs, Reg, Remregs, Rembnds, Outerctx, Ctx, Evctx, Mod, Acc, Tailo2, Allowscr, Body);
        false ->
            Isfix = xa_fix_flag(nil, nil, Rhs, Outerctx, Mod),
            Rr = xa_cg_expr(Rhs, nil, Evctx, Mod),
            Ctx2 = xa_fnctx_upd(Ctx, ':maxslot', xa_fnctx_xfcmaxslot(al_car(Rr)), ':freeregs', Remregs),
            Outerctx2 = xa_ctx_reserve_reg(Outerctx, Reg),
            Mod2 = xa_emit(al_cdr(Rr), mov_rr(Reg, 0)),
            Loc = [0, Reg, 0],
            Ent = [Vname, Loc, Isfix],
            xa_cg_let_eval(Rembnds, Outerctx2, Ctx2, Mod2, [Ent | Acc], Tailo2, Allowscr, Body)
    end.

%% Fast path that loads an atomic `let` binding RHS directly into a free callee-saved register without using rax.
xa_cg_let_eval_reg_atom(Vname, Rhs, Reg, Remregs, Rembnds, Outerctx, Ctx, Evctx, Mod, Acc, Tailo2, Allowscr, Body) ->
    Isfix = xa_fix_flag(nil, nil, Rhs, Outerctx, Mod),
    Mod2 = xa_emit_atom_into(Rhs, Reg, Evctx, Mod),
    Ctx2 = xa_fnctx_upd(Ctx, ':freeregs', Remregs),
    Outerctx2 = xa_ctx_reserve_reg(Outerctx, Reg),
    Loc = [0, Reg, 0],
    Ent = [Vname, Loc, Isfix],
    xa_cg_let_eval(Rembnds, Outerctx2, Ctx2, Mod2, [Ent | Acc], Tailo2, Allowscr, Body).

%% Install evaluated parallel `let` binding locations and static type flags into the body context.
xa_cg_let_bind(Pairs, Ctx, Mod) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> [Ctx | Mod];
        false ->
            P = al_car(Pairs),
            Vname = al_car(P),
            Loc = al_nth(1, P),
            Isfix = al_nth(2, P),
            xa_cg_let_bind_direct(Vname, Loc, Isfix, al_cdr(Pairs), Ctx, Mod)
    end.

%% Bind one evaluated `let` variable into the lexical environment and static type table before continuing.
xa_cg_let_bind_direct(Vname, Loc, Isfix, Rem, Ctx, Mod) ->
    Nenv = [[Vname | Loc] | xa_fnctx_xfcenv(Ctx)],
    Nfix = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx)],
    Ctx2 = xa_fnctx_upd(Ctx, ':env', Nenv, ':fix', Nfix),
    xa_cg_let_bind(Rem, Ctx2, Mod).

%% Compile `(let ((v e) ...) body ...)` with `-O2` tail-register reclamation, call-free scratch regs, and BCE/FBIP narrowing.
xa_cg_let(Args, Intail, Ctx, Mod) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    Savedenv = xa_fnctx_xfcenv(Ctx),
    Savedslot = xa_fnctx_xfcslot(Ctx),
    Savedregs = xa_fnctx_xfcfreeregs(Ctx),
    Savedfix = xa_fnctx_xfcfix(Ctx),
    Tailo2 = case al_truthy(xa_cmod_o2_p(Mod)) of true -> ((Intail =:= true) andalso al_null(xa_fnctx_xfcleaf(Ctx))); false -> nil end,
    Allowscr = case al_truthy(xa_cmod_o2_p(Mod)) of true -> (al_null(xa_fnctx_xfcleaf(Ctx)) andalso (not (Intail =:= 2))); false -> nil end,
    Initregs = case al_truthy(Tailo2) of
        true -> xa_o2_reclaim_tail_regs(Savedenv, Savedregs, xa_append_fast(xa_bnds_rhss(Bnds, nil), Body));
        false -> Savedregs
    end,
    Ctx0 = case al_truthy(Tailo2) of
        true -> xa_ctx_with_freeregs(Ctx, Initregs);
        false -> Ctx
    end,
    Ev = xa_cg_let_eval(Bnds, Ctx, Ctx0, Mod, nil, Tailo2, Allowscr, Body),
    Pairs = al_car(Ev),
    Ctx1 = al_nth(1, Ev),
    Mod1 = al_nth(2, Ev),
    Bd = xa_cg_let_bind(Pairs, Ctx1, Mod1),
    Ctx2 = xa_bce_narrow_let(Bnds, Ctx, Savedfix, al_car(Bd), al_cdr(Bd)),
    Mod2 = al_cdr(Bd),
    Rb = xa_cg_seq(Body, Intail, Ctx2, Mod2),
    Ctx3 = begin
        _Rec = al_car(Rb),
        xa_fnctx_upd(_Rec, ':env', Savedenv, ':slot', Savedslot, ':freeregs', Savedregs, ':fix', Savedfix)
    end,
    [Ctx3 | al_cdr(Rb)].

%% Check whether any active (unshadowed) binding in `env` currently occupying register `r` is referenced in `remexprs`.
xa_o2_reg_live_in_env_p(Env, R, Remexprs, Seen) ->
    case (Env =:= nil orelse Env =:= []) of
        true -> nil;
        false ->
            Ent = al_car(Env),
            Nm = al_car(Ent),
            Loc = al_cdr(Ent),
            case al_null(is_list(Nm)) of
                true -> case ((al_car(Loc) =:= 0) andalso (al_nth(1, Loc) =:= R)) of
                    true -> true;
                    false -> xa_o2_reg_live_in_env_p(al_cdr(Env), R, Remexprs, Seen)
                end;
                false -> case (not al_null(xa_avl_get(Nm, Seen))) of
                    true -> xa_o2_reg_live_in_env_p(al_cdr(Env), R, Remexprs, Seen);
                    false -> Nseen = xa_avl_put(Nm, true, Seen),
                    case ((al_car(Loc) =:= 0) andalso (al_nth(1, Loc) =:= R) andalso al_truthy(xa_exprs_use_var_p(Remexprs, Nm))) of
                        true -> true;
                        false -> xa_o2_reg_live_in_env_p(al_cdr(Env), R, Remexprs, Nseen)
                    end
                end
            end
    end.

%% Report whether scratch register `r` is free or holds only bindings dead in `remexprs` (reclaiming dead `savedenv` regs in tail position).
xa_o2_scratch_reg_free_p(R, Ctx, Savedenv, Remexprs, Tailo2) ->
    case al_null(xa_env_uses_reg_p(xa_fnctx_xfcenv(Ctx), R)) of
        true -> true;
        false -> case (al_null((Tailo2 =:= true)) andalso al_truthy(xa_env_uses_reg_p(Savedenv, R))) of
            true -> nil;
            false -> al_null(xa_o2_reg_live_in_env_p(xa_fnctx_xfcenv(Ctx), R, Remexprs, nil))
        end
    end.

%% Find `(first-free . first-non8)` available scratch registers (including dead intra-`let*` and tail `savedenv` regs) in one scan.
xa_pick_free_scratch_pair_dead(Cands, Ctx, Savedenv, Remexprs, Tailo2, FirstFree) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> [FirstFree];
        false ->
            R = al_car(Cands),
            case al_truthy(xa_o2_scratch_reg_free_p(R, Ctx, Savedenv, Remexprs, Tailo2)) of
                true ->
                    Ff = case (FirstFree =:= nil orelse FirstFree =:= []) of
                        true -> R;
                        false -> FirstFree
                    end,
                    case (not (R =:= 8)) of
                        true -> [Ff | R];
                        false -> xa_pick_free_scratch_pair_dead(al_cdr(Cands), Ctx, Savedenv, Remexprs, Tailo2, Ff)
                    end;
                false -> xa_pick_free_scratch_pair_dead(al_cdr(Cands), Ctx, Savedenv, Remexprs, Tailo2, FirstFree)
            end
    end.

%% Check whether a `let*` binding `vname` remains unshadowed through `rembnds` and is referenced in `body`.
xa_cg_letstar_live_to_body_p(Vname, Rembnds, Body) ->
    case (Rembnds =:= nil orelse Rembnds =:= []) of
        true -> xa_exprs_use_var_p(Body, Vname);
        false -> case (al_pairp(al_car(Rembnds)) andalso is_atom(al_car(al_car(Rembnds))) andalso (al_str(al_car(al_car(Rembnds))) =:= Vname)) of
            true -> nil;
            false -> xa_cg_letstar_live_to_body_p(Vname, al_cdr(Rembnds), Body)
        end
    end.

%% Extract the shortest prefix of `rembnds` (stopping before any shadow of `vname`) containing all references to `vname`.
xa_cg_letstar_live_prefix_loop(Vname, Rembnds, Cur, Best) ->
    case (Rembnds =:= nil orelse Rembnds =:= []) of
        true -> lists:reverse(Best);
        false ->
            B = al_car(Rembnds),
            case (al_null((is_list(B) andalso B =/= [])) orelse al_null(is_atom(al_car(B))) orelse al_null(al_pairp(al_cdr(B)))) of
                true -> lists:reverse(Best);
                false ->
                    Ncur = [B | Cur],
                    Nbest = case al_truthy(xa_exprs_use_var_p([al_nth(1, B)], Vname)) of
                        true -> Ncur;
                        false -> Best
                    end,
                    case (al_str(al_car(B)) =:= Vname) of
                        true -> lists:reverse(Nbest);
                        false -> xa_cg_letstar_live_prefix_loop(Vname, al_cdr(Rembnds), Ncur, Nbest)
                    end
            end
    end.

%% Recognize a terminal unshadowed 3-arg container-update builtin (`put`/`*-vec-set`/`map-put`) with atomic args so `sreg` is read into `rdi/rsi/rdx` before any call.
xa_cg_atomic_call_rhs_p(Rhs, Ctx, Mod) ->
    case (al_null((is_list(Rhs) andalso Rhs =/= [])) orelse al_null(is_atom(al_car(Rhs)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Rhs)),
            Args = al_cdr(Rhs),
            case (xa_list_len(Args) =:= 3) of true -> case ((Hn =:= "put") orelse (Hn =:= "i64-vec-set") orelse (Hn =:= "vec-set") orelse (Hn =:= "f64-vec-set") orelse (Hn =:= "f32-vec-set") orelse (Hn =:= "i32-vec-set") orelse (Hn =:= "u8-vec-set") orelse (Hn =:= "map-put")) of true -> case al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) of true -> xa_all_atoms_in_p(Args, Ctx); false -> nil end; false -> nil end; false -> nil end
    end.

%% Split a non-empty list into `(init . last)` via tail-recursive accumulation.
xa_list_init_last(Xs, Acc) ->
    case al_null(al_cdr(Xs)) of
        true -> [lists:reverse(Acc) | al_car(Xs)];
        false -> xa_list_init_last(al_cdr(Xs), [al_car(Xs) | Acc])
    end.

%% Run call-free analysis once over a `let*` binding's live range (full scope or live prefix), returning `nil`, `'dyn-cca`, or `'safe`.
xa_cg_letstar_scratch_res(Vname, Isfix, Sreg, Rembnds, Body, Ctx, Tailo2, Mod) ->
    Boxed = xa_fnctx_xfcboxed(Ctx),
    case ((not al_null(xa_avl_get(Vname, Boxed))) orelse al_truthy(xa_bnds_any_boxed_p(Rembnds, Boxed))) of
        true -> nil;
        false ->
            Nenv = [[Vname | [0, Sreg, 0]] | xa_fnctx_xfcenv(Ctx)],
            Nfix = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx)],
            Chkctx = xa_ctx_with_fix(xa_ctx_with_env(Ctx, Nenv), Nfix),
            ToBody = xa_cg_letstar_live_to_body_p(Vname, Rembnds, Body),
            case al_truthy(ToBody) of
                true ->
                    Wexpr = ['let*', Rembnds, [progn | Body]],
                    Selffn = case (al_truthy(Tailo2) andalso (al_len(xa_fnctx_xfcbodylbl(Ctx)) > 0)) of
                        true -> xa_fnctx_xfcfn(Ctx);
                        false -> ""
                    end,
                    xa_o2_cf_ext_loop([[Wexpr, Chkctx, Tailo2]], Selffn, true, Mod, safe);
                false ->
                    Pref = xa_cg_letstar_live_prefix_loop(Vname, Rembnds, nil, nil),
                    case (Pref =:= nil orelse Pref =:= []) of
                        true -> safe;
                        false ->
                            Il = xa_list_init_last(Pref, nil),
                            Initb = al_car(Il),
                            Lastb = al_cdr(Il),
                            Step = xa_o2_cf2_letstar_step(Initb, Chkctx, Mod, nil),
                            Lastctx = case (Step =:= nil orelse Step =:= []) of
                                true -> nil;
                                false -> al_car(Step)
                            end,
                            ChkPref = case ((not (Lastctx =:= nil orelse Lastctx =:= [])) andalso al_truthy(xa_cg_atomic_call_rhs_p(al_nth(1, Lastb), Lastctx, Mod))) of
                                true -> Initb;
                                false -> Pref
                            end,
                            case (ChkPref =:= nil orelse ChkPref =:= []) of
                                true -> safe;
                                false -> xa_o2_cf_ext_loop([[['let*', ChkPref, 0], Chkctx, nil]], "", true, Mod, safe)
                            end
                    end
            end
    end.

%% Prove a `let*` binding can safely live in a caller-saved scratch register across its live range (or full remaining scope).
xa_cg_letstar_scratch_ok_p(Vname, Isfix, Sreg, Rembnds, Body, Ctx, Tailo2, Mod) ->
    case (Sreg =:= nil orelse Sreg =:= []) of
        true -> nil;
        false ->
            Res = xa_cg_letstar_scratch_res(Vname, Isfix, Sreg, Rembnds, Body, Ctx, Tailo2, Mod),
            case (Res =:= nil orelse Res =:= []) of
                true -> nil;
                false -> case ((Sreg =:= 8) andalso (Res =:= 'dyn-cca')) of
                    true -> nil;
                    false -> true
                end
            end
    end.

%% Select the first available caller-saved scratch register (including dead intra-`let*` and tail regs) proven call-free over `vname`'s live range.
xa_cg_letstar_pick_scratch(Cands, Vname, Isfix, Rembnds, Body, Ctx, Savedenv, Remexprs, Tailo2, Mod) ->
    Fp = xa_pick_free_scratch_pair_dead(Cands, Ctx, Savedenv, Remexprs, Tailo2, nil),
    Ff = al_car(Fp),
    Fn8 = al_cdr(Fp),
    case (Ff =:= nil orelse Ff =:= []) of
        true -> nil;
        false ->
            Res = xa_cg_letstar_scratch_res(Vname, Isfix, Ff, Rembnds, Body, Ctx, Tailo2, Mod),
            case (Res =:= nil orelse Res =:= []) of
                true -> nil;
                false -> case (Res =:= 'dyn-cca') of
                    true -> Fn8;
                    false -> Ff
                end
            end
    end.

%% Sequentially evaluate and bind `let*` bindings into free regs, reclaimed regs, scratch regs, or stack slots with BCE facts.
xa_cg_letstar_loop(Bnds, Tailo2, Allowscr, Body, Savedenv, Ctx, Mod) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Ctx | Mod];
        false ->
            B = al_car(Bnds),
            Vname = al_str(al_car(B)),
            Rhs = al_nth(1, B),
            Fregs = xa_fnctx_xfcfreeregs(Ctx),
            Isbox = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfcboxed(Ctx)))),
            Ismut = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfcmut(Ctx)))),
            case (al_null((Fregs =:= nil orelse Fregs =:= [])) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= [])) of
                true -> xa_cg_letstar_reg(Vname, Rhs, al_car(Fregs), al_cdr(Fregs), al_cdr(Bnds), Tailo2, Allowscr, Body, Savedenv, Ctx, Mod);
                false -> case (al_truthy(Tailo2) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= [])) of
                    true -> xa_cg_letstar_reclaim(Vname, Rhs, al_cdr(Bnds), Allowscr, Body, Savedenv, Ctx, Mod);
                    false -> Iscapt = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfccapt(Ctx)))),
                    Isfix = xa_fix_flag(Isbox, Ismut, Rhs, Ctx, Mod),
                    Remexprs = case (al_truthy(Allowscr) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= []) andalso (Iscapt =:= nil orelse Iscapt =:= [])) of
                        true -> [Rhs | xa_append_fast(xa_bnds_rhss(al_cdr(Bnds), nil), Body)];
                        false -> nil
                    end,
                    Sreg = case (al_truthy(Allowscr) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= []) andalso (Iscapt =:= nil orelse Iscapt =:= [])) of
                        true -> xa_cg_letstar_pick_scratch([8, 9, 11], Vname, Isfix, al_cdr(Bnds), Body, Ctx, Savedenv, Remexprs, Tailo2, Mod);
                        false -> nil
                    end,
                    case al_null((Sreg =:= nil orelse Sreg =:= [])) of
                        true -> xa_cg_letstar_scratch(Vname, Rhs, Isfix, Sreg, al_cdr(Bnds), Tailo2, Allowscr, Body, Savedenv, Ctx, Mod);
                        false ->
                            Sp = xa_ctx_alloc_slot(Ctx),
                            Sl = al_car(Sp),
                            Ctx1 = al_cdr(Sp),
                            Rr = xa_cg_expr(Rhs, nil, Ctx1, Mod),
                            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), Rr),
                            Mod2 = al_cdr(Rr),
                            Mod3 = xa_emit(Mod2, mov_mr(5, xa_slot_off(Sl), 0)),
                            Loc = [1, Sl, 0],
                            Nenv = [[Vname | Loc] | xa_fnctx_xfcenv(Ctx2)],
                            Nfix0 = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx2)],
                            Nfix = xa_bce_add_bnd(Vname, Loc, Rhs, Ctx, Nenv, Nfix0, Mod2),
                            Ctx3 = xa_fnctx_upd(Ctx2, ':env', Nenv, ':fix', Nfix),
                            xa_cg_letstar_loop(al_cdr(Bnds), Tailo2, Allowscr, Body, Savedenv, Ctx3, Mod3)
                    end
                end
            end
    end.

%% Evaluate a `let*` binding into a caller-saved scratch register and install it immediately into the lexical environment.
xa_cg_letstar_scratch(Vname, Rhs, Isfix, Sreg, Rembnds, Tailo2, Allowscr, Body, Savedenv, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Ev = case al_truthy(xa_atom_p(Rhs)) of
        true -> [Ctx | xa_emit_atom_into(Rhs, Sreg, Ctx, Mod)];
        false ->
            Rr = xa_cg_expr(Rhs, nil, Ctx, Mod),
            [xa_ctx_restore_car(Saved, Rr) | xa_emit(al_cdr(Rr), mov_rr(Sreg, 0))]
    end,
    Ctx1 = al_car(Ev),
    Loc = [0, Sreg, 0],
    Nenv = [[Vname | Loc] | xa_fnctx_xfcenv(Ctx1)],
    Nfix0 = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx1)],
    Nfix = xa_bce_add_bnd(Vname, Loc, Rhs, Ctx, Nenv, Nfix0, al_cdr(Ev)),
    Ctx2 = xa_ctx_with_fix(xa_ctx_with_env(Ctx1, Nenv), Nfix),
    xa_cg_letstar_loop(Rembnds, Tailo2, Allowscr, Body, Savedenv, Ctx2, al_cdr(Ev)).

%% Evaluate a tail-position `-O2` `let*` binding and place it in a reclaimed dead register, scratch register, or stack slot.
xa_cg_letstar_reclaim(Vname, Rhs, Rembnds, Allowscr, Body, Savedenv, Ctx, Mod) ->
    Isfix = xa_fix_flag(nil, nil, Rhs, Ctx, Mod),
    Saved = xa_fnctx_xfcslot(Ctx),
    Ev = case al_truthy(xa_atom_p(Rhs)) of
        true -> [Ctx | xa_emit_atom_into(Rhs, 0, Ctx, Mod)];
        false ->
            Rr = xa_cg_expr(Rhs, nil, Ctx, Mod),
            [xa_ctx_restore_car(Saved, Rr) | al_cdr(Rr)]
    end,
    Ctx1 = al_car(Ev),
    Mod1 = al_cdr(Ev),
    Remexprs = xa_append_fast(xa_bnds_rhss(Rembnds, nil), Body),
    Nfregs = xa_o2_reclaim_tail_regs(xa_fnctx_xfcenv(Ctx1), nil, Remexprs),
    case al_null((Nfregs =:= nil orelse Nfregs =:= [])) of
        true ->
            Reg = al_car(Nfregs),
            Mod2 = xa_emit(Mod1, mov_rr(Reg, 0)),
            Loc = [0, Reg, 0],
            Nenv = [[Vname | Loc] | xa_fnctx_xfcenv(Ctx1)],
            Nfix0 = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx1)],
            Nfix = xa_bce_add_bnd(Vname, Loc, Rhs, Ctx, Nenv, Nfix0, Mod2),
            Ctx2 = xa_fnctx_upd(Ctx1, ':env', Nenv, ':freeregs', al_cdr(Nfregs), ':fix', Nfix),
            xa_cg_letstar_loop(Rembnds, true, Allowscr, Body, Savedenv, Ctx2, Mod2);
        false ->
            Iscapt = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfccapt(Ctx1)))),
            Sreg = case (al_truthy(Allowscr) andalso (Iscapt =:= nil orelse Iscapt =:= [])) of
                true -> xa_cg_letstar_pick_scratch([8, 9, 11], Vname, Isfix, Rembnds, Body, Ctx1, Savedenv, Remexprs, true, Mod1);
                false -> nil
            end,
            case al_null((Sreg =:= nil orelse Sreg =:= [])) of
                true ->
                    Mod2_1 = xa_emit(Mod1, mov_rr(Sreg, 0)),
                    Loc_1 = [0, Sreg, 0],
                    Nenv_1 = [[Vname | Loc_1] | xa_fnctx_xfcenv(Ctx1)],
                    Nfix0_1 = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx1)],
                    Nfix_1 = xa_bce_add_bnd(Vname, Loc_1, Rhs, Ctx, Nenv_1, Nfix0_1, Mod2_1),
                    Ctx2_1 = xa_ctx_with_fix(xa_ctx_with_env(Ctx1, Nenv_1), Nfix_1),
                    xa_cg_letstar_loop(Rembnds, true, Allowscr, Body, Savedenv, Ctx2_1, Mod2_1);
                false ->
                    Sp = xa_ctx_alloc_slot(Ctx1),
                    Sl = al_car(Sp),
                    Ctx2_2 = al_cdr(Sp),
                    Mod2_2 = xa_emit(Mod1, mov_mr(5, xa_slot_off(Sl), 0)),
                    Loc_2 = [1, Sl, 0],
                    Nenv_2 = [[Vname | Loc_2] | xa_fnctx_xfcenv(Ctx2_2)],
                    Nfix0_2 = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx2_2)],
                    Nfix_2 = xa_bce_add_bnd(Vname, Loc_2, Rhs, Ctx, Nenv_2, Nfix0_2, Mod2_2),
                    Ctx3 = xa_fnctx_upd(Ctx2_2, ':env', Nenv_2, ':freeregs', nil, ':fix', Nfix_2),
                    xa_cg_letstar_loop(Rembnds, true, Allowscr, Body, Savedenv, Ctx3, Mod2_2)
            end
    end.

%% Evaluate a `let*` binding into a free callee-saved register, using the atomic fast path when possible.
xa_cg_letstar_reg(Vname, Rhs, Reg, Remregs, Rembnds, Tailo2, Allowscr, Body, Savedenv, Ctx, Mod) ->
    case al_truthy(xa_atom_p(Rhs)) of
        true -> xa_cg_letstar_reg_atom(Vname, Rhs, Reg, Remregs, Rembnds, Tailo2, Allowscr, Body, Savedenv, Ctx, Mod);
        false ->
            Isfix = xa_fix_flag(nil, nil, Rhs, Ctx, Mod),
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_cg_expr(Rhs, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, Rr),
            Mod2 = xa_emit(al_cdr(Rr), mov_rr(Reg, 0)),
            Loc = [0, Reg, 0],
            Nenv = [[Vname | Loc] | xa_fnctx_xfcenv(Ctx1)],
            Nfix0 = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx1)],
            Nfix = xa_bce_add_bnd(Vname, Loc, Rhs, Ctx, Nenv, Nfix0, Mod2),
            Ctx2 = xa_fnctx_upd(Ctx1, ':env', Nenv, ':freeregs', Remregs, ':fix', Nfix),
            xa_cg_letstar_loop(Rembnds, Tailo2, Allowscr, Body, Savedenv, Ctx2, Mod2)
    end.

%% Fast path loading an atomic `let*` RHS directly into a callee-saved register and recording its BCE/type facts.
xa_cg_letstar_reg_atom(Vname, Rhs, Reg, Remregs, Rembnds, Tailo2, Allowscr, Body, Savedenv, Ctx, Mod) ->
    Isfix = xa_fix_flag(nil, nil, Rhs, Ctx, Mod),
    Mod2 = xa_emit_atom_into(Rhs, Reg, Ctx, Mod),
    Loc = [0, Reg, 0],
    Nenv = [[Vname | Loc] | xa_fnctx_xfcenv(Ctx)],
    Nfix0 = [[Vname | Isfix] | xa_fnctx_xfcfix(Ctx)],
    Nfix = xa_bce_add_bnd(Vname, Loc, Rhs, Ctx, Nenv, Nfix0, Mod2),
    Ctx2 = xa_fnctx_upd(Ctx, ':env', Nenv, ':freeregs', Remregs, ':fix', Nfix),
    xa_cg_letstar_loop(Rembnds, Tailo2, Allowscr, Body, Savedenv, Ctx2, Mod2).

%% Compile `(let* ((v e) ...) body ...)` with sequential scoping, `-O2` register reclamation, and scope restoration on exit.
xa_cg_letstar(Args, Intail, Ctx, Mod) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    Savedenv = xa_fnctx_xfcenv(Ctx),
    Savedslot = xa_fnctx_xfcslot(Ctx),
    Savedregs = xa_fnctx_xfcfreeregs(Ctx),
    Savedfix = xa_fnctx_xfcfix(Ctx),
    Tailo2 = case al_truthy(xa_cmod_o2_p(Mod)) of true -> ((Intail =:= true) andalso al_null(xa_fnctx_xfcleaf(Ctx))); false -> nil end,
    Allowscr = case al_truthy(xa_cmod_o2_p(Mod)) of true -> (al_null(xa_fnctx_xfcleaf(Ctx)) andalso (not (Intail =:= 2))); false -> nil end,
    Initregs = case al_truthy(Tailo2) of
        true -> xa_o2_reclaim_tail_regs(Savedenv, Savedregs, xa_append_fast(xa_bnds_rhss(Bnds, nil), Body));
        false -> Savedregs
    end,
    Ctx0 = case al_truthy(Tailo2) of
        true -> xa_ctx_with_freeregs(Ctx, Initregs);
        false -> Ctx
    end,
    Bd = xa_cg_letstar_loop(Bnds, Tailo2, Allowscr, Body, Savedenv, Ctx0, Mod),
    Ctx1 = al_car(Bd),
    Mod1 = al_cdr(Bd),
    Rb = xa_cg_seq(Body, Intail, Ctx1, Mod1),
    Ctx2 = begin
        _Rec = al_car(Rb),
        xa_fnctx_upd(_Rec, ':env', Savedenv, ':slot', Savedslot, ':freeregs', Savedregs, ':fix', Savedfix)
    end,
    [Ctx2 | al_cdr(Rb)].

%% Compile short-circuiting `(and ...)` with flow-sensitive narrowing across successive operands.
xa_cg_and(Args, Intail, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_rrip(0, "rt_val_t")))];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_expr(al_car(Args), Intail, Ctx, Mod);
            false -> Savedfix = xa_fnctx_xfcfix(Ctx),
            Lp = xa_cmod_label(".Land_d_", Mod),
            Ldone = al_car(Lp),
            Mod2 = al_cdr(Lp),
            Res = xa_cg_and_loop(Args, Ldone, Intail, Ctx, Mod2),
            Ctxf = xa_ctx_with_fix(al_car(Res), Savedfix),
            case (Intail =:= true) of
                true -> xa_cg_and_tail_end(Ldone, Ctxf, al_cdr(Res));
                false ->
                    Mod3 = xa_emit(al_cdr(Res), label(Ldone)),
                    [Ctxf | Mod3]
            end
        end
    end.

%% Emit the shared short-circuit exit label and tail epilogue for tail-position `and`/`or` expressions.
xa_cg_and_tail_end(Ldone, Ctx, Mod) ->
    Mod2 = xa_emit(Mod, label(Ldone)),
    [Ctx | xa_finish_tail(true, Ctx, Mod2)].

%% Emit sequential short-circuit checks for `(and ...)`, branching out on `nil` (7) and narrowing subsequent operands.
xa_cg_and_loop(Args, Ldone, Intail, Ctx, Mod) ->
    case al_null(al_cdr(Args)) of
        true -> xa_cg_expr(al_car(Args), Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(al_car(Args), nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Mod2 = xa_emit(al_cdr(R1), cmp_ri(0, 7)),
            Mod3 = xa_emit(Mod2, jcc("e", Ldone)),
            Ctx2 = xa_narrow_ctx_for_test(al_car(Args), Ctx1, Mod3),
            xa_cg_and_loop(al_cdr(Args), Ldone, Intail, Ctx2, Mod3)
    end.

%% Compile short-circuiting `(or ...)`, returning the first truthy operand and narrowing false branches as it advances.
xa_cg_or(Args, Intail, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(xa_clear_mv_if2(Intail, Mod), mov_ri(0, 7)))];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_expr(al_car(Args), Intail, Ctx, Mod);
            false -> Savedfix = xa_fnctx_xfcfix(Ctx),
            Lp = xa_cmod_label(".Lor_d_", Mod),
            Ldone = al_car(Lp),
            Mod2 = al_cdr(Lp),
            Res = xa_cg_or_loop(Args, Ldone, Intail, Ctx, Mod2),
            Ctxf = xa_ctx_with_fix(al_car(Res), Savedfix),
            case (Intail =:= true) of
                true -> xa_cg_and_tail_end(Ldone, Ctxf, al_cdr(Res));
                false ->
                    Mod3 = xa_emit(al_cdr(Res), label(Ldone)),
                    [Ctxf | Mod3]
            end
        end
    end.

%% Emit sequential short-circuit checks for `(or ...)`, branching out on non-`nil` and narrowing falsy facts for remaining terms.
xa_cg_or_loop(Args, Ldone, Intail, Ctx, Mod) ->
    case al_null(al_cdr(Args)) of
        true -> xa_cg_expr(al_car(Args), Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(al_car(Args), nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Mod2 = xa_emit(al_cdr(R1), cmp_ri(0, 7)),
            Mod3 = xa_emit(Mod2, jcc("ne", Ldone)),
            Ctx2 = xa_narrow_ctx_for_false(al_car(Args), Ctx1, Mod3),
            xa_cg_or_loop(al_cdr(Args), Ldone, Intail, Ctx2, Mod3)
    end.

%% Compile `(cond (test body ...) ...)` with short-circuit branch fusion and flow-sensitive false-branch narrowing.
xa_cg_cond(Cls, Intail, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(xa_clear_mv_if2(Intail, Mod), mov_ri(0, 7)))];
        false ->
            Savedfix = xa_fnctx_xfcfix(Ctx),
            Lp = xa_cmod_label(".Lcond_d_", Mod),
            Ldone = al_car(Lp),
            Mod2 = al_cdr(Lp),
            Res = xa_cg_cond_loop(Cls, Ldone, Intail, Ctx, Mod2),
            Ctxf = xa_ctx_with_fix(al_car(Res), Savedfix),
            case (Intail =:= true) of
                true -> [Ctxf | al_cdr(Res)];
                false ->
                    Mod3 = xa_emit(al_cdr(Res), label(Ldone)),
                    [Ctxf | Mod3]
            end
    end.

%% else/otherwise act as the catch-all clause only when not bound as a local, global or function.
xa_cg_kw_free_p(Nm, Ctx, Mod) ->
    (al_null(xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx))) andalso al_null(xa_sb_has_p(Nm, xa_cmod_xcmglobs(Mod))) andalso al_null(xa_sb_has_p(Nm, xa_cmod_xcmfuns(Mod)))).

%% Emit `cond` clauses in order, handling catch-all `t`/`else`/`otherwise`, test-only clauses, and fused-branch clauses.
xa_cg_cond_loop(Cls, Ldone, Intail, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_ri(0, 7)))];
        false ->
            Cl = al_car(Cls),
            Tst = al_car(Cl),
            Body = al_cdr(Cl),
            case (((Tst =:= true) andalso al_null(xa_lex_lookup("t", xa_fnctx_xfcenv(Ctx)))) orelse ((Tst =:= 'else') andalso al_truthy(xa_cg_kw_free_p("else", Ctx, Mod))) orelse ((Tst =:= otherwise) andalso al_truthy(xa_cg_kw_free_p("otherwise", Ctx, Mod)))) of
                true -> xa_cg_cond_tclause(Body, Intail, Ctx, Mod);
                false ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    Np = xa_cmod_label(".Ln", Mod),
                    Lnxt = al_car(Np),
                    Mod2 = al_cdr(Np),
                    case al_null((Body =:= nil orelse Body =:= [])) of
                        true -> xa_cg_cond_fused(Tst, Body, al_cdr(Cls), Lnxt, Ldone, Intail, Ctx, Mod2);
                        false ->
                            Rtst = xa_cg_expr(Tst, nil, Ctx, Mod2),
                            Ctx1 = xa_ctx_restore_car(Saved, Rtst),
                            Mod3 = xa_emit(al_cdr(Rtst), cmp_ri(0, 7)),
                            Mod4 = xa_emit(Mod3, jcc("e", Lnxt)),
                            Mod5 = xa_finish_tail(Intail, Ctx1, Mod4),
                            Mod6 = xa_cg_cond_jmpdone(Intail, Ldone, Mod5),
                            Mod7 = xa_emit(Mod6, label(Lnxt)),
                            CtxNx = xa_narrow_ctx_for_false(Tst, Ctx1, Mod7),
                            xa_cg_cond_loop(al_cdr(Cls), Ldone, Intail, CtxNx, Mod7)
                    end
            end
    end.

%% Compile a `cond` `(vecp v)` clause with a fall-through subtag-104 boxed-vector fast path and a forward-only 120/152 raw-struct path.
xa_cg_cond_vecp_split(V, Tst, Body, Remcls, Lnxt, Ldone, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Lp1 = xa_cmod_label(".Lvr", Mod),
    Lraw = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lvt", al_cdr(Lp1)),
    Lrawthn = al_car(Lp2),
    M0 = xa_emit_atom_into(V, 0, Ctx, al_cdr(Lp2)),
    M1 = xa_emit(M0, lea_rm(1, 0, -5), test_ri(1, 7), jcc("ne", Lnxt), mov_rm(1, 0, -5), and_ri(1, 248), cmp_ri(1, 104), jcc("ne", Lraw)),
    CtxThn = xa_narrow_ctx_for_test(Tst, Ctx, M1),
    FixNs = [['__vecp_nosplit' | true] | xa_fnctx_xfcfix(CtxThn)],
    CtxBvec = xa_ctx_with_fix(CtxThn, xa_bce_add_bvec(al_str(V), FixNs, CtxThn)),
    Rb = xa_cg_seq(Body, Intail, CtxBvec, M1),
    Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rb), xa_fnctx_xfcfix(Ctx)),
    M2 = xa_cg_cond_jmpdone(Intail, Ldone, al_cdr(Rb)),
    Mraw = xa_emit(M2, label(Lraw), cmp_ri(1, 120), jcc("e", Lrawthn), cmp_ri(1, 152), jcc("ne", Lnxt), label(Lrawthn)),
    CtxRaw = xa_ctx_with_fix(Ctx2, FixNs),
    Rraw = xa_cg_seq(Body, Intail, CtxRaw, Mraw),
    Ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rraw), xa_fnctx_xfcfix(Ctx)),
    M3 = xa_cg_cond_jmpdone(Intail, Ldone, al_cdr(Rraw)),
    M4 = xa_emit(M3, label(Lnxt)),
    CtxNx = xa_narrow_ctx_for_false(Tst, Ctx3, M4),
    xa_cg_cond_loop(Remcls, Ldone, Intail, CtxNx, M4).

%% Compile a `cond` clause with a body by fusing its test directly into `xa-cg-branch` and narrowing both true and false paths.
xa_cg_cond_fused(Tst, Body, Remcls, Lnxt, Ldone, Intail, Ctx, Mod) ->
    Vsplit = xa_cg_if_vecp_split_var(Tst, Body, Ctx, Mod),
    case (not (Vsplit =:= nil orelse Vsplit =:= [])) of
        true -> xa_cg_cond_vecp_split(Vsplit, Tst, Body, Remcls, Lnxt, Ldone, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rtst = xa_cg_branch(Tst, nil, Lnxt, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, Rtst),
            CtxThn = xa_narrow_ctx_for_test(Tst, Ctx1, al_cdr(Rtst)),
            Rb = xa_cg_seq(Body, Intail, CtxThn, al_cdr(Rtst)),
            Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rb), xa_fnctx_xfcfix(Ctx1)),
            Mod6 = xa_cg_cond_jmpdone(Intail, Ldone, al_cdr(Rb)),
            Mod7 = xa_emit(Mod6, label(Lnxt)),
            CtxNx = xa_narrow_ctx_for_false(Tst, Ctx2, Mod7),
            xa_cg_cond_loop(Remcls, Ldone, Intail, CtxNx, Mod7)
    end.

%% Compile a catch-all `cond` clause, returning `rt_val_t` when the clause has no body expressions.
xa_cg_cond_tclause(Body, Intail, Ctx, Mod) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_rrip(0, "rt_val_t")))];
        false -> xa_cg_seq(Body, Intail, Ctx, Mod)
    end.

%% Compile a `cond` clause body sequence, defaulting to `rt_val_t` when empty.
xa_cg_cond_body(Body, Intail, Ctx, Mod) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_rrip(0, "rt_val_t")))];
        false -> xa_cg_seq(Body, Intail, Ctx, Mod)
    end.

%% Emit a jump to the `cond` join label for non-tail clauses while omitting it in tail position.
xa_cg_cond_jmpdone(Intail, Ldone, Mod) ->
    case (Intail =:= true) of
        true -> Mod;
        false -> xa_emit(Mod, jmp(Ldone))
    end.

%% Compile internal `__xa_setq` mutation for unboxed local loop slots (user-level `setq` is rejected as impure).
xa_cg_setq(Args, Intail, Ctx, Mod) ->
    Vname = al_str(al_car(Args)),
    Rhs = al_nth(1, Args),
    Saved = xa_fnctx_xfcslot(Ctx),
    Rr = xa_cg_expr(Rhs, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, Rr),
    Mod1 = al_cdr(Rr),
    Loc = xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx1)),
    case ((Loc =:= nil orelse Loc =:= []) orelse (not (al_nth(2, Loc) =:= 0)) orelse (al_car(Loc) =:= 4)) of
        true -> error(("Pure error: __xa_setq requires unboxed local slot: " ++ Vname));
        false ->
            Mod2 = xa_emit_store_loc(Loc, 0, xa_clear_mv_if2(Intail, Mod1)),
            [Ctx1 | xa_finish_tail(Intail, Ctx1, Mod2)]
    end.

%% Emit per-iteration sandbox fuel decrement and stack-limit guard checks inside loops when compiling for sandbox execution.
xa_cg_emit_sandbox_fuel(Mod) ->
    case al_null(xa_cmod_sandbox_p(Mod)) of
        true -> Mod;
        false -> xa_emit(Mod, mov_rgs(0, 328), sub_ri(0, 1), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), mov_rgs(0, 504), cmp_rr(4, 0), jcc("be", "rt_sb_stack_err"))
    end.

%% Compile internal `__xa_while` loop with 16-byte loop-header alignment, sandbox fuel checks, and branch narrowing.
xa_cg_while(Args, Intail, Ctx, Mod) ->
    Cond = al_car(Args),
    Body = al_cdr(Args),
    Saved = xa_fnctx_xfcslot(Ctx),
    Savedfix = xa_fnctx_xfcfix(Ctx),
    Lp1 = xa_cmod_label(".Lwt", Mod),
    Ltop = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lwd", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    Mod0 = xa_emit(al_cdr(Lp2), align16()),
    Mod1 = xa_emit(Mod0, label(Ltop)),
    Mod1f = xa_cg_emit_sandbox_fuel(Mod1),
    Rc = xa_cg_branch(Cond, nil, Ldone, Ctx, Mod1f),
    Ctx1 = xa_ctx_restore_car(Saved, Rc),
    CtxB = xa_narrow_ctx_for_test(Cond, Ctx1, al_cdr(Rc)),
    Rb = xa_cg_seq(Body, nil, CtxB, al_cdr(Rc)),
    Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rb), Savedfix),
    [Ctx2 | xa_emit(xa_emit(al_cdr(Rb), jmp(Ltop)), label(Ldone), mov_ri(0, 7), xa_finish_tail(Intail, Ctx2))].

%% Compile `(catch-return ...)`, pushing a frame onto the thread-local unwind stack (`gs:[208]`) and saving callee-saved regs.
xa_cg_catch(Args, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Sp = xa_ctx_alloc_slots(3, Ctx),
    Sb = al_car(Sp),
    Ctx1 = al_cdr(Sp),
    Lp1 = xa_cmod_label(".Lct_h_", Mod),
    Lhnd = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lct_d_", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    Lp3 = xa_cmod_label(".Lct_z_", al_cdr(Lp2)),
    Lzer = al_car(Lp3),
    Lp4 = xa_cmod_label(".Lct_p_", al_cdr(Lp3)),
    Lpush = al_car(Lp4),
    M0 = al_cdr(Lp4),
    O0 = xa_slot_off(Sb),
    Sb1 = (Sb + 1),
    O1 = xa_slot_off(Sb1),
    Sb2 = (Sb + 2),
    O2 = xa_slot_off(Sb2),
    M1 = xa_emit(M0, mov_mr(5, O0, 3)),
    M2 = xa_emit(M1, mov_mr(5, O1, 14)),
    M3 = xa_emit(M2, mov_mr(5, O2, 15)),
    M4 = xa_emit(M3, mov_rgs(1, 208)),
    M5 = xa_emit(M4, cmp_ri(1, 0)),
    M6 = xa_emit(M5, jcc("e", Lzer)),
    M7 = xa_emit(M6, lea_rm(2, 1, 32)),
    M7a = xa_emit(M7, mov_rgs(0, 0)),
    M7b = xa_emit(M7a, add_ri(0, 63392)),
    M7c = xa_emit(M7b, cmp_rr(2, 0)),
    M7d = xa_emit(M7c, jcc("ae", "rt_err_catch_depth")),
    M8 = xa_emit(M7d, jmp(Lpush)),
    M9 = xa_emit(M8, label(Lzer)),
    M10 = xa_emit(M9, mov_rgs(2, 0)),
    M11 = xa_emit(M10, add_ri(2, 8704)),
    M12 = xa_emit(M11, label(Lpush)),
    M13 = xa_emit(M12, mov_mr(2, 0, 1)),
    M14 = xa_emit(M13, mov_mr(2, 8, 5)),
    M15 = xa_emit(M14, mov_mr(2, 16, 4)),
    M16 = xa_emit(M15, lea_rip(0, Lhnd)),
    M17 = xa_emit(M16, mov_mr(2, 24, 0)),
    M18 = xa_emit(M17, mov_gsr(208, 2)),
    Rb = xa_cg_seq(Args, xa_catch_sub_tail(Intail), Ctx1, M18),
    Ctx2 = xa_ctx_restore_car(Saved, Rb),
    xa_emit(xa_emit(al_cdr(Rb), mov_rgs(9, 208)), mov_rm(9, 9, 0), mov_gsr(208, 9), jmp(Ldone), label(Lhnd), mov_rm(3, 5, O0), mov_rm(14, 5, O1), mov_rm(15, 5, O2), label(Ldone), xa_cg_catch_finish(Intail, Ctx2)).

%% Map outer tail mode into mv-let preservation mode (`2`) inside `catch-return`/`with-arena` bodies so cleanup still runs.
xa_catch_sub_tail(Intail) ->
    case ((Intail =:= true) orelse (Intail =:= 2)) of
        true -> 2;
        false -> nil
    end.

%% Finalize a `catch-return` or `with-arena` block in tail position, relocating the thread-local MV marker (`gs:[224]`) before epilogue.
xa_cg_catch_finish(Intail, Ctx, Mod) ->
    case (not (Intail =:= true)) of
        true -> [Ctx | Mod];
        false -> case al_truthy(xa_cg_scalar_return_p(Ctx, Mod)) of
            true -> [Ctx | xa_finish_tail(true, Ctx, Mod)];
            false -> Rg = xa_cmod_retguard(Mod),
            Mg = case (Rg =:= nil orelse Rg =:= []) of
                true -> Mod;
                false -> xa_cg_emit_type_guard(Rg, 0, 11, 10, nil, Mod)
            end,
            Lp = xa_cmod_label(".Lcf", Mg),
            Lskip = al_car(Lp),
            M0 = xa_emit_prof_exit_in(Ctx, al_cdr(Lp)),
            M1 = xa_emit(M0, mov_rgs(9, 224)),
            M2 = xa_emit(M1, cmp_rr(9, 4)),
            M3 = xa_emit(M2, jcc("ne", Lskip)),
            M4 = xa_emit(M3, lea_rm(9, 5, 16)),
            M5 = xa_emit(M4, mov_gsr(224, 9)),
            M6 = xa_emit(M5, label(Lskip)),
            Nc = xa_rt_epi_onto(xa_cmod_xcmcode(M6)),
            [Ctx | xa_cmod_upd(M6, ':code', Nc)]
        end
    end.

%% Compile `(return-val [expr])`, forwarding multi-value state to the enclosing catch frame and jumping to `rt_unwind_return`.
xa_cg_returnval(Args, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_cg_returnval_nil_in(Ctx, Mod);
        false ->
            Rr = xa_cg_expr(al_car(Args), 2, Ctx, Mod),
            Lp = xa_cmod_label(".Lrv", al_cdr(Rr)),
            Lskip = al_car(Lp),
            _Th1 = Lp,
            _Th2 = al_cdr(_Th1),
            _Th3 = xa_cmod_emit([70, 9, 224], _Th2),
            _Th4 = xa_cmod_emit([22, 9, 4], _Th3),
            _Th5 = xa_cmod_emit([5, "ne", Lskip], _Th4),
            _Th6 = xa_cmod_emit([70, 9, 208], _Th5),
            _Th7 = xa_cmod_emit([10, 9, 0], _Th6),
            _Th8 = xa_cmod_emit([5, "e", Lskip], _Th7),
            _Th9 = xa_cmod_emit([2, 10, 9, 16], _Th8),
            _Th10 = xa_cmod_emit([71, 224, 10], _Th9),
            _Th11 = xa_cmod_emit([0, Lskip], _Th10),
            _Th12 = xa_cmod_emit([1, 7, 0], _Th11),
            _Th13 = xa_cmod_emit([7, "rt_unwind_return"], _Th12),
            [al_car(Rr) | _Th13]
    end.

%% Fast path for 0-argument `(return-val)` that unwinds directly with `nil` (7).
xa_cg_returnval_nil_in(Ctx, Mod) ->
    [Ctx | xa_emit(Mod, mov_ri(7, 7), jmp("rt_unwind_return"))].

%% Pair each lambda free-variable name with its boxed flag from the enclosing lexical environment.
xa_make_fvar_specs(Fvars, Lexenv, Acc) ->
    case (Fvars =:= nil orelse Fvars =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Fvars),
            Loc = xa_lex_lookup(Nm, Lexenv),
            Box = al_nth(2, Loc),
            Spec = [Nm | Box],
            xa_make_fvar_specs(al_cdr(Fvars), Lexenv, [Spec | Acc])
    end.

%% Compile `(lambda params body ...)` by registering its lifted body and emitting `rt_alloc_clo` plus environment capture stores.
xa_cg_lambda(Args, Intail, Ctx, Mod) ->
    Ps = al_car(Args),
    Body = al_cdr(Args),
    Fvars = xa_lambda_free_vars(Ps, Body, xa_fnctx_xfcenv(Ctx)),
    Fspecs = xa_make_fvar_specs(Fvars, xa_fnctx_xfcenv(Ctx), nil),
    Idp = xa_cmod_next_id(Mod),
    Lid = al_car(Idp),
    M1 = al_cdr(Idp),
    Lrec = [Lid, Ps, Body, Fspecs],
    M2 = xa_cmod_upd(M1, ':lams', [Lrec | xa_cmod_xcmlams(M1)]),
    Llbl = xa_obj_sym("xlam_", Lid, M2),
    Arity = xa_list_len(Ps),
    Nenv = xa_list_len(Fvars),
    [Ctx | xa_emit(M2, lea_rip(7, Llbl), mov_ri(6, Arity), mov_ri(2, Nenv), mov_ri(1, 7), call("rt_alloc_clo"), xa_cg_fill_cloenv(Fvars, 0, Ctx), xa_finish_tail(Intail, Ctx))].

%% Populate a freshly allocated closure's environment slots via write-barriered `rt_rem_slot` calls.
xa_cg_fill_cloenv(Fvars, Idx, Ctx, Mod) ->
    case (Fvars =:= nil orelse Fvars =:= []) of
        true -> Mod;
        false ->
            Nm = al_car(Fvars),
            Loc = xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx)),
            M1 = xa_emit_load_loc(Loc, 6, Mod),
            I8 = (Idx * 8),
            Off = (36 + I8),
            xa_emit(M1, push(0), push(0), lea_rm(7, 0, Off), call("rt_rem_slot"), pop(0), pop(0), xa_cg_fill_cloenv(al_cdr(Fvars), (Idx + 1), Ctx))
    end.

%% Compile `(vec ...)` inline for up to 12 elements or via the variadic `rt_b_vec` runtime helper for larger vectors.
xa_cg_vec(Args, Intail, Ctx, Mod) ->
    Argc = xa_list_len(Args),
    case (Argc =< 12) of
        true -> xa_cg_inline_vec(Args, Argc, Intail, Ctx, Mod);
        false -> xa_cg_variadic_builtin("rt_b_vec", Args, Intail, Ctx, Mod)
    end.

%% Dispatch a named call form to internal intrinsics, local closure calls, `__xa_b_` aliases, direct defuns, builtins, or indirect calls.
xa_cg_call(Hname, Args, Intail, Ctx, Mod) ->
    case (Hname =:= "__xa_par_vec") of
        true -> xa_cg_vec(Args, Intail, Ctx, Mod);
        false -> case (Hname =:= "__xa_par_ref") of
            true -> Prbi = [2, "rt_b_vec_ref", "rt_clo_vec_ref"],
            xa_cg_builtin(Hname, Prbi, Args, Intail, Ctx, xa_cg_arity_guard_bi(Hname, Prbi, Args, xa_cg_cap_guard(Hname, Ctx, Mod)));
            false -> case ((Hname =:= "__xa_par_run") orelse (Hname =:= "__xa_future")) of
                true -> Pbi = xa_builtin_info(Hname),
                xa_cg_builtin(Hname, Pbi, Args, Intail, Ctx, xa_cg_arity_guard_bi(Hname, Pbi, Args, xa_cg_cap_guard(Hname, Ctx, Mod)));
                false -> Lhit = xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx)),
                case al_null((Lhit =:= nil orelse Lhit =:= [])) of
                    true -> xa_cg_indirect_call(al_sym(Hname), Args, Intail, Ctx, Mod);
                    false -> case al_truthy(xa_bi_alias_p(Hname)) of
                        true -> xa_cg_bi_alias_call(xa_bi_name(Hname), Args, Intail, Ctx, Mod);
                        false -> case ((Hname =:= "xa-std-lparen") andalso (Args =:= nil orelse Args =:= [])) of
                            true -> xa_cg_charstr(33600, Intail, Ctx, Mod);
                            false -> case ((Hname =:= "xa-std-rparen") andalso (Args =:= nil orelse Args =:= [])) of
                                true -> xa_cg_charstr(33608, Intail, Ctx, Mod);
                                false -> case ((Hname =:= "__xa_str_range_to_sym") andalso (xa_list_len(Args) =:= 3)) of
                                    true -> xa_cg_fixed3("rt_str_range_to_sym", Args, Intail, Ctx, Mod);
                                    false -> case ((Hname =:= "__xa_str_range_to_str") andalso (xa_list_len(Args) =:= 3)) of
                                        true -> xa_cg_fixed3("rt_str_range_to_str", Args, Intail, Ctx, Mod);
                                        false -> case ((Hname =:= "__xa_slice_chk") andalso (xa_list_len(Args) =:= 3)) of
                                            true -> xa_cg_fixed3("rt_slice_chk", Args, Intail, Ctx, Mod);
                                            false -> case ((Hname =:= "__xa_map_get_str_range") andalso (xa_list_len(Args) =:= 4)) of
                                                true -> xa_cg_fixed4("rt_map_get_str_range", Args, Intail, Ctx, Mod);
                                                false -> case ((Hname =:= "__xa_str_range_eq") andalso (xa_list_len(Args) =:= 4)) of
                                                    true -> xa_cg_fixed4("rt_str_range_eq", Args, Intail, Ctx, Mod);
                                                    false -> Frec = xa_sb_get_val(Hname, xa_cmod_xcmfuns(Mod)),
                                                    case (not (Frec =:= nil orelse Frec =:= [])) of
                                                        true -> xa_cg_defun_call(Hname, Frec, Args, Intail, Ctx, xa_cg_arity_guard_fn(Hname, Frec, Args, Mod));
                                                        false ->
                                                            Binfo = xa_builtin_info(Hname),
                                                            case al_null((Binfo =:= nil orelse Binfo =:= [])) of
                                                                true -> xa_cg_builtin(Hname, Binfo, Args, Intail, Ctx, xa_cg_arity_guard_bi(Hname, Binfo, Args, xa_cg_cap_guard(Hname, Ctx, Mod)));
                                                                false -> xa_cg_indirect_call(al_sym(Hname), Args, Intail, Ctx, Mod)
                                                            end
                                                    end
                                                end
                                            end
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

%% Embedded-stdlib call sites that a user definition would otherwise hijack are spelled __xa_b_<builtin> (see
%% xa-prep-std-forms); they always resolve to the real builtin, never to a user function of the same name.
xa_cg_bi_alias_call(Bn, Args, Intail, Ctx, Mod) ->
    Binfo = xa_builtin_info(Bn),
    case (Binfo =:= nil orelse Binfo =:= []) of
        true -> xa_cg_indirect_call(al_sym(Bn), Args, Intail, Ctx, Mod);
        false -> xa_cg_builtin(Bn, Binfo, Args, Intail, Ctx, xa_cg_arity_guard_bi(Bn, Binfo, Args, xa_cg_cap_guard(Bn, Ctx, Mod)))
    end.

%% Load a pre-initialized singleton character string (`xa-std-lparen`/`xa-std-rparen`) from its fixed offset in `xa_bss_base`.
xa_cg_charstr(Bssoff, Intail, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, lea_rip(0, "xa_bss_base"), mov_rm(0, 0, Bssoff), xa_finish_tail(Intail, Ctx))].

%% Evaluate call arguments left-to-right and spill each result into consecutive stack frame slots.
xa_cg_eval_args_to_slots(Args, Curslot, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_cg_expr(al_car(Args), nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, Rr),
            M1 = xa_emit(al_cdr(Rr), mov_mr(5, xa_slot_off(Curslot), 0)),
            xa_cg_eval_args_to_slots(al_cdr(Args), (Curslot + 1), Ctx1, M1)
    end.

%% Evaluate indirect-call arguments left-to-right into descending stack slots matching `rt_call_clo`'s reverse-order argv layout.
xa_cg_eval_args_rev_slots(Args, Topslot, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_cg_expr(al_car(Args), nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, Rr),
            M1 = xa_emit(al_cdr(Rr), mov_mr(5, xa_slot_off(Topslot), 0)),
            xa_cg_eval_args_rev_slots(al_cdr(Args), (Topslot - 1), Ctx1, M1)
    end.

%% Map 0-based call argument index (0..5) to the System V x86-64 register id (`rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9`).
% -spec xa_arg_reg(integer()) -> integer().
xa_arg_reg(Idx) ->
    case (Idx =:= 0) of
        true -> 7;
        false -> case (Idx =:= 1) of
            true -> 6;
            false -> case (Idx =:= 2) of
                true -> 2;
                false -> case (Idx =:= 3) of
                    true -> 1;
                    false -> case (Idx =:= 4) of
                        true -> 8;
                        false -> 9
                    end
                end
            end
        end
    end.

%% Reload the first up to 6 spilled call arguments from stack slots into System V argument registers.
xa_cg_load_call_regs_from(Base, Argc, Idx, Mod) ->
    case ((Idx >= Argc) orelse (Idx >= 6)) of
        true -> Mod;
        false ->
            Sl = (Base + Idx),
            Reg = xa_arg_reg(Idx),
            M1 = xa_emit(Mod, mov_rm(Reg, 5, xa_slot_off(Sl))),
            xa_cg_load_call_regs_from(Base, Argc, (Idx + 1), M1)
    end.

%% Copy spilled call arguments beyond index 5 into the thread-local extra-argument buffer at `gs:[512+]`.
xa_cg_store_extra_args_from(Base, Argc, Idx, Mod) ->
    case (Idx >= Argc) of
        true -> Mod;
        false ->
            Sl = (Base + Idx),
            Xidx = (Idx - 6),
            X8 = (Xidx * 8),
            Xoff = (512 + X8),
            xa_emit(Mod, mov_rm(0, 5, xa_slot_off(Sl)), mov_mr(11, Xoff, 0), xa_cg_store_extra_args_from(Base, Argc, (Idx + 1)))
    end.

%% Stage arguments beyond 6 into the thread-local extra-arg area and record the extra-arg count in `gs:[200]` (max 1030 args).
xa_cg_setup_extra_args_from(Base, Argc, Mod) ->
    case (Argc =< 6) of
        true -> Mod;
        false ->
            Xcnt = (Argc - 6),
            case (Xcnt > 1024) of
                true -> error("Too many call arguments (max 1030)");
                false -> xa_emit(Mod, mov_rgs(11, 0), xa_cg_store_extra_args_from(Base, Argc, 6), mov_ri(0, Xcnt), mov_gsr(200, 0))
            end
    end.

%% Copy spilled self-TCO argument values from temporary stack slots directly into parameter registers or home slots.
xa_cg_self_move_direct(Locs, Base, Idx, Mod) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> Mod;
        false ->
            Loc = al_car(Locs),
            Sl = (Base + Idx),
            Off = xa_slot_off(Sl),
            Kind = al_car(Loc),
            Lidx = al_nth(1, Loc),
            case (Kind =:= 0) of
                true -> xa_cg_self_move_direct(al_cdr(Locs), Base, (Idx + 1), xa_emit(Mod, mov_rm(Lidx, 5, Off)));
                false -> xa_emit(Mod, mov_rm(0, 5, Off), mov_mr(5, xa_slot_off(Lidx), 0), xa_cg_self_move_direct(al_cdr(Locs), Base, (Idx + 1)))
            end
    end.

%% Detect self-tail-call arguments that pass an unshadowed immutable parameter back to itself unchanged so no move is needed.
xa_self_unchanged_p(Arg, Pname, Loc, Ctx) ->
    case al_null(is_atom(Arg)) of
        true -> nil;
        false -> case al_null((al_str(Arg) =:= Pname)) of
            true -> nil;
            false -> case al_null(al_null(xa_avl_get(Pname, xa_fnctx_xfcmut(Ctx)))) of
                true -> nil;
                false -> Curloc = xa_lex_lookup(Pname, xa_fnctx_xfcenv(Ctx)),
                case (Curloc =:= nil orelse Curloc =:= []) of
                    true -> nil;
                    false -> ((al_car(Curloc) =:= al_car(Loc)) andalso (al_nth(1, Curloc) =:= al_nth(1, Loc)) andalso (al_nth(2, Curloc) =:= al_nth(2, Loc)))
                end
            end
        end
    end.

%% Filter self-tail-call arguments down to `(arg pname loc)` triples whose parameter value actually changes on the recursive step.
xa_self_collect_changed(Args, Pnames, Parlocs, Ctx, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Arg = al_car(Args),
            Pname = al_car(Pnames),
            Loc = al_car(Parlocs),
            case al_truthy(xa_self_unchanged_p(Arg, Pname, Loc, Ctx)) of
                true -> xa_self_collect_changed(al_cdr(Args), al_cdr(Pnames), al_cdr(Parlocs), Ctx, Acc);
                false ->
                    Item = [Arg, Pname, Loc],
                    xa_self_collect_changed(al_cdr(Args), al_cdr(Pnames), al_cdr(Parlocs), Ctx, [Item | Acc])
            end
    end.

%% Emit a parameter store instruction into the module's cold code buffer (used by FBIP slow-path fallback).
xa_emit_store_loc_cold(Loc, Reg, Mod) ->
    Kind = al_car(Loc),
    Idx = al_nth(1, Loc),
    case (Kind =:= 0) of
        true -> xa_cmod_emit_cold([1, Idx, Reg], Mod);
        false -> case (Kind =:= 2) of
            true -> error("Compiler error: unboxed closure slot store");
            false -> xa_cmod_emit_cold([3, 5, xa_slot_off(Idx), Reg], Mod)
        end
    end.

%% Recognize an unshadowed `(cdr p)` expression targeting the same parameter `p` for FBIP cons-cell reuse.
xa_fbip_cdr_self_p(Expr, Pname, Ctx, Mod) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso (al_str(al_car(Expr)) =:= "cdr") andalso (xa_list_len(al_cdr(Expr)) =:= 1)) of
        true ->
            Sym = al_nth(1, Expr),
            case (is_atom(Sym) andalso (al_str(Sym) =:= Pname)) of
                true -> xa_unshadowed_builtin_p("cdr", Ctx, Mod);
                false -> nil
            end;
        false -> nil
    end.

%% Match `-O2` linear-parameter self-TCO updates of the form `(cons newcar (cdr p))` eligible for in-place cons-car overwrite.
xa_fbip_cons_cdr_match(Arg, Pname, Loc, Ctx, Mod) ->
    case (al_null(xa_cmod_o2_p(Mod)) orelse (not (xa_cg_arena_depth(Ctx) =:= 0))) of
        true -> nil;
        false -> case al_truthy(xa_fnctx_xfcleaf(Ctx)) of
            true -> nil;
            false -> case al_null(xa_o2_param_linear_p(xa_fnctx_xfcfn(Ctx), Pname, Mod)) of
                true -> nil;
                false -> case al_null(((is_list(Arg) andalso Arg =/= []) andalso is_atom(al_car(Arg)))) of
                    true -> nil;
                    false -> case al_null(((al_str(al_car(Arg)) =:= "cons") andalso (xa_list_len(al_cdr(Arg)) =:= 2))) of
                        true -> nil;
                        false -> case ((not al_null(xa_lex_lookup("cons", xa_fnctx_xfcenv(Ctx)))) orelse (not al_null(xa_lex_lookup("cdr", xa_fnctx_xfcenv(Ctx)))) orelse (not al_null(xa_lex_lookup(xa_fnctx_xfcfn(Ctx), xa_fnctx_xfcenv(Ctx))))) of
                            true -> nil;
                            false -> case al_null(xa_unshadowed_builtin_p("cons", Ctx, Mod)) of
                                true -> nil;
                                false -> case al_null(xa_fbip_cdr_self_p(al_nth(2, Arg), Pname, Ctx, Mod)) of
                                    true -> nil;
                                    false -> case al_null((xa_env_count_name(Pname, xa_fnctx_xfcenv(Ctx), 0) =:= 1)) of
                                        true -> nil;
                                        false -> case al_null(al_null(xa_avl_get(Pname, xa_fnctx_xfcmut(Ctx)))) of
                                            true -> nil;
                                            false -> Curloc = xa_lex_lookup(Pname, xa_fnctx_xfcenv(Ctx)),
                                            case (Curloc =:= nil orelse Curloc =:= []) of
                                                true -> nil;
                                                false -> ((al_car(Curloc) =:= al_car(Loc)) andalso (al_nth(1, Curloc) =:= al_nth(1, Loc)) andalso (al_nth(2, Curloc) =:= al_nth(2, Loc)))
                                            end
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

%% Emit in-place FBIP cons-car update on young pairs ([TLS[16], TLS[24]) above the arena mark) with a cold-path
%% write-barrier (`rt_rem_slot`) and `nil`-allocation fallback.
xa_cg_self_store_fbip(Newcar, Loc, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Rr = xa_cg_expr(Newcar, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, Rr),
    Lp1 = xa_cmod_label(".Lfbo", al_cdr(Rr)),
    Lold = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lfbn", al_cdr(Lp1)),
    Lnil = al_car(Lp2),
    Lp3 = xa_cmod_label(".Lfbd", al_cdr(Lp2)),
    Ldone = al_car(Lp3),
    [Ctx1 | xa_emit(al_cdr(Lp3), xa_emit_load_loc(Loc, 9), mov_rgs(10, 16), cmp_rr(9, 10), jcc("b", Lold), mov_rgs(10, 24), cmp_rr(9, 10), jcc("ae", Lold), mov_rgs(10, 65488), cmp_rr(9, 10), jcc("b", Lold), mov_mr(9, 7, 0), label(Ldone), xa_cmod_emit_cold([0, Lold]), xa_cmod_emit_cold([10, 9, 7]), xa_cmod_emit_cold([5, "e", Lnil]), xa_cmod_emit_cold([14, 7, 9, 7]), xa_cmod_emit_cold([1, 6, 0]), xa_cmod_emit_cold([9, "rt_rem_slot"]), xa_cmod_emit_cold([7, Ldone]), xa_cmod_emit_cold([0, Lnil]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([4, 6, 7]), xa_cmod_emit_cold([9, "rt_b_cons"]), xa_emit_store_loc_cold(Loc, 0), xa_cmod_emit_cold([7, Ldone]))].

%% Map a statically typed vector/struct parameter to its in-place FBIP vector-update runtime label for polymorphic `put`.
xa_o2_vlin_put_rtlbl(V, Ctx, Mod) ->
    Vt = xa_expr_type(V, Ctx, Mod),
    case (Vt =:= "i64-vec") of
        true -> "rt_fbip_i64_vec_set";
        false -> case (Vt =:= "f64-vec") of
            true -> "rt_fbip_f64_vec_set";
            false -> case (Vt =:= "f32-vec") of
                true -> "rt_fbip_f32_vec_set";
                false -> case (Vt =:= "i32-vec") of
                    true -> "rt_fbip_i32_vec_set";
                    false -> case (Vt =:= "u8-vec") of
                        true -> "rt_fbip_u8_vec_set";
                        false -> case ((Vt =:= "vec") orelse al_truthy(xa_boxed_vec_type_p(Vt, Mod))) of
                            true -> "rt_fbip_vec_set";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Match `-O2` linear vector parameter updates (`vec-set`, typed `*-vec-set`, `f64-vec-axpy`, `put`) in self-TCO position.
xa_o2_vlin_match(Arg, Pname, Loc, Ctx, Mod) ->
    case (al_null(xa_cmod_o2_p(Mod)) orelse (not (xa_cg_arena_depth(Ctx) =:= 0))) of
        true -> nil;
        false -> case al_truthy(xa_fnctx_xfcleaf(Ctx)) of
            true -> nil;
            false -> case al_null(xa_o2_param_vlin_p(xa_fnctx_xfcfn(Ctx), Pname, Mod)) of
                true -> nil;
                false -> case al_null(((is_list(Arg) andalso Arg =/= []) andalso is_atom(al_car(Arg)))) of
                    true -> nil;
                    false -> case al_null(al_null(xa_avl_get(Pname, xa_fnctx_xfcmut(Ctx)))) of
                        true -> nil;
                        false -> Curloc = xa_lex_lookup(Pname, xa_fnctx_xfcenv(Ctx)),
                        case ((Curloc =:= nil orelse Curloc =:= []) orelse (not al_truthy(xa_loc_eq_p(Curloc, Loc)))) of
                            true -> nil;
                            false ->
                                Op = al_str(al_car(Arg)),
                                Args = al_cdr(Arg),
                                case ((not (xa_list_len(Args) =:= 3)) orelse al_null(xa_unshadowed_builtin_p(Op, Ctx, Mod))) of
                                    true -> nil;
                                    false -> case (Op =:= "f64-vec-axpy") of
                                        true -> case al_truthy(xa_o2_is_var_p(al_nth(2, Args), Pname)) of
                                            true -> ["rt_fbip_f64_vec_axpy" | Args];
                                            false -> nil
                                        end;
                                        false -> case (not al_truthy(xa_o2_is_var_p(al_car(Args), Pname))) of
                                            true -> nil;
                                            false -> case (Op =:= "i64-vec-set") of
                                                true -> ["rt_fbip_i64_vec_set" | Args];
                                                false -> case (Op =:= "vec-set") of
                                                    true -> ["rt_fbip_vec_set" | Args];
                                                    false -> case (Op =:= "f64-vec-set") of
                                                        true -> ["rt_fbip_f64_vec_set" | Args];
                                                        false -> case (Op =:= "f32-vec-set") of
                                                            true -> ["rt_fbip_f32_vec_set" | Args];
                                                            false -> case (Op =:= "i32-vec-set") of
                                                                true -> ["rt_fbip_i32_vec_set" | Args];
                                                                false -> case (Op =:= "u8-vec-set") of
                                                                    true -> ["rt_fbip_u8_vec_set" | Args];
                                                                    false -> case (Op =:= "put") of
                                                                        true -> Rlbl = xa_o2_vlin_put_rtlbl(al_car(Args), Ctx, Mod),
                                                                        case (Rlbl =:= nil orelse Rlbl =:= []) of
                                                                            true -> nil;
                                                                            false -> [Rlbl | Args]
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
    end.

%% Match `-O2` linear map parameter updates (`map-put`, `put`) in self-TCO position for in-place `rt_fbip_map_put`.
xa_o2_mlin_match(Arg, Pname, Loc, Ctx, Mod) ->
    case (al_null(xa_cmod_o2_p(Mod)) orelse (not (xa_cg_arena_depth(Ctx) =:= 0))) of
        true -> nil;
        false -> case al_truthy(xa_fnctx_xfcleaf(Ctx)) of
            true -> nil;
            false -> case al_null(xa_o2_param_mlin_p(xa_fnctx_xfcfn(Ctx), Pname, Mod)) of
                true -> nil;
                false -> case al_null(((is_list(Arg) andalso Arg =/= []) andalso is_atom(al_car(Arg)))) of
                    true -> nil;
                    false -> case al_null(al_null(xa_avl_get(Pname, xa_fnctx_xfcmut(Ctx)))) of
                        true -> nil;
                        false -> Curloc = xa_lex_lookup(Pname, xa_fnctx_xfcenv(Ctx)),
                        case ((Curloc =:= nil orelse Curloc =:= []) orelse (not al_truthy(xa_loc_eq_p(Curloc, Loc)))) of
                            true -> nil;
                            false ->
                                Op = al_str(al_car(Arg)),
                                Args = al_cdr(Arg),
                                case ((not (xa_list_len(Args) =:= 3)) orelse al_null(xa_unshadowed_builtin_p(Op, Ctx, Mod))) of
                                    true -> nil;
                                    false -> case (((Op =:= "map-put") orelse (Op =:= "put")) andalso al_truthy(xa_o2_is_var_p(al_car(Args), Pname))) of
                                        true -> ["rt_fbip_map_put" | Args];
                                        false -> nil
                                    end
                                end
                        end
                    end
                end
            end
        end
    end.

%% Attempt either vector-linear or map-linear FBIP matching on a self-TCO argument update.
xa_o2_lin_match_any(Arg, Pname, Loc, Ctx, Mod) ->
    Vm = xa_o2_vlin_match(Arg, Pname, Loc, Ctx, Mod),
    case (Vm =:= nil orelse Vm =:= []) of
        true -> xa_o2_mlin_match(Arg, Pname, Loc, Ctx, Mod);
        false -> Vm
    end.

%% Emit an in-place FBIP 3-argument runtime call and store its returned container handle back into the parameter home.
xa_cg_self_store_vlin(Vmatch, Loc, Ctx, Mod) ->
    Rr = xa_cg_fixed3(al_car(Vmatch), al_cdr(Vmatch), nil, Ctx, Mod),
    [al_car(Rr) | xa_emit_store_loc(Loc, 0, al_cdr(Rr))].

%% Emit one self-TCO parameter update, selecting cons FBIP, vector/map linear FBIP, or general expression evaluation.
%% The written register leaves `:freeregs` (see `xa-self-claim-param-reg`) before any later update is generated.
xa_cg_self_store_param(Arg, Pname, Loc, Ctx, Mod) ->
    xa_self_claim_param_reg(Loc, case al_truthy(xa_fbip_cons_cdr_match(Arg, Pname, Loc, Ctx, Mod)) of
    true -> xa_cg_self_store_fbip(al_nth(1, Arg), Loc, Ctx, Mod);
    false ->
        Vm = xa_o2_lin_match_any(Arg, Pname, Loc, Ctx, Mod),
        case (Vm =:= nil orelse Vm =:= []) of
            true -> xa_cg_self_store_expr(Arg, Loc, Ctx, Mod);
            false -> xa_cg_self_store_vlin(Vm, Loc, Ctx, Mod)
        end
end).

%% A tail `let*` may hand a dead parameter's home register back to `:freeregs`; once a self-TCO update has written
%% the new value there, drop and reserve it so an inlined callee or scratch binding in a later update cannot clobber it.
xa_self_claim_param_reg(Loc, R) ->
    case (al_car(Loc) =:= 0) of
        true ->
            Reg = al_nth(1, Loc),
            C = al_car(R),
            case al_truthy(xa_int_in_list_p(Reg, xa_fnctx_xfcfreeregs(C))) of
                true -> [xa_ctx_reserve_reg(xa_ctx_with_freeregs(C, xa_o2_unroll_drop_reg(xa_fnctx_xfcfreeregs(C), Reg, nil)), Reg) | al_cdr(R)];
                false -> R
            end;
        false -> R
    end.

%% Evaluate a self-TCO argument and write it into the parameter's register or stack slot, using atomic direct load when possible.
xa_cg_self_store_expr(Arg, Loc, Ctx, Mod) ->
    Kind = al_car(Loc),
    Lidx = al_nth(1, Loc),
    case ((Kind =:= 0) andalso al_truthy(xa_atom_p(Arg))) of
        true -> [Ctx | xa_emit_atom_into(Arg, Lidx, Ctx, Mod)];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, Rr),
            M1 = xa_emit_store_loc(Loc, 0, al_cdr(Rr)),
            [Ctx1 | M1]
    end.

%% Check whether any parameter of the current function lives unboxed in an XMM register (location kind 3).
xa_parlocs_has_kind3_p(Parlocs) ->
    case (Parlocs =:= nil orelse Parlocs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Parlocs)) =:= 3) of
            true -> true;
            false -> xa_parlocs_has_kind3_p(al_cdr(Parlocs))
        end
    end.

%% Partition changed self-TCO parameter updates into unboxed XMM (`kind 3`) updates and GPR/slot updates.
xa_self_split_k3(Chg, K3acc, Gpracc) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> [lists:reverse(K3acc) | lists:reverse(Gpracc)];
        false ->
            It = al_car(Chg),
            case (al_car(al_nth(2, It)) =:= 3) of
                true -> xa_self_split_k3(al_cdr(Chg), [It | K3acc], Gpracc);
                false -> xa_self_split_k3(al_cdr(Chg), K3acc, [It | Gpracc])
            end
    end.

%% Verify all changed XMM f64 self-TCO arguments can be evaluated directly into scratch XMM registers without boxing.
xa_self_k3_all_unboxable_p(K3s, Idx, Ctx, Mod) ->
    case (K3s =:= nil orelse K3s =:= []) of
        true -> true;
        false -> case al_truthy(xa_f64_unboxable_p(al_car(al_car(K3s)), Ctx, Mod, Idx)) of
            true -> xa_self_k3_all_unboxable_p(al_cdr(K3s), (Idx + 1), Ctx, Mod);
            false -> nil
        end
    end.

%% Evaluate unboxed f64 self-TCO arguments sequentially into scratch registers `xmm0..xmmN`.
xa_cg_self_k3_eval_xmm(K3s, Idx, Ctx, Mod) ->
    case (K3s =:= nil orelse K3s =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64_unboxed(al_car(al_car(K3s)), Idx, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            xa_cg_self_k3_eval_xmm(al_cdr(K3s), (Idx + 1), Ctx1, al_cdr(R1))
    end.

%% Move evaluated scratch XMM values into their final unboxed parameter XMM home registers.
xa_cg_self_k3_copy_xmm(K3s, Idx, Mod) ->
    case (K3s =:= nil orelse K3s =:= []) of
        true -> Mod;
        false ->
            Txmm = al_nth(1, al_nth(2, al_car(K3s))),
            M1 = case (Txmm =:= Idx) of
                true -> Mod;
                false -> xa_emit(Mod, movsd_xx(Txmm, Idx))
            end,
            xa_cg_self_k3_copy_xmm(al_cdr(K3s), (Idx + 1), M1)
    end.

%% Identify typed parameters in a self-TCO step whose new argument is not statically proven to match the declared parameter type.
xa_self_collect_guards(Args, Pnames, Parlocs, Ptypes, Ctx, Mod, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Arg = al_car(Args),
            Pname = al_car(Pnames),
            Loc = al_car(Parlocs),
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
                true -> xa_self_collect_guards(al_cdr(Args), al_cdr(Pnames), al_cdr(Parlocs), Rpt, Ctx, Mod, Acc);
                false -> case (al_truthy(xa_self_unchanged_p(Arg, Pname, Loc, Ctx)) andalso al_null(xa_avl_get(Pname, xa_fnctx_xfcmut(Ctx)))) of
                    true -> xa_self_collect_guards(al_cdr(Args), al_cdr(Pnames), al_cdr(Parlocs), Rpt, Ctx, Mod, Acc);
                    false -> case (xa_expr_type(Arg, Ctx, Mod) =:= Pt) of
                        true -> xa_self_collect_guards(al_cdr(Args), al_cdr(Pnames), al_cdr(Parlocs), Rpt, Ctx, Mod, Acc);
                        false -> xa_self_collect_guards(al_cdr(Args), al_cdr(Pnames), al_cdr(Parlocs), Rpt, Ctx, Mod, [[Pt | Loc] | Acc])
                    end
                end
            end
    end.

%% Emit a runtime parameter type guard on a register or stack-slot parameter before jumping back to the self-TCO loop header.
xa_cg_emit_self_loc_guard(Pt, Loc, Mod) ->
    Kind = al_car(Loc),
    Lidx = al_nth(1, Loc),
    case (Kind =:= 0) of
        true -> xa_cg_emit_type_guard(Pt, Lidx, 0, 7, nil, Mod);
        false -> case (Kind =:= 1) of
            true -> M1 = xa_emit(Mod, mov_rm(0, 5, xa_slot_off(Lidx))),
            xa_cg_emit_type_guard(Pt, 0, 7, 6, nil, M1);
            false -> Mod
        end
    end.

%% Emit all required parameter type guards for changed self-TCO arguments.
xa_cg_emit_self_guards(Guards, Mod) ->
    case (Guards =:= nil orelse Guards =:= []) of
        true -> Mod;
        false ->
            G = al_car(Guards),
            xa_cg_emit_self_guards(al_cdr(Guards), xa_cg_emit_self_loc_guard(al_car(G), al_cdr(G), Mod))
    end.

%% Pop leaf-function self-TCO arguments off the stack, unboxing and type-checking kind-3 XMM f64 parameters.
xa_cg_self_pop_k3_or_gpr(Revlocs, Mod) ->
    case (Revlocs =:= nil orelse Revlocs =:= []) of
        true -> Mod;
        false ->
            Loc = al_car(Revlocs),
            Kind = al_car(Loc),
            Lidx = al_nth(1, Loc),
            case (Kind =:= 3) of
                true ->
                    M1 = xa_emit(Mod, pop(0)),
                    M1g = xa_cg_emit_type_guard("f64", 0, 7, 6, nil, M1),
                    xa_cg_self_pop_k3_or_gpr(al_cdr(Revlocs), xa_emit(M1g, movsd_xm(Lidx, 0, 3)));
                false -> xa_cg_self_pop_k3_or_gpr(al_cdr(Revlocs), xa_emit(Mod, pop(Lidx)))
            end
    end.

%% Reload spilled non-leaf self-TCO arguments into XMM (with f64 guard/unbox), GPR, or stack-slot parameter homes.
xa_cg_self_move_k3_or_gpr(Locs, Base, Idx, Mod) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> Mod;
        false ->
            Loc = al_car(Locs),
            Sl = (Base + Idx),
            Off = xa_slot_off(Sl),
            Kind = al_car(Loc),
            Lidx = al_nth(1, Loc),
            case (Kind =:= 3) of
                true -> xa_emit(Mod, mov_rm(0, 5, Off), xa_cg_emit_type_guard("f64", 0, 7, 6, nil), movsd_xm(Lidx, 0, 3), xa_cg_self_move_k3_or_gpr(al_cdr(Locs), Base, (Idx + 1)));
                false -> case (Kind =:= 0) of
                    true -> xa_cg_self_move_k3_or_gpr(al_cdr(Locs), Base, (Idx + 1), xa_emit(Mod, mov_rm(Lidx, 5, Off)));
                    false -> xa_emit(Mod, mov_rm(0, 5, Off), mov_mr(5, xa_slot_off(Lidx), 0), xa_cg_self_move_k3_or_gpr(al_cdr(Locs), Base, (Idx + 1)))
                end
            end
    end.

%% General spill-and-reload fallback for self-TCO functions that have unboxed XMM parameters when direct XMM evaluation cannot apply.
xa_cg_self_tco_k3_fallback(Chg, Guards, Ctx, Mod) ->
    Cargs = xa_self_extract_args(Chg, nil),
    Clocs = xa_self_extract_locs(Chg, nil),
    case al_truthy(xa_fnctx_xfcleaf(Ctx)) of
        true ->
            Ev = xa_cg_self_push_args(Cargs, Ctx, Mod),
            M1 = xa_cg_self_pop_k3_or_gpr(lists:reverse(Clocs), al_cdr(Ev)),
            M2 = xa_cg_emit_self_guards(Guards, M1),
            [al_car(Ev) | xa_emit(M2, jmp(xa_fnctx_xfcbodylbl(al_car(Ev))))];
        false ->
            Cnt = xa_list_len(Chg),
            Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(Cnt, Ctx),
            Base = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Ev_1 = case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(xa_self_has_vlin_or_mlin_p(Chg, Ctx1, Mod))) of
                true -> xa_cg_self_eval_chg_to_slots(Chg, Base, xa_fnctx_xfcslot(Ctx1), Ctx1, Mod);
                false -> xa_cg_eval_args_to_slots(Cargs, Base, Ctx1, Mod)
            end,
            Ctx2 = xa_ctx_restore_car(Saved, Ev_1),
            _Th1 = Ev_1,
            _Th2 = al_cdr(_Th1),
            _Th3 = xa_cg_self_move_k3_or_gpr(Clocs, Base, 0, _Th2),
            _Th4 = xa_cg_emit_self_guards(Guards, _Th3),
            _Th5 = xa_cmod_emit([7, xa_fnctx_xfcbodylbl(Ctx2)], _Th4),
            [Ctx2 | _Th5]
    end.

%% Compile self-TCO jumps for functions with unboxed XMM f64 parameters, avoiding heap boxing when GPR updates are call-free.
xa_cg_self_tco_k3(Chg, Guards, Ctx, Mod) ->
    Sp = xa_self_split_k3(Chg, nil, nil),
    K3s = al_car(Sp),
    Gprs = al_cdr(Sp),
    case (K3s =:= nil orelse K3s =:= []) of
        true -> R1 = xa_cg_self_tco_gpr_body(Gprs, Ctx, Mod),
        M1 = xa_cg_emit_self_guards(Guards, al_cdr(R1)),
        [al_car(R1) | xa_emit(M1, jmp(xa_fnctx_xfcbodylbl(al_car(R1))))];
        false -> case ((xa_list_len(K3s) =< 4) andalso al_truthy(xa_self_k3_all_unboxable_p(K3s, 0, Ctx, Mod)) andalso al_truthy(xa_o2_callfree_exprs_p(xa_self_extract_args(Gprs, nil), Ctx, Mod))) of
            true -> Ek = xa_cg_self_k3_eval_xmm(K3s, 0, Ctx, Mod),
            Rg = case (Gprs =:= nil orelse Gprs =:= []) of
                true -> Ek;
                false -> xa_cg_self_tco_gpr_body(Gprs, al_car(Ek), al_cdr(Ek))
            end,
            M1_1 = xa_cg_self_k3_copy_xmm(K3s, 0, al_cdr(Rg)),
            M2 = xa_cg_emit_self_guards(Guards, M1_1),
            [al_car(Rg) | xa_emit(M2, jmp(xa_fnctx_xfcbodylbl(al_car(Rg))))];
            false -> xa_cg_self_tco_k3_fallback(Chg, Guards, Ctx, Mod)
        end
    end.

%% Dispatch changed GPR/slot self-TCO parameter updates to the 1-arg, 2-arg conflict-aware, or multi-arg peeling emitters.
xa_cg_self_tco_gpr_body(Chg, Ctx, Mod) ->
    Nchg = xa_list_len(Chg),
    case (Nchg =:= 1) of
        true -> xa_cg_self_tco1_body(al_car(Chg), Ctx, Mod);
        false -> case (Nchg =:= 2) of
            true -> xa_cg_self_tco2_body(al_car(Chg), al_nth(1, Chg), Ctx, Mod);
            false -> xa_cg_self_tco_multi_body(Chg, Ctx, Mod)
        end
    end.

%% Compile a self-recursive tail call into an in-place parameter update and jump to the loop body label with required type guards.
xa_cg_self_tco_smart(Args, Ctx, Mod) ->
    Chg = xa_self_collect_changed(Args, xa_fnctx_xfcparams(Ctx), xa_fnctx_xfcparlocs(Ctx), Ctx, nil),
    case (Chg =:= nil orelse Chg =:= []) of
        true -> [Ctx | xa_emit(Mod, jmp(xa_fnctx_xfcbodylbl(Ctx)))];
        false ->
            Ptypes = xa_typ_fn_params(xa_fnctx_xfcfn(Ctx), Mod),
            Guards = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> xa_self_collect_guards(Args, xa_fnctx_xfcparams(Ctx), xa_fnctx_xfcparlocs(Ctx), Ptypes, Ctx, Mod, nil)
            end,
            case al_truthy(xa_parlocs_has_kind3_p(xa_fnctx_xfcparlocs(Ctx))) of
                true -> xa_cg_self_tco_k3(Chg, Guards, Ctx, Mod);
                false ->
                    R1 = xa_cg_self_tco_gpr_body(Chg, Ctx, Mod),
                    M1 = xa_cg_emit_self_guards(Guards, al_cdr(R1)),
                    [al_car(R1) | xa_emit(M1, jmp(xa_fnctx_xfcbodylbl(al_car(R1))))]
            end
    end.

%% Emit a single changed parameter update for self-TCO.
xa_cg_self_tco1_body(C1, Ctx, Mod) ->
    xa_cg_self_store_param(al_car(C1), al_nth(1, C1), al_nth(2, C1), Ctx, Mod).

%% Collect all currently visible lexical variable names aliased to a given register or stack slot location.
xa_env_vars_at_loc(Env, Kind, Lidx, Seen, Acc) ->
    case (Env =:= nil orelse Env =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Env),
            Vname = al_car(Ent),
            case (al_null(is_list(Vname)) orelse al_null(al_null(xa_avl_get(Vname, Seen)))) of
                true -> xa_env_vars_at_loc(al_cdr(Env), Kind, Lidx, Seen, Acc);
                false ->
                    Nseen = xa_avl_put(Vname, true, Seen),
                    Vloc = al_cdr(Ent),
                    case ((al_car(Vloc) =:= Kind) andalso (al_nth(1, Vloc) =:= Lidx)) of
                        true -> xa_env_vars_at_loc(al_cdr(Env), Kind, Lidx, Nseen, [Vname | Acc]);
                        false -> xa_env_vars_at_loc(al_cdr(Env), Kind, Lidx, Nseen, Acc)
                    end
            end
    end.

%% Check whether an expression references any variable name from a given list.
xa_expr_uses_any_var_p(Expr, Vnames) ->
    case (Vnames =:= nil orelse Vnames =:= []) of
        true -> nil;
        false -> case al_truthy(xa_expr_uses_var_p(Expr, al_car(Vnames))) of
            true -> true;
            false -> xa_expr_uses_any_var_p(Expr, al_cdr(Vnames))
        end
    end.

%% Determine whether evaluating an expression reads the parameter or any lexical alias sharing its target location.
xa_expr_conflicts_loc_p(Expr, Pname, Loc, Ctx) ->
    Aliases = xa_env_vars_at_loc(xa_fnctx_xfcenv(Ctx), al_car(Loc), al_nth(1, Loc), nil, nil),
    xa_expr_uses_any_var_p(Expr, [Pname | Aliases]).

%% Emit two changed self-TCO updates without spilling whenever one order avoids location clobbering (reordering pure expressions).
xa_cg_self_tco2_body(C1, C2, Ctx, Mod) ->
    A1 = al_car(C1),
    P1 = al_nth(1, C1),
    L1 = al_nth(2, C1),
    A2 = al_car(C2),
    P2 = al_nth(1, C2),
    L2 = al_nth(2, C2),
    case al_null(xa_expr_conflicts_loc_p(A2, P1, L1, Ctx)) of
        true -> xa_cg_self_tco2_seq_body(A1, P1, L1, A2, P2, L2, Ctx, Mod);
        false -> case (al_null(xa_expr_conflicts_loc_p(A1, P2, L2, Ctx)) andalso al_truthy(xa_pure_expr_p(A1, Ctx, Mod)) andalso al_truthy(xa_pure_expr_p(A2, Ctx, Mod))) of
            true -> xa_cg_self_tco2_seq_body(A2, P2, L2, A1, P1, L1, Ctx, Mod);
            false -> xa_cg_self_tco_spill_body([C1, C2], Ctx, Mod)
        end
    end.

%% Emit two non-conflicting self-TCO parameter updates directly in sequence.
xa_cg_self_tco2_seq_body(E1, P1, L1, E2, P2, L2, Ctx, Mod) ->
    R1 = xa_cg_self_store_param(E1, P1, L1, Ctx, Mod),
    xa_cg_self_store_param(E2, P2, L2, al_car(R1), al_cdr(R1)).

%% Project the argument expressions out of a list of changed self-TCO `(arg pname loc)` items.
xa_self_extract_args(Chg, Acc) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_self_extract_args(al_cdr(Chg), [al_car(al_car(Chg)) | Acc])
    end.

%% Project the destination locations out of a list of changed self-TCO `(arg pname loc)` items.
xa_self_extract_locs(Chg, Acc) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_self_extract_locs(al_cdr(Chg), [al_nth(2, al_car(Chg)) | Acc])
    end.

%% Check whether any remaining self-TCO update expression depends on a location about to be overwritten.
xa_self_items_conflict_loc_p(Items, Pname, Loc, Ctx) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false -> case al_truthy(xa_expr_conflicts_loc_p(al_car(al_car(Items)), Pname, Loc, Ctx)) of
            true -> true;
            false -> xa_self_items_conflict_loc_p(al_cdr(Items), Pname, Loc, Ctx)
        end
    end.

%% Pick a conflict-free self-TCO parameter update that can be written directly in place (only reordering pure expressions).
xa_self_pick_peel(Rem, Prev, Ctx, Mod) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> nil;
        false ->
            It = al_car(Rem),
            Tail = al_cdr(Rem),
            Arg = al_car(It),
            Pname = al_nth(1, It),
            Loc = al_nth(2, It),
            case (Prev =:= nil orelse Prev =:= []) of
                true -> case al_null(xa_self_items_conflict_loc_p(Tail, Pname, Loc, Ctx)) of
                    true -> [It | Tail];
                    false -> case al_truthy(xa_pure_expr_p(Arg, Ctx, Mod)) of
                        true -> xa_self_pick_peel(Tail, [It | Prev], Ctx, Mod);
                        false -> nil
                    end
                end;
                false -> case al_null(xa_pure_expr_p(Arg, Ctx, Mod)) of
                    true -> nil;
                    false -> case (al_null(xa_self_items_conflict_loc_p(Prev, Pname, Loc, Ctx)) andalso al_null(xa_self_items_conflict_loc_p(Tail, Pname, Loc, Ctx))) of
                        true -> [It | xa_rev_prepend(Prev, Tail)];
                        false -> xa_self_pick_peel(Tail, [It | Prev], Ctx, Mod)
                    end
                end
            end
    end.

%% Repeatedly peel conflict-free self-TCO updates in place and spill only the remaining cyclic/conflicting subset.
xa_cg_self_tco_multi_body(Chg, Ctx, Mod) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> [Ctx | Mod];
        false -> case al_null(al_cdr(Chg)) of
            true -> xa_cg_self_tco1_body(al_car(Chg), Ctx, Mod);
            false -> Pick = xa_self_pick_peel(Chg, nil, Ctx, Mod),
            case (Pick =:= nil orelse Pick =:= []) of
                true -> xa_cg_self_tco_spill_body(Chg, Ctx, Mod);
                false ->
                    It = al_car(Pick),
                    Nrem = al_cdr(Pick),
                    R1 = xa_cg_self_store_param(al_car(It), al_nth(1, It), al_nth(2, It), Ctx, Mod),
                    xa_cg_self_tco_multi_body(Nrem, al_car(R1), al_cdr(R1))
            end
        end
    end.

%% Evaluate leaf-function self-TCO arguments and push them onto the hardware stack to resolve cycles without frame slots.
xa_cg_self_push_args(Cargs, Ctx, Mod) ->
    case (Cargs =:= nil orelse Cargs =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_cg_expr(al_car(Cargs), nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, Rr),
            M1 = xa_emit(al_cdr(Rr), push(0)),
            xa_cg_self_push_args(al_cdr(Cargs), Ctx1, M1)
    end.

%% Pop pushed leaf-function self-TCO values in reverse order into their destination parameter registers.
xa_cg_self_pop_locs(Revlocs, Mod) ->
    case (Revlocs =:= nil orelse Revlocs =:= []) of
        true -> Mod;
        false ->
            Loc = al_car(Revlocs),
            Lidx = al_nth(1, Loc),
            xa_cg_self_pop_locs(al_cdr(Revlocs), xa_emit(Mod, pop(Lidx)))
    end.

%% Check whether every expression in a list has the exact static type `ty`.
xa_o2_all_type_p(Args, Ty, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case (xa_expr_type(al_car(Args), Ctx, Mod) =:= Ty) of
            true -> xa_o2_all_type_p(al_cdr(Args), Ty, Ctx, Mod);
            false -> nil
        end
    end.

%% Check whether a static type supports `len` without throwing a runtime type error.
xa_o2_len_safe_type_p(Ty, Mod) ->
    case al_null(is_list(Ty)) of
        true -> nil;
        false -> case ((Ty =:= "str") orelse (Ty =:= "vec") orelse (Ty =:= "map") orelse (Ty =:= "i64-vec") orelse (Ty =:= "f64-vec") orelse (Ty =:= "slice") orelse (Ty =:= "f32-vec") orelse (Ty =:= "i32-vec") orelse (Ty =:= "u8-vec")) of
            true -> true;
            false -> case xa_adt_type_p(Ty, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> is_number(xa_typ_struct_nf(Ty, Mod)) end
        end
    end.

%% Recognize fixnum arithmetic/bitwise/comparison builtins that cannot throw once operands are proven fixnums.
xa_o2_spill_fx_op_p(Hname, Argc) ->
    case ((Hname =:= "fx-") andalso ((Argc =:= 1) orelse (Argc =:= 2))) of
        true -> true;
        false -> case (not (Argc =:= 2)) of
            true -> nil;
            false -> ((Hname =:= "fx+") orelse (Hname =:= "fx*") orelse (Hname =:= "fxand") orelse (Hname =:= "fxor") orelse (Hname =:= "fxxor") orelse (Hname =:= "fxshl") orelse (Hname =:= "fxshr") orelse (Hname =:= "fx<") orelse (Hname =:= "fx>") orelse (Hname =:= "fx<=") orelse (Hname =:= "fx>=") orelse (Hname =:= "fx="))
        end
    end.

%% Recognize generic numeric builtins that are total/error-free once operands are proven fixnums or f64s.
xa_o2_spill_num_op_p(Hname, Argc) ->
    case ((Hname =:= "-") andalso ((Argc =:= 1) orelse (Argc =:= 2))) of
        true -> true;
        false -> case (not (Argc =:= 2)) of
            true -> nil;
            false -> ((Hname =:= "+") orelse (Hname =:= "*") orelse (Hname =:= "<") orelse (Hname =:= ">") orelse (Hname =:= "<=") orelse (Hname =:= ">=") orelse (Hname =:= "="))
        end
    end.

%% Recognize `f64` arithmetic and comparison builtins that are total once operands are proven `f64`.
xa_o2_spill_f64_op_p(Hname, Argc) ->
    case (not (Argc =:= 2)) of
        true -> nil;
        false -> ((Hname =:= "f64+") orelse (Hname =:= "f64-") orelse (Hname =:= "f64*") orelse (Hname =:= "f64<") orelse (Hname =:= "f64>") orelse (Hname =:= "f64<=") orelse (Hname =:= "f64>=") orelse (Hname =:= "f64="))
    end.

%% Recognize pure, total type-predicate and equality builtins safe to reorder across FBIP spills.
xa_o2_spill_pred_op_p(Hname, Argc) ->
    case ((Argc =:= 2) andalso ((Hname =:= "eq") orelse (Hname =:= "equal"))) of
        true -> true;
        false -> case (not (Argc =:= 1)) of
            true -> nil;
            false -> ((Hname =:= "not") orelse (Hname =:= "null") orelse (Hname =:= "pairp") orelse (Hname =:= "numberp") orelse (Hname =:= "stringp") orelse (Hname =:= "symbolp") orelse (Hname =:= "vecp") orelse (Hname =:= "mapp") orelse (Hname =:= "f64p") orelse (Hname =:= "i64-vecp") orelse (Hname =:= "f64-vecp") orelse (Hname =:= "f32-vecp") orelse (Hname =:= "i32-vecp") orelse (Hname =:= "u8-vecp") orelse (Hname =:= "functionp") orelse (Hname =:= "pidp") orelse (Hname =:= "slicep"))
        end
    end.

%% Verify a builtin call is pure and cannot raise a runtime error under the current inferred operand types.
xa_o2_spill_safe_op_p(Hname, Args, Argc, Ctx, Mod) ->
    case al_truthy(xa_o2_spill_pred_op_p(Hname, Argc)) of
        true -> true;
        false -> case al_truthy(xa_o2_spill_fx_op_p(Hname, Argc)) of
            true -> xa_o2_all_type_p(Args, 1, Ctx, Mod);
            false -> case al_truthy(xa_o2_spill_num_op_p(Hname, Argc)) of
                true -> case al_truthy(xa_o2_all_type_p(Args, 1, Ctx, Mod)) of
                    true -> true;
                    false -> case ((Argc =:= 2) andalso ((Hname =:= "+") orelse (Hname =:= "-") orelse (Hname =:= "*") orelse (Hname =:= "<") orelse (Hname =:= ">") orelse (Hname =:= "="))) of
                        true -> xa_o2_all_type_p(Args, "f64", Ctx, Mod);
                        false -> nil
                    end
                end;
                false -> case al_truthy(xa_o2_spill_f64_op_p(Hname, Argc)) of
                    true -> xa_o2_all_type_p(Args, "f64", Ctx, Mod);
                    false -> case ((Argc =:= 1) andalso (Hname =:= "len")) of
                        true -> xa_o2_len_safe_type_p(xa_expr_type(al_car(Args), Ctx, Mod), Mod);
                        false -> case ((Argc =:= 1) andalso (Hname =:= "string-length")) of
                            true -> (xa_expr_type(al_car(Args), Ctx, Mod) =:= "str");
                            false -> case ((Argc =:= 1) andalso (Hname =:= "vec-len")) of
                                true -> Ty = xa_expr_type(al_car(Args), Ctx, Mod),
                                case (Ty =:= "vec") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xa_adt_type_p(Ty, Mod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (is_list(Ty) andalso is_number(xa_typ_struct_nf(Ty, Mod))) end end;
                                false -> case ((Argc =:= 1) andalso (Hname =:= "i64-vec-len")) of
                                    true -> (xa_expr_type(al_car(Args), Ctx, Mod) =:= "i64-vec");
                                    false -> case ((Argc =:= 1) andalso (Hname =:= "f64-vec-len")) of
                                        true -> (xa_expr_type(al_car(Args), Ctx, Mod) =:= "f64-vec");
                                        false -> case ((Argc =:= 1) andalso (Hname =:= "f32-vec-len")) of
                                            true -> (xa_expr_type(al_car(Args), Ctx, Mod) =:= "f32-vec");
                                            false -> case ((Argc =:= 1) andalso (Hname =:= "i32-vec-len")) of
                                                true -> (xa_expr_type(al_car(Args), Ctx, Mod) =:= "i32-vec");
                                                false -> case ((Argc =:= 1) andalso (Hname =:= "u8-vec-len")) of
                                                    true -> (xa_expr_type(al_car(Args), Ctx, Mod) =:= "u8-vec");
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

%% Worklist verifier proving expressions are side-effect-free and error-free so reordering around linear FBIP updates is sound.
xa_o2_spill_safe_loop(Stk, Mod) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Item = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Item),
            Ctx = al_cdr(Item),
            case ((Expr =:= nil orelse Expr =:= []) orelse is_number(Expr) orelse is_list(Expr)) of
                true -> xa_o2_spill_safe_loop(Rem, Mod);
                false -> case is_atom(Expr) of
                    true -> Sn = al_str(Expr),
                    case ((Sn =:= "t") orelse al_null(al_null(xa_lex_lookup(Sn, xa_fnctx_xfcenv(Ctx))))) of
                        true -> xa_o2_spill_safe_loop(Rem, Mod);
                        false -> nil
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> nil;
                        false -> Hd = al_car(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> nil;
                            false ->
                                Hname = al_str(Hd),
                                Args = al_cdr(Expr),
                                case ((Hname =:= "quote") orelse (Hname =:= "__xa_vec_lit")) of
                                    true -> xa_o2_spill_safe_loop(Rem, Mod);
                                    false -> case (Hname =:= "__xa_uniq") of
                                        true -> xa_o2_spill_safe_loop(case al_pairp(al_cdr(Args)) of
    true -> [[al_nth(1, Args) | Ctx] | Rem];
    false -> Rem
end, Mod);
                                        false -> case ((Hname =:= "and") orelse (Hname =:= "or") orelse (Hname =:= "progn")) of
                                            true -> xa_o2_spill_safe_loop(xa_o2_cf_push_list(Args, Ctx, Rem), Mod);
                                            false -> case (Hname =:= "if") of
                                                true -> Argc = xa_list_len(Args),
                                                case ((Argc < 2) orelse (Argc > 3)) of
                                                    true -> nil;
                                                    false ->
                                                        CtxThn = xa_narrow_ctx_for_test(al_car(Args), Ctx, Mod),
                                                        Wl1 = [[al_car(Args) | Ctx] | [[al_nth(1, Args) | CtxThn] | Rem]],
                                                        Wl2 = case (Argc =:= 3) of
                                                            true -> [[al_nth(2, Args) | Ctx] | Wl1];
                                                            false -> Wl1
                                                        end,
                                                        xa_o2_spill_safe_loop(Wl2, Mod)
                                                end;
                                                false -> case (Hname =:= "let") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                        true -> nil;
                                                        false ->
                                                            Pr = xa_o2_cf_push_bnds(al_car(Args), Ctx, Rem),
                                                            case (Pr =:= nil orelse Pr =:= []) of
                                                                true -> nil;
                                                                false ->
                                                                    Ctx2 = xa_expr_type_bind_let(al_car(Args), Ctx, xa_fnctx_xfcenv(Ctx), xa_fnctx_xfcfix(Ctx), Mod),
                                                                    xa_o2_spill_safe_loop(xa_o2_cf_push_list(al_cdr(Args), Ctx2, al_cdr(Pr)), Mod)
                                                            end
                                                    end;
                                                    false -> case (Hname =:= "let*") of
                                                        true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                            true -> nil;
                                                            false ->
                                                                Pr_1 = xa_o2_cf_letstar_step(al_car(Args), Ctx, Mod, Rem),
                                                                case (Pr_1 =:= nil orelse Pr_1 =:= []) of
                                                                    true -> nil;
                                                                    false -> xa_o2_spill_safe_loop(xa_o2_cf_push_list(al_cdr(Args), al_car(Pr_1), al_cdr(Pr_1)), Mod)
                                                                end
                                                        end;
                                                        false -> case (al_truthy(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) andalso al_truthy(xa_o2_spill_safe_op_p(Hname, Args, xa_list_len(Args), Ctx, Mod))) of
                                                            true -> xa_o2_spill_safe_loop(xa_o2_cf_push_list(Args, Ctx, Rem), Mod);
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

%% Check that every expression in a list is pure and error-free for safe self-TCO spill reordering.
xa_o2_spill_safe_exprs_p(Exprs, Ctx, Mod) ->
    xa_o2_spill_safe_loop(xa_o2_cf_push_list(Exprs, Ctx, nil), Mod).

%% Check that a single expression is pure and error-free for safe reordering.
xa_o2_spill_safe_expr_p(Expr, Ctx, Mod) ->
    xa_o2_spill_safe_loop([[Expr | Ctx]], Mod).

%% Alias for `xa-o2-spill-safe-exprs-p` proving total purity across a list of expressions.
xa_o2_truly_pure_exprs_p(Exprs, Ctx, Mod) ->
    xa_o2_spill_safe_exprs_p(Exprs, Ctx, Mod).

%% Alias for `xa-o2-spill-safe-expr-p` proving total purity for a single expression.
xa_o2_truly_pure_expr_p(Expr, Ctx, Mod) ->
    xa_o2_spill_safe_expr_p(Expr, Ctx, Mod).

%% Check whether a linear-update target location is the final item in the changed self-TCO list.
xa_vlin_is_last_chg_p(Chg, Vloc) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Chg)) of
            true -> xa_loc_eq_p(al_nth(2, al_car(Chg)), Vloc);
            false -> xa_vlin_is_last_chg_p(al_cdr(Chg), Vloc)
        end
    end.

%% Verify both the linear-update operands and sibling self-TCO arguments are pure/error-free before reordering.
xa_vlin_args_pure_p(Vp, Nvs, Ctx, Mod) ->
    xa_o2_spill_safe_exprs_p(xa_append_fast(al_cdr(al_car(Vp)), xa_self_extract_args(Nvs, nil)), Ctx, Mod).

%% Gate deciding whether a linear vector/map FBIP update can be deferred after evaluating sibling self-TCO arguments.
xa_vlin_spill_reorder_ok_p(Vp, Nvs, Ctx, Mod) ->
    xa_vlin_args_pure_p(Vp, Nvs, Ctx, Mod).

%% Partition changed self-TCO updates into ordinary updates and linear vector/map FBIP updates.
xa_self_split_vlin(Chg, Ctx, Mod, Nvacc, Vacc) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> [lists:reverse(Nvacc) | lists:reverse(Vacc)];
        false ->
            It = al_car(Chg),
            Vm = xa_o2_lin_match_any(al_car(It), al_nth(1, It), al_nth(2, It), Ctx, Mod),
            case (Vm =:= nil orelse Vm =:= []) of
                true -> xa_self_split_vlin(al_cdr(Chg), Ctx, Mod, [It | Nvacc], Vacc);
                false -> xa_self_split_vlin(al_cdr(Chg), Ctx, Mod, Nvacc, [[Vm | al_nth(2, It)] | Vacc])
            end
    end.

%% Check whether a self-TCO update list contains any vector-linear or map-linear FBIP candidate.
xa_self_has_vlin_or_mlin_p(Chg, Ctx, Mod) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> nil;
        false ->
            It = al_car(Chg),
            case al_null(al_null(xa_o2_lin_match_any(al_car(It), al_nth(1, It), al_nth(2, It), Ctx, Mod))) of
                true -> true;
                false -> xa_self_has_vlin_or_mlin_p(al_cdr(Chg), Ctx, Mod)
            end
    end.

%% Check whether any self-TCO argument appearing after a linear FBIP update reads the linear parameter's location.
xa_self_vp_conflicts_after_p(Vloc, Chg, Ctx) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> nil;
        false ->
            It = al_car(Chg),
            case al_truthy(xa_loc_eq_p(al_nth(2, It), Vloc)) of
                true -> xa_self_items_conflict_loc_p(al_cdr(Chg), al_nth(1, It), Vloc, Ctx);
                false -> xa_self_vp_conflicts_after_p(Vloc, al_cdr(Chg), Ctx)
            end
    end.

%% Evaluate spilled self-TCO updates into temp slots, firing linear FBIP in place once no later argument reads that location.
xa_cg_self_eval_chg_to_slots(Chg, Curslot, GuardSlot, Ctx, Mod) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> [Ctx | Mod];
        false ->
            It = al_car(Chg),
            Rest = al_cdr(Chg),
            Arg = al_nth(0, It),
            Pname = al_nth(1, It),
            Loc = al_nth(2, It),
            Lm = case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx))) of
                true -> xa_o2_lin_match_any(Arg, Pname, Loc, Ctx, Mod);
                false -> nil
            end,
            Rr = case (al_null((Lm =:= nil orelse Lm =:= [])) andalso al_null(xa_self_items_conflict_loc_p(Rest, Pname, Loc, Ctx))) of
                true -> xa_cg_fixed3(al_car(Lm), al_cdr(Lm), nil, Ctx, Mod);
                false -> xa_cg_expr(Arg, nil, Ctx, Mod)
            end,
            Ctx1 = xa_ctx_restore_car(GuardSlot, Rr),
            M1 = xa_emit(al_cdr(Rr), mov_mr(5, xa_slot_off(Curslot), 0)),
            xa_cg_self_eval_chg_to_slots(Rest, (Curslot + 1), GuardSlot, Ctx1, M1)
    end.

%% Standard non-leaf self-TCO spill path: evaluate changed arguments to temp slots, then copy into parameter homes.
xa_cg_self_tco_spill_std(Cargs, Clocs, Chg, Ctx, Mod) ->
    Cnt = xa_list_len(Chg),
    Saved = xa_fnctx_xfcslot(Ctx),
    Sp = xa_ctx_alloc_slots(Cnt, Ctx),
    Base = al_car(Sp),
    Ctx1 = al_cdr(Sp),
    Ev = case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(xa_self_has_vlin_or_mlin_p(Chg, Ctx1, Mod))) of
        true -> xa_cg_self_eval_chg_to_slots(Chg, Base, xa_fnctx_xfcslot(Ctx1), Ctx1, Mod);
        false -> xa_cg_eval_args_to_slots(Cargs, Base, Ctx1, Mod)
    end,
    Ctx2 = xa_ctx_restore_car(Saved, Ev),
    M1 = xa_cg_self_move_direct(Clocs, Base, 0, al_cdr(Ev)),
    [Ctx2 | M1].

%% Handle cyclic or conflicting self-TCO updates via leaf push/pop, reordered linear-FBIP spill, or standard temp-slot spill.
xa_cg_self_tco_spill_body(Chg, Ctx, Mod) ->
    Cargs = xa_self_extract_args(Chg, nil),
    Clocs = xa_self_extract_locs(Chg, nil),
    case al_truthy(xa_fnctx_xfcleaf(Ctx)) of
        true ->
            Ev = xa_cg_self_push_args(Cargs, Ctx, Mod),
            M1 = xa_cg_self_pop_locs(lists:reverse(Clocs), al_cdr(Ev)),
            [al_car(Ev) | M1];
        false ->
            Spv = case al_truthy(xa_cmod_o2_p(Mod)) of
                true -> xa_self_split_vlin(Chg, Ctx, Mod, nil, nil);
                false -> nil
            end,
            case (al_null((Spv =:= nil orelse Spv =:= [])) andalso al_pairp(al_cdr(Spv)) andalso al_null(al_cdr(al_cdr(Spv)))) of
                true ->
                    Nvs = al_car(Spv),
                    Vp = al_car(al_cdr(Spv)),
                    case (Nvs =:= nil orelse Nvs =:= []) of
                        true -> xa_cg_self_store_vlin(al_car(Vp), al_cdr(Vp), Ctx, Mod);
                        false -> case (al_truthy(xa_self_vp_conflicts_after_p(al_cdr(Vp), Chg, Ctx)) andalso al_truthy(xa_vlin_spill_reorder_ok_p(Vp, Nvs, Ctx, Mod))) of
                            true -> Cnt = xa_list_len(Nvs),
                            Saved = xa_fnctx_xfcslot(Ctx),
                            Sp = xa_ctx_alloc_slots(Cnt, Ctx),
                            Base = al_car(Sp),
                            Ctx1 = al_cdr(Sp),
                            Ev_1 = xa_cg_eval_args_to_slots(xa_self_extract_args(Nvs, nil), Base, Ctx1, Mod),
                            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), Ev_1),
                            Vr = xa_cg_self_store_vlin(al_car(Vp), al_cdr(Vp), Ctx2, al_cdr(Ev_1)),
                            Ctx3 = xa_ctx_restore_car(Saved, Vr),
                            M1_1 = xa_cg_self_move_direct(xa_self_extract_locs(Nvs, nil), Base, 0, al_cdr(Vr)),
                            [Ctx3 | M1_1];
                            false -> xa_cg_self_tco_spill_std(Cargs, Clocs, Chg, Ctx, Mod)
                        end
                    end;
                false -> xa_cg_self_tco_spill_std(Cargs, Clocs, Chg, Ctx, Mod)
            end
    end.

%% Tear down the callee-saved frame and jump through `rt_tail_guard` with target label `flbl` and guard code `tg`.
xa_emit_tail_guard_jmp_to(Flbl, Tg, Mod) ->
    xa_emit(Mod, mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), lea_rip(11, Flbl), mov_ri(0, Tg), jmp("rt_tail_guard")).

%% Emit the final call or tail-call jump (restoring callee-saved frame) to a direct user function label.
xa_cg_defun_finish(Flbl, Intail, Ctx, Mod) ->
    case ((Intail =:= 'tail-jmp') orelse ((Intail =:= true) andalso al_null(xa_cmod_retguard(Mod)))) of
        true -> [Ctx | xa_emit_tail_jmp_to(Flbl, xa_emit_prof_exit_in(Ctx, Mod))];
        false -> case ((Intail =:= true) orelse (Intail =:= 'scalar-tail')) of
            true -> Tg = xa_cg_tail_guard_code(xa_cmod_retguard(Mod), xa_cg_scalar_return_p(Ctx, Mod)),
            case (is_number(Tg) andalso al_null(xa_fnctx_xfcleaf(Ctx))) of
                true -> [Ctx | xa_emit_tail_guard_jmp_to(Flbl, Tg, xa_emit_prof_exit_in(Ctx, Mod))];
                false -> [Ctx | xa_finish_tail(true, Ctx, xa_emit(Mod, call(Flbl)))]
            end;
            false -> M0 = xa_clear_mv_if2(Intail, Mod),
            [Ctx | xa_emit(M0, call(Flbl))]
        end
    end.

%% Fast-path direct 1-argument user function call loading the argument into rdi (7) without spill slots.
xa_cg_defun_call1(Flbl, Arg0, Intail, Ctx, Mod) ->
    case al_truthy(xa_atom_p(Arg0)) of
        true -> xa_cg_defun_finish(Flbl, Intail, Ctx, xa_emit_atom_into(Arg0, 7, Ctx, Mod));
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg0, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
            xa_cg_defun_finish(Flbl, Intail, Ctx1, M1)
    end.

%% Check whether an atomic expression is a local variable living in a specific GPR `reg`.
xa_cg_atom_reads_reg_p(Expr, Reg, Ctx) ->
    case al_null(is_atom(Expr)) of
        true -> nil;
        false ->
            Loc = xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)),
            ((not (Loc =:= nil orelse Loc =:= [])) andalso (al_car(Loc) =:= 0) andalso (al_nth(1, Loc) =:= Reg))
    end.

%% Check whether an atomic expression is pure, immutable, and survives arbitrary subexpression evaluation without clobber.
xa_cg_atom_call_safe_p(Expr, Ctx) ->
    case (al_truthy(xa_atom_in_p(Expr, Ctx)) andalso al_truthy(xa_cg_atom_pure_p(Expr, Ctx))) of
        true ->
            case is_atom(Expr) of
                true ->
                    Loc = xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)),
                    case ((not (Loc =:= nil orelse Loc =:= [])) andalso (al_car(Loc) =:= 0)) of
                        true -> xa_cg_callee_saved_p(al_nth(1, Loc));
                        false -> true
                    end;
                false -> true
            end;
        false -> nil
    end.

%% Scan call arguments returning `nil` if all are atomic, the sole non-atomic index `0..argc-1`, or `-1` if 2+ are non-atomic.
xa_cg_find_nonatom_idx(Args, Idx, Nonidx, Ctx) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Nonidx;
        false -> case al_truthy(xa_atom_in_p(al_car(Args), Ctx)) of
            true -> xa_cg_find_nonatom_idx(al_cdr(Args), (Idx + 1), Nonidx, Ctx);
            false -> case (Nonidx =:= nil orelse Nonidx =:= []) of
                true -> xa_cg_find_nonatom_idx(al_cdr(Args), (Idx + 1), Idx, Ctx);
                false -> -1
            end
        end
    end.

%% Verify that every leading argument before index `k` is pure and call-safe so evaluating argument `k` first preserves semantics.
xa_cg_leading_call_safe_p(Args, Idx, K, Ctx) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Idx >= K)) of
        true -> true;
        false -> case al_null(xa_cg_atom_call_safe_p(al_car(Args), Ctx)) of
            true -> nil;
            false -> xa_cg_leading_call_safe_p(al_cdr(Args), (Idx + 1), K, Ctx)
        end
    end.

%% Load all atomic arguments (skipping index `skipidx` if non-nil) directly into System V argument registers `0..argc-1`.
xa_cg_load_fast_atoms(Args, Idx, Skipidx, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Mod;
        false -> case ((not (Skipidx =:= nil orelse Skipidx =:= [])) andalso (Idx =:= Skipidx)) of
            true -> xa_cg_load_fast_atoms(al_cdr(Args), (Idx + 1), Skipidx, Ctx, Mod);
            false -> xa_cg_load_fast_atoms(al_cdr(Args), (Idx + 1), Skipidx, Ctx, xa_emit_atom_into(al_car(Args), xa_arg_reg(Idx), Ctx, Mod))
        end
    end.

%% Zero-spill direct call fast path for `2..6` arguments when at most one argument (at index `0..3`) is non-atomic.
xa_cg_defun_call_fast(Flbl, Args, Nonidx, Intail, Ctx, Mod) ->
    case (Nonidx =:= nil orelse Nonidx =:= []) of
        true -> xa_cg_defun_finish(Flbl, Intail, Ctx, xa_cg_load_fast_atoms(Args, 0, nil, Ctx, Mod));
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rk = xa_cg_expr(al_nth(Nonidx, Args), nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, Rk),
            _Th1 = xa_emit(al_cdr(Rk), mov_rr(xa_arg_reg(Nonidx), 0)),
            _Th2 = xa_cg_load_fast_atoms(Args, 0, Nonidx, Ctx1, _Th1),
            xa_cg_defun_finish(Flbl, Intail, Ctx1, _Th2)
    end.

%% Evaluate arguments for an inlined callee, aliasing immutable local symbols directly and binding expressions to regs/slots.
xa_cg_inline_eval_args(Params, Args, Outerctx, Curctx, Ienv, Mod) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Ienv, Curctx, Mod];
        false ->
            Pname = al_str(al_car(Params)),
            Arg = al_car(Args),
            case is_atom(Arg) of
                true -> xa_cg_inline_arg_sym(Pname, Arg, al_cdr(Params), al_cdr(Args), Outerctx, Curctx, Ienv, Mod);
                false -> xa_cg_inline_arg_expr(Pname, Arg, al_cdr(Params), al_cdr(Args), Outerctx, Curctx, Ienv, Mod)
            end
    end.

%% Zero-copy fast path aliasing an inlined parameter directly to an unboxed immutable caller variable's location.
xa_cg_inline_arg_sym(Pname, Arg, Remp, Rema, Outerctx, Curctx, Ienv, Mod) ->
    Aname = al_str(Arg),
    Aloc = xa_lex_lookup(Aname, xa_fnctx_xfcenv(Outerctx)),
    Isbox = al_null(al_null(xa_avl_get(Aname, xa_fnctx_xfcboxed(Outerctx)))),
    Ismut = al_null(al_null(xa_avl_get(Aname, xa_fnctx_xfcmut(Outerctx)))),
    case (al_null((Aloc =:= nil orelse Aloc =:= [])) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= [])) of
        true -> xa_cg_inline_eval_args(Remp, Rema, Outerctx, Curctx, [[Pname | Aloc] | Ienv], Mod);
        false -> xa_cg_inline_arg_expr(Pname, Arg, Remp, Rema, Outerctx, Curctx, Ienv, Mod)
    end.

%% Evaluate a non-aliased argument of an inlined callee into a free callee-saved register or a stack slot.
xa_cg_inline_arg_expr(Pname, Arg, Remp, Rema, Outerctx, Curctx, Ienv, Mod) ->
    Fregs = xa_fnctx_xfcfreeregs(Curctx),
    case al_null((Fregs =:= nil orelse Fregs =:= [])) of
        true -> xa_cg_inline_arg_reg(Pname, Arg, al_car(Fregs), al_cdr(Fregs), Remp, Rema, Outerctx, Curctx, Ienv, Mod);
        false ->
            Sp = xa_ctx_alloc_slot(Curctx),
            Sl = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Evctx = xa_fnctx_upd(Outerctx, ':slot', xa_fnctx_xfcslot(Ctx1), ':maxslot', xa_fnctx_xfcmaxslot(Ctx1), ':freeregs', xa_fnctx_xfcfreeregs(Ctx1)),
            Rr = xa_cg_expr(Arg, nil, Evctx, Mod),
            Ctx2 = xa_fnctx_upd(Ctx1, ':maxslot', xa_fnctx_xfcmaxslot(al_car(Rr))),
            Mod2 = xa_emit(al_cdr(Rr), mov_mr(5, xa_slot_off(Sl), 0)),
            Nenv = [[Pname | [1, Sl, 0]] | Ienv],
            xa_cg_inline_eval_args(Remp, Rema, Outerctx, Ctx2, Nenv, Mod2)
    end.

%% Evaluate an inlined argument expression into a free callee-saved register and reserve it against subsequent arguments.
xa_cg_inline_arg_reg(Pname, Arg, Reg, Remregs, Remp, Rema, Outerctx, Curctx, Ienv, Mod) ->
    Evctx = xa_fnctx_upd(Outerctx, ':slot', xa_fnctx_xfcslot(Curctx), ':maxslot', xa_fnctx_xfcmaxslot(Curctx), ':freeregs', xa_fnctx_xfcfreeregs(Curctx)),
    case al_truthy(xa_atom_p(Arg)) of
        true -> xa_cg_inline_arg_reg_atom(Pname, Arg, Reg, Remregs, Remp, Rema, Outerctx, Curctx, Evctx, Ienv, Mod);
        false ->
            Rr = xa_cg_expr(Arg, nil, Evctx, Mod),
            Ctx2 = xa_fnctx_upd(Curctx, ':maxslot', xa_fnctx_xfcmaxslot(al_car(Rr)), ':freeregs', Remregs),
            Outerctx2 = xa_ctx_reserve_reg(Outerctx, Reg),
            Mod2 = xa_emit(al_cdr(Rr), mov_rr(Reg, 0)),
            Nenv = [[Pname | [0, Reg, 0]] | Ienv],
            xa_cg_inline_eval_args(Remp, Rema, Outerctx2, Ctx2, Nenv, Mod2)
    end.

%% Atomic fast path loading an inlined argument directly into a free callee-saved register.
xa_cg_inline_arg_reg_atom(Pname, Arg, Reg, Remregs, Remp, Rema, Outerctx, Curctx, Evctx, Ienv, Mod) ->
    Mod2 = xa_emit_atom_into(Arg, Reg, Evctx, Mod),
    Ctx2 = xa_fnctx_upd(Curctx, ':freeregs', Remregs),
    Outerctx2 = xa_ctx_reserve_reg(Outerctx, Reg),
    Nenv = [[Pname | [0, Reg, 0]] | Ienv],
    xa_cg_inline_eval_args(Remp, Rema, Outerctx2, Ctx2, Nenv, Mod2).

%% Seed the inlined callee's static type and FBIP unique-ownership table from the caller's argument expressions.
xa_inline_fix_env(Params, Args, Pu, Ctx, Mod, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Pname = al_str(al_car(Params)),
            Arg = al_car(Args),
            Flg = xa_fix_flag(nil, nil, Arg, Ctx, Mod),
            Pt = case (Pu =:= nil orelse Pu =:= []) of
                true -> nil;
                false -> al_car(Pu)
            end,
            Rpu = case (Pu =:= nil orelse Pu =:= []) of
                true -> nil;
                false -> al_cdr(Pu)
            end,
            Acc1 = [[Pname | Flg] | Acc],
            Acc2 = case ((not (Pt =:= nil orelse Pt =:= [])) andalso (not al_null(xa_cg_unique_expr_base(Arg, Ctx, Mod)))) of
                true -> [[("__u:" ++ Pname) | [Pt | xa_cg_arena_depth(Ctx)]] | Acc1];
                false -> Acc1
            end,
            xa_inline_fix_env(al_cdr(Params), al_cdr(Args), Rpu, Ctx, Mod, Acc2)
    end.

%% Inline a small user function directly at an expression call site in a fresh child `xa-fnctx`.
xa_cg_inline_call_expr(Hname, Irec, Args, Intail, Ctx, Mod) ->
    Params = al_nth(1, Irec),
    Bexpr = al_nth(2, Irec),
    Ispeel = case (al_pairp(al_cdr(al_cdr(al_cdr(Irec)))) andalso al_truthy(al_nth(3, Irec))) of
        true -> true;
        false -> nil
    end,
    Ad = xa_cg_arena_depth(Ctx),
    Uhit = xa_uq_utbl_get(Hname, xa_cmod_utbl(Mod)),
    Pu = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
        true -> nil;
        false -> al_car(al_cdr(Uhit))
    end,
    Initfix = case (Ad =:= 0) of
        true -> nil;
        false -> [["__xa_arena_depth" | Ad]]
    end,
    Ifix = xa_inline_fix_env(Params, Args, Pu, Ctx, Mod, Initfix),
    Ev = xa_cg_inline_eval_args(Params, Args, Ctx, Ctx, nil, Mod),
    Ienv = al_car(Ev),
    Ctx1 = al_nth(1, Ev),
    Mod1 = al_nth(2, Ev),
    Ndepth = case al_truthy(Ispeel) of
        true -> 4;
        false -> (xa_fnctx_xfcinlinedepth(Ctx) + 1)
    end,
    Ictx = make_xa_fnctx("", "", Ienv, nil, xa_fnctx_xfcslot(Ctx1), xa_fnctx_xfcmaxslot(Ctx1), nil, nil, nil, nil, nil, xa_fnctx_xfcfreeregs(Ctx1), Ndepth, Ifix),
    Rb = xa_cg_expr(Bexpr, Intail, Ictx, Mod1),
    Ctxf = xa_fnctx_upd(Ctx, ':maxslot', xa_fnctx_xfcmaxslot(al_car(Rb))),
    [Ctxf | al_cdr(Rb)].

%% Inline a small user predicate directly into branch-context (`xa-cg-branch`) to eliminate intermediate boolean materialization.
xa_cg_inline_call_branch(Hname, Irec, Args, Wanttrue, Lbl, Ctx, Mod) ->
    Params = al_nth(1, Irec),
    Bexpr = al_nth(2, Irec),
    Ispeel = case (al_pairp(al_cdr(al_cdr(al_cdr(Irec)))) andalso al_truthy(al_nth(3, Irec))) of
        true -> true;
        false -> nil
    end,
    Ad = xa_cg_arena_depth(Ctx),
    Uhit = xa_uq_utbl_get(Hname, xa_cmod_utbl(Mod)),
    Pu = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
        true -> nil;
        false -> al_car(al_cdr(Uhit))
    end,
    Initfix = case (Ad =:= 0) of
        true -> nil;
        false -> [["__xa_arena_depth" | Ad]]
    end,
    Ifix = xa_inline_fix_env(Params, Args, Pu, Ctx, Mod, Initfix),
    Ev = xa_cg_inline_eval_args(Params, Args, Ctx, Ctx, nil, Mod),
    Ienv = al_car(Ev),
    Ctx1 = al_nth(1, Ev),
    Mod1 = al_nth(2, Ev),
    Ndepth = case al_truthy(Ispeel) of
        true -> 4;
        false -> (xa_fnctx_xfcinlinedepth(Ctx) + 1)
    end,
    Ictx = make_xa_fnctx("", "", Ienv, nil, xa_fnctx_xfcslot(Ctx1), xa_fnctx_xfcmaxslot(Ctx1), nil, nil, nil, nil, nil, xa_fnctx_xfcfreeregs(Ctx1), Ndepth, Ifix),
    Rb = xa_cg_branch(Bexpr, Wanttrue, Lbl, Ictx, Mod1),
    Ctxf = xa_fnctx_upd(Ctx, ':maxslot', xa_fnctx_xfcmaxslot(al_car(Rb))),
    [Ctxf | al_cdr(Rb)].

%% Compile a direct user function call, enforcing arity and choosing between inlining and direct/tail invocation.
xa_cg_defun_call(Hname, Frec, Args, Intail, Ctx, Mod) ->
    Fid = al_car(Frec),
    Expected = al_nth(1, Frec),
    Argc = xa_list_len(Args),
    case (not (Argc =:= Expected)) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, call("rt_err_arity")))];
        false ->
            Flbl = xa_fn_lbl_of(Fid, Hname, Mod),
            Maxd = case al_truthy(xa_cmod_o2_p(Mod)) of
                true -> 4;
                false -> 2
            end,
            Caninl = (al_null(xa_cmod_xcmprof(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx)) andalso (not (xa_cg_call_tail_mode(Hname, Intail, Ctx, Mod) =:= 'scalar-tail')) andalso (((not (Intail =:= true)) andalso (not (Intail =:= 2))) orelse (not (xa_cmod_declared_retcnt(Hname, Mod) =:= 1))) andalso (xa_fnctx_xfcinlinedepth(Ctx) < Maxd) andalso (not (Hname =:= xa_fnctx_xfcfn(Ctx)))),
            case al_truthy(Caninl) of
                true -> xa_cg_defun_try_inline(Hname, Flbl, Argc, Args, Intail, Ctx, Mod);
                false -> xa_cg_defun_call_direct(Hname, Flbl, Argc, Args, Intail, Ctx, Mod)
            end
    end.

%% Check whether a function's parameter-type list contains any non-trivial runtime type guard.
xa_ptypes_has_guard_p(Ptypes) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> nil;
        false ->
            Pt = al_car(Ptypes),
            case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
                true -> xa_ptypes_has_guard_p(al_cdr(Ptypes));
                false -> true
            end
    end.

%% Check whether `--trace` instrumentation is currently active in the compilation module.
xa_trace_active_p(Mod) ->
    Tfn = xa_cmod_trace_fn(Mod),
    case (Tfn =:= nil orelse Tfn =:= []) of
        true -> nil;
        false -> (al_len(Tfn) > 0)
    end.

%% Recognize literal `nil` or `'nil` (when `nil` is not lexically shadowed) for `list` parameter-type satisfaction.
xa_nil_lit_p(Arg, Ctx) ->
    case (Arg =:= nil orelse Arg =:= []) of
        true -> true;
        false -> case (is_atom(Arg) andalso (al_str(Arg) =:= "nil")) of
            true -> al_null(xa_lex_lookup("nil", xa_fnctx_xfcenv(Ctx)));
            false -> ((is_list(Arg) andalso Arg =/= []) andalso is_atom(al_car(Arg)) andalso (al_str(al_car(Arg)) =:= "quote") andalso al_pairp(al_cdr(Arg)) andalso al_null(al_cdr(al_cdr(Arg))) andalso al_null(al_nth(1, Arg)))
        end
    end.

%% Check whether a call argument's static type satisfies a callee parameter's declared type without a runtime guard.
xa_arg_typed_match_p(Pt, Arg, Allowbig, Ctx, Mod) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> true;
        false -> case (Pt =:= 1) of
            true -> case al_truthy(Allowbig) of
                true -> (xa_expr_type(Arg, Ctx, Mod) =:= 1);
                false -> xa_expr_fixnum_p(Arg, Ctx, Mod)
            end;
            false -> At = xa_expr_type(Arg, Ctx, Mod),
            case (Pt =:= "vec") of
                true -> case (At =:= "vec") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xa_boxed_vec_type_p(At, Mod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xa_raw_struct_p(At, Mod) end end;
                false -> case (Pt =:= "list") of
                    true -> case (At =:= "list") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case (At =:= "pair") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xa_nil_lit_p(Arg, Ctx) end end;
                    false -> (At =:= Pt)
                end
            end
        end
    end.

%% Verify every argument in a call statically satisfies the callee's declared parameter types.
xa_args_unchecked_ok_p(Ptypes, Args, Allowbig, Ctx, Mod) ->
    case ((Ptypes =:= nil orelse Ptypes =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> true;
        false -> case al_truthy(xa_arg_typed_match_p(al_car(Ptypes), al_car(Args), Allowbig, Ctx, Mod)) of
            true -> xa_args_unchecked_ok_p(al_cdr(Ptypes), al_cdr(Args), Allowbig, Ctx, Mod);
            false -> nil
        end
    end.

%% Verify arguments statically satisfy declared parameter types so an inlined callee can omit entry type guards.
xa_inline_args_typed_ok_p(Ptypes, Args, Ctx, Mod) ->
    xa_args_unchecked_ok_p(Ptypes, Args, nil, Ctx, Mod).

%% Select the unchecked `$u` entry point of a typed callee at `-O2` when all arguments statically satisfy its parameter guards.
xa_call_u_lbl(Hname, Flbl, Argc, Args, Ctx, Mod) ->
    case (al_truthy(xa_cmod_o2_p(Mod)) andalso (Argc =< 6) andalso al_null(xa_cmod_xcmprof(Mod)) andalso al_null(xa_cmod_sandbox_p(Mod)) andalso al_null(xa_trace_active_p(Mod))) of
        true ->
            Frec = xa_sb_get_val(Hname, xa_cmod_xcmfuns(Mod)),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> Flbl;
                false -> case al_null(al_nth(3, Frec)) of
                    true -> Flbl;
                    false -> Ptypes = xa_typ_fn_params(Hname, Mod),
                    case al_null(xa_ptypes_has_guard_p(Ptypes)) of
                        true -> Flbl;
                        false ->
                            Allowbig = xa_body_is_raw_i64_ctor_p(Hname, al_nth(3, Frec), Mod),
                            case al_truthy(xa_args_unchecked_ok_p(Ptypes, Args, Allowbig, Ctx, Mod)) of
                                true -> (Flbl ++ "$u");
                                false -> Flbl
                            end
                    end
                end
            end;
        false -> Flbl
    end.

%% Inline a direct call if the callee is in the inline table and passes argument-type and return-guard checks; else call directly.
xa_cg_defun_try_inline(Hname, Flbl, Argc, Args, Intail, Ctx, Mod) ->
    Ihit = xa_sb_get(Hname, xa_cmod_xcminline(Mod)),
    case (al_null((Ihit =:= nil orelse Ihit =:= [])) andalso (al_car(al_cdr(Ihit)) =:= Argc) andalso al_truthy(xa_inline_args_typed_ok_p(xa_typ_fn_params(Hname, Mod), Args, Ctx, Mod)) andalso al_null(xa_fn_needs_ret_guard_p(Hname, Mod))) of
        true -> xa_cg_inline_call_expr(Hname, al_cdr(Ihit), Args, Intail, Ctx, Mod);
        false -> xa_cg_defun_call_direct(Hname, Flbl, Argc, Args, Intail, Ctx, Mod)
    end.

%% Count how many parameters of a typed function pass in GPRs versus unboxed XMM registers under the `$f64` ABI.
xa_f64abi_count_parts(Ptypes, Ng, Nf) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> [Ng | Nf];
        false -> case (al_car(Ptypes) =:= "f64") of
            true -> xa_f64abi_count_parts(al_cdr(Ptypes), Ng, (Nf + 1));
            false -> xa_f64abi_count_parts(al_cdr(Ptypes), (Ng + 1), Nf)
        end
    end.

%% Check whether every call argument is unboxable (`f64`) or type-matched (GPR) for calling a `$f64` unboxed-ABI entry.
xa_f64abi_call_args_unbox_ok_p(Ptypes, Args, Ctx, Mod, Depth) ->
    case ((Ptypes =:= nil orelse Ptypes =:= []) orelse (Args =:= nil orelse Args =:= [])) of
        true -> ((Ptypes =:= nil orelse Ptypes =:= []) andalso (Args =:= nil orelse Args =:= []));
        false ->
            Pt = al_car(Ptypes),
            Arg = al_car(Args),
            Ok = case (Pt =:= "f64") of
                true -> case case (Depth =< 7) of true -> xa_f64_unboxable_p(Arg, Ctx, Mod, Depth); false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (xa_expr_type(Arg, Ctx, Mod) =:= "f64") end;
                false -> xa_arg_typed_match_p(Pt, Arg, nil, Ctx, Mod)
            end,
            case al_truthy(Ok) of
                true -> xa_f64abi_call_args_unbox_ok_p(al_cdr(Ptypes), al_cdr(Args), Ctx, Mod, Depth);
                false -> nil
            end
    end.

%% Spill live caller XMM scratch registers `xmm0..cnt-1` onto the stack before evaluating a nested `$f64` ABI call.
xa_cg_save_xmms_loop(Idx, Cnt, Mod) ->
    case (Idx >= Cnt) of
        true -> Mod;
        false -> xa_cg_save_xmms_loop((Idx + 1), Cnt, xa_emit(Mod, movsd_mx(4, (Idx * 8), Idx)))
    end.

%% Restore previously saved caller XMM scratch registers `xmm0..cnt-1` after a nested `$f64` ABI call.
xa_cg_rest_xmms_loop(Idx, Cnt, Mod) ->
    case (Idx >= Cnt) of
        true -> Mod;
        false -> xa_cg_rest_xmms_loop((Idx + 1), Cnt, xa_emit(Mod, movsd_xm(Idx, 4, (Idx * 8))))
    end.

%% Load staged unboxed `f64` call arguments from stack slots into `xmm0..nf64-1` right before calling `$f64`.
xa_cg_load_f64_rsp_loop(Base, Idx, Cnt, Mod) ->
    case (Idx >= Cnt) of
        true -> Mod;
        false -> xa_cg_load_f64_rsp_loop(Base, (Idx + 1), Cnt, xa_emit(Mod, movsd_xm(Idx, 4, ((Base + Idx) * 8))))
    end.

%% Load staged GPR call arguments from frame slots into System V argument registers before calling `$f64`.
xa_cg_load_gpr_rbp_loop(Base, Idx, Cnt, Mod) ->
    case (Idx >= Cnt) of
        true -> Mod;
        false -> xa_cg_load_gpr_rbp_loop(Base, (Idx + 1), Cnt, xa_emit(Mod, mov_rm(xa_arg_reg(Idx), 5, xa_slot_off((Base + Idx)))))
    end.

%% Evaluate mixed GPR and unboxed `f64` arguments left-to-right into their respective staging slots for a `$f64` ABI call.
xa_cg_f64abi_eval_call_args(Ptypes, Args, Savecnt, Fi, Gprbase, Gi, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Pt = al_car(Ptypes),
            Arg = al_car(Args),
            Saved = xa_fnctx_xfcslot(Ctx),
            case (Pt =:= "f64") of
                true ->
                    Rr = case al_truthy(xa_f64_unboxable_p(Arg, Ctx, Mod, 0)) of
                        true -> xa_cg_f64_unboxed(Arg, 0, Ctx, Mod);
                        false ->
                            Er = xa_cg_expr(Arg, nil, Ctx, Mod),
                            [al_car(Er) | xa_emit(al_cdr(Er), movsd_xm(0, 0, 3))]
                    end,
                    Ctx1 = xa_ctx_restore_car(Saved, Rr),
                    M1 = xa_emit(al_cdr(Rr), movsd_mx(4, ((Savecnt + Fi) * 8), 0)),
                    xa_cg_f64abi_eval_call_args(al_cdr(Ptypes), al_cdr(Args), Savecnt, (Fi + 1), Gprbase, Gi, Ctx1, M1);
                false ->
                    Rr_1 = xa_cg_expr(Arg, nil, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved, Rr_1),
                    M1_1 = xa_emit(al_cdr(Rr_1), mov_mr(5, xa_slot_off((Gprbase + Gi)), 0)),
                    xa_cg_f64abi_eval_call_args(al_cdr(Ptypes), al_cdr(Args), Savecnt, Fi, Gprbase, (Gi + 1), Ctx1_1, M1_1)
            end
    end.

%% Emit a full `$f64` unboxed-ABI call sequence, preserving caller XMMs, staging args, calling `flbl$f64`, and optionally boxing `xmm0`.
xa_cg_f64abi_call_emit(Flbl, Ptypes, Args, Savecnt, Dstxmm, Intail, Isboxed, Ctx, Mod) ->
    Cts = xa_f64abi_count_parts(Ptypes, 0, 0),
    Ngpr = al_car(Cts),
    Nf64 = al_cdr(Cts),
    Totstack = (Savecnt + Nf64),
    Evstack = case (al_mod(Totstack, 2) =:= 0) of
        true -> Totstack;
        false -> (Totstack + 1)
    end,
    Stackbytes = (Evstack * 8),
    Saved = xa_fnctx_xfcslot(Ctx),
    Sp = case (Ngpr > 0) of
        true -> xa_ctx_alloc_slots(Ngpr, Ctx);
        false -> [Saved | Ctx]
    end,
    Gprbase = al_car(Sp),
    Ctx1 = al_cdr(Sp),
    M0 = case (Stackbytes > 0) of
        true -> xa_emit(Mod, sub_ri(4, Stackbytes));
        false -> Mod
    end,
    M1 = xa_cg_save_xmms_loop(0, Savecnt, M0),
    Ev = xa_cg_f64abi_eval_call_args(Ptypes, Args, Savecnt, 0, Gprbase, 0, Ctx1, M1),
    Ctx2 = xa_ctx_restore_car(Saved, Ev),
    M2 = xa_cg_load_f64_rsp_loop(Savecnt, 0, Nf64, al_cdr(Ev)),
    M3 = case ((Savecnt =:= 0) andalso (Stackbytes > 0)) of
        true -> xa_emit(M2, add_ri(4, Stackbytes));
        false -> M2
    end,
    M4 = xa_cg_load_gpr_rbp_loop(Gprbase, 0, Ngpr, M3),
    M5 = case al_truthy(Isboxed) of
        true -> xa_clear_mv_if2(Intail, M4);
        false -> M4
    end,
    M6 = xa_emit(M5, call((Flbl ++ "$f64"))),
    case al_truthy(Isboxed) of
        true ->
            M7 = xa_cg_f64_box_xmm0(M6),
            [Ctx2 | xa_finish_tail(Intail, Ctx2, M7)];
        false ->
            M7_1 = case (Dstxmm > 0) of
                true -> xa_emit(M6, movsd_xx(Dstxmm, 0));
                false -> M6
            end,
            M8 = xa_cg_rest_xmms_loop(0, Savecnt, M7_1),
            M9 = case ((Savecnt > 0) andalso (Stackbytes > 0)) of
                true -> xa_emit(M8, add_ri(4, Stackbytes));
                false -> M8
            end,
            [Ctx2 | M9]
    end.

%% Compile a direct non-inlined user call via self-TCO, `$f64` unboxed ABI, `$u` unchecked entry, fast 1-6 arg paths, or general spill.
xa_cg_defun_call_direct(Hname, Flbl, Argc, Args, Intail, Ctx, Mod) ->
    case (Argc =:= 0) of
        true -> xa_cg_defun_call0(Hname, Flbl, Intail, Ctx, Mod);
        false ->
            Isself = ((Intail =:= true) andalso (Hname =:= xa_fnctx_xfcfn(Ctx)) andalso (al_len(xa_fnctx_xfcbodylbl(Ctx)) > 0)),
            case al_truthy(Isself) of
                true -> xa_cg_self_tco_smart(Args, Ctx, Mod);
                false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx)) andalso al_null(xa_cmod_xcmprof(Mod)) andalso al_null(xa_cmod_sandbox_p(Mod)) andalso al_null(xa_trace_active_p(Mod)) andalso al_truthy(xa_o2_fn_f64abi_p(Hname, Mod)) andalso al_truthy(xa_f64abi_call_args_unbox_ok_p(xa_typ_fn_params(Hname, Mod), Args, Ctx, Mod, 0))) of
                    true -> xa_cg_f64abi_call_emit(Flbl, xa_typ_fn_params(Hname, Mod), Args, 0, 0, Intail, true, Ctx, Mod);
                    false -> Tflbl = xa_call_u_lbl(Hname, Flbl, Argc, Args, Ctx, Mod),
                    TailMode = xa_cg_call_tail_mode(Hname, Intail, Ctx, Mod),
                    case (Argc =:= 1) of
                        true -> xa_cg_defun_call1(Tflbl, al_car(Args), TailMode, Ctx, Mod);
                        false -> case (Argc =< 6) of
                            true -> Nonidx = xa_cg_find_nonatom_idx(Args, 0, nil, Ctx),
                            case ((not (Nonidx =:= -1)) andalso ((Argc < 6) orelse al_null(xa_cg_atom_reads_reg_p(al_nth(5, Args), 8, Ctx))) andalso ((Nonidx =:= nil orelse Nonidx =:= []) orelse (Nonidx =:= 0) orelse ((Nonidx =< 3) andalso al_truthy(xa_cg_leading_call_safe_p(Args, 0, Nonidx, Ctx))))) of
                                true -> xa_cg_defun_call_fast(Tflbl, Args, Nonidx, TailMode, Ctx, Mod);
                                false ->
                                    Saved = xa_fnctx_xfcslot(Ctx),
                                    Sp = xa_ctx_alloc_slots(Argc, Ctx),
                                    Base = al_car(Sp),
                                    Ctx1 = al_cdr(Sp),
                                    Ev = xa_cg_eval_args_to_slots(Args, Base, Ctx1, Mod),
                                    Ctx2 = xa_ctx_restore_car(Saved, Ev),
                                    _Th1 = Ev,
                                    _Th2 = al_cdr(_Th1),
                                    _Th3 = xa_cg_setup_extra_args_from(Base, Argc, _Th2),
                                    _Th4 = xa_cg_load_call_regs_from(Base, Argc, 0, _Th3),
                                    xa_cg_defun_finish(Tflbl, TailMode, Ctx2, _Th4)
                            end;
                            false -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                            Sp_1 = xa_ctx_alloc_slots(Argc, Ctx),
                            Base_1 = al_car(Sp_1),
                            Ctx1_1 = al_cdr(Sp_1),
                            Ev_1 = xa_cg_eval_args_to_slots(Args, Base_1, Ctx1_1, Mod),
                            Ctx2_1 = xa_ctx_restore_car(Saved_1, Ev_1),
                            _Th1_1 = Ev_1,
                            _Th2_1 = al_cdr(_Th1_1),
                            _Th3_1 = xa_cg_setup_extra_args_from(Base_1, Argc, _Th2_1),
                            _Th4_1 = xa_cg_load_call_regs_from(Base_1, Argc, 0, _Th3_1),
                            xa_cg_defun_finish(Tflbl, TailMode, Ctx2_1, _Th4_1)
                        end
                    end
                end
            end
    end.

%% Compile a 0-argument direct user function call as a self-TCO loop jump or standard call/tail-jump.
xa_cg_defun_call0(Hname, Flbl, Intail, Ctx, Mod) ->
    Isself = ((Intail =:= true) andalso (Hname =:= xa_fnctx_xfcfn(Ctx)) andalso (al_len(xa_fnctx_xfcbodylbl(Ctx)) > 0)),
    case al_truthy(Isself) of
        true -> [Ctx | xa_emit(Mod, jmp(xa_fnctx_xfcbodylbl(Ctx)))];
        false -> xa_cg_defun_finish(Flbl, xa_cg_call_tail_mode(Hname, Intail, Ctx, Mod), Ctx, Mod)
    end.

%% Tear down the current stack frame (restoring `r15`, `r14`, `rbx`, `rbp`) and emit a tail `jmp` to the callee.
xa_emit_tail_jmp_to(Flbl, Mod) ->
    xa_emit(Mod, mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), jmp(Flbl)).

%% Compile a higher-order closure call, lowering unshadowed known-fn tail calls directly and using `rt_tail_guard` for O(1) tail calls.
xa_cg_indirect_call(Fnexpr, Args, Intail, Ctx, Mod) ->
    case ((Intail =:= true) andalso is_atom(Fnexpr) andalso (not (Fnexpr =:= nil orelse Fnexpr =:= [])) andalso (not (Fnexpr =:= true)) andalso al_truthy(begin
    Fnm = al_str(Fnexpr),
    case (not al_truthy(xa_bi_alias_p(Fnm))) of true -> case al_null(xa_lex_lookup(Fnm, xa_fnctx_xfcenv(Ctx))) of true -> begin
        Frec = xa_sb_get_val(Fnm, xa_cmod_xcmfuns(Mod)),
        ((not (Frec =:= nil orelse Frec =:= [])) andalso (xa_list_len(Args) =:= al_nth(1, Frec)))
    end; false -> nil end; false -> nil end
end)) of
        true ->
            Fnm_1 = al_str(Fnexpr),
            xa_cg_defun_call(Fnm_1, xa_sb_get_val(Fnm_1, xa_cmod_xcmfuns(Mod)), Args, Intail, Ctx, Mod);
        false ->
            Argc = xa_list_len(Args),
            Saved = xa_fnctx_xfcslot(Ctx),
            Tot = (Argc + 1),
            Sp = xa_ctx_alloc_slots(Tot, Ctx),
            Base = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Fnslot = (Base + Argc),
            Arg0sl = (Fnslot - 1),
            Rfn = xa_cg_expr(Fnexpr, nil, Ctx1, Mod),
            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), Rfn),
            M1 = xa_emit(al_cdr(Rfn), mov_mr(5, xa_slot_off(Fnslot), 0)),
            Ev = xa_cg_eval_args_rev_slots(Args, Arg0sl, Ctx2, M1),
            Ctx3 = xa_ctx_restore_car(Saved, Ev),
            M2 = al_cdr(Ev),
            M3 = xa_emit(M2, mov_rm(7, 5, xa_slot_off(Fnslot))),
            M4 = xa_emit(M3, mov_ri(6, Argc)),
            Aoff = xa_slot_off(Arg0sl),
            M5 = xa_emit(M4, lea_rm(2, 5, Aoff)),
            case (Intail =:= true) of
                true ->
                    Tg = xa_cg_tail_guard_code(xa_cmod_retguard(M5), xa_cg_scalar_return_p(Ctx3, M5)),
                    case ((not (Tg =:= unsupported)) andalso (Argc =< 1030) andalso al_null(xa_fnctx_xfcleaf(Ctx3))) of
                        true -> xa_cg_indirect_tail(Argc, Fnslot, Tg, Ctx3, M5);
                        false ->
                            M6 = xa_emit(M5, call("rt_call_clo")),
                            [Ctx3 | xa_finish_tail(true, Ctx3, M6)]
                    end;
                false -> [Ctx3 | xa_emit(M5, xa_clear_mv_if2(Intail), call("rt_call_clo"))]
            end
    end.

%% Emit tail-call dispatch for indirect calls: jump directly (or via `rt_tail_guard`) on tag-4 exact-arity match, else call `rt_call_clo`.
xa_cg_indirect_tail(Argc, Fnslot, Tg, Ctx, Mod) ->
    Lp = xa_cmod_label(".Lit_v_", Mod),
    Lvar = al_car(Lp),
    M1 = begin
        _Th1 = Lp,
        _Th2 = al_cdr(_Th1),
        _Th3 = xa_cmod_emit([1, 0, 7], _Th2),
        _Th4 = xa_cmod_emit([31, 0, 7], _Th3),
        _Th5 = xa_cmod_emit([10, 0, 4], _Th4),
        _Th6 = xa_cmod_emit([5, "ne", Lvar], _Th5),
        _Th7 = xa_cmod_emit([2, 0, 7, 12], _Th6),
        _Th8 = xa_cmod_emit([10, 0, Argc], _Th7),
        _Th9 = xa_cmod_emit([5, "ne", Lvar], _Th8),
        _Th10 = xa_emit_prof_exit_in(Ctx, _Th9),
        _Th11 = xa_cmod_emit([1, 10, 7], _Th10),
        _Th12 = xa_cg_ind_tail_extra(Argc, Fnslot, _Th11),
        _Th13 = xa_cg_ind_tail_regs(Argc, Fnslot, 0, _Th12),
        _Th14 = xa_cmod_emit([2, 11, 10, 4], _Th13),
        _Th15 = xa_cmod_emit([2, 15, 5, -32], _Th14),
        _Th16 = xa_cmod_emit([2, 14, 5, -24], _Th15),
        _Th17 = xa_cmod_emit([2, 3, 5, -16], _Th16),
        _Th18 = xa_cmod_emit([1, 4, 5], _Th17),
        xa_cmod_emit([19, 5], _Th18)
    end,
    M2 = case (Tg =:= nil orelse Tg =:= []) of
        true -> xa_cmod_emit([60, 11], M1);
        false ->
            _Th1_1 = M1,
            _Th2_1 = xa_cmod_emit([4, 0, Tg], _Th1_1),
            xa_cmod_emit([7, "rt_tail_guard"], _Th2_1)
    end,
    _Th1_2 = M2,
    _Th2_2 = xa_cmod_emit([0, Lvar], _Th1_2),
    _Th3_1 = xa_cmod_emit([9, "rt_call_clo"], _Th2_2),
    _Th4_1 = xa_finish_tail(true, Ctx, _Th3_1),
    [Ctx | _Th4_1].

%% Stage arguments beyond index 5 into `gs:[512+]` for an indirect fixed-arity tail jump.
xa_cg_ind_tail_extra(Argc, Fnslot, Mod) ->
    case (Argc =< 6) of
        true -> Mod;
        false ->
            Xcnt = (Argc - 6),
            case (Xcnt > 1024) of
                true -> error("Too many call arguments (max 1030)");
                false -> xa_emit(Mod, mov_rgs(11, 0), xa_cg_ind_tail_xloop(Argc, Fnslot, 6), mov_ri(0, Xcnt), mov_gsr(200, 0))
            end
    end.

%% Copy extra indirect-tail arguments from reverse-order frame slots into the thread-local extra-arg buffer.
xa_cg_ind_tail_xloop(Argc, Fnslot, Idx, Mod) ->
    case (Idx >= Argc) of
        true -> Mod;
        false ->
            Sl = ((Fnslot - 1) - Idx),
            Xidx = (Idx - 6),
            X8 = (Xidx * 8),
            Xoff = (512 + X8),
            xa_emit(Mod, mov_rm(0, 5, xa_slot_off(Sl)), mov_mr(11, Xoff, 0), xa_cg_ind_tail_xloop(Argc, Fnslot, (Idx + 1)))
    end.

%% Load the first up to 6 indirect-tail arguments from reverse-order frame slots into System V argument registers.
xa_cg_ind_tail_regs(Argc, Fnslot, Idx, Mod) ->
    case ((Idx >= Argc) orelse (Idx >= 6)) of
        true -> Mod;
        false ->
            Sl = ((Fnslot - 1) - Idx),
            Reg = xa_arg_reg(Idx),
            M1 = xa_emit(Mod, mov_rm(Reg, 5, xa_slot_off(Sl))),
            xa_cg_ind_tail_regs(Argc, Fnslot, (Idx + 1), M1)
    end.

%% Check whether a symbol is an unshadowed `t` or `nil` whose `equal` check reduces to pointer `eq`.
xa_eq_only_sym_lit_p(Nm, Ctx) ->
    case ((not (Nm =:= "t")) andalso (not (Nm =:= "nil"))) of
        true -> nil;
        false -> al_null(xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx)))
    end.

%% Check whether an expression is an immediate/symbol literal for which structural `equal` is equivalent to bitwise `eq`.
xa_eq_only_lit_p(Expr, Ctx) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> true;
        false -> case is_number(Expr) of
            true -> xa_fixnum_fits(Expr);
            false -> case is_atom(Expr) of
                true -> xa_eq_only_sym_lit_p(al_str(Expr), Ctx);
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> nil;
                    false -> Hd = al_car(Expr),
                    case (is_atom(Hd) andalso (al_str(Hd) =:= "quote")) of
                        true -> xa_eq_only_qval_p(al_nth(1, Expr));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Check whether a quoted datum (nil, symbol, or fixnum) can be compared with bitwise `eq` instead of structural `equal`.
xa_eq_only_qval_p(Qv) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> true;
        false -> case is_atom(Qv) of
            true -> true;
            false -> case is_number(Qv) of
                true -> xa_fixnum_fits(Qv);
                false -> nil
            end
        end
    end.

%% Extract a 32-bit immediate representation (`7` for nil or `n*8` for small fixnums) for `cmp reg, imm` equality tests.
xa_small_eq_imm(Expr, Ctx) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> [true | 7];
        false -> case (is_atom(Expr) andalso (al_str(Expr) =:= "nil") andalso al_null(xa_lex_lookup("nil", xa_fnctx_xfcenv(Ctx)))) of
            true -> [true | 7];
            false -> case al_truthy(xa_small_fix_imm_p(Expr)) of
                true -> [true | (Expr * 8)];
                false -> case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso (al_str(al_car(Expr)) =:= "quote")) of
                    true -> xa_small_eq_qimm(al_nth(1, Expr));
                    false -> nil
                end
            end
        end
    end.

%% Extract a 32-bit immediate encoding for a quoted `nil` or small fixnum.
xa_small_eq_qimm(Qv) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> [true | 7];
        false -> case al_truthy(xa_small_fix_imm_p(Qv)) of
            true -> [true | (Qv * 8)];
            false -> nil
        end
    end.

%% Iteratively compute `log2(n)` for a positive integer, returning `nil` if `n` is not a power of two <= 2^31.
xa_pow2_exp_loop(N, K) ->
    case (N =:= 1) of
        true -> K;
        false -> case (K >= 32) of
            true -> nil;
            false -> case (not (al_mod(N, 2) =:= 0)) of
                true -> nil;
                false -> xa_pow2_exp_loop(al_div(N, 2), (K + 1))
            end
        end
    end.

%% Return the integer exponent `k` when `n == 2^k` (`n >= 2`), enabling shift/mask lowering for multiply, divide, and mod.
xa_pow2_exp(N) ->
    case al_null(is_number(N)) of
        true -> nil;
        false -> case (N < 2) of
            true -> nil;
            false -> xa_pow2_exp_loop(N, 0)
        end
    end.

%% Invert an x86-64 condition code string (`e`<->`ne`, `l`<->`ge`, `g`<->`le`).
xa_inv_cc(Cc) ->
    case (Cc =:= "e") of
        true -> "ne";
        false -> case (Cc =:= "ne") of
            true -> "e";
            false -> case (Cc =:= "l") of
                true -> "ge";
                false -> case (Cc =:= "ge") of
                    true -> "l";
                    false -> case (Cc =:= "g") of
                        true -> "le";
                        false -> "g"
                    end
                end
            end
        end
    end.

%% Select a condition code or its inverse according to whether the branch jumps on true or false.
xa_pick_cc(Cc, Wanttrue) ->
    case al_truthy(Wanttrue) of
        true -> Cc;
        false -> xa_inv_cc(Cc)
    end.

%% Verify a builtin name is neither lexically bound nor shadowed by a top-level user function in the module.
xa_unshadowed_builtin_p(Hname, Ctx, Mod) ->
    case al_null(al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx)))) of
        true -> nil;
        false -> case al_truthy(xa_sb_has_p(Hname, xa_cmod_xcmfuns(Mod))) of
            true -> nil;
            false -> true
        end
    end.

%% Fused conditional-branch codegen jumping directly to `lbl` without materializing `t`/`nil` for predicates, `and`/`or`, and comparisons.
xa_cg_branch(Expr, Wanttrue, Lbl, Ctx, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> xa_cg_branch_const(nil, Wanttrue, Lbl, Ctx, Mod);
        false -> case (is_number(Expr) orelse is_list(Expr)) of
            true -> xa_cg_branch_const(true, Wanttrue, Lbl, Ctx, Mod);
            false -> case is_atom(Expr) of
                true -> xa_cg_branch_sym(al_str(Expr), Wanttrue, Lbl, Ctx, Mod);
                false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                    true -> xa_cg_branch_const(nil, Wanttrue, Lbl, Ctx, Mod);
                    false -> Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod);
                        false ->
                            Hname = al_str(Hd),
                            case (Hname =:= "quote") of
                                true -> xa_cg_branch_const(al_nth(1, Expr), Wanttrue, Lbl, Ctx, Mod);
                                false -> case (Hname =:= "and") of
                                    true -> xa_cg_branch_and(Args, Wanttrue, Lbl, Ctx, Mod);
                                    false -> case (Hname =:= "or") of
                                        true -> xa_cg_branch_or(Args, Wanttrue, Lbl, Ctx, Mod);
                                        false -> case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
                                            true -> xa_cg_branch_user_or_fallback(Expr, Hname, Args, Wanttrue, Lbl, Ctx, Mod);
                                            false -> Argc = xa_list_len(Args),
                                            case ((Argc =:= 1) andalso (Hname =:= "null")) of
                                                true -> xa_cg_branch_flip(al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                false -> case ((Argc =:= 1) andalso (Hname =:= "not")) of
                                                    true -> xa_cg_branch_flip(al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "pairp")) of
                                                        true -> xa_cg_branch_tagp(1, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "stringp")) of
                                                            true -> xa_cg_branch_tagp(2, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "symbolp")) of
                                                                true -> xa_cg_branch_tagp(3, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "functionp")) of
                                                                    true -> xa_cg_branch_tagp(4, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "numberp")) of
                                                                        true -> xa_cg_branch_nump_on(al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "vecp")) of
                                                                            true -> xa_cg_branch_tag5p(104, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "mapp")) of
                                                                                true -> xa_cg_branch_tag5p(168, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "pidp")) of
                                                                                    true -> xa_cg_branch_tag5p(72, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "slicep")) of
                                                                                        true -> xa_cg_branch_tag5p(200, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "f64p")) of
                                                                                            true -> xa_cg_branch_tag5p(216, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "i64-vecp")) of
                                                                                                true -> xa_cg_branch_tag5p(136, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "f32-vecp")) of
                                                                                                    true -> xa_cg_branch_tag5p(88, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "i32-vecp")) of
                                                                                                        true -> xa_cg_branch_tag5p(184, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                        false -> case ((Argc =:= 1) andalso ((Hname =:= "u8-vecp") orelse (Hname =:= "f64-vecp"))) of
                                                                                                            true -> xa_cg_branch_tag5p(case (Hname =:= "f64-vecp") of
    true -> 56;
    false -> 248
end, al_car(Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "eq")) of
                                                                                                                true -> xa_cg_branch_eq(al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "equal")) of
                                                                                                                    true -> xa_cg_branch_equal(al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "<")) of
                                                                                                                        true -> case al_truthy(xa_all_f64_p(Args, Ctx, Mod)) of
                                                                                                                            true -> xa_cg_branch_f64_cmp(Expr, "f64<", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                            false -> xa_cg_branch_cmp("l", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod)
                                                                                                                        end;
                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= ">")) of
                                                                                                                            true -> case al_truthy(xa_all_f64_p(Args, Ctx, Mod)) of
                                                                                                                                true -> xa_cg_branch_f64_cmp(Expr, "f64>", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                false -> xa_cg_branch_cmp("g", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod)
                                                                                                                            end;
                                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "<=")) of
                                                                                                                                true -> xa_cg_branch_cmp("le", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= ">=")) of
                                                                                                                                    true -> xa_cg_branch_cmp("ge", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "=")) of
                                                                                                                                        true -> case al_truthy(xa_all_f64_p(Args, Ctx, Mod)) of
                                                                                                                                            true -> xa_cg_branch_f64_cmp(Expr, "f64=", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                            false -> xa_cg_branch_cmp("e", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod)
                                                                                                                                        end;
                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "fx<")) of
                                                                                                                                            true -> xa_cg_branch_fx_cmp("l", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "fx>")) of
                                                                                                                                                true -> xa_cg_branch_fx_cmp("g", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "fx<=")) of
                                                                                                                                                    true -> xa_cg_branch_fx_cmp("le", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "fx>=")) of
                                                                                                                                                        true -> xa_cg_branch_fx_cmp("ge", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "fx=")) of
                                                                                                                                                            true -> xa_cg_branch_fx_cmp("e", al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                                            false -> case ((Argc =:= 2) andalso ((Hname =:= "f64<") orelse (Hname =:= "f64>") orelse (Hname =:= "f64="))) of
                                                                                                                                                                true -> xa_cg_branch_f64_cmp(Expr, Hname, al_car(Args), al_nth(1, Args), Wanttrue, Lbl, Ctx, Mod);
                                                                                                                                                                false -> xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod)
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Emit unboxed `ucomisd` floating-point comparison branches (preserving NaN semantics) when both operands unbox to XMM.
xa_cg_branch_f64_cmp(Expr, Hname, E1, E2, Wanttrue, Lbl, Ctx, Mod) ->
    case (al_truthy(xa_f64_unboxable_p(E1, Ctx, Mod, 0)) andalso al_truthy(xa_f64_unboxable_p(E2, Ctx, Mod, 1))) of
        true ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64_unboxed(E1, 0, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            R2 = xa_cg_f64_unboxed(E2, 1, Ctx1, al_cdr(R1)),
            Ctx2 = xa_ctx_restore_car(Saved, R2),
            M0 = al_cdr(R2),
            case (Hname =:= "f64<") of
                true -> M1 = xa_emit(M0, ucomisd_xx(1, 0)),
                Cc = case al_truthy(Wanttrue) of
                    true -> "a";
                    false -> "be"
                end,
                [Ctx2 | xa_emit(M1, jcc(Cc, Lbl))];
                false -> case (Hname =:= "f64>") of
                    true -> M1_1 = xa_emit(M0, ucomisd_xx(0, 1)),
                    Cc_1 = case al_truthy(Wanttrue) of
                        true -> "a";
                        false -> "be"
                    end,
                    [Ctx2 | xa_emit(M1_1, jcc(Cc_1, Lbl))];
                    false -> M1_2 = xa_emit(M0, ucomisd_xx(0, 1)),
                    case al_truthy(Wanttrue) of
                        true ->
                            Lp = xa_cmod_label(".Lfe", M1_2),
                            Lskip = al_car(Lp),
                            [Ctx2 | xa_emit(xa_emit(al_cdr(Lp), jcc("b", Lskip)), jcc("e", Lbl), label(Lskip))];
                        false ->
                            M2 = xa_emit(M1_2, jcc("b", Lbl)),
                            [Ctx2 | xa_emit(M2, jcc("ne", Lbl))]
                    end
                end
            end;
        false -> xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod)
    end.

%% Attempt to inline a small user predicate directly into branch context before falling back to value-then-test.
xa_cg_branch_user_or_fallback(Expr, Hname, Args, Wanttrue, Lbl, Ctx, Mod) ->
    case al_null(al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx)))) of
        true -> xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod);
        false ->
            Maxd = case al_truthy(xa_cmod_o2_p(Mod)) of
                true -> 4;
                false -> 2
            end,
            Caninl = (al_null(xa_cmod_xcmprof(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx)) andalso (xa_fnctx_xfcinlinedepth(Ctx) < Maxd) andalso (not (Hname =:= xa_fnctx_xfcfn(Ctx)))),
            case (Caninl =:= nil orelse Caninl =:= []) of
                true -> xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod);
                false ->
                    Ihit = xa_sb_get(Hname, xa_cmod_xcminline(Mod)),
                    case (Ihit =:= nil orelse Ihit =:= []) of
                        true -> xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod);
                        false ->
                            Irec = al_cdr(Ihit),
                            case ((al_car(Irec) =:= xa_list_len(Args)) andalso al_truthy(xa_inline_args_typed_ok_p(xa_typ_fn_params(Hname, Mod), Args, Ctx, Mod)) andalso al_null(xa_fn_needs_ret_guard_p(Hname, Mod))) of
                                true -> xa_cg_inline_call_branch(Hname, Irec, Args, Wanttrue, Lbl, Ctx, Mod);
                                false -> xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod)
                            end
                    end
            end
    end.

%% Compile `(not x)` / `(null x)` in branch context by inverting `wanttrue` without emitting extra instructions.
xa_cg_branch_flip(Arg, Wanttrue, Lbl, Ctx, Mod) ->
    Inv = (Wanttrue =:= nil orelse Wanttrue =:= []),
    xa_cg_branch(Arg, Inv, Lbl, Ctx, Mod).

%% Constant-fold a known truthy/falsy branch condition into either an unconditional `jmp` or a no-op fallthrough.
xa_cg_branch_const(Val, Wanttrue, Lbl, Ctx, Mod) ->
    Truthy = al_null((Val =:= nil orelse Val =:= [])),
    case al_null((Truthy =:= Wanttrue)) of
        true -> [Ctx | Mod];
        false -> [Ctx | xa_emit(Mod, jmp(Lbl))]
    end.

%% Fold unshadowed `t`/`nil` symbols in branch context and delegate bound variables to the general branch test.
xa_cg_branch_sym(Vname, Wanttrue, Lbl, Ctx, Mod) ->
    Loc = xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx)),
    case ((Loc =:= nil orelse Loc =:= []) andalso (Vname =:= "t")) of
        true -> xa_cg_branch_const(true, Wanttrue, Lbl, Ctx, Mod);
        false -> case ((Loc =:= nil orelse Loc =:= []) andalso (Vname =:= "nil")) of
            true -> xa_cg_branch_const(nil, Wanttrue, Lbl, Ctx, Mod);
            false -> xa_cg_branch_fallback(al_sym(Vname), Wanttrue, Lbl, Ctx, Mod)
        end
    end.

%% General fallback for branch context: evaluate the expression into rax, compare against `nil` (7), and emit `jcc`.
xa_cg_branch_fallback(Expr, Wanttrue, Lbl, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Rr = xa_cg_expr(Expr, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, Rr),
    M1 = xa_emit(al_cdr(Rr), cmp_ri(0, 7)),
    Cc = xa_pick_cc("ne", Wanttrue),
    M2 = xa_emit(M1, jcc(Cc, Lbl)),
    [Ctx1 | M2].

%% Short-circuit `(and ...)` directly in branch context while propagating narrowed facts across conjuncts.
xa_cg_branch_and(Args, Wanttrue, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_cg_branch_const(true, Wanttrue, Lbl, Ctx, Mod);
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_branch(al_car(Args), Wanttrue, Lbl, Ctx, Mod);
            false -> Savedfix = xa_fnctx_xfcfix(Ctx),
            case (Wanttrue =:= nil orelse Wanttrue =:= []) of
                true ->
                    R1 = xa_cg_branch_and_false_loop(Args, Lbl, Ctx, Mod),
                    [xa_ctx_with_fix(al_car(R1), Savedfix) | al_cdr(R1)];
                false ->
                    Lp = xa_cmod_label(".Ls", Mod),
                    Lskip = al_car(Lp),
                    R1_1 = xa_cg_branch_and_true_loop(Args, Lbl, Lskip, Ctx, al_cdr(Lp)),
                    M2 = xa_emit(al_cdr(R1_1), label(Lskip)),
                    [xa_ctx_with_fix(al_car(R1_1), Savedfix) | M2]
            end
        end
    end.

%% Emit jump-on-false short-circuit tests for `(and ...)`, narrowing each subsequent conjunct on the fallthrough path.
xa_cg_branch_and_false_loop(Args, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_branch(al_car(Args), nil, Lbl, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_test(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_branch_and_false_loop(al_cdr(Args), Lbl, Ctx1, al_cdr(R1))
    end.

%% Emit jump-on-true short-circuit tests for `(and ...)`, bailing to a local skip label on any false conjunct.
xa_cg_branch_and_true_loop(Args, Lbl, Lskip, Ctx, Mod) ->
    case al_null(al_cdr(Args)) of
        true -> xa_cg_branch(al_car(Args), true, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_branch(al_car(Args), nil, Lskip, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_test(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_branch_and_true_loop(al_cdr(Args), Lbl, Lskip, Ctx1, al_cdr(R1))
    end.

%% Short-circuit `(or ...)` directly in branch context while propagating false-branch facts across disjuncts.
xa_cg_branch_or(Args, Wanttrue, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_cg_branch_const(nil, Wanttrue, Lbl, Ctx, Mod);
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_branch(al_car(Args), Wanttrue, Lbl, Ctx, Mod);
            false -> Savedfix = xa_fnctx_xfcfix(Ctx),
            case al_truthy(Wanttrue) of
                true ->
                    R1 = xa_cg_branch_or_true_loop(Args, Lbl, Ctx, Mod),
                    [xa_ctx_with_fix(al_car(R1), Savedfix) | al_cdr(R1)];
                false ->
                    Lp = xa_cmod_label(".Ls", Mod),
                    Lskip = al_car(Lp),
                    R1_1 = xa_cg_branch_or_false_loop(Args, Lbl, Lskip, Ctx, al_cdr(Lp)),
                    M2 = xa_emit(al_cdr(R1_1), label(Lskip)),
                    [xa_ctx_with_fix(al_car(R1_1), Savedfix) | M2]
            end
        end
    end.

%% Emit jump-on-true short-circuit tests for `(or ...)`, narrowing falsy facts for each remaining disjunct.
xa_cg_branch_or_true_loop(Args, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_branch(al_car(Args), true, Lbl, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_false(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_branch_or_true_loop(al_cdr(Args), Lbl, Ctx1, al_cdr(R1))
    end.

%% Emit jump-on-false short-circuit tests for `(or ...)`, bailing to a local skip label on any true disjunct.
xa_cg_branch_or_false_loop(Args, Lbl, Lskip, Ctx, Mod) ->
    case al_null(al_cdr(Args)) of
        true -> xa_cg_branch(al_car(Args), nil, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_branch(al_car(Args), true, Lskip, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_false(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_branch_or_false_loop(al_cdr(Args), Lbl, Lskip, Ctx1, al_cdr(R1))
    end.

%% Emit a 3-bit low-tag branch check (with static folding when the operand's type is already known).
xa_cg_branch_tagp(Tag, Arg, Wanttrue, Lbl, Ctx, Mod) ->
    Fold = xa_static_tagp_fold(Tag, Arg, Ctx, Mod),
    case al_null((Fold =:= nil orelse Fold =:= [])) of
        true -> xa_cg_branch_const((Fold =:= 1), Wanttrue, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M1 = xa_emit(al_cdr(R1), lea_rm(1, 0, (0 - Tag))),
            M2 = xa_emit(M1, test_ri(1, 7)),
            Cc = xa_pick_cc("e", Wanttrue),
            M3 = xa_emit(M2, jcc(Cc, Lbl)),
            [Ctx1 | M3]
    end.

%% Emit a branch check for `numberp` (fixnum low tag 0 or bignum low tag 6), folding statically when type is known.
xa_cg_branch_nump_on(Arg, Wanttrue, Lbl, Ctx, Mod) ->
    Fold = xa_static_nump_fold(Arg, Ctx, Mod),
    case al_null((Fold =:= nil orelse Fold =:= [])) of
        true -> xa_cg_branch_const((Fold =:= 1), Wanttrue, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M0 = al_cdr(R1),
            case al_truthy(Wanttrue) of
                true -> xa_cg_branch_nump_true_to(Lbl, Ctx1, M0);
                false ->
                    Lp = xa_cmod_label(".Ln", M0),
                    Lok = al_car(Lp),
                    [Ctx1 | xa_emit(xa_emit(al_cdr(Lp), test_ri(0, 7)), jcc("e", Lok), lea_rm(1, 0, -6), test_ri(1, 7), jcc("ne", Lbl), label(Lok))]
            end
    end.

%% Emit the jump-on-true sequence for `numberp` testing both fixnum (tag 0) and bignum (tag 6).
xa_cg_branch_nump_true_to(Lbl, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, test_ri(0, 7), jcc("e", Lbl), lea_rm(1, 0, -6), test_ri(1, 7), jcc("e", Lbl))].

%% Emit a fused `(eq a b)` conditional branch using immediate, register-direct, or single-load compares before falling back to `pair-args`.
xa_cg_branch_eq(E1, E2, Wanttrue, Lbl, Ctx, Mod) ->
    Imm2 = xa_small_eq_imm(E2, Ctx),
    case al_null((Imm2 =:= nil orelse Imm2 =:= [])) of
        true -> xa_cg_branch_eq_imm(E1, al_cdr(Imm2), Wanttrue, Lbl, Ctx, Mod);
        false ->
            Imm1 = xa_small_eq_imm(E1, Ctx),
            case al_null((Imm1 =:= nil orelse Imm1 =:= [])) of
                true -> xa_cg_branch_eq_imm(E2, al_cdr(Imm1), Wanttrue, Lbl, Ctx, Mod);
                false ->
                    R1 = xa_cg_reg_atom(E1, Ctx),
                    R2 = xa_cg_reg_atom(E2, Ctx),
                    Cc = xa_pick_cc("e", Wanttrue),
                    case ((not (R1 =:= nil orelse R1 =:= [])) andalso (not (R2 =:= nil orelse R2 =:= []))) of
                        true -> [Ctx | xa_emit(Mod, cmp_rr(R1, R2), jcc(Cc, Lbl))];
                        false -> case (not (R2 =:= nil orelse R2 =:= [])) of
                            true -> Saved = xa_fnctx_xfcslot(Ctx),
                            Res1 = xa_cg_expr(E1, nil, Ctx, Mod),
                            Ctx1 = xa_ctx_restore_car(Saved, Res1),
                            [Ctx1 | xa_emit(al_cdr(Res1), cmp_rr(0, R2), jcc(Cc, Lbl))];
                            false -> case ((not (R1 =:= nil orelse R1 =:= [])) andalso al_truthy(xa_cg_callee_saved_p(R1))) of
                                true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                                Res2 = xa_cg_expr(E2, nil, Ctx, Mod),
                                Ctx1_1 = xa_ctx_restore_car(Saved_1, Res2),
                                [Ctx1_1 | xa_emit(al_cdr(Res2), cmp_rr(0, R1), jcc(Cc, Lbl))];
                                false -> case al_truthy(xa_atom_in_p(E2, Ctx)) of
                                    true -> Saved_2 = xa_fnctx_xfcslot(Ctx),
                                    Res1_1 = xa_cg_expr(E1, nil, Ctx, Mod),
                                    Ctx1_2 = xa_ctx_restore_car(Saved_2, Res1_1),
                                    M1 = xa_emit_atom_into(E2, 1, Ctx1_2, al_cdr(Res1_1)),
                                    [Ctx1_2 | xa_emit(M1, cmp_rr(0, 1), jcc(Cc, Lbl))];
                                    false -> Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
                                    M1_1 = xa_emit(al_cdr(Pr), cmp_rr(7, 6)),
                                    M2 = xa_emit(M1_1, jcc(Cc, Lbl)),
                                    [al_car(Pr) | M2]
                                end
                            end
                        end
                    end
            end
    end.

%% Emit a fused immediate equality branch (`cmp rax, imm` + `jcc`).
xa_cg_branch_eq_imm(Expr, Imm, Wanttrue, Lbl, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Expr, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M1 = xa_emit(al_cdr(R1), cmp_ri(0, Imm)),
    Cc = xa_pick_cc("e", Wanttrue),
    M2 = xa_emit(M1, jcc(Cc, Lbl)),
    [Ctx1 | M2].

%% Emit a fused `(equal a b)` branch, specializing for `eq`-only literals, empty/1-char/constant strings, or `rt_equal_bool`.
xa_cg_branch_equal(E1, E2, Wanttrue, Lbl, Ctx, Mod) ->
    case (al_truthy(xa_eq_only_lit_p(E2, Ctx)) orelse al_truthy(xa_eq_only_lit_p(E1, Ctx))) of
        true -> xa_cg_branch_eq(E1, E2, Wanttrue, Lbl, Ctx, Mod);
        false -> case (is_list(E2) andalso (al_len(E2) =:= 1)) of
            true -> xa_cg_branch_eq_ch1(E1, char_code(E2), Wanttrue, Lbl, Ctx, Mod);
            false -> case (is_list(E1) andalso (al_len(E1) =:= 1)) of
                true -> xa_cg_branch_eq_ch1(E2, char_code(E1), Wanttrue, Lbl, Ctx, Mod);
                false -> case (is_list(E2) andalso (al_len(E2) =:= 0)) of
                    true -> xa_cg_branch_eq_str0(E1, Wanttrue, Lbl, Ctx, Mod);
                    false -> case (is_list(E1) andalso (al_len(E1) =:= 0)) of
                        true -> xa_cg_branch_eq_str0(E2, Wanttrue, Lbl, Ctx, Mod);
                        false -> case is_list(E2) of
                            true -> xa_cg_branch_eq_cstr(E1, E2, Wanttrue, Lbl, Ctx, Mod);
                            false -> case is_list(E1) of
                                true -> xa_cg_branch_eq_cstr(E2, E1, Wanttrue, Lbl, Ctx, Mod);
                                false -> Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
                                [al_car(Pr) | xa_emit(al_cdr(Pr), call("rt_equal_bool"), cmp_ri(0, 0), jcc(xa_pick_cc("ne", Wanttrue), Lbl))]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit an inline empty-string equality branch checking string low tag (2) and zero byte length without calling `rt_equal_bool`.
xa_cg_branch_eq_str0(Expr, Wanttrue, Lbl, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Expr, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = al_cdr(R1),
    case (Wanttrue =:= nil orelse Wanttrue =:= []) of
        true -> xa_cg_branch_eq_str0_false_to(Lbl, Ctx1, M0);
        false ->
            Lp = xa_cmod_label(".Lf", M0),
            Lfail = al_car(Lp),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp), lea_rm(1, 0, -2)), test_ri(1, 7), jcc("ne", Lfail), mov_rm(1, 0, 6), cmp_ri(1, 0), jcc("e", Lbl), label(Lfail))]
    end.

%% Emit the jump-on-false sequence for empty-string equality (jump if non-string tag or non-zero byte length).
xa_cg_branch_eq_str0_false_to(Lbl, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", Lbl), mov_rm(1, 0, 6), cmp_ri(1, 0), jcc("ne", Lbl))].

%% Emit a fast-reject constant-string equality branch checking pointer eq, string tag, length, and first byte before `rt_equal_bool`.
xa_cg_branch_eq_cstr(Expr, Lit, Wanttrue, Lbl, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Expr, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = xa_cg_str_into(Lit, 6, al_cdr(R1)),
    Slen = al_len(Lit),
    C0 = char_code(string_ref(Lit, 0)),
    case al_truthy(Wanttrue) of
        true -> xa_cg_branch_eq_cstr_true_with(Slen, C0, Lbl, Ctx1, M0);
        false ->
            Lp = xa_cmod_label(".Lk", M0),
            Lok = al_car(Lp),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp), cmp_rr(0, 6)), jcc("e", Lok), lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", Lbl), mov_rm(1, 0, 6), cmp_ri(1, Slen), jcc("ne", Lbl), movzx_rm8(1, 0, 14), cmp_ri(1, C0), jcc("ne", Lbl), mov_rr(7, 0), call("rt_equal_bool"), cmp_ri(0, 0), jcc("e", Lbl), label(Lok))]
    end.

%% Emit the jump-on-true path of a constant-string equality branch using pointer, length, and first-byte prefilters.
xa_cg_branch_eq_cstr_true_with(Slen, C0, Lbl, Ctx, Mod) ->
    Lp = xa_cmod_label(".Lf", Mod),
    Lfail = al_car(Lp),
    [Ctx | xa_emit(xa_emit(al_cdr(Lp), cmp_rr(0, 6)), jcc("e", Lbl), lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", Lfail), mov_rm(1, 0, 6), cmp_ri(1, Slen), jcc("ne", Lfail), movzx_rm8(1, 0, 14), cmp_ri(1, C0), jcc("ne", Lfail), mov_rr(7, 0), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", Lbl), label(Lfail))].

%% Emit a completely inline equality branch against a 1-byte string literal (checking string tag, len == 1, and byte 0).
xa_cg_branch_eq_ch1(Expr, Chcode, Wanttrue, Lbl, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Expr, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = al_cdr(R1),
    case (Wanttrue =:= nil orelse Wanttrue =:= []) of
        true -> xa_cg_branch_eq_ch1_false_against(Chcode, Lbl, Ctx1, M0);
        false ->
            Lp = xa_cmod_label(".Lf", M0),
            Lfail = al_car(Lp),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp), lea_rm(1, 0, -2)), test_ri(1, 7), jcc("ne", Lfail), mov_rm(1, 0, 6), cmp_ri(1, 1), jcc("ne", Lfail), movzx_rm8(1, 0, 14), cmp_ri(1, Chcode), jcc("e", Lbl), label(Lfail))]
    end.

%% Emit the jump-on-false path for 1-byte string equality without calling `rt_equal_bool`.
xa_cg_branch_eq_ch1_false_against(Chcode, Lbl, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", Lbl), mov_rm(1, 0, 6), cmp_ri(1, 1), jcc("ne", Lbl), movzx_rm8(1, 0, 14), cmp_ri(1, Chcode), jcc("ne", Lbl))].

%% <= and >= never accept a pair of boxed f64 (typed f64 <= / >= is an error), so they use rt_cmp_i; < > = use rt_cmp.
xa_cmp_callee(Cc) ->
    case ((Cc =:= "le") orelse (Cc =:= "ge")) of
        true -> "rt_cmp_i";
        false -> "rt_cmp"
    end.

%% Emit a fused numeric comparison branch with inline fixnum fast path and cold-path `rt_cmp`/`rt_cmp_i` fallback (handling NaN).
xa_cg_branch_cmp(Cc, E1, E2, Wanttrue, Lbl, Ctx, Mod) ->
    Jccuse = xa_pick_cc(Cc, Wanttrue),
    case al_truthy(xa_small_fix_imm_p(E2)) of
        true -> xa_cg_branch_cmp_imm(Jccuse, E1, E2, Lbl, Ctx, Mod);
        false -> case (al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(E2, Ctx, Mod))) of
            true -> xa_cg_branch_cmp_fast(Jccuse, E1, E2, Lbl, Ctx, Mod);
            false -> Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
            Ctx1 = al_car(Pr),
            Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Lp", al_cdr(Lp1)),
            Lpass = al_car(Lp2),
            Lp3 = xa_cmod_label(".Ln", al_cdr(Lp2)),
            Lnan = al_car(Lp3),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp3), mov_rr(0, 7)), or_rr(0, 6), test_ri(0, 7), jcc("ne", Lslow), cmp_rr(7, 6), jcc(Jccuse, Lbl), label(Lpass), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, xa_cmp_callee(Cc)]), xa_cmod_emit_cold([10, 0, 2]), xa_cmod_emit_cold([5, "e", Lnan]), xa_cmod_emit_cold([10, 0, 0]), xa_cmod_emit_cold([5, Jccuse, Lbl]), xa_cmod_emit_cold([7, Lpass]), xa_cmod_emit_cold([0, Lnan]), xa_cmod_emit_cold([7, case al_truthy(Wanttrue) of
    true -> Lpass;
    false -> Lbl
end]))]
        end
    end.

%% Fast path for fused comparison branches when both operands are statically proven fixnums.
xa_cg_branch_cmp_fast(Jccuse, E1, E2, Lbl, Ctx, Mod) ->
    R1 = xa_cg_reg_atom(E1, Ctx),
    R2 = xa_cg_reg_atom(E2, Ctx),
    case (al_null((R1 =:= nil orelse R1 =:= [])) andalso al_null((R2 =:= nil orelse R2 =:= []))) of
        true -> [Ctx | xa_emit(Mod, cmp_rr(R1, R2), jcc(Jccuse, Lbl))];
        false -> case (al_null((R2 =:= nil orelse R2 =:= [])) andalso (al_truthy(xa_atom_in_p(E1, Ctx)) orelse al_truthy(xa_cg_callee_saved_p(R2)))) of
            true -> Saved = xa_fnctx_xfcslot(Ctx),
            Ev = case al_truthy(xa_atom_in_p(E1, Ctx)) of
                true -> [Ctx | xa_emit_atom_into(E1, 0, Ctx, Mod)];
                false ->
                    Rr = xa_cg_expr(E1, nil, Ctx, Mod),
                    [xa_ctx_restore_car(Saved, Rr) | al_cdr(Rr)]
            end,
            [al_car(Ev) | xa_emit(al_cdr(Ev), cmp_rr(0, R2), jcc(Jccuse, Lbl))];
            false -> Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
            [al_car(Pr) | xa_emit(xa_emit(al_cdr(Pr), cmp_rr(7, 6)), jcc(Jccuse, Lbl))]
        end
    end.

%% Emit a fused comparison branch against a small fixnum immediate with a cold `rt_cmp` slow path for non-fixnums.
xa_cg_branch_cmp_imm(Jccuse, E1, K, Lbl, Ctx, Mod) ->
    case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
        true -> xa_cg_branch_cmp_imm_fast(Jccuse, E1, K, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(E1, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Lp", al_cdr(Lp1)),
            Lpass = al_car(Lp2),
            K8 = (K * 8),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp2), test_ri(0, 7)), jcc("ne", Lslow), cmp_ri(0, K8), jcc(Jccuse, Lbl), label(Lpass), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([4, 6, K8]), xa_cmod_emit_cold([9, "rt_cmp"]), xa_cmod_emit_cold([10, 0, 0]), xa_cmod_emit_cold([5, Jccuse, Lbl]), xa_cmod_emit_cold([7, Lpass]))]
    end.

%% Fast path for immediate comparison branches when the operand is statically proven to be a fixnum.
xa_cg_branch_cmp_imm_fast(Jccuse, E1, K, Lbl, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(E1, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    K8 = (K * 8),
    [Ctx1 | xa_emit(xa_emit(al_cdr(R1), cmp_ri(0, K8)), jcc(Jccuse, Lbl))].

%% Left-fold an n-ary `f64` arithmetic call into nested binary calls so unboxed XMM codegen can compile it.
xa_f64_left_fold(Fsym, Acc, Rem) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> Acc;
        false -> xa_f64_left_fold(Fsym, [Fsym, Acc, al_car(Rem)], al_cdr(Rem))
    end.

%% Compile an n-ary all-`f64` `+`, `*`, or `-` call by left-folding it into binary `f64` builtin expressions.
xa_cg_f64_arith_fold(Fop, Args, Intail, Ctx, Mod) ->
    Folded = xa_f64_left_fold(al_sym(Fop), al_car(Args), al_cdr(Args)),
    xa_cg_f64_builtin(Fop, xa_builtin_info(Fop), al_cdr(Folded), 2, Intail, Ctx, Mod).

%% Specialize polymorphic `(len x)` by static operand type into inline string/vec/typed-vec/map/slice length loads or runtime calls.
xa_cg_poly_len(A0, Args, Intail, Ctx, Mod) ->
    Ty = xa_expr_type(A0, Ctx, Mod),
    case (Ty =:= "str") of
        true -> xa_cg_inline_strlen_on(A0, Intail, Ctx, Mod);
        false -> case ((Ty =:= "vec") orelse al_truthy(xa_adt_type_p(Ty, Mod)) orelse (is_list(Ty) andalso is_number(xa_typ_struct_nf(Ty, Mod)))) of
            true -> xa_cg_inline_veclen_on(A0, Intail, Ctx, Mod);
            false -> case (Ty =:= "i64-vec") of
                true -> xa_cg_inline_i64veclen_on(A0, Intail, Ctx, Mod);
                false -> case (Ty =:= "f32-vec") of
                    true -> xa_cg_inline_pveclen_on("f32-vec", 88, "rt_b_f32_vec_len", A0, Intail, Ctx, Mod);
                    false -> case (Ty =:= "i32-vec") of
                        true -> xa_cg_inline_pveclen_on("i32-vec", 184, "rt_b_i32_vec_len", A0, Intail, Ctx, Mod);
                        false -> case (Ty =:= "u8-vec") of
                            true -> xa_cg_inline_pveclen_on("u8-vec", 248, "rt_b_u8_vec_len", A0, Intail, Ctx, Mod);
                            false -> case (Ty =:= "map") of
                                true -> xa_cg_inline_tag5len(168, "rt_b_map_len", A0, Intail, Ctx, Mod);
                                false -> case (Ty =:= "slice") of
                                    true -> xa_cg_inline_tag5len_off(200, 19, "rt_b_slice_len", A0, Intail, Ctx, Mod);
                                    false -> case (Ty =:= "f64-vec") of
                                        true -> xa_cg_fixed1("rt_b_f64_vec_len", Args, Intail, Ctx, Mod);
                                        false -> case ((Ty =:= "pair") orelse (Ty =:= "list")) of
                                            true -> xa_cg_fixed1("rt_b_length", Args, Intail, Ctx, Mod);
                                            false -> xa_cg_fixed1("rt_b_len", Args, Intail, Ctx, Mod)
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

%% Specialize polymorphic `(at c i)` by static container type into inline byte, vector, typed-vec, slice, `f64-vec`, or `nth` indexing.
xa_cg_poly_at(Args, Intail, Ctx, Mod) ->
    C = al_car(Args),
    I = al_nth(1, Args),
    Ty = xa_expr_type(C, Ctx, Mod),
    case (Ty =:= "str") of
        true -> xa_cg_inline_cca_over(Args, Intail, Ctx, Mod);
        false -> case ((Ty =:= "vec") orelse al_truthy(xa_adt_type_p(Ty, Mod)) orelse (is_list(Ty) andalso is_number(xa_typ_struct_nf(Ty, Mod)))) of
            true -> xa_cg_inline_vecref_over(Args, Intail, Ctx, Mod);
            false -> case (Ty =:= "i64-vec") of
                true -> xa_cg_inline_i64vecref_over(Args, Intail, Ctx, Mod);
                false -> case (Ty =:= "f32-vec") of
                    true -> xa_cg_fixed2("rt_b_f32_vec_ref", Args, Intail, Ctx, Mod);
                    false -> case (Ty =:= "i32-vec") of
                        true -> xa_cg_inline_pvecref_over("i32-vec", 184, true, "rt_b_i32_vec_ref", Args, Intail, Ctx, Mod);
                        false -> case (Ty =:= "u8-vec") of
                            true -> xa_cg_inline_pvecref_over("u8-vec", 248, nil, "rt_b_u8_vec_ref", Args, Intail, Ctx, Mod);
                            false -> case (Ty =:= "slice") of
                                true -> xa_cg_inline_sliceref_over(Args, Intail, Ctx, Mod);
                                false -> case (Ty =:= "f64-vec") of
                                    true -> xa_cg_f64_builtin("f64-vec-ref", xa_builtin_info("f64-vec-ref"), Args, 2, Intail, Ctx, Mod);
                                    false -> case ((Ty =:= "pair") orelse (Ty =:= "list")) of
                                        true -> xa_cg_try_inline_nth_over([I, C], Intail, Ctx, Mod);
                                        false -> xa_cg_fixed2("rt_b_at", Args, Intail, Ctx, Mod)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Specialize polymorphic `(put c k v)` to FBIP in-place updates when uniquely owned, or to type-specific map/vector update helpers.
xa_cg_poly_put(Args, Intail, Ctx, Mod) ->
    Flbl = xa_cg_fbip_put_lbl(xa_cg_unique_expr_base(al_car(Args), Ctx, Mod)),
    case (not (Flbl =:= nil orelse Flbl =:= [])) of
        true -> xa_cg_fixed3(Flbl, Args, Intail, Ctx, Mod);
        false ->
            Ty = xa_expr_type(al_car(Args), Ctx, Mod),
            case (Ty =:= "map") of
                true -> xa_cg_fixed3("rt_b_map_put", Args, Intail, Ctx, Mod);
                false -> case (Ty =:= "i64-vec") of
                    true -> xa_cg_fixed3("rt_b_i64_vec_set", Args, Intail, Ctx, Mod);
                    false -> case (Ty =:= "f64-vec") of
                        true -> xa_cg_fixed3("rt_b_f64_vec_set", Args, Intail, Ctx, Mod);
                        false -> case (Ty =:= "f32-vec") of
                            true -> xa_cg_fixed3("rt_b_f32_vec_set", Args, Intail, Ctx, Mod);
                            false -> case (Ty =:= "i32-vec") of
                                true -> xa_cg_fixed3("rt_b_i32_vec_set", Args, Intail, Ctx, Mod);
                                false -> case (Ty =:= "u8-vec") of
                                    true -> xa_cg_fixed3("rt_b_u8_vec_set", Args, Intail, Ctx, Mod);
                                    false -> case ((Ty =:= "vec") orelse al_truthy(xa_adt_type_p(Ty, Mod)) orelse (is_list(Ty) andalso is_number(xa_typ_struct_nf(Ty, Mod)))) of
                                        true -> xa_cg_fixed3("rt_b_vec_set", Args, Intail, Ctx, Mod);
                                        false -> xa_cg_fixed3("rt_b_put", Args, Intail, Ctx, Mod)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Specialize polymorphic `(str x)` by static type (no-op for strings, direct int/f64/sym/slice converters otherwise).
xa_cg_poly_str(A0, Args, Intail, Ctx, Mod) ->
    Ty = xa_expr_type(A0, Ctx, Mod),
    case (Ty =:= "str") of
        true -> xa_cg_expr(A0, Intail, Ctx, Mod);
        false -> case (Ty =:= 1) of
            true -> xa_cg_fixed1("rt_b_number_to_string", Args, Intail, Ctx, Mod);
            false -> case (Ty =:= "f64") of
                true -> xa_cg_fixed1("rt_b_f64_to_str", Args, Intail, Ctx, Mod);
                false -> case (Ty =:= "sym") of
                    true -> xa_cg_fixed1("rt_b_symbol_to_string", Args, Intail, Ctx, Mod);
                    false -> case (Ty =:= "slice") of
                        true -> xa_cg_fixed1("rt_b_slice_to_string", Args, Intail, Ctx, Mod);
                        false -> xa_cg_fixed1("rt_b_str", Args, Intail, Ctx, Mod)
                    end
                end
            end
        end
    end.

%% Specialize polymorphic `(sym x)` by static type (no-op for symbols, direct string/slice-to-symbol converters otherwise).
xa_cg_poly_sym(A0, Args, Intail, Ctx, Mod) ->
    Ty = xa_expr_type(A0, Ctx, Mod),
    case (Ty =:= "sym") of
        true -> xa_cg_expr(A0, Intail, Ctx, Mod);
        false -> case (Ty =:= "str") of
            true -> xa_cg_fixed1("rt_b_string_to_symbol", Args, Intail, Ctx, Mod);
            false -> case (Ty =:= "slice") of
                true -> xa_cg_fixed1("rt_b_slice_to_symbol", Args, Intail, Ctx, Mod);
                false -> xa_cg_fixed1("rt_b_sym", Args, Intail, Ctx, Mod)
            end
        end
    end.

%% Specialize polymorphic `(int x)` by static type (no-op for fixnums, inline `f64->int`, or string parser).
xa_cg_poly_int(A0, Args, Intail, Ctx, Mod) ->
    Ty = xa_expr_type(A0, Ctx, Mod),
    case (Ty =:= 1) of
        true -> xa_cg_expr(A0, Intail, Ctx, Mod);
        false -> case (Ty =:= "f64") of
            true -> xa_cg_f64_builtin("f64->int", xa_builtin_info("f64->int"), Args, 1, Intail, Ctx, Mod);
            false -> case (Ty =:= "str") of
                true -> xa_cg_fixed1("rt_b_string_to_number", Args, Intail, Ctx, Mod);
                false -> xa_cg_fixed1("rt_b_int", Args, Intail, Ctx, Mod)
            end
        end
    end.

%% Dispatch overloaded numeric operators (`+`, `-`, `*`, `/`, `<`, `>`, `=`) to unboxed `f64` codegen when all arguments are `f64`.
xa_cg_builtin_poly_f64(Hname, Args, Argc, Intail, Ctx, Mod) ->
    case ((Hname =:= "+") andalso (Argc >= 2) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
        true -> xa_cg_f64_arith_fold("f64+", Args, Intail, Ctx, Mod);
        false -> case ((Hname =:= "*") andalso (Argc >= 2) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
            true -> xa_cg_f64_arith_fold("f64*", Args, Intail, Ctx, Mod);
            false -> case ((Hname =:= "-") andalso (Argc >= 3) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
                true -> xa_cg_f64_arith_fold("f64-", Args, Intail, Ctx, Mod);
                false -> case ((Argc =:= 2) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
                    true -> case (Hname =:= "-") of
                        true -> xa_cg_f64_builtin("f64-", xa_builtin_info("f64-"), Args, 2, Intail, Ctx, Mod);
                        false -> case (Hname =:= "/") of
                            true -> xa_cg_f64_builtin("f64/", xa_builtin_info("f64/"), Args, 2, Intail, Ctx, Mod);
                            false -> case (Hname =:= "<") of
                                true -> xa_cg_f64_builtin("f64<", xa_builtin_info("f64<"), Args, 2, Intail, Ctx, Mod);
                                false -> case (Hname =:= ">") of
                                    true -> xa_cg_f64_builtin("f64>", xa_builtin_info("f64>"), Args, 2, Intail, Ctx, Mod);
                                    false -> case (Hname =:= "=") of
                                        true -> xa_cg_f64_builtin("f64=", xa_builtin_info("f64="), Args, 2, Intail, Ctx, Mod);
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Dispatch polymorphic and short-alias builtins (`cat`, `byte`, `sub`, `get`, `has`, `del`, `len`, `at`, `put`, `str`, `sym`, `int`, f64 ops).
xa_cg_builtin_poly(Hname, Args, Argc, Intail, Ctx, Mod) ->
    case (Hname =:= "cat") of
        true -> case (Argc =:= 0) of
            true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_rrip(0, "rt_val_empty_str")))];
            false -> case (Argc =:= 1) of
                true -> xa_cg_cat1(al_car(Args), Intail, Ctx, Mod);
                false -> case (Argc =:= 2) of
                    true -> xa_cg_fixed2("rt_str_append2", Args, Intail, Ctx, Mod);
                    false -> xa_cg_variadic_builtin("rt_b_string_append", Args, Intail, Ctx, Mod)
                end
            end
        end;
        false -> case ((Argc =:= 2) andalso (Hname =:= "byte")) of
            true -> xa_cg_inline_cca_over(Args, Intail, Ctx, Mod);
            false -> case ((Argc =:= 3) andalso (Hname =:= "sub")) of
                true -> xa_cg_fixed3("rt_b_substring", Args, Intail, Ctx, Mod);
                false -> case ((Argc =:= 2) andalso (Hname =:= "get")) of
                    true -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "map")) of
                        true -> xa_cg_inline_map_get_has("rt_b_map_get_raw", Args, Intail, Ctx, Mod);
                        false -> xa_cg_fixed2("rt_b_map_get", Args, Intail, Ctx, Mod)
                    end;
                    false -> case ((Argc =:= 2) andalso (Hname =:= "has")) of
                        true -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "map")) of
                            true -> xa_cg_inline_map_get_has("rt_b_map_has_raw", Args, Intail, Ctx, Mod);
                            false -> xa_cg_fixed2("rt_b_map_has", Args, Intail, Ctx, Mod)
                        end;
                        false -> case ((Argc =:= 2) andalso (Hname =:= "del")) of
                            true -> xa_cg_fixed2("rt_b_map_del", Args, Intail, Ctx, Mod);
                            false -> case ((Argc =:= 1) andalso (Hname =:= "len")) of
                                true -> xa_cg_poly_len(al_car(Args), Args, Intail, Ctx, Mod);
                                false -> case ((Argc =:= 2) andalso (Hname =:= "at")) of
                                    true -> xa_cg_poly_at(Args, Intail, Ctx, Mod);
                                    false -> case ((Argc =:= 3) andalso (Hname =:= "put")) of
                                        true -> xa_cg_poly_put(Args, Intail, Ctx, Mod);
                                        false -> case ((Argc =:= 1) andalso (Hname =:= "str")) of
                                            true -> xa_cg_poly_str(al_car(Args), Args, Intail, Ctx, Mod);
                                            false -> case ((Argc =:= 1) andalso (Hname =:= "sym")) of
                                                true -> xa_cg_poly_sym(al_car(Args), Args, Intail, Ctx, Mod);
                                                false -> case ((Argc =:= 1) andalso (Hname =:= "int")) of
                                                    true -> xa_cg_poly_int(al_car(Args), Args, Intail, Ctx, Mod);
                                                    false -> xa_cg_builtin_poly_f64(Hname, Args, Argc, Intail, Ctx, Mod)
                                                end
                                            end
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

%% Entry point for builtin call codegen: enforce fixed arity (emitting `rt_err_arity` on mismatch) before specialized lowering.
xa_cg_builtin(Hname, Binfo, Args, Intail, Ctx, Mod) ->
    Argc = xa_list_len(Args),
    Barity = al_car(Binfo),
    case (is_number(Barity) andalso (Barity >= 0) andalso (not (Argc =:= Barity))) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, call("rt_err_arity")))];
        false -> xa_cg_builtin_checked(Hname, Binfo, Args, Argc, Intail, Ctx, Mod)
    end.

%% Main builtin codegen dispatcher routing each builtin to its inline fast path, FBIP variant, `f64` path, or fixed/variadic runtime call.
xa_cg_builtin_checked(Hname, Binfo, Args, Argc, Intail, Ctx, Mod) ->
    _ChkArgc = Argc,
    Poly = xa_cg_builtin_poly(Hname, Args, Argc, Intail, Ctx, Mod),
    case al_null((Poly =:= nil orelse Poly =:= [])) of
        true -> Poly;
        false -> case (Hname =:= "list") of
            true -> xa_cg_inline_list(Args, Intail, Ctx, Mod);
            false -> case (Hname =:= "vec") of
                true -> xa_cg_vec(Args, Intail, Ctx, Mod);
                false -> case (Hname =:= "+") of
                    true -> xa_cg_arith_add(Args, Intail, Ctx, Mod);
                    false -> case (Hname =:= "-") of
                        true -> xa_cg_arith_sub(Args, Intail, Ctx, Mod);
                        false -> case (Hname =:= "*") of
                            true -> xa_cg_arith_mul(Args, Intail, Ctx, Mod);
                            false -> case ((Argc =:= 2) andalso (Hname =:= "/")) of
                                true -> xa_cg_arith_divmod(nil, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                false -> case ((Argc =:= 2) andalso (Hname =:= "mod")) of
                                    true -> xa_cg_arith_divmod(true, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                    false -> case ((Hname =:= "string-append") andalso (Argc =:= 0)) of
                                        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_rrip(0, "rt_val_empty_str")))];
                                        false -> case ((Hname =:= "string-append") andalso (Argc =:= 1)) of
                                            true -> xa_cg_cat1(al_car(Args), Intail, Ctx, Mod);
                                            false -> case ((Hname =:= "string-append") andalso (Argc =:= 2)) of
                                                true -> xa_cg_fixed2("rt_str_append2", Args, Intail, Ctx, Mod);
                                                false -> case ((Argc =:= 1) andalso (Hname =:= "car")) of
                                                    true -> xa_cg_inline_carcdr(7, "rt_b_car", al_car(Args), Intail, Ctx, Mod);
                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "cdr")) of
                                                        true -> xa_cg_inline_carcdr(15, "rt_b_cdr", al_car(Args), Intail, Ctx, Mod);
                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "cadr")) of
                                                            true -> xa_cg_inline_carcdr2(15, "rt_b_cdr", 7, "rt_b_car", al_car(Args), Intail, Ctx, Mod);
                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "cddr")) of
                                                                true -> xa_cg_inline_carcdr2(15, "rt_b_cdr", 15, "rt_b_cdr", al_car(Args), Intail, Ctx, Mod);
                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "caar")) of
                                                                    true -> xa_cg_inline_carcdr2(7, "rt_b_car", 7, "rt_b_car", al_car(Args), Intail, Ctx, Mod);
                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "cdar")) of
                                                                        true -> xa_cg_inline_carcdr2(7, "rt_b_car", 15, "rt_b_cdr", al_car(Args), Intail, Ctx, Mod);
                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "null")) of
                                                                            true -> xa_cg_inline_null_on(al_car(Args), Intail, Ctx, Mod);
                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "not")) of
                                                                                true -> xa_cg_inline_null_on(al_car(Args), Intail, Ctx, Mod);
                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "pairp")) of
                                                                                    true -> xa_cg_inline_tagp(1, al_car(Args), Intail, Ctx, Mod);
                                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "symbolp")) of
                                                                                        true -> xa_cg_inline_tagp(3, al_car(Args), Intail, Ctx, Mod);
                                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "stringp")) of
                                                                                            true -> xa_cg_inline_tagp(2, al_car(Args), Intail, Ctx, Mod);
                                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "numberp")) of
                                                                                                true -> xa_cg_inline_nump_on(al_car(Args), Intail, Ctx, Mod);
                                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "functionp")) of
                                                                                                    true -> xa_cg_inline_tagp(4, al_car(Args), Intail, Ctx, Mod);
                                                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "string-length")) of
                                                                                                        true -> xa_cg_inline_strlen_on(al_car(Args), Intail, Ctx, Mod);
                                                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "char-code")) of
                                                                                                            true -> xa_cg_inline_charcode_on(al_car(Args), Intail, Ctx, Mod);
                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "nth")) of
                                                                                                                true -> xa_cg_try_inline_nth_over(Args, Intail, Ctx, Mod);
                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "string-ref")) of
                                                                                                                    true -> xa_cg_inline_sref_over(Args, Intail, Ctx, Mod);
                                                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "cons")) of
                                                                                                                        true -> xa_cg_inline_cons_over(Args, Intail, Ctx, Mod);
                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "eq")) of
                                                                                                                            true -> xa_cg_inline_eq_over(Args, Intail, Ctx, Mod);
                                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "equal")) of
                                                                                                                                true -> xa_cg_inline_equal_over(Args, Intail, Ctx, Mod);
                                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "<")) of
                                                                                                                                    true -> xa_cg_inline_cmp("l", Args, Intail, Ctx, Mod);
                                                                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= ">")) of
                                                                                                                                        true -> xa_cg_inline_cmp("g", Args, Intail, Ctx, Mod);
                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "<=")) of
                                                                                                                                            true -> xa_cg_inline_cmp("le", Args, Intail, Ctx, Mod);
                                                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= ">=")) of
                                                                                                                                                true -> xa_cg_inline_cmp("ge", Args, Intail, Ctx, Mod);
                                                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "=")) of
                                                                                                                                                    true -> xa_cg_inline_cmp("e", Args, Intail, Ctx, Mod);
                                                                                                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "vecp")) of
                                                                                                                                                        true -> xa_cg_inline_tag5p(104, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "mapp")) of
                                                                                                                                                            true -> xa_cg_inline_tag5p(168, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "pidp")) of
                                                                                                                                                                true -> xa_cg_inline_tag5p(72, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "slicep")) of
                                                                                                                                                                    true -> xa_cg_inline_tag5p(200, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "f64p")) of
                                                                                                                                                                        true -> xa_cg_inline_tag5p(216, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "i64-vecp")) of
                                                                                                                                                                            true -> xa_cg_inline_tag5p(136, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "f32-vecp")) of
                                                                                                                                                                                true -> xa_cg_inline_tag5p(88, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "i32-vecp")) of
                                                                                                                                                                                    true -> xa_cg_inline_tag5p(184, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                    false -> case ((Argc =:= 1) andalso ((Hname =:= "u8-vecp") orelse (Hname =:= "f64-vecp"))) of
                                                                                                                                                                                        true -> xa_cg_inline_tag5p(case (Hname =:= "f64-vecp") of
    true -> 56;
    false -> 248
end, al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "vec-len")) of
                                                                                                                                                                                            true -> xa_cg_inline_veclen_on(al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "i64-vec-len")) of
                                                                                                                                                                                                true -> xa_cg_inline_i64veclen_on(al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "f32-vec-len")) of
                                                                                                                                                                                                    true -> xa_cg_inline_pveclen_on("f32-vec", 88, "rt_b_f32_vec_len", al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "i32-vec-len")) of
                                                                                                                                                                                                        true -> xa_cg_inline_pveclen_on("i32-vec", 184, "rt_b_i32_vec_len", al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                        false -> case ((Argc =:= 1) andalso (Hname =:= "u8-vec-len")) of
                                                                                                                                                                                                            true -> xa_cg_inline_pveclen_on("u8-vec", 248, "rt_b_u8_vec_len", al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "map-len")) of
                                                                                                                                                                                                                true -> xa_cg_inline_tag5len(168, "rt_b_map_len", al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "slice-len")) of
                                                                                                                                                                                                                    true -> xa_cg_inline_tag5len_off(200, 19, al_nth(1, Binfo), al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                    false -> case ((Argc =:= 2) andalso ((Hname =:= "vec-ref") orelse (Hname =:= "__xa_par_ref"))) of
                                                                                                                                                                                                                        true -> xa_cg_inline_vecref_over(Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "i64-vec-ref")) of
                                                                                                                                                                                                                            true -> xa_cg_inline_i64vecref_over(Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "i32-vec-ref")) of
                                                                                                                                                                                                                                true -> xa_cg_inline_pvecref_over("i32-vec", 184, true, "rt_b_i32_vec_ref", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "u8-vec-ref")) of
                                                                                                                                                                                                                                    true -> xa_cg_inline_pvecref_over("u8-vec", 248, nil, "rt_b_u8_vec_ref", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "map-get") andalso al_truthy(xa_cmod_o2_p(Mod)) andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "map")) of
                                                                                                                                                                                                                                        true -> xa_cg_inline_map_get_has("rt_b_map_get_raw", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "map-has") andalso al_truthy(xa_cmod_o2_p(Mod)) andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "map")) of
                                                                                                                                                                                                                                            true -> xa_cg_inline_map_get_has("rt_b_map_has_raw", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "slice-ref")) of
                                                                                                                                                                                                                                                true -> xa_cg_inline_sliceref_over(Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "char-code-at")) of
                                                                                                                                                                                                                                                    true -> xa_cg_inline_cca_over(Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                    false -> case ((Argc =:= 3) andalso (Hname =:= "string-eq-at")) of
                                                                                                                                                                                                                                                        true -> xa_cg_fixed3("rt_b_string_eq_at", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "slice-eq")) of
                                                                                                                                                                                                                                                            true -> xa_cg_fixed2("rt_b_slice_eq", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                            false -> case ((Hname =:= "fx+") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                true -> xa_cg_inline_fxaddsub(23, 11, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                false -> case ((Hname =:= "fx-") andalso (Argc =:= 1)) of
                                                                                                                                                                                                                                                                    true -> xa_cg_inline_fxneg_on(al_car(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                    false -> case ((Hname =:= "fx-") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                        true -> xa_cg_inline_fxaddsub(24, 12, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                        false -> case ((Hname =:= "fx*") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                            true -> xa_cg_inline_fxmul_on(al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                            false -> case ((Hname =:= "fx/") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                true -> xa_cg_inline_fxdivmod(nil, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                false -> case ((Hname =:= "fxmod") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                    true -> xa_cg_inline_fxdivmod(true, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                    false -> case ((Hname =:= "fx<") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                        true -> xa_cg_inline_fxcmp("l", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                        false -> case ((Hname =:= "fx>") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                            true -> xa_cg_inline_fxcmp("g", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                            false -> case ((Hname =:= "fx<=") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                true -> xa_cg_inline_fxcmp("le", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                false -> case ((Hname =:= "fx>=") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                    true -> xa_cg_inline_fxcmp("ge", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                    false -> case ((Hname =:= "fx=") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                        true -> xa_cg_inline_fxcmp("e", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                        false -> case ((Hname =:= "fxand") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                            true -> xa_cg_inline_fxbit(26, 31, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                            false -> case ((Hname =:= "fxor") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                                true -> xa_cg_inline_fxbit(25, 32, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                false -> case ((Hname =:= "fxxor") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                                    true -> xa_cg_inline_fxbit(27, 33, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                    false -> case ((Hname =:= "fxshl") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                                        true -> xa_cg_inline_fxshl_on(al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                        false -> case ((Hname =:= "fxshr") andalso (Argc =:= 2)) of
                                                                                                                                                                                                                                                                                                                            true -> xa_cg_inline_fxshr_on(al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                            false -> case ((Argc =:= 2) andalso (Hname =:= "bytes-skip-ws")) of
                                                                                                                                                                                                                                                                                                                                true -> case al_truthy(xa_cmod_o2_p(Mod)) of
                                                                                                                                                                                                                                                                                                                                    true -> xa_cg_inline_bytes_skip_ws_over(Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                    false -> xa_cg_fixed2("rt_b_bytes_skip_ws", Args, Intail, Ctx, Mod)
                                                                                                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                                                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "bytes-u32-at")) of
                                                                                                                                                                                                                                                                                                                                    true -> case al_truthy(xa_cmod_o2_p(Mod)) of
                                                                                                                                                                                                                                                                                                                                        true -> xa_cg_inline_bytes_at_over(4, 0, Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                        false -> xa_cg_fixed2("rt_b_bytes_u32_at", Args, Intail, Ctx, Mod)
                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                    false -> case ((Argc =:= 2) andalso (Hname =:= "bytes-u64-at")) of
                                                                                                                                                                                                                                                                                                                                        true -> case al_truthy(xa_cmod_o2_p(Mod)) of
                                                                                                                                                                                                                                                                                                                                            true -> xa_cg_inline_bytes_at_over(8, 1, Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                            false -> xa_cg_fixed2("rt_b_bytes_u64_at", Args, Intail, Ctx, Mod)
                                                                                                                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hname =:= "bytes-i64-at")) of
                                                                                                                                                                                                                                                                                                                                            true -> case al_truthy(xa_cmod_o2_p(Mod)) of
                                                                                                                                                                                                                                                                                                                                                true -> xa_cg_inline_bytes_at_over(8, 2, Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                false -> xa_cg_fixed2("rt_b_bytes_i64_at", Args, Intail, Ctx, Mod)
                                                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                                                            false -> case ((Argc =:= 3) andalso (Hname =:= "bytes-find-byte")) of
                                                                                                                                                                                                                                                                                                                                                true -> case (al_null(xa_env_has_xmm_p(xa_fnctx_xfcenv(Ctx))) andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "str") andalso al_truthy(xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(al_nth(2, Args), Ctx, Mod))) of
                                                                                                                                                                                                                                                                                                                                                    true -> xa_cg_fixed3("rt_b_bytes_find_byte_raw", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                    false -> xa_cg_fixed3("rt_b_bytes_find_byte", Args, Intail, Ctx, Mod)
                                                                                                                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                                                                                                                false -> case ((Argc =:= 1) andalso (Hname =:= "reverse")) of
                                                                                                                                                                                                                                                                                                                                                    true -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso is_atom(al_car(Args)) andalso al_truthy(xa_unshadowed_builtin_p("reverse", Ctx, Mod)) andalso al_truthy(begin
    Pname = al_str(al_car(Args)),
    case al_truthy(xa_o2_param_rlin_p(xa_fnctx_xfcfn(Ctx), Pname, Mod)) of true -> (xa_env_count_name(Pname, xa_fnctx_xfcenv(Ctx), 0) =:= 1); false -> nil end
end)) of
                                                                                                                                                                                                                                                                                                                                                        true -> xa_cg_fixed1("rt_fbip_reverse", Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                        false -> xa_cg_fixed1("rt_b_reverse", Args, Intail, Ctx, Mod)
                                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                                    false -> case ((Hname =:= "funcall") andalso (Argc >= 1)) of
                                                                                                                                                                                                                                                                                                                                                        true -> xa_cg_indirect_call(al_car(Args), al_cdr(Args), Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                        false -> case (Hname =:= "apply") of
                                                                                                                                                                                                                                                                                                                                                            true -> xa_cg_apply_builtin_over(Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                            false -> case al_truthy(xa_f64_builtin_name_p(Hname)) of
                                                                                                                                                                                                                                                                                                                                                                true -> xa_cg_f64_builtin(Hname, Binfo, Args, Argc, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                                false -> Barity = al_car(Binfo),
                                                                                                                                                                                                                                                                                                                                                                Flbl = al_nth(1, Binfo),
                                                                                                                                                                                                                                                                                                                                                                case (Barity =:= -1) of
                                                                                                                                                                                                                                                                                                                                                                    true -> xa_cg_variadic_builtin(Flbl, Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                                    false -> case (Argc =:= 0) of
                                                                                                                                                                                                                                                                                                                                                                        true -> xa_cg_fixed0(Flbl, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                                        false -> case (Argc =:= 1) of
                                                                                                                                                                                                                                                                                                                                                                            true -> xa_cg_fixed1(Flbl, Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                                            false -> case (Argc =:= 2) of
                                                                                                                                                                                                                                                                                                                                                                                true -> xa_cg_fixed2(Flbl, Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                                                false -> case (Argc =:= 4) of
                                                                                                                                                                                                                                                                                                                                                                                    true -> xa_cg_fixed4(Flbl, Args, Intail, Ctx, Mod);
                                                                                                                                                                                                                                                                                                                                                                                    false -> Fblbl = xa_cg_fbip_3arg_lbl(Hname, Args, Ctx, Mod),
                                                                                                                                                                                                                                                                                                                                                                                    xa_cg_fixed3(case (Fblbl =:= nil orelse Fblbl =:= []) of
    true -> Flbl;
    false -> Fblbl
end, Args, Intail, Ctx, Mod)
                                                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Emit an inline HAMT root-level symbol-key probe for `-O2` `map-get`/`map-has` with cold-path fallbacks for collisions/non-symbols.
xa_cg_inline_map_get_has(Rawlbl, Args, Intail, Ctx, Mod) ->
    Isget = (Rawlbl =:= "rt_b_map_get_raw"),
    Symlbl = case al_truthy(Isget) of
        true -> "rt_b_map_get_sym_raw";
        false -> "rt_b_map_has_sym_raw"
    end,
    Issym = (xa_expr_type(al_nth(1, Args), Ctx, Mod) =:= "sym"),
    Pr = xa_cg_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
    Ctx1 = al_car(Pr),
    Lp1 = xa_cmod_label(".Lme", al_cdr(Pr)),
    Lempty = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lms", al_cdr(Lp1)),
    Lslows = al_car(Lp2),
    Lp3 = xa_cmod_label(".Lmd", al_cdr(Lp2)),
    Ldone = al_car(Lp3),
    Lp4 = case al_truthy(Issym) of
        true -> [nil | al_cdr(Lp3)];
        false -> xa_cmod_label(".Lma", al_cdr(Lp3))
    end,
    Lslowa = al_car(Lp4),
    M0 = xa_emit(al_cdr(Lp4), mov_rm(8, 7, 11)),
    M1 = xa_emit(M0, cmp_ri(8, 7)),
    M2 = xa_emit(M1, jcc("e", Lempty)),
    M3 = case al_truthy(Issym) of
        true -> M2;
        false -> xa_emit(M2, mov_rr(10, 6), and_ri(10, 7), cmp_ri(10, 3), jcc("ne", Lslowa))
    end,
    M4 = xa_emit(M3, mov_rm(9, 6, 13)),
    M5 = xa_emit(M4, mov_rm(11, 8, 3)),
    M6 = xa_emit(M5, mov_ri(10, 4294967296)),
    M7 = xa_emit(M6, test_rr(11, 10)),
    M8 = xa_emit(M7, jcc("ne", Lslows)),
    M9 = xa_emit(M8, mov_rr(1, 9)),
    M10 = xa_emit(M9, and_ri(1, 31)),
    M11 = xa_emit(M10, mov_ri(2, 1)),
    M12 = xa_emit(M11, shl_rcl(2)),
    M13 = xa_emit(M12, test_rr(11, 2)),
    M14 = xa_emit(M13, jcc("e", Lempty)),
    M15 = xa_emit(M14, sub_ri(2, 1)),
    M16 = xa_emit(M15, and_rr(2, 11)),
    M17 = xa_emit(M16, popcnt_rr(2, 2)),
    M18 = xa_emit(M17, lea_rm(0, 8, 11)),
    M19 = xa_emit(M18, mov_rx64(2, 0, 2)),
    M20 = xa_emit(M19, mov_rr(0, 2)),
    M21 = xa_emit(M20, and_ri(0, 7)),
    M22 = xa_emit(M21, cmp_ri(0, 1)),
    M23 = xa_emit(M22, jcc("ne", Lslows)),
    M24 = xa_emit(M23, mov_rm(0, 2, 7)),
    M25 = xa_emit(M24, cmp_rr(0, 6)),
    M26 = xa_emit(M25, jcc("ne", Lempty)),
    M27 = case al_truthy(Isget) of
        true -> xa_emit(M26, mov_rm(0, 2, 15));
        false -> xa_emit(M26, mov_rrip(0, "rt_val_t"))
    end,
    M28 = xa_emit(M27, label(Ldone)),
    Mc1 = xa_cmod_emit_cold([0, Lempty], M28),
    Mc2 = xa_cmod_emit_cold([4, 0, 7], Mc1),
    Mc3 = xa_cmod_emit_cold([7, Ldone], Mc2),
    Mc4 = xa_cmod_emit_cold([0, Lslows], Mc3),
    Mc5 = xa_cmod_emit_cold([9, Symlbl], Mc4),
    Mc6 = xa_cmod_emit_cold([7, Ldone], Mc5),
    Mc7 = case al_truthy(Issym) of
        true -> Mc6;
        false ->
            _Th1 = Mc6,
            _Th2 = xa_cmod_emit_cold([0, Lslowa], _Th1),
            _Th3 = xa_cmod_emit_cold([9, Rawlbl], _Th2),
            xa_cmod_emit_cold([7, Ldone], _Th3)
    end,
    [Ctx1 | xa_finish_tail(Intail, Ctx1, Mc7)].

%% Emit inline `vec-len`: constant-fold raw structs, load raw length directly on proven boxed vectors, skip tag-5 on `"vec"`, or check tag-5 subtag 104.
xa_cg_inline_veclen_on(Arg, Intail, Ctx, Mod) ->
    Vt = xa_expr_type(Arg, Ctx, Mod),
    Nf = case is_list(Vt) of
        true -> xa_typ_struct_nf(Vt, Mod);
        false -> nil
    end,
    case (is_number(Nf) andalso al_truthy(xa_raw_struct_p(Vt, Mod)) andalso al_truthy(xa_atom_in_p(Arg, Ctx))) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_cg_int((Nf + 1), Mod))];
        false ->
            Isvec = case xa_boxed_vec_type_p(Vt, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_bce_bvec_p(Arg, Ctx, Mod) end,
            case al_truthy(Isvec) of
                true ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    [Ctx1 | xa_emit(xa_emit(al_cdr(R1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1))];
                false -> xa_cg_inline_tag5len(104, "rt_b_vec_len", Arg, Intail, Ctx, Mod)
            end
    end.

%% Emit inline `i64-vec-len` (direct length load when statically proven `i64-vec`, else tag-5 subtag 136 guard).
xa_cg_inline_i64veclen_on(Arg, Intail, Ctx, Mod) ->
    Vt = xa_expr_type(Arg, Ctx, Mod),
    case (Vt =:= "i64-vec") of
        true ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            [Ctx1 | xa_emit(xa_emit(al_cdr(R1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1))];
        false -> xa_cg_inline_tag5len(136, "rt_b_i64_vec_len", Arg, Intail, Ctx, Mod)
    end.

%% Emit a runtime tag-5 + subtag-136 (`i64-vec`) check jumping to `lslow` unless already statically proven.
xa_cg_i64vec_tag5_chk(Isi64v, Reg, Lslow, Mod) ->
    case al_truthy(Isi64v) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, Reg, -5), test_ri(1, 7), jcc("ne", Lslow), mov_rm(1, Reg, -5), and_ri(1, 248), cmp_ri(1, 136), jcc("ne", Lslow))
    end.

%% Emit inline length load for packed numeric vectors (`f32-vec`, `i32-vec`, `u8-vec`), skipping the tag check when statically typed.
xa_cg_inline_pveclen_on(Ty, Sub, Slowlbl, Arg, Intail, Ctx, Mod) ->
    Vt = xa_expr_type(Arg, Ctx, Mod),
    case (Vt =:= Ty) of
        true ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            [Ctx1 | xa_emit(xa_emit(al_cdr(R1), mov_rm(0, 0, 3)), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1))];
        false -> xa_cg_inline_tag5len(Sub, Slowlbl, Arg, Intail, Ctx, Mod)
    end.

%% Emit a runtime tag-5 + packed-vector subtag guard jumping to `lslow` unless statically proven.
xa_cg_pvec_tag5_chk(Ispv, Sub, Reg, Lslow, Mod) ->
    case al_truthy(Ispv) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, Reg, -5), test_ri(1, 7), jcc("ne", Lslow), mov_rm(1, Reg, -5), and_ri(1, 248), cmp_ri(1, Sub), jcc("ne", Lslow))
    end.

%% Emit `-O2` zero-call inline `i32-vec-ref` / `u8-vec-ref` load for proven typed vector and fixnum index, handling negative wraparound in a cold stub.
xa_cg_inline_pvecref_body_o2(Isi32, Vreg, Ireg, Inb, Intail, Ctx, Mod) ->
    case al_truthy(Inb) of
        true ->
            [Ctx | xa_emit(Mod, mov_rr(1, Ireg), sar_ri(1, 3), lea_rm(2, Vreg, 11), xa_cmod_emit([case al_truthy(Isi32) of
    true -> 120;
    false -> 40
end, 0, 2, 1]), shl_ri(0, 3), xa_finish_tail(Intail, Ctx))];
        false ->
            Lp1 = xa_cmod_label(".Ln", Mod),
            Lneg = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ll", al_cdr(Lp1)),
            Lload = al_car(Lp2),
            [Ctx | xa_emit(al_cdr(Lp2), mov_rr(1, Ireg), sar_ri(1, 3), mov_rm(2, Vreg, 3), cmp_rr(1, 2), jcc("ae", Lneg), label(Lload), lea_rm(2, Vreg, 11), xa_cmod_emit([case al_truthy(Isi32) of
    true -> 120;
    false -> 40
end, 0, 2, 1]), shl_ri(0, 3), xa_cmod_emit_cold([0, Lneg]), xa_cmod_emit_cold([10, 1, 0]), xa_cmod_emit_cold([5, "ge", "rt_prim_oob"]), xa_cmod_emit_cold([23, 1, 2]), xa_cmod_emit_cold([10, 1, 0]), xa_cmod_emit_cold([5, "l", "rt_prim_oob"]), xa_cmod_emit_cold([7, Lload]), xa_finish_tail(Intail, Ctx))]
    end.

%% Emit inline `i32-vec-ref` / `u8-vec-ref` indexed element load, eliding tag and bounds checks when proven by static types and BCE.
xa_cg_inline_pvecref_over(Ty, Sub, Isi32, Slowlbl, Args, Intail, Ctx, Mod) ->
    Vexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Vt = xa_expr_type(Vexpr, Ctx, Mod),
    Ispv = (Vt =:= Ty),
    Ifix = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
    Inb = xa_bce_inbounds_p(Vexpr, Iexpr, Ctx, Mod),
    case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(Ispv) andalso al_truthy(Ifix)) of
        true ->
            Rv = xa_cg_reg_atom(Vexpr, Ctx),
            Ri = xa_cg_reg_atom(Iexpr, Ctx),
            case ((not (Rv =:= nil orelse Rv =:= [])) andalso (not (Ri =:= nil orelse Ri =:= []))) of
                true -> xa_cg_inline_pvecref_body_o2(Isi32, Rv, Ri, Inb, Intail, Ctx, Mod);
                false -> case ((not (Rv =:= nil orelse Rv =:= [])) andalso al_truthy(xa_atom_in_p(Iexpr, Ctx))) of
                    true -> xa_cg_inline_pvecref_body_o2(Isi32, Rv, 0, Inb, Intail, Ctx, xa_emit_atom_into(Iexpr, 0, Ctx, Mod));
                    false -> case ((not (Rv =:= nil orelse Rv =:= [])) andalso al_truthy(xa_cg_callee_saved_p(Rv))) of
                        true -> Saved = xa_fnctx_xfcslot(Ctx),
                        R1 = xa_cg_expr(Iexpr, nil, Ctx, Mod),
                        Ctx1 = xa_ctx_restore_car(Saved, R1),
                        xa_cg_inline_pvecref_body_o2(Isi32, Rv, 0, Inb, Intail, Ctx1, al_cdr(R1));
                        false -> Pr = xa_cg_pair_args(Vexpr, Iexpr, Ctx, Mod),
                        xa_cg_inline_pvecref_body_o2(Isi32, 7, 6, Inb, Intail, al_car(Pr), al_cdr(Pr))
                    end
                end
            end;
        false ->
            Pr_1 = xa_cg_pair_args(Vexpr, Iexpr, Ctx, Mod),
            Ctx1_1 = al_car(Pr_1),
            case (al_truthy(Ispv) andalso al_truthy(Ifix) andalso al_truthy(Inb)) of
                true ->
                    [Ctx1_1 | xa_emit(xa_emit(al_cdr(Pr_1), mov_rr(1, 6)), sar_ri(1, 3), lea_rm(2, 7, 11), xa_cmod_emit([case al_truthy(Isi32) of
    true -> 120;
    false -> 40
end, 0, 2, 1]), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1_1))];
                false ->
                    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr_1)),
                    Lslow = al_car(Lp1),
                    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
                    Ldone = al_car(Lp2),
                    M7 = xa_cg_pvec_tag5_chk(Ispv, Sub, 7, Lslow, al_cdr(Lp2)),
                    M8 = xa_cg_vecref_idx_tag(Ifix, Lslow, M7),
                    M9 = xa_emit(M8, mov_rr(1, 6)),
                    M10 = xa_emit(M9, sar_ri(1, 3)),
                    [Ctx1_1 | xa_emit(case al_truthy(Inb) of
    true -> M10;
    false -> xa_emit(M10, mov_rm(2, 7, 3), cmp_rr(1, 2), jcc("ae", Lslow))
end, lea_rm(2, 7, 11), xa_cmod_emit([case al_truthy(Isi32) of
    true -> 120;
    false -> 40
end, 0, 2, 1]), shl_ri(0, 3), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1_1))]
            end
    end.

%% Emit `-O2` typed `i64-vec` load with zero-call cold negative-index wraparound and either BigInt boxing or direct `rt_err_not_num` trap (`fxonly`).
xa_cg_inline_i64vecref_body_o2(Vreg, Ireg, Inb, Fxonly, Intail, Ctx, Mod) ->
    case al_truthy(Inb) of
        true ->
            M0 = xa_emit(Mod, lea_rm(2, Vreg, 11), add_rr(2, Ireg), mov_rm(0, 2, 0)),
            case al_truthy(Fxonly) of
                true -> [Ctx | xa_emit(M0, imul_rri(0, 0, 8), jcc("o", "rt_err_not_num"), xa_finish_tail(Intail, Ctx))];
                false ->
                    Lp = xa_cmod_label(".Ld", M0),
                    Ldone = al_car(Lp),
                    [Ctx | xa_emit(al_cdr(Lp), xa_cg_raw_i64_box_rax(Ldone), xa_finish_tail(Intail, Ctx))]
            end;
        false ->
            M0_1 = case (Ireg =:= 6) of
                true -> Mod;
                false -> xa_emit(Mod, mov_rr(6, Ireg))
            end,
            Lp1 = xa_cmod_label(".Ln", M0_1),
            Lneg = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ll", al_cdr(Lp1)),
            Lload = al_car(Lp2),
            M1 = xa_emit(al_cdr(Lp2), mov_rm(1, Vreg, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", Lneg), label(Lload), lea_rm(2, Vreg, 11), add_rr(2, 6), mov_rm(0, 2, 0)),
            M2 = case al_truthy(Fxonly) of
                true -> xa_emit(M1, imul_rri(0, 0, 8), jcc("o", "rt_err_not_num"));
                false ->
                    Lp3 = xa_cmod_label(".Ld", M1),
                    Ldone_1 = al_car(Lp3),
                    xa_cg_raw_i64_box_rax(Ldone_1, al_cdr(Lp3))
            end,
            [Ctx | xa_emit(M2, xa_cmod_emit_cold([0, Lneg]), xa_cmod_emit_cold([10, 6, 0]), xa_cmod_emit_cold([5, "ge", "rt_prim_oob"]), xa_cmod_emit_cold([23, 6, 1]), xa_cmod_emit_cold([10, 6, 0]), xa_cmod_emit_cold([5, "l", "rt_prim_oob"]), xa_cmod_emit_cold([7, Lload]), xa_finish_tail(Intail, Ctx))]
    end.

%% Emit an `-O2` typed `i64-vec` element load that traps directly to `rt_err_not_num` on 61-bit fixnum overflow for fixnum-only consumers.
xa_cg_inline_i64vecref_fx_over(Args, Intail, Ctx, Mod) ->
    Vexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Inb = xa_bce_inbounds_p(Vexpr, Iexpr, Ctx, Mod),
    Rv = xa_cg_reg_atom(Vexpr, Ctx),
    Ri = xa_cg_reg_atom(Iexpr, Ctx),
    case ((not (Rv =:= nil orelse Rv =:= [])) andalso (not (Ri =:= nil orelse Ri =:= []))) of
        true -> xa_cg_inline_i64vecref_body_o2(Rv, Ri, Inb, true, Intail, Ctx, Mod);
        false -> case ((not (Rv =:= nil orelse Rv =:= [])) andalso al_truthy(xa_atom_in_p(Iexpr, Ctx))) of
            true -> xa_cg_inline_i64vecref_body_o2(Rv, 6, Inb, true, Intail, Ctx, xa_emit_atom_into(Iexpr, 6, Ctx, Mod));
            false -> case ((not (Rv =:= nil orelse Rv =:= [])) andalso al_truthy(xa_cg_callee_saved_p(Rv))) of
                true -> Saved = xa_fnctx_xfcslot(Ctx),
                R1 = xa_cg_expr(Iexpr, nil, Ctx, Mod),
                Ctx1 = xa_ctx_restore_car(Saved, R1),
                xa_cg_inline_i64vecref_body_o2(Rv, 0, Inb, true, Intail, Ctx1, al_cdr(R1));
                false -> Pr = xa_cg_pair_args(Vexpr, Iexpr, Ctx, Mod),
                xa_cg_inline_i64vecref_body_o2(7, 6, Inb, true, Intail, al_car(Pr), al_cdr(Pr))
            end
        end
    end.

%% Emits a checked packed i64 load, boxing it on fixnum overflow and eliding bounds checks when proven.
xa_cg_inline_i64vecref_over(Args, Intail, Ctx, Mod) ->
    Vexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Vt = xa_expr_type(Vexpr, Ctx, Mod),
    Isi64v = (Vt =:= "i64-vec"),
    Ifix = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
    Inb = xa_bce_inbounds_p(Vexpr, Iexpr, Ctx, Mod),
    case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(Isi64v) andalso al_truthy(Ifix)) of
        true ->
            Rv = xa_cg_reg_atom(Vexpr, Ctx),
            Ri = xa_cg_reg_atom(Iexpr, Ctx),
            case ((not (Rv =:= nil orelse Rv =:= [])) andalso (not (Ri =:= nil orelse Ri =:= []))) of
                true -> xa_cg_inline_i64vecref_body_o2(Rv, Ri, Inb, nil, Intail, Ctx, Mod);
                false -> case ((not (Rv =:= nil orelse Rv =:= [])) andalso al_truthy(xa_atom_in_p(Iexpr, Ctx))) of
                    true -> xa_cg_inline_i64vecref_body_o2(Rv, 6, Inb, nil, Intail, Ctx, xa_emit_atom_into(Iexpr, 6, Ctx, Mod));
                    false -> case ((not (Rv =:= nil orelse Rv =:= [])) andalso al_truthy(xa_cg_callee_saved_p(Rv))) of
                        true -> Saved = xa_fnctx_xfcslot(Ctx),
                        R1 = xa_cg_expr(Iexpr, nil, Ctx, Mod),
                        Ctx1 = xa_ctx_restore_car(Saved, R1),
                        xa_cg_inline_i64vecref_body_o2(Rv, 0, Inb, nil, Intail, Ctx1, al_cdr(R1));
                        false -> Pr = xa_cg_pair_args(Vexpr, Iexpr, Ctx, Mod),
                        xa_cg_inline_i64vecref_body_o2(7, 6, Inb, nil, Intail, al_car(Pr), al_cdr(Pr))
                    end
                end
            end;
        false ->
            Pr_1 = xa_cg_pair_args(Vexpr, Iexpr, Ctx, Mod),
            Ctx1_1 = al_car(Pr_1),
            Lp = xa_cmod_label(".Ld", al_cdr(Pr_1)),
            Ldone = al_car(Lp),
            case (al_truthy(Isi64v) andalso al_truthy(Ifix) andalso al_truthy(Inb)) of
                true -> [Ctx1_1 | xa_emit(xa_emit(al_cdr(Lp), lea_rm(2, 7, 11)), add_rr(2, 6), mov_rm(0, 2, 0), xa_cg_raw_i64_box_rax(Ldone), xa_finish_tail(Intail, Ctx1_1))];
                false ->
                    Lp1 = xa_cmod_label(".Ls", al_cdr(Lp)),
                    Lslow = al_car(Lp1),
                    M7 = xa_cg_i64vec_tag5_chk(Isi64v, 7, Lslow, al_cdr(Lp1)),
                    M8 = xa_cg_vecref_idx_tag(Ifix, Lslow, M7),
                    [Ctx1_1 | xa_emit(case al_truthy(Inb) of
    true -> M8;
    false -> xa_emit(M8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", Lslow))
end, lea_rm(2, 7, 11), add_rr(2, 6), mov_rm(0, 2, 0), xa_cg_raw_i64_box_rax(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, "rt_b_i64_vec_ref"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1_1))]
            end
    end.

%% Worklist verifier proving an integer subexpression compiles call-free without clobbering live XMM scratch registers.
xa_f64_safe_fixexpr_loop(Wl, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            Expr = al_car(Wl),
            Rem = al_cdr(Wl),
            case is_number(Expr) of
                true -> case al_truthy(xa_fixnum_fits(Expr)) of
                    true -> xa_f64_safe_fixexpr_loop(Rem, Ctx, Mod);
                    false -> nil
                end;
                false -> case is_atom(Expr) of
                    true -> Vname = al_str(Expr),
                    case (al_null(al_null(xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx)))) andalso (xa_lex_lookup(Vname, xa_fnctx_xfcfix(Ctx)) =:= 1)) of
                        true -> xa_f64_safe_fixexpr_loop(Rem, Ctx, Mod);
                        false -> nil
                    end;
                    false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                        true -> nil;
                        false -> Hd = al_car(Expr),
                        case al_null(is_atom(Hd)) of
                            true -> nil;
                            false ->
                                Hname = al_str(Hd),
                                case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
                                    true -> nil;
                                    false ->
                                        Args = al_cdr(Expr),
                                        Argc = xa_list_len(Args),
                                        case ((Argc =:= 1) andalso (Hname =:= "fx-")) of
                                            true -> xa_f64_safe_fixexpr_loop([al_car(Args) | Rem], Ctx, Mod);
                                            false -> case ((Argc =:= 2) andalso ((Hname =:= "fx+") orelse (Hname =:= "fx-") orelse (Hname =:= "fx*") orelse (Hname =:= "fxand") orelse (Hname =:= "fxor") orelse (Hname =:= "fxxor") orelse (Hname =:= "fxshl") orelse (Hname =:= "fxshr"))) of
                                                true -> xa_f64_safe_fixexpr_loop([al_car(Args) | [al_nth(1, Args) | Rem]], Ctx, Mod);
                                                false -> case ((Argc =:= 1) andalso (Hname =:= "string-length")) of
                                                    true -> S = al_car(Args),
                                                    case (is_atom(S) andalso al_null(al_null(xa_lex_lookup(al_str(S), xa_fnctx_xfcenv(Ctx)))) andalso (xa_expr_type(S, Ctx, Mod) =:= "str")) of
                                                        true -> xa_f64_safe_fixexpr_loop(Rem, Ctx, Mod);
                                                        false -> nil
                                                    end;
                                                    false -> case ((Argc =:= 1) andalso (Hname =:= "vec-len")) of
                                                        true -> V = al_car(Args),
                                                        case (is_atom(V) andalso al_null(al_null(xa_lex_lookup(al_str(V), xa_fnctx_xfcenv(Ctx)))) andalso al_truthy(xa_boxed_vec_type_p(xa_expr_type(V, Ctx, Mod), Mod))) of
                                                            true -> xa_f64_safe_fixexpr_loop(Rem, Ctx, Mod);
                                                            false -> nil
                                                        end;
                                                        false -> case ((Argc =:= 1) andalso ((Hname =:= "i64-vec-len") orelse (Hname =:= "f32-vec-len") orelse (Hname =:= "i32-vec-len") orelse (Hname =:= "u8-vec-len"))) of
                                                            true -> V_1 = al_car(Args),
                                                            Want = case (Hname =:= "i64-vec-len") of
                                                                true -> "i64-vec";
                                                                false -> case (Hname =:= "f32-vec-len") of
                                                                    true -> "f32-vec";
                                                                    false -> case (Hname =:= "i32-vec-len") of
                                                                        true -> "i32-vec";
                                                                        false -> "u8-vec"
                                                                    end
                                                                end
                                                            end,
                                                            case (is_atom(V_1) andalso al_null(al_null(xa_lex_lookup(al_str(V_1), xa_fnctx_xfcenv(Ctx)))) andalso (xa_expr_type(V_1, Ctx, Mod) =:= Want)) of
                                                                true -> xa_f64_safe_fixexpr_loop(Rem, Ctx, Mod);
                                                                false -> nil
                                                            end;
                                                            false -> case ((Argc =:= 1) andalso (Hname =:= "len")) of
                                                                true -> X = al_car(Args),
                                                                case (is_atom(X) andalso al_null(al_null(xa_lex_lookup(al_str(X), xa_fnctx_xfcenv(Ctx)))) andalso al_truthy(begin
    Xt = xa_expr_type(X, Ctx, Mod),
    case (Xt =:= "str") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (Xt =:= "i64-vec") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case (Xt =:= "f32-vec") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case (Xt =:= "i32-vec") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case (Xt =:= "u8-vec") of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> xa_boxed_vec_type_p(Xt, Mod) end end end end end
end)) of
                                                                    true -> xa_f64_safe_fixexpr_loop(Rem, Ctx, Mod);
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

%% Check whether an integer expression (for `(f64 n)` or `f64-vec-ref` index) can run safely inside an unboxed XMM expression tree.
xa_f64_safe_fixexpr_p(Expr, Ctx, Mod) ->
    xa_f64_safe_fixexpr_loop([Expr], Ctx, Mod).

%% Check whether `(vec-ref v ci)` reads a valid field from a statically typed local raw all-`f64` struct.
xa_f64_struct_vecref_p(V, Ci, Ctx, Mod) ->
    case (is_atom(V) andalso al_null(al_null(xa_lex_lookup(al_str(V), xa_fnctx_xfcenv(Ctx)))) andalso is_number(Ci) andalso (Ci >= 1)) of
        true ->
            Vt = xa_expr_type(V, Ctx, Mod),
            case (is_list(Vt) andalso al_truthy(xa_raw_f64_struct_p(Vt, Mod))) of
                true ->
                    Nf = xa_typ_struct_nf(Vt, Mod),
                    (is_number(Nf) andalso (Ci =< Nf));
                false -> nil
            end;
        false -> nil
    end.

%% Recognize 1-argument user struct field getter functions so unboxed `f64` codegen can load their field directly into XMM.
xa_f64_struct_acc_idx(Hname, Args, Ctx, Mod) ->
    case ((not (xa_list_len(Args) =:= 1)) orelse al_null(al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx)))) orelse al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(Mod), Hname))) of
        true -> nil;
        false ->
            Frec = xa_sb_get_val(Hname, xa_cmod_xcmfuns(Mod)),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> nil;
                false ->
                    Ps = al_nth(2, Frec),
                    Bd = al_nth(3, Frec),
                    case ((is_list(Ps) andalso Ps =/= []) andalso al_null(al_cdr(Ps)) andalso (is_list(Bd) andalso Bd =/= []) andalso al_null(al_cdr(Bd))) of
                        true ->
                            B0 = al_car(Bd),
                            case ((is_list(B0) andalso B0 =/= []) andalso is_atom(al_car(B0)) andalso (xa_list_len(al_cdr(B0)) =:= 2)) of
                                true ->
                                    Bh = al_str(al_car(B0)),
                                    Ba0 = al_nth(1, B0),
                                    Ba1 = al_nth(2, B0),
                                    case (((Bh =:= "__xa_raw_f64_ref") orelse (((Bh =:= "vec-ref") orelse (Bh =:= "at")) andalso (not (Bh =:= al_str(al_car(Ps)))) andalso al_null(xa_sb_has_p(Bh, xa_cmod_xcmfuns(Mod))))) andalso is_atom(Ba0) andalso (al_str(Ba0) =:= al_str(al_car(Ps))) andalso al_truthy(xa_f64_struct_vecref_p(al_car(Args), Ba1, Ctx, Mod))) of
                                        true ->
                                            case ((Bh =:= "__xa_raw_f64_ref") orelse al_truthy(xa_raw_f64_struct_p(xa_expr_type(al_car(Args), Ctx, Mod), Mod))) of
                                                true -> [raw | Ba1];
                                                false -> [boxed | Ba1]
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Determine whether a builtin/arithmetic operation can execute directly in XMM registers within the 8-register scratch depth limit.
xa_f64_unboxable_op_p(Hname, Args, Argc, Ctx, Mod, Depth) ->
    case (Depth > 7) of
        true -> nil;
        false -> case ((Argc =:= 1) andalso (Hname =:= "f64sqrt")) of
            true -> xa_f64_unboxable_p(al_car(Args), Ctx, Mod, Depth);
            false -> case ((Argc =:= 1) andalso (Hname =:= "quote") andalso is_float(al_car(Args))) of
                true -> true;
                false -> case ((Argc =:= 1) andalso (Hname =:= "f64")) of
                    true -> xa_f64_safe_fixexpr_p(al_car(Args), Ctx, Mod);
                    false -> case ((Argc =:= 2) andalso (Hname =:= "__xa_raw_f64_ref")) of
                        true -> S = al_car(Args),
                        Ci = al_nth(1, Args),
                        case (is_atom(S) andalso al_null(al_null(xa_lex_lookup(al_str(S), xa_fnctx_xfcenv(Ctx)))) andalso is_number(Ci) andalso (Ci >= 1) andalso (Ci =< 6)) of
                            true ->
                                St = xa_expr_type(S, Ctx, Mod),
                                case al_truthy(xa_raw_f64_struct_p(St, Mod)) of
                                    true ->
                                        Nf = xa_typ_struct_nf(St, Mod),
                                        (is_number(Nf) andalso (Ci =< Nf));
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> case (((Argc =:= 2) andalso (Hname =:= "f64-vec-ref")) orelse ((Argc =:= 2) andalso (Hname =:= "at") andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "f64-vec"))) of
                            true -> V = al_car(Args),
                            case is_atom(V) of true -> case al_null(al_null(xa_lex_lookup(al_str(V), xa_fnctx_xfcenv(Ctx)))) of true -> case (xa_expr_type(V, Ctx, Mod) =:= "f64-vec") of true -> xa_f64_safe_fixexpr_p(al_nth(1, Args), Ctx, Mod); false -> nil end; false -> nil end; false -> nil end;
                            false -> case ((Argc =:= 2) andalso ((Hname =:= "vec-ref") orelse (Hname =:= "at"))) of
                                true -> xa_f64_struct_vecref_p(al_car(Args), al_nth(1, Args), Ctx, Mod);
                                false -> case ((Argc >= 3) andalso ((Hname =:= "+") orelse (Hname =:= "*")) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
                                    true -> Folded = xa_f64_left_fold(case (Hname =:= "+") of
    true -> 'f64+';
    false -> 'f64*'
end, al_car(Args), al_cdr(Args)),
                                    xa_f64_unboxable_p(Folded, Ctx, Mod, Depth);
                                    false -> case ((Argc =:= 2) andalso ((Hname =:= "f64+") orelse (Hname =:= "f64-") orelse (Hname =:= "f64*") orelse (Hname =:= "f64/") orelse (((Hname =:= "+") orelse (Hname =:= "-") orelse (Hname =:= "*") orelse (Hname =:= "/")) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))))) of
                                        true -> case (Depth >= 7) of
                                            true -> nil;
                                            false -> case al_truthy(xa_f64_unboxable_p(al_car(Args), Ctx, Mod, Depth)) of true -> xa_f64_unboxable_p(al_nth(1, Args), Ctx, Mod, (Depth + 1)); false -> nil end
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

%% Determine whether an expression (local, struct getter, `$f64` ABI call, or `f64` op tree) can be evaluated unboxed into an XMM register.
xa_f64_unboxable_p(Expr, Ctx, Mod, Depth) ->
    case (Depth > 7) of
        true -> nil;
        false -> case is_atom(Expr) of
            true -> Vname = al_str(Expr),
            (al_null(al_null(xa_lex_lookup(Vname, xa_fnctx_xfcenv(Ctx)))) andalso (xa_lex_lookup(Vname, xa_fnctx_xfcfix(Ctx)) =:= "f64"));
            false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> nil;
                false -> Hd = al_car(Expr),
                case al_null(is_atom(Hd)) of
                    true -> nil;
                    false ->
                        Hname = al_str(Hd),
                        Args = al_cdr(Expr),
                        case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
                            true ->
                                case al_pairp(xa_f64_struct_acc_idx(Hname, Args, Ctx, Mod)) of
                                    true -> true;
                                    false -> case al_truthy(xa_cmod_o2_p(Mod)) of true -> case al_null(xa_fnctx_xfcleaf(Ctx)) of true -> case al_null(xa_cmod_xcmprof(Mod)) of true -> case al_null(xa_cmod_sandbox_p(Mod)) of true -> case al_null(xa_trace_active_p(Mod)) of true -> case al_null(xa_lex_lookup(Hname, xa_fnctx_xfcenv(Ctx))) of true -> case (not (Hname =:= xa_fnctx_xfcfn(Ctx))) of true -> case al_truthy(xa_o2_fn_f64abi_p(Hname, Mod)) of true -> xa_f64abi_call_args_unbox_ok_p(xa_typ_fn_params(Hname, Mod), Args, Ctx, Mod, (Depth + 1)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end
                                end;
                            false -> xa_f64_unboxable_op_p(Hname, Args, xa_list_len(Args), Ctx, Mod, Depth)
                        end
                end
            end
        end
    end.

%% Return the 0-based parameter index of a variable name in the current function's parameter list.
xa_pnames_find_idx(Pname, Pnames, Idx) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> nil;
        false -> case (al_car(Pnames) =:= Pname) of
            true -> Idx;
            false -> xa_pnames_find_idx(Pname, al_cdr(Pnames), (Idx + 1))
        end
    end.

%% Count how many times a variable name is bound in the lexical environment (to detect shadowing).
xa_env_count_name(Vname, Env, Cnt) ->
    case (Env =:= nil orelse Env =:= []) of
        true -> Cnt;
        false -> case (al_car(al_car(Env)) =:= Vname) of
            true -> xa_env_count_name(Vname, al_cdr(Env), (Cnt + 1));
            false -> xa_env_count_name(Vname, al_cdr(Env), Cnt)
        end
    end.

%% Prove a local symbol refers directly to an unshadowed, immutable parameter whose entry guard already verified its raw struct tag/size.
xa_verified_raw_struct_param_p(S, Sub, Ci, Ctx, Mod) ->
    case (al_null(is_atom(S)) orelse al_null(is_number(Ci)) orelse (Ci < 1)) of
        true -> nil;
        false ->
            Fn = xa_fnctx_xfcfn(Ctx),
            case (al_len(Fn) =:= 0) of
                true -> nil;
                false ->
                    Sname = al_str(S),
                    case ((not al_null(xa_avl_get(Sname, xa_fnctx_xfcmut(Ctx)))) orelse (not al_null(xa_avl_get(Sname, xa_fnctx_xfcboxed(Ctx))))) of
                        true -> nil;
                        false -> case (not (xa_env_count_name(Sname, xa_fnctx_xfcenv(Ctx), 0) =:= 1)) of
                            true -> nil;
                            false -> Pidx = xa_pnames_find_idx(Sname, xa_fnctx_xfcparams(Ctx), 0),
                            case (Pidx =:= nil orelse Pidx =:= []) of
                                true -> nil;
                                false ->
                                    Parloc = al_nth(Pidx, xa_fnctx_xfcparlocs(Ctx)),
                                    Curloc = xa_lex_lookup(Sname, xa_fnctx_xfcenv(Ctx)),
                                    case ((Curloc =:= nil orelse Curloc =:= []) orelse (not al_truthy(xa_loc_eq_p(Curloc, Parloc)))) of
                                        true -> nil;
                                        false ->
                                            Pt = al_nth(Pidx, xa_typ_fn_params(Fn, Mod)),
                                            Isok = case (Sub =:= 120) of
                                                true -> xa_raw_f64_struct_p(Pt, Mod);
                                                false -> xa_raw_i64_struct_p(Pt, Mod)
                                            end,
                                            case ((Isok =:= nil orelse Isok =:= []) orelse (not (xa_lex_lookup(Sname, xa_fnctx_xfcfix(Ctx)) =:= Pt))) of
                                                true -> nil;
                                                false ->
                                                    Nf = xa_typ_struct_nf(Pt, Mod),
                                                    case (is_number(Nf) andalso (Ci =< Nf)) of
                                                        true -> Curloc;
                                                        false -> nil
                                                    end
                                            end
                                    end
                            end
                        end
                    end
            end
    end.

%% Emit a direct field load (and boxing) from an entry-verified raw `f64` or `i64` struct parameter without re-checking header tags.
xa_cg_raw_verified_ref(Vloc, Sub, Ci, Intail, Ctx, Mod) ->
    Isreg = ((al_car(Vloc) =:= 0) andalso (al_nth(2, Vloc) =:= 0)),
    Fastreg = case al_truthy(Isreg) of
        true -> al_nth(1, Vloc);
        false -> 0
    end,
    M0 = case al_truthy(Isreg) of
        true -> Mod;
        false -> xa_emit_read_var(Vloc, 0, Mod)
    end,
    Off = (11 + ((Ci - 1) * 8)),
    case (Sub =:= 120) of
        true -> [Ctx | xa_emit(M0, movsd_xm(0, Fastreg, Off), fun xa_cg_f64_box_xmm0/1, xa_finish_tail(Intail, Ctx))];
        false ->
            Lp = xa_cmod_label(".Ld", M0),
            Ldone = al_car(Lp),
            _Th1 = xa_emit(al_cdr(Lp), mov_rm(0, Fastreg, Off)),
            _Th2 = xa_cg_raw_i64_box_rax(Ldone, _Th1),
            _Th3 = xa_finish_tail(Intail, Ctx, _Th2),
            [Ctx | _Th3]
    end.

%% Load an unboxed `f64` struct field directly into `dstxmm`, skipping header checks on verified params and emitting cold fallback otherwise.
xa_cg_f64_load_raw_field(S, Ci, Dstxmm, Ctx, Mod) ->
    Vloc = xa_verified_raw_struct_param_p(S, 120, Ci, Ctx, Mod),
    case al_null((Vloc =:= nil orelse Vloc =:= [])) of
        true ->
            Isreg = ((al_car(Vloc) =:= 0) andalso (al_nth(2, Vloc) =:= 0)),
            Fastreg = case al_truthy(Isreg) of
                true -> al_nth(1, Vloc);
                false -> 0
            end,
            M0 = case al_truthy(Isreg) of
                true -> Mod;
                false -> xa_emit_read_var(Vloc, 0, Mod)
            end,
            Off = (11 + ((Ci - 1) * 8)),
            [Ctx | xa_emit(M0, movsd_xm(Dstxmm, Fastreg, Off))];
        false ->
            Loc = xa_lex_lookup(al_str(S), xa_fnctx_xfcenv(Ctx)),
            Isreg_1 = ((al_car(Loc) =:= 0) andalso (al_nth(2, Loc) =:= 0)),
            Fastreg_1 = case al_truthy(Isreg_1) of
                true -> al_nth(1, Loc);
                false -> 0
            end,
            M0_1 = case al_truthy(Isreg_1) of
                true -> Mod;
                false -> xa_emit_read_var(Loc, 0, Mod)
            end,
            Lp1 = xa_cmod_label(".Lrf", M0_1),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Lrd", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            [Ctx | xa_emit(xa_emit(al_cdr(Lp2), lea_rm(1, Fastreg_1, -5)), test_ri(1, 7), jcc("ne", Lslow), mov_rm(1, Fastreg_1, -5), mov_rr(2, 1), and_ri(1, 248), cmp_ri(1, 120), jcc("ne", Lslow), shr_ri(2, 8), cmp_ri(2, (16 + (Ci * 8))), jcc("b", Lslow), movsd_xm(Dstxmm, Fastreg_1, (11 + ((Ci - 1) * 8))), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, Fastreg_1]), xa_cmod_emit_cold([4, 6, (Ci * 8)]), xa_cmod_emit_cold([9, "rt_b_vec_ref"]), xa_cmod_emit_cold([14, 1, 0, -5]), xa_cmod_emit_cold([13, 1, 7]), xa_cmod_emit_cold([5, "ne", "rt_err_type"]), xa_cmod_emit_cold([2, 1, 0, -5]), xa_cmod_emit_cold([31, 1, 248]), xa_cmod_emit_cold([10, 1, 216]), xa_cmod_emit_cold([5, "ne", "rt_err_type"]), xa_cmod_emit_cold([2, 0, 0, 3]), xa_cmod_emit_cold([79, Dstxmm, 0]), xa_cmod_emit_cold([7, Ldone]))]
    end.

%% Emit SSE2/XMM instructions for unboxed `f64` operations (`+`/`-`/`*`/`/`/`sqrt`, struct/vec loads, `f64` casts, and `$f64` ABI calls).
xa_cg_f64_unboxed_op(Hname, Args, Dstxmm, Ctx, Mod) ->
    AccCi = case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
        true -> xa_f64_struct_acc_idx(Hname, Args, Ctx, Mod);
        false -> nil
    end,
    case (is_list(AccCi) andalso AccCi =/= []) of
        true -> case (al_car(AccCi) =:= raw) of
            true -> xa_cg_f64_load_raw_field(al_car(Args), al_cdr(AccCi), Dstxmm, Ctx, Mod);
            false -> [Ctx | xa_emit(Mod, xa_emit_atom_into(al_car(Args), 0, Ctx), mov_rm(0, 0, (11 + (al_cdr(AccCi) * 8))), mov_rm(0, 0, 3), movq_xr(Dstxmm, 0))]
        end;
        false -> case (al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) andalso al_truthy(xa_o2_fn_f64abi_p(Hname, Mod))) of
            true -> Frec = xa_sb_get_val(Hname, xa_cmod_xcmfuns(Mod)),
            Flbl = xa_fn_lbl_of(al_car(Frec), Hname, Mod),
            xa_cg_f64abi_call_emit(Flbl, xa_typ_fn_params(Hname, Mod), Args, Dstxmm, Dstxmm, nil, nil, Ctx, Mod);
            false -> case (Hname =:= "__xa_raw_f64_ref") of
                true -> xa_cg_f64_load_raw_field(al_car(Args), al_nth(1, Args), Dstxmm, Ctx, Mod);
                false -> case ((Hname =:= "quote") andalso is_float(al_car(Args))) of
                    true -> _Th1 = Mod,
                    _Th2 = xa_cg_quote_into(al_car(Args), 0, _Th1),
                    _Th3 = xa_cmod_emit([2, 0, 0, 3], _Th2),
                    _Th4 = xa_cmod_emit([79, Dstxmm, 0], _Th3),
                    [Ctx | _Th4];
                    false -> case (Hname =:= "f64") of
                        true -> A0 = al_car(Args),
                        case (is_number(A0) andalso al_truthy(xa_fixnum_fits(A0))) of
                            true ->
                                M1 = xa_emit(Mod, mov_ri(0, A0)),
                                [Ctx | xa_emit(M1, cvtsi2sd_xr(Dstxmm, 0))];
                            false ->
                                Saved = xa_fnctx_xfcslot(Ctx),
                                R1 = xa_cg_expr(A0, nil, Ctx, Mod),
                                Ctx1 = xa_ctx_restore_car(Saved, R1),
                                M1_1 = xa_emit(al_cdr(R1), sar_ri(0, 3)),
                                [Ctx1 | xa_emit(M1_1, cvtsi2sd_xr(Dstxmm, 0))]
                        end;
                        false -> case ((Hname =:= "f64-vec-ref") orelse ((Hname =:= "at") andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "f64-vec"))) of
                            true -> xa_cg_f64_vecref_unboxed(al_car(Args), al_nth(1, Args), Dstxmm, Ctx, Mod);
                            false -> case ((Hname =:= "vec-ref") orelse (Hname =:= "at")) of
                                true -> Ci = al_nth(1, Args),
                                case al_truthy(xa_raw_f64_struct_p(xa_expr_type(al_car(Args), Ctx, Mod), Mod)) of
                                    true -> xa_cg_f64_load_raw_field(al_car(Args), Ci, Dstxmm, Ctx, Mod);
                                    false -> [Ctx | xa_emit(Mod, xa_emit_atom_into(al_car(Args), 0, Ctx), mov_rm(0, 0, (11 + (Ci * 8))), mov_rm(0, 0, 3), movq_xr(Dstxmm, 0))]
                                end;
                                false -> case ((xa_list_len(Args) >= 3) andalso ((Hname =:= "+") orelse (Hname =:= "*"))) of
                                    true -> Folded = xa_f64_left_fold(case (Hname =:= "+") of
    true -> 'f64+';
    false -> 'f64*'
end, al_car(Args), al_cdr(Args)),
                                    xa_cg_f64_unboxed(Folded, Dstxmm, Ctx, Mod);
                                    false -> case (Hname =:= "f64sqrt") of
                                        true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                                        R1_1 = xa_cg_f64_unboxed(al_car(Args), Dstxmm, Ctx, Mod),
                                        Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                                        [Ctx1_1 | xa_emit(al_cdr(R1_1), sqrtsd_xx(Dstxmm, Dstxmm))];
                                        false -> Sseop = case ((Hname =:= "f64+") orelse (Hname =:= "+")) of
                                            true -> 86;
                                            false -> case ((Hname =:= "f64-") orelse (Hname =:= "-")) of
                                                true -> 87;
                                                false -> case ((Hname =:= "f64*") orelse (Hname =:= "*")) of
                                                    true -> 88;
                                                    false -> 89
                                                end
                                            end
                                        end,
                                        Saved_2 = xa_fnctx_xfcslot(Ctx),
                                        R1_2 = xa_cg_f64_unboxed(al_car(Args), Dstxmm, Ctx, Mod),
                                        Ctx1_2 = xa_ctx_restore_car(Saved_2, R1_2),
                                        R2 = xa_cg_f64_unboxed(al_nth(1, Args), (Dstxmm + 1), Ctx1_2, al_cdr(R1_2)),
                                        Ctx2 = xa_ctx_restore_car(Saved_2, R2),
                                        [Ctx2 | xa_cmod_emit([Sseop, Dstxmm, (Dstxmm + 1)], al_cdr(R2))]
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Evaluate an unboxable `f64` expression into `dstxmm`, reading unboxed XMM locals, unboxing boxed locals, or dispatching ops.
xa_cg_f64_unboxed(Expr, Dstxmm, Ctx, Mod) ->
    case is_atom(Expr) of
        true ->
            Loc = xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)),
            case (al_car(Loc) =:= 3) of
                true -> [Ctx | xa_emit(Mod, movsd_xx(Dstxmm, al_nth(1, Loc)))];
                false -> case ((al_car(Loc) =:= 0) andalso (al_nth(2, Loc) =:= 0)) of
                    true -> M1 = xa_emit(Mod, mov_rm(0, al_nth(1, Loc), 3)),
                    [Ctx | xa_emit(M1, movq_xr(Dstxmm, 0))];
                    false -> [Ctx | xa_emit(Mod, xa_emit_read_var(Loc, 0), mov_rm(0, 0, 3), movq_xr(Dstxmm, 0))]
                end
            end;
        false -> xa_cg_f64_unboxed_op(al_str(al_car(Expr)), al_cdr(Expr), Dstxmm, Ctx, Mod)
    end.

%% Emit an unboxed `f64-vec-ref` directly into `dstxmm` with BCE bounds-check elision and negative-index support.
xa_cg_f64_vecref_unboxed(V, I, Dstxmm, Ctx, Mod) ->
    Inb = xa_bce_inbounds_p(V, I, Ctx, Mod),
    case (is_number(I) andalso (I >= 0) andalso (I =< 268435455)) of
        true ->
            M0 = xa_emit_atom_into(V, 0, Ctx, Mod),
            [Ctx | xa_emit(case al_truthy(Inb) of
    true -> M0;
    false -> xa_emit(M0, mov_rm(1, 0, 3), cmp_ri(1, I), jcc("be", "rt_prim_oob"))
end, mov_rm(0, 0, (11 + (I * 8))), movq_xr(Dstxmm, 0))];
        false ->
            Pr = xa_cg_pair_args(V, I, Ctx, Mod),
            M3 = case al_truthy(Inb) of
                true -> al_cdr(Pr);
                false ->
                    M1 = xa_emit(al_cdr(Pr), mov_rm(1, 7, 3), shl_ri(1, 3)),
                    Lp = xa_cmod_label(".Lfvp", M1),
                    Lpos = al_car(Lp),
                    xa_emit(xa_emit(al_cdr(Lp), cmp_ri(6, 0)), jcc("ge", Lpos), add_rr(6, 1), label(Lpos), cmp_rr(6, 1), jcc("ae", "rt_prim_oob"))
            end,
            M4 = xa_emit(M3, lea_rm(2, 7, 11)),
            M5 = xa_emit(M4, add_rr(2, 6)),
            M6 = xa_emit(M5, mov_rm(0, 2, 0)),
            [al_car(Pr) | xa_emit(M6, movq_xr(Dstxmm, 0))]
    end.

%% Allocate a 16-byte tagged `f64` box (header 4312, tag 5) in the nursery from `xmm0` with a cold `rt_f64_box_slow` fallback.
xa_cg_f64_box_xmm0(Mod) ->
    Lp1 = xa_cmod_label(".Lfbs", Mod),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lfbd", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    xa_emit(xa_emit(al_cdr(Lp2), mov_rr(0, 12)), add_ri(0, 16), cmp_rr(0, 13), jcc("a", Lslow), mov_ri(1, 4312), mov_mr(12, 0, 1), movq_rx(1, 0), mov_mr(12, 8, 1), lea_rm(0, 12, 5), add_ri(12, 16), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, "rt_f64_box_slow"]), xa_cmod_emit_cold([7, Ldone])).

%% Recognize explicit `f64*` arithmetic, conversion, vector-ref, and comparison builtin names.
xa_f64_builtin_name_p(Hname) ->
    ((Hname =:= "f64+") orelse (Hname =:= "f64-") orelse (Hname =:= "f64*") orelse (Hname =:= "f64/") orelse (Hname =:= "f64sqrt") orelse (Hname =:= "f64") orelse (Hname =:= "f64-vec-ref") orelse (Hname =:= "f64->int") orelse (Hname =:= "f64<") orelse (Hname =:= "f64>") orelse (Hname =:= "f64=")).

%% Emit unboxed `ucomisd` comparisons materializing `t`/`nil` in rax while preserving IEEE-754 NaN-false semantics.
xa_cg_f64_cmp_val(Hname, E1, E2, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_f64_unboxed(E1, 0, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    R2 = xa_cg_f64_unboxed(E2, 1, Ctx1, al_cdr(R1)),
    Ctx2 = xa_ctx_restore_car(Saved, R2),
    M0 = al_cdr(R2),
    case (Hname =:= "f64<") of
        true -> M1 = xa_emit(M0, ucomisd_xx(1, 0)),
        [Ctx2 | xa_finish_tail(Intail, Ctx2, xa_emit_bool_cmov("a", M1))];
        false -> case (Hname =:= "f64>") of
            true -> M1_1 = xa_emit(M0, ucomisd_xx(0, 1)),
            [Ctx2 | xa_finish_tail(Intail, Ctx2, xa_emit_bool_cmov("a", M1_1))];
            false -> Lp = xa_cmod_label(".Lfev", M0),
            Ldone = al_car(Lp),
            [Ctx2 | xa_emit(xa_emit(al_cdr(Lp), ucomisd_xx(0, 1)), mov_ri(0, 7), jcc("b", Ldone), mov_rrip(1, "rt_val_t"), cmovcc("e", 0, 1), label(Ldone), xa_finish_tail(Intail, Ctx2))]
        end
    end.

%% Compile `f64` builtins using unboxed XMM evaluation + boxing whenever operands unbox, else falling back to runtime helpers.
xa_cg_f64_builtin(Hname, Binfo, Args, Argc, Intail, Ctx, Mod) ->
    Barity = al_car(Binfo),
    case (is_number(Barity) andalso (Barity >= 0) andalso (not (Argc =:= Barity))) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, call("rt_err_arity")))];
        false -> case ((Argc =:= 1) andalso (Hname =:= "f64->int")) of
            true -> case al_truthy(xa_f64_unboxable_p(al_car(Args), Ctx, Mod, 0)) of
                true ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_f64_unboxed(al_car(Args), 0, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    M1 = xa_emit(al_cdr(R1), call("rt_f64_xmm0_to_int")),
                    [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)];
                false -> xa_cg_fixed1(al_nth(1, Binfo), Args, Intail, Ctx, Mod)
            end;
            false -> case ((Argc =:= 2) andalso ((Hname =:= "f64<") orelse (Hname =:= "f64>") orelse (Hname =:= "f64="))) of
                true -> case (al_truthy(xa_f64_unboxable_p(al_car(Args), Ctx, Mod, 0)) andalso al_truthy(xa_f64_unboxable_p(al_nth(1, Args), Ctx, Mod, 1))) of
                    true -> xa_cg_f64_cmp_val(Hname, al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                    false -> xa_cg_fixed2(al_nth(1, Binfo), Args, Intail, Ctx, Mod)
                end;
                false -> case al_truthy(xa_f64_unboxable_op_p(Hname, Args, Argc, Ctx, Mod, 0)) of
                    true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                    R1_1 = xa_cg_f64_unboxed([al_sym(Hname) | Args], 0, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                    M1_1 = xa_cg_f64_box_xmm0(al_cdr(R1_1)),
                    [Ctx1_1 | xa_finish_tail(Intail, Ctx1_1, M1_1)];
                    false -> case (Argc =:= 1) of
                        true -> xa_cg_fixed1(al_nth(1, Binfo), Args, Intail, Ctx, Mod);
                        false -> xa_cg_fixed2(al_nth(1, Binfo), Args, Intail, Ctx, Mod)
                    end
                end
            end
        end
    end.

%% Flatten prefix arguments and trailing `(list ...)` elements from an `apply` call into a direct argument list.
xa_cg_apply_spread_args(Args, Acc) ->
    case al_null(al_cdr(Args)) of
        true -> xa_append_fast(lists:reverse(Acc), al_cdr(al_car(Args)));
        false -> xa_cg_apply_spread_args(al_cdr(Args), [al_car(Args) | Acc])
    end.

%% True when `(apply fn p... (list ...))` targets an unshadowed known user function with matching spread arity.
xa_cg_apply_direct_fn_p(Args, Ctx, Mod) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_truthy(xa_proper_list_p(Args)) andalso is_atom(al_car(Args)) andalso (not al_null(al_car(Args))) andalso (not (al_car(Args) =:= true))) of
        true ->
            Fnm = al_str(al_car(Args)),
            L = al_car(lists:reverse(Args)),
            case (not al_truthy(xa_bi_alias_p(Fnm))) of true -> case al_null(xa_lex_lookup(Fnm, xa_fnctx_xfcenv(Ctx))) of true -> case (is_list(L) andalso L =/= []) of true -> case al_truthy(xa_proper_list_p(L)) of true -> case is_atom(al_car(L)) of true -> case (al_str(al_car(L)) =:= "list") of true -> case al_truthy(xa_unshadowed_builtin_p("list", Ctx, Mod)) of true -> begin
                Frec = xa_sb_get_val(Fnm, xa_cmod_xcmfuns(Mod)),
                ((not (Frec =:= nil orelse Frec =:= [])) andalso (xa_list_len(xa_cg_apply_spread_args(al_cdr(Args), nil)) =:= al_nth(1, Frec)))
            end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end;
        false -> nil
    end.

%% Compile `(apply fn arg ... list)`, lowering known-fn `(list ...)` tail calls directly and using `xa-cg-apply-tail` for O(1) tail calls.
xa_cg_apply_builtin_over(Args, Intail, Ctx, Mod) ->
    case ((Intail =:= true) andalso al_truthy(xa_cg_apply_direct_fn_p(Args, Ctx, Mod))) of
        true ->
            Fnm = al_str(al_car(Args)),
            Frec = xa_sb_get_val(Fnm, xa_cmod_xcmfuns(Mod)),
            Sargs = xa_cg_apply_spread_args(al_cdr(Args), nil),
            xa_cg_defun_call(Fnm, Frec, Sargs, Intail, Ctx, Mod);
        false ->
            Argc = xa_list_len(Args),
            Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(Argc, Ctx),
            Base = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Topsl = ((Base + Argc) - 1),
            Ev = xa_cg_eval_args_rev_slots(Args, Topsl, Ctx1, Mod),
            Ctx2 = xa_ctx_restore_car(Saved, Ev),
            M0 = xa_clear_mv_if2(Intail, al_cdr(Ev)),
            M1 = xa_emit(M0, mov_ri(7, Argc)),
            M2 = xa_emit(M1, lea_rm(6, 5, xa_slot_off(Topsl))),
            Tg = xa_cg_tail_guard_code(xa_cmod_retguard(M2), xa_cg_scalar_return_p(Ctx2, M2)),
            case ((Intail =:= true) andalso (Argc >= 2) andalso (not (Tg =:= unsupported)) andalso al_null(xa_cmod_xcmprof(M2)) andalso al_null(xa_fnctx_xfcleaf(Ctx2))) of
                true -> xa_cg_apply_tail(Argc, Topsl, Tg, Ctx2, M2);
                false ->
                    M3 = xa_emit(M2, call("rt_b_apply")),
                    case (Intail =:= 2) of
                        true -> [Ctx2 | M3];
                        false -> [Ctx2 | xa_finish_tail(Intail, Ctx2, M3)]
                    end
            end
    end.

%% Tail-position apply: rt_apply_tp stages a fixed-arity closure call into the argument registers (r10 = closure);
%% the frame is then torn down and entered with a jump (or via rt_tail_guard when a return-type guard or
%% single-value truncation applies), keeping tail apply O(1) stack. Anything declined falls back to rt_b_apply.
xa_cg_apply_tail(Argc, Topsl, Tg, Ctx, Mod) ->
    Lp = xa_cmod_label(".Lap_fb_", Mod),
    Lfb = al_car(Lp),
    Lp2 = xa_cmod_label(".Lap_mv_", al_cdr(Lp)),
    Lmv = al_car(Lp2),
    M1 = xa_emit(xa_emit(al_cdr(Lp2), call("rt_apply_tp")), cmp_ri(0, 0), jcc("e", Lfb), mov_rm(11, 10, 4), mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5)),
    M2 = case (Tg =:= nil orelse Tg =:= []) of
        true -> xa_emit(M1, jmp_r(11));
        false -> xa_emit(M1, mov_ri(0, Tg), jmp("rt_tail_guard"))
    end,
    M3 = xa_emit(M2, label(Lfb), mov_ri(7, Argc), lea_rm(6, 5, xa_slot_off(Topsl)), call("rt_b_apply")),
    M4 = case (Tg =:= nil orelse Tg =:= []) of
        true -> xa_emit(M3, mov_rgs(9, 224), cmp_rr(9, 4), jcc("ne", Lmv), lea_rm(9, 5, 16), mov_gsr(224, 9), label(Lmv));
        false -> M3
    end,
    [Ctx | xa_finish_tail(true, Ctx, M4)].

%% Emit a 0-argument runtime helper call and finalize tail position.
xa_cg_fixed0(Flbl, Intail, Ctx, Mod) ->
    M1 = xa_emit(Mod, call(Flbl)),
    [Ctx | xa_finish_tail(Intail, Ctx, M1)].

%% Emit a 1-argument runtime helper call (staging arg in `rdi`), using the atomic fast path when applicable.
xa_cg_fixed1(Flbl, Args, Intail, Ctx, Mod) ->
    Arg0 = al_car(Args),
    case al_truthy(xa_atom_p(Arg0)) of
        true -> xa_cg_fixed1_atom(Flbl, Arg0, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg0, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            [Ctx1 | xa_emit(xa_emit(al_cdr(R1), mov_rr(7, 0)), call(Flbl), xa_finish_tail(Intail, Ctx1))]
    end.

%% Fast path loading an atomic single argument directly into `rdi` before calling a runtime helper.
xa_cg_fixed1_atom(Flbl, Arg0, Intail, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, xa_emit_atom_into(Arg0, 7, Ctx), call(Flbl), xa_finish_tail(Intail, Ctx))].

%% Emit a 2-argument runtime helper call with operands evaluated into `rdi` and `rsi`.
xa_cg_fixed2(Flbl, Args, Intail, Ctx, Mod) ->
    Pr = xa_cg_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
    M1 = xa_emit(al_cdr(Pr), call(Flbl)),
    [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M1)].

%% Check whether an atomic expression is pure, non-mutable, and guaranteed not to trap as an unbound global.
xa_cg_atom_pure_local_p(Expr, Ctx) ->
    case ((Expr =:= nil orelse Expr =:= []) orelse is_number(Expr) orelse is_list(Expr)) of
        true -> true;
        false -> case is_atom(Expr) of
            true -> Sname = al_str(Expr),
            (al_null(al_null(xa_lex_lookup(Sname, xa_fnctx_xfcenv(Ctx)))) andalso al_null(xa_avl_get(Sname, xa_fnctx_xfcmut(Ctx))) andalso al_null(xa_avl_get(Sname, xa_fnctx_xfcboxed(Ctx))));
            false -> case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso (al_str(al_car(Expr)) =:= "quote")) of
                true -> true;
                false -> nil
            end
        end
    end.

%% Evaluate 3 arguments into `rdi` (7), `rsi` (6), `rdx` (2), avoiding stack spills when `a3` or both `(a1, a2)` are pure atoms.
xa_cg_load3_args(A1, A2, A3, Ctx, Mod) ->
    case al_truthy(xa_atom_in_p(A3, Ctx)) of
        true -> Pr = xa_cg_pair_args(A1, A2, Ctx, Mod),
        M1 = xa_emit_atom_into(A3, 2, al_car(Pr), al_cdr(Pr)),
        [al_car(Pr) | M1];
        false -> case (al_truthy(xa_atom_in_p(A1, Ctx)) andalso al_truthy(xa_cg_atom_pure_local_p(A1, Ctx)) andalso al_truthy(xa_atom_in_p(A2, Ctx)) andalso al_truthy(xa_cg_atom_pure_local_p(A2, Ctx))) of
            true -> Saved = xa_fnctx_xfcslot(Ctx),
            R3 = xa_cg_expr(A3, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R3),
            _Th1 = xa_emit(al_cdr(R3), mov_rr(2, 0)),
            _Th2 = xa_emit_atom_into(A1, 7, Ctx1, _Th1),
            _Th3 = xa_emit_atom_into(A2, 6, Ctx1, _Th2),
            [Ctx1 | _Th3];
            false -> Saved_1 = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(2, Ctx),
            S0 = al_car(Sp),
            S1 = (S0 + 1),
            Ctx1_1 = al_cdr(Sp),
            R1 = xa_cg_expr(A1, nil, Ctx1_1, Mod),
            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1_1), R1),
            M1_1 = xa_emit(al_cdr(R1), mov_mr(5, xa_slot_off(S0), 0)),
            R2 = xa_cg_expr(A2, nil, Ctx2, M1_1),
            Ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1_1), R2),
            M2 = xa_emit(al_cdr(R2), mov_mr(5, xa_slot_off(S1), 0)),
            R3_1 = xa_cg_expr(A3, nil, Ctx3, M2),
            Ctx4 = xa_ctx_restore_car(Saved_1, R3_1),
            [Ctx4 | xa_emit(xa_emit(al_cdr(R3_1), mov_rr(2, 0)), mov_rm(7, 5, xa_slot_off(S0)), mov_rm(6, 5, xa_slot_off(S1)))]
        end
    end.

%% Emit an `-O2` inline nursery fast path for FBIP `i64-vec-set` / `put`, falling back to cold `rt_fbip_i64_vec_set` when tenured/OOB/negative.
xa_cg_inline_fbip_i64vecset(A1, A2, A3, Intail, Ctx, Mod) ->
    Isi64v = (xa_expr_type(A1, Ctx, Mod) =:= "i64-vec"),
    Ifix = xa_expr_fixnum_p(A2, Ctx, Mod),
    Vfix = xa_expr_fixnum_p(A3, Ctx, Mod),
    Inb = xa_bce_inbounds_p(A1, A2, Ctx, Mod),
    Pr = xa_cg_load3_args(A1, A2, A3, Ctx, Mod),
    Ctx1 = al_car(Pr),
    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    M1 = xa_cg_i64vec_tag5_chk(Isi64v, 7, Lslow, al_cdr(Lp2)),
    M2 = case al_truthy(Ifix) of
        true -> M1;
        false -> xa_emit(M1, test_ri(6, 7), jcc("ne", Lslow))
    end,
    M3 = case al_truthy(Vfix) of
        true -> M2;
        false -> xa_emit(M2, test_ri(2, 7), jcc("ne", Lslow))
    end,
    M4 = xa_emit(M3, mov_rgs(10, 320), cmp_ri(10, 2), jcc("e", Lslow), mov_rgs(10, 16), mov_rgs(11, 65488), cmp_rr(10, 11), cmovcc("b", 10, 11), lea_rm(11, 7, -5), cmp_rr(11, 10), jcc("b", Lslow), mov_rgs(10, 24), cmp_rr(11, 10), jcc("ae", Lslow)),
    M5 = case al_truthy(Inb) of
        true -> M4;
        false -> xa_emit(M4, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", Lslow))
    end,
    [Ctx1 | xa_emit(M5, lea_rm(1, 7, 11), add_rr(1, 6), mov_rr(0, 2), sar_ri(0, 3), mov_mr(1, 0, 0), mov_rr(0, 7), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, "rt_fbip_i64_vec_set"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))].

%% Emit a 3-argument runtime helper call (`rdi`, `rsi`, `rdx`), specializing `-O2` FBIP `i64-vec-set` inline and avoiding unnecessary spills.
xa_cg_fixed3(Flbl, Args, Intail, Ctx, Mod) ->
    A1 = al_car(Args),
    A2 = al_nth(1, Args),
    A3 = al_nth(2, Args),
    case (al_truthy(xa_cmod_o2_p(Mod)) andalso (Flbl =:= "rt_fbip_i64_vec_set") andalso al_null(xa_fnctx_xfcleaf(Ctx))) of
        true -> xa_cg_inline_fbip_i64vecset(A1, A2, A3, Intail, Ctx, Mod);
        false ->
            Pr = xa_cg_load3_args(A1, A2, A3, Ctx, Mod),
            M1 = xa_emit(al_cdr(Pr), call(Flbl)),
            [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M1)]
    end.

%% Emit a 4-argument runtime helper call (`rdi`, `rsi`, `rdx`, `rcx`), spilling earlier args when args 3-4 are non-atomic.
xa_cg_fixed4(Flbl, Args, Intail, Ctx, Mod) ->
    A1 = al_car(Args),
    A2 = al_nth(1, Args),
    A3 = al_nth(2, Args),
    A4 = al_nth(3, Args),
    case (al_truthy(xa_atom_in_p(A3, Ctx)) andalso al_truthy(xa_atom_in_p(A4, Ctx))) of
        true -> xa_cg_fixed4_atoms(Flbl, A1, A2, A3, A4, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(3, Ctx),
            S0 = al_car(Sp),
            S1 = (S0 + 1),
            S2 = (S0 + 2),
            Ctx1 = al_cdr(Sp),
            R1 = xa_cg_expr(A1, nil, Ctx1, Mod),
            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), R1),
            M1 = xa_emit(al_cdr(R1), mov_mr(5, xa_slot_off(S0), 0)),
            R2 = xa_cg_expr(A2, nil, Ctx2, M1),
            Ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), R2),
            M2 = xa_emit(al_cdr(R2), mov_mr(5, xa_slot_off(S1), 0)),
            R3 = xa_cg_expr(A3, nil, Ctx3, M2),
            Ctx4 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), R3),
            M3 = xa_emit(al_cdr(R3), mov_mr(5, xa_slot_off(S2), 0)),
            R4 = xa_cg_expr(A4, nil, Ctx4, M3),
            Ctx5 = xa_ctx_restore_car(Saved, R4),
            [Ctx5 | xa_emit(xa_emit(al_cdr(R4), mov_rr(1, 0)), mov_rm(7, 5, xa_slot_off(S0)), mov_rm(6, 5, xa_slot_off(S1)), mov_rm(2, 5, xa_slot_off(S2)), call(Flbl), xa_finish_tail(Intail, Ctx5))]
    end.

%% Fast path for 4-argument runtime calls when arguments 3 and 4 are atomic.
xa_cg_fixed4_atoms(Flbl, A1, A2, A3, A4, Intail, Ctx, Mod) ->
    Pr = xa_cg_pair_args(A1, A2, Ctx, Mod),
    Ctx1 = al_car(Pr),
    _Th1 = Pr,
    _Th2 = al_cdr(_Th1),
    _Th3 = xa_emit_atom_into(A3, 2, Ctx1, _Th2),
    _Th4 = xa_emit_atom_into(A4, 1, Ctx1, _Th3),
    _Th5 = xa_cmod_emit([9, Flbl], _Th4),
    _Th6 = xa_finish_tail(Intail, Ctx1, _Th5),
    [Ctx1 | _Th6].

%% Emit a variadic runtime builtin call passing argc in `rdi` and a pointer to reverse-order spilled args in `rsi`.
xa_cg_variadic_builtin(Flbl, Args, Intail, Ctx, Mod) ->
    Argc = xa_list_len(Args),
    case (Argc =:= 0) of
        true -> xa_cg_variadic0(Flbl, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(Argc, Ctx),
            Base = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Topsl = ((Base + Argc) - 1),
            Ev = xa_cg_eval_args_rev_slots(Args, Topsl, Ctx1, Mod),
            Ctx2 = xa_ctx_restore_car(Saved, Ev),
            [Ctx2 | xa_emit(xa_emit(al_cdr(Ev), mov_ri(7, Argc)), lea_rm(6, 5, xa_slot_off(Topsl)), call(Flbl), xa_finish_tail(Intail, Ctx2))]
    end.

%% Fast path for 0-argument calls to variadic runtime builtins (`rdi = 0`, `rsi = 0`).
xa_cg_variadic0(Flbl, Intail, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, mov_ri(7, 0), mov_ri(6, 0), call(Flbl), xa_finish_tail(Intail, Ctx))].

%% Emit one inline `car`/`cdr` dereference step (passing `nil` through, checking tag 1, and cold-calling on type error).
xa_cg_carcdr_step(Off, Slowlbl, Mod) ->
    Lp1 = xa_cmod_label(".Ld", Mod),
    Ldone = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ls", al_cdr(Lp1)),
    Lslow = al_car(Lp2),
    xa_emit(xa_emit(al_cdr(Lp2), cmp_ri(0, 7)), jcc("e", Ldone), lea_rm(1, 0, -1), test_ri(1, 7), jcc("ne", Lslow), mov_rm(0, 0, Off), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone])).

%% Emit one inline `car`/`cdr` dereference step for a value already proven non-nil (omitting the `cmp rax, 7` guard).
xa_cg_carcdr_step_nonnil(Off, Slowlbl, Mod) ->
    Lp1 = xa_cmod_label(".Ld", Mod),
    Ldone = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ls", al_cdr(Lp1)),
    Lslow = al_car(Lp2),
    xa_emit(al_cdr(Lp2), lea_rm(1, 0, -1), test_ri(1, 7), jcc("ne", Lslow), mov_rm(0, 0, Off), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone])).

%% Emit inline `car` or `cdr`, eliding tag checks on proven `pair` and nil checks on proven non-nil locals.
xa_cg_inline_carcdr(Off, Slowlbl, Arg, Intail, Ctx, Mod) ->
    Ispair = (xa_expr_type(Arg, Ctx, Mod) =:= "pair"),
    Isnonnil = case al_truthy(Ispair) of
        true -> nil;
        false -> xa_bce_nonnil_p(Arg, Ctx)
    end,
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M1 = case al_truthy(Ispair) of
        true -> xa_emit(al_cdr(R1), mov_rm(0, 0, Off));
        false -> case al_truthy(Isnonnil) of
            true -> xa_cg_carcdr_step_nonnil(Off, Slowlbl, al_cdr(R1));
            false -> xa_cg_carcdr_step(Off, Slowlbl, al_cdr(R1))
        end
    end,
    [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)].

%% Emit fused two-step inline `caar`/`cadr`/`cdar`/`cddr` dereferences without intermediate function calls.
xa_cg_inline_carcdr2(Off1, Slow1, Off2, Slow2, Arg, Intail, Ctx, Mod) ->
    Ispair = (xa_expr_type(Arg, Ctx, Mod) =:= "pair"),
    Isnonnil = case al_truthy(Ispair) of
        true -> nil;
        false -> xa_bce_nonnil_p(Arg, Ctx)
    end,
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    _Th1 = case al_truthy(Ispair) of
        true -> xa_emit(al_cdr(R1), mov_rm(0, 0, Off1));
        false -> case al_truthy(Isnonnil) of
            true -> xa_cg_carcdr_step_nonnil(Off1, Slow1, al_cdr(R1));
            false -> xa_cg_carcdr_step(Off1, Slow1, al_cdr(R1))
        end
    end,
    _Th2 = xa_cg_carcdr_step(Off2, Slow2, _Th1),
    _Th3 = xa_finish_tail(Intail, Ctx1, _Th2),
    [Ctx1 | _Th3].

%% Unroll `(nth k lst)` inline for constant indices `0 <= k <= 7`, falling back to `rt_b_nth` otherwise.
xa_cg_try_inline_nth_over(Args, Intail, Ctx, Mod) ->
    K = al_car(Args),
    Lst = al_nth(1, Args),
    case (is_number(K) andalso (K >= 0) andalso (K =< 7)) of
        true -> xa_cg_inline_nth(K, Lst, Intail, Ctx, Mod);
        false -> xa_cg_fixed2("rt_b_nth", Args, Intail, Ctx, Mod)
    end.

%% Emit `k` unrolled pair-tag checks and `cdr` loads for inline `(nth k lst)`.
xa_cg_nth_cdr_steps(K, Lnil, Mod) ->
    case (K =< 0) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, 0, -1), test_ri(1, 7), jcc("ne", Lnil), mov_rm(0, 0, 15), xa_cg_nth_cdr_steps((K - 1), Lnil))
    end.

%% Compile `(nth k lst)` for small constant `k` into unrolled `cdr` steps followed by `car`, returning `nil` if the list ends early.
xa_cg_inline_nth(K, Lst, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Lst, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    Lp1 = xa_cmod_label(".Ln", al_cdr(R1)),
    Lnil = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    _Th1 = Lp2,
    _Th2 = al_cdr(_Th1),
    _Th3 = xa_cg_nth_cdr_steps(K, Lnil, _Th2),
    _Th4 = xa_cmod_emit([14, 1, 0, -1], _Th3),
    _Th5 = xa_cmod_emit([13, 1, 7], _Th4),
    _Th6 = xa_cmod_emit([5, "ne", Lnil], _Th5),
    _Th7 = xa_cmod_emit([2, 0, 0, 7], _Th6),
    _Th8 = xa_cmod_emit([7, Ldone], _Th7),
    _Th9 = xa_cmod_emit([0, Lnil], _Th8),
    _Th10 = xa_cmod_emit([4, 0, 7], _Th9),
    _Th11 = xa_cmod_emit([0, Ldone], _Th10),
    _Th12 = xa_finish_tail(Intail, Ctx1, _Th11),
    [Ctx1 | _Th12].

%% Materialize a Lisp boolean (`rt_val_t` vs `nil` = 7) into rax from CPU flags using branchless `cmovcc`.
xa_emit_bool_cmov(Cc, Mod) ->
    xa_emit(Mod, mov_ri(0, 7), mov_rrip(1, "rt_val_t"), cmovcc(Cc, 0, 1)).

%% Emit the branchless `cmovcc` boolean materialization sequence into the cold code buffer.
xa_emit_bool_cmov_cold(Cc, Mod) ->
    _Th1 = Mod,
    _Th2 = xa_cmod_emit_cold([4, 0, 7], _Th1),
    _Th3 = xa_cmod_emit_cold([16, 1, "rt_val_t"], _Th2),
    xa_cmod_emit_cold([76, Cc, 0, 1], _Th3).

%% Emit inline `(null x)` / `(not x)` comparing rax against `nil` (7) and selecting boolean via `cmov`.
xa_cg_inline_null_on(Arg, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    _Th1 = xa_emit(al_cdr(R1), cmp_ri(0, 7)),
    _Th2 = xa_emit_bool_cmov("e", _Th1),
    _Th3 = xa_finish_tail(Intail, Ctx1, _Th2),
    [Ctx1 | _Th3].

%% Canonicalize inferred expression types into coarse runtime tag kinds for static predicate folding.
xa_static_type_kind(Ty, Mod) ->
    case (Ty =:= 1) of
        true -> "num";
        false -> case al_null(is_list(Ty)) of
            true -> nil;
            false -> case ((Ty =:= "bool") orelse (Ty =:= "list")) of
                true -> nil;
                false -> case ((Ty =:= "str") orelse (Ty =:= "sym") orelse (Ty =:= "pair") orelse (Ty =:= "fn")) of
                    true -> Ty;
                    false -> case ((Ty =:= "f64-vec") orelse (Ty =:= "vec") orelse (Ty =:= "map") orelse (Ty =:= "slice")) of
                        true -> Ty;
                        false -> case ((Ty =:= "f64") orelse (Ty =:= "pid") orelse (Ty =:= "i64-vec")) of
                            true -> Ty;
                            false -> case ((Ty =:= "f32-vec") orelse (Ty =:= "i32-vec") orelse (Ty =:= "u8-vec")) of
                                true -> Ty;
                                false -> case al_truthy(xa_raw_f64_struct_p(Ty, Mod)) of
                                    true -> "raw-f64-struct";
                                    false -> case al_truthy(xa_raw_i64_struct_p(Ty, Mod)) of
                                        true -> "raw-i64-struct";
                                        false -> case (al_truthy(xa_adt_type_p(Ty, Mod)) orelse is_number(xa_typ_struct_nf(Ty, Mod))) of
                                            true -> "vec";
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

%% Statically fold low-tag predicates (`pairp`, `stringp`, `symbolp`, `functionp`) on atomic operands to `1`/`0` when type is known.
xa_static_tagp_fold(Tag, Arg, Ctx, Mod) ->
    case al_null(xa_atom_p(Arg)) of
        true -> nil;
        false ->
            K = xa_static_type_kind(xa_expr_type(Arg, Ctx, Mod), Mod),
            case (K =:= nil orelse K =:= []) of
                true -> nil;
                false -> case (Tag =:= 1) of
                    true -> case (K =:= "pair") of
                        true -> 1;
                        false -> 0
                    end;
                    false -> case (Tag =:= 2) of
                        true -> case (K =:= "str") of
                            true -> 1;
                            false -> 0
                        end;
                        false -> case (Tag =:= 3) of
                            true -> case (K =:= "sym") of
                                true -> 1;
                                false -> 0
                            end;
                            false -> case (Tag =:= 4) of
                                true -> case (K =:= "fn") of
                                    true -> 1;
                                    false -> 0
                                end;
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Statically fold `numberp` on atomic operands to `1` or `0` when the operand's runtime kind is known.
xa_static_nump_fold(Arg, Ctx, Mod) ->
    case al_null(xa_atom_p(Arg)) of
        true -> nil;
        false ->
            K = xa_static_type_kind(xa_expr_type(Arg, Ctx, Mod), Mod),
            case (K =:= nil orelse K =:= []) of
                true -> nil;
                false -> case (K =:= "num") of
                    true -> 1;
                    false -> 0
                end
            end
    end.

%% Statically fold tag-5 heap subtag predicates (`vecp`, `mapp`, `f64p`, typed-vec predicates, etc.) on atomic operands.
xa_static_tag5p_fold(Sub, Arg, Ctx, Mod) ->
    case al_null(xa_atom_p(Arg)) of
        true -> nil;
        false ->
            K = xa_static_type_kind(xa_expr_type(Arg, Ctx, Mod), Mod),
            case (K =:= nil orelse K =:= []) of
                true -> nil;
                false -> case (Sub =:= 104) of
                    true -> case ((K =:= "vec") orelse (K =:= "raw-f64-struct") orelse (K =:= "raw-i64-struct")) of
                        true -> 1;
                        false -> 0
                    end;
                    false -> case (Sub =:= 168) of
                        true -> case (K =:= "map") of
                            true -> 1;
                            false -> 0
                        end;
                        false -> case (Sub =:= 200) of
                            true -> case (K =:= "slice") of
                                true -> 1;
                                false -> 0
                            end;
                            false -> case (Sub =:= 216) of
                                true -> case (K =:= "f64") of
                                    true -> 1;
                                    false -> 0
                                end;
                                false -> case (Sub =:= 72) of
                                    true -> case (K =:= "pid") of
                                        true -> 1;
                                        false -> 0
                                    end;
                                    false -> case (Sub =:= 136) of
                                        true -> case (K =:= "i64-vec") of
                                            true -> 1;
                                            false -> 0
                                        end;
                                        false -> case (Sub =:= 88) of
                                            true -> case (K =:= "f32-vec") of
                                                true -> 1;
                                                false -> 0
                                            end;
                                            false -> case (Sub =:= 184) of
                                                true -> case (K =:= "i32-vec") of
                                                    true -> 1;
                                                    false -> 0
                                                end;
                                                false -> case (Sub =:= 248) of
                                                    true -> case (K =:= "u8-vec") of
                                                        true -> 1;
                                                        false -> 0
                                                    end;
                                                    false -> case (Sub =:= 56) of
                                                        true -> case (K =:= "f64-vec") of
                                                            true -> 1;
                                                            false -> 0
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

%% Materialize a statically folded boolean constant (`rt_val_t` or `nil`) into rax and apply tail handling.
xa_cg_emit_static_bool(Isone, Intail, Ctx, Mod) ->
    M1 = case (Isone =:= 1) of
        true -> xa_emit(Mod, mov_rrip(0, "rt_val_t"));
        false -> xa_emit(Mod, mov_ri(0, 7))
    end,
    [Ctx | xa_finish_tail(Intail, Ctx, M1)].

%% Emit inline 3-bit low-tag predicate check (`pairp`/`stringp`/`symbolp`/`functionp`) with static folding.
xa_cg_inline_tagp(Tag, Arg, Intail, Ctx, Mod) ->
    Fold = xa_static_tagp_fold(Tag, Arg, Ctx, Mod),
    case al_null((Fold =:= nil orelse Fold =:= [])) of
        true -> xa_cg_emit_static_bool(Fold, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            [Ctx1 | xa_emit(xa_emit(al_cdr(R1), lea_rm(1, 0, (0 - Tag))), test_ri(1, 7), xa_emit_bool_cmov("e"), xa_finish_tail(Intail, Ctx1))]
    end.

%% Emit branchless inline `numberp` testing both fixnum (tag 0) and bignum (tag 6) via two `cmov` instructions.
xa_cg_inline_nump_on(Arg, Intail, Ctx, Mod) ->
    Fold = xa_static_nump_fold(Arg, Ctx, Mod),
    case al_null((Fold =:= nil orelse Fold =:= [])) of
        true -> xa_cg_emit_static_bool(Fold, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            [Ctx1 | xa_emit(xa_emit(al_cdr(R1), mov_rr(2, 0)), mov_ri(0, 7), mov_rrip(1, "rt_val_t"), test_ri(2, 7), cmovcc("e", 0, 1), lea_rm(2, 2, -6), test_ri(2, 7), cmovcc("e", 0, 1), xa_finish_tail(Intail, Ctx1))]
    end.

%% Emit a string low-tag (2) guard on rax jumping to `rt_bytes_notstr` unless statically known to be a string.
xa_cg_str_tag_chk_rax(Isstr, Mod) ->
    case al_truthy(Isstr) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
    end.

%% Emit a string low-tag (2) guard on rdi jumping to `rt_bytes_notstr` unless statically known to be a string.
xa_cg_str_tag_chk_rdi(Isstr, Mod) ->
    case al_truthy(Isstr) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, 7, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
    end.

%% Compile 1-argument `(cat x)` / `(string-append x)` as a type-checked identity (zero-cost when already statically `str`).
xa_cg_cat1(Arg, Intail, Ctx, Mod) ->
    case (xa_expr_type(Arg, Ctx, Mod) =:= "str") of
        true -> xa_cg_expr(Arg, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M1 = xa_cg_str_tag_chk_rax(nil, al_cdr(R1)),
            [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)]
    end.

%% Emit inline `string-length` loading the byte length at `[rax+6]` and tagging it, with cold fallback unless statically `str`.
xa_cg_inline_strlen_on(Arg, Intail, Ctx, Mod) ->
    Isstr = (xa_expr_type(Arg, Ctx, Mod) =:= "str"),
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    case al_truthy(Isstr) of
        true -> [Ctx1 | xa_emit(xa_emit(al_cdr(R1), mov_rm(0, 0, 6)), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1))];
        false ->
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp2), lea_rm(1, 0, -2)), test_ri(1, 7), jcc("ne", Lslow), mov_rm(0, 0, 6), shl_ri(0, 3), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([9, "rt_b_string_length"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))]
    end.

%% Emit a string low-tag guard on rax jumping to a local slow label unless statically proven `str`.
xa_cg_rax_str_chk(Isstr, Lslow, Mod) ->
    case al_truthy(Isstr) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, 0, -2), test_ri(1, 7), jcc("ne", Lslow))
    end.

%% Emit inline `char-code` (fusing `(char-code (string-ref s i))` into `char-code-at` to avoid allocating a 1-char string).
xa_cg_inline_charcode_on(Arg, Intail, Ctx, Mod) ->
    case ((is_list(Arg) andalso Arg =/= []) andalso is_atom(al_car(Arg)) andalso (al_str(al_car(Arg)) =:= "string-ref") andalso (xa_list_len(al_cdr(Arg)) =:= 2) andalso al_truthy(xa_unshadowed_builtin_p("string-ref", Ctx, Mod))) of
        true -> xa_cg_inline_cca_over([al_nth(1, Arg), al_nth(2, Arg)], Intail, Ctx, Mod);
        false ->
            Isstr = (xa_expr_type(Arg, Ctx, Mod) =:= "str"),
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            _Th1 = Lp2,
            _Th2 = al_cdr(_Th1),
            _Th3 = xa_cg_rax_str_chk(Isstr, Lslow, _Th2),
            _Th4 = xa_cmod_emit([2, 1, 0, 6], _Th3),
            _Th5 = xa_cmod_emit([10, 1, 0], _Th4),
            _Th6 = xa_cmod_emit([5, "le", Lslow], _Th5),
            _Th7 = xa_cmod_emit([38, 0, 0, 14], _Th6),
            _Th8 = xa_cmod_emit([34, 0, 3], _Th7),
            _Th9 = xa_cmod_emit([0, Ldone], _Th8),
            _Th10 = xa_cmod_emit_cold([0, Lslow], _Th9),
            _Th11 = xa_cmod_emit_cold([1, 7, 0], _Th10),
            _Th12 = xa_cmod_emit_cold([9, "rt_b_char_code"], _Th11),
            _Th13 = xa_cmod_emit_cold([7, Ldone], _Th12),
            _Th14 = xa_finish_tail(Intail, Ctx1, _Th13),
            [Ctx1 | _Th14]
    end.

%% Emit inline `string-ref` indexing directly into the preallocated 256-entry single-byte string table in `xa_bss_base`.
xa_cg_inline_sref_over(Args, Intail, Ctx, Mod) ->
    Sexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Isstr = (xa_expr_type(Sexpr, Ctx, Mod) =:= "str"),
    Isidx = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
    Pr = xa_cg_pair_args(Sexpr, Iexpr, Ctx, Mod),
    Ctx1 = al_car(Pr),
    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    _Th1 = Lp2,
    _Th2 = al_cdr(_Th1),
    _Th3 = xa_cg_cca_str_chk(Isstr, Lslow, _Th2),
    _Th4 = xa_cg_cca_idx_chk(Isidx, Lslow, _Th3),
    _Th5 = xa_cmod_emit([1, 1, 6], _Th4),
    _Th6 = xa_cmod_emit([36, 1, 3], _Th5),
    _Th7 = xa_cmod_emit([2, 2, 7, 6], _Th6),
    _Th8 = xa_cmod_emit([22, 1, 2], _Th7),
    _Th9 = xa_cmod_emit([5, "ae", Lslow], _Th8),
    _Th10 = xa_cmod_emit([14, 2, 7, 14], _Th9),
    _Th11 = xa_cmod_emit([40, 1, 2, 1], _Th10),
    _Th12 = xa_cmod_emit([15, 2, "xa_bss_base"], _Th11),
    _Th13 = xa_cmod_emit([11, 2, 33280], _Th12),
    _Th14 = xa_cmod_emit([44, 0, 2, 1], _Th13),
    _Th15 = xa_cmod_emit([0, Ldone], _Th14),
    _Th16 = xa_cmod_emit_cold([0, Lslow], _Th15),
    _Th17 = xa_cmod_emit_cold([9, "rt_b_string_ref"], _Th16),
    _Th18 = xa_cmod_emit_cold([7, Ldone], _Th17),
    _Th19 = xa_finish_tail(Intail, Ctx1, _Th18),
    [Ctx1 | _Th19].

%% Match an unshadowed `(cons a b)` with atomic operands eligible for `-O2` batched 2-cons nursery allocation.
xa_o2_cons_call_p(Expr, Ctx, Mod) ->
    case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr)) andalso (al_str(al_car(Expr)) =:= "cons") andalso (xa_list_len(al_cdr(Expr)) =:= 2) andalso al_truthy(xa_unshadowed_builtin_p("cons", Ctx, Mod))) of
        true -> case al_truthy(xa_atom_in_p(al_nth(1, Expr), Ctx)) of true -> xa_atom_in_p(al_nth(2, Expr), Ctx); false -> nil end;
        false -> nil
    end.

%% Emit a single 48-byte nursery bump allocation for nested `(cons (cons a b) c)` or `(cons a (cons b c))` at `-O2`.
xa_cg_cons2_batch(Outerfirst, A, B, C, Intail, Ctx, Mod) ->
    Lp1 = xa_cmod_label(".Ls", Mod),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lg", al_cdr(Lp1)),
    Lgo = al_car(Lp2),
    M1 = xa_emit(al_cdr(Lp2), mov_rr(10, 12)),
    M2 = xa_emit(M1, lea_rm(0, 12, 48)),
    M3 = xa_emit(M2, cmp_rr(0, 13)),
    M4 = xa_emit(M3, jcc("a", Lslow)),
    M5 = xa_emit(M4, mov_rr(12, 0)),
    M6 = xa_emit(M5, label(Lgo)),
    M7 = xa_cmod_emit_cold([0, Lslow], M6),
    M8 = xa_cmod_emit_cold([4, 7, 48], M7),
    M9 = xa_cmod_emit_cold([9, "rt_alloc"], M8),
    M10 = xa_cmod_emit_cold([1, 10, 0], M9),
    M11 = xa_cmod_emit_cold([7, Lgo], M10),
    M12 = xa_emit(M11, mov_ri(1, 6152)),
    M13 = xa_emit(M12, mov_mr(10, 0, 1)),
    case al_truthy(Outerfirst) of
        true -> [Ctx | xa_emit(M13, xa_emit_atom_into(A, 0, Ctx), mov_mr(10, 8, 0), lea_rm(0, 10, 25), mov_mr(10, 16, 0), mov_mr(10, 24, 1), xa_emit_atom_into(B, 0, Ctx), mov_mr(10, 32, 0), xa_emit_atom_into(C, 0, Ctx), mov_mr(10, 40, 0), lea_rm(0, 10, 1), xa_finish_tail(Intail, Ctx))];
        false -> [Ctx | xa_emit(M13, xa_emit_atom_into(A, 0, Ctx), mov_mr(10, 8, 0), xa_emit_atom_into(B, 0, Ctx), mov_mr(10, 16, 0), mov_mr(10, 24, 1), lea_rm(0, 10, 1), mov_mr(10, 32, 0), xa_emit_atom_into(C, 0, Ctx), mov_mr(10, 40, 0), lea_rm(0, 10, 25), xa_finish_tail(Intail, Ctx))]
    end.

%% Emit inline 24-byte nursery bump allocation for `(cons a b)` (or 48-byte `-O2` pair batching) with cold `rt_cons_slow` fallback.
xa_cg_inline_cons_over(Args, Intail, Ctx, Mod) ->
    E0 = al_car(Args),
    E1 = al_nth(1, Args),
    case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(xa_o2_cons_call_p(E0, Ctx, Mod)) andalso al_truthy(xa_atom_in_p(E1, Ctx))) of
        true -> xa_cg_cons2_batch(nil, al_nth(1, E0), al_nth(2, E0), E1, Intail, Ctx, Mod);
        false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(xa_atom_in_p(E0, Ctx)) andalso al_truthy(xa_o2_cons_call_p(E1, Ctx, Mod))) of
            true -> xa_cg_cons2_batch(true, E0, al_nth(1, E1), al_nth(2, E1), Intail, Ctx, Mod);
            false -> Pr = xa_cg_pair_args(E0, E1, Ctx, Mod),
            Ctx3 = al_car(Pr),
            Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            [Ctx3 | xa_emit(xa_emit(al_cdr(Lp2), mov_rr(0, 12)), add_ri(0, 24), cmp_rr(0, 13), jcc("a", Lslow), mov_ri(1, 6152), mov_mr(12, 0, 1), mov_mr(12, 8, 7), mov_mr(12, 16, 6), lea_rm(0, 12, 1), add_ri(12, 24), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, "rt_cons_slow"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx3))]
        end
    end.

%% Check that every expression in a list is syntactically atomic (`xa-atom-p`).
xa_all_atoms_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_null(xa_atom_p(al_car(Xs))) of
            true -> nil;
            false -> xa_all_atoms_p(al_cdr(Xs))
        end
    end.

%% Fill pre-allocated contiguous 24-byte cons cells for an atomic `(list ...)` batch, linking each cell's `cdr` to the next.
xa_cg_batch_list_fill(Args, Off, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Mod;
        false ->
            A0 = al_car(Args),
            Rem = al_cdr(Args),
            M1 = xa_emit(Mod, mov_mr(10, Off, 1)),
            M2 = xa_emit_atom_into(A0, 0, Ctx, M1),
            M3 = xa_emit(M2, mov_mr(10, (Off + 8), 0)),
            case (Rem =:= nil orelse Rem =:= []) of
                true -> xa_cg_batch_list_last_at(Off, M3);
                false ->
                    Nextoff = (Off + 25),
                    xa_emit(M3, lea_rm(0, 10, Nextoff), mov_mr(10, (Off + 16), 0), xa_cg_batch_list_fill(Rem, (Off + 24), Ctx))
            end
    end.

%% Terminate the final cons cell of a batched `(list ...)` allocation by storing `nil` (7) in its `cdr` slot.
xa_cg_batch_list_last_at(Off, Mod) ->
    M1 = xa_emit(Mod, mov_ri(0, 7)),
    xa_emit(M1, mov_mr(10, (Off + 16), 0)).

%% Allocate and initialize an atomic `(list ...)` of up to 6 elements with a single nursery bump check.
xa_cg_inline_list_batch(Args, Argc, Intail, Ctx, Mod) ->
    Totb = (Argc * 24),
    Lp1 = xa_cmod_label(".Ls", Mod),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lg", al_cdr(Lp1)),
    Lgo = al_car(Lp2),
    [Ctx | xa_emit(xa_emit(al_cdr(Lp2), mov_rr(10, 12)), lea_rm(0, 12, Totb), cmp_rr(0, 13), jcc("a", Lslow), mov_rr(12, 0), label(Lgo), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([4, 7, Totb]), xa_cmod_emit_cold([9, "rt_alloc"]), xa_cmod_emit_cold([1, 10, 0]), xa_cmod_emit_cold([7, Lgo]), mov_ri(1, 6152), xa_cg_batch_list_fill(Args, 0, Ctx), lea_rm(0, 10, 1), xa_finish_tail(Intail, Ctx))].

%% Compile `(list ...)` via `nil`, single `cons`, batched 2-6 atomic conses, or spilled reverse `rt_b_cons` loop.
xa_cg_inline_list(Args, Intail, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_ri(0, 7)))];
        false ->
            Argc = xa_list_len(Args),
            case (Argc =:= 1) of
                true -> xa_cg_inline_cons_over([al_car(Args), nil], Intail, Ctx, Mod);
                false -> case ((Argc =< 6) andalso al_truthy(xa_all_atoms_in_p(Args, Ctx))) of
                    true -> xa_cg_inline_list_batch(Args, Argc, Intail, Ctx, Mod);
                    false -> Saved = xa_fnctx_xfcslot(Ctx),
                    Sp = xa_ctx_alloc_slots(Argc, Ctx),
                    Base = al_car(Sp),
                    Ctx1 = al_cdr(Sp),
                    Ev = xa_cg_eval_args_to_slots(Args, Base, Ctx1, Mod),
                    Ctx2 = xa_ctx_restore_car(Saved, Ev),
                    _Th1 = xa_emit(al_cdr(Ev), mov_ri(0, 7)),
                    _Th2 = xa_cg_list_cons_loop_from(Base, (Argc - 1), _Th1),
                    _Th3 = xa_finish_tail(Intail, Ctx2, _Th2),
                    [Ctx2 | _Th3]
                end
            end
    end.

%% Build a list right-to-left from spilled element slots via repeated `rt_b_cons` calls.
xa_cg_list_cons_loop_from(Base, Idx, Mod) ->
    case (Idx < 0) of
        true -> Mod;
        false ->
            Sl = (Base + Idx),
            xa_emit(Mod, mov_rr(6, 0), mov_rm(7, 5, xa_slot_off(Sl)), call("rt_b_cons"), xa_cg_list_cons_loop_from(Base, (Idx - 1)))
    end.

%% Emit an inline nursery bump allocation and header/length initialization for a boxed vector (tag-5 subtag 104).
xa_cg_vec_alloc_bump(Totb, Argc, Mod) ->
    Hdr = ((Totb * 256) + 104),
    Lp1 = xa_cmod_label(".Ls", Mod),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lg", al_cdr(Lp1)),
    Lgo = al_car(Lp2),
    xa_emit(xa_emit(al_cdr(Lp2), mov_rr(10, 12)), lea_rm(0, 12, Totb), cmp_rr(0, 13), jcc("a", Lslow), mov_rr(12, 0), label(Lgo), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([4, 7, Totb]), xa_cmod_emit_cold([9, "rt_alloc"]), xa_cmod_emit_cold([1, 10, 0]), xa_cmod_emit_cold([7, Lgo]), mov_ri(1, Hdr), mov_mr(10, 0, 1), mov_ri(1, Argc), mov_mr(10, 8, 1)).

%% Populate a freshly bump-allocated vector directly from atomic element expressions.
xa_cg_vec_fill_atoms(Args, Off, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Mod;
        false -> xa_emit(Mod, xa_emit_atom_into(al_car(Args), 0, Ctx), mov_mr(10, Off, 0), xa_cg_vec_fill_atoms(al_cdr(Args), (Off + 8), Ctx))
    end.

%% Populate a freshly bump-allocated vector from previously spilled element stack slots.
xa_cg_vec_fill_slots(Base, Idx, Argc, Off, Mod) ->
    case (Idx >= Argc) of
        true -> Mod;
        false -> xa_emit(Mod, mov_rm(0, 5, xa_slot_off((Base + Idx))), mov_mr(10, Off, 0), xa_cg_vec_fill_slots(Base, (Idx + 1), Argc, (Off + 8)))
    end.

%% Compile `(vec ...)` inline with a single nursery bump allocation for up to 12 elements.
xa_cg_inline_vec(Args, Argc, Intail, Ctx, Mod) ->
    Totb = (16 + (Argc * 8)),
    case ((Argc =:= 0) orelse al_truthy(xa_all_atoms_in_p(Args, Ctx))) of
        true -> [Ctx | xa_emit(Mod, xa_cg_vec_alloc_bump(Totb, Argc), xa_cg_vec_fill_atoms(Args, 16, Ctx), lea_rm(0, 10, 5), xa_finish_tail(Intail, Ctx))];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(Argc, Ctx),
            Base = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Ev = xa_cg_eval_args_to_slots(Args, Base, Ctx1, Mod),
            Ctx2 = al_car(Ev),
            M1 = xa_cg_vec_alloc_bump(Totb, Argc, al_cdr(Ev)),
            M2 = xa_cg_vec_fill_slots(Base, 0, Argc, 16, M1),
            Ctx3 = xa_ctx_restore_slot(Saved, Ctx2),
            M3 = xa_emit(M2, lea_rm(0, 10, 5)),
            [Ctx3 | xa_finish_tail(Intail, Ctx3, M3)]
    end.

%% Check whether all field expressions of a raw `f64` struct constructor can be evaluated unboxed into `xmm0..k-1`.
xa_raw_f64_all_unboxable_p(Es, Idx, Ctx, Mod) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case al_truthy(xa_f64_unboxable_p(al_car(Es), Ctx, Mod, Idx)) of
            true -> xa_raw_f64_all_unboxable_p(al_cdr(Es), (Idx + 1), Ctx, Mod);
            false -> nil
        end
    end.

%% Evaluate raw `f64` struct field expressions sequentially into `xmm0..k-1` before allocating the struct.
xa_cg_raw_f64_eval_xmm(Es, Idx, Ctx, Mod) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64_unboxed(al_car(Es), Idx, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            xa_cg_raw_f64_eval_xmm(al_cdr(Es), (Idx + 1), Ctx1, al_cdr(R1))
    end.

%% Emit an inline nursery bump allocation for a raw unboxed struct (`sub` 120 for f64, 152 for i64) and store its tag symbol.
xa_cg_raw_struct_alloc(Sub, Totb, TagQ, Mod) ->
    Hdr = ((Totb * 256) + Sub),
    Lp1 = xa_cmod_label(".Ls", Mod),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lg", al_cdr(Lp1)),
    Lgo = al_car(Lp2),
    M1 = xa_emit(al_cdr(Lp2), mov_rr(10, 12)),
    M2 = xa_emit(M1, lea_rm(0, 12, Totb)),
    M3 = xa_emit(M2, cmp_rr(0, 13)),
    M4 = xa_emit(M3, jcc("a", Lslow)),
    M5 = xa_emit(M4, mov_rr(12, 0)),
    M6 = xa_emit(M5, label(Lgo)),
    M7 = xa_cmod_emit_cold([0, Lslow], M6),
    M8 = xa_cmod_emit_cold([4, 7, Totb], M7),
    M9 = xa_cmod_emit_cold([9, "rt_alloc"], M8),
    M10 = xa_cmod_emit_cold([1, 10, 0], M9),
    M11 = xa_cmod_emit_cold([7, Lgo], M10),
    M12 = xa_emit(M11, mov_ri(0, Hdr)),
    M13 = xa_emit(M12, mov_mr(10, 0, 0)),
    Qv = case ((is_list(TagQ) andalso TagQ =/= []) andalso is_atom(al_car(TagQ)) andalso (al_str(al_car(TagQ)) =:= "quote")) of
        true -> al_nth(1, TagQ);
        false -> TagQ
    end,
    M14 = xa_cg_quote_into(Qv, 0, M13),
    xa_emit(M14, mov_mr(10, 8, 0)).

%% Convenience wrapper allocating a raw all-`f64` struct header (subtag 120) with its struct tag symbol.
xa_cg_raw_f64_struct_alloc(Totb, TagQ, Mod) ->
    xa_cg_raw_struct_alloc(120, Totb, TagQ, Mod).

%% Store unboxed `xmm0..k-1` values directly into raw `f64` struct payload offsets `[r10+16+8*i]`.
xa_cg_raw_f64_store_xmm(Idx, K, Mod) ->
    case (Idx >= K) of
        true -> Mod;
        false ->
            M1 = xa_emit(Mod, movsd_mx(10, (16 + (Idx * 8)), Idx)),
            xa_cg_raw_f64_store_xmm((Idx + 1), K, M1)
    end.

%% Type-check and unbox spilled `f64` arguments into raw `f64` struct payload slots when expressions could not stay in XMM.
xa_cg_raw_f64_store_slots(Base, Idx, K, Mod) ->
    case (Idx >= K) of
        true -> Mod;
        false -> xa_emit(Mod, mov_rm(0, 5, xa_slot_off((Base + Idx))), lea_rm(1, 0, -5), test_ri(1, 7), jcc("ne", "rt_err_type"), mov_rm(1, 0, -5), and_ri(1, 248), cmp_ri(1, 216), jcc("ne", "rt_err_type"), mov_rm(0, 0, 3), mov_mr(10, (16 + (Idx * 8)), 0), xa_cg_raw_f64_store_slots(Base, (Idx + 1), K))
    end.

%% Compile internal `__xa_raw_f64_struct` constructor using direct XMM field evaluation when possible, else spill+unbox.
xa_cg_raw_f64_struct(Args, Intail, Ctx, Mod) ->
    TagQ = al_car(Args),
    Fexprs = al_cdr(Args),
    K = xa_list_len(Fexprs),
    Totb = (16 + (K * 8)),
    case ((K >= 1) andalso (K =< 6) andalso al_truthy(xa_raw_f64_all_unboxable_p(Fexprs, 0, Ctx, Mod))) of
        true -> Ev = xa_cg_raw_f64_eval_xmm(Fexprs, 0, Ctx, Mod),
        Ctx1 = al_car(Ev),
        _Th1 = Ev,
        _Th2 = al_cdr(_Th1),
        _Th3 = xa_cg_raw_f64_struct_alloc(Totb, TagQ, _Th2),
        _Th4 = xa_cg_raw_f64_store_xmm(0, K, _Th3),
        _Th5 = xa_cmod_emit([14, 0, 10, 5], _Th4),
        _Th6 = xa_finish_tail(Intail, Ctx1, _Th5),
        [Ctx1 | _Th6];
        false -> case (K =:= 0) of
            true -> [Ctx | xa_emit(Mod, xa_cg_raw_f64_struct_alloc(16, TagQ), lea_rm(0, 10, 5), xa_finish_tail(Intail, Ctx))];
            false -> Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(K, Ctx),
            Base = al_car(Sp),
            Ctx1_1 = al_cdr(Sp),
            Ev_1 = xa_cg_eval_args_to_slots(Fexprs, Base, Ctx1_1, Mod),
            Ctx2 = xa_ctx_restore_car(Saved, Ev_1),
            _Th1_1 = Ev_1,
            _Th2_1 = al_cdr(_Th1_1),
            _Th3_1 = xa_cg_raw_f64_struct_alloc(Totb, TagQ, _Th2_1),
            _Th4_1 = xa_cg_raw_f64_store_slots(Base, 0, K, _Th3_1),
            _Th5_1 = xa_cmod_emit([14, 0, 10, 5], _Th4_1),
            _Th6_1 = xa_finish_tail(Intail, Ctx2, _Th5_1),
            [Ctx2 | _Th6_1]
        end
    end.

%% Emit a tag-5 + raw-struct subtag and minimum byte-size guard on rax, branching to `lslow` on mismatch.
xa_cg_emit_raw_vec_chk(Sub, Reqb, Lslow, Mod) ->
    xa_emit(Mod, lea_rm(1, 0, -5), test_ri(1, 7), jcc("ne", Lslow), mov_rm(1, 0, -5), mov_rr(2, 1), and_ri(1, 248), cmp_ri(1, Sub), jcc("ne", Lslow), shr_ri(2, 8), cmp_ri(2, Reqb), jcc("b", Lslow)).

%% Emit the cold-path `rt_b_vec_ref` fallback for a raw struct field access when the runtime tag/size check fails.
xa_cg_emit_raw_vecref_cold(Idx, Lslow, Ldone, Mod) ->
    _Th1 = Mod,
    _Th2 = xa_cmod_emit_cold([0, Lslow], _Th1),
    _Th3 = xa_cmod_emit_cold([1, 7, 0], _Th2),
    _Th4 = xa_cmod_emit_cold([4, 6, (Idx * 8)], _Th3),
    _Th5 = xa_cmod_emit_cold([9, "rt_b_vec_ref"], _Th4),
    xa_cmod_emit_cold([7, Ldone], _Th5).

%% Emit a guarded raw struct field read (tag symbol at idx 0, or unboxed f64/i64 payload boxed on return) with cold fallback.
xa_cg_raw_checked_ref(Sub, Idx, Intail, Ctx1, Mod) ->
    Lp1 = xa_cmod_label(".Ls", Mod),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    Reqb = case (Idx =:= 0) of
        true -> 16;
        false -> (16 + (Idx * 8))
    end,
    Mc = xa_cg_emit_raw_vec_chk(Sub, Reqb, Lslow, al_cdr(Lp2)),
    case (Idx =:= 0) of
        true -> [Ctx1 | xa_emit(Mc, mov_rm(0, 0, 3), label(Ldone), xa_cg_emit_raw_vecref_cold(0, Lslow, Ldone), xa_finish_tail(Intail, Ctx1))];
        false ->
            Off = (11 + ((Idx - 1) * 8)),
            case (Sub =:= 120) of
                true -> [Ctx1 | xa_emit(Mc, movsd_xm(0, 0, Off), fun xa_cg_f64_box_xmm0/1, label(Ldone), xa_cg_emit_raw_vecref_cold(Idx, Lslow, Ldone), xa_finish_tail(Intail, Ctx1))];
                false -> [Ctx1 | xa_emit(Mc, mov_rm(0, 0, Off), xa_cg_raw_i64_box_rax(Ldone), xa_cg_emit_raw_vecref_cold(Idx, Lslow, Ldone), xa_finish_tail(Intail, Ctx1))]
            end
    end.

%% Compile internal `__xa_raw_f64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
xa_cg_raw_f64_ref(Args, Intail, Ctx, Mod) ->
    S = al_car(Args),
    Ci = al_nth(1, Args),
    case (al_null(is_number(Ci)) orelse (Ci < 1) orelse (Ci > 6)) of
        true -> xa_cg_fixed2("rt_b_vec_ref", Args, Intail, Ctx, Mod);
        false ->
            Vloc = xa_verified_raw_struct_param_p(S, 120, Ci, Ctx, Mod),
            case al_null((Vloc =:= nil orelse Vloc =:= [])) of
                true -> xa_cg_raw_verified_ref(Vloc, 120, Ci, Intail, Ctx, Mod);
                false ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_expr(S, nil, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    xa_cg_raw_checked_ref(120, Ci, Intail, Ctx1, al_cdr(R1))
            end
    end.

%% Unbox rax into a raw 64-bit integer field via inline fixnum shift or checked bignum conversion.
xa_cg_raw_i64_unbox_rax(Isfix, Off, Mod) ->
    case al_truthy(Isfix) of
        true ->
            M1 = xa_emit(Mod, sar_ri(0, 3)),
            xa_emit(M1, mov_mr(10, Off, 0));
        false ->
            Lp1 = xa_cmod_label(".Li64u", Mod),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Li64s", al_cdr(Lp1)),
            Lstore = al_car(Lp2),
            xa_emit(xa_emit(al_cdr(Lp2), test_ri(0, 7)), jcc("ne", Lslow), sar_ri(0, 3), label(Lstore), mov_mr(10, Off, 0), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([18, 10]), xa_cmod_emit_cold([18, 10]), xa_cmod_emit_cold([9, "rt_val_to_raw_i64"]), xa_cmod_emit_cold([19, 10]), xa_cmod_emit_cold([19, 10]), xa_cmod_emit_cold([7, Lstore]))
    end.

%% Unbox and store atomic field expressions directly into a freshly allocated raw `i64` struct.
xa_cg_raw_i64_store_atoms(Fexprs, Idx, Ctx, Mod) ->
    case (Fexprs =:= nil orelse Fexprs =:= []) of
        true -> Mod;
        false ->
            Fk = al_car(Fexprs),
            Off = (16 + (Idx * 8)),
            M1 = case (is_number(Fk) andalso al_truthy(xa_fixnum_fits(Fk))) of
                true ->
                    Ma = xa_emit(Mod, mov_ri(0, Fk)),
                    xa_emit(Ma, mov_mr(10, Off, 0));
                false ->
                    Ma_1 = xa_emit_atom_into(Fk, 0, Ctx, Mod),
                    xa_cg_raw_i64_unbox_rax(nil, Off, Ma_1)
            end,
            xa_cg_raw_i64_store_atoms(al_cdr(Fexprs), (Idx + 1), Ctx, M1)
    end.

%% Unbox and store spilled field slots into a freshly allocated raw `i64` struct.
xa_cg_raw_i64_store_slots(Fexprs, Base, Idx, Ctx, Mod) ->
    case (Fexprs =:= nil orelse Fexprs =:= []) of
        true -> Mod;
        false -> xa_emit(Mod, mov_rm(0, 5, xa_slot_off((Base + Idx))), xa_cg_raw_i64_unbox_rax(nil, (16 + (Idx * 8))), xa_cg_raw_i64_store_slots(al_cdr(Fexprs), Base, (Idx + 1), Ctx))
    end.

%% Compile internal `__xa_raw_i64_struct` constructor (subtag 152) with fast paths for empty and all-atomic field lists.
xa_cg_raw_i64_struct(Args, Intail, Ctx, Mod) ->
    TagQ = al_car(Args),
    Fexprs = al_cdr(Args),
    K = xa_list_len(Fexprs),
    Totb = (16 + (K * 8)),
    case (K =:= 0) of
        true -> [Ctx | xa_emit(Mod, xa_cg_raw_struct_alloc(152, 16, TagQ), lea_rm(0, 10, 5), xa_finish_tail(Intail, Ctx))];
        false -> case al_truthy(xa_all_atoms_in_p(Fexprs, Ctx)) of
            true -> [Ctx | xa_emit(Mod, xa_cg_raw_struct_alloc(152, Totb, TagQ), xa_cg_raw_i64_store_atoms(Fexprs, 0, Ctx), lea_rm(0, 10, 5), xa_finish_tail(Intail, Ctx))];
            false -> Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(K, Ctx),
            Base = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Ev = xa_cg_eval_args_to_slots(Fexprs, Base, Ctx1, Mod),
            Ctx2 = xa_ctx_restore_car(Saved, Ev),
            _Th1 = Ev,
            _Th2 = al_cdr(_Th1),
            _Th3 = xa_cg_raw_struct_alloc(152, Totb, TagQ, _Th2),
            _Th4 = xa_cg_raw_i64_store_slots(Fexprs, Base, 0, Ctx2, _Th3),
            _Th5 = xa_cmod_emit([14, 0, 10, 5], _Th4),
            _Th6 = xa_finish_tail(Intail, Ctx2, _Th5),
            [Ctx2 | _Th6]
        end
    end.

%% Tag a raw 64-bit signed integer in rax as a fixnum (`imul rax, 8`) with cold `rt_i64_to_val` fallback on overflow.
xa_cg_raw_i64_box_rax(Ldone, Mod) ->
    Lp1 = xa_cmod_label(".Li64b", Mod),
    Lcold = al_car(Lp1),
    xa_emit(xa_emit(al_cdr(Lp1), mov_rr(7, 0)), imul_rri(0, 0, 8), jcc("o", Lcold), label(Ldone), xa_cmod_emit_cold([0, Lcold]), xa_cmod_emit_cold([9, "rt_i64_to_val"]), xa_cmod_emit_cold([7, Ldone])).

%% Compile internal `__xa_raw_i64_ref`, eliding header checks on entry-verified parameters and guarding dynamic values.
xa_cg_raw_i64_ref(Args, Intail, Ctx, Mod) ->
    S = al_car(Args),
    Ci = al_nth(1, Args),
    case (al_null(is_number(Ci)) orelse (Ci < 1) orelse (Ci > 6)) of
        true -> xa_cg_fixed2("rt_b_vec_ref", Args, Intail, Ctx, Mod);
        false ->
            Vloc = xa_verified_raw_struct_param_p(S, 152, Ci, Ctx, Mod),
            case al_null((Vloc =:= nil orelse Vloc =:= [])) of
                true -> xa_cg_raw_verified_ref(Vloc, 152, Ci, Intail, Ctx, Mod);
                false ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_expr(S, nil, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    xa_cg_raw_checked_ref(152, Ci, Intail, Ctx1, al_cdr(R1))
            end
    end.

%% Compile `(eq a b)` inline via immediate, register-direct, or single-load compare + `cmovcc` boolean materialization.
xa_cg_inline_eq_over(Args, Intail, Ctx, Mod) ->
    E1 = al_car(Args),
    E2 = al_nth(1, Args),
    Imm2 = xa_small_eq_imm(E2, Ctx),
    case al_null((Imm2 =:= nil orelse Imm2 =:= [])) of
        true -> xa_cg_inline_eq_imm(E1, al_cdr(Imm2), Intail, Ctx, Mod);
        false ->
            Imm1 = xa_small_eq_imm(E1, Ctx),
            case al_null((Imm1 =:= nil orelse Imm1 =:= [])) of
                true -> xa_cg_inline_eq_imm(E2, al_cdr(Imm1), Intail, Ctx, Mod);
                false ->
                    R1 = xa_cg_reg_atom(E1, Ctx),
                    R2 = xa_cg_reg_atom(E2, Ctx),
                    case ((not (R1 =:= nil orelse R1 =:= [])) andalso (not (R2 =:= nil orelse R2 =:= []))) of
                        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit_bool_cmov("e", xa_emit(Mod, cmp_rr(R1, R2))))];
                        false -> case (not (R2 =:= nil orelse R2 =:= [])) of
                            true -> Saved = xa_fnctx_xfcslot(Ctx),
                            Res1 = xa_cg_expr(E1, nil, Ctx, Mod),
                            Ctx1 = xa_ctx_restore_car(Saved, Res1),
                            [Ctx1 | xa_finish_tail(Intail, Ctx1, xa_emit_bool_cmov("e", xa_emit(al_cdr(Res1), cmp_rr(0, R2))))];
                            false -> case ((not (R1 =:= nil orelse R1 =:= [])) andalso al_truthy(xa_cg_callee_saved_p(R1))) of
                                true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                                Res2 = xa_cg_expr(E2, nil, Ctx, Mod),
                                Ctx1_1 = xa_ctx_restore_car(Saved_1, Res2),
                                [Ctx1_1 | xa_finish_tail(Intail, Ctx1_1, xa_emit_bool_cmov("e", xa_emit(al_cdr(Res2), cmp_rr(0, R1))))];
                                false -> case al_truthy(xa_atom_in_p(E2, Ctx)) of
                                    true -> Saved_2 = xa_fnctx_xfcslot(Ctx),
                                    Res1_1 = xa_cg_expr(E1, nil, Ctx, Mod),
                                    Ctx1_2 = xa_ctx_restore_car(Saved_2, Res1_1),
                                    M1 = xa_emit_atom_into(E2, 1, Ctx1_2, al_cdr(Res1_1)),
                                    [Ctx1_2 | xa_finish_tail(Intail, Ctx1_2, xa_emit_bool_cmov("e", xa_emit(M1, cmp_rr(0, 1))))];
                                    false -> Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
                                    M3 = xa_emit(al_cdr(Pr), cmp_rr(7, 6)),
                                    M4 = xa_emit_bool_cmov("e", M3),
                                    [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M4)]
                                end
                            end
                        end
                    end
            end
    end.

%% Fast path for `(eq expr imm)` comparing rax against a 32-bit immediate and materializing `t`/`nil`.
xa_cg_inline_eq_imm(Expr, Imm, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Expr, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    _Th1 = xa_emit(al_cdr(R1), cmp_ri(0, Imm)),
    _Th2 = xa_emit_bool_cmov("e", _Th1),
    _Th3 = xa_finish_tail(Intail, Ctx1, _Th2),
    [Ctx1 | _Th3].

%% Reduce `equal` against immediate or symbol literals to `eq`, using structural equality otherwise.
xa_cg_inline_equal_over(Args, Intail, Ctx, Mod) ->
    E1 = al_car(Args),
    E2 = al_nth(1, Args),
    case (al_truthy(xa_eq_only_lit_p(E2, Ctx)) orelse al_truthy(xa_eq_only_lit_p(E1, Ctx))) of
        true -> xa_cg_inline_eq_over(Args, Intail, Ctx, Mod);
        false ->
            Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
            Ctx1 = al_car(Pr),
            M1 = xa_emit(al_cdr(Pr), call("rt_equal_bool"), cmp_ri(0, 0)),
            [Ctx1 | xa_finish_tail(Intail, Ctx1, xa_emit_bool_cmov("ne", M1))]
    end.

%% Compile generic numeric comparison (`<`, `>`, `<=`, `>=`, `=`) with inline fixnum fast path and cold `rt_cmp`/`rt_cmp_i` fallback.
xa_cg_inline_cmp(Cc, Args, Intail, Ctx, Mod) ->
    E1 = al_car(Args),
    E2 = al_nth(1, Args),
    case al_truthy(xa_small_fix_imm_p(E2)) of
        true -> xa_cg_inline_cmp_imm(Cc, E1, E2, Intail, Ctx, Mod);
        false -> case (al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(E2, Ctx, Mod))) of
            true -> xa_cg_inline_cmp_fast(Cc, E1, E2, Intail, Ctx, Mod);
            false -> Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
            Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            Lp3 = xa_cmod_label(".Ln", al_cdr(Lp2)),
            Lnan = al_car(Lp3),
            M4 = xa_emit(al_cdr(Lp3), mov_rr(0, 7)),
            M5 = xa_emit(M4, or_rr(0, 6)),
            M6 = xa_emit(M5, test_ri(0, 7)),
            M7 = xa_emit(M6, jcc("ne", Lslow)),
            M8 = xa_emit(M7, cmp_rr(7, 6)),
            M9 = xa_emit_bool_cmov(Cc, M8),
            M10 = xa_emit(M9, label(Ldone)),
            M11 = xa_cmod_emit_cold([0, Lslow], M10),
            M12 = xa_cmod_emit_cold([9, xa_cmp_callee(Cc)], M11),
            M12a = xa_cmod_emit_cold([10, 0, 2], M12),
            M12b = xa_cmod_emit_cold([5, "e", Lnan], M12a),
            M13 = xa_cmod_emit_cold([10, 0, 0], M12b),
            M14 = xa_emit_bool_cmov_cold(Cc, M13),
            M15 = xa_cmod_emit_cold([7, Ldone], M14),
            M16 = xa_cmod_emit_cold([0, Lnan], M15),
            M17 = xa_cmod_emit_cold([4, 0, 7], M16),
            M18 = xa_cmod_emit_cold([7, Ldone], M17),
            [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M18)]
        end
    end.

%% Fast path for value-producing numeric comparisons when both operands are statically proven fixnums.
xa_cg_inline_cmp_fast(Cc, E1, E2, Intail, Ctx, Mod) ->
    Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
    M1 = xa_emit(al_cdr(Pr), cmp_rr(7, 6)),
    M2 = xa_emit_bool_cmov(Cc, M1),
    [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M2)].

%% Compile value-producing numeric comparison against a small fixnum immediate with cold `rt_cmp` fallback for non-fixnums.
xa_cg_inline_cmp_imm(Cc, E1, K, Intail, Ctx, Mod) ->
    case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
        true -> xa_cg_inline_cmp_imm_fast(Cc, E1, K, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(E1, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            K8 = (K * 8),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp2), test_ri(0, 7)), jcc("ne", Lslow), cmp_ri(0, K8), xa_emit_bool_cmov(Cc), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([4, 6, K8]), xa_cmod_emit_cold([9, "rt_cmp"]), xa_cmod_emit_cold([10, 0, 0]), xa_emit_bool_cmov_cold(Cc), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))]
    end.

%% Fast path for value-producing immediate comparison when the operand is statically proven to be a fixnum.
xa_cg_inline_cmp_imm_fast(Cc, E1, K, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(E1, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    K8 = (K * 8),
    _Th1 = xa_emit(al_cdr(R1), cmp_ri(0, K8)),
    _Th2 = xa_emit_bool_cmov(Cc, _Th1),
    _Th3 = xa_finish_tail(Intail, Ctx1, _Th2),
    [Ctx1 | _Th3].

%% Check whether an integer literal's shifted tagged value (`n * 8`) fits in a signed 32-bit x86-64 immediate.
xa_small_fix_imm_p(Expr) ->
    case al_null(is_number(Expr)) of
        true -> nil;
        false -> ((Expr >= -268435456) andalso (Expr =< 268435455))
    end.

%% Compute the bit length of a non-negative integer for magic-multiplier constant-division codegen.
xa_bit_len_loop(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_bit_len_loop(al_div(N, 2), (Acc + 1))
    end.

%% Compute `2^k` by repeated doubling for magic-multiplier constant-division codegen.
xa_pow2_n_loop(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_pow2_n_loop((K - 1), (Acc * 2))
    end.

%% Compile `/` or `mod` via constant folding, power-of-two shift/mask, Granlund-Montgomery magic multiply, or `rt_div2`/`rt_mod2`.
xa_cg_arith_divmod(Ismod, E1, E2, Intail, Ctx, Mod) ->
    case (is_number(E1) andalso is_number(E2) andalso (not (E2 =:= 0))) of
        true -> xa_cg_fold_divmod(Ismod, E1, E2, Intail, Ctx, Mod);
        false ->
            P2 = xa_pow2_exp(E2),
            case al_null((P2 =:= nil orelse P2 =:= [])) of
                true -> xa_cg_divmod_pow2(Ismod, E1, E2, P2, Intail, Ctx, Mod);
                false -> case (is_number(E2) andalso (E2 >= 1) andalso (E2 =< 2147483647)) of
                    true -> xa_cg_divmod_posconst(Ismod, E1, E2, Intail, Ctx, Mod);
                    false -> case al_truthy(Ismod) of
                        true -> xa_cg_fixed2("rt_mod2", [E1, E2], Intail, Ctx, Mod);
                        false -> xa_cg_fixed2("rt_div2", [E1, E2], Intail, Ctx, Mod)
                    end
                end
            end
    end.

%% Constant-fold integer division or modulo when both operands are numeric literals (divisor non-zero).
xa_cg_fold_divmod(Ismod, N1, N2, Intail, Ctx, Cmod) ->
    case al_truthy(Ismod) of
        true -> xa_cg_fold_const(al_mod(N1, N2), Intail, Ctx, Cmod);
        false -> xa_cg_fold_const(al_div(N1, N2), Intail, Ctx, Cmod)
    end.

%% Compile division or modulo by a constant power of two with a fixnum fast path and cold `rt_div2`/`rt_mod2` fallback.
xa_cg_divmod_pow2(Ismod, E1, D, K, Intail, Ctx, Mod) ->
    case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
        true -> xa_cg_divmod_pow2_fast(Ismod, E1, D, K, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(E1, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M1 = xa_emit(al_cdr(Lp2), test_ri(0, 7)),
            M2 = xa_emit(M1, jcc("ne", Lslow)),
            M3 = xa_cg_divmod_pow2_body(Ismod, D, K, M2),
            M4 = xa_emit(M3, label(Ldone)),
            M5 = xa_cmod_emit_cold([0, Lslow], M4),
            M6 = xa_cmod_emit_cold([1, 7, 0], M5),
            D8 = (D * 8),
            M7 = xa_cmod_emit_cold([4, 6, D8], M6),
            case al_truthy(Ismod) of
                true -> xa_cg_divmod_finish_cold("rt_mod2", Ldone, Intail, Ctx1, M7);
                false -> xa_cg_divmod_finish_cold("rt_div2", Ldone, Intail, Ctx1, M7)
            end
    end.

%% Fast path for power-of-two division or modulo when the dividend is statically proven to be a fixnum.
xa_cg_divmod_pow2_fast(Ismod, E1, D, K, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(E1, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M1 = xa_cg_divmod_pow2_body(Ismod, D, K, al_cdr(R1)),
    [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)].

%% Emit shift/mask instructions for tagged fixnum floor-division or modulo by `2^k`.
xa_cg_divmod_pow2_body(Ismod, D, K, Mod) ->
    case (Ismod =:= nil orelse Ismod =:= []) of
        true -> xa_cg_div_pow2_body(K, Mod);
        false -> case (K =< 28) of
            true -> xa_cg_mod_pow2_mask(D, Mod);
            false -> Sh = (61 - K),
            M1 = xa_emit(Mod, shl_ri(0, Sh)),
            xa_emit(M1, shr_ri(0, Sh))
        end
    end.

%% Emit tagged fixnum arithmetic right-shift by `k` followed by tag-bit clear (`and rax, -8`) for floor division by `2^k`.
xa_cg_div_pow2_body(K, Mod) ->
    M1 = xa_emit(Mod, sar_ri(0, K)),
    xa_emit(M1, and_ri(0, -8)).

%% Emit single-instruction bitmask (`and rax, (d-1)*8`) for tagged fixnum modulo by a small power of two.
xa_cg_mod_pow2_mask(D, Mod) ->
    Dm1 = (D - 1),
    Mask = (Dm1 * 8),
    xa_emit(Mod, and_ri(0, Mask)).

%% Compile division or modulo by a positive 32-bit constant via magic multiplication with cold fallback for non-fixnums.
xa_cg_divmod_posconst(Ismod, E1, D, Intail, Ctx, Mod) ->
    case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
        true -> xa_cg_divmod_posconst_fast(Ismod, E1, D, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(E1, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M1 = xa_emit(al_cdr(Lp2), test_ri(0, 7)),
            M2 = xa_emit(M1, jcc("ne", Lslow)),
            M3 = xa_cg_divmod_posconst_body(Ismod, D, M2),
            M4 = xa_emit(M3, label(Ldone)),
            M5 = xa_cmod_emit_cold([0, Lslow], M4),
            M6 = xa_cmod_emit_cold([1, 7, 0], M5),
            D8 = (D * 8),
            M7 = xa_cmod_emit_cold([4, 6, D8], M6),
            case al_truthy(Ismod) of
                true -> xa_cg_divmod_finish_cold("rt_mod2", Ldone, Intail, Ctx1, M7);
                false -> xa_cg_divmod_finish_cold("rt_div2", Ldone, Intail, Ctx1, M7)
            end
    end.

%% Fast path for positive-constant division/modulo when the dividend is statically proven to be a fixnum.
xa_cg_divmod_posconst_fast(Ismod, E1, D, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(E1, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M1 = xa_cg_divmod_posconst_body(Ismod, D, al_cdr(R1)),
    [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)].

%% Emit optional post-multiply arithmetic right shift on `rdx` when the magic-division shift count is positive.
xa_cg_opt_sar_rdx(Sh, Mod) ->
    case (Sh =< 0) of
        true -> Mod;
        false -> xa_emit(Mod, sar_ri(2, Sh))
    end.

%% Compute the 64-bit magic multiplier and emit `imul` + floor-division/modulo adjustment for a positive constant divisor.
xa_cg_divmod_posconst_body(Ismod, D, Mod) ->
    case ((D =:= 1) andalso al_truthy(Ismod)) of
        true -> xa_emit(Mod, mov_ri(0, 0));
        false -> case (D =:= 1) of
            true -> Mod;
            false -> Dm1 = (D - 1),
            Bl = xa_bit_len_loop(Dm1, 0),
            Sh = (Bl - 2),
            K64 = (64 + Sh),
            P2 = xa_pow2_n_loop(K64, 1),
            Qm = al_div(P2, D),
            Magic = (Qm + 1),
            M1 = xa_emit(Mod, sar_ri(0, 3)),
            M2 = xa_emit(M1, mov_rr(8, 0)),
            M3 = xa_emit(M2, mov_ri(1, Magic)),
            M4 = xa_emit(M3, imul_r(1)),
            M5 = xa_cg_opt_sar_rdx(Sh, M4),
            case al_truthy(Ismod) of
                true -> xa_cg_magic_mod_tail_by(D, M5);
                false -> xa_cg_magic_div_tail_by(D, M5)
            end
        end
    end.

%% Finish magic-multiplier modulo by subtracting `q * d` and adjusting in a cold path if the remainder overshoots `d`.
xa_cg_magic_mod_tail_by(D, Mod) ->
    Lp1 = xa_cmod_label(".Lm", Mod),
    Ladj = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lk", al_cdr(Lp1)),
    Lok = al_car(Lp2),
    xa_emit(xa_emit(al_cdr(Lp2), imul_rri(0, 2, D)), sub_rr(8, 0), cmp_ri(8, D), jcc("ge", Ladj), label(Lok), mov_rr(0, 8), shl_ri(0, 3), xa_cmod_emit_cold([0, Ladj]), xa_cmod_emit_cold([12, 8, D]), xa_cmod_emit_cold([7, Lok])).

%% Finish magic-multiplier floor division with a cold-path fixup when the negative dividend remainder reaches `d`.
xa_cg_magic_div_tail_by(D, Mod) ->
    Lp1 = xa_cmod_label(".Lm", Mod),
    Lneg = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lk", al_cdr(Lp1)),
    Lok = al_car(Lp2),
    xa_emit(xa_emit(al_cdr(Lp2), cmp_ri(8, 0)), jcc("l", Lneg), label(Lok), mov_rr(0, 2), shl_ri(0, 3), xa_cmod_emit_cold([0, Lneg]), xa_cmod_emit_cold([77, 0, 2, D]), xa_cmod_emit_cold([24, 8, 0]), xa_cmod_emit_cold([10, 8, D]), xa_cmod_emit_cold([5, "l", Lok]), xa_cmod_emit_cold([11, 2, 1]), xa_cmod_emit_cold([7, Lok])).

%% Append the cold slow-path call (`rt_div2` or `rt_mod2`) and jump back to `ldone`.
xa_cg_divmod_finish_cold(Slbl, Ldone, Intail, Ctx, Mod) ->
    _Th1 = Mod,
    _Th2 = xa_cmod_emit_cold([9, Slbl], _Th1),
    _Th3 = xa_cmod_emit_cold([7, Ldone], _Th2),
    _Th4 = xa_finish_tail(Intail, Ctx, _Th3),
    [Ctx | _Th4].

%% Compile unary `(+ x)` / `(* x)` with a runtime fixnum/bignum tag check unless statically proven a fixnum.
xa_cg_num1_checked(Arg, Intail, Ctx, Mod) ->
    case al_truthy(xa_expr_fixnum_p(Arg, Ctx, Mod)) of
        true -> xa_cg_expr(Arg, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp = xa_cmod_label(".Ln", al_cdr(R1)),
            Lok = al_car(Lp),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp), test_ri(0, 7)), jcc("e", Lok), lea_rm(1, 0, -6), test_ri(1, 7), jcc("ne", "rt_err_type"), label(Lok), xa_finish_tail(Intail, Ctx1))]
    end.

%% Compile n-ary `+` (0-arg -> `0`, 1-arg checked identity, 2-arg inline add, >2 left-folded).
xa_cg_arith_add(Args, Intail, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_ri(0, 0)))];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_num1_checked(al_car(Args), Intail, Ctx, Mod);
            false -> case al_null(al_cdr(al_cdr(Args))) of
                true -> xa_cg_add2(al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                false -> Fold = ['+', al_car(Args), al_nth(1, Args)],
                xa_cg_arith_add([Fold | al_cdr(al_cdr(Args))], Intail, Ctx, Mod)
            end
        end
    end.

%% Compile binary `+` via constant folding, small-immediate add, or binary fixnum add with cold `rt_add2` fallback.
xa_cg_add2(E1, E2, Intail, Ctx, Mod) ->
    case (is_number(E1) andalso is_number(E2)) of
        true -> xa_cg_fold_const((E1 + E2), Intail, Ctx, Mod);
        false -> case al_truthy(xa_small_fix_imm_p(E2)) of
            true -> xa_cg_addsub_imm(11, "rt_add2", E1, E2, Intail, Ctx, Mod);
            false -> case al_truthy(xa_small_fix_imm_p(E1)) of
                true -> xa_cg_addsub_imm(11, "rt_add2", E2, E1, Intail, Ctx, Mod);
                false -> xa_cg_binfix(23, "rt_add2", E1, E2, Intail, Ctx, Mod)
            end
        end
    end.

%% Emit a constant-folded integer result into rax and apply tail handling.
xa_cg_fold_const(Val, Intail, Ctx, Mod) ->
    M1 = xa_cg_int(Val, Mod),
    [Ctx | xa_finish_tail(Intail, Ctx, M1)].

%% Compile n-ary `-` (0-arg arity error, 1-arg `rt_neg`, 2-arg inline sub, >2 left-folded).
xa_cg_arith_sub(Args, Intail, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, call("rt_err_arity")))];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_fixed1("rt_neg", Args, Intail, Ctx, Mod);
            false -> case al_null(al_cdr(al_cdr(Args))) of
                true -> xa_cg_sub2(al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                false -> Fold = ['-', al_car(Args), al_nth(1, Args)],
                xa_cg_arith_sub([Fold | al_cdr(al_cdr(Args))], Intail, Ctx, Mod)
            end
        end
    end.

%% Compile binary `-` via constant folding, small-immediate subtract, or binary fixnum sub with cold `rt_sub2` fallback.
xa_cg_sub2(E1, E2, Intail, Ctx, Mod) ->
    case (is_number(E1) andalso is_number(E2)) of
        true -> xa_cg_fold_const((E1 - E2), Intail, Ctx, Mod);
        false -> case al_truthy(xa_small_fix_imm_p(E2)) of
            true -> xa_cg_addsub_imm(12, "rt_sub2", E1, E2, Intail, Ctx, Mod);
            false -> xa_cg_binfix(24, "rt_sub2", E1, E2, Intail, Ctx, Mod)
        end
    end.

%% Compile n-ary `*` (0-arg -> `1`, 1-arg checked identity, 2-arg inline mul, >2 left-folded).
xa_cg_arith_mul(Args, Intail, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_ri(0, 8)))];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_num1_checked(al_car(Args), Intail, Ctx, Mod);
            false -> case al_null(al_cdr(al_cdr(Args))) of
                true -> xa_cg_mul2(al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                false -> Fold = ['*', al_car(Args), al_nth(1, Args)],
                xa_cg_arith_mul([Fold | al_cdr(al_cdr(Args))], Intail, Ctx, Mod)
            end
        end
    end.

%% Check whether an integer literal is within the range usable for inline constant-multiplier codegen.
xa_mul_const_ok_p(Expr) ->
    case al_null(is_number(Expr)) of
        true -> nil;
        false -> ((Expr >= -2147483648) andalso (Expr =< 4294967295))
    end.

%% Compile binary `*` via constant folding, constant multiply, or inline tagged `imul` with overflow/tag fallback to `rt_mul2`.
xa_cg_mul2(E1, E2, Intail, Ctx, Mod) ->
    case (is_number(E1) andalso is_number(E2)) of
        true -> xa_cg_fold_const((E1 * E2), Intail, Ctx, Mod);
        false -> case al_truthy(xa_mul_const_ok_p(E2)) of
            true -> xa_cg_mul_const_on(E1, E2, Intail, Ctx, Mod);
            false -> case al_truthy(xa_mul_const_ok_p(E1)) of
                true -> xa_cg_mul_const_on(E2, E1, Intail, Ctx, Mod);
                false -> case (al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(E2, Ctx, Mod))) of
                    true -> xa_cg_mul2_fast_on(E1, E2, Intail, Ctx, Mod);
                    false -> Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
                    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
                    Lslow = al_car(Lp1),
                    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
                    Ldone = al_car(Lp2),
                    M4 = xa_emit(al_cdr(Lp2), mov_rr(0, 7)),
                    M5 = xa_emit(M4, or_rr(0, 6)),
                    M6 = xa_emit(M5, test_ri(0, 7)),
                    M7 = xa_emit(M6, jcc("ne", Lslow)),
                    M8 = xa_emit(M7, mov_rr(0, 7)),
                    M9 = xa_emit(M8, sar_ri(0, 3)),
                    M10 = xa_emit(M9, imul_rr(0, 6)),
                    M11 = xa_emit(M10, jcc("o", Lslow)),
                    M12 = xa_emit(M11, label(Ldone)),
                    M13 = xa_cmod_emit_cold([0, Lslow], M12),
                    M14 = xa_cmod_emit_cold([9, "rt_mul2"], M13),
                    M15 = xa_cmod_emit_cold([7, Ldone], M14),
                    [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M15)]
                end
            end
        end
    end.

%% Fast path for binary `*` on two proven fixnums: skip tag checks and trap only signed overflow to `rt_mul2`.
xa_cg_mul2_fast_on(E1, E2, Intail, Ctx, Mod) ->
    Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    M8 = xa_emit(al_cdr(Lp2), mov_rr(0, 7)),
    M9 = xa_emit(M8, sar_ri(0, 3)),
    M10 = xa_emit(M9, imul_rr(0, 6)),
    M11 = xa_emit(M10, jcc("o", Lslow)),
    M12 = xa_emit(M11, label(Ldone)),
    M13 = xa_cmod_emit_cold([0, Lslow], M12),
    M14 = xa_cmod_emit_cold([9, "rt_mul2"], M13),
    M15 = xa_cmod_emit_cold([7, Ldone], M14),
    [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M15)].

%% Compile `*` with one constant factor via inline `imul` and cold `rt_mul2` fallback on non-fixnum or overflow.
xa_cg_mul_const_on(E1, K, Intail, Ctx, Mod) ->
    case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
        true -> xa_cg_mul_const_fast_on(E1, K, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(E1, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M1 = xa_emit(al_cdr(Lp2), mov_rr(7, 0)),
            M2 = xa_emit(M1, test_ri(0, 7)),
            M3 = xa_emit(M2, jcc("ne", Lslow)),
            M4 = xa_cg_mul_const_body(K, Lslow, M3),
            M5 = xa_emit(M4, label(Ldone)),
            M6 = xa_cmod_emit_cold([0, Lslow], M5),
            K8 = (K * 8),
            _Th1 = M6,
            _Th2 = xa_cmod_emit_cold([4, 6, K8], _Th1),
            _Th3 = xa_cmod_emit_cold([9, "rt_mul2"], _Th2),
            _Th4 = xa_cmod_emit_cold([7, Ldone], _Th3),
            _Th5 = xa_finish_tail(Intail, Ctx1, _Th4),
            [Ctx1 | _Th5]
    end.

%% Fast path for multiplying a proven fixnum by a constant (handling `0`, `1`, and overflow-checked `imul`).
xa_cg_mul_const_fast_on(E1, K, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(E1, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = al_cdr(R1),
    case (K =:= 1) of
        true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, M0)];
        false -> case (K =:= 0) of
            true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, xa_emit(M0, mov_ri(0, 0)))];
            false -> Lp1 = xa_cmod_label(".Ls", M0),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M1 = xa_emit(al_cdr(Lp2), mov_rr(7, 0)),
            M4 = xa_cg_mul_const_body(K, Lslow, M1),
            M5 = xa_emit(M4, label(Ldone)),
            M6 = xa_cmod_emit_cold([0, Lslow], M5),
            K8 = (K * 8),
            _Th1 = M6,
            _Th2 = xa_cmod_emit_cold([4, 6, K8], _Th1),
            _Th3 = xa_cmod_emit_cold([9, "rt_mul2"], _Th2),
            _Th4 = xa_cmod_emit_cold([7, Ldone], _Th3),
            _Th5 = xa_finish_tail(Intail, Ctx1, _Th4),
            [Ctx1 | _Th5]
        end
    end.

%% Emit the core constant multiply instruction (`mov 0`, no-op for `1`, `imul-rri`, or 64-bit `imul-rr`) with overflow jump.
xa_cg_mul_const_body(K, Lslow, Mod) ->
    case (K =:= 0) of
        true -> xa_emit(Mod, mov_ri(0, 0));
        false -> case (K =:= 1) of
            true -> Mod;
            false -> case al_truthy(xa_i32_fits(K)) of
                true -> M1 = xa_emit(Mod, imul_rri(0, 0, K)),
                xa_emit(M1, jcc("o", Lslow));
                false -> xa_emit(Mod, mov_ri(1, K), imul_rr(0, 1), jcc("o", Lslow))
            end
        end
    end.

%% Compile binary `+`/`-` with a small immediate, checking fixnum tag and signed overflow with cold slow-path fallback.
xa_cg_addsub_imm(Op, Slowlbl, E1, K, Intail, Ctx, Mod) ->
    case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
        true -> xa_cg_addsub_imm_fast(Op, Slowlbl, E1, K, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(E1, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            K8 = (K * 8),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp2), mov_rr(7, 0)), test_ri(0, 7), jcc("ne", Lslow), xa_cmod_emit([Op, 0, K8]), jcc("o", Lslow), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([4, 6, K8]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))]
    end.

%% Fast path for adding/subtracting a small immediate on a proven fixnum (eliding `+ 0` and tag check, keeping overflow check).
xa_cg_addsub_imm_fast(Op, Slowlbl, E1, K, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(E1, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = al_cdr(R1),
    case (K =:= 0) of
        true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, M0)];
        false ->
            Lp1 = xa_cmod_label(".Ls", M0),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            K8 = (K * 8),
            [Ctx1 | xa_emit(xa_emit(al_cdr(Lp2), mov_rr(7, 0)), xa_cmod_emit([Op, 0, K8]), jcc("o", Lslow), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([4, 6, K8]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))]
    end.

%% Compile binary fixnum add/sub checking both tags and signed overflow with cold fallback to `rt_add2`/`rt_sub2`.
xa_cg_binfix(Op, Slowlbl, E1, E2, Intail, Ctx, Mod) ->
    case (al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) andalso al_truthy(xa_expr_fixnum_p(E2, Ctx, Mod))) of
        true -> xa_cg_binfix_fast(Op, Slowlbl, E1, E2, Intail, Ctx, Mod);
        false ->
            Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
            Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M4 = xa_emit(al_cdr(Lp2), mov_rr(0, 7)),
            M5 = xa_emit(M4, or_rr(0, 6)),
            M6 = xa_emit(M5, test_ri(0, 7)),
            M7 = xa_emit(M6, jcc("ne", Lslow)),
            M8 = xa_emit(M7, mov_rr(0, 7)),
            M9 = xa_cmod_emit([Op, 0, 6], M8),
            M10 = xa_emit(M9, jcc("o", Lslow)),
            M11 = xa_emit(M10, label(Ldone)),
            M12 = xa_cmod_emit_cold([0, Lslow], M11),
            M13 = xa_cmod_emit_cold([9, Slowlbl], M12),
            M14 = xa_cmod_emit_cold([7, Ldone], M13),
            [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M14)]
    end.

%% Fast path for binary add/sub on two proven fixnums, checking only signed overflow.
xa_cg_binfix_fast(Op, Slowlbl, E1, E2, Intail, Ctx, Mod) ->
    Pr = xa_cg_pair_args(E1, E2, Ctx, Mod),
    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
    Ldone = al_car(Lp2),
    M8 = xa_emit(al_cdr(Lp2), mov_rr(0, 7)),
    M9 = xa_cmod_emit([Op, 0, 6], M8),
    M10 = xa_emit(M9, jcc("o", Lslow)),
    M11 = xa_emit(M10, label(Ldone)),
    M12 = xa_cmod_emit_cold([0, Lslow], M11),
    M13 = xa_cmod_emit_cold([9, Slowlbl], M12),
    M14 = xa_cmod_emit_cold([7, Ldone], M13),
    [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M14)].

%% Map extra multi-value return indices 4..7 to their thread-local GC-rooted spill offsets in `gs:[232..256]`.
xa_mv_root_off(Idx) ->
    case (Idx =:= 4) of
        true -> 232;
        false -> case (Idx =:= 5) of
            true -> 240;
            false -> case (Idx =:= 6) of
                true -> 248;
                false -> case (Idx =:= 7) of
                    true -> 256;
                    false -> error("values: more than 8 return values not supported")
                end
            end
        end
    end.

%% Finalize `(values ...)` according to caller position (scalar drop, tail return, mv-let direct, or normal single-value).
xa_cg_values_finish(Nv, Intail, Ctx, Mod) ->
    case ((Intail =:= true) andalso al_truthy(xa_cg_scalar_return_p(Ctx, Mod))) of
        true -> [Ctx | xa_finish_tail(true, Ctx, Mod)];
        false -> case (Intail =:= true) of
            true -> xa_cg_values_finish_tail(Nv, Ctx, Mod);
            false -> case (Intail =:= 2) of
                true -> xa_cg_values_finish_mv(Nv, Ctx, Mod);
                false -> [Ctx | Mod]
            end
        end
    end.

%% Publish the multi-value frame marker (`gs:[224] = rsp`) and count (`gs:[216] = nv`) for an enclosing `mv-let`.
xa_cg_values_finish_mv(Nv, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, mov_gsr(224, 4), mov_ri(9, Nv), mov_gsr(216, 9))].

%% Tear down a non-leaf frame and stamp `gs:[224]` with the caller's post-`ret` `rsp` so `mv-let` recognizes the multi-value return.
xa_cg_values_finish_tail(Nv, Ctx, Mod) ->
    Rg = xa_cmod_retguard(Mod),
    Mg = case (Rg =:= nil orelse Rg =:= []) of
        true -> Mod;
        false -> xa_cg_emit_type_guard(Rg, 0, 11, 10, nil, Mod)
    end,
    case al_truthy(xa_fnctx_xfcleaf(Ctx)) of
        true -> xa_cg_values_finish_leaf(Nv, Ctx, Mg);
        false -> [Ctx | xa_emit(Mg, xa_emit_prof_exit_in(Ctx), mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), lea_rm(9, 4, 8), mov_gsr(224, 9), mov_ri(9, Nv), mov_gsr(216, 9), ret())]
    end.

%% Publish multi-value metadata for a leaf function returning directly via `ret`.
xa_cg_values_finish_leaf(Nv, Ctx, Mod) ->
    [Ctx | xa_emit(Mod, lea_rm(9, 4, 8), mov_gsr(224, 9), mov_ri(9, Nv), mov_gsr(216, 9), ret())].

%% Load spilled `(values ...)` results into return registers (`rax`, `rdx`, `rcx`, `r8`) and extra TLS slots (indices 4..7).
xa_cg_values_load_regs_from(Base, Nv, Idx, Mod) ->
    case (Idx >= Nv) of
        true -> Mod;
        false ->
            Sl = (Base + Idx),
            Off = xa_slot_off(Sl),
            case (Idx =:= 0) of
                true -> xa_cg_values_load_regs_from(Base, Nv, 1, xa_emit(Mod, mov_rm(0, 5, Off)));
                false -> case (Idx =:= 1) of
                    true -> xa_cg_values_load_regs_from(Base, Nv, 2, xa_emit(Mod, mov_rm(2, 5, Off)));
                    false -> case (Idx =:= 2) of
                        true -> xa_cg_values_load_regs_from(Base, Nv, 3, xa_emit(Mod, mov_rm(1, 5, Off)));
                        false -> case (Idx =:= 3) of
                            true -> xa_cg_values_load_regs_from(Base, Nv, 4, xa_emit(Mod, mov_rm(8, 5, Off)));
                            false -> case (Idx =< 7) of
                                true -> xa_cg_values_load_extra_from(Base, Off, Nv, Idx, Mod);
                                false -> error("values: more than 8 return values not supported")
                            end
                        end
                    end
                end
            end
    end.

%% Store a 5th-8th multi-value result from its stack spill slot into its TLS GC-rooted slot.
xa_cg_values_load_extra_from(Base, Off, Nv, Idx, Mod) ->
    xa_emit(Mod, mov_rm(11, 5, Off), mov_gsr(xa_mv_root_off(Idx), 11), xa_cg_values_load_regs_from(Base, Nv, (Idx + 1))).

%% Compile `(values e0 ...)` supporting 0-8 return values with fast paths for 0, 1, and 2-with-atomic-second arguments.
xa_cg_values(Args, Intail, Ctx, Mod) ->
    Nv = xa_list_len(Args),
    case (Nv > 8) of
        true -> error("values: more than 8 return values not supported");
        false -> case (Nv =:= 0) of
            true -> xa_cg_values_finish(0, Intail, Ctx, xa_emit(Mod, mov_ri(0, 7)));
            false -> case (Nv =:= 1) of
                true -> xa_cg_values1(al_car(Args), Intail, Ctx, Mod);
                false -> case ((Nv =:= 2) andalso al_truthy(xa_atom_in_p(al_nth(1, Args), Ctx))) of
                    true -> xa_cg_values2_atom(al_car(Args), al_nth(1, Args), Intail, Ctx, Mod);
                    false -> Saved = xa_fnctx_xfcslot(Ctx),
                    Sp = xa_ctx_alloc_slots(Nv, Ctx),
                    Base = al_car(Sp),
                    Ctx1 = al_cdr(Sp),
                    Ev = xa_cg_eval_args_to_slots(Args, Base, Ctx1, Mod),
                    Ctx2 = xa_ctx_restore_car(Saved, Ev),
                    M1 = xa_cg_values_load_regs_from(Base, Nv, 0, al_cdr(Ev)),
                    xa_cg_values_finish(Nv, Intail, Ctx2, M1)
                end
            end
        end
    end.

%% Fast path for 2-value `(values e0 a1)` when `a1` is atomic, loading `a1` directly into `rdx` without spilling.
xa_cg_values2_atom(E0, A1, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Rr = xa_cg_expr(E0, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, Rr),
    M1 = xa_emit_atom_into(A1, 2, Ctx1, al_cdr(Rr)),
    xa_cg_values_finish(2, Intail, Ctx1, M1).

%% Fast path for 1-value `(values e0)` avoiding stack spill slots.
xa_cg_values1(Arg, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Rr = xa_cg_expr(Arg, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, Rr),
    xa_cg_values_finish(1, Intail, Ctx1, al_cdr(Rr)).

%% Map secondary multi-value indices 1..3 to their ABI return registers (`rdx`, `rcx`, `r8`).
xa_cg_mvlet_val_reg(Idx) ->
    case (Idx =:= 1) of
        true -> 2;
        false -> case (Idx =:= 2) of
            true -> 1;
            false -> 8
        end
    end.

%% Load the `idx`-th multi-value result into `dst`, defaulting missing values (when `r10 < idx + 1`) to `nil` (7).
xa_cg_mvlet_load_into(Idx, Dst, Mod) ->
    case (Idx =:= 0) of
        true -> xa_emit(Mod, mov_rr(Dst, 0));
        false -> case (Idx =< 3) of
            true -> Src = xa_cg_mvlet_val_reg(Idx),
            Need = (Idx + 1),
            xa_emit(Mod, mov_ri(Dst, 7), cmp_ri(10, Need), cmovcc("ge", Dst, Src));
            false -> case (Idx =< 7) of
                true -> Lp = xa_cmod_label(".Lmvs", Mod),
                Lskip = al_car(Lp),
                M0 = xa_emit(al_cdr(Lp), mov_ri(Dst, 7)),
                Need_1 = (Idx + 1),
                xa_emit(M0, cmp_ri(10, Need_1), jcc("l", Lskip), mov_rgs(Dst, xa_mv_root_off(Idx)), label(Lskip));
                false -> xa_emit(Mod, mov_ri(Dst, 7))
            end
        end
    end.

%% Store one dynamic multi-value result into its target local stack slot, defaulting missing values to `nil`.
xa_cg_mvlet_store_one(Idx, Sl, Mod) ->
    Off = xa_slot_off(Sl),
    case (Idx =:= 0) of
        true -> xa_emit(Mod, mov_mr(5, Off, 0));
        false ->
            M1 = xa_cg_mvlet_load_into(Idx, 11, Mod),
            xa_emit(M1, mov_mr(5, Off, 11))
    end.

%% Return the ABI register (`rax`/`rdx`/`rcx`/`r8`) holding result `idx` for exact-arity `-O2` `mv-let`.
xa_cg_mvlet_exact_src(Idx) ->
    case (Idx =:= 0) of
        true -> 0;
        false -> xa_cg_mvlet_val_reg(Idx)
    end.

%% Store an `mv-let` result into a stack slot either directly (exact-arity fast path) or with runtime count checking.
xa_cg_mvlet_emit_slot(Exactp, Idx, Sl, Mod) ->
    case al_truthy(Exactp) of
        true -> xa_emit(Mod, mov_mr(5, xa_slot_off(Sl), xa_cg_mvlet_exact_src(Idx)));
        false -> xa_cg_mvlet_store_one(Idx, Sl, Mod)
    end.

%% Move an `mv-let` result into a callee-saved register either directly (exact-arity fast path) or with runtime count checking.
xa_cg_mvlet_emit_reg(Exactp, Idx, Reg, Mod) ->
    case al_truthy(Exactp) of
        true ->
            Src = xa_cg_mvlet_exact_src(Idx),
            case (Reg =:= Src) of
                true -> Mod;
                false -> xa_emit(Mod, mov_rr(Reg, Src))
            end;
        false -> xa_cg_mvlet_load_into(Idx, Reg, Mod)
    end.

%% Assign `mv-let` bound variables to free callee-saved registers or stack slots and emit moves from the MV return locations.
xa_cg_mvlet_store_loop(Exactp, Vars, Idx, Ctx, Mod, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> [lists:reverse(Acc), Ctx, Mod];
        false ->
            Vname = al_str(al_car(Vars)),
            Fregs = xa_fnctx_xfcfreeregs(Ctx),
            Isbox = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfcboxed(Ctx)))),
            Ismut = al_null(al_null(xa_avl_get(Vname, xa_fnctx_xfcmut(Ctx)))),
            case (al_null((Fregs =:= nil orelse Fregs =:= [])) andalso (Isbox =:= nil orelse Isbox =:= []) andalso (Ismut =:= nil orelse Ismut =:= [])) of
                true -> xa_cg_mvlet_store_reg(Exactp, Vname, Idx, al_car(Fregs), al_cdr(Fregs), al_cdr(Vars), Ctx, Mod, Acc);
                false ->
                    Sp = xa_ctx_alloc_slot(Ctx),
                    Sl = al_car(Sp),
                    Ctx1 = al_cdr(Sp),
                    M1 = xa_cg_mvlet_emit_slot(Exactp, Idx, Sl, Mod),
                    Loc = [1, Sl, 0],
                    Ent = [Vname, Loc, 0],
                    xa_cg_mvlet_store_loop(Exactp, al_cdr(Vars), (Idx + 1), Ctx1, M1, [Ent | Acc])
            end
    end.

%% Store one `mv-let` variable into a free callee-saved register and continue processing remaining bindings.
xa_cg_mvlet_store_reg(Exactp, Vname, Idx, Reg, Remregs, Remvars, Ctx, Mod, Acc) ->
    M1 = xa_cg_mvlet_emit_reg(Exactp, Idx, Reg, Mod),
    Ctx1 = xa_fnctx_upd(Ctx, ':freeregs', Remregs),
    Loc = [0, Reg, 0],
    Ent = [Vname, Loc, 0],
    xa_cg_mvlet_store_loop(Exactp, Remvars, (Idx + 1), Ctx1, M1, [Ent | Acc]).

%% Bind stored `mv-let` variables (invalidating shadowed FBIP uniqueness), compile the body, and restore outer scope.
xa_cg_mvlet_finish(Exactp, Vars, Body, Intail, Savedenv, Savedslot, Savedregs, Savedfix, Ctx1, M1) ->
    St = xa_cg_mvlet_store_loop(Exactp, Vars, 0, Ctx1, M1, nil),
    Pairs = al_car(St),
    Ctx2 = al_nth(1, St),
    M2 = al_nth(2, St),
    Ctx2u = xa_ctx_with_fix(Ctx2, xa_uq_shadow_fix_vars(Vars, xa_fnctx_xfcfix(Ctx2))),
    Bd = xa_cg_let_bind(Pairs, Ctx2u, M2),
    Ctx3 = al_car(Bd),
    M3 = al_cdr(Bd),
    Rb = xa_cg_seq(Body, Intail, Ctx3, M3),
    Ctx4 = begin
        _Rec = al_car(Rb),
        xa_fnctx_upd(_Rec, ':env', Savedenv, ':slot', Savedslot, ':freeregs', Savedregs, ':fix', Savedfix)
    end,
    [Ctx4 | al_cdr(Rb)].

%% Fast `-O2` `mv-let` path when the producer is statically proven to return the exact arity (1..4), skipping TLS MV protocol.
xa_cg_mvlet_exact(Vars, Prod, Body, Intail, Ctx, Mod) ->
    Savedenv = xa_fnctx_xfcenv(Ctx),
    Savedslot = xa_fnctx_xfcslot(Ctx),
    Savedregs = xa_fnctx_xfcfreeregs(Ctx),
    Savedfix = xa_fnctx_xfcfix(Ctx),
    Rp = xa_cg_expr(Prod, 3, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Savedslot, Rp),
    xa_cg_mvlet_finish(true, Vars, Body, Intail, Savedenv, Savedslot, Savedregs, Savedfix, Ctx1, al_cdr(Rp)).

%% General `mv-let` path using thread-local `gs:[224]`/`gs:[216]` frame-matched count validation and clearing `gs:[224]` after capture.
xa_cg_mvlet_tls(Vars, Prod, Body, Intail, Ctx, Mod) ->
    Savedenv = xa_fnctx_xfcenv(Ctx),
    Savedslot = xa_fnctx_xfcslot(Ctx),
    Savedregs = xa_fnctx_xfcfreeregs(Ctx),
    Savedfix = xa_fnctx_xfcfix(Ctx),
    M0 = xa_clear_mv_if2(2, Mod),
    Rp = xa_cg_expr(Prod, 2, Ctx, M0),
    Ctx1 = xa_ctx_restore_car(Savedslot, Rp),
    M1 = al_cdr(Rp),
    Lp = xa_cmod_label(".Lmvc", M1),
    Lsng = al_car(Lp),
    xa_emit(xa_emit(al_cdr(Lp), mov_ri(10, 1)), mov_rgs(9, 224), cmp_rr(9, 4), jcc("ne", Lsng), mov_rgs(10, 216), label(Lsng), mov_ri(9, 0), mov_gsr(224, 9), xa_cg_mvlet_finish(nil, Vars, Body, Intail, Savedenv, Savedslot, Savedregs, Savedfix, Ctx1)).

%% Compile `(mv-let (vars...) producer body...)`, selecting the register-only exact path at `-O2` or the general TLS protocol.
xa_cg_mvlet(Args, Intail, Ctx, Mod) ->
    Vars = al_car(Args),
    Prod = al_nth(1, Args),
    Body = al_cdr(al_cdr(Args)),
    Nv = xa_list_len(Vars),
    case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_cmod_trace_fn(Mod)) andalso (Nv >= 1) andalso (Nv =< 4) andalso al_truthy(xa_o2_exact_mv_p(Prod, Nv, Mod, xa_fnctx_xfcenv(Ctx)))) of
        true -> xa_cg_mvlet_exact(Vars, Prod, Body, Intail, Ctx, Mod);
        false -> xa_cg_mvlet_tls(Vars, Prod, Body, Intail, Ctx, Mod)
    end.

%% Normalize a `case` clause head (single datum or list of datums) into a flat list of match keys.
xa_case_norm_datums(Hd) ->
    case (Hd =:= nil orelse Hd =:= []) of
        true -> nil;
        false -> case (is_list(Hd) andalso Hd =/= []) of
            true -> Hd;
            false -> [Hd]
        end
    end.

%% Track distinct fixnum keys, min/max bounds, and arm mapping while checking whether a `case` qualifies for a dense jump table.
xa_case_dense_add_keys(Ks, Arm, State) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> State;
        false -> case al_null(al_car(State)) of
            true -> State;
            false -> K = al_car(Ks),
            case al_null(is_number(K)) of
                true -> [nil, 0, 0, 0, nil];
                false -> case al_null(xa_fixnum_fits(K)) of
                    true -> [nil, 0, 0, 0, nil];
                    false -> Cnt = al_nth(1, State),
                    Mink = al_nth(2, State),
                    Maxk = al_nth(3, State),
                    Kmap = al_nth(4, State),
                    Kstr = al_str(K),
                    case al_truthy(xa_sb_has_p(Kstr, Kmap)) of
                        true -> xa_case_dense_add_keys(al_cdr(Ks), Arm, State);
                        false ->
                            Nkmap = xa_sb_put(Kstr, Arm, Kmap),
                            case (Cnt =:= 0) of
                                true -> xa_case_dense_add_keys(al_cdr(Ks), Arm, [true, 1, K, K, Nkmap]);
                                false ->
                                    Nmin = Mink,
                                    case (K < Mink) of
                                        true -> xa_case_dense_add_keys(al_cdr(Ks), Arm, [true, (Cnt + 1), K, Maxk, Nkmap]);
                                        false -> case (K > Maxk) of
                                            true -> xa_case_dense_add_keys(al_cdr(Ks), Arm, [true, (Cnt + 1), Mink, K, Nkmap]);
                                            false -> xa_case_dense_add_keys(al_cdr(Ks), Arm, [true, (Cnt + 1), Nmin, Maxk, Nkmap])
                                        end
                                    end
                            end
                    end
                end
            end
        end
    end.

%% Scan `case` clauses to collect integer jump-table metadata, arm bodies, and any trailing default clause.
xa_case_scan_dense(Cls, Arm, State, Arms, Defbody) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [State, lists:reverse(Arms), Defbody];
        false ->
            Cl = al_car(Cls),
            Hd = al_car(Cl),
            Body = al_cdr(Cl),
            case al_truthy(xa_case_is_def_head_p(Hd)) of
                true -> [State, lists:reverse(Arms), [true | Body]];
                false ->
                    Ks = xa_case_norm_datums(Hd),
                    Nstate = xa_case_dense_add_keys(Ks, Arm, State),
                    xa_case_scan_dense(al_cdr(Cls), (Arm + 1), Nstate, [[Arm | Body] | Arms], Defbody)
            end
    end.

%% Emit the `.data` pointer table for a dense integer `case` jump table, filling gaps with the default label.
xa_case_emit_jtbl_data(Tid, Cur, Lim, Kmap, Dlbl, Mod) ->
    case (Cur >= Lim) of
        true -> Mod;
        false ->
            Arm = xa_sb_get_val(al_str(Cur), Kmap),
            case (Arm =:= nil orelse Arm =:= []) of
                true -> xa_case_emit_jtbl_data(Tid, (Cur + 1), Lim, Kmap, Dlbl, xa_cmod_emit_data([47, Dlbl], Mod));
                false ->
                    Albl = xa_cat3(xa_obj_sym(".Lcta_", Tid, Mod), "_", al_str(Arm)),
                    xa_case_emit_jtbl_data(Tid, (Cur + 1), Lim, Kmap, Dlbl, xa_cmod_emit_data([47, Albl], Mod))
            end
    end.

%% Emit labeled arm bodies for a jump-table `case` (used by both dense integer and perfect-hash symbol jump tables).
xa_case_emit_arms(Arms, Tid, Ldone, Intail, Ctx, Mod) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Ent = al_car(Arms),
            Arm = al_car(Ent),
            Body = al_cdr(Ent),
            Albl = xa_cat3(xa_obj_sym(".Lcta_", Tid, Mod), "_", al_str(Arm)),
            M1 = xa_emit(Mod, label(Albl)),
            Rb = xa_cg_seq(Body, Intail, Ctx, M1),
            Ctx1 = xa_ctx_restore_car(Saved, Rb),
            M2 = xa_cg_cond_jmpdone(Intail, Ldone, al_cdr(Rb)),
            xa_case_emit_arms(al_cdr(Arms), Tid, Ldone, Intail, Ctx1, M2)
    end.

%% Subtract the minimum key from the untagged discriminant in rax to zero-base the dense jump-table index.
xa_cg_case_sub_min(Mink, Mod) ->
    case (Mink =:= 0) of
        true -> Mod;
        false -> case al_truthy(xa_i32_fits(Mink)) of
            true -> xa_emit(Mod, sub_ri(0, Mink));
            false -> M1 = xa_emit(Mod, mov_ri(1, Mink)),
            xa_emit(M1, sub_rr(0, 1))
        end
    end.

%% Compile a dense integer `case` (`cnt >= 4`, `span <= 256`) into an O(1) bounds-checked indirect jump table.
xa_cg_case_jtbl(Keye, Mink, Span, Kmap, Arms, Defbody, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Idp = xa_cmod_next_id(Mod),
    Tid = al_car(Idp),
    M0 = al_cdr(Idp),
    Tlbl = xa_obj_sym(".Lctbl_", Tid, M0),
    Dlbl = xa_obj_sym(".Lctd_", Tid, M0),
    Ldp = xa_cmod_label(".Lce", M0),
    Ldone = al_car(Ldp),
    M1 = al_cdr(Ldp),
    Rk = xa_cg_expr(Keye, nil, Ctx, M1),
    Ctx1 = xa_ctx_restore_car(Saved, Rk),
    M2 = xa_emit(al_cdr(Rk), test_ri(0, 7)),
    M3 = xa_emit(M2, jcc("ne", Dlbl)),
    M4 = xa_emit(M3, sar_ri(0, 3)),
    M5 = xa_cg_case_sub_min(Mink, M4),
    M6 = xa_emit(M5, cmp_ri(0, Span)),
    M7 = xa_emit(M6, jcc("ae", Dlbl)),
    M8 = xa_emit(M7, lea_rip(1, Tlbl)),
    M9 = xa_emit(M8, mov_rx64(2, 1, 0)),
    M10 = xa_emit(M9, jmp_r(2)),
    M11 = xa_cmod_emit_data([50], M10),
    M12 = xa_cmod_emit_data([0, Tlbl], M11),
    Lim = (Mink + Span),
    M13 = xa_case_emit_jtbl_data(Tid, Mink, Lim, Kmap, Dlbl, M12),
    Ra = xa_case_emit_arms(Arms, Tid, Ldone, Intail, Ctx1, M13),
    Ctx2 = xa_ctx_restore_car(Saved, Ra),
    M14 = xa_emit(al_cdr(Ra), label(Dlbl)),
    Rd = xa_cg_case_def_body(Defbody, Intail, Ctx2, M14),
    Ctx3 = xa_ctx_restore_car(Saved, Rd),
    case (Intail =:= true) of
        true -> [Ctx3 | al_cdr(Rd)];
        false ->
            M15 = xa_emit(al_cdr(Rd), label(Ldone)),
            [Ctx3 | M15]
    end.

%% Emit the default arm of a jump-table `case`, returning `nil` (7) when no default clause is present.
xa_cg_case_def_body(Defbody, Intail, Ctx, Mod) ->
    case (Defbody =:= nil orelse Defbody =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_ri(0, 7)))];
        false -> xa_cg_seq(al_cdr(Defbody), Intail, Ctx, Mod)
    end.

%% Emit a match test for one datum in a sequential `case` chain (immediate, fixnum, symbol pointer eq, or `rt_equal_bool`).
xa_cg_case_cmp_one(Datum, Koff, Lhit, Ctx, Mod) ->
    case (Datum =:= nil orelse Datum =:= []) of
        true -> xa_cg_case_cmp_imm(7, Koff, Lhit, Mod);
        false -> case (is_number(Datum) andalso al_truthy(xa_small_fix_imm_p(Datum))) of
            true -> xa_cg_case_cmp_imm((Datum * 8), Koff, Lhit, Mod);
            false -> case (is_number(Datum) andalso al_truthy(xa_fixnum_fits(Datum))) of
                true -> xa_cg_case_cmp_eqreg(xa_cg_int_into(Datum, 6, Mod), Koff, Lhit);
                false -> case is_atom(Datum) of
                    true -> xa_cg_case_cmp_eqreg(xa_cg_sym_lit_into(al_str(Datum), 6, Mod), Koff, Lhit);
                    false -> xa_emit(Mod, xa_cg_quote_into(Datum, 6), mov_rm(7, 5, Koff), cmp_rr(7, 6), jcc("e", Lhit), call("rt_equal_bool"), cmp_ri(0, 0), jcc("ne", Lhit))
                end
            end
        end
    end.

%% Emit a stack-slot load and immediate comparison jumping to `lhit` on match.
xa_cg_case_cmp_imm(Imm, Koff, Lhit, Mod) ->
    xa_emit(Mod, mov_rm(0, 5, Koff), cmp_ri(0, Imm), jcc("e", Lhit)).

%% Emit a stack-slot load and register `eq` comparison against `rsi` jumping to `lhit` on match.
xa_cg_case_cmp_eqreg(Mod, Koff, Lhit) ->
    xa_emit(Mod, mov_rm(7, 5, Koff), cmp_rr(7, 6), jcc("e", Lhit)).

%% Emit sequential match tests for all datums belonging to one `case` clause.
xa_cg_case_cmp_list(Ks, Koff, Lhit, Ctx, Mod) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Mod;
        false ->
            M1 = xa_cg_case_cmp_one(al_car(Ks), Koff, Lhit, Ctx, Mod),
            xa_cg_case_cmp_list(al_cdr(Ks), Koff, Lhit, Ctx, M1)
    end.

%% Compile fallback `case` clauses as a sequential test-and-branch chain against the spilled discriminant slot.
xa_cg_case_chain_loop(Cls, Koff, Ldone, Intail, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Ctx | xa_finish_tail(Intail, Ctx, xa_emit(Mod, mov_ri(0, 7)))];
        false ->
            Cl = al_car(Cls),
            Hd = al_car(Cl),
            Body = al_cdr(Cl),
            case al_truthy(xa_case_is_def_head_p(Hd)) of
                true -> xa_cg_seq(Body, Intail, Ctx, Mod);
                false ->
                    Ks = xa_case_norm_datums(Hd),
                    Lp1 = xa_cmod_label(".Lch", Mod),
                    Lhit = al_car(Lp1),
                    Lp2 = xa_cmod_label(".Lcn", al_cdr(Lp1)),
                    Lnxt = al_car(Lp2),
                    M1 = xa_cg_case_cmp_list(Ks, Koff, Lhit, Ctx, al_cdr(Lp2)),
                    M2 = xa_emit(M1, jmp(Lnxt)),
                    M3 = xa_emit(M2, label(Lhit)),
                    Saved = xa_fnctx_xfcslot(Ctx),
                    Rb = xa_cg_seq(Body, Intail, Ctx, M3),
                    Ctx1 = xa_ctx_restore_car(Saved, Rb),
                    xa_emit(al_cdr(Rb), xa_cg_cond_jmpdone(Intail, Ldone), label(Lnxt), xa_cg_case_chain_loop(al_cdr(Cls), Koff, Ldone, Intail, Ctx1))
            end
    end.

%% Validate distinct non-empty symbol keys (< 256 bytes) and track min/max name lengths for perfect-hash symbol `case` dispatch.
xa_symcase_add_keys(Ks, Arm, State) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> State;
        false -> case al_null(al_car(State)) of
            true -> State;
            false -> K = al_car(Ks),
            case al_null(is_atom(K)) of
                true -> [nil, 0, 0, 0, nil, nil];
                false ->
                    Low = string:lowercase(al_str(K)),
                    Slen = al_len(Low),
                    case ((Slen < 1) orelse (Slen >= 256)) of
                        true -> [nil, 0, 0, 0, nil, nil];
                        false ->
                            Cnt = al_nth(1, State),
                            Minlen = al_nth(2, State),
                            Maxlen = al_nth(3, State),
                            Kmap = al_nth(4, State),
                            Syms = al_nth(5, State),
                            case al_truthy(xa_sb_has_p(Low, Kmap)) of
                                true -> [nil, 0, 0, 0, nil, nil];
                                false ->
                                    Nkmap = xa_sb_put(Low, Arm, Kmap),
                                    Nsyms = [[Low | Arm] | Syms],
                                    case (Cnt =:= 0) of
                                        true -> xa_symcase_add_keys(al_cdr(Ks), Arm, [true, 1, Slen, Slen, Nkmap, Nsyms]);
                                        false ->
                                            Nmin = case (Slen < Minlen) of
                                                true -> Slen;
                                                false -> Minlen
                                            end,
                                            Nmax = case (Slen > Maxlen) of
                                                true -> Slen;
                                                false -> Maxlen
                                            end,
                                            xa_symcase_add_keys(al_cdr(Ks), Arm, [true, (Cnt + 1), Nmin, Nmax, Nkmap, Nsyms])
                                    end
                            end
                    end
            end
        end
    end.

%% Scan `case` clauses to verify all non-default arms are distinct symbols eligible for O(1) perfect-hash dispatch.
xa_case_scan_sym(Cls, Arm, State, Arms, Defbody) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [State, lists:reverse(Arms), Defbody];
        false -> case al_null(al_car(State)) of
            true -> [State, lists:reverse(Arms), Defbody];
            false -> Cl = al_car(Cls),
            Hd = al_car(Cl),
            Body = al_cdr(Cl),
            case al_truthy(xa_case_is_def_head_p(Hd)) of
                true -> [State, lists:reverse(Arms), [true | Body]];
                false -> case (Hd =:= nil orelse Hd =:= []) of
                    true -> [[nil, 0, 0, 0, nil, nil], lists:reverse(Arms), Defbody];
                    false -> Ks = xa_case_norm_datums(Hd),
                    Nstate = xa_symcase_add_keys(Ks, Arm, State),
                    xa_case_scan_sym(al_cdr(Cls), (Arm + 1), Nstate, [[Arm | Body] | Arms], Defbody)
                end
            end
        end
    end.

%% Sample a discriminating byte from a symbol name at index `sel` (`>=0` fixed offset, `-1` last byte, `-2` middle byte,
%% `-3` second-to-last byte or `0` for 1-byte names, `<= -100` clamped offset `k = -100 - sel`: byte `min(k, len-1)`).
xa_symcase_byte_at(S, Sel) ->
    case (Sel >= 0) of
        true -> al_at(S, Sel);
        false -> case (Sel =:= -1) of
            true -> al_at(S, al_wrap((al_len(S) - 1)));
            false -> case (Sel =:= -3) of
                true -> case (al_len(S) < 2) of
                    true -> 0;
                    false -> al_at(S, al_wrap((al_len(S) - 2)))
                end;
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
        end
    end.

%% Pack symbol length and up to two discriminating bytes into a compact integer hash pre-key.
xa_symcase_key(S, Sel1, Sel2) ->
    N = al_len(S),
    B1 = case (Sel1 =:= nil orelse Sel1 =:= []) of
        true -> 0;
        false -> xa_symcase_byte_at(S, Sel1)
    end,
    B2 = case (Sel2 =:= nil orelse Sel2 =:= []) of
        true -> 0;
        false -> xa_symcase_byte_at(S, Sel2)
    end,
    al_wrap((al_wrap((N bsl 16)) + al_wrap((al_wrap((B1 bsl 8)) + B2)))).

%% Build candidate byte-offset selectors `0..lim-1` plus `-1` (last byte) and `-2` (midpoint) for symbol discrimination.
xa_symcase_cands_loop(Cur, Lim, Acc) ->
    case (Cur >= Lim) of
        true -> lists:reverse([-2 | [-1 | Acc]]);
        false -> xa_symcase_cands_loop((Cur + 1), Lim, [Cur | Acc])
    end.

%% Append clamped selectors (`-100 - k`) for offsets `k` in `cur..lim-1`, which only some (longer) names reach, so
%% sets mixing short and long names (e.g. `+` with `map-get`/`map-put`) can still be told apart.
xa_symcase_clamp_cands_loop(Cur, Lim, Acc) ->
    case (Cur >= Lim) of
        true -> lists:reverse(Acc);
        false -> xa_symcase_clamp_cands_loop((Cur + 1), Lim, [(-100 - Cur) | Acc])
    end.

%% Search selector triples `a < b < c` drawn in order from `cs` for a collision-free 3-byte pre-key; nil if none.
xa_symcase_find_sels3(Syms, C1, C2, C3) ->
    case (C1 =:= nil orelse C1 =:= []) of
        true -> nil;
        false -> case ((C2 =:= nil orelse C2 =:= []) orelse al_null(al_cdr(C2))) of
            true -> case al_null(al_cdr(C1)) of
                true -> nil;
                false ->
                    xa_symcase_find_sels3(Syms, al_cdr(C1), al_cdr(al_cdr(C1)), case al_pairp(al_cdr(al_cdr(C1))) of
    true -> al_cdr(al_cdr(al_cdr(C1)));
    false -> nil
end)
            end;
            false -> case (C3 =:= nil orelse C3 =:= []) of
                true -> xa_symcase_find_sels3(Syms, C1, al_cdr(C2), al_cdr(al_cdr(C2)));
                false -> R = xa_symcase_pair_keys3(Syms, al_car(C1), al_car(C2), al_car(C3), nil, nil),
                case al_null((R =:= nil orelse R =:= [])) of
                    true -> [al_car(C1), al_car(C2), al_car(C3), R];
                    false -> xa_symcase_find_sels3(Syms, C1, C2, al_cdr(C3))
                end
            end
        end
    end.

%% Take at most `n` leading items of `xs` (bounds the selector-triple search).
xa_symcase_take(Xs, N, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> lists:reverse(Acc);
        false -> xa_symcase_take(al_cdr(Xs), (N - 1), [al_car(Xs) | Acc])
    end.

%% Test whether a 1- or 2-byte selector pair assigns a unique pre-key to every symbol in the `case`.
xa_symcase_pair_keys(Syms, Sel1, Sel2, Seen, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Syms),
            K = xa_symcase_key(al_car(It), Sel1, Sel2),
            Kstr = al_str(K),
            case al_truthy(xa_sb_has_p(Kstr, Seen)) of
                true -> nil;
                false -> xa_symcase_pair_keys(al_cdr(Syms), Sel1, Sel2, xa_sb_put(Kstr, true, Seen), [[K | It] | Acc])
            end
    end.

%% Search pairs of byte-offset selectors for a collision-free symbol pre-key.
xa_symcase_find_sels2(Syms, C1, Rem2, Allc) ->
    case (C1 =:= nil orelse C1 =:= []) of
        true -> nil;
        false -> case (Rem2 =:= nil orelse Rem2 =:= []) of
            true -> Nx = al_cdr(C1),
            case ((Nx =:= nil orelse Nx =:= []) orelse al_null(al_cdr(Nx))) of
                true -> nil;
                false -> xa_symcase_find_sels2(Syms, Nx, al_cdr(Nx), Allc)
            end;
            false -> Res = xa_symcase_pair_keys(Syms, al_car(C1), al_car(Rem2), nil, nil),
            case al_null((Res =:= nil orelse Res =:= [])) of
                true -> [al_car(C1), al_car(Rem2), Res];
                false -> xa_symcase_find_sels2(Syms, C1, al_cdr(Rem2), Allc)
            end
        end
    end.

%% Try single byte-offset selectors first before falling back to 2-byte selector pairs.
xa_symcase_find_sels1(Syms, Cands, Allc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true ->
            xa_symcase_find_sels2(Syms, Allc, case (is_list(Allc) andalso Allc =/= []) of
    true -> al_cdr(Allc);
    false -> nil
end, Allc);
        false ->
            Res = xa_symcase_pair_keys(Syms, al_car(Cands), nil, nil, nil),
            case al_null((Res =:= nil orelse Res =:= [])) of
                true -> [al_car(Cands), nil, Res];
                false -> xa_symcase_find_sels1(Syms, al_cdr(Cands), Allc)
            end
    end.

%% Combine symbol length and three sampled bytes (`0`, mid, last) via shifts/XOR when 2 bytes cannot disambiguate all symbols.
xa_symcase_key3(S, Sel1, Sel2, Sel3) ->
    N = al_len(S),
    B1 = xa_symcase_byte_at(S, Sel1),
    B2 = xa_symcase_byte_at(S, Sel2),
    B3 = xa_symcase_byte_at(S, Sel3),
    (((al_wrap((N bsl 18)) bxor al_wrap((B1 bsl 11))) bxor al_wrap((B2 bsl 5))) bxor B3).

%% Verify that the 3-byte hash pre-key produces unique keys across all case symbols.
xa_symcase_pair_keys3(Syms, Sel1, Sel2, Sel3, Seen, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Syms),
            K = xa_symcase_key3(al_car(It), Sel1, Sel2, Sel3),
            Kstr = al_str(K),
            case al_truthy(xa_sb_has_p(Kstr, Seen)) of
                true -> nil;
                false -> xa_symcase_pair_keys3(al_cdr(Syms), Sel1, Sel2, Sel3, xa_sb_put(Kstr, true, Seen), [[K | It] | Acc])
            end
    end.

%% Find the simplest collision-free byte-selector tuple (0, 1, 2, or 3 bytes) distinguishing all case symbols: in-range
%% offsets first, then clamped offsets (`xa-symcase-byte-at`) up to `min(maxlen, 16)`, then a bounded triple search.
xa_symcase_find_sels(Syms, Minlen, Maxlen) ->
    Res0 = xa_symcase_pair_keys(Syms, nil, nil, nil, nil),
    case al_null((Res0 =:= nil orelse Res0 =:= [])) of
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
            Cands = (xa_symcase_cands_loop(0, Lim, nil) ++ xa_symcase_clamp_cands_loop(Lim, Clim, nil)),
            R12 = xa_symcase_find_sels1(Syms, Cands, Cands),
            case al_null((R12 =:= nil orelse R12 =:= [])) of
                true -> [al_car(R12), al_nth(1, R12), nil, al_nth(2, R12)];
                false ->
                    R3a = case ((Minlen >= 1) andalso (Maxlen =< 255)) of
                        true -> xa_symcase_pair_keys3(Syms, 0, -3, -1, nil, nil);
                        false -> nil
                    end,
                    case al_null((R3a =:= nil orelse R3a =:= [])) of
                        true -> [0, -3, -1, R3a];
                        false ->
                            R3 = xa_symcase_pair_keys3(Syms, 0, -2, -1, nil, nil),
                            case al_null((R3 =:= nil orelse R3 =:= [])) of
                                true -> [0, -2, -1, R3];
                                false ->
                                    Tc = xa_symcase_take(Cands, 12, nil),
                                    xa_symcase_find_sels3(Syms, Tc, al_cdr(Tc), case al_pairp(al_cdr(Tc)) of
    true -> al_cdr(al_cdr(Tc));
    false -> nil
end)
                            end
                    end
            end
    end.

%% Round a count up to the next power of two (minimum 4) for perfect-hash table sizing.
xa_symcase_next_pow2(N, P) ->
    case (P >= N) of
        true -> P;
        false -> xa_symcase_next_pow2(N, (P * 2))
    end.

%% Test whether `(key * mult >> sh) & mask` maps every symbol pre-key to a distinct hash-table slot.
xa_symcase_try_slots(Klist, Mask, Mult, Sh, Smap) ->
    case (Klist =:= nil orelse Klist =:= []) of
        true -> Smap;
        false ->
            It = al_car(Klist),
            Key = al_car(It),
            Slot = ((al_wrap((Key * Mult)) bsr Sh) band Mask),
            Sstr = al_str(Slot),
            case al_truthy(xa_sb_has_p(Sstr, Smap)) of
                true -> nil;
                false -> xa_symcase_try_slots(al_cdr(Klist), Mask, Mult, Sh, xa_sb_put(Sstr, al_cdr(It), Smap))
            end
    end.

%% Search shift amounts for a collision-free multiplicative perfect hash with a given multiplier and table mask.
xa_symcase_try_shifts(Klist, Mask, Mult, Shifts) ->
    case (Shifts =:= nil orelse Shifts =:= []) of
        true -> nil;
        false ->
            Sh = al_car(Shifts),
            Hit = xa_symcase_try_slots(Klist, Mask, Mult, Sh, nil),
            case al_null((Hit =:= nil orelse Hit =:= [])) of
                true -> [Sh | Hit];
                false -> xa_symcase_try_shifts(Klist, Mask, Mult, al_cdr(Shifts))
            end
    end.

%% Search candidate hash multipliers for a collision-free slot mapping.
xa_symcase_try_mults(Klist, Mask, Mults, Shifts) ->
    case (Mults =:= nil orelse Mults =:= []) of
        true -> nil;
        false ->
            Mult = al_car(Mults),
            Hit = xa_symcase_try_shifts(Klist, Mask, Mult, Shifts),
            case al_null((Hit =:= nil orelse Hit =:= [])) of
                true -> [Mult | Hit];
                false -> xa_symcase_try_mults(Klist, Mask, al_cdr(Mults), Shifts)
            end
    end.

%% Search candidate power-of-two table sizes (up to 256) to find a minimal collision-free perfect hash.
xa_symcase_try_ms(Klist, Ms, Mults, Shifts) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false ->
            M = al_car(Ms),
            Hit = xa_symcase_try_mults(Klist, (M - 1), Mults, Shifts),
            case al_null((Hit =:= nil orelse Hit =:= [])) of
                true -> [M, al_car(Hit), al_car(al_cdr(Hit)), al_cdr(al_cdr(Hit))];
                false -> xa_symcase_try_ms(Klist, al_cdr(Ms), Mults, Shifts)
            end
    end.

%% Solve an O(1) multiplicative perfect hash `(sel1, sel2, sel3, size, mult, shift, slotmap)` for a symbol `case`.
xa_symcase_solve(Syms, Cnt, Minlen, Maxlen) ->
    Sels = xa_symcase_find_sels(Syms, Minlen, Maxlen),
    case (Sels =:= nil orelse Sels =:= []) of
        true -> nil;
        false ->
            Sel1 = al_car(Sels),
            Sel2 = al_nth(1, Sels),
            Sel3 = al_nth(2, Sels),
            Klist = al_nth(3, Sels),
            M0 = xa_symcase_next_pow2(Cnt, 4),
            M1 = case ((M0 * 2) < 256) of
                true -> (M0 * 2);
                false -> 256
            end,
            M2 = case ((M0 * 4) < 256) of
                true -> (M0 * 4);
                false -> 256
            end,
            Ms = case (M0 =:= 256) of
                true -> [256];
                false -> case (M1 =:= M2) of
                    true -> [M0, M1];
                    false -> [M0, M1, M2]
                end
            end,
            S1 = [16, 8, 0, 12, 4, 20, 24, 28, 22, 18, 14, 10, 6, 2, 26, 30, 32, 34, 36],
            H1 = xa_symcase_try_ms(Klist, Ms, [1], [0, 8, 16, 1, 2, 4, 12, 20]),
            Sol = case al_null((H1 =:= nil orelse H1 =:= [])) of
                true -> H1;
                false -> xa_symcase_try_ms(Klist, Ms, [1103515245, 1664525, 2147483629, 1597334677, 2050157723, 1839767929, 134775813, 2000000033, 1013904223, 48271], S1)
            end,
            case (Sol =:= nil orelse Sol =:= []) of
                true -> nil;
                false -> [Sel1, Sel2, al_car(Sol), al_nth(1, Sol), al_nth(2, Sol), al_nth(3, Sol), Sel3]
            end
    end.

%% Intern all symbol literals referenced by a symbol-`case` dispatch table and return their `xsym_*` label map.
xa_symcase_intern_all(Syms, Map, Mod) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> [Map | Mod];
        false ->
            Low = al_car(al_car(Syms)),
            Pair = xa_cmod_intern_sym(Low, Mod),
            Slbl = xa_obj_sym("xsym_", al_car(Pair), al_cdr(Pair)),
            xa_symcase_intern_all(al_cdr(Syms), xa_sb_put(Low, Slbl, Map), al_cdr(Pair))
    end.

%% Emit machine code loading one discriminating byte from a symbol's name string (rsi, length rcx) into `rdx`.
xa_symcase_emit_load_byte(Sel, Mod) ->
    case (Sel >= 0) of
        true -> xa_emit(Mod, movzx_rm8(2, 6, (14 + Sel)));
        false -> case (Sel =< -100) of
            true -> K = (-100 - Sel),
            Lp = xa_cmod_label(".Lcsk", Mod),
            Lok = al_car(Lp),
            xa_emit(al_cdr(Lp), lea_rm(2, 1, -1), cmp_ri(2, K), jcc("be", Lok), mov_ri(2, K), label(Lok), add_ri(2, 14), movzx_rx8(2, 6, 2));
            false -> case (Sel =:= -1) of
                true -> M1 = xa_emit(Mod, lea_rm(2, 1, 13)),
                xa_emit(M1, movzx_rx8(2, 6, 2));
                false -> case (Sel =:= -3) of
                    true -> M1_1 = xa_emit(Mod, lea_rm(2, 1, 12)),
                    xa_emit(M1_1, movzx_rx8(2, 6, 2));
                    false -> xa_emit(Mod, mov_rr(2, 1), shr_ri(2, 1), add_ri(2, 14), movzx_rx8(2, 6, 2))
                end
            end
        end
    end.

%% Emit instructions computing the packed length+bytes hash pre-key into `r10` matching `xa-symcase-key`/`xa-symcase-key3`.
xa_symcase_emit_key_build(Sel1, Sel2, Sel3, Mod) ->
    case al_null((Sel3 =:= nil orelse Sel3 =:= [])) of
        true -> xa_emit(Mod, mov_rr(10, 1), shl_ri(10, 18), xa_symcase_emit_load_byte(Sel1), shl_ri(2, 11), xor_rr(10, 2), xa_symcase_emit_load_byte(Sel2), shl_ri(2, 5), xor_rr(10, 2), xa_symcase_emit_load_byte(Sel3), xor_rr(10, 2));
        false ->
            M1 = xa_emit(Mod, mov_rr(10, 1)),
            M2 = xa_emit(M1, shl_ri(10, 16)),
            M3 = case (Sel1 =:= nil orelse Sel1 =:= []) of
                true -> M2;
                false -> xa_emit(M2, xa_symcase_emit_load_byte(Sel1), shl_ri(2, 8), or_rr(10, 2))
            end,
            case (Sel2 =:= nil orelse Sel2 =:= []) of
                true -> M3;
                false ->
                    Mc = xa_symcase_emit_load_byte(Sel2, M3),
                    xa_emit(Mc, or_rr(10, 2))
            end
    end.

%% Emit the `.data` verification table of expected `xsym_*` addresses (or 0 for empty slots) for perfect-hash symbol `case`.
xa_symcase_emit_symtbl(Cur, Lim, Smap, Symmap, Mod) ->
    case (Cur >= Lim) of
        true -> Mod;
        false ->
            Hit = xa_sb_get_val(al_str(Cur), Smap),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_symcase_emit_symtbl((Cur + 1), Lim, Smap, Symmap, xa_cmod_emit_data([46, 0], Mod));
                false ->
                    Slbl = xa_sb_get_val(al_car(Hit), Symmap),
                    xa_symcase_emit_symtbl((Cur + 1), Lim, Smap, Symmap, xa_cmod_emit_data([47, Slbl], Mod))
            end
    end.

%% Emit the `.data` jump-target table for a perfect-hash symbol `case`, pointing empty slots to the default label.
xa_symcase_emit_jtbl(Tid, Cur, Lim, Smap, Dlbl, Mod) ->
    case (Cur >= Lim) of
        true -> Mod;
        false ->
            Hit = xa_sb_get_val(al_str(Cur), Smap),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_symcase_emit_jtbl(Tid, (Cur + 1), Lim, Smap, Dlbl, xa_cmod_emit_data([47, Dlbl], Mod));
                false ->
                    Arm = al_cdr(Hit),
                    Albl = xa_cat3(xa_obj_sym(".Lcta_", Tid, Mod), "_", al_str(Arm)),
                    xa_symcase_emit_jtbl(Tid, (Cur + 1), Lim, Smap, Dlbl, xa_cmod_emit_data([47, Albl], Mod))
            end
    end.

%% Compile a symbol `case` (`4..128` symbols) into O(1) perfect-hash dispatch with exact interned-symbol pointer verification.
xa_cg_case_symjtbl(Keye, Minlen, Maxlen, Syms, Arms, Defbody, Sol, Intail, Ctx, Mod) ->
    Sel1 = al_nth(0, Sol),
    Sel2 = al_nth(1, Sol),
    Msz = al_nth(2, Sol),
    Mult = al_nth(3, Sol),
    Sh = al_nth(4, Sol),
    Smap = al_nth(5, Sol),
    Issym = (xa_expr_type(Keye, Ctx, Mod) =:= "sym"),
    Saved = xa_fnctx_xfcslot(Ctx),
    Sip = xa_symcase_intern_all(Syms, nil, Mod),
    Symmap = al_car(Sip),
    Idp = xa_cmod_next_id(al_cdr(Sip)),
    Tid = al_car(Idp),
    M0 = al_cdr(Idp),
    Symlbl = xa_obj_sym(".Lcsy_", Tid, M0),
    Tlbl = xa_obj_sym(".Lctbl_", Tid, M0),
    Dlbl = xa_obj_sym(".Lctd_", Tid, M0),
    Ldp = xa_cmod_label(".Lce", M0),
    Ldone = al_car(Ldp),
    Rk = xa_cg_expr(Keye, nil, Ctx, al_cdr(Ldp)),
    Ctx1 = xa_ctx_restore_car(Saved, Rk),
    M4 = case al_truthy(Issym) of
        true -> al_cdr(Rk);
        false -> xa_emit(al_cdr(Rk), mov_rr(10, 0), and_ri(10, 7), cmp_ri(10, 3), jcc("ne", Dlbl))
    end,
    M5 = xa_emit(M4, mov_rm(6, 0, 5)),
    M6 = xa_emit(M5, mov_rm(1, 6, 6)),
    M7 = case (Minlen =:= Maxlen) of
        true -> xa_emit(M6, cmp_ri(1, Minlen), jcc("ne", Dlbl));
        false -> xa_emit(M6, cmp_ri(1, Minlen), jcc("b", Dlbl), cmp_ri(1, Maxlen), jcc("a", Dlbl))
    end,
    M8 = xa_symcase_emit_key_build(Sel1, Sel2, al_nth(6, Sol), M7),
    M9 = case (Mult =:= 1) of
        true -> M8;
        false -> xa_emit(M8, imul_rri(10, 10, Mult))
    end,
    M10 = case (Sh =:= 0) of
        true -> M9;
        false -> xa_emit(M9, shr_ri(10, Sh))
    end,
    M11 = xa_emit(M10, and_ri(10, (Msz - 1))),
    M12 = xa_emit(M11, lea_rip(6, Symlbl)),
    M13 = xa_emit(M12, mov_rx64(2, 6, 10)),
    M14 = xa_emit(M13, test_rr(2, 2)),
    M15 = xa_emit(M14, jcc("e", Dlbl)),
    M16 = xa_emit(M15, mov_rm(2, 2, 0)),
    M17 = xa_emit(M16, cmp_rr(0, 2)),
    M18 = xa_emit(M17, jcc("ne", Dlbl)),
    M19 = xa_emit(M18, lea_rip(6, Tlbl)),
    M20 = xa_emit(M19, mov_rx64(2, 6, 10)),
    M21 = xa_emit(M20, jmp_r(2)),
    Md1 = xa_cmod_emit_data([50], M21),
    Md2 = xa_cmod_emit_data([0, Symlbl], Md1),
    Md3 = xa_symcase_emit_symtbl(0, Msz, Smap, Symmap, Md2),
    Md4 = xa_cmod_emit_data([50], Md3),
    Md5 = xa_cmod_emit_data([0, Tlbl], Md4),
    Md6 = xa_symcase_emit_jtbl(Tid, 0, Msz, Smap, Dlbl, Md5),
    Ra = xa_case_emit_arms(Arms, Tid, Ldone, Intail, Ctx1, Md6),
    Ctx2 = xa_ctx_restore_car(Saved, Ra),
    Me1 = xa_emit(al_cdr(Ra), label(Dlbl)),
    Rd = xa_cg_case_def_body(Defbody, Intail, Ctx2, Me1),
    Ctx3 = xa_ctx_restore_car(Saved, Rd),
    case (Intail =:= true) of
        true -> [Ctx3 | al_cdr(Rd)];
        false -> [Ctx3 | xa_emit(al_cdr(Rd), label(Ldone))]
    end.

%% Attempt to compile a `case` expression as an O(1) perfect-hash symbol jump table, returning `nil` if ineligible.
xa_cg_case_try_sym(Keye, Cls, Intail, Ctx, Mod) ->
    Sc = xa_case_scan_sym(Cls, 0, [true, 0, 0, 0, nil, nil], nil, nil),
    St = al_car(Sc),
    Ok = al_car(St),
    Cnt = al_nth(1, St),
    case (al_truthy(Ok) andalso (Cnt >= 4) andalso (Cnt =< 128)) of
        true ->
            Syms = lists:reverse(al_nth(5, St)),
            Sol = xa_symcase_solve(Syms, Cnt, al_nth(2, St), al_nth(3, St)),
            case (Sol =:= nil orelse Sol =:= []) of
                true -> nil;
                false -> xa_cg_case_symjtbl(Keye, al_nth(2, St), al_nth(3, St), Syms, al_nth(1, Sc), al_nth(2, Sc), Sol, Intail, Ctx, Mod)
            end;
        false -> nil
    end.

%% Compile `(case key clause ...)` via dense integer jump table, perfect-hash symbol jump table, or sequential chain.
xa_cg_case(Args, Intail, Ctx, Mod) ->
    Keye = al_car(Args),
    Cls = al_cdr(Args),
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_cg_case_empty(Keye, Intail, Ctx, Mod);
        false ->
            Initst = [true, 0, 0, 0, nil],
            Sc = xa_case_scan_dense(Cls, 0, Initst, nil, nil),
            St = al_car(Sc),
            Ok = al_car(St),
            Cnt = al_nth(1, St),
            Mink = al_nth(2, St),
            Maxk = al_nth(3, St),
            Kmap = al_nth(4, St),
            Span = ((Maxk - Mink) + 1),
            case (al_truthy(Ok) andalso (Cnt >= 4) andalso (Span =< 256)) of
                true -> xa_cg_case_jtbl(Keye, Mink, Span, Kmap, al_nth(1, Sc), al_nth(2, Sc), Intail, Ctx, Mod);
                false ->
                    Sres = xa_cg_case_try_sym(Keye, Cls, Intail, Ctx, Mod),
                    case al_null((Sres =:= nil orelse Sres =:= [])) of
                        true -> Sres;
                        false ->
                            Saved = xa_fnctx_xfcslot(Ctx),
                            Sp = xa_ctx_alloc_slot(Ctx),
                            Ks = al_car(Sp),
                            Ctx1 = al_cdr(Sp),
                            Koff = xa_slot_off(Ks),
                            Rk = xa_cg_expr(Keye, nil, Ctx1, Mod),
                            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), Rk),
                            M1 = xa_emit(al_cdr(Rk), mov_mr(5, Koff, 0)),
                            Lp = xa_cmod_label(".Lce", M1),
                            Ldone = al_car(Lp),
                            Rc = xa_cg_case_chain_loop(Cls, Koff, Ldone, Intail, Ctx2, al_cdr(Lp)),
                            Ctx3 = xa_ctx_restore_car(Saved, Rc),
                            case (Intail =:= true) of
                                true -> [Ctx3 | al_cdr(Rc)];
                                false ->
                                    M2 = xa_emit(al_cdr(Rc), label(Ldone)),
                                    [Ctx3 | M2]
                            end
                    end
            end
    end.

%% Compile a clausal-less `(case key)` by evaluating `key` for side effects and returning `nil`.
xa_cg_case_empty(Keye, Intail, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Rk = xa_cg_expr(Keye, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, Rk),
    M1 = xa_emit(al_cdr(Rk), mov_ri(0, 7)),
    [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)].

%% Emit a fused tag-5 + header-subtag conditional branch (matching raw structs 120/152 alongside boxed vec 104 for `vecp`).
xa_cg_branch_tag5p(Sub, Arg, Wanttrue, Lbl, Ctx, Mod) ->
    Fold = xa_static_tag5p_fold(Sub, Arg, Ctx, Mod),
    case al_null((Fold =:= nil orelse Fold =:= [])) of
        true -> xa_cg_branch_const((Fold =:= 1), Wanttrue, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M0 = al_cdr(R1),
            case (Wanttrue =:= nil orelse Wanttrue =:= []) of
                true -> xa_cg_branch_tag5p_false(Sub, Lbl, Ctx1, M0);
                false ->
                    Lp = xa_cmod_label(".Lf", M0),
                    Lfail = al_car(Lp),
                    M1 = xa_emit(al_cdr(Lp), lea_rm(1, 0, -5)),
                    M2 = xa_emit(M1, test_ri(1, 7)),
                    M3 = xa_emit(M2, jcc("ne", Lfail)),
                    M4 = xa_emit(M3, mov_rm(1, 0, -5)),
                    case (Sub =:= 104) of
                        true -> [Ctx1 | xa_emit(M4, mov_rr(2, 1), and_ri(1, 232), cmp_ri(1, 104), jcc("e", Lbl), and_ri(2, 248), cmp_ri(2, 152), jcc("e", Lbl), label(Lfail))];
                        false -> [Ctx1 | xa_emit(M4, and_ri(1, 248), cmp_ri(1, Sub), jcc("e", Lbl), label(Lfail))]
                    end
            end
    end.

%% Emit the jump-on-false path of a tag-5 + header-subtag branch check.
xa_cg_branch_tag5p_false(Sub, Lbl, Ctx, Mod) ->
    M1 = xa_emit(Mod, lea_rm(1, 0, -5)),
    M2 = xa_emit(M1, test_ri(1, 7)),
    M3 = xa_emit(M2, jcc("ne", Lbl)),
    M4 = xa_emit(M3, mov_rm(1, 0, -5)),
    case (Sub =:= 104) of
        true ->
            Lp = xa_cmod_label(".Lok", M4),
            Lok = al_car(Lp),
            [Ctx | xa_emit(xa_emit(al_cdr(Lp), mov_rr(2, 1)), and_ri(1, 232), cmp_ri(1, 104), jcc("e", Lok), and_ri(2, 248), cmp_ri(2, 152), jcc("ne", Lbl), label(Lok))];
        false -> [Ctx | xa_emit(M4, and_ri(1, 248), cmp_ri(1, Sub), jcc("ne", Lbl))]
    end.

%% Compile a value-producing tag-5 heap-subtag predicate (`vecp`, `mapp`, `f64p`, etc.) with static folding and branchless `cmov`.
xa_cg_inline_tag5p(Sub, Arg, Intail, Ctx, Mod) ->
    Fold = xa_static_tag5p_fold(Sub, Arg, Ctx, Mod),
    case al_null((Fold =:= nil orelse Fold =:= [])) of
        true -> xa_cg_emit_static_bool(Fold, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            Lp = xa_cmod_label(".Ld", al_cdr(R1)),
            Ldone = al_car(Lp),
            M0 = xa_emit(al_cdr(Lp), mov_rr(2, 0)),
            M1 = xa_emit(M0, mov_ri(0, 7)),
            M2 = xa_emit(M1, lea_rm(1, 2, -5)),
            M3 = xa_emit(M2, test_ri(1, 7)),
            M4 = xa_emit(M3, jcc("ne", Ldone)),
            M5 = xa_emit(M4, mov_rm(1, 2, -5)),
            case (Sub =:= 104) of
                true ->
                    Lp2 = xa_cmod_label(".Lh", M5),
                    Lhit = al_car(Lp2),
                    [Ctx1 | xa_emit(xa_emit(al_cdr(Lp2), and_ri(1, 232)), cmp_ri(1, 104), jcc("e", Lhit), mov_rm(1, 2, -5), and_ri(1, 248), cmp_ri(1, 152), jcc("ne", Ldone), label(Lhit), mov_rrip(0, "rt_val_t"), label(Ldone), xa_finish_tail(Intail, Ctx1))];
                false -> [Ctx1 | xa_emit(M5, and_ri(1, 248), cmp_ri(1, Sub), mov_rrip(1, "rt_val_t"), cmovcc("e", 0, 1), label(Ldone), xa_finish_tail(Intail, Ctx1))]
            end
    end.

%% Emit an inline tag-5 length load from object payload offset +3 with cold slow-path fallback.
xa_cg_inline_tag5len(Sub, Slowlbl, Arg, Intail, Ctx, Mod) ->
    xa_cg_inline_tag5len_off(Sub, 3, Slowlbl, Arg, Intail, Ctx, Mod).

%% Emit an inline tag-5 length load from a caller-specified payload offset (e.g., `+19` for `slice-len`) with cold fallback.
xa_cg_inline_tag5len_off(Sub, Off, Slowlbl, Arg, Intail, Ctx, Mod) ->
    At = xa_expr_type(Arg, Ctx, Mod),
    Isslice = ((Sub =:= 200) andalso (At =:= "slice")),
    Istag5 = ((Sub =:= 104) andalso (At =:= "vec")),
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr(Arg, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    case al_truthy(Isslice) of
        true -> [Ctx1 | xa_emit(xa_emit(al_cdr(R1), mov_rm(0, 0, Off)), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1))];
        false ->
            Lp1 = xa_cmod_label(".Ls", al_cdr(R1)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M0 = case al_truthy(Istag5) of
                true -> al_cdr(Lp2);
                false -> xa_emit(al_cdr(Lp2), lea_rm(1, 0, -5), test_ri(1, 7), jcc("ne", Lslow))
            end,
            [Ctx1 | xa_emit(M0, mov_rm(1, 0, -5), and_ri(1, 248), cmp_ri(1, Sub), jcc("ne", Lslow), mov_rm(0, 0, Off), shl_ri(0, 3), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))]
    end.

%% Emit a fixnum tag check on index register `rsi` unless statically proven a fixnum.
xa_cg_vecref_idx_tag(Isfix, Lslow, Mod) ->
    case al_truthy(Isfix) of
        true -> Mod;
        false ->
            M1 = xa_emit(Mod, test_ri(6, 7)),
            xa_emit(M1, jcc("ne", Lslow))
    end.

%% Emit a tag-5 + boxed-vector subtag (104) check on `reg`, skipping tag-5 when `istag5` (`"vec"`) or all checks when `isvec`.
xa_cg_vecref_tag5_chk_ex(Isvec, Istag5, Reg, Lslow, Mod) ->
    case al_truthy(Isvec) of
        true -> Mod;
        false -> case al_truthy(Istag5) of
            true -> xa_emit(Mod, mov_rm(1, Reg, -5), and_ri(1, 248), cmp_ri(1, 104), jcc("ne", Lslow));
            false -> xa_emit(Mod, lea_rm(1, Reg, -5), test_ri(1, 7), jcc("ne", Lslow), mov_rm(1, Reg, -5), and_ri(1, 248), cmp_ri(1, 104), jcc("ne", Lslow))
        end
    end.

%% Emit a tag-5 + boxed-vector subtag (104) check on `reg` unless statically proven a boxed vector.
xa_cg_vecref_tag5_chk(Isvec, Reg, Lslow, Mod) ->
    xa_cg_vecref_tag5_chk_ex(Isvec, nil, Reg, Lslow, Mod).

%% Compile `vec-ref` inline, specializing constant indices and eliding tag/bounds checks when proven by static types and BCE.
xa_cg_inline_vecref_over(Args, Intail, Ctx, Mod) ->
    Vexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    case (is_number(Iexpr) andalso (Iexpr >= 0) andalso (Iexpr =< 1000000)) of
        true -> xa_cg_inline_vecref_const(Vexpr, Iexpr, Intail, Ctx, Mod);
        false ->
            Vt = xa_expr_type(Vexpr, Ctx, Mod),
            Isvec = case xa_boxed_vec_type_p(Vt, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_bce_bvec_p(Vexpr, Ctx, Mod) end,
            Istag5 = (Vt =:= "vec"),
            Ifix = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
            Inb = xa_bce_inbounds_p(Vexpr, Iexpr, Ctx, Mod),
            Pr = xa_cg_pair_args(Vexpr, Iexpr, Ctx, Mod),
            Ctx1 = al_car(Pr),
            case (al_truthy(Isvec) andalso al_truthy(Ifix) andalso al_truthy(Inb)) of
                true -> [Ctx1 | xa_emit(xa_emit(al_cdr(Pr), lea_rm(2, 7, 11)), add_rr(2, 6), mov_rm(0, 2, 0), xa_finish_tail(Intail, Ctx1))];
                false ->
                    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
                    Lslow = al_car(Lp1),
                    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
                    Ldone = al_car(Lp2),
                    M7 = xa_cg_vecref_tag5_chk_ex(Isvec, Istag5, 7, Lslow, al_cdr(Lp2)),
                    M8 = xa_cg_vecref_idx_tag(Ifix, Lslow, M7),
                    [Ctx1 | xa_emit(case al_truthy(Inb) of
    true -> M8;
    false -> xa_emit(M8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", Lslow))
end, lea_rm(2, 7, 11), add_rr(2, 6), mov_rm(0, 2, 0), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, "rt_b_vec_ref"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))]
            end
    end.

%% Compile `vec-ref` with a non-negative constant index for ADT tags, raw/boxed structs, and BCE-verified vectors.
xa_cg_inline_vecref_const(Vexpr, Idx, Intail, Ctx, Mod) ->
    Vt = xa_expr_type(Vexpr, Ctx, Mod),
    Nf = case is_list(Vt) of
        true -> xa_typ_struct_nf(Vt, Mod);
        false -> nil
    end,
    Israw = case is_number(Nf) of
        true -> xa_raw_f64_struct_p(Vt, Mod);
        false -> nil
    end,
    Isi64raw = case is_number(Nf) of
        true -> xa_raw_i64_struct_p(Vt, Mod);
        false -> nil
    end,
    case ((Idx =:= 0) andalso al_truthy(xa_adt_type_p(Vt, Mod))) of
        true -> Saved = xa_fnctx_xfcslot(Ctx),
        R1 = xa_cg_expr(Vexpr, nil, Ctx, Mod),
        Ctx1 = xa_ctx_restore_car(Saved, R1),
        M1 = xa_emit(al_cdr(R1), mov_rm(0, 0, 11)),
        [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)];
        false -> case (is_number(Nf) andalso (Idx >= 0) andalso (Idx =< Nf)) of
            true -> case al_truthy(Israw) of
                true -> Vloc = case (Idx >= 1) of
                    true -> xa_verified_raw_struct_param_p(Vexpr, 120, Idx, Ctx, Mod);
                    false -> nil
                end,
                case al_null((Vloc =:= nil orelse Vloc =:= [])) of
                    true -> xa_cg_raw_verified_ref(Vloc, 120, Idx, Intail, Ctx, Mod);
                    false ->
                        Saved_1 = xa_fnctx_xfcslot(Ctx),
                        R1_1 = xa_cg_expr(Vexpr, nil, Ctx, Mod),
                        Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                        xa_cg_raw_checked_ref(120, Idx, Intail, Ctx1_1, al_cdr(R1_1))
                end;
                false -> case al_truthy(Isi64raw) of
                    true -> Vloc_1 = case (Idx >= 1) of
                        true -> xa_verified_raw_struct_param_p(Vexpr, 152, Idx, Ctx, Mod);
                        false -> nil
                    end,
                    case al_null((Vloc_1 =:= nil orelse Vloc_1 =:= [])) of
                        true -> xa_cg_raw_verified_ref(Vloc_1, 152, Idx, Intail, Ctx, Mod);
                        false ->
                            Saved_2 = xa_fnctx_xfcslot(Ctx),
                            R1_2 = xa_cg_expr(Vexpr, nil, Ctx, Mod),
                            Ctx1_2 = xa_ctx_restore_car(Saved_2, R1_2),
                            xa_cg_raw_checked_ref(152, Idx, Intail, Ctx1_2, al_cdr(R1_2))
                    end;
                    false -> Saved_3 = xa_fnctx_xfcslot(Ctx),
                    R1_3 = xa_cg_expr(Vexpr, nil, Ctx, Mod),
                    Ctx1_3 = xa_ctx_restore_car(Saved_3, R1_3),
                    M1_1 = xa_emit(al_cdr(R1_3), mov_rm(0, 0, (11 + (Idx * 8)))),
                    [Ctx1_3 | xa_finish_tail(Intail, Ctx1_3, M1_1)]
                end
            end;
            false -> Isvec = case xa_bce_bvec_p(Vexpr, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (Israw =:= nil orelse Israw =:= []) of true -> case (Isi64raw =:= nil orelse Isi64raw =:= []) of true -> case xa_adt_type_p(Vt, Mod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> is_number(Nf) end; false -> nil end; false -> nil end end,
            Istag5 = (Vt =:= "vec"),
            Inb = xa_bce_inbounds_p(Vexpr, Idx, Ctx, Mod),
            Saved_4 = xa_fnctx_xfcslot(Ctx),
            R1_4 = xa_cg_expr(Vexpr, nil, Ctx, Mod),
            Ctx1_4 = xa_ctx_restore_car(Saved_4, R1_4),
            I8 = (Idx * 8),
            case (al_truthy(Isvec) andalso al_truthy(Inb)) of
                true ->
                    M11 = xa_emit(al_cdr(R1_4), mov_rm(0, 0, (11 + I8))),
                    [Ctx1_4 | xa_finish_tail(Intail, Ctx1_4, M11)];
                false ->
                    Lp1 = xa_cmod_label(".Ls", al_cdr(R1_4)),
                    Lslow = al_car(Lp1),
                    Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
                    Ldone = al_car(Lp2),
                    M7 = xa_cg_vecref_tag5_chk_ex(Isvec, Istag5, 0, Lslow, al_cdr(Lp2)),
                    [Ctx1_4 | xa_emit(case al_truthy(Inb) of
    true -> M7;
    false -> xa_emit(M7, mov_rm(1, 0, 3), cmp_ri(1, Idx), jcc("be", Lslow))
end, mov_rm(0, 0, (11 + I8)), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([1, 7, 0]), xa_cmod_emit_cold([4, 6, I8]), xa_cmod_emit_cold([9, "rt_b_vec_ref"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1_4))]
            end
        end
    end.

%% Emit a string low-tag (2) check on `rdi` jumping to `lslow` unless statically known to be `str`.
xa_cg_cca_str_chk(Isstr, Lslow, Mod) ->
    case al_truthy(Isstr) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, 7, -2), test_ri(1, 7), jcc("ne", Lslow))
    end.

%% Emit a fixnum tag check on `rsi` jumping to `lslow` unless statically known to be a fixnum.
xa_cg_cca_idx_chk(Isidx, Lslow, Mod) ->
    case al_truthy(Isidx) of
        true -> Mod;
        false ->
            M1 = xa_emit(Mod, test_ri(6, 7)),
            xa_emit(M1, jcc("ne", Lslow))
    end.

%% Compile `char-code-at` / `byte` inline with optional static type and BCE bounds-check elision.
xa_cg_inline_cca_over(Args, Intail, Ctx, Mod) ->
    Isstr = (xa_expr_type(al_car(Args), Ctx, Mod) =:= "str"),
    Isidx = xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod),
    Inb = xa_bce_inbounds_p(al_car(Args), al_nth(1, Args), Ctx, Mod),
    Pr = xa_cg_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
    Ctx1 = al_car(Pr),
    case (al_truthy(Isstr) andalso al_truthy(Isidx) andalso al_truthy(Inb)) of
        true -> [Ctx1 | xa_emit(xa_emit(al_cdr(Pr), mov_rr(1, 6)), sar_ri(1, 3), lea_rm(2, 7, 14), movzx_rx8(0, 2, 1), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1))];
        false ->
            Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M3 = xa_cg_cca_idx_chk(Isidx, Lslow, xa_cg_cca_str_chk(Isstr, Lslow, al_cdr(Lp2))),
            M4 = xa_emit(M3, mov_rr(1, 6)),
            M5 = xa_emit(M4, sar_ri(1, 3)),
            [Ctx1 | xa_emit(case al_truthy(Inb) of
    true -> M5;
    false -> xa_emit(M5, mov_rm(2, 7, 6), cmp_rr(1, 2), jcc("ae", Lslow))
end, lea_rm(2, 7, 14), movzx_rx8(0, 2, 1), shl_ri(0, 3), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, "rt_b_char_code_at"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx1))]
    end.

%% Emit an `-O2` inline fast path for `bytes-skip-ws` handling 0 or 1 leading ASCII space without a runtime call.
xa_cg_inline_bytes_skip_ws_over(Args, Intail, Ctx, Mod) ->
    Sexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Isstr = (xa_expr_type(Sexpr, Ctx, Mod) =:= "str"),
    Isfix = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
    Pr = xa_cg_pair_args(Sexpr, Iexpr, Ctx, Mod),
    Ctx1 = al_car(Pr),
    Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
    Lslow = al_car(Lp1),
    Lp2 = xa_cmod_label(".Lr", al_cdr(Lp1)),
    Lret0 = al_car(Lp2),
    Lp3 = xa_cmod_label(".Ld", al_cdr(Lp2)),
    Ldone = al_car(Lp3),
    _Th1 = Lp3,
    _Th2 = al_cdr(_Th1),
    _Th3 = xa_cg_cca_str_chk(Isstr, Lslow, _Th2),
    _Th4 = xa_cg_cca_idx_chk(Isfix, Lslow, _Th3),
    _Th5 = xa_cmod_emit([1, 1, 6], _Th4),
    _Th6 = xa_cmod_emit([36, 1, 3], _Th5),
    _Th7 = xa_cmod_emit([2, 2, 7, 6], _Th6),
    _Th8 = xa_cmod_emit([22, 1, 2], _Th7),
    _Th9 = xa_cmod_emit([5, "e", Lret0], _Th8),
    _Th10 = xa_cmod_emit([5, "a", Lslow], _Th9),
    _Th11 = xa_cmod_emit([14, 11, 7, 14], _Th10),
    _Th12 = xa_cmod_emit([40, 0, 11, 1], _Th11),
    _Th13 = xa_cmod_emit([10, 0, 32], _Th12),
    _Th14 = xa_cmod_emit([5, "a", Lret0], _Th13),
    _Th15 = xa_cmod_emit([5, "ne", Lslow], _Th14),
    _Th16 = xa_cmod_emit([11, 1, 1], _Th15),
    _Th17 = xa_cmod_emit([22, 1, 2], _Th16),
    _Th18 = xa_cmod_emit([5, "a", Lslow], _Th17),
    _Th19 = xa_cmod_emit([5, "e", Lslow], _Th18),
    _Th20 = xa_cmod_emit([40, 0, 11, 1], _Th19),
    _Th21 = xa_cmod_emit([10, 0, 32], _Th20),
    _Th22 = xa_cmod_emit([5, "be", Lslow], _Th21),
    _Th23 = xa_cmod_emit([14, 0, 6, 8], _Th22),
    _Th24 = xa_cmod_emit([7, Ldone], _Th23),
    _Th25 = xa_cmod_emit([0, Lret0], _Th24),
    _Th26 = xa_cmod_emit([1, 0, 6], _Th25),
    _Th27 = xa_cmod_emit([0, Ldone], _Th26),
    _Th28 = xa_cmod_emit_cold([0, Lslow], _Th27),
    _Th29 = xa_cmod_emit_cold([9, "rt_b_bytes_skip_ws"], _Th28),
    _Th30 = xa_cmod_emit_cold([7, Ldone], _Th29),
    _Th31 = xa_finish_tail(Intail, Ctx1, _Th30),
    [Ctx1 | _Th31].

%% Emit direct-trap tag checks and bounds-checked inline load for `-O2` `bytes-u32-at` (0), `bytes-u64-at` (1), and `bytes-i64-at` (2).
xa_cg_inline_bytes_at_body(Width, Kind, Sreg, Ireg, Isstr, Isidx, Intail, Ctx, Mod) ->
    M1 = case al_truthy(Isstr) of
        true -> Mod;
        false -> xa_emit(Mod, lea_rm(1, Sreg, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
    end,
    M2 = case al_truthy(Isidx) of
        true -> M1;
        false -> xa_emit(M1, test_ri(Ireg, 7), jcc("ne", "rt_prim_oob"))
    end,
    M3 = xa_emit(M2, mov_rr(1, Ireg), sar_ri(1, 3), mov_rm(2, Sreg, 6), sub_ri(2, Width), jcc("b", "rt_prim_oob"), cmp_rr(1, 2), jcc("a", "rt_prim_oob"), lea_rm(2, Sreg, 14), add_rr(2, 1)),
    case (Kind =:= 0) of
        true -> [Ctx | xa_emit(M3, mov_rm32(0, 2, 0), shl_ri(0, 3), xa_finish_tail(Intail, Ctx))];
        false -> case (Kind =:= 1) of
            true -> Lp1 = xa_cmod_label(".Lu64b", M3),
            Lcold = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            [Ctx | xa_emit(al_cdr(Lp2), mov_rm(0, 2, 0), mov_rr(1, 0), shr_ri(1, 60), jcc("ne", Lcold), shl_ri(0, 3), label(Ldone), xa_cmod_emit_cold([0, Lcold]), xa_cmod_emit_cold([9, "rt_b_bytes_u64_at"]), xa_cmod_emit_cold([7, Ldone]), xa_finish_tail(Intail, Ctx))];
            false -> Lp = xa_cmod_label(".Ld", M3),
            Ldone_1 = al_car(Lp),
            [Ctx | xa_emit(al_cdr(Lp), mov_rm(0, 2, 0), xa_cg_raw_i64_box_rax(Ldone_1), xa_finish_tail(Intail, Ctx))]
        end
    end.

%% Compile `-O2` `bytes-u32-at`, `bytes-u64-at`, and `bytes-i64-at` inline with zero-call bounds checks and cold BigInt boxing.
xa_cg_inline_bytes_at_over(Width, Kind, Args, Intail, Ctx, Mod) ->
    Sexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Isstr = (xa_expr_type(Sexpr, Ctx, Mod) =:= "str"),
    Isidx = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
    Rs = case (Kind =:= 0) of
        true -> xa_cg_reg_atom(Sexpr, Ctx);
        false -> nil
    end,
    Ri = case (Kind =:= 0) of
        true -> xa_cg_reg_atom(Iexpr, Ctx);
        false -> nil
    end,
    case ((Kind =:= 0) andalso (not (Rs =:= nil orelse Rs =:= [])) andalso is_number(Iexpr) andalso (Iexpr >= 0) andalso al_truthy(xa_i32_fits((Iexpr + 14)))) of
        true -> M1 = case al_truthy(Isstr) of
            true -> Mod;
            false -> xa_emit(Mod, lea_rm(1, Rs, -2), test_ri(1, 7), jcc("ne", "rt_bytes_notstr"))
        end,
        [Ctx | xa_emit(M1, mov_rm(2, Rs, 6), cmp_ri(2, (Iexpr + 4)), jcc("b", "rt_prim_oob"), mov_rm32(0, Rs, (Iexpr + 14)), shl_ri(0, 3), xa_finish_tail(Intail, Ctx))];
        false -> case (al_null((Rs =:= nil orelse Rs =:= [])) andalso al_null((Ri =:= nil orelse Ri =:= []))) of
            true -> xa_cg_inline_bytes_at_body(Width, Kind, Rs, Ri, Isstr, Isidx, Intail, Ctx, Mod);
            false -> case ((Kind =:= 0) andalso (not (Rs =:= nil orelse Rs =:= [])) andalso al_truthy(xa_atom_in_p(Iexpr, Ctx))) of
                true -> xa_cg_inline_bytes_at_body(Width, Kind, Rs, 0, Isstr, Isidx, Intail, Ctx, xa_emit_atom_into(Iexpr, 0, Ctx, Mod));
                false -> case ((Kind =:= 0) andalso (not (Rs =:= nil orelse Rs =:= [])) andalso al_truthy(xa_cg_callee_saved_p(Rs))) of
                    true -> Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_expr(Iexpr, nil, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    xa_cg_inline_bytes_at_body(Width, Kind, Rs, 0, Isstr, Isidx, Intail, Ctx1, al_cdr(R1));
                    false -> Pr = xa_cg_pair_args(Sexpr, Iexpr, Ctx, Mod),
                    Ctx1_1 = al_car(Pr),
                    xa_cg_inline_bytes_at_body(Width, Kind, 7, 6, Isstr, Isidx, Intail, Ctx1_1, al_cdr(Pr))
                end
            end
        end
    end.

%% Emit a slice tag-5 + subtag-200 guard on `rdi` jumping to `rt_prim_oob` unless statically typed `slice`.
xa_cg_sliceref_tag_chk(Isslice, Mod) ->
    case al_truthy(Isslice) of
        true -> Mod;
        false -> xa_emit(Mod, mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_prim_oob"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 200), jcc("ne", "rt_prim_oob"))
    end.

%% Emit a fixnum tag guard on `rsi` for `slice-ref` unless statically proven a fixnum.
xa_cg_sliceref_idx_chk(Isfix, Mod) ->
    case al_truthy(Isfix) of
        true -> Mod;
        false ->
            M1 = xa_emit(Mod, test_ri(6, 7)),
            xa_emit(M1, jcc("ne", "rt_prim_oob"))
    end.

%% Emit Python-style negative-index wraparound and underflow guard for `slice-ref` unless the index is a non-negative literal.
xa_cg_sliceref_neg_adj(Nonneglit, Mod) ->
    case al_truthy(Nonneglit) of
        true -> Mod;
        false ->
            Lp = xa_cmod_label(".Lp", Mod),
            Lpos = al_car(Lp),
            xa_emit(xa_emit(al_cdr(Lp), cmp_ri(6, 0)), jcc("ge", Lpos), add_rr(6, 1), label(Lpos), cmp_ri(6, 0), jcc("l", "rt_prim_oob"))
    end.

%% Compile `slice-ref` inline by reading the backing string, start offset, and slice length with full bounds checking.
xa_cg_inline_sliceref_over(Args, Intail, Ctx, Mod) ->
    Slexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Isslice = (xa_expr_type(Slexpr, Ctx, Mod) =:= "slice"),
    Isfix = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
    Nonneglit = case is_number(Iexpr) of true -> case (Iexpr >= 0) of true -> xa_fixnum_fits(Iexpr); false -> nil end; false -> nil end,
    Pr = xa_cg_pair_args(Slexpr, Iexpr, Ctx, Mod),
    Ctx1 = al_car(Pr),
    _Th1 = Pr,
    _Th2 = al_cdr(_Th1),
    _Th3 = xa_cg_sliceref_tag_chk(Isslice, _Th2),
    _Th4 = xa_cg_sliceref_idx_chk(Isfix, _Th3),
    _Th5 = xa_cmod_emit([36, 6, 3], _Th4),
    _Th6 = xa_cmod_emit([2, 1, 7, 19], _Th5),
    _Th7 = xa_cg_sliceref_neg_adj(Nonneglit, _Th6),
    _Th8 = xa_cmod_emit([22, 6, 1], _Th7),
    _Th9 = xa_cmod_emit([5, "ge", "rt_prim_oob"], _Th8),
    _Th10 = xa_cmod_emit([2, 2, 7, 3], _Th9),
    _Th11 = xa_cmod_emit([2, 1, 7, 11], _Th10),
    _Th12 = xa_cmod_emit([14, 2, 2, 14], _Th11),
    _Th13 = xa_cmod_emit([23, 2, 1], _Th12),
    _Th14 = xa_cmod_emit([40, 0, 2, 6], _Th13),
    _Th15 = xa_cmod_emit([34, 0, 3], _Th14),
    _Th16 = xa_finish_tail(Intail, Ctx1, _Th15),
    [Ctx1 | _Th16].

%% Emit a fixnum low-tag check on one register jumping to `rt_err_not_num` unless statically proven a fixnum.
xa_cg_chk_fix_reg(Reg, Isfix, Mod) ->
    case al_truthy(Isfix) of
        true -> Mod;
        false ->
            M1 = xa_emit(Mod, test_ri(Reg, 7)),
            xa_emit(M1, jcc("ne", "rt_err_not_num"))
    end.

%% Emit a combined fixnum tag check on `rdi` and `rsi` (`or` + `test`) skipping operands already proven fixnums.
xa_cg_chk_fix2(Isf1, Isf2, Mod) ->
    case (al_truthy(Isf1) andalso al_truthy(Isf2)) of
        true -> Mod;
        false -> case al_truthy(Isf1) of
            true -> xa_cg_chk_fix_reg(6, nil, Mod);
            false -> case al_truthy(Isf2) of
                true -> xa_cg_chk_fix_reg(7, nil, Mod);
                false -> xa_emit(Mod, mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_err_not_num"))
            end
        end
    end.

%% Emit fixnum tag checks for binary ALU operands residing in `rax` (0) and `rsi` (6).
xa_cg_chk_fix_alu(Isf1, Isf2, Mod) ->
    case (al_truthy(Isf1) andalso al_truthy(Isf2)) of
        true -> Mod;
        false -> case al_truthy(Isf1) of
            true -> xa_cg_chk_fix_reg(6, nil, Mod);
            false -> case al_truthy(Isf2) of
                true -> xa_cg_chk_fix_reg(0, nil, Mod);
                false -> xa_emit(Mod, xa_cg_chk_fix_reg(0, nil), xa_cg_chk_fix_reg(6, nil))
            end
        end
    end.

%% Emit a fused branch for `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline fixnum tag guards (erroring on non-fixnums).
xa_cg_branch_fx_cmp(Cc, E1, E2, Wanttrue, Lbl, Ctx, Mod) ->
    Jccuse = xa_pick_cc(Cc, Wanttrue),
    case al_truthy(xa_small_fix_imm_p(E2)) of
        true ->
            case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
                true -> xa_cg_branch_cmp_imm_fast(Jccuse, E1, E2, Lbl, Ctx, Mod);
                false -> case al_truthy(xa_o2_typed_i64vecref_p(E1, Ctx, Mod)) of
                    true -> Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_expr_fx(E1, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    K8 = (E2 * 8),
                    [Ctx1 | xa_emit(al_cdr(R1), cmp_ri(0, K8), jcc(Jccuse, Lbl))];
                    false -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                    R1_1 = xa_cg_expr(E1, nil, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                    M0 = xa_cg_chk_fix_reg(0, nil, al_cdr(R1_1)),
                    K8_1 = (E2 * 8),
                    [Ctx1_1 | xa_emit(M0, cmp_ri(0, K8_1), jcc(Jccuse, Lbl))]
                end
            end;
        false ->
            Usefx1 = case al_truthy(xa_atom_in_p(E2, Ctx)) of true -> xa_o2_typed_i64vecref_p(E1, Ctx, Mod); false -> nil end,
            Usefx2 = xa_o2_typed_i64vecref_p(E2, Ctx, Mod),
            Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
            Isf2 = case xa_expr_fixnum_p(E2, Ctx, Mod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Usefx2 end,
            case (al_truthy(Isf1) andalso al_truthy(Isf2) andalso (Usefx1 =:= nil orelse Usefx1 =:= []) andalso (Usefx2 =:= nil orelse Usefx2 =:= [])) of
                true -> xa_cg_branch_cmp_fast(Jccuse, E1, E2, Lbl, Ctx, Mod);
                false ->
                    Pr = xa_cg_pair_args_fx(E1, E2, Ctx, Mod),
                    [al_car(Pr) | xa_emit(al_cdr(Pr), xa_cg_chk_fix2(Isf1, Isf2), cmp_rr(7, 6), jcc(Jccuse, Lbl))]
            end
    end.

%% Compile value-producing `fx<`/`fx<=`/`fx>`/`fx>=`/`fx=` with inline tag checks and branchless `cmov`.
xa_cg_inline_fxcmp(Cc, Args, Intail, Ctx, Mod) ->
    E1 = al_car(Args),
    E2 = al_nth(1, Args),
    case al_truthy(xa_small_fix_imm_p(E2)) of
        true ->
            case al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod)) of
                true -> xa_cg_inline_cmp_imm_fast(Cc, E1, E2, Intail, Ctx, Mod);
                false -> case al_truthy(xa_o2_typed_i64vecref_p(E1, Ctx, Mod)) of
                    true -> Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_expr_fx(E1, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    K8 = (E2 * 8),
                    [Ctx1 | xa_emit(al_cdr(R1), cmp_ri(0, K8), xa_emit_bool_cmov(Cc), xa_finish_tail(Intail, Ctx1))];
                    false -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                    R1_1 = xa_cg_expr(E1, nil, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                    M0 = xa_cg_chk_fix_reg(0, nil, al_cdr(R1_1)),
                    K8_1 = (E2 * 8),
                    [Ctx1_1 | xa_emit(M0, cmp_ri(0, K8_1), xa_emit_bool_cmov(Cc), xa_finish_tail(Intail, Ctx1_1))]
                end
            end;
        false ->
            Usefx1 = case al_truthy(xa_atom_in_p(E2, Ctx)) of true -> xa_o2_typed_i64vecref_p(E1, Ctx, Mod); false -> nil end,
            Usefx2 = xa_o2_typed_i64vecref_p(E2, Ctx, Mod),
            Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
            Isf2 = case xa_expr_fixnum_p(E2, Ctx, Mod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Usefx2 end,
            case (al_truthy(Isf1) andalso al_truthy(Isf2) andalso (Usefx1 =:= nil orelse Usefx1 =:= []) andalso (Usefx2 =:= nil orelse Usefx2 =:= [])) of
                true -> xa_cg_inline_cmp_fast(Cc, E1, E2, Intail, Ctx, Mod);
                false ->
                    Pr = xa_cg_pair_args_fx(E1, E2, Ctx, Mod),
                    M0_1 = xa_cg_chk_fix2(Isf1, Isf2, al_cdr(Pr)),
                    M1 = xa_emit(M0_1, cmp_rr(7, 6)),
                    M2 = xa_emit_bool_cmov(Cc, M1),
                    [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M2)]
            end
    end.

%% Compile unary `(fx- x)` inline with a fixnum tag check and wrapping `neg rax`.
xa_cg_inline_fxneg_on(E1, Intail, Ctx, Mod) ->
    Usefx1 = xa_o2_typed_i64vecref_p(E1, Ctx, Mod),
    Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr_fx(E1, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    _Th1 = R1,
    _Th2 = al_cdr(_Th1),
    _Th3 = xa_cg_chk_fix_reg(0, Isf1, _Th2),
    _Th4 = xa_cmod_emit([61, 0], _Th3),
    _Th5 = xa_finish_tail(Intail, Ctx1, _Th4),
    [Ctx1 | _Th5].

%% Emit a binary fixnum ALU op (`add`/`sub`/`or`/`and`/`xor`) using direct reg-reg or reserved scratch-reg (`r10`/`r9`/`r11`) targeting when safe.
xa_cg_inline_fxbin_alu(Rrop, Comm, E1, E2, Intail, Ctx, Mod) ->
    Usefx1 = case al_truthy(xa_atom_in_p(E2, Ctx)) of true -> xa_o2_typed_i64vecref_p(E1, Ctx, Mod); false -> nil end,
    Usefx2 = xa_o2_typed_i64vecref_p(E2, Ctx, Mod),
    Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
    Isf2 = case xa_expr_fixnum_p(E2, Ctx, Mod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Usefx2 end,
    R1 = case al_truthy(Comm) of
        true -> xa_cg_reg_atom(E1, Ctx);
        false -> nil
    end,
    R2 = xa_cg_reg_atom(E2, Ctx),
    case (al_null((R2 =:= nil orelse R2 =:= [])) andalso (al_truthy(xa_atom_in_p(E1, Ctx)) orelse al_truthy(xa_cg_callee_saved_p(R2)) orelse (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(xa_cg_fx_tree_p(E1, Ctx, Mod))))) of
        true -> Saved = xa_fnctx_xfcslot(Ctx),
        Ev = case al_truthy(xa_atom_in_p(E1, Ctx)) of
            true -> [Ctx | xa_emit_atom_into(E1, 0, Ctx, Mod)];
            false ->
                Rr = xa_cg_expr_fx(E1, Ctx, Mod),
                [xa_ctx_restore_car(Saved, Rr) | al_cdr(Rr)]
        end,
        Ctx1 = al_car(Ev),
        _Th1 = Ev,
        _Th2 = al_cdr(_Th1),
        _Th3 = xa_cg_chk_fix_reg(0, Isf1, _Th2),
        _Th4 = xa_cg_chk_fix_reg(R2, Isf2, _Th3),
        _Th5 = xa_cmod_emit([Rrop, 0, R2], _Th4),
        _Th6 = xa_finish_tail(Intail, Ctx1, _Th5),
        [Ctx1 | _Th6];
        false -> case (al_truthy(Comm) andalso al_null((R1 =:= nil orelse R1 =:= [])) andalso (al_truthy(xa_atom_in_p(E2, Ctx)) orelse al_truthy(xa_cg_callee_saved_p(R1)) orelse (al_truthy(xa_cmod_o2_p(Mod)) andalso al_truthy(xa_cg_fx_tree_p(E2, Ctx, Mod))))) of
            true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
            Ev_1 = case al_truthy(xa_atom_in_p(E2, Ctx)) of
                true -> [Ctx | xa_emit_atom_into(E2, 0, Ctx, Mod)];
                false ->
                    Rr_1 = xa_cg_expr_fx(E2, Ctx, Mod),
                    [xa_ctx_restore_car(Saved_1, Rr_1) | al_cdr(Rr_1)]
            end,
            Ctx1_1 = al_car(Ev_1),
            _Th1_1 = Ev_1,
            _Th2_1 = al_cdr(_Th1_1),
            _Th3_1 = xa_cg_chk_fix_reg(0, Isf2, _Th2_1),
            _Th4_1 = xa_cg_chk_fix_reg(R1, Isf1, _Th3_1),
            _Th5_1 = xa_cmod_emit([Rrop, 0, R1], _Th4_1),
            _Th6_1 = xa_finish_tail(Intail, Ctx1_1, _Th5_1),
            [Ctx1_1 | _Th6_1];
            false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_fnctx_xfcleaf(Ctx)) andalso al_null(xa_atom_in_p(E1, Ctx)) andalso al_null(xa_atom_in_p(E2, Ctx)) andalso (not al_null(xa_cg_pick_alu_treg(xa_fnctx_xfcenv(Ctx)))) andalso al_truthy(xa_cg_fx_tree_p(E2, Ctx, Mod))) of
                true -> Treg = xa_cg_pick_alu_treg(xa_fnctx_xfcenv(Ctx)),
                Saved_2 = xa_fnctx_xfcslot(Ctx),
                R1ev = xa_cg_expr(E1, nil, Ctx, Mod),
                Ctx1_2 = xa_ctx_restore_car(Saved_2, R1ev),
                Oldenv = xa_fnctx_xfcenv(Ctx1_2),
                Resctx = xa_ctx_reserve_reg(Ctx1_2, Treg),
                M1 = xa_emit(al_cdr(R1ev), mov_rr(Treg, 0)),
                R2ev = xa_cg_expr_fx(E2, Resctx, M1),
                Ctx2 = xa_ctx_with_env(xa_ctx_restore_car(Saved_2, R2ev), Oldenv),
                M2 = xa_cg_chk_fix_reg(0, Isf2, xa_cg_chk_fix_reg(Treg, xa_expr_fixnum_p(E1, Ctx, Mod), al_cdr(R2ev))),
                M3 = case al_truthy(Comm) of
                    true -> xa_cmod_emit([Rrop, 0, Treg], M2);
                    false -> xa_cmod_emit([Rrop, 0, 6], xa_emit(xa_emit(M2, mov_rr(6, 0)), mov_rr(0, Treg)))
                end,
                [Ctx2 | xa_finish_tail(Intail, Ctx2, M3)];
                false -> Pr = xa_cg_pair_args_alu_fx(E1, E2, Ctx, Mod),
                M0 = xa_cg_chk_fix_alu(Isf1, Isf2, al_cdr(Pr)),
                M1_1 = xa_cmod_emit([Rrop, 0, 6], M0),
                [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M1_1)]
            end
        end
    end.

%% Compile wrapping fixnum `fx+`/`fx-` inline, folding small immediate operands and eliding proven tag checks.
xa_cg_inline_fxaddsub(Rrop, Riop, E1, E2, Intail, Ctx, Mod) ->
    case al_truthy(xa_small_fix_imm_p(E2)) of
        true -> xa_cg_inline_fx_riop(Riop, E1, E2, Intail, Ctx, Mod);
        false -> case ((Rrop =:= 23) andalso al_truthy(xa_small_fix_imm_p(E1))) of
            true -> xa_cg_inline_fx_riop(Riop, E2, E1, Intail, Ctx, Mod);
            false -> xa_cg_inline_fxbin_alu(Rrop, (Rrop =:= 23), E1, E2, Intail, Ctx, Mod)
        end
    end.

%% Emit an immediate fixnum arithmetic or bitwise instruction (`add`/`sub`/`and`/`or`/`xor` with `k * 8`), eliding no-op 0.
xa_cg_inline_fx_riop(Riop, E1, K, Intail, Ctx, Mod) ->
    Usefx1 = xa_o2_typed_i64vecref_p(E1, Ctx, Mod),
    Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr_fx(E1, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = xa_cg_chk_fix_reg(0, Isf1, al_cdr(R1)),
    case ((K =:= 0) andalso (not (Riop =:= 31))) of
        true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, M0)];
        false ->
            K8 = (K * 8),
            M1 = xa_cmod_emit([Riop, 0, K8], M0),
            [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)]
    end.

%% Compile `fxand`/`fxor`/`fxxor` inline on tagged fixnums (low 3 tag bits remain 0) with small-immediate specialization.
xa_cg_inline_fxbit(Rrop, Riop, E1, E2, Intail, Ctx, Mod) ->
    case al_truthy(xa_small_fix_imm_p(E2)) of
        true -> xa_cg_inline_fx_riop(Riop, E1, E2, Intail, Ctx, Mod);
        false -> case al_truthy(xa_small_fix_imm_p(E1)) of
            true -> xa_cg_inline_fx_riop(Riop, E2, E1, Intail, Ctx, Mod);
            false -> xa_cg_inline_fxbin_alu(Rrop, true, E1, E2, Intail, Ctx, Mod)
        end
    end.

%% Compile wrapping fixnum `fx*` inline, specializing constant factors or untagging one operand before `imul`.
xa_cg_inline_fxmul_on(E1, E2, Intail, Ctx, Mod) ->
    case al_truthy(xa_mul_const_ok_p(E2)) of
        true -> xa_cg_inline_fxmul_const_on(E1, E2, Intail, Ctx, Mod);
        false -> case al_truthy(xa_mul_const_ok_p(E1)) of
            true -> xa_cg_inline_fxmul_const_on(E2, E1, Intail, Ctx, Mod);
            false -> Usefx1 = case al_truthy(xa_atom_in_p(E2, Ctx)) of true -> xa_o2_typed_i64vecref_p(E1, Ctx, Mod); false -> nil end,
            Usefx2 = xa_o2_typed_i64vecref_p(E2, Ctx, Mod),
            Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
            Isf2 = case xa_expr_fixnum_p(E2, Ctx, Mod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Usefx2 end,
            Pr = xa_cg_pair_args_alu_fx(E1, E2, Ctx, Mod),
            M0 = xa_cg_chk_fix_alu(Isf1, Isf2, al_cdr(Pr)),
            M1 = xa_emit(M0, sar_ri(0, 3)),
            M2 = xa_emit(M1, imul_rr(0, 6)),
            [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M2)]
        end
    end.

%% Compile wrapping `fx*` by a constant using `0`/`1`/`-1`, power-of-two `shl`, `imul-rri`, or 64-bit `imul-rr`.
xa_cg_inline_fxmul_const_on(E1, K, Intail, Ctx, Mod) ->
    Usefx1 = xa_o2_typed_i64vecref_p(E1, Ctx, Mod),
    Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr_fx(E1, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = xa_cg_chk_fix_reg(0, Isf1, al_cdr(R1)),
    case (K =:= 1) of
        true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, M0)];
        false -> case (K =:= 0) of
            true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, xa_emit(M0, mov_ri(0, 0)))];
            false -> case (K =:= -1) of
                true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, xa_emit(M0, neg_r(0)))];
                false -> P2 = case (K > 0) of
                    true -> xa_pow2_exp(K);
                    false -> nil
                end,
                case al_null((P2 =:= nil orelse P2 =:= [])) of
                    true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, xa_emit(M0, shl_ri(0, P2)))];
                    false -> case al_truthy(xa_i32_fits(K)) of
                        true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, xa_emit(M0, imul_rri(0, 0, K)))];
                        false -> [Ctx1 | xa_emit(M0, mov_ri(1, K), imul_rr(0, 1), xa_finish_tail(Intail, Ctx1))]
                    end
                end
            end
        end
    end.

%% Compile `fx/` and `fxmod` inline via power-of-two shift/mask or magic-multiplier division, else calling `rt_b_fx_div`/`mod`.
xa_cg_inline_fxdivmod(Ismod, E1, E2, Intail, Ctx, Mod) ->
    Isf1 = xa_expr_fixnum_p(E1, Ctx, Mod),
    P2 = xa_pow2_exp(E2),
    case al_null((P2 =:= nil orelse P2 =:= [])) of
        true -> case al_truthy(Isf1) of
            true -> xa_cg_divmod_pow2_fast(Ismod, E1, E2, P2, Intail, Ctx, Mod);
            false ->
                Saved = xa_fnctx_xfcslot(Ctx),
                R1 = xa_cg_expr(E1, nil, Ctx, Mod),
                Ctx1 = xa_ctx_restore_car(Saved, R1),
                _Th1 = R1,
                _Th2 = al_cdr(_Th1),
                _Th3 = xa_cg_chk_fix_reg(0, nil, _Th2),
                _Th4 = xa_cg_divmod_pow2_body(Ismod, E2, P2, _Th3),
                _Th5 = xa_finish_tail(Intail, Ctx1, _Th4),
                [Ctx1 | _Th5]
        end;
        false -> case (is_number(E2) andalso (E2 >= 1) andalso (E2 =< 2147483647)) of
            true -> case al_truthy(Isf1) of
                true -> xa_cg_divmod_posconst_fast(Ismod, E1, E2, Intail, Ctx, Mod);
                false ->
                    Saved_1 = xa_fnctx_xfcslot(Ctx),
                    R1_1 = xa_cg_expr(E1, nil, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                    _Th1_1 = R1_1,
                    _Th2_1 = al_cdr(_Th1_1),
                    _Th3_1 = xa_cg_chk_fix_reg(0, nil, _Th2_1),
                    _Th4_1 = xa_cg_divmod_posconst_body(Ismod, E2, _Th3_1),
                    _Th5_1 = xa_finish_tail(Intail, Ctx1_1, _Th4_1),
                    [Ctx1_1 | _Th5_1]
            end;
            false -> case al_truthy(Ismod) of
                true -> xa_cg_fixed2("rt_b_fx_mod", [E1, E2], Intail, Ctx, Mod);
                false -> xa_cg_fixed2("rt_b_fx_div", [E1, E2], Intail, Ctx, Mod)
            end
        end
    end.

%% Compile `fxshl` inline via constant `shl` (mod 64) or variable `shl-rcl` (preserving 0 tag bits).
xa_cg_inline_fxshl_on(E1, E2, Intail, Ctx, Cmod) ->
    case is_number(E2) of
        true -> xa_cg_inline_fxshl_const_on(E1, al_mod(E2, 64), Intail, Ctx, Cmod);
        false ->
            Usefx1 = case al_truthy(xa_atom_in_p(E2, Ctx)) of true -> xa_o2_typed_i64vecref_p(E1, Ctx, Cmod); false -> nil end,
            Usefx2 = xa_o2_typed_i64vecref_p(E2, Ctx, Cmod),
            Isf1 = case xa_expr_fixnum_p(E1, Ctx, Cmod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
            Isf2 = case xa_expr_fixnum_p(E2, Ctx, Cmod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Usefx2 end,
            Pr = xa_cg_pair_args_fx(E1, E2, Ctx, Cmod),
            M0 = xa_cg_chk_fix2(Isf1, Isf2, al_cdr(Pr)),
            M1 = xa_emit(M0, mov_rr(1, 6)),
            M2 = xa_emit(M1, sar_ri(1, 3)),
            M3 = xa_emit(M2, mov_rr(0, 7)),
            M4 = xa_emit(M3, shl_rcl(0)),
            [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M4)]
    end.

%% Emit a constant-shift `fxshl` on a tag-checked fixnum (no-op when shift is 0).
xa_cg_inline_fxshl_const_on(E1, Sh, Intail, Ctx, Mod) ->
    Usefx1 = xa_o2_typed_i64vecref_p(E1, Ctx, Mod),
    Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr_fx(E1, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = xa_cg_chk_fix_reg(0, Isf1, al_cdr(R1)),
    case (Sh =:= 0) of
        true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, M0)];
        false ->
            M1 = xa_emit(M0, shl_ri(0, Sh)),
            [Ctx1 | xa_finish_tail(Intail, Ctx1, M1)]
    end.

%% Compile arithmetic `fxshr` inline via constant shift or variable untag-shift-retag sequence.
xa_cg_inline_fxshr_on(E1, E2, Intail, Ctx, Cmod) ->
    case is_number(E2) of
        true -> xa_cg_inline_fxshr_const_on(E1, al_mod(E2, 64), Intail, Ctx, Cmod);
        false ->
            Usefx1 = case al_truthy(xa_atom_in_p(E2, Ctx)) of true -> xa_o2_typed_i64vecref_p(E1, Ctx, Cmod); false -> nil end,
            Usefx2 = xa_o2_typed_i64vecref_p(E2, Ctx, Cmod),
            Isf1 = case xa_expr_fixnum_p(E1, Ctx, Cmod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
            Isf2 = case xa_expr_fixnum_p(E2, Ctx, Cmod) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Usefx2 end,
            Pr = xa_cg_pair_args_fx(E1, E2, Ctx, Cmod),
            M0 = xa_cg_chk_fix2(Isf1, Isf2, al_cdr(Pr)),
            M1 = xa_emit(M0, mov_rr(1, 6)),
            M2 = xa_emit(M1, sar_ri(1, 3)),
            M3 = xa_emit(M2, mov_rr(0, 7)),
            M4 = xa_emit(M3, sar_ri(0, 3)),
            M5 = xa_emit(M4, sar_rcl(0)),
            M6 = xa_emit(M5, shl_ri(0, 3)),
            [al_car(Pr) | xa_finish_tail(Intail, al_car(Pr), M6)]
    end.

%% Emit a constant arithmetic right shift on a fixnum using fast shift+mask when `sh <= 60`.
xa_cg_inline_fxshr_const_on(E1, Sh, Intail, Ctx, Mod) ->
    Usefx1 = xa_o2_typed_i64vecref_p(E1, Ctx, Mod),
    Isf1 = case xa_expr_fixnum_p(E1, Ctx, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Usefx1 end,
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_expr_fx(E1, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    M0 = xa_cg_chk_fix_reg(0, Isf1, al_cdr(R1)),
    case (Sh =:= 0) of
        true -> [Ctx1 | xa_finish_tail(Intail, Ctx1, M0)];
        false -> case (Sh =< 60) of
            true -> xa_cg_inline_fxshr_fast(Sh, Ctx1, M0, Intail);
            false -> [Ctx1 | xa_emit(M0, sar_ri(0, 3), sar_ri(0, Sh), shl_ri(0, 3), xa_finish_tail(Intail, Ctx1))]
        end
    end.

%% Fast path for `(fxshr x sh)` (`1 <= sh <= 60`): shift tagged fixnum directly and clear the low 3 tag bits.
xa_cg_inline_fxshr_fast(Sh, Ctx, Mod, Intail) ->
    [Ctx | xa_emit(Mod, sar_ri(0, Sh), and_ri(0, -8), xa_finish_tail(Intail, Ctx))].

%% Check whether a parameter name is still marked true (loop-invariant) in the LICM AVL set.
xa_licm_in_set_p(Nm, Set) ->
    Hit = xa_avl_get(Nm, Set),
    case al_null((Hit =:= nil orelse Hit =:= [])) of true -> al_cdr(Hit); false -> nil end.

%% Initialize the LICM candidate set with all non-mutable, non-boxed function parameters.
xa_licm_inv_init(Pnames, Mset, Boxed, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Acc;
        false ->
            Pn = al_car(Pnames),
            case (al_null(xa_avl_get(Pn, Mset)) andalso al_null(xa_avl_get(Pn, Boxed))) of
                true -> xa_licm_inv_init(al_cdr(Pnames), Mset, Boxed, xa_avl_put(Pn, true, Acc));
                false -> xa_licm_inv_init(al_cdr(Pnames), Mset, Boxed, Acc)
            end
    end.

%% Remove any parameter from the LICM invariant set whose corresponding argument changes in a self-recursive call.
xa_licm_drop_self_args(Args, Pnames, Shad, Cands) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Cands;
        false ->
            Pn = al_car(Pnames),
            A = al_car(Args),
            case (is_atom(A) andalso (al_str(A) =:= Pn) andalso al_null(xa_avl_get(Pn, Shad))) of
                true -> xa_licm_drop_self_args(al_cdr(Args), al_cdr(Pnames), Shad, Cands);
                false -> xa_licm_drop_self_args(al_cdr(Args), al_cdr(Pnames), Shad, xa_avl_put(Pn, nil, Cands))
            end
    end.

%% Walk a function body to detect self-recursion and determine which parameters are passed unchanged on every self-call.
xa_licm_inv_loop(Stk, Fname, Arity, Pnames, HasTco, Cands) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            case al_truthy(HasTco) of
                true -> Cands;
                false -> nil
            end;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Shad = al_cdr(Top),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_licm_inv_loop(xa_push_exprs_with(Shad, Rem, Expr), Fname, Arity, Pnames, HasTco, Cands);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands);
                                false -> case (Hn =:= "let") of
                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true ->
                                            Bnds = al_car(Args),
                                            S1 = xa_push_let_rhss(Bnds, Shad, Rem),
                                            Nshad = xa_sym_set_add_list(xa_let_bind_names(Bnds, nil), Shad),
                                            xa_licm_inv_loop(xa_push_exprs_with(Nshad, S1, al_cdr(Args)), Fname, Arity, Pnames, HasTco, Cands);
                                        false -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands)
                                    end;
                                    false -> case (Hn =:= "let*") of
                                        true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true ->
                                                Res = xa_o2_ord_push_letstar(al_car(Args), Shad, Rem),
                                                xa_licm_inv_loop(xa_push_exprs_with(al_car(Res), al_cdr(Res), al_cdr(Args)), Fname, Arity, Pnames, HasTco, Cands);
                                            false -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands)
                                        end;
                                        false -> case (Hn =:= "mv-let") of
                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                                true ->
                                                    S1_1 = [[al_nth(1, Args) | Shad] | Rem],
                                                    Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                                                    xa_licm_inv_loop(xa_push_exprs_with(Nshad_1, S1_1, al_cdr(al_cdr(Args))), Fname, Arity, Pnames, HasTco, Cands);
                                                false -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands)
                                            end;
                                            false -> case (Hn =:= "lambda") of
                                                true -> case (is_list(Args) andalso Args =/= []) of
                                                    true ->
                                                        Nshad_2 = xa_sym_set_add_list(al_car(Args), Shad),
                                                        xa_licm_inv_loop(xa_push_exprs_with(Nshad_2, Rem, al_cdr(Args)), Fname, Arity, Pnames, HasTco, Cands);
                                                    false -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands)
                                                end;
                                                false -> case (Hn =:= "case") of
                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                        true -> xa_licm_inv_loop([[al_car(Args) | Shad] | xa_push_case_clauses(al_cdr(Args), Shad, Rem)], Fname, Arity, Pnames, HasTco, Cands);
                                                        false -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands)
                                                    end;
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_licm_inv_loop(xa_push_cond_clauses(Args, Shad, Rem), Fname, Arity, Pnames, HasTco, Cands);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                true -> xa_licm_inv_loop([[al_nth(1, Args) | Shad] | Rem], Fname, Arity, Pnames, HasTco, Cands);
                                                                false -> xa_licm_inv_loop(Rem, Fname, Arity, Pnames, HasTco, Cands)
                                                            end;
                                                            false -> case ((Hn =:= Fname) andalso al_null(xa_avl_get(Hn, Shad)) andalso (xa_list_len(Args) =:= Arity)) of
                                                                true -> Nc = xa_licm_drop_self_args(Args, Pnames, Shad, Cands),
                                                                xa_licm_inv_loop(xa_push_exprs_with(Shad, Rem, Args), Fname, Arity, Pnames, true, Nc);
                                                                false -> xa_licm_inv_loop(xa_push_exprs_with(Shad, Rem, Args), Fname, Arity, Pnames, HasTco, Cands)
                                                            end
                                                        end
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

%% Identify the set of loop-invariant parameters for a self-TCO function eligible for `-O2` LICM hoisting.
xa_licm_inv_params(Fname, Pnames, Mset, Boxed, Body) ->
    Init = xa_licm_inv_init(Pnames, Mset, Boxed, nil),
    case (Init =:= nil orelse Init =:= []) of
        true -> nil;
        false -> xa_licm_inv_loop(xa_push_exprs_with(nil, nil, Body), Fname, xa_list_len(Pnames), Pnames, nil, Init)
    end.

%% Verify an integer subexpression inside an `f64` LICM candidate uses only invariant fixnums and trap-free `fx*` ops.
xa_licm_safe_fix_loop(Wl, Invset, Shad, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            Expr = al_car(Wl),
            Rem = al_cdr(Wl),
            case is_number(Expr) of
                true -> case al_truthy(xa_fixnum_fits(Expr)) of
                    true -> xa_licm_safe_fix_loop(Rem, Invset, Shad, Ctx, Mod);
                    false -> nil
                end;
                false -> case is_atom(Expr) of
                    true -> Nm = al_str(Expr),
                    case (al_null(xa_avl_get(Nm, Shad)) andalso al_truthy(xa_licm_in_set_p(Nm, Invset)) andalso (xa_lex_lookup(Nm, xa_fnctx_xfcfix(Ctx)) =:= 1)) of
                        true -> xa_licm_safe_fix_loop(Rem, Invset, Shad, Ctx, Mod);
                        false -> nil
                    end;
                    false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                        true -> nil;
                        false -> Hn = al_str(al_car(Expr)),
                        case ((not al_null(xa_avl_get(Hn, Shad))) orelse al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                            true -> nil;
                            false ->
                                Args = al_cdr(Expr),
                                Argc = xa_list_len(Args),
                                case ((Argc =:= 1) andalso (Hn =:= "fx-")) of
                                    true -> xa_licm_safe_fix_loop([al_car(Args) | Rem], Invset, Shad, Ctx, Mod);
                                    false -> case ((Argc =:= 2) andalso ((Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fx*") orelse (Hn =:= "fxand") orelse (Hn =:= "fxor") orelse (Hn =:= "fxxor") orelse (Hn =:= "fxshl") orelse (Hn =:= "fxshr"))) of
                                        true -> xa_licm_safe_fix_loop([al_car(Args) | [al_nth(1, Args) | Rem]], Invset, Shad, Ctx, Mod);
                                        false -> nil
                                    end
                                end
                        end
                    end
                end
            end
    end.

%% Check whether an expression is a trap-free field read from a loop-invariant, entry-verified raw `f64` struct parameter.
xa_licm_verified_f64_acc_p(Hname, Args, Invset, Shad, Ctx, Mod) ->
    Argc = xa_list_len(Args),
    case ((Argc =:= 1) andalso al_null(xa_avl_get(Hname, Shad))) of
        true -> AccCi = case al_null(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) of
            true -> xa_f64_struct_acc_idx(Hname, Args, Ctx, Mod);
            false -> nil
        end,
        case ((is_list(AccCi) andalso AccCi =/= []) andalso (al_car(AccCi) =:= raw)) of
            true ->
                S = al_car(Args),
                case is_atom(S) of true -> case al_null(xa_avl_get(al_str(S), Shad)) of true -> case al_truthy(xa_licm_in_set_p(al_str(S), Invset)) of true -> al_null(al_null(xa_verified_raw_struct_param_p(S, 120, al_cdr(AccCi), Ctx, Mod))); false -> nil end; false -> nil end; false -> nil end;
            false -> nil
        end;
        false -> case ((Argc =:= 2) andalso ((Hname =:= "__xa_raw_f64_ref") orelse (((Hname =:= "vec-ref") orelse (Hname =:= "at")) andalso al_null(xa_avl_get(Hname, Shad)) andalso al_truthy(xa_unshadowed_builtin_p(Hname, Ctx, Mod))))) of
            true -> S_1 = al_car(Args),
            case is_atom(S_1) of true -> case al_null(xa_avl_get(al_str(S_1), Shad)) of true -> case al_truthy(xa_licm_in_set_p(al_str(S_1), Invset)) of true -> al_null(al_null(xa_verified_raw_struct_param_p(S_1, 120, al_nth(1, Args), Ctx, Mod))); false -> nil end; false -> nil end; false -> nil end;
            false -> nil
        end
    end.

%% Verify an `f64` LICM candidate expression is completely trap-free and depends solely on loop-invariant parameters.
xa_licm_trapfree_loop(Wl, Invset, Shad, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            It = al_car(Wl),
            Rem = al_cdr(Wl),
            Expr = al_car(It),
            Depth = al_cdr(It),
            case (Depth > 7) of
                true -> nil;
                false -> case is_atom(Expr) of
                    true -> Nm = al_str(Expr),
                    case (al_null(xa_avl_get(Nm, Shad)) andalso al_truthy(xa_licm_in_set_p(Nm, Invset)) andalso (xa_lex_lookup(Nm, xa_fnctx_xfcfix(Ctx)) =:= "f64")) of
                        true -> xa_licm_trapfree_loop(Rem, Invset, Shad, Ctx, Mod);
                        false -> nil
                    end;
                    false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                        true -> nil;
                        false -> Hn = al_str(al_car(Expr)),
                        Args = al_cdr(Expr),
                        case al_truthy(xa_licm_verified_f64_acc_p(Hn, Args, Invset, Shad, Ctx, Mod)) of
                            true -> xa_licm_trapfree_loop(Rem, Invset, Shad, Ctx, Mod);
                            false -> case ((not al_null(xa_avl_get(Hn, Shad))) orelse al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                                true -> nil;
                                false -> Argc = xa_list_len(Args),
                                case ((Argc =:= 1) andalso (Hn =:= "f64")) of
                                    true -> case al_truthy(xa_licm_safe_fix_loop([al_car(Args)], Invset, Shad, Ctx, Mod)) of
                                        true -> xa_licm_trapfree_loop(Rem, Invset, Shad, Ctx, Mod);
                                        false -> nil
                                    end;
                                    false -> case ((Argc =:= 2) andalso ((Hn =:= "f64+") orelse (Hn =:= "f64-") orelse (Hn =:= "f64*"))) of
                                        true -> case (Depth >= 7) of
                                            true -> nil;
                                            false -> xa_licm_trapfree_loop([[al_car(Args) | Depth] | [[al_nth(1, Args) | (Depth + 1)] | Rem]], Invset, Shad, Ctx, Mod)
                                        end;
                                        false -> case (((Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*")) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
                                            true -> case (Argc =:= 2) of
                                                true -> case (Depth >= 7) of
                                                    true -> nil;
                                                    false -> xa_licm_trapfree_loop([[al_car(Args) | Depth] | [[al_nth(1, Args) | (Depth + 1)] | Rem]], Invset, Shad, Ctx, Mod)
                                                end;
                                                false -> case ((Argc >= 3) andalso ((Hn =:= "+") orelse (Hn =:= "*"))) of
                                                    true -> Fop = case (Hn =:= "+") of
                                                        true -> "f64+";
                                                        false -> "f64*"
                                                    end,
                                                    case ((not al_null(xa_avl_get(Fop, Shad))) orelse al_null(xa_unshadowed_builtin_p(Fop, Ctx, Mod))) of
                                                        true -> nil;
                                                        false ->
                                                            Folded = xa_f64_left_fold(al_sym(Fop), al_car(Args), al_cdr(Args)),
                                                            xa_licm_trapfree_loop([[Folded | Depth] | Rem], Invset, Shad, Ctx, Mod)
                                                    end;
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

%% Gate checking whether an `f64` subexpression is trap-free, invariant, and unboxable into `xmm12..xmm15` for LICM.
xa_licm_hoistable_p(Expr, Invset, Shad, Ctx, Mod) ->
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
        true -> nil;
        false -> case (not (xa_expr_type(Expr, Ctx, Mod) =:= "f64")) of
            true -> nil;
            false -> case al_truthy(xa_licm_trapfree_loop([[Expr | 0]], Invset, Shad, Ctx, Mod)) of true -> xa_f64_unboxable_p(Expr, Ctx, Mod, 0); false -> nil end
        end
    end.

%% Check whether an expression is already present in the collected LICM candidate list.
xa_licm_cand_has_p(Expr, Cands) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false -> case (Expr =:= al_car(al_car(Cands))) of
            true -> true;
            false -> xa_licm_cand_has_p(Expr, al_cdr(Cands))
        end
    end.

%% Check whether an AST node is an unshadowed reference to a loop-invariant parameter of the current function.
xa_licm_inv_param_p(E, Invset, Shad, Ctx) ->
    case al_null(is_atom(E)) of
        true -> nil;
        false ->
            Nm = al_str(E),
            case al_null(xa_avl_get(Nm, Shad)) of true -> case al_truthy(xa_licm_in_set_p(Nm, Invset)) of true -> (al_null(al_null(xa_pnames_find_idx(Nm, xa_fnctx_xfcparams(Ctx), 0))) andalso (xa_env_count_name(Nm, xa_fnctx_xfcenv(Ctx), 0) =:= 1)); false -> nil end; false -> nil end
    end.

%% Verify a GPR fixnum LICM candidate uses only constants, invariant fixnum params, and trap-free wrapping `fx*` ops.
xa_licm_gpr_fix_loop(Wl, Invset, Shad, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            It = al_car(Wl),
            Rem = al_cdr(Wl),
            Expr = al_car(It),
            Depth = al_cdr(It),
            case (Depth > 7) of
                true -> nil;
                false -> case is_number(Expr) of
                    true -> case al_truthy(xa_fixnum_fits(Expr)) of
                        true -> xa_licm_gpr_fix_loop(Rem, Invset, Shad, Ctx, Mod);
                        false -> nil
                    end;
                    false -> case is_atom(Expr) of
                        true -> case (al_truthy(xa_licm_inv_param_p(Expr, Invset, Shad, Ctx)) andalso (xa_lex_lookup(al_str(Expr), xa_fnctx_xfcfix(Ctx)) =:= 1)) of
                            true -> xa_licm_gpr_fix_loop(Rem, Invset, Shad, Ctx, Mod);
                            false -> nil
                        end;
                        false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                            true -> nil;
                            false -> Hn = al_str(al_car(Expr)),
                            case ((not al_null(xa_avl_get(Hn, Shad))) orelse al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
                                true -> nil;
                                false ->
                                    Args = al_cdr(Expr),
                                    Argc = xa_list_len(Args),
                                    case ((Argc =:= 1) andalso (Hn =:= "fx-")) of
                                        true -> case (Depth >= 7) of
                                            true -> nil;
                                            false -> xa_licm_gpr_fix_loop([[al_car(Args) | (Depth + 1)] | Rem], Invset, Shad, Ctx, Mod)
                                        end;
                                        false -> case ((Argc =:= 2) andalso ((Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fx*") orelse (Hn =:= "fxand") orelse (Hn =:= "fxor") orelse (Hn =:= "fxxor") orelse (Hn =:= "fxshl") orelse (Hn =:= "fxshr"))) of
                                            true -> case (Depth >= 7) of
                                                true -> nil;
                                                false -> xa_licm_gpr_fix_loop([[al_car(Args) | (Depth + 1)] | [[al_nth(1, Args) | (Depth + 1)] | Rem]], Invset, Shad, Ctx, Mod)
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

%% Check whether a length call on a typed, loop-invariant container parameter is trap-free and hoistable into a GPR.
xa_licm_gpr_len_ok_p(Hn, Args, Invset, Shad, Ctx, Mod, HasCfext) ->
    case (not (xa_list_len(Args) =:= 1)) of
        true -> nil;
        false -> case ((not al_null(xa_avl_get(Hn, Shad))) orelse al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
            true -> nil;
            false -> P = al_car(Args),
            case al_null(xa_licm_inv_param_p(P, Invset, Shad, Ctx)) of
                true -> nil;
                false ->
                    Pt = xa_expr_type(P, Ctx, Mod),
                    case (not (xa_lex_lookup(al_str(P), xa_fnctx_xfcfix(Ctx)) =:= Pt)) of
                        true -> nil;
                        false -> case (Hn =:= "string-length") of
                            true -> (Pt =:= "str");
                            false -> case (Hn =:= "vec-len") of
                                true -> case xa_boxed_vec_type_p(Pt, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((Pt =:= "vec") andalso (HasCfext =:= nil orelse HasCfext =:= [])) end;
                                false -> case (Hn =:= "i64-vec-len") of
                                    true -> (Pt =:= "i64-vec");
                                    false -> case (Hn =:= "f32-vec-len") of
                                        true -> (Pt =:= "f32-vec");
                                        false -> case (Hn =:= "i32-vec-len") of
                                            true -> (Pt =:= "i32-vec");
                                            false -> case (Hn =:= "u8-vec-len") of
                                                true -> (Pt =:= "u8-vec");
                                                false -> case (Hn =:= "f64-vec-len") of
                                                    true -> ((Pt =:= "f64-vec") andalso (HasCfext =:= nil orelse HasCfext =:= []));
                                                    false -> case (Hn =:= "map-len") of
                                                        true -> (Pt =:= "map");
                                                        false -> case (Hn =:= "slice-len") of
                                                            true -> (Pt =:= "slice");
                                                            false -> case (Hn =:= "len") of
                                                                true -> case (Pt =:= "str") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xa_boxed_vec_type_p(Pt, Mod) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> ((Pt =:= "i64-vec") orelse (Pt =:= "f32-vec") orelse (Pt =:= "i32-vec") orelse (Pt =:= "u8-vec") orelse (Pt =:= "map") orelse (Pt =:= "slice") orelse ((HasCfext =:= nil orelse HasCfext =:= []) andalso ((Pt =:= "vec") orelse (Pt =:= "f64-vec")))) end end;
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

%% Match a 1-arg inlineable struct getter whose body is a trap-free `vec-ref`/`at` on a boxed struct for GPR LICM.
xa_licm_gpr_acc_idx(Hn, Pt, Nf, Mod) ->
    Frec = xa_sb_get_val(Hn, xa_cmod_xcmfuns(Mod)),
    Ihit = xa_sb_get(Hn, xa_cmod_xcminline(Mod)),
    case ((Frec =:= nil orelse Frec =:= []) orelse (Ihit =:= nil orelse Ihit =:= [])) of
        true -> nil;
        false -> case (al_null(al_nth(3, Frec)) orelse (not (al_nth(1, Frec) =:= 1)) orelse al_truthy(xa_fn_needs_ret_guard_p(Hn, Mod)) orelse al_truthy(xa_fn_returns_raw_i64_p(Hn, Mod))) of
            true -> nil;
            false -> Fptypes = xa_typ_fn_params(Hn, Mod),
            case ((Fptypes =:= nil orelse Fptypes =:= []) orelse (not (al_car(Fptypes) =:= Pt))) of
                true -> nil;
                false ->
                    Fparams = al_nth(2, Frec),
                    Fbody = al_nth(3, Frec),
                    case ((not (xa_list_len(Fparams) =:= 1)) orelse al_null((is_list(Fbody) andalso Fbody =/= [])) orelse (not al_null(al_cdr(Fbody)))) of
                        true -> nil;
                        false ->
                            Fpname = al_str(al_car(Fparams)),
                            E = al_car(Fbody),
                            case (al_null((is_list(E) andalso E =/= [])) orelse al_null(is_atom(al_car(E))) orelse (not (xa_list_len(al_cdr(E)) =:= 2))) of
                                true -> nil;
                                false ->
                                    Bhn = al_str(al_car(E)),
                                    Bargs = al_cdr(E),
                                    case (((Bhn =:= "vec-ref") orelse (Bhn =:= "at")) andalso (not (Bhn =:= Fpname)) andalso al_null(xa_sb_has_p(Bhn, xa_cmod_xcmfuns(Mod))) andalso is_atom(al_car(Bargs)) andalso (al_str(al_car(Bargs)) =:= Fpname)) of
                                        true ->
                                            Idx = al_nth(1, Bargs),
                                            case (is_number(Idx) andalso (Idx >= 0) andalso (Idx =< Nf)) of
                                                true -> Idx;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end
                    end
            end
        end
    end.

%% Check whether a constant field read or getter call on a typed, loop-invariant boxed struct is hoistable into a GPR.
xa_licm_gpr_struct_ref_ok_p(Hn, Args, Invset, Shad, Ctx, Mod) ->
    Argc = xa_list_len(Args),
    case ((Argc =:= 2) andalso ((Hn =:= "vec-ref") orelse (Hn =:= "at"))) of
        true -> case ((not al_null(xa_avl_get(Hn, Shad))) orelse al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod))) of
            true -> nil;
            false ->
                P = al_car(Args),
                Idx = al_nth(1, Args),
                case (al_null(xa_licm_inv_param_p(P, Invset, Shad, Ctx)) orelse al_null(is_number(Idx))) of
                    true -> nil;
                    false ->
                        Pt = xa_expr_type(P, Ctx, Mod),
                        case (al_null(is_list(Pt)) orelse (not (xa_lex_lookup(al_str(P), xa_fnctx_xfcfix(Ctx)) =:= Pt))) of
                            true -> nil;
                            false ->
                                Nf = xa_typ_struct_nf(Pt, Mod),
                                (is_number(Nf) andalso al_null(xa_raw_struct_p(Pt, Mod)) andalso al_null(xa_adt_type_p(Pt, Mod)) andalso (Idx >= 0) andalso (Idx =< Nf))
                        end
                end
        end;
        false -> case ((Argc =:= 1) andalso al_null(xa_avl_get(Hn, Shad)) andalso al_null(xa_lex_lookup(Hn, xa_fnctx_xfcenv(Ctx))) andalso al_null(xa_builtin_info(Hn))) of
            true -> P_1 = al_car(Args),
            case al_null(xa_licm_inv_param_p(P_1, Invset, Shad, Ctx)) of
                true -> nil;
                false ->
                    Pt_1 = xa_expr_type(P_1, Ctx, Mod),
                    case (al_null(is_list(Pt_1)) orelse (not (xa_lex_lookup(al_str(P_1), xa_fnctx_xfcfix(Ctx)) =:= Pt_1))) of
                        true -> nil;
                        false ->
                            Nf_1 = xa_typ_struct_nf(Pt_1, Mod),
                            case (al_null(is_number(Nf_1)) orelse al_truthy(xa_raw_struct_p(Pt_1, Mod)) orelse al_truthy(xa_adt_type_p(Pt_1, Mod))) of
                                true -> nil;
                                false -> (not al_null(xa_licm_gpr_acc_idx(Hn, Pt_1, Nf_1, Mod)))
                            end
                    end
            end;
            false -> nil
        end
    end.

%% Check whether an argument to a pure hoistable call is a loop-invariant parameter or a compile-time literal.
xa_licm_arg_inv_or_lit_p(A, Invset, Shad, Ctx) ->
    case al_truthy(xa_licm_inv_param_p(A, Invset, Shad, Ctx)) of
        true -> true;
        false -> case (is_number(A) andalso al_truthy(xa_fixnum_fits(A))) of
            true -> true;
            false -> case ((A =:= nil orelse A =:= []) orelse is_list(A)) of
                true -> true;
                false -> case is_atom(A) of
                    true -> Nm = al_str(A),
                    (((Nm =:= "nil") orelse (Nm =:= "t")) andalso al_null(xa_avl_get(Nm, Shad)) andalso al_null(xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx))));
                    false -> ((is_list(A) andalso A =/= []) andalso is_atom(al_car(A)) andalso (al_str(al_car(A)) =:= "quote") andalso al_pairp(al_cdr(A)) andalso al_null(al_cdr(al_cdr(A))))
                end
            end
        end
    end.

%% Check that every argument in a list is a loop-invariant parameter or literal for LICM pure-call hoisting.
xa_licm_args_inv_or_lit_p(Args, Invset, Shad, Ctx) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xa_licm_arg_inv_or_lit_p(al_car(Args), Invset, Shad, Ctx)) of
            true -> xa_licm_args_inv_or_lit_p(al_cdr(Args), Invset, Shad, Ctx);
            false -> nil
        end
    end.

%% Check whether an expression is an unquoted or quoted integer literal that fits in a tagged fixnum.
xa_licm_fixnum_lit_p(A) ->
    case is_number(A) of
        true -> xa_fixnum_fits(A);
        false -> case (is_list(A) andalso A =/= []) of true -> case is_atom(al_car(A)) of true -> case (al_str(al_car(A)) =:= "quote") of true -> case al_pairp(al_cdr(A)) of true -> case al_null(al_cdr(al_cdr(A))) of true -> case is_number(al_nth(1, A)) of true -> xa_fixnum_fits(al_nth(1, A)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end
    end.

%% Verify an argument to a hoistable pure call is either a fixnum literal or an unshadowed fixnum-typed local.
xa_licm_verified_fixnum_arg_p(A, Shad, Ctx) ->
    case al_truthy(xa_licm_fixnum_lit_p(A)) of
        true -> true;
        false -> case is_atom(A) of
            true -> Nm = al_str(A),
            (al_null(xa_avl_get(Nm, Shad)) andalso (not al_null(xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx)))) andalso (xa_lex_lookup(Nm, xa_fnctx_xfcfix(Ctx)) =:= 1));
            false -> nil
        end
    end.

%% Match a quoted datum against a callee parameter's declared type (`list`, `str`, `sym`, `pair`) for LICM safety.
xa_licm_qval_matches_ptype_p(Qv, Pt) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> (Pt =:= "list");
        false -> case is_list(Qv) of
            true -> (Pt =:= "str");
            false -> case is_atom(Qv) of
                true -> (Pt =:= "sym");
                false -> case (is_list(Qv) andalso Qv =/= []) of
                    true -> ((Pt =:= "pair") orelse (Pt =:= "list"));
                    false -> nil
                end
            end
        end
    end.

%% Check whether a local variable's static type satisfies a callee parameter's declared type (handling `vec`/`list` subtypes).
xa_licm_local_type_matches_p(Lt, Pt, Mod) ->
    case (Lt =:= Pt) of
        true -> true;
        false -> case (Pt =:= "vec") of
            true -> case xa_boxed_vec_type_p(Lt, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_raw_struct_p(Lt, Mod) end;
            false -> case (Pt =:= "list") of
                true -> (Lt =:= "pair");
                false -> nil
            end
        end
    end.

%% Verify a call argument statically satisfies a callee parameter type so a hoisted total call cannot fail entry guards.
xa_licm_arg_matches_ptype_p(Arg, Pt, Shad, Ctx, Mod) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> true;
        false -> case (Pt =:= 1) of
            true -> xa_licm_verified_fixnum_arg_p(Arg, Shad, Ctx);
            false -> case al_null(is_list(Pt)) of
                true -> nil;
                false -> case (Arg =:= nil orelse Arg =:= []) of
                    true -> (Pt =:= "list");
                    false -> case is_list(Arg) of
                        true -> (Pt =:= "str");
                        false -> case is_atom(Arg) of
                            true -> Nm = al_str(Arg),
                            case ((Nm =:= "nil") andalso al_null(xa_avl_get(Nm, Shad)) andalso al_null(xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx)))) of
                                true -> (Pt =:= "list");
                                false -> case al_null(xa_avl_get(Nm, Shad)) of true -> case (not al_null(xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx)))) of true -> xa_licm_local_type_matches_p(xa_lex_lookup(Nm, xa_fnctx_xfcfix(Ctx)), Pt, Mod); false -> nil end; false -> nil end
                            end;
                            false -> case ((is_list(Arg) andalso Arg =/= []) andalso is_atom(al_car(Arg))) of
                                true -> Hn = al_str(al_car(Arg)),
                                case (Hn =:= "__xa_vec_lit") of
                                    true -> (Pt =:= "vec");
                                    false -> case ((Hn =:= "quote") andalso al_pairp(al_cdr(Arg)) andalso al_null(al_cdr(al_cdr(Arg)))) of
                                        true -> xa_licm_qval_matches_ptype_p(al_nth(1, Arg), Pt);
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
    end.

%% Verify every argument of a candidate pure call satisfies the callee's declared parameter types.
xa_licm_call_args_match_ptypes_p(Args, Ptypes, Shad, Ctx, Mod) ->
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
            case al_truthy(xa_licm_arg_matches_ptype_p(al_car(Args), Pt, Shad, Ctx, Mod)) of
                true -> xa_licm_call_args_match_ptypes_p(al_cdr(Args), Rpt, Shad, Ctx, Mod);
                false -> nil
            end
    end.

%% Return the type of a scalar, total, non-allocating call whose arguments are safe to hoist.
xa_licm_pure_call_type(Hn, Args, Invset, Shad, Ctx, Mod, HasCfext, HasXmm) ->
    case (al_truthy(HasCfext) orelse al_truthy(HasXmm) orelse al_truthy(xa_cmod_sandbox_p(Mod)) orelse (not al_null(xa_cmod_xcmprof(Mod))) orelse al_truthy(xa_trace_active_p(Mod))) of
        true -> nil;
        false -> case ((Hn =:= xa_fnctx_xfcfn(Ctx)) orelse (not al_null(xa_avl_get(Hn, Shad))) orelse (not al_null(xa_lex_lookup(Hn, xa_fnctx_xfcenv(Ctx))))) of
            true -> nil;
            false -> Frec = xa_sb_get_val(Hn, xa_cmod_xcmfuns(Mod)),
            case (Frec =:= nil orelse Frec =:= []) of
                true -> nil;
                false -> case ((not (xa_list_len(Args) =:= al_nth(1, Frec))) orelse al_null(xa_o2_fn_pure_p(Hn, Mod)) orelse al_null(xa_o2_fn_noalloc_p(Hn, Mod))) of
                    true -> nil;
                    false -> Uhit = xa_sb_get(Hn, xa_cmod_utbl(Mod)),
                    case ((not (Uhit =:= nil orelse Uhit =:= [])) andalso (not al_null(al_cdr(Uhit)))) of
                        true -> nil;
                        false -> case al_null(xa_licm_args_inv_or_lit_p(Args, Invset, Shad, Ctx)) of
                            true -> nil;
                            false -> case (al_null(xa_o2_fn_total_p(Hn, Mod)) orelse al_null(xa_licm_call_args_match_ptypes_p(Args, xa_typ_fn_params(Hn, Mod), Shad, Ctx, Mod)) orelse al_null(xa_o2_callee_single_ret_p(Hn, Mod))) of
                                true -> nil;
                                false -> case al_truthy(xa_fn_returns_raw_i64_p(Hn, Mod)) of
                                    true -> nil;
                                    false -> Rt = xa_typ_fn_ret(Hn, Mod),
                                    case (Rt =:= "f64") of
                                        true -> nil;
                                        false -> case (Rt =:= nil orelse Rt =:= []) of
                                            true -> 0;
                                            false -> Rt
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

%% Classify an expression as a hoistable GPR LICM candidate (length, invariant fixnum expr, struct field read, or pure call).
xa_licm_gpr_cand_type(Expr, Invset, Shad, Ctx, Mod, HasCfext, HasXmm) ->
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Expr)),
            Args = al_cdr(Expr),
            case al_truthy(xa_licm_gpr_len_ok_p(Hn, Args, Invset, Shad, Ctx, Mod, HasCfext)) of
                true -> 1;
                false -> case al_truthy(xa_licm_gpr_fix_loop([[Expr | 0]], Invset, Shad, Ctx, Mod)) of
                    true -> 1;
                    false -> case al_truthy(xa_licm_gpr_struct_ref_ok_p(Hn, Args, Invset, Shad, Ctx, Mod)) of
                        true -> xa_expr_type(Expr, Ctx, Mod);
                        false -> xa_licm_pure_call_type(Hn, Args, Invset, Shad, Ctx, Mod, HasCfext, HasXmm)
                    end
                end
            end
    end.

%% Push a reversed list of expressions onto the LICM collection worklist preserving left-to-right execution order.
xa_licm_push_seq_rev(Rxs, Shad, Stk) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Stk;
        false -> xa_licm_push_seq_rev(al_cdr(Rxs), Shad, [[al_car(Rxs) | Shad] | Stk])
    end.

%% Push a sequence of expressions onto the LICM worklist with shared lexical shadowing.
xa_licm_push_seq(Xs, Shad, Stk) ->
    xa_licm_push_seq_rev(lists:reverse(Xs), Shad, Stk).

%% Collect parallel `let` RHS expressions in reverse order for pushing onto the LICM worklist.
xa_licm_let_rhss_rev(Bnds, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Acc;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xa_licm_let_rhss_rev(al_cdr(Bnds), [al_nth(1, B) | Acc]);
                false -> xa_licm_let_rhss_rev(al_cdr(Bnds), Acc)
            end
    end.

%% Collect `let*` RHS expressions paired with their incrementally shadowed sets in reverse order for LICM traversal.
xa_licm_letstar_rev(Bnds, Shad, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Shad | Acc];
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true ->
                    Nacc = [[al_nth(1, B) | Shad] | Acc],
                    Nshad = case is_atom(al_car(B)) of
                        true -> xa_avl_put(al_str(al_car(B)), true, Shad);
                        false -> Shad
                    end,
                    xa_licm_letstar_rev(al_cdr(Bnds), Nshad, Nacc);
                false -> xa_licm_letstar_rev(al_cdr(Bnds), Shad, Acc)
            end
    end.

%% Push `(expr . shad)` pairs onto the LICM worklist in evaluation order.
xa_licm_push_pairs(Ps, Stk) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Stk;
        false ->
            P = al_car(Ps),
            xa_licm_push_pairs(al_cdr(Ps), [P | Stk])
    end.

%% Push `case` clause bodies onto the LICM worklist.
xa_licm_push_case_rev(Rcls, Shad, Stk) ->
    case (Rcls =:= nil orelse Rcls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Rcls),
            Ns = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_licm_push_seq(al_cdr(Cl), Shad, Stk);
                false -> Stk
            end,
            xa_licm_push_case_rev(al_cdr(Rcls), Shad, Ns)
    end.

%% Push `cond` clause expressions onto the LICM worklist.
xa_licm_push_cond_rev(Rcls, Shad, Stk) ->
    case (Rcls =:= nil orelse Rcls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Rcls),
            Ns = case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_licm_push_seq(Cl, Shad, Stk);
                false -> Stk
            end,
            xa_licm_push_cond_rev(al_cdr(Rcls), Shad, Ns)
    end.

%% Descend through expression positions while preserving lexical scopes and excluding syntax data.
xa_licm_push_form(Hn, Args, Shad, Rem) ->
    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
        true -> Rem;
        false -> case (Hn =:= "let") of
            true -> Bnds = al_car(Args),
            Nshad = xa_sym_set_add_list(xa_let_bind_names(Bnds, nil), Shad),
            S1 = xa_licm_push_seq(al_cdr(Args), Nshad, Rem),
            xa_licm_push_seq_rev(xa_licm_let_rhss_rev(Bnds, nil), Shad, S1);
            false -> case (Hn =:= "let*") of
                true -> Res = xa_licm_letstar_rev(al_car(Args), Shad, nil),
                xa_licm_push_pairs(al_cdr(Res), xa_licm_push_seq(al_cdr(Args), al_car(Res), Rem));
                false -> case (Hn =:= "mv-let") of
                    true -> Nshad_1 = xa_sym_set_add_list(al_car(Args), Shad),
                    S1_1 = xa_licm_push_seq(al_cdr(al_cdr(Args)), Nshad_1, Rem),
                    [[al_nth(1, Args) | Shad] | S1_1];
                    false -> case (Hn =:= "lambda") of
                        true -> Nshad_2 = xa_sym_set_add_list(xa_param_names_list(al_car(Args), nil), Shad),
                        xa_licm_push_seq(al_cdr(Args), Nshad_2, Rem);
                        false -> case (Hn =:= "case") of
                            true -> [[al_car(Args) | Shad] | xa_licm_push_case_rev(lists:reverse(al_cdr(Args)), Shad, Rem)];
                            false -> case (Hn =:= "cond") of
                                true -> xa_licm_push_cond_rev(lists:reverse(Args), Shad, Rem);
                                false -> case ((Hn =:= "__xa_uniq") orelse (Hn =:= "__xa_setq")) of
                                    true -> case al_pairp(al_cdr(Args)) of
                                        true -> [[al_nth(1, Args) | Shad] | Rem];
                                        false -> Rem
                                    end;
                                    false -> xa_licm_push_seq(Args, Shad, Rem)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Collect trap-free, single-value expressions for the self-TCO preheader.
xa_licm_collect_loop(Stk, Invset, Ctx, Mod, HasXmm, HasCfext, Nf64, Ngpr, Cands) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (((HasXmm =:= nil orelse HasXmm =:= []) orelse (Nf64 >= 4)) andalso (Ngpr >= 6))) of
        true -> lists:reverse(Cands);
        false ->
            Expr = al_car(al_car(Stk)),
            Shad = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_licm_collect_loop(Rem, Invset, Ctx, Mod, HasXmm, HasCfext, Nf64, Ngpr, Cands);
                false -> case al_null(is_atom(al_car(Expr))) of
                    true -> xa_licm_collect_loop(xa_licm_push_seq(Expr, Shad, Rem), Invset, Ctx, Mod, HasXmm, HasCfext, Nf64, Ngpr, Cands);
                    false -> case (al_truthy(HasXmm) andalso (Nf64 < 4) andalso al_truthy(xa_licm_hoistable_p(Expr, Invset, Shad, Ctx, Mod))) of
                        true -> case al_truthy(xa_licm_cand_has_p(Expr, Cands)) of
                            true -> xa_licm_collect_loop(Rem, Invset, Ctx, Mod, HasXmm, HasCfext, Nf64, Ngpr, Cands);
                            false -> xa_licm_collect_loop(Rem, Invset, Ctx, Mod, HasXmm, HasCfext, (Nf64 + 1), Ngpr, [[Expr, 3, 0, "f64"] | Cands])
                        end;
                        false -> Gty = case (Ngpr < 6) of
                            true -> xa_licm_gpr_cand_type(Expr, Invset, Shad, Ctx, Mod, HasCfext, HasXmm);
                            false -> nil
                        end,
                        case (Gty =:= nil orelse Gty =:= []) of
                            true -> xa_licm_collect_loop(xa_licm_push_form(al_str(al_car(Expr)), al_cdr(Expr), Shad, Rem), Invset, Ctx, Mod, HasXmm, HasCfext, Nf64, Ngpr, Cands);
                            false -> case al_truthy(xa_licm_cand_has_p(Expr, Cands)) of
                                true -> xa_licm_collect_loop(Rem, Invset, Ctx, Mod, HasXmm, HasCfext, Nf64, Ngpr, Cands);
                                false -> xa_licm_collect_loop(Rem, Invset, Ctx, Mod, HasXmm, HasCfext, Nf64, (Ngpr + 1), [[Expr, 1, 0, Gty] | Cands])
                            end
                        end
                    end
                end
            end
    end.

%% Entry point collecting hoistable `f64` (XMM) and GPR loop-invariant expressions for a self-TCO function.
xa_licm_collect_cands(Body, Invset, Ctx, Mod) ->
    Parlocs = xa_fnctx_xfcparlocs(Ctx),
    HasXmm = xa_parlocs_has_kind3_p(Parlocs),
    HasCfext = xa_parlocs_has_ext_nonleaf_p(Parlocs, nil, nil),
    xa_licm_collect_loop(xa_licm_push_seq(Body, nil, nil), Invset, Ctx, Mod, HasXmm, HasCfext, 0, 0, nil).

%% Verify no symbol occurring inside a candidate expression is shadowed at a substitution site.
xa_licm_all_syms_unshad_loop(Wl, Shad) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            E = al_car(Wl),
            Rem = al_cdr(Wl),
            case is_atom(E) of
                true -> case al_null(xa_avl_get(al_str(E), Shad)) of
                    true -> xa_licm_all_syms_unshad_loop(Rem, Shad);
                    false -> nil
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> case (is_atom(al_car(E)) andalso (al_str(al_car(E)) =:= "quote")) of
                        true -> xa_licm_all_syms_unshad_loop(Rem, Shad);
                        false -> xa_licm_all_syms_unshad_loop(xa_rev_prepend(E, Rem), Shad)
                    end;
                    false -> xa_licm_all_syms_unshad_loop(Rem, Shad)
                end
            end
    end.

%% Check whether a symbol name starts with the reserved `__xa_licm_` synthetic binding prefix.
xa_str_is_licm_p(S) ->
    case (al_len(S) < 10) of
        true -> nil;
        false -> (al_sub(string:lowercase(S), 0, 10) =:= "__xa_licm_")
    end.

%% Check whether any name in a string list collides with the reserved `__xa_licm_` prefix.
xa_str_list_mentions_licm_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_str_is_licm_p(al_car(Xs))) of
            true -> true;
            false -> xa_str_list_mentions_licm_p(al_cdr(Xs))
        end
    end.

%% Iteratively scan an S-expression for any occurrence of a `__xa_licm_*` symbol.
xa_expr_mentions_licm_loop(Wl) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false ->
            E = al_car(Wl),
            Rem = al_cdr(Wl),
            case is_atom(E) of
                true -> case al_truthy(xa_str_is_licm_p(al_str(E))) of
                    true -> true;
                    false -> xa_expr_mentions_licm_loop(Rem)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xa_expr_mentions_licm_loop([al_car(E) | [al_cdr(E) | Rem]]);
                    false -> xa_expr_mentions_licm_loop(Rem)
                end
            end
    end.

%% Guard checking whether user source already mentions any `__xa_licm_*` identifier before LICM runs.
xa_expr_mentions_licm_p(Expr) ->
    xa_expr_mentions_licm_loop([Expr]).

%% Match an AST subexpression against hoisted LICM candidates (respecting shadowing) and return its synthetic `__xa_licm_N` symbol.
xa_licm_find_cand(Expr, Cands, Idx, Shad) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false -> case ((Expr =:= al_car(Cands)) andalso al_truthy(xa_licm_all_syms_unshad_loop([Expr], Shad))) of
            true -> Nm = ("__xa_licm_" ++ al_str(Idx)),
            case al_null(xa_avl_get(Nm, Shad)) of
                true -> al_sym(Nm);
                false -> nil
            end;
            false -> xa_licm_find_cand(Expr, al_cdr(Cands), (Idx + 1), Shad)
        end
    end.

%% CPS-style tail-recursive helper substituting LICM candidates across a list of expressions.
xa_licm_subst_list(Xs, Shad, Kstk, Cands) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_licm_subst_cont(nil, Kstk, Cands);
        false -> xa_licm_subst_eval(al_car(Xs), Shad, [[0, nil, al_cdr(Xs), Shad] | Kstk], Cands)
    end.

%% CPS-style helper substituting LICM candidates across `case` clause bodies while leaving datum heads untouched.
xa_licm_subst_clauses(Cls, Shad, Kstk, Cands) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> xa_licm_subst_cont(nil, Kstk, Cands);
        false ->
            Cl0 = al_car(Cls),
            xa_licm_subst_list(al_cdr(Cl0), Shad, [[4, nil, al_cdr(Cls), al_car(Cl0), Shad] | Kstk], Cands)
    end.

%% CPS-style helper substituting LICM candidates in `let`/`let*` bindings and bodies while tracking lexical shadowing.
xa_licm_subst_let(Hd, Args, Shad, Kstk, Cands) ->
    Bnds = al_car(Args),
    Body = al_cdr(Args),
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> xa_licm_subst_list(Body, Shad, [[1, [Hd, nil]] | Kstk], Cands);
        false ->
            B0 = al_car(Bnds),
            Isstar = (al_str(Hd) =:= "let*"),
            xa_licm_subst_eval(al_nth(1, B0), Shad, [[2, Hd, nil, al_cdr(Bnds), Body, al_car(B0), Shad, Isstar] | Kstk], Cands)
    end.

%% CPS-style helper substituting LICM candidates across `cond` clauses.
xa_licm_subst_cond(Hd, Args, Shad, Kstk, Cands) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_licm_subst_cont([Hd], Kstk, Cands);
        false -> xa_licm_subst_list(al_car(Args), Shad, [[3, nil, al_cdr(Args), Shad] | Kstk], Cands)
    end.

%% CPS-style AST rewriter replacing every unshadowed occurrence of a hoisted LICM expression with its `__xa_licm_N` temp symbol.
xa_licm_subst_eval(Expr, Shad, Kstk, Cands) ->
    case al_null((is_list(Expr) andalso Expr =/= [])) of
        true -> xa_licm_subst_cont(Expr, Kstk, Cands);
        false ->
            Hd = al_car(Expr),
            Args = al_cdr(Expr),
            case al_null(is_atom(Hd)) of
                true -> xa_licm_subst_list(Expr, Shad, Kstk, Cands);
                false ->
                    Hn = al_str(Hd),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_licm_subst_cont(Expr, Kstk, Cands);
                        false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                true -> xa_licm_subst_let(Hd, Args, Shad, Kstk, Cands);
                                false -> xa_licm_subst_cont(Expr, Kstk, Cands)
                            end;
                            false -> case (Hn =:= "cond") of
                                true -> xa_licm_subst_cond(Hd, Args, Shad, Kstk, Cands);
                                false -> case (Hn =:= "mv-let") of
                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                        true -> xa_licm_subst_eval(al_nth(1, Args), Shad, [[6, Hd, al_car(Args), al_cdr(al_cdr(Args)), xa_sym_set_add_list(al_car(Args), Shad)] | Kstk], Cands);
                                        false -> xa_licm_subst_cont(Expr, Kstk, Cands)
                                    end;
                                    false -> case (Hn =:= "lambda") of
                                        true -> case (is_list(Args) andalso Args =/= []) of
                                            true ->
                                                Nshad = xa_sym_set_add_list(al_car(Args), Shad),
                                                xa_licm_subst_list(al_cdr(Args), Nshad, [[1, [Hd, al_car(Args)]] | Kstk], Cands);
                                            false -> xa_licm_subst_cont(Expr, Kstk, Cands)
                                        end;
                                        false -> case (Hn =:= "__xa_setq") of
                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                true -> xa_licm_subst_list(al_cdr(Args), Shad, [[1, [Hd, al_car(Args)]] | Kstk], Cands);
                                                false -> xa_licm_subst_cont(Expr, Kstk, Cands)
                                            end;
                                            false -> case (Hn =:= "case") of
                                                true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                    true -> xa_licm_subst_eval(al_car(Args), Shad, [[5, Hd, al_cdr(Args), Shad] | Kstk], Cands);
                                                    false -> xa_licm_subst_cont(Expr, Kstk, Cands)
                                                end;
                                                false -> Hit = xa_licm_find_cand(Expr, Cands, 0, Shad),
                                                case al_null((Hit =:= nil orelse Hit =:= [])) of
                                                    true -> xa_licm_subst_cont(Hit, Kstk, Cands);
                                                    false -> xa_licm_subst_list(Args, Shad, [[8, Hd] | Kstk], Cands)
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

%% Continuation dispatcher for the tail-recursive CPS LICM AST substitution pass.
xa_licm_subst_cont(Val, Kstk, Cands) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> Ndone = [Val | al_nth(1, Fr)],
                Todo = al_nth(2, Fr),
                case (Todo =:= nil orelse Todo =:= []) of
                    true -> xa_licm_subst_cont(lists:reverse(Ndone), Rem, Cands);
                    false -> xa_licm_subst_eval(al_car(Todo), al_nth(3, Fr), [[0, Ndone, al_cdr(Todo), al_nth(3, Fr)] | Rem], Cands)
                end;
                false -> case (Kind =:= 1) of
                    true -> xa_licm_subst_cont(xa_append_fast(al_nth(1, Fr), Val), Rem, Cands);
                    false -> case (Kind =:= 2) of
                        true -> Hd = al_nth(1, Fr),
                        Bvar = al_nth(5, Fr),
                        Ndone_1 = [[Bvar, Val] | al_nth(2, Fr)],
                        Btodo = al_nth(3, Fr),
                        Body = al_nth(4, Fr),
                        Cshad = al_nth(6, Fr),
                        Isstar = al_nth(7, Fr),
                        Nshad = case al_truthy(Isstar) of
                            true -> xa_avl_put(al_str(Bvar), true, Cshad);
                            false -> Cshad
                        end,
                        case (Btodo =:= nil orelse Btodo =:= []) of
                            true ->
                                Rbnds = lists:reverse(Ndone_1),
                                Fshad = case al_truthy(Isstar) of
                                    true -> Nshad;
                                    false -> xa_sym_set_add_list(xa_o2_let_bnd_names(Rbnds, nil), Cshad)
                                end,
                                xa_licm_subst_list(Body, Fshad, [[1, [Hd, Rbnds]] | Rem], Cands);
                            false ->
                                Bn = al_car(Btodo),
                                xa_licm_subst_eval(al_nth(1, Bn), Nshad, [[2, Hd, Ndone_1, al_cdr(Btodo), Body, al_car(Bn), Nshad, Isstar] | Rem], Cands)
                        end;
                        false -> case (Kind =:= 3) of
                            true -> Ndone_2 = [Val | al_nth(1, Fr)],
                            Todo_1 = al_nth(2, Fr),
                            case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                true -> xa_licm_subst_cont(['cond' | lists:reverse(Ndone_2)], Rem, Cands);
                                false -> xa_licm_subst_list(al_car(Todo_1), al_nth(3, Fr), [[3, Ndone_2, al_cdr(Todo_1), al_nth(3, Fr)] | Rem], Cands)
                            end;
                            false -> case (Kind =:= 4) of
                                true -> Ncl = [al_nth(3, Fr) | Val],
                                Ndone_3 = [Ncl | al_nth(1, Fr)],
                                Todo_2 = al_nth(2, Fr),
                                case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                    true -> xa_licm_subst_cont(lists:reverse(Ndone_3), Rem, Cands);
                                    false ->
                                        Nxt = al_car(Todo_2),
                                        xa_licm_subst_list(al_cdr(Nxt), al_nth(4, Fr), [[4, Ndone_3, al_cdr(Todo_2), al_car(Nxt), al_nth(4, Fr)] | Rem], Cands)
                                end;
                                false -> case (Kind =:= 5) of
                                    true -> xa_licm_subst_clauses(al_nth(2, Fr), al_nth(3, Fr), [[1, [al_nth(1, Fr), Val]] | Rem], Cands);
                                    false -> case (Kind =:= 6) of
                                        true -> xa_licm_subst_list(al_nth(3, Fr), al_nth(4, Fr), [[1, [al_nth(1, Fr), al_nth(2, Fr), Val]] | Rem], Cands);
                                        false -> xa_licm_subst_cont([al_nth(1, Fr) | Val], Rem, Cands)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Rewrite a function body sequence by replacing all hoisted LICM candidate expressions with their synthetic temp variables.
xa_licm_subst_seq(Xs, Cands) ->
    xa_licm_subst_list(Xs, nil, nil, Cands).

%% Assign hoisted LICM candidates to unboxed `xmm12..xmm15` registers (`kind 3`) or dedicated frame spill slots (`kind 1`).
xa_licm_assign_locs(Cands, Fidx, Ctx, Acc) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> [lists:reverse(Acc) | Ctx];
        false ->
            It = al_car(Cands),
            Expr = al_nth(0, It),
            Kind = al_nth(1, It),
            Ty = al_nth(3, It),
            case (Kind =:= 3) of
                true ->
                    Loc = [3, (12 + Fidx), 0],
                    xa_licm_assign_locs(al_cdr(Cands), (Fidx + 1), Ctx, [[Expr, 3, Loc, Ty] | Acc]);
                false ->
                    Sp = xa_ctx_alloc_slot(Ctx),
                    Loc_1 = [1, al_car(Sp), 0],
                    xa_licm_assign_locs(al_cdr(Cands), Fidx, al_cdr(Sp), [[Expr, 1, Loc_1, Ty] | Acc])
            end
    end.

%% Project the original candidate expressions from the location-assigned LICM descriptor list.
xa_licm_extract_exprs(Acands, Acc) ->
    case (Acands =:= nil orelse Acands =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_licm_extract_exprs(al_cdr(Acands), [al_car(al_car(Acands)) | Acc])
    end.

%% Emit loop-preheader code evaluating each hoisted LICM candidate once into its assigned `xmm12..15` register or frame slot.
xa_licm_emit_preheader(Cands, Saved, Ctx, Mod) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> [Ctx | Mod];
        false ->
            It = al_car(Cands),
            Expr = al_nth(0, It),
            Kind = al_nth(1, It),
            Loc = al_nth(2, It),
            case (Kind =:= 3) of
                true ->
                    R1 = xa_cg_f64_unboxed(Expr, 0, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    M1 = xa_emit(al_cdr(R1), movsd_xx(al_nth(1, Loc), 0)),
                    xa_licm_emit_preheader(al_cdr(Cands), Saved, Ctx1, M1);
                false ->
                    R1_1 = xa_cg_expr(Expr, nil, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved, R1_1),
                    M1_1 = xa_emit(al_cdr(R1_1), mov_mr(5, xa_slot_off(al_nth(1, Loc)), 0)),
                    xa_licm_emit_preheader(al_cdr(Cands), Saved, Ctx1_1, M1_1)
            end
    end.

%% Register hoisted `__xa_licm_N` synthetic variables, their static types, and derived BCE facts into the loop body context.
xa_licm_bind_ctx(Acands, Idx, Ctx, Mod) ->
    case (Acands =:= nil orelse Acands =:= []) of
        true -> Ctx;
        false ->
            It = al_car(Acands),
            Expr = al_nth(0, It),
            Loc = al_nth(2, It),
            Ty = al_nth(3, It),
            Nm = ("__xa_licm_" ++ al_str(Idx)),
            Nenv = [[Nm | Loc] | xa_fnctx_xfcenv(Ctx)],
            Nfix0 = [[Nm | Ty] | xa_fnctx_xfcfix(Ctx)],
            Nfix = xa_bce_add_bnd(Nm, Loc, Expr, Ctx, Nenv, Nfix0, Mod),
            Ctx1 = xa_ctx_with_fix(xa_ctx_with_env(Ctx, Nenv), Nfix),
            xa_licm_bind_ctx(al_cdr(Acands), (Idx + 1), Ctx1, Mod)
    end.

%% Match a counted-loop induction update `(+ i 1)`/`(fx+ i 1)` (`+1`) or `(- i 1)`/`(fx- i 1)` (`-1`).
xa_o2_unroll_step_dir(Expr, Iname, Ctx, Mod) ->
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
        true -> nil;
        false ->
            Op = al_str(al_car(Expr)),
            Args = al_cdr(Expr),
            case ((not (xa_list_len(Args) =:= 2)) orelse al_null(xa_unshadowed_builtin_p(Op, Ctx, Mod))) of
                true -> nil;
                false -> case ((Op =:= "fx+") orelse (Op =:= "+")) of
                    true -> case ((al_truthy(xa_o2_is_var_p(al_car(Args), Iname)) andalso (al_nth(1, Args) =:= 1)) orelse ((al_car(Args) =:= 1) andalso al_truthy(xa_o2_is_var_p(al_nth(1, Args), Iname)))) of
                        true -> 1;
                        false -> nil
                    end;
                    false -> case (((Op =:= "fx-") orelse (Op =:= "-")) andalso al_truthy(xa_o2_is_var_p(al_car(Args), Iname)) andalso (al_nth(1, Args) =:= 1)) of
                        true -> -1;
                        false -> nil
                    end
                end
            end
    end.

%% Derive the iteration direction (`+1` upward, `-1` downward) implied by a loop-exit fixnum comparison.
xa_o2_unroll_cmp_dir(Op, Wanttrue, E1, E2, Ctx, Mod) ->
    Isfx = ((Op =:= "fx<") orelse (Op =:= "fx>") orelse (Op =:= "fx<=") orelse (Op =:= "fx>=")),
    Isgen = ((Op =:= "<") orelse (Op =:= ">") orelse (Op =:= "<=") orelse (Op =:= ">=")),
    case ((Isfx =:= nil orelse Isfx =:= []) andalso ((Isgen =:= nil orelse Isgen =:= []) orelse al_null(xa_expr_fixnum_p(E1, Ctx, Mod)) orelse al_null(xa_expr_fixnum_p(E2, Ctx, Mod)))) of
        true -> nil;
        false -> case ((Op =:= "fx>=") orelse (Op =:= ">=")) of
            true -> case (Wanttrue =:= nil orelse Wanttrue =:= []) of
                true -> 1;
                false -> nil
            end;
            false -> case ((Op =:= "fx<") orelse (Op =:= "<")) of
                true -> case al_truthy(Wanttrue) of
                    true -> 1;
                    false -> nil
                end;
                false -> case ((Op =:= "fx<=") orelse (Op =:= "<=")) of
                    true -> case (Wanttrue =:= nil orelse Wanttrue =:= []) of
                        true -> -1;
                        false -> nil
                    end;
                    false -> case (((Op =:= "fx>") orelse (Op =:= ">")) andalso al_truthy(Wanttrue)) of
                        true -> -1;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Flip a comparison operator name when swapping operands to normalize `(cmp lim i)` into `(cmp i lim)`.
xa_o2_unroll_flip_op(Op) ->
    case (Op =:= "fx>=") of
        true -> "fx<=";
        false -> case (Op =:= "fx<=") of
            true -> "fx>=";
            false -> case (Op =:= "fx<") of
                true -> "fx>";
                false -> case (Op =:= "fx>") of
                    true -> "fx<";
                    false -> case (Op =:= ">=") of
                        true -> "<=";
                        false -> case (Op =:= "<=") of
                            true -> ">=";
                            false -> case (Op =:= "<") of
                                true -> ">";
                                false -> case (Op =:= ">") of
                                    true -> "<";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Verify a loop index or bound variable is an unshadowed, fixnum-typed function parameter and return its location.
xa_o2_unroll_param_loc(Nm, Ctx) ->
    Pidx = xa_pnames_find_idx(Nm, xa_fnctx_xfcparams(Ctx), 0),
    case (Pidx =:= nil orelse Pidx =:= []) of
        true -> nil;
        false -> case (not (xa_env_count_name(Nm, xa_fnctx_xfcenv(Ctx), 0) =:= 1)) of
            true -> nil;
            false -> case (not (xa_lex_lookup(Nm, xa_fnctx_xfcfix(Ctx)) =:= 1)) of
                true -> nil;
                false -> Parloc = al_nth(Pidx, xa_fnctx_xfcparlocs(Ctx)),
                Curloc = xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx)),
                case ((Curloc =:= nil orelse Curloc =:= []) orelse (not al_truthy(xa_loc_eq_p(Curloc, Parloc)))) of
                    true -> nil;
                    false -> Curloc
                end
            end
        end
    end.

%% Validate that a loop bound is either an invariant fixnum parameter or a small immediate safe to offset by `+/- 4`.
xa_o2_unroll_lim_ok(Limexpr, Iname, Selfargs, Ctx) ->
    case is_atom(Limexpr) of
        true -> Lname = al_str(Limexpr),
        case (Lname =:= Iname) of
            true -> nil;
            false ->
                Lloc = xa_o2_unroll_param_loc(Lname, Ctx),
                case (Lloc =:= nil orelse Lloc =:= []) of
                    true -> nil;
                    false -> case ((not (al_car(Lloc) =:= 0)) andalso (not (al_car(Lloc) =:= 1))) of
                        true -> nil;
                        false -> Lidx = xa_pnames_find_idx(Lname, xa_fnctx_xfcparams(Ctx), 0),
                        case al_truthy(xa_o2_is_var_p(al_nth(Lidx, Selfargs), Lname)) of
                            true -> [param | [Lname, Lloc]];
                            false -> nil
                        end
                    end
                end
        end;
        false -> case (is_number(Limexpr) andalso al_truthy(xa_small_fix_imm_p(Limexpr)) andalso al_truthy(xa_small_fix_imm_p((Limexpr - 4))) andalso al_truthy(xa_small_fix_imm_p((Limexpr + 4)))) of
            true -> [imm | Limexpr];
            false -> nil
        end
    end.

%% Match a direct self-tail-call of exact arity and return its argument list for tight-loop unrolling analysis.
xa_o2_unroll_match_self(Expr, Fname, Arity, Ctx) ->
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
        true -> nil;
        false ->
            Hn = al_str(al_car(Expr)),
            case ((Hn =:= Fname) andalso al_null(xa_lex_lookup(Hn, xa_fnctx_xfcenv(Ctx))) andalso (xa_list_len(al_cdr(Expr)) =:= Arity)) of
                true -> al_cdr(Expr);
                false -> nil
            end
    end.

%% Attempt to identify `(iname, iloc, dir, liminfo)` for one operand orientation of a tight-loop test.
xa_o2_unroll_try_orient(Op, Wanttrue, Iexpr, Limexpr, Selfargs, Ctx, Mod) ->
    case al_null(is_atom(Iexpr)) of
        true -> nil;
        false ->
            Iname = al_str(Iexpr),
            Iloc = xa_o2_unroll_param_loc(Iname, Ctx),
            case ((Iloc =:= nil orelse Iloc =:= []) orelse (not (al_car(Iloc) =:= 0)) orelse (al_nth(1, Iloc) =:= 0)) of
                true -> nil;
                false ->
                    Cdir = xa_o2_unroll_cmp_dir(Op, Wanttrue, Iexpr, Limexpr, Ctx, Mod),
                    case (Cdir =:= nil orelse Cdir =:= []) of
                        true -> nil;
                        false ->
                            Iidx = xa_pnames_find_idx(Iname, xa_fnctx_xfcparams(Ctx), 0),
                            Sdir = xa_o2_unroll_step_dir(al_nth(Iidx, Selfargs), Iname, Ctx, Mod),
                            case ((Sdir =:= nil orelse Sdir =:= []) orelse (not (Cdir =:= Sdir))) of
                                true -> nil;
                                false ->
                                    Liminfo = xa_o2_unroll_lim_ok(Limexpr, Iname, Selfargs, Ctx),
                                    case (Liminfo =:= nil orelse Liminfo =:= []) of
                                        true -> nil;
                                        false -> [Iname, Iloc, Cdir, Liminfo]
                                    end
                            end
                    end
            end
    end.

%% Verify every changed parameter in a tight-loop self-call resides in a GPR (`kind 0`) or unboxed XMM (`kind 3`).
xa_o2_unroll_all_regs_p(Chg) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> true;
        false ->
            K = al_car(al_nth(2, al_car(Chg))),
            case ((K =:= 0) orelse (K =:= 3)) of
                true -> xa_o2_unroll_all_regs_p(al_cdr(Chg));
                false -> nil
            end
    end.

%% Filter out the induction variable from the changed self-TCO list, leaving only loop-carried accumulators.
xa_o2_unroll_other_chg(Chg, Iname, Acc) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Chg),
            case (al_nth(1, It) =:= Iname) of
                true -> xa_o2_unroll_other_chg(al_cdr(Chg), Iname, Acc);
                false -> xa_o2_unroll_other_chg(al_cdr(Chg), Iname, [It | Acc])
            end
    end.

%% Recognize call-free, trap-free GPR fixnum/equality/boolean builtins safe inside a 4x-unrolled tight loop body.
xa_o2_unroll_gpr_op_ok_p(Hn, Args, Argc, Ctx, Mod) ->
    case ((Argc =:= 1) andalso (Hn =:= "fx-")) of
        true -> xa_expr_fixnum_p(al_car(Args), Ctx, Mod);
        false -> case ((Argc =:= 1) andalso ((Hn =:= "null") orelse (Hn =:= "not"))) of
            true -> true;
            false -> case ((Argc =:= 2) andalso (Hn =:= "eq")) of
                true -> true;
                false -> case ((Argc =:= 2) andalso (Hn =:= "equal")) of
                    true -> case xa_eq_only_lit_p(al_car(Args), Ctx) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_eq_only_lit_p(al_nth(1, Args), Ctx) end;
                    false -> case ((Argc =:= 2) andalso ((Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fx*") orelse (Hn =:= "fxand") orelse (Hn =:= "fxor") orelse (Hn =:= "fxxor") orelse (Hn =:= "fxshl") orelse (Hn =:= "fxshr"))) of
                        true -> case al_truthy(xa_expr_fixnum_p(al_car(Args), Ctx, Mod)) of true -> xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod); false -> nil end;
                        false -> case ((Argc =:= 2) andalso ((Hn =:= "fx<") orelse (Hn =:= "fx>") orelse (Hn =:= "fx<=") orelse (Hn =:= "fx>=") orelse (Hn =:= "fx="))) of
                            true -> case al_truthy(xa_expr_fixnum_p(al_car(Args), Ctx, Mod)) of true -> xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod); false -> nil end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Worklist verifier proving a GPR accumulator update compiles call-free and trap-free for tight-loop unrolling.
xa_o2_unroll_safe_gpr_loop(Stk, Mod) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Item = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Item),
            Ctx = al_cdr(Item),
            case (Expr =:= nil orelse Expr =:= []) of
                true -> xa_o2_unroll_safe_gpr_loop(Rem, Mod);
                false -> case is_number(Expr) of
                    true -> case al_truthy(xa_fixnum_fits(Expr)) of
                        true -> xa_o2_unroll_safe_gpr_loop(Rem, Mod);
                        false -> nil
                    end;
                    false -> case is_list(Expr) of
                        true -> xa_o2_unroll_safe_gpr_loop(Rem, Mod);
                        false -> case is_atom(Expr) of
                            true -> Sn = al_str(Expr),
                            case (Sn =:= "t") of
                                true -> xa_o2_unroll_safe_gpr_loop(Rem, Mod);
                                false ->
                                    Loc = xa_lex_lookup(Sn, xa_fnctx_xfcenv(Ctx)),
                                    case (al_null((Loc =:= nil orelse Loc =:= [])) andalso (not (al_car(Loc) =:= 3))) of
                                        true -> xa_o2_unroll_safe_gpr_loop(Rem, Mod);
                                        false -> nil
                                    end
                            end;
                            false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                                true -> nil;
                                false -> Hname = al_str(al_car(Expr)),
                                Args = al_cdr(Expr),
                                case ((Hname =:= "quote") orelse (Hname =:= "__xa_vec_lit")) of
                                    true -> xa_o2_unroll_safe_gpr_loop(Rem, Mod);
                                    false -> case ((Hname =:= "and") orelse (Hname =:= "or") orelse (Hname =:= "progn")) of
                                        true -> xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(Args, Ctx, Rem), Mod);
                                        false -> case (Hname =:= "if") of
                                            true -> Argc = xa_list_len(Args),
                                            case ((Argc < 2) orelse (Argc > 3)) of
                                                true -> nil;
                                                false ->
                                                    CtxThn = xa_narrow_ctx_for_test(al_car(Args), Ctx, Mod),
                                                    Wl1 = [[al_car(Args) | Ctx] | [[al_nth(1, Args) | CtxThn] | Rem]],
                                                    Wl2 = case (Argc =:= 3) of
                                                        true -> [[al_nth(2, Args) | Ctx] | Wl1];
                                                        false -> Wl1
                                                    end,
                                                    xa_o2_unroll_safe_gpr_loop(Wl2, Mod)
                                            end;
                                            false -> case (Hname =:= "let") of
                                                true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                    true -> nil;
                                                    false ->
                                                        Pr = xa_o2_cf_push_bnds(al_car(Args), Ctx, Rem),
                                                        case (Pr =:= nil orelse Pr =:= []) of
                                                            true -> nil;
                                                            false ->
                                                                Ctx2 = xa_expr_type_bind_let(al_car(Args), Ctx, xa_fnctx_xfcenv(Ctx), xa_fnctx_xfcfix(Ctx), Mod),
                                                                xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(al_cdr(Args), Ctx2, al_cdr(Pr)), Mod)
                                                        end
                                                end;
                                                false -> case (Hname =:= "let*") of
                                                    true -> case (al_null((is_list(Args) andalso Args =/= [])) orelse al_null(al_pairp(al_cdr(Args)))) of
                                                        true -> nil;
                                                        false ->
                                                            Pr_1 = xa_o2_cf_letstar_step(al_car(Args), Ctx, Mod, Rem),
                                                            case (Pr_1 =:= nil orelse Pr_1 =:= []) of
                                                                true -> nil;
                                                                false -> xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(al_cdr(Args), al_car(Pr_1), al_cdr(Pr_1)), Mod)
                                                            end
                                                    end;
                                                    false -> case (al_truthy(xa_unshadowed_builtin_p(Hname, Ctx, Mod)) andalso al_truthy(xa_o2_unroll_gpr_op_ok_p(Hname, Args, xa_list_len(Args), Ctx, Mod))) of
                                                        true -> xa_o2_unroll_safe_gpr_loop(xa_o2_cf_push_list(Args, Ctx, Rem), Mod);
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

%% Worklist verifier proving an XMM `f64` accumulator update uses only unboxed XMM ops and safe `f64` casts.
xa_o2_unroll_safe_f64_loop(Wl, Ctx, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            Expr = al_car(Wl),
            Rem = al_cdr(Wl),
            case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                Loc = xa_lex_lookup(Nm, xa_fnctx_xfcenv(Ctx)),
                case (al_null((Loc =:= nil orelse Loc =:= [])) andalso (al_car(Loc) =:= 3) andalso (xa_lex_lookup(Nm, xa_fnctx_xfcfix(Ctx)) =:= "f64")) of
                    true -> xa_o2_unroll_safe_f64_loop(Rem, Ctx, Mod);
                    false -> nil
                end;
                false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                    true -> nil;
                    false -> Hn = al_str(al_car(Expr)),
                    Args = al_cdr(Expr),
                    case al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) of
                        true -> nil;
                        false ->
                            Argc = xa_list_len(Args),
                            case ((Argc =:= 1) andalso (Hn =:= "f64")) of
                                true -> case (al_truthy(xa_o2_unroll_safe_gpr_loop([[al_car(Args) | Ctx]], Mod)) andalso al_truthy(xa_f64_safe_fixexpr_p(al_car(Args), Ctx, Mod))) of
                                    true -> xa_o2_unroll_safe_f64_loop(Rem, Ctx, Mod);
                                    false -> nil
                                end;
                                false -> case ((Argc =:= 1) andalso (Hn =:= "f64sqrt")) of
                                    true -> xa_o2_unroll_safe_f64_loop([al_car(Args) | Rem], Ctx, Mod);
                                    false -> case (((Argc =:= 2) andalso ((Hn =:= "f64+") orelse (Hn =:= "f64-") orelse (Hn =:= "f64*") orelse (Hn =:= "f64/"))) orelse (((Argc =:= 2) orelse ((Argc >= 3) andalso ((Hn =:= "+") orelse (Hn =:= "*")))) andalso ((Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "/")) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod)))) of
                                        true -> xa_o2_unroll_safe_f64_loop(xa_append_fast(Args, Rem), Ctx, Mod);
                                        false -> nil
                                    end
                                end
                            end
                    end
                end
            end
    end.

%% Verify a single loop-carried accumulator update is pure, trap-free, and safe to duplicate 4x.
xa_o2_unroll_safe_expr_p(Expr, Loc, Ctx, Mod) ->
    case al_null(xa_o2_truly_pure_expr_p(Expr, Ctx, Mod)) of
        true -> nil;
        false -> case (al_car(Loc) =:= 3) of
            true -> case al_truthy(xa_f64_unboxable_p(Expr, Ctx, Mod, 0)) of true -> xa_o2_unroll_safe_f64_loop([Expr], Ctx, Mod); false -> nil end;
            false -> xa_o2_unroll_safe_gpr_loop([[Expr | Ctx]], Mod)
        end
    end.

%% Check that every non-induction accumulator update in a tight loop is safe for 4x unrolling.
xa_o2_unroll_all_safe_p(Ochg, Ctx, Mod) ->
    case (Ochg =:= nil orelse Ochg =:= []) of
        true -> true;
        false ->
            It = al_car(Ochg),
            case al_truthy(xa_o2_unroll_safe_expr_p(al_car(It), al_nth(2, It), Ctx, Mod)) of
                true -> xa_o2_unroll_all_safe_p(al_cdr(Ochg), Ctx, Mod);
                false -> nil
            end
    end.

%% Check whether any accumulator update reads the induction variable (requiring per-step `i` increments instead of `+4` once).
xa_o2_unroll_other_use_i_p(Ochg, Iname) ->
    case (Ochg =:= nil orelse Ochg =:= []) of
        true -> nil;
        false -> case al_truthy(xa_expr_uses_var_p(al_car(al_car(Ochg)), Iname)) of
            true -> true;
            false -> xa_o2_unroll_other_use_i_p(al_cdr(Ochg), Iname)
        end
    end.

%% Pick a free scratch register (`r10` or `r11`) to hold the precomputed `limit -/+ 4` bound in the unrolled loop.
xa_o2_unroll_pick_limreg(Env) ->
    case al_null(xa_env_uses_reg_p(Env, 10)) of
        true -> 10;
        false -> case al_null(xa_env_uses_reg_p(Env, 11)) of
            true -> 11;
            false -> nil
        end
    end.

%% Remove a reserved register from a free-register list.
xa_o2_unroll_drop_reg(Regs, R, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Regs) =:= R) of
            true -> xa_o2_unroll_drop_reg(al_cdr(Regs), R, Acc);
            false -> xa_o2_unroll_drop_reg(al_cdr(Regs), R, [al_car(Regs) | Acc])
        end
    end.

%% Map a binary `f64` arithmetic builtin name to its SSE2 IR opcode (`86`=addsd, `87`=subsd, `88`=mulsd, `89`=divsd).
xa_o2_tight_sse_op(Hname, Args, Argc, Ctx, Mod) ->
    case (not (Argc =:= 2)) of
        true -> nil;
        false -> case (Hname =:= "f64+") of
            true -> 86;
            false -> case (Hname =:= "f64-") of
                true -> 87;
                false -> case (Hname =:= "f64*") of
                    true -> 88;
                    false -> case (Hname =:= "f64/") of
                        true -> 89;
                        false -> case al_null(xa_all_f64_p(Args, Ctx, Mod)) of
                            true -> nil;
                            false -> case (Hname =:= "+") of
                                true -> 86;
                                false -> case (Hname =:= "-") of
                                    true -> 87;
                                    false -> case (Hname =:= "*") of
                                        true -> 88;
                                        false -> case (Hname =:= "/") of
                                            true -> 89;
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

%% Match an accumulator chain `acc = acc op rhs1 op rhs2 ...` so tight-loop steps update `txmm` in place without temp copies.
xa_o2_tight_xmm_collect(Expr, Pname, Ctx, Mod, Acc) ->
    case al_truthy(xa_o2_is_var_p(Expr, Pname)) of
        true -> case (Acc =:= nil orelse Acc =:= []) of
            true -> nil;
            false -> [true | Acc]
        end;
        false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
            true -> nil;
            false -> Hn = al_str(al_car(Expr)),
            Args = al_cdr(Expr),
            Argc = xa_list_len(Args),
            case ((Argc >= 3) andalso ((Hn =:= "+") orelse (Hn =:= "*")) andalso al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) andalso al_truthy(xa_all_f64_p(Args, Ctx, Mod))) of
                true ->
                    Folded = xa_f64_left_fold(case (Hn =:= "+") of
    true -> 'f64+';
    false -> 'f64*'
end, al_car(Args), al_cdr(Args)),
                    xa_o2_tight_xmm_collect(Folded, Pname, Ctx, Mod, Acc);
                false ->
                    Sop = case al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) of
                        true -> xa_o2_tight_sse_op(Hn, Args, Argc, Ctx, Mod);
                        false -> nil
                    end,
                    case (Sop =:= nil orelse Sop =:= []) of
                        true -> nil;
                        false ->
                            Rhs = al_nth(1, Args),
                            case (al_truthy(xa_f64_unboxable_p(Rhs, Ctx, Mod, 0)) andalso al_null(xa_expr_uses_var_p(Rhs, Pname))) of
                                true -> xa_o2_tight_xmm_collect(al_car(Args), Pname, Ctx, Mod, [[Sop | Rhs] | Acc]);
                                false -> nil
                            end
                    end
            end
        end
    end.

%% Emit in-place SSE2 operations directly into an XMM accumulator register along a collected accumulator chain.
xa_cg_tight_xmm_chain_emit(Items, Txmm, Ctx, Mod) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> [Ctx | Mod];
        false ->
            It = al_car(Items),
            Sop = al_car(It),
            Rhs = al_cdr(It),
            Rloc = case is_atom(Rhs) of
                true -> xa_lex_lookup(al_str(Rhs), xa_fnctx_xfcenv(Ctx));
                false -> nil
            end,
            case (al_null((Rloc =:= nil orelse Rloc =:= [])) andalso (al_car(Rloc) =:= 3) andalso (not (al_nth(1, Rloc) =:= Txmm))) of
                true -> xa_cg_tight_xmm_chain_emit(al_cdr(Items), Txmm, Ctx, xa_cmod_emit([Sop, Txmm, al_nth(1, Rloc)], Mod));
                false ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_f64_unboxed(Rhs, 0, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    M1 = xa_cmod_emit([Sop, Txmm, 0], al_cdr(R1)),
                    xa_cg_tight_xmm_chain_emit(al_cdr(Items), Txmm, Ctx1, M1)
            end
    end.

%% Emit single-instruction in-place `add`/`sub` directly on a GPR accumulator (`acc = fx+/- acc delta`) in a tight loop.
xa_cg_tight_direct_gpr(Item, Ctx, Mod) ->
    Expr = al_car(Item),
    Pname = al_nth(1, Item),
    Loc = al_nth(2, Item),
    Rdst = al_nth(1, Loc),
    case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
        true -> nil;
        false ->
            Op = al_str(al_car(Expr)),
            Args = al_cdr(Expr),
            case ((not (xa_list_len(Args) =:= 2)) orelse al_null(xa_unshadowed_builtin_p(Op, Ctx, Mod))) of
                true -> nil;
                false -> case (Op =:= "fx+") of
                    true -> case (al_truthy(xa_o2_is_var_p(al_car(Args), Pname)) andalso al_truthy(xa_small_fix_imm_p(al_nth(1, Args)))) of
                        true -> [Ctx | case (al_nth(1, Args) =:= 0) of
    true -> Mod;
    false -> xa_emit(Mod, add_ri(Rdst, (al_nth(1, Args) * 8)))
end];
                        false -> case (al_truthy(xa_o2_is_var_p(al_nth(1, Args), Pname)) andalso al_truthy(xa_small_fix_imm_p(al_car(Args)))) of
                            true -> [Ctx | case (al_car(Args) =:= 0) of
    true -> Mod;
    false -> xa_emit(Mod, add_ri(Rdst, (al_car(Args) * 8)))
end];
                            false -> case (al_truthy(xa_o2_is_var_p(al_car(Args), Pname)) andalso is_atom(al_nth(1, Args))) of
                                true -> Vl = xa_lex_lookup(al_str(al_nth(1, Args)), xa_fnctx_xfcenv(Ctx)),
                                case (al_null((Vl =:= nil orelse Vl =:= [])) andalso (al_car(Vl) =:= 0) andalso (not (al_nth(1, Vl) =:= Rdst))) of
                                    true -> [Ctx | xa_emit(Mod, add_rr(Rdst, al_nth(1, Vl)))];
                                    false -> nil
                                end;
                                false -> case (al_truthy(xa_o2_is_var_p(al_nth(1, Args), Pname)) andalso is_atom(al_car(Args))) of
                                    true -> Vl_1 = xa_lex_lookup(al_str(al_car(Args)), xa_fnctx_xfcenv(Ctx)),
                                    case (al_null((Vl_1 =:= nil orelse Vl_1 =:= [])) andalso (al_car(Vl_1) =:= 0) andalso (not (al_nth(1, Vl_1) =:= Rdst))) of
                                        true -> [Ctx | xa_emit(Mod, add_rr(Rdst, al_nth(1, Vl_1)))];
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end
                        end
                    end;
                    false -> case (Op =:= "fx-") of
                        true -> case (al_truthy(xa_o2_is_var_p(al_car(Args), Pname)) andalso al_truthy(xa_small_fix_imm_p(al_nth(1, Args)))) of
                            true -> [Ctx | case (al_nth(1, Args) =:= 0) of
    true -> Mod;
    false -> xa_emit(Mod, sub_ri(Rdst, (al_nth(1, Args) * 8)))
end];
                            false -> case (al_truthy(xa_o2_is_var_p(al_car(Args), Pname)) andalso is_atom(al_nth(1, Args))) of
                                true -> Vl_2 = xa_lex_lookup(al_str(al_nth(1, Args)), xa_fnctx_xfcenv(Ctx)),
                                case (al_null((Vl_2 =:= nil orelse Vl_2 =:= [])) andalso (al_car(Vl_2) =:= 0) andalso (not (al_nth(1, Vl_2) =:= Rdst))) of
                                    true -> [Ctx | xa_emit(Mod, sub_rr(Rdst, al_nth(1, Vl_2)))];
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Emit one unrolled iteration of a tight loop's accumulator updates, using direct XMM/GPR in-place updates when applicable.
xa_cg_tight_one_step(K3s, OtherGprs, Ctx, Mod) ->
    case ((K3s =:= nil orelse K3s =:= []) andalso (OtherGprs =:= nil orelse OtherGprs =:= [])) of
        true -> [Ctx | Mod];
        false -> case ((xa_list_len(K3s) =:= 1) andalso (OtherGprs =:= nil orelse OtherGprs =:= [])) of
            true -> K0 = al_car(K3s),
            Ch = xa_o2_tight_xmm_collect(al_car(K0), al_nth(1, K0), Ctx, Mod, nil),
            case (Ch =:= nil orelse Ch =:= []) of
                true ->
                    Ek = xa_cg_self_k3_eval_xmm(K3s, 0, Ctx, Mod),
                    [al_car(Ek) | xa_cg_self_k3_copy_xmm(K3s, 0, al_cdr(Ek))];
                false -> xa_cg_tight_xmm_chain_emit(al_cdr(Ch), al_nth(1, al_nth(2, K0)), Ctx, Mod)
            end;
            false -> case ((K3s =:= nil orelse K3s =:= []) andalso (xa_list_len(OtherGprs) =:= 1)) of
                true -> Dr = xa_cg_tight_direct_gpr(al_car(OtherGprs), Ctx, Mod),
                case (Dr =:= nil orelse Dr =:= []) of
                    true -> xa_cg_self_tco_gpr_body(OtherGprs, Ctx, Mod);
                    false -> Dr
                end;
                false -> Ek_1 = case (K3s =:= nil orelse K3s =:= []) of
                    true -> [Ctx | Mod];
                    false -> xa_cg_self_k3_eval_xmm(K3s, 0, Ctx, Mod)
                end,
                Rg = case (OtherGprs =:= nil orelse OtherGprs =:= []) of
                    true -> Ek_1;
                    false -> xa_cg_self_tco_gpr_body(OtherGprs, al_car(Ek_1), al_cdr(Ek_1))
                end,
                M1 = case (K3s =:= nil orelse K3s =:= []) of
                    true -> al_cdr(Rg);
                    false -> xa_cg_self_k3_copy_xmm(K3s, 0, al_cdr(Rg))
                end,
                [al_car(Rg) | M1]
            end
        end
    end.

%% Emit `cnt` unrolled body steps, optionally stepping the induction register by `+/- 8` (tagged 1) after each step.
xa_cg_tight_repeat_step(Cnt, WithI, RI, Iop, K3s, OtherGprs, Ctx, Mod) ->
    case (Cnt =< 0) of
        true -> [Ctx | Mod];
        false ->
            R1 = xa_cg_tight_one_step(K3s, OtherGprs, Ctx, Mod),
            M1 = case al_truthy(WithI) of
                true -> xa_cmod_emit([Iop, RI, 8], al_cdr(R1));
                false -> al_cdr(R1)
            end,
            xa_cg_tight_repeat_step((Cnt - 1), WithI, RI, Iop, K3s, OtherGprs, al_car(R1), M1)
    end.

%% Emit the 4x-unrolled body block, advancing `i` either after every step (when read) or once by `+/- 32` at the end.
xa_cg_tight_4steps(UseI, RI, Dir, K3s, OtherGprs, Ctx, Mod) ->
    Iop = case (Dir =:= 1) of
        true -> 11;
        false -> 12
    end,
    case al_truthy(UseI) of
        true -> xa_cg_tight_repeat_step(4, true, RI, Iop, K3s, OtherGprs, Ctx, Mod);
        false ->
            R1 = xa_cg_tight_repeat_step(4, nil, RI, Iop, K3s, OtherGprs, Ctx, Mod),
            [al_car(R1) | xa_cmod_emit([Iop, RI, 32], al_cdr(R1))]
    end.

%% Emit a comparison and conditional jump between the induction register and an immediate, register, or slot loop bound.
xa_cg_tight_cmp_jcc(RI, Liminfo, Limreg, Cc, Lbl, Mod) ->
    case (al_car(Liminfo) =:= imm) of
        true ->
            M1 = xa_emit(Mod, cmp_ri(RI, (al_cdr(Liminfo) * 8))),
            xa_emit(M1, jcc(Cc, Lbl));
        false ->
            Lloc = al_nth(1, al_cdr(Liminfo)),
            case (al_car(Lloc) =:= 0) of
                true ->
                    M1_1 = xa_emit(Mod, cmp_rr(RI, al_nth(1, Lloc))),
                    xa_emit(M1_1, jcc(Cc, Lbl));
                false ->
                    Scr = case (Limreg =:= nil orelse Limreg =:= []) of
                        true -> 0;
                        false -> Limreg
                    end,
                    xa_emit(Mod, mov_rm(Scr, 5, xa_slot_off(al_nth(1, Lloc))), cmp_rr(RI, Scr), jcc(Cc, Lbl))
            end
    end.

%% Emit the loop-inversion entry check jumping straight to the exit expression when the loop runs zero iterations.
xa_cg_tight_entry_guard(RI, Liminfo, Limreg, Dir, Lexit, Mod) ->
    ExitCc = case (Dir =:= 1) of
        true -> "ge";
        false -> "le"
    end,
    case (al_car(Liminfo) =:= param) of
        true ->
            Lloc = al_nth(1, al_cdr(Liminfo)),
            case (al_car(Lloc) =:= 1) of
                true -> xa_emit(Mod, mov_rm(Limreg, 5, xa_slot_off(al_nth(1, Lloc))), cmp_rr(RI, Limreg), jcc(ExitCc, Lexit));
                false -> xa_cg_tight_cmp_jcc(RI, Liminfo, Limreg, ExitCc, Lexit, Mod)
            end;
        false -> xa_cg_tight_cmp_jcc(RI, Liminfo, Limreg, ExitCc, Lexit, Mod)
    end.

%% Emit the 4x-unroll preheader test checking whether at least 4 iterations remain (handling signed overflow on `lim -/+ 4`).
xa_cg_tight_preheader(RI, Liminfo, Limreg, Dir, L4body, L1body, Mod) ->
    case (al_car(Liminfo) =:= imm) of
        true ->
            K = al_cdr(Liminfo),
            K4 = case (Dir =:= 1) of
                true -> (K - 4);
                false -> (K + 4)
            end,
            M1 = xa_emit(Mod, cmp_ri(RI, (K4 * 8))),
            xa_emit(M1, jcc(case (Dir =:= 1) of
    true -> "g";
    false -> "l"
end, L1body));
        false ->
            Lloc = al_nth(1, al_cdr(Liminfo)),
            case (Limreg =:= nil orelse Limreg =:= []) of
                true ->
                    RN = al_nth(1, Lloc),
                    xa_emit(Mod, mov_rr(0, case (Dir =:= 1) of
    true -> RN;
    false -> RI
end), sub_rr(0, case (Dir =:= 1) of
    true -> RI;
    false -> RN
end), jcc("o", L4body), cmp_ri(0, 32), jcc("l", L1body));
                false ->
                    xa_emit(case (al_car(Lloc) =:= 0) of
    true -> xa_emit(Mod, mov_rr(Limreg, al_nth(1, Lloc)));
    false -> Mod
end, xa_cmod_emit([case (Dir =:= 1) of
    true -> 12;
    false -> 11
end, Limreg, 32]), jcc("o", L1body), cmp_rr(RI, Limreg), jcc(case (Dir =:= 1) of
    true -> "g";
    false -> "l"
end, L1body))
            end
    end.

%% Emit the 4x-unrolled loop backedge comparison and jump back to the 16-byte-aligned 4x body.
xa_cg_tight_4back(RI, Liminfo, Limreg, Dir, L4body, Mod) ->
    case (al_car(Liminfo) =:= imm) of
        true -> K = al_cdr(Liminfo),
        K4 = case (Dir =:= 1) of
            true -> (K - 4);
            false -> (K + 4)
        end,
        M1 = xa_emit(Mod, cmp_ri(RI, (K4 * 8))),
        xa_emit(M1, jcc(case (Dir =:= 1) of
    true -> "le";
    false -> "ge"
end, L4body));
        false -> case (Limreg =:= nil orelse Limreg =:= []) of
            true -> RN = al_nth(1, al_nth(1, al_cdr(Liminfo))),
            xa_emit(Mod, mov_rr(0, case (Dir =:= 1) of
    true -> RN;
    false -> RI
end), sub_rr(0, case (Dir =:= 1) of
    true -> RI;
    false -> RN
end), jcc("o", L4body), cmp_ri(0, 32), jcc("ge", L4body));
            false -> M1_1 = xa_emit(Mod, cmp_rr(RI, Limreg)),
            xa_emit(M1_1, jcc(case (Dir =:= 1) of
    true -> "le";
    false -> "ge"
end, L4body))
        end
    end.

%% Emit the complete inverted 4x-unrolled main loop, 1x epilogue tail loop, and tail-compiled exit expression.
xa_cg_tight_emit_loop(Iname, Iloc, Dir, Liminfo, ExitExpr, K3s, OtherGprs, OtherChg, Ctx, Mod) ->
    Limreg = case (al_car(Liminfo) =:= param) of
        true -> xa_o2_unroll_pick_limreg(xa_fnctx_xfcenv(Ctx));
        false -> nil
    end,
    case ((al_car(Liminfo) =:= param) andalso (al_car(al_nth(1, al_cdr(Liminfo))) =:= 1) andalso (Limreg =:= nil orelse Limreg =:= [])) of
        true -> nil;
        false ->
            CtxLoop = case (Limreg =:= nil orelse Limreg =:= []) of
                true -> Ctx;
                false -> xa_ctx_reserve_reg(xa_ctx_with_freeregs(Ctx, xa_o2_unroll_drop_reg(xa_fnctx_xfcfreeregs(Ctx), Limreg, nil)), Limreg)
            end,
            RI = al_nth(1, Iloc),
            Lp1 = xa_cmod_label(".Luex", Mod),
            Lexit = al_car(Lp1),
            Lp2 = xa_cmod_label(".Lu4", al_cdr(Lp1)),
            L4body = al_car(Lp2),
            Lp3 = xa_cmod_label(".Lu1", al_cdr(Lp2)),
            L1body = al_car(Lp3),
            M1 = xa_cg_tight_entry_guard(RI, Liminfo, Limreg, Dir, Lexit, al_cdr(Lp3)),
            M2 = xa_cg_tight_preheader(RI, Liminfo, Limreg, Dir, L4body, L1body, M1),
            M3 = xa_emit(M2, align16()),
            M4 = xa_emit(M3, label(L4body)),
            UseI = xa_o2_unroll_other_use_i_p(OtherChg, Iname),
            R4 = xa_cg_tight_4steps(UseI, RI, Dir, K3s, OtherGprs, CtxLoop, M4),
            M5 = xa_cg_tight_4back(RI, Liminfo, Limreg, Dir, L4body, al_cdr(R4)),
            M6 = xa_cg_tight_cmp_jcc(RI, Liminfo, nil, case (Dir =:= 1) of
    true -> "ge";
    false -> "le"
end, Lexit, M5),
            M7 = xa_emit(M6, label(L1body)),
            R1 = xa_cg_tight_repeat_step(1, true, RI, case (Dir =:= 1) of
    true -> 11;
    false -> 12
end, K3s, OtherGprs, al_car(R4), M7),
            M8 = xa_cg_tight_cmp_jcc(RI, Liminfo, nil, case (Dir =:= 1) of
    true -> "l";
    false -> "g"
end, L1body, al_cdr(R1)),
            M9 = xa_emit(M8, label(Lexit)),
            Mx = xa_max2(xa_fnctx_xfcmaxslot(Ctx), xa_fnctx_xfcmaxslot(al_car(R1))),
            CtxEx = xa_fnctx_upd(Ctx, ':maxslot', Mx),
            xa_cg_expr(ExitExpr, true, CtxEx, M9)
    end.

%% Analyze a tail `(if tst thn els)` form to extract counted-loop induction variable, direction, bound, exit, and self-call args.
xa_o2_unroll_analyze(Tst, Thn, Els, Ctx, Mod) ->
    case (al_null((is_list(Tst) andalso Tst =/= [])) orelse al_null(is_atom(al_car(Tst)))) of
        true -> nil;
        false ->
            Op = al_str(al_car(Tst)),
            Targs = al_cdr(Tst),
            case ((not (xa_list_len(Targs) =:= 2)) orelse al_null(xa_unshadowed_builtin_p(Op, Ctx, Mod))) of
                true -> nil;
                false ->
                    Fname = xa_fnctx_xfcfn(Ctx),
                    Arity = xa_list_len(xa_fnctx_xfcparams(Ctx)),
                    SEls = xa_o2_unroll_match_self(Els, Fname, Arity, Ctx),
                    SThn = case (SEls =:= nil orelse SEls =:= []) of
                        true -> xa_o2_unroll_match_self(Thn, Fname, Arity, Ctx);
                        false -> nil
                    end,
                    Wanttrue = (SEls =:= nil orelse SEls =:= []),
                    Selfargs = case al_truthy(Wanttrue) of
                        true -> SThn;
                        false -> SEls
                    end,
                    ExitExpr = case al_truthy(Wanttrue) of
                        true -> Els;
                        false -> Thn
                    end,
                    case ((Selfargs =:= nil orelse Selfargs =:= []) orelse al_truthy(xa_expr_uses_var_p(ExitExpr, Fname))) of
                        true -> nil;
                        false ->
                            O1 = xa_o2_unroll_try_orient(Op, Wanttrue, al_car(Targs), al_nth(1, Targs), Selfargs, Ctx, Mod),
                            Res = case (O1 =:= nil orelse O1 =:= []) of
                                true ->
                                    Fop = xa_o2_unroll_flip_op(Op),
                                    case (Fop =:= nil orelse Fop =:= []) of
                                        true -> nil;
                                        false -> xa_o2_unroll_try_orient(Fop, Wanttrue, al_nth(1, Targs), al_car(Targs), Selfargs, Ctx, Mod)
                                    end;
                                false -> O1
                            end,
                            case (Res =:= nil orelse Res =:= []) of
                                true -> nil;
                                false -> [al_nth(0, Res), al_nth(1, Res), al_nth(2, Res), al_nth(3, Res), ExitExpr, Selfargs]
                            end
                    end
            end
    end.

%% Push expressions with current nested-let count onto the tight-loop register-pressure estimator stack.
xa_o2_tight_push_list(Es, Cur, Stk) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Stk;
        false -> xa_o2_tight_push_list(al_cdr(Es), Cur, [[al_car(Es) | Cur] | Stk])
    end.

%% Push `let` binding RHSs onto the tight-loop let-depth estimator stack while incrementing the binding count.
xa_o2_tight_push_bnds(Bnds, Cur, Stk) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Cur | Stk];
        false ->
            B = al_car(Bnds),
            S1 = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> [[al_nth(1, B) | Cur] | Stk];
                false -> Stk
            end,
            xa_o2_tight_push_bnds(al_cdr(Bnds), (Cur + 1), S1)
    end.

%% Push `cond` clause expressions onto the tight-loop let-depth estimator stack.
xa_o2_tight_push_cond(Cls, Cur, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_tight_push_cond(al_cdr(Cls), Cur, xa_o2_tight_push_list(Cl, Cur, Stk));
                false -> xa_o2_tight_push_cond(al_cdr(Cls), Cur, Stk)
            end
    end.

%% Push `case` clause bodies onto the tight-loop let-depth estimator stack.
xa_o2_tight_push_case(Cls, Cur, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_o2_tight_push_case(al_cdr(Cls), Cur, xa_o2_tight_push_list(al_cdr(Cl), Cur, Stk));
                false -> xa_o2_tight_push_case(al_cdr(Cls), Cur, Stk)
            end
    end.

%% Compute the maximum simultaneous `let`/`let*`/`mv-let` binding depth across tight-loop expressions.
xa_o2_tight_max_lets_loop(Stk, Mx) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Mx;
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Expr = al_car(Top),
            Cur = al_cdr(Top),
            Nmx = xa_max2(Mx, Cur),
            case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> xa_o2_tight_max_lets_loop(Rem, Nmx);
                false ->
                    Hd = al_car(Expr),
                    Args = al_cdr(Expr),
                    case al_null(is_atom(Hd)) of
                        true -> xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(Expr, Cur, Rem), Nmx);
                        false ->
                            Hn = al_str(Hd),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "lambda")) of
                                true -> xa_o2_tight_max_lets_loop(Rem, Nmx);
                                false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true ->
                                            Pr = xa_o2_tight_push_bnds(al_car(Args), Cur, Rem),
                                            Ncur = al_car(Pr),
                                            xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(al_cdr(Args), Ncur, al_cdr(Pr)), xa_max2(Nmx, Ncur));
                                        false -> xa_o2_tight_max_lets_loop(Rem, Nmx)
                                    end;
                                    false -> case (Hn =:= "mv-let") of
                                        true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                            true ->
                                                Ncur_1 = (Cur + xa_list_len(al_car(Args))),
                                                S1 = [[al_nth(1, Args) | Cur] | Rem],
                                                xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(al_cdr(al_cdr(Args)), Ncur_1, S1), xa_max2(Nmx, Ncur_1));
                                            false -> xa_o2_tight_max_lets_loop(Rem, Nmx)
                                        end;
                                        false -> case (Hn =:= "cond") of
                                            true -> xa_o2_tight_max_lets_loop(xa_o2_tight_push_cond(Args, Cur, Rem), Nmx);
                                            false -> case (Hn =:= "case") of
                                                true -> case (is_list(Args) andalso Args =/= []) of
                                                    true -> xa_o2_tight_max_lets_loop([[al_car(Args) | Cur] | xa_o2_tight_push_case(al_cdr(Args), Cur, Rem)], Nmx);
                                                    false -> xa_o2_tight_max_lets_loop(Rem, Nmx)
                                                end;
                                                false -> xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(Args, Cur, Rem), Nmx)
                                            end
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Estimate peak local-binding register demand to ensure leaf tight loops never exhaust callee-saved registers.
xa_o2_tight_max_lets(Exprs) ->
    xa_o2_tight_max_lets_loop(xa_o2_tight_push_list(Exprs, 0, nil), 0).

%% Verify XMM unboxability, call-freedom, and leaf register headroom before emitting a 4x-unrolled tight loop.
xa_cg_tight_tco_emit_if_ok(Iname, Iloc, Dir, Liminfo, ExitExpr, OtherChg, Ctx, Mod) ->
    Sp = xa_self_split_k3(OtherChg, nil, nil),
    K3s = al_car(Sp),
    OtherGprs = al_cdr(Sp),
    case ((xa_list_len(K3s) > 4) orelse al_null(xa_self_k3_all_unboxable_p(K3s, 0, Ctx, Mod))) of
        true -> nil;
        false -> case ((not (K3s =:= nil orelse K3s =:= [])) andalso (not (OtherGprs =:= nil orelse OtherGprs =:= [])) andalso al_null(xa_o2_callfree_exprs_p(xa_self_extract_args(OtherGprs, nil), Ctx, Mod))) of
            true -> nil;
            false -> case (al_truthy(xa_fnctx_xfcleaf(Ctx)) andalso al_truthy(begin
    NeedLim = case ((al_car(Liminfo) =:= param) andalso al_null(al_null(xa_o2_unroll_pick_limreg(xa_fnctx_xfcenv(Ctx))))) of
        true -> 1;
        false -> 0
    end,
    MaxLets = xa_o2_tight_max_lets([ExitExpr | xa_self_extract_args(OtherGprs, nil)]),
    (xa_list_len(xa_fnctx_xfcfreeregs(Ctx)) < (NeedLim + MaxLets))
end)) of
                true -> nil;
                false -> xa_cg_tight_emit_loop(Iname, Iloc, Dir, Liminfo, ExitExpr, K3s, OtherGprs, OtherChg, Ctx, Mod)
            end
        end
    end.

%% Attempt to recognize and compile a counted self-TCO `(if ...)` function body as a 4x-unrolled inverted loop.
xa_cg_tight_tco_try(E0, Ctx, Mod) ->
    Args = al_cdr(E0),
    Info = xa_o2_unroll_analyze(al_car(Args), al_nth(1, Args), al_nth(2, Args), Ctx, Mod),
    case (Info =:= nil orelse Info =:= []) of
        true -> nil;
        false ->
            Iname = al_nth(0, Info),
            Iloc = al_nth(1, Info),
            Dir = al_nth(2, Info),
            Liminfo = al_nth(3, Info),
            ExitExpr = al_nth(4, Info),
            Selfargs = al_nth(5, Info),
            Chg = xa_self_collect_changed(Selfargs, xa_fnctx_xfcparams(Ctx), xa_fnctx_xfcparlocs(Ctx), Ctx, nil),
            case ((Chg =:= nil orelse Chg =:= []) orelse al_null(xa_o2_unroll_all_regs_p(Chg))) of
                true -> nil;
                false ->
                    Ptypes = xa_typ_fn_params(xa_fnctx_xfcfn(Ctx), Mod),
                    Guards = case (Ptypes =:= nil orelse Ptypes =:= []) of
                        true -> nil;
                        false -> xa_self_collect_guards(Selfargs, xa_fnctx_xfcparams(Ctx), xa_fnctx_xfcparlocs(Ctx), Ptypes, Ctx, Mod, nil)
                    end,
                    case al_null((Guards =:= nil orelse Guards =:= [])) of
                        true -> nil;
                        false ->
                            OtherChg = xa_o2_unroll_other_chg(Chg, Iname, nil),
                            case al_null(xa_o2_unroll_all_safe_p(OtherChg, Ctx, Mod)) of
                                true -> nil;
                                false -> xa_cg_tight_tco_emit_if_ok(Iname, Iloc, Dir, Liminfo, ExitExpr, OtherChg, Ctx, Mod)
                            end
                    end
            end
    end.

%% Entry gate for `-O2` tight self-TCO loop inversion + 4x unrolling, falling back to normal `xa-cg-seq` if ineligible.
xa_cg_tight_tco_seq(Forms, Intail, Ctx, Mod) ->
    case ((Intail =:= true) andalso al_truthy(xa_cmod_o2_p(Mod)) andalso al_null(xa_cmod_xcmprof(Mod)) andalso al_null(xa_cmod_sandbox_p(Mod)) andalso (xa_fnctx_xfcinlinedepth(Ctx) =:= 0) andalso (al_len(xa_fnctx_xfcfn(Ctx)) > 0) andalso (al_len(xa_fnctx_xfcbodylbl(Ctx)) > 0) andalso al_null(xa_fnctx_xfcboxed(Ctx)) andalso al_null(xa_fnctx_xfccapt(Ctx)) andalso al_null(xa_fnctx_xfcmut(Ctx))) of
        true ->
            case ((is_list(Forms) andalso Forms =/= []) andalso al_null(al_cdr(Forms))) of
                true ->
                    E0 = al_car(Forms),
                    case ((is_list(E0) andalso E0 =/= []) andalso is_atom(al_car(E0)) andalso (al_str(al_car(E0)) =:= "if") andalso (xa_list_len(al_cdr(E0)) =:= 3)) of
                        true ->
                            Res = xa_cg_tight_tco_try(E0, Ctx, Mod),
                            case (Res =:= nil orelse Res =:= []) of
                                true -> xa_cg_seq(Forms, Intail, Ctx, Mod);
                                false -> Res
                            end;
                        false -> xa_cg_seq(Forms, Intail, Ctx, Mod)
                    end;
                false -> xa_cg_seq(Forms, Intail, Ctx, Mod)
            end;
        false -> xa_cg_seq(Forms, Intail, Ctx, Mod)
    end.

%% Load a GPR value from an `rsp`-relative slot inside a frameless `$f64` ABI function.
xa_f64abi_emit_load_slot(Sl, Reg, Mod) ->
    xa_emit(Mod, mov_rm(Reg, 4, (Sl * 8))).

%% Store a GPR value into an `rsp`-relative slot inside a frameless `$f64` ABI function.
xa_f64abi_emit_store_slot(Sl, Reg, Mod) ->
    xa_emit(Mod, mov_mr(4, (Sl * 8), Reg)).

%% Load an unboxed `f64` from an `rsp`-relative slot into an XMM register in `$f64` ABI codegen.
xa_f64abi_emit_load_xmm(Sl, Xreg, Mod) ->
    xa_emit(Mod, movsd_xm(Xreg, 4, (Sl * 8))).

%% Store an unboxed `f64` from an XMM register into an `rsp`-relative slot in `$f64` ABI codegen.
xa_f64abi_emit_store_xmm(Sl, Xreg, Mod) ->
    xa_emit(Mod, movsd_mx(4, (Sl * 8), Xreg)).

%% Read the shared epilogue return label stored in the `$f64` ABI context's `capt` slot.
xa_f64abi_ctx_retlbl(Ctx) ->
    al_car(xa_fnctx_xfccapt(Ctx)).

%% Read the list of deferred `$f64` tail-call trampolines accumulated in the `$f64` ABI context.
xa_f64abi_ctx_thunks(Ctx) ->
    al_cdr(xa_fnctx_xfccapt(Ctx)).

%% Register a deferred `(thunk-label . target-label)` tail-call trampoline for a frameless `$f64` ABI function.
xa_f64abi_ctx_add_thunk(Ctx, Tlbl, Dest) ->
    C = xa_fnctx_xfccapt(Ctx),
    Nc = [al_car(C) | [[Tlbl | Dest] | al_cdr(C)]],
    xa_fnctx_upd(Ctx, ':capt', Nc).

%% Merge max-slot watermark and accumulated tail-call thunks back into an outer `$f64` ABI context.
xa_f64abi_ctx_merge(Dstctx, Srcctx) ->
    Mx = xa_max2(xa_fnctx_xfcmaxslot(Dstctx), xa_fnctx_xfcmaxslot(Srcctx)),
    xa_fnctx_upd(Dstctx, ':maxslot', Mx, ':capt', xa_fnctx_xfccapt(Srcctx)).

%% Propagate the high-water max-slot count into the updated sequential `$f64` ABI context.
xa_f64abi_ctx_merge_open(Dstctx, Srcctx) ->
    Mx = xa_max2(xa_fnctx_xfcmaxslot(Dstctx), xa_fnctx_xfcmaxslot(Srcctx)),
    xa_fnctx_upd(Srcctx, ':maxslot', Mx).

%% Emit a jump to the shared `$f64` ABI epilogue label when finishing a tail-position expression.
xa_f64abi_finish_ret(Intail, Ctx, Mod) ->
    case (Intail =:= true) of
        true -> xa_emit(Mod, jmp(xa_f64abi_ctx_retlbl(Ctx)));
        false -> Mod
    end.

%% Check whether an expression is a non-`f64` atom loadable directly into a GPR inside `$f64` ABI codegen.
xa_f64abi_atom_ok_p(Expr, Ctx) ->
    case is_atom(Expr) of
        true -> (not (xa_lex_lookup(al_str(Expr), xa_fnctx_xfcfix(Ctx)) =:= "f64"));
        false -> xa_atom_p(Expr)
    end.

%% Evaluate a binary GPR argument pair into `rdi`/`rsi` using `rsp`-relative spills inside `$f64` ABI functions.
xa_f64abi_pair_args(E1, E2, Ctx, Mod) ->
    case al_truthy(xa_f64abi_atom_ok_p(E2, Ctx)) of
        true ->
            case al_truthy(xa_atom_p(E1)) of
                true ->
                    M1 = xa_emit_atom_into(E1, 7, Ctx, Mod),
                    [Ctx | xa_emit_atom_into(E2, 6, Ctx, M1)];
                false ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    R1 = xa_cg_f64abi_emit_gpr(E1, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, R1),
                    M1_1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
                    [Ctx1 | xa_emit_atom_into(E2, 6, Ctx1, M1_1)]
            end;
        false ->
            Saved_1 = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slot(Ctx),
            S0 = al_car(Sp),
            Ctx1_1 = al_cdr(Sp),
            R1_1 = xa_cg_f64abi_emit_gpr(E1, Ctx1_1, Mod),
            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1_1), R1_1),
            M1_2 = xa_emit(al_cdr(R1_1), mov_mr(4, (S0 * 8), 0)),
            R2 = xa_cg_f64abi_emit_gpr(E2, Ctx2, M1_2),
            Ctx3 = xa_ctx_restore_car(Saved_1, R2),
            [Ctx3 | xa_emit(xa_emit(al_cdr(R2), mov_rr(6, 0)), mov_rm(7, 4, (S0 * 8)))]
    end.

%% Emit a 1-argument GPR runtime call inside a `$f64` ABI function.
xa_f64abi_fixed1(Flbl, A0, Ctx, Mod) ->
    case al_truthy(xa_atom_p(A0)) of
        true ->
            M1 = xa_emit_atom_into(A0, 7, Ctx, Mod),
            [Ctx | xa_emit(M1, call(Flbl))];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_emit_gpr(A0, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M1_1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
            [Ctx1 | xa_emit(M1_1, call(Flbl))]
    end.

%% Emit a 2-argument GPR runtime call inside a `$f64` ABI function.
xa_f64abi_fixed2(Flbl, A0, A1, Ctx, Mod) ->
    Pr = xa_f64abi_pair_args(A0, A1, Ctx, Mod),
    [al_car(Pr) | xa_emit(al_cdr(Pr), call(Flbl))].

%% Emit a 3-argument GPR runtime call (`rdi`/`rsi`/`rdx`) using `rsp`-relative spills inside a `$f64` ABI function.
xa_f64abi_fixed3(Flbl, A0, A1, A2, Ctx, Mod) ->
    case al_truthy(xa_f64abi_atom_ok_p(A2, Ctx)) of
        true ->
            Pr = xa_f64abi_pair_args(A0, A1, Ctx, Mod),
            M1 = xa_emit_atom_into(A2, 2, al_car(Pr), al_cdr(Pr)),
            [al_car(Pr) | xa_emit(M1, call(Flbl))];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Sp = xa_ctx_alloc_slots(2, Ctx),
            S0 = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            R1 = xa_cg_f64abi_emit_gpr(A0, Ctx1, Mod),
            Ctx2 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), R1),
            M1_1 = xa_emit(al_cdr(R1), mov_mr(4, (S0 * 8), 0)),
            R2 = xa_cg_f64abi_emit_gpr(A1, Ctx2, M1_1),
            Ctx3 = xa_ctx_restore_car(xa_fnctx_xfcslot(Ctx1), R2),
            M2 = xa_emit(al_cdr(R2), mov_mr(4, ((S0 + 1) * 8), 0)),
            R3 = xa_cg_f64abi_emit_gpr(A2, Ctx3, M2),
            Ctx4 = xa_ctx_restore_car(Saved, R3),
            [Ctx4 | xa_emit(xa_emit(al_cdr(R3), mov_rr(2, 0)), mov_rm(7, 4, (S0 * 8)), mov_rm(6, 4, ((S0 + 1) * 8)), call(Flbl))]
    end.

%% Check whether every argument expression produces an unboxed `f64` under `$f64` ABI type rules.
xa_f64abi_all_f64_p(Args, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case al_truthy(xa_f64abi_rt_is_f64_p(al_car(Args), Ctx, Mod)) of
            true -> xa_f64abi_all_f64_p(al_cdr(Args), Ctx, Mod);
            false -> nil
        end
    end.

%% Extend a `$f64` ABI context's type map with `let` or `let*` bindings to classify whether the body produces an `f64`.
xa_f64abi_rt_let_extend(Isstar, Bnds, Origctx, Ctx, Mod) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Ctx;
        false ->
            B = al_car(Bnds),
            Vn = al_str(al_car(B)),
            Rhs = al_nth(1, B),
            Evalctx = case al_truthy(Isstar) of
                true -> Ctx;
                false -> Origctx
            end,
            Isf = xa_f64abi_rt_is_f64_p(Rhs, Evalctx, Mod),
            Vt = case al_truthy(Isf) of
                true -> "f64";
                false -> xa_expr_type(Rhs, Evalctx, Mod)
            end,
            Nctx = xa_ctx_with_fix(xa_ctx_with_env(Ctx, [[Vn | [4, 0, 0]] | xa_fnctx_xfcenv(Ctx)]), [[Vn | Vt] | xa_fnctx_xfcfix(Ctx)]),
            xa_f64abi_rt_let_extend(Isstar, al_cdr(Bnds), Origctx, Nctx, Mod)
    end.

%% Verify every `cond` clause body produces an unboxed `f64` under `$f64` ABI codegen.
xa_f64abi_rt_cond_f64_p(Cls, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (al_pairp(al_cdr(Cl)) andalso al_truthy(xa_f64abi_rt_is_f64_p(xa_type_last_expr(al_cdr(Cl)), Ctx, Mod))) of
                true -> xa_f64abi_rt_cond_f64_p(al_cdr(Cls), Ctx, Mod);
                false -> nil
            end
    end.

%% Determine whether an expression evaluates directly to an unboxed `f64` inside a `$f64` ABI function.
xa_f64abi_rt_is_f64_p(Expr, Ctx, Mod) ->
    case is_atom(Expr) of
        true -> (xa_lex_lookup(al_str(Expr), xa_fnctx_xfcfix(Ctx)) =:= "f64");
        false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
            true -> nil;
            false -> Hn = al_str(al_car(Expr)),
            Args = al_cdr(Expr),
            Argc = xa_list_len(Args),
            case (not al_null(xa_lex_lookup(Hn, xa_fnctx_xfcenv(Ctx)))) of
                true -> nil;
                false -> case (Hn =:= "progn") of
                    true -> case (is_list(Args) andalso Args =/= []) of true -> xa_f64abi_rt_is_f64_p(xa_type_last_expr(Args), Ctx, Mod); false -> nil end;
                    false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                        true -> case (is_list(Args) andalso Args =/= []) of true -> case al_pairp(al_cdr(Args)) of true -> begin
                            Ectx = xa_f64abi_rt_let_extend((Hn =:= "let*"), al_car(Args), Ctx, Ctx, Mod),
                            xa_f64abi_rt_is_f64_p(xa_type_last_expr(al_cdr(Args)), Ectx, Mod)
                        end; false -> nil end; false -> nil end;
                        false -> case (Hn =:= "cond") of
                            true -> case (is_list(Args) andalso Args =/= []) of true -> xa_f64abi_rt_cond_f64_p(Args, Ctx, Mod); false -> nil end;
                            false -> case ((Hn =:= "if") andalso (Argc =:= 3)) of
                                true -> xa_f64abi_all_f64_p(al_cdr(Args), Ctx, Mod);
                                false -> case al_truthy(xa_sb_has_p(Hn, xa_cmod_xcmfuns(Mod))) of
                                    true -> case xa_o2_fn_f64abi_p(Hn, Mod) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_pairp(xa_f64_struct_acc_idx(Hn, Args, Ctx, Mod)) end;
                                    false -> case ((Argc =:= 1) andalso ((Hn =:= "f64") orelse (Hn =:= "f64sqrt"))) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case ((Argc =:= 2) andalso ((Hn =:= "f64+") orelse (Hn =:= "f64-") orelse (Hn =:= "f64*") orelse (Hn =:= "f64/"))) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case ((Argc =:= 2) andalso ((Hn =:= "__xa_raw_f64_ref") orelse (Hn =:= "f64-vec-ref"))) of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case ((Argc =:= 2) andalso (Hn =:= "at") andalso (xa_expr_type(al_car(Args), Ctx, Mod) =:= "f64-vec")) of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> case (Argc >= 2) of true -> case ((Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "/")) of true -> xa_f64abi_all_f64_p(Args, Ctx, Mod); false -> nil end; false -> nil end end end end end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Check whether evaluating an `f64` RHS subexpression may issue a call that clobbers caller-saved XMM registers.
xa_f64abi_has_call_loop(Stk, Ctx, Mod) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_atom(E) orelse is_number(E)) of
                true -> xa_f64abi_has_call_loop(Rem, Ctx, Mod);
                false -> case (al_null((is_list(E) andalso E =/= [])) orelse al_null(is_atom(al_car(E)))) of
                    true -> true;
                    false -> Hn = al_str(al_car(E)),
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> xa_f64abi_has_call_loop(Rem, Ctx, Mod);
                        false -> case (al_truthy(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) andalso ((Hn =:= "f64+") orelse (Hn =:= "f64-") orelse (Hn =:= "f64*") orelse (Hn =:= "f64/") orelse (Hn =:= "f64sqrt") orelse (Hn =:= "+") orelse (Hn =:= "-") orelse (Hn =:= "*") orelse (Hn =:= "/"))) of
                            true -> xa_f64abi_has_call_loop(xa_append_fast(Args, Rem), Ctx, Mod);
                            false -> true
                        end
                    end
                end
            end
    end.

%% Allocate `cnt` `rsp`-relative spill slots and return their slot indices paired with the updated context.
xa_cg_f64abi_alloc_locs(Cnt, Ctx, Acc) ->
    case (Cnt =< 0) of
        true -> [lists:reverse(Acc) | Ctx];
        false ->
            Sp = xa_ctx_alloc_slot(Ctx),
            xa_cg_f64abi_alloc_locs((Cnt - 1), al_cdr(Sp), [al_car(Sp) | Acc])
    end.

%% Evaluate mixed `f64` and GPR arguments for a nested `$f64` ABI call into their allocated `rsp`-relative staging slots.
xa_cg_f64abi_in_eval_args(Ptypes, Args, Flocs, Glocs, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Pt = al_car(Ptypes),
            Arg = al_car(Args),
            Saved = xa_fnctx_xfcslot(Ctx),
            case (Pt =:= "f64") of
                true ->
                    Rr = xa_cg_f64abi_emit_f64(Arg, 0, nil, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, Rr),
                    M1 = xa_f64abi_emit_store_xmm(al_car(Flocs), 0, al_cdr(Rr)),
                    xa_cg_f64abi_in_eval_args(al_cdr(Ptypes), al_cdr(Args), al_cdr(Flocs), Glocs, Ctx1, M1);
                false ->
                    Rr_1 = xa_cg_f64abi_emit_gpr(Arg, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved, Rr_1),
                    M1_1 = xa_f64abi_emit_store_slot(al_car(Glocs), 0, al_cdr(Rr_1)),
                    xa_cg_f64abi_in_eval_args(al_cdr(Ptypes), al_cdr(Args), Flocs, al_cdr(Glocs), Ctx1_1, M1_1)
            end
    end.

%% Load staged unboxed `f64` call arguments from `rsp`-relative slots into `xmm0..k-1`.
xa_cg_f64abi_load_xmm_list(Flocs, Idx, Mod) ->
    case (Flocs =:= nil orelse Flocs =:= []) of
        true -> Mod;
        false -> xa_cg_f64abi_load_xmm_list(al_cdr(Flocs), (Idx + 1), xa_f64abi_emit_load_xmm(al_car(Flocs), Idx, Mod))
    end.

%% Load staged GPR call arguments from `rsp`-relative slots into System V argument registers.
xa_cg_f64abi_load_gpr_list(Glocs, Idx, Mod) ->
    case (Glocs =:= nil orelse Glocs =:= []) of
        true -> Mod;
        false -> xa_cg_f64abi_load_gpr_list(al_cdr(Glocs), (Idx + 1), xa_f64abi_emit_load_slot(al_car(Glocs), xa_arg_reg(Idx), Mod))
    end.

%% Save live caller XMM registers `xmm0..k-1` into `rsp`-relative spill slots before a nested call.
xa_cg_f64abi_save_xmms(Idx, Slocs, Mod) ->
    case (Slocs =:= nil orelse Slocs =:= []) of
        true -> Mod;
        false -> xa_cg_f64abi_save_xmms((Idx + 1), al_cdr(Slocs), xa_f64abi_emit_store_xmm(al_car(Slocs), Idx, Mod))
    end.

%% Restore caller XMM registers `xmm0..k-1` from `rsp`-relative spill slots after a nested call.
xa_cg_f64abi_rest_xmms(Idx, Slocs, Mod) ->
    case (Slocs =:= nil orelse Slocs =:= []) of
        true -> Mod;
        false -> xa_cg_f64abi_rest_xmms((Idx + 1), al_cdr(Slocs), xa_f64abi_emit_load_xmm(al_car(Slocs), Idx, Mod))
    end.

%% Emit a call (or deferred epilogue tail-jump thunk) to another function's `$f64` unboxed-ABI entry point.
xa_cg_f64abi_call_other(Hname, Args, Dstxmm, Intail, Ctx, Mod) ->
    Frec = xa_sb_get_val(Hname, xa_cmod_xcmfuns(Mod)),
    Flbl = xa_fn_lbl_of(al_car(Frec), Hname, Mod),
    Ptypes = xa_typ_fn_params(Hname, Mod),
    Cts = xa_f64abi_count_parts(Ptypes, 0, 0),
    Ngpr = al_car(Cts),
    Nf64 = al_cdr(Cts),
    Savecnt = case (Intail =:= true) of
        true -> 0;
        false -> Dstxmm
    end,
    Saved = xa_fnctx_xfcslot(Ctx),
    Sa = xa_cg_f64abi_alloc_locs(Savecnt, Ctx, nil),
    Fa = xa_cg_f64abi_alloc_locs(Nf64, al_cdr(Sa), nil),
    Ga = xa_cg_f64abi_alloc_locs(Ngpr, al_cdr(Fa), nil),
    Slocs = al_car(Sa),
    Flocs = al_car(Fa),
    Glocs = al_car(Ga),
    Ctx0 = al_cdr(Ga),
    M0 = xa_cg_f64abi_save_xmms(0, Slocs, Mod),
    Ev = xa_cg_f64abi_in_eval_args(Ptypes, Args, Flocs, Glocs, Ctx0, M0),
    Ctx1 = xa_ctx_restore_car(Saved, Ev),
    M1 = xa_cg_f64abi_load_xmm_list(Flocs, 0, al_cdr(Ev)),
    M2 = xa_cg_f64abi_load_gpr_list(Glocs, 0, M1),
    Dest = (Flbl ++ "$f64"),
    case (Intail =:= true) of
        true ->
            Lp = xa_cmod_label(".Ltc", M2),
            Tlbl = al_car(Lp),
            M3 = xa_emit(al_cdr(Lp), jmp(Tlbl)),
            [xa_f64abi_ctx_add_thunk(Ctx1, Tlbl, Dest) | M3];
        false ->
            M3_1 = xa_emit(M2, call(Dest)),
            _Th1 = case (Dstxmm > 0) of
                true -> xa_emit(M3_1, movsd_xx(Dstxmm, 0));
                false -> M3_1
            end,
            _Th2 = xa_cg_f64abi_rest_xmms(0, Slocs, _Th1),
            [Ctx1 | _Th2]
    end.

%% Evaluate multiple changed self-TCO arguments into temporary `rsp`-relative slots inside a `$f64` ABI function.
xa_cg_f64abi_self_eval_chg(Chg, Tmplocs, Ctx, Mod) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> [Ctx | Mod];
        false ->
            It = al_car(Chg),
            Arg = al_nth(0, It),
            Pname = al_nth(1, It),
            Tsl = al_car(Tmplocs),
            Saved = xa_fnctx_xfcslot(Ctx),
            case (xa_lex_lookup(Pname, xa_fnctx_xfcfix(Ctx)) =:= "f64") of
                true ->
                    Rr = xa_cg_f64abi_emit_f64(Arg, 0, nil, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, Rr),
                    M1 = xa_f64abi_emit_store_xmm(Tsl, 0, al_cdr(Rr)),
                    xa_cg_f64abi_self_eval_chg(al_cdr(Chg), al_cdr(Tmplocs), Ctx1, M1);
                false ->
                    Rr_1 = xa_cg_f64abi_emit_gpr(Arg, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved, Rr_1),
                    M1_1 = xa_f64abi_emit_store_slot(Tsl, 0, al_cdr(Rr_1)),
                    xa_cg_f64abi_self_eval_chg(al_cdr(Chg), al_cdr(Tmplocs), Ctx1_1, M1_1)
            end
    end.

%% Copy evaluated self-TCO temporaries into parameter `rsp`-relative slots inside a `$f64` ABI function.
xa_cg_f64abi_self_copy_chg(Chg, Tmplocs, Ctx, Mod) ->
    case (Chg =:= nil orelse Chg =:= []) of
        true -> Mod;
        false ->
            It = al_car(Chg),
            Pname = al_nth(1, It),
            Loc = al_nth(2, It),
            Tsl = al_car(Tmplocs),
            Psl = al_nth(1, Loc),
            M1 = case (xa_lex_lookup(Pname, xa_fnctx_xfcfix(Ctx)) =:= "f64") of
                true -> xa_f64abi_emit_store_xmm(Psl, 0, xa_f64abi_emit_load_xmm(Tsl, 0, Mod));
                false -> xa_f64abi_emit_store_slot(Psl, 0, xa_f64abi_emit_load_slot(Tsl, 0, Mod))
            end,
            xa_cg_f64abi_self_copy_chg(al_cdr(Chg), al_cdr(Tmplocs), Ctx, M1)
    end.

%% Compile a self-recursive tail call inside a `$f64` ABI function by updating changed `rsp` slots and jumping to the body label.
xa_cg_f64abi_self_tco(Args, Ctx, Mod) ->
    Chg = xa_self_collect_changed(Args, xa_fnctx_xfcparams(Ctx), xa_fnctx_xfcparlocs(Ctx), Ctx, nil),
    case (Chg =:= nil orelse Chg =:= []) of
        true -> [Ctx | xa_emit(Mod, jmp(xa_fnctx_xfcbodylbl(Ctx)))];
        false -> case al_null(al_cdr(Chg)) of
            true -> It = al_car(Chg),
            Arg = al_nth(0, It),
            Pname = al_nth(1, It),
            Psl = al_nth(1, al_nth(2, It)),
            Saved = xa_fnctx_xfcslot(Ctx),
            case (xa_lex_lookup(Pname, xa_fnctx_xfcfix(Ctx)) =:= "f64") of
                true ->
                    Rr = xa_cg_f64abi_emit_f64(Arg, 0, nil, Ctx, Mod),
                    Ctx1 = xa_ctx_restore_car(Saved, Rr),
                    M1 = xa_f64abi_emit_store_xmm(Psl, 0, al_cdr(Rr)),
                    [Ctx1 | xa_emit(M1, jmp(xa_fnctx_xfcbodylbl(Ctx1)))];
                false ->
                    Rr_1 = xa_cg_f64abi_emit_gpr(Arg, Ctx, Mod),
                    Ctx1_1 = xa_ctx_restore_car(Saved, Rr_1),
                    M1_1 = xa_f64abi_emit_store_slot(Psl, 0, al_cdr(Rr_1)),
                    [Ctx1_1 | xa_emit(M1_1, jmp(xa_fnctx_xfcbodylbl(Ctx1_1)))]
            end;
            false -> Nchg = xa_list_len(Chg),
            Saved_1 = xa_fnctx_xfcslot(Ctx),
            Ta = xa_cg_f64abi_alloc_locs(Nchg, Ctx, nil),
            Tmplocs = al_car(Ta),
            Ev = xa_cg_f64abi_self_eval_chg(Chg, Tmplocs, al_cdr(Ta), Mod),
            Ctx1_2 = xa_ctx_restore_car(Saved_1, Ev),
            M1_2 = xa_cg_f64abi_self_copy_chg(Chg, Tmplocs, Ctx1_2, al_cdr(Ev)),
            [Ctx1_2 | xa_emit(M1_2, jmp(xa_fnctx_xfcbodylbl(Ctx1_2)))]
        end
    end.

%% Evaluate parallel `let` RHSs into `rsp`-relative slots (unboxed `f64` or tagged GPR) inside a `$f64` ABI function.
xa_cg_f64abi_bind_let_eval(Bnds, Outerctx, Ctx, Mod, Acc) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [lists:reverse(Acc), Ctx, Mod];
        false ->
            B = al_car(Bnds),
            Vn = al_str(al_car(B)),
            Rhs = al_nth(1, B),
            Sp = xa_ctx_alloc_slot(Ctx),
            Sl = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Evctx = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_slot(xa_fnctx_xfcslot(Ctx1), Outerctx), xa_fnctx_xfcenv(Outerctx)), xa_fnctx_xfcfix(Outerctx)),
            Evctx2 = xa_fnctx_upd(Evctx, ':maxslot', xa_fnctx_xfcmaxslot(Ctx1), ':boxed', nil, ':capt', xa_fnctx_xfccapt(Ctx1), ':mut', nil, ':leaf', nil, ':freeregs', nil, ':inlinedepth', 0),
            case al_truthy(xa_f64abi_rt_is_f64_p(Rhs, Outerctx, Mod)) of
                true ->
                    Rr = xa_cg_f64abi_emit_f64(Rhs, 0, nil, Evctx2, Mod),
                    Ctx2 = xa_f64abi_ctx_merge(Ctx1, al_car(Rr)),
                    M1 = xa_f64abi_emit_store_xmm(Sl, 0, al_cdr(Rr)),
                    xa_cg_f64abi_bind_let_eval(al_cdr(Bnds), Outerctx, Ctx2, M1, [[Vn, [4, Sl, 0], "f64", Rhs] | Acc]);
                false ->
                    Rr_1 = xa_cg_f64abi_emit_gpr(Rhs, Evctx2, Mod),
                    Ctx2_1 = xa_f64abi_ctx_merge(Ctx1, al_car(Rr_1)),
                    M1_1 = xa_f64abi_emit_store_slot(Sl, 0, al_cdr(Rr_1)),
                    Ty = xa_expr_type(Rhs, Outerctx, Mod),
                    xa_cg_f64abi_bind_let_eval(al_cdr(Bnds), Outerctx, Ctx2_1, M1_1, [[Vn, [4, Sl, 0], Ty, Rhs] | Acc])
            end
    end.

%% Install parallel `let` bindings and derived BCE facts into a `$f64` ABI body context.
xa_cg_f64abi_bind_let_apply_loop(Pairs, Allpairs, Origctx, Origfix, Ctx, Mod) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Ctx;
        false ->
            P = al_car(Pairs),
            Vn = al_nth(0, P),
            Loc = al_nth(1, P),
            Ty = al_nth(2, P),
            Rhs = al_nth(3, P),
            Nenv = [[Vn | Loc] | xa_fnctx_xfcenv(Ctx)],
            Nfix0 = [[Vn | Ty] | xa_fnctx_xfcfix(Ctx)],
            Nfix = case al_truthy(xa_bce_name_in_pairs_p(Vn, al_cdr(Pairs))) of
                true -> Nfix0;
                false ->
                    Rhsctx = xa_ctx_with_fix(Origctx, Origfix),
                    Urhs = case al_truthy(xa_uq_wrap_p(Rhs)) of
                        true -> al_nth(1, al_cdr(Rhs));
                        false -> Rhs
                    end,
                    Lv = xa_bce_len_arg(Urhs, Rhsctx, Mod),
                    Shadp = case (Lv =:= nil orelse Lv =:= []) of
                        true -> nil;
                        false -> xa_bce_name_in_pairs_p(Lv, Allpairs)
                    end,
                    xa_bce_add_bnd_chk(Vn, Loc, Rhs, Rhsctx, Nenv, Nfix0, Shadp, Mod)
            end,
            Nctx = xa_ctx_with_fix(xa_ctx_with_env(Ctx, Nenv), Nfix),
            xa_cg_f64abi_bind_let_apply_loop(al_cdr(Pairs), Allpairs, Origctx, Origfix, Nctx, Mod)
    end.

%% Entry point binding evaluated parallel `let` slots into a `$f64` ABI body context.
xa_cg_f64abi_bind_let_apply(Pairs, Origctx, Origfix, Ctx, Mod) ->
    xa_cg_f64abi_bind_let_apply_loop(Pairs, Pairs, Origctx, Origfix, Ctx, Mod).

%% Sequentially evaluate and bind `let*` slots (unboxed `f64` or tagged GPR with BCE facts) inside a `$f64` ABI function.
xa_cg_f64abi_bind_letstar(Bnds, Ctx, Mod) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> [Ctx | Mod];
        false ->
            B = al_car(Bnds),
            Vn = al_str(al_car(B)),
            Rhs = al_nth(1, B),
            Sp = xa_ctx_alloc_slot(Ctx),
            Sl = al_car(Sp),
            Ctx1 = al_cdr(Sp),
            Loc = [4, Sl, 0],
            case al_truthy(xa_f64abi_rt_is_f64_p(Rhs, Ctx, Mod)) of
                true ->
                    Rr = xa_cg_f64abi_emit_f64(Rhs, 0, nil, Ctx1, Mod),
                    Ctx2 = xa_f64abi_ctx_merge_open(Ctx1, al_car(Rr)),
                    M1 = xa_f64abi_emit_store_xmm(Sl, 0, al_cdr(Rr)),
                    Nenv = [[Vn | Loc] | xa_fnctx_xfcenv(Ctx2)],
                    Nfix = [[Vn | "f64"] | xa_fnctx_xfcfix(Ctx2)],
                    Ctx3 = xa_ctx_with_fix(xa_ctx_with_env(Ctx2, Nenv), Nfix),
                    xa_cg_f64abi_bind_letstar(al_cdr(Bnds), Ctx3, M1);
                false ->
                    Rr_1 = xa_cg_f64abi_emit_gpr(Rhs, Ctx1, Mod),
                    Ctx2_1 = xa_f64abi_ctx_merge_open(Ctx1, al_car(Rr_1)),
                    M1_1 = xa_f64abi_emit_store_slot(Sl, 0, al_cdr(Rr_1)),
                    Ty = xa_expr_type(Rhs, Ctx, Mod),
                    Nenv_1 = [[Vn | Loc] | xa_fnctx_xfcenv(Ctx2_1)],
                    Nfix0 = [[Vn | Ty] | xa_fnctx_xfcfix(Ctx2_1)],
                    Nfix_1 = xa_bce_add_bnd(Vn, Loc, Rhs, Ctx, Nenv_1, Nfix0, M1_1),
                    Ctx3_1 = xa_ctx_with_fix(xa_ctx_with_env(Ctx2_1, Nenv_1), Nfix_1),
                    xa_cg_f64abi_bind_letstar(al_cdr(Bnds), Ctx3_1, M1_1)
            end
    end.

%% Compile an expression sequence whose final expression yields an unboxed `f64` in `dstxmm`.
xa_cg_f64abi_emit_f64_seq(Forms, Dstxmm, Intail, Ctx, Mod) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Ctx | Mod];
        false -> case al_null(al_cdr(Forms)) of
            true -> xa_cg_f64abi_emit_f64(al_car(Forms), Dstxmm, Intail, Ctx, Mod);
            false -> Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_emit_gpr(al_car(Forms), Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            xa_cg_f64abi_emit_f64_seq(al_cdr(Forms), Dstxmm, Intail, Ctx1, al_cdr(R1))
        end
    end.

%% Compile a `cond` returning an unboxed `f64` inside a `$f64` ABI function.
xa_cg_f64abi_emit_f64_cond(Cls, Dstxmm, Intail, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Ctx | Mod];
        false ->
            Savedfix = xa_fnctx_xfcfix(Ctx),
            Lp = xa_cmod_label(".Lfc", Mod),
            Ldone = al_car(Lp),
            Rr = xa_cg_f64abi_emit_f64_cond_loop(Cls, Ldone, Dstxmm, Intail, Ctx, al_cdr(Lp)),
            Ctxf = xa_ctx_with_fix(al_car(Rr), Savedfix),
            case (Intail =:= true) of
                true -> [Ctxf | al_cdr(Rr)];
                false -> [Ctxf | xa_emit(al_cdr(Rr), label(Ldone))]
            end
    end.

%% Emit sequential branches for an unboxed `f64`-returning `cond` with flow-sensitive true/false narrowing.
xa_cg_f64abi_emit_f64_cond_loop(Cls, Ldone, Dstxmm, Intail, Ctx, Mod) ->
    Cl = al_car(Cls),
    Tst = al_car(Cl),
    Body = al_cdr(Cl),
    case ((Tst =:= true) andalso al_null(xa_lex_lookup("t", xa_fnctx_xfcenv(Ctx)))) of
        true -> xa_cg_f64abi_emit_f64_seq(Body, Dstxmm, Intail, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Np = xa_cmod_label(".Lfn", Mod),
            Lnxt = al_car(Np),
            Rtst = xa_cg_f64abi_branch(Tst, nil, Lnxt, Ctx, al_cdr(Np)),
            Ctx1 = xa_ctx_restore_car(Saved, Rtst),
            CtxThn = xa_narrow_ctx_for_test(Tst, Ctx1, al_cdr(Rtst)),
            Rb = xa_cg_f64abi_emit_f64_seq(Body, Dstxmm, Intail, CtxThn, al_cdr(Rtst)),
            Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rb), xa_fnctx_xfcfix(Ctx1)),
            M1 = case (Intail =:= true) of
                true -> al_cdr(Rb);
                false -> xa_emit(al_cdr(Rb), jmp(Ldone))
            end,
            M2 = xa_emit(M1, label(Lnxt)),
            CtxEls = xa_narrow_ctx_for_false(Tst, Ctx2, M2),
            xa_cg_f64abi_emit_f64_cond_loop(al_cdr(Cls), Ldone, Dstxmm, Intail, CtxEls, M2)
    end.

%% Emit an unboxed `f64-vec-ref` directly into `dstxmm` inside a `$f64` ABI function with BCE bounds-check elision.
xa_cg_f64abi_vecref(V, I, Dstxmm, Ctx, Mod) ->
    Inb = xa_bce_inbounds_p(V, I, Ctx, Mod),
    case (is_number(I) andalso (I >= 0) andalso (I =< 268435455)) of
        true ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_emit_gpr(V, Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            [Ctx1 | xa_emit(case al_truthy(Inb) of
    true -> al_cdr(R1);
    false -> xa_emit(xa_emit(al_cdr(R1), mov_rm(1, 0, 3)), cmp_ri(1, I), jcc("be", "rt_prim_oob"))
end, mov_rm(0, 0, (11 + (I * 8))), movq_xr(Dstxmm, 0))];
        false ->
            Pr = xa_f64abi_pair_args(V, I, Ctx, Mod),
            M3 = case al_truthy(Inb) of
                true -> al_cdr(Pr);
                false ->
                    M1 = xa_emit(al_cdr(Pr), mov_rm(1, 7, 3), shl_ri(1, 3)),
                    Lp = xa_cmod_label(".Lfvp", M1),
                    Lpos = al_car(Lp),
                    xa_emit(xa_emit(al_cdr(Lp), cmp_ri(6, 0)), jcc("ge", Lpos), add_rr(6, 1), label(Lpos), cmp_rr(6, 1), jcc("ae", "rt_prim_oob"))
            end,
            M4 = xa_emit(M3, lea_rm(2, 7, 11)),
            M5 = xa_emit(M4, add_rr(2, 6)),
            M6 = xa_emit(M5, mov_rm(0, 2, 0)),
            [al_car(Pr) | xa_emit(M6, movq_xr(Dstxmm, 0))]
    end.

%% Emit unboxed `f64` compound forms (`if`/`cond`/`let`/`let*`/struct getters/self-TCO/`$f64` calls/SSE2 arithmetic) into `dstxmm`.
xa_cg_f64abi_emit_f64_op(Expr, Dstxmm, Intail, Ctx, Mod) ->
    Hn = al_str(al_car(Expr)),
    Args = al_cdr(Expr),
    Argc = xa_list_len(Args),
    case (Hn =:= "if") of
        true -> Saved = xa_fnctx_xfcslot(Ctx),
        Savedfix = xa_fnctx_xfcfix(Ctx),
        Lepair = xa_cmod_label(".Lfe", Mod),
        Lels = al_car(Lepair),
        Rtst = xa_cg_f64abi_branch(al_car(Args), nil, Lels, Ctx, al_cdr(Lepair)),
        Ctx1 = xa_ctx_restore_car(Saved, Rtst),
        CtxThn = xa_narrow_ctx_for_test(al_car(Args), Ctx1, al_cdr(Rtst)),
        Rthn = xa_cg_f64abi_emit_f64(al_nth(1, Args), Dstxmm, Intail, CtxThn, al_cdr(Rtst)),
        Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rthn), Savedfix),
        CtxEls = xa_narrow_ctx_for_false(al_car(Args), Ctx2, al_cdr(Rthn)),
        case (Intail =:= true) of
            true ->
                M1 = xa_emit(al_cdr(Rthn), label(Lels)),
                Rels = xa_cg_f64abi_emit_f64(al_nth(2, Args), Dstxmm, true, CtxEls, M1),
                [xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rels), Savedfix) | al_cdr(Rels)];
            false ->
                Ldpair = xa_cmod_label(".Lfd", al_cdr(Rthn)),
                Ldone = al_car(Ldpair),
                M1_1 = xa_emit(al_cdr(Ldpair), jmp(Ldone)),
                M2 = xa_emit(M1_1, label(Lels)),
                Rels_1 = xa_cg_f64abi_emit_f64(al_nth(2, Args), Dstxmm, nil, CtxEls, M2),
                Ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rels_1), Savedfix),
                [Ctx3 | xa_emit(al_cdr(Rels_1), label(Ldone))]
        end;
        false -> case (Hn =:= "progn") of
            true -> xa_cg_f64abi_emit_f64_seq(Args, Dstxmm, Intail, Ctx, Mod);
            false -> case (Hn =:= "cond") of
                true -> xa_cg_f64abi_emit_f64_cond(Args, Dstxmm, Intail, Ctx, Mod);
                false -> case (Hn =:= "let") of
                    true -> Savedenv = xa_fnctx_xfcenv(Ctx),
                    Savedslot = xa_fnctx_xfcslot(Ctx),
                    Savedfix_1 = xa_fnctx_xfcfix(Ctx),
                    Ev = xa_cg_f64abi_bind_let_eval(al_car(Args), Ctx, Ctx, Mod, nil),
                    Ctx1_1 = xa_cg_f64abi_bind_let_apply(al_nth(0, Ev), Ctx, Savedfix_1, al_nth(1, Ev), al_nth(2, Ev)),
                    Rb = xa_cg_f64abi_emit_f64_seq(al_cdr(Args), Dstxmm, Intail, Ctx1_1, al_nth(2, Ev)),
                    Ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(Savedslot, Rb), Savedenv), Savedfix_1),
                    [Ctxf | al_cdr(Rb)];
                    false -> case (Hn =:= "let*") of
                        true -> Savedenv_1 = xa_fnctx_xfcenv(Ctx),
                        Savedslot_1 = xa_fnctx_xfcslot(Ctx),
                        Savedfix_2 = xa_fnctx_xfcfix(Ctx),
                        Bd = xa_cg_f64abi_bind_letstar(al_car(Args), Ctx, Mod),
                        Rb_1 = xa_cg_f64abi_emit_f64_seq(al_cdr(Args), Dstxmm, Intail, al_car(Bd), al_cdr(Bd)),
                        Ctxf_1 = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(Savedslot_1, Rb_1), Savedenv_1), Savedfix_2),
                        [Ctxf_1 | al_cdr(Rb_1)];
                        false -> case (al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) andalso al_truthy(xa_sb_has_p(Hn, xa_cmod_xcmfuns(Mod)))) of
                            true -> AccCi = xa_f64_struct_acc_idx(Hn, Args, Ctx, Mod),
                            case (is_list(AccCi) andalso AccCi =/= []) of
                                true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                                R1 = xa_cg_f64abi_emit_gpr(al_car(Args), Ctx, Mod),
                                Ctx1_2 = xa_ctx_restore_car(Saved_1, R1),
                                M1_2 = xa_emit(al_cdr(R1), movsd_xm(Dstxmm, 0, (11 + ((al_cdr(AccCi) - 1) * 8)))),
                                [Ctx1_2 | xa_f64abi_finish_ret(Intail, Ctx1_2, M1_2)];
                                false -> case ((Intail =:= true) andalso (Hn =:= xa_fnctx_xfcfn(Ctx))) of
                                    true -> xa_cg_f64abi_self_tco(Args, Ctx, Mod);
                                    false -> Cr = xa_cg_f64abi_call_other(Hn, Args, Dstxmm, Intail, Ctx, Mod),
                                    [al_car(Cr) | al_cdr(Cr)]
                                end
                            end;
                            false -> case (Hn =:= "__xa_raw_f64_ref") of
                                true -> Saved_2 = xa_fnctx_xfcslot(Ctx),
                                R1_1 = xa_cg_f64abi_emit_gpr(al_car(Args), Ctx, Mod),
                                Ctx1_3 = xa_ctx_restore_car(Saved_2, R1_1),
                                M1_3 = xa_emit(al_cdr(R1_1), movsd_xm(Dstxmm, 0, (11 + ((al_nth(1, Args) - 1) * 8)))),
                                [Ctx1_3 | xa_f64abi_finish_ret(Intail, Ctx1_3, M1_3)];
                                false -> case ((Hn =:= "f64-vec-ref") orelse (Hn =:= "at")) of
                                    true -> Vr = xa_cg_f64abi_vecref(al_car(Args), al_nth(1, Args), Dstxmm, Ctx, Mod),
                                    [al_car(Vr) | xa_f64abi_finish_ret(Intail, al_car(Vr), al_cdr(Vr))];
                                    false -> case (Hn =:= "f64") of
                                        true -> A0 = al_car(Args),
                                        case al_truthy(xa_f64abi_rt_is_f64_p(A0, Ctx, Mod)) of
                                            true -> xa_cg_f64abi_emit_f64(A0, Dstxmm, Intail, Ctx, Mod);
                                            false -> case (is_number(A0) andalso al_truthy(xa_fixnum_fits(A0))) of
                                                true -> M1_4 = xa_emit(Mod, mov_ri(0, A0), cvtsi2sd_xr(Dstxmm, 0)),
                                                [Ctx | xa_f64abi_finish_ret(Intail, Ctx, M1_4)];
                                                false -> Saved_3 = xa_fnctx_xfcslot(Ctx),
                                                R1_2 = xa_cg_f64abi_emit_gpr(A0, Ctx, Mod),
                                                Ctx1_4 = xa_ctx_restore_car(Saved_3, R1_2),
                                                [Ctx1_4 | xa_emit(xa_emit(al_cdr(R1_2), sar_ri(0, 3)), cvtsi2sd_xr(Dstxmm, 0), xa_f64abi_finish_ret(Intail, Ctx1_4))]
                                            end
                                        end;
                                        false -> case (Hn =:= "f64sqrt") of
                                            true -> Saved_4 = xa_fnctx_xfcslot(Ctx),
                                            R1_3 = xa_cg_f64abi_emit_f64(al_car(Args), Dstxmm, nil, Ctx, Mod),
                                            Ctx1_5 = xa_ctx_restore_car(Saved_4, R1_3),
                                            M1_5 = xa_emit(al_cdr(R1_3), sqrtsd_xx(Dstxmm, Dstxmm)),
                                            [Ctx1_5 | xa_f64abi_finish_ret(Intail, Ctx1_5, M1_5)];
                                            false -> case ((Argc >= 3) andalso ((Hn =:= "+") orelse (Hn =:= "*"))) of
                                                true -> xa_cg_f64abi_emit_f64(xa_f64_left_fold(case (Hn =:= "+") of
    true -> 'f64+';
    false -> 'f64*'
end, al_car(Args), al_cdr(Args)), Dstxmm, Intail, Ctx, Mod);
                                                false -> Sseop = case ((Hn =:= "f64+") orelse (Hn =:= "+")) of
                                                    true -> 86;
                                                    false -> case ((Hn =:= "f64-") orelse (Hn =:= "-")) of
                                                        true -> 87;
                                                        false -> case ((Hn =:= "f64*") orelse (Hn =:= "*")) of
                                                            true -> 88;
                                                            false -> 89
                                                        end
                                                    end
                                                end,
                                                Lhs = al_car(Args),
                                                Rhs = al_nth(1, Args),
                                                Saved_5 = xa_fnctx_xfcslot(Ctx),
                                                case ((Dstxmm >= 7) orelse al_truthy(xa_f64abi_has_call_loop([Rhs], Ctx, Mod))) of
                                                    true ->
                                                        Sa = xa_cg_f64abi_alloc_locs(Dstxmm, Ctx, nil),
                                                        Slocs = al_car(Sa),
                                                        Sp = xa_ctx_alloc_slot(al_cdr(Sa)),
                                                        Tmp = al_car(Sp),
                                                        M0 = xa_cg_f64abi_save_xmms(0, Slocs, Mod),
                                                        R1_4 = xa_cg_f64abi_emit_f64(Lhs, 0, nil, al_cdr(Sp), M0),
                                                        Ctx1_6 = xa_ctx_restore_car(xa_fnctx_xfcslot(al_cdr(Sp)), R1_4),
                                                        M1_6 = xa_f64abi_emit_store_xmm(Tmp, 0, al_cdr(R1_4)),
                                                        R2 = xa_cg_f64abi_emit_f64(Rhs, 0, nil, Ctx1_6, M1_6),
                                                        Ctx2_1 = xa_ctx_restore_car(Saved_5, R2),
                                                        M2_1 = xa_emit(al_cdr(R2), movsd_xx(1, 0)),
                                                        M3 = xa_f64abi_emit_load_xmm(Tmp, 0, M2_1),
                                                        M4 = xa_cmod_emit([Sseop, 0, 1], M3),
                                                        _Th1 = case (Dstxmm =:= 0) of
                                                            true -> M4;
                                                            false -> xa_emit(M4, movsd_xx(Dstxmm, 0))
                                                        end,
                                                        _Th2 = xa_cg_f64abi_rest_xmms(0, Slocs, _Th1),
                                                        _Th3 = xa_f64abi_finish_ret(Intail, Ctx2_1, _Th2),
                                                        [Ctx2_1 | _Th3];
                                                    false ->
                                                        R1_5 = xa_cg_f64abi_emit_f64(Lhs, Dstxmm, nil, Ctx, Mod),
                                                        Ctx1_7 = xa_ctx_restore_car(Saved_5, R1_5),
                                                        R2_1 = xa_cg_f64abi_emit_f64(Rhs, (Dstxmm + 1), nil, Ctx1_7, al_cdr(R1_5)),
                                                        Ctx2_2 = xa_ctx_restore_car(Saved_5, R2_1),
                                                        M1_7 = xa_cmod_emit([Sseop, Dstxmm, (Dstxmm + 1)], al_cdr(R2_1)),
                                                        [Ctx2_2 | xa_f64abi_finish_ret(Intail, Ctx2_2, M1_7)]
                                                end
                                            end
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

%% Entry point compiling an unboxed `f64` expression into `dstxmm` inside a `$f64` ABI function.
xa_cg_f64abi_emit_f64(Expr, Dstxmm, Intail, Ctx, Mod) ->
    case is_atom(Expr) of
        true ->
            Loc = xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)),
            M1 = xa_f64abi_emit_load_xmm(al_nth(1, Loc), Dstxmm, Mod),
            [Ctx | xa_f64abi_finish_ret(Intail, Ctx, M1)];
        false -> xa_cg_f64abi_emit_f64_op(Expr, Dstxmm, Intail, Ctx, Mod)
    end.

%% Short-circuit `(and ...)` in branch context inside a `$f64` ABI function.
xa_cg_f64abi_branch_and(Args, Wt, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | case al_truthy(Wt) of
    true -> xa_emit(Mod, jmp(Lbl));
    false -> Mod
end];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_f64abi_branch(al_car(Args), Wt, Lbl, Ctx, Mod);
            false -> Savedfix = xa_fnctx_xfcfix(Ctx),
            case (Wt =:= nil orelse Wt =:= []) of
                true ->
                    R1 = xa_cg_f64abi_branch_and_false(Args, Lbl, Ctx, Mod),
                    [xa_ctx_with_fix(al_car(R1), Savedfix) | al_cdr(R1)];
                false ->
                    Lp = xa_cmod_label(".Lfs", Mod),
                    Lskip = al_car(Lp),
                    R1_1 = xa_cg_f64abi_branch_and_true(Args, Lbl, Lskip, Ctx, al_cdr(Lp)),
                    [xa_ctx_with_fix(al_car(R1_1), Savedfix) | xa_emit(al_cdr(R1_1), label(Lskip))]
            end
        end
    end.

%% Emit jump-on-false short-circuit tests for `(and ...)` inside a `$f64` ABI function.
xa_cg_f64abi_branch_and_false(Args, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_branch(al_car(Args), nil, Lbl, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_test(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_f64abi_branch_and_false(al_cdr(Args), Lbl, Ctx1, al_cdr(R1))
    end.

%% Emit jump-on-true short-circuit tests for `(and ...)` inside a `$f64` ABI function.
xa_cg_f64abi_branch_and_true(Args, Lbl, Lskip, Ctx, Mod) ->
    case al_null(al_cdr(Args)) of
        true -> xa_cg_f64abi_branch(al_car(Args), true, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_branch(al_car(Args), nil, Lskip, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_test(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_f64abi_branch_and_true(al_cdr(Args), Lbl, Lskip, Ctx1, al_cdr(R1))
    end.

%% Short-circuit `(or ...)` in branch context inside a `$f64` ABI function.
xa_cg_f64abi_branch_or(Args, Wt, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | case al_truthy(Wt) of
    true -> Mod;
    false -> xa_emit(Mod, jmp(Lbl))
end];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_f64abi_branch(al_car(Args), Wt, Lbl, Ctx, Mod);
            false -> Savedfix = xa_fnctx_xfcfix(Ctx),
            case al_truthy(Wt) of
                true ->
                    R1 = xa_cg_f64abi_branch_or_true(Args, Lbl, Ctx, Mod),
                    [xa_ctx_with_fix(al_car(R1), Savedfix) | al_cdr(R1)];
                false ->
                    Lp = xa_cmod_label(".Lfs", Mod),
                    Lskip = al_car(Lp),
                    R1_1 = xa_cg_f64abi_branch_or_false(Args, Lbl, Lskip, Ctx, al_cdr(Lp)),
                    [xa_ctx_with_fix(al_car(R1_1), Savedfix) | xa_emit(al_cdr(R1_1), label(Lskip))]
            end
        end
    end.

%% Emit jump-on-true short-circuit tests for `(or ...)` inside a `$f64` ABI function.
xa_cg_f64abi_branch_or_true(Args, Lbl, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | Mod];
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_branch(al_car(Args), true, Lbl, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_false(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_f64abi_branch_or_true(al_cdr(Args), Lbl, Ctx1, al_cdr(R1))
    end.

%% Emit jump-on-false short-circuit tests for `(or ...)` inside a `$f64` ABI function.
xa_cg_f64abi_branch_or_false(Args, Lbl, Lskip, Ctx, Mod) ->
    case al_null(al_cdr(Args)) of
        true -> xa_cg_f64abi_branch(al_car(Args), nil, Lbl, Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_branch(al_car(Args), true, Lskip, Ctx, Mod),
            Ctx1 = xa_narrow_ctx_for_false(al_car(Args), xa_ctx_restore_car(Saved, R1), al_cdr(R1)),
            xa_cg_f64abi_branch_or_false(al_cdr(Args), Lbl, Lskip, Ctx1, al_cdr(R1))
    end.

%% Emit unboxed `ucomisd` comparison branches (preserving NaN semantics) inside a `$f64` ABI function.
xa_cg_f64abi_branch_f64cmp(Hn, E1, E2, Wt, Lbl, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    R1 = xa_cg_f64abi_emit_f64(E1, 0, nil, Ctx, Mod),
    Ctx1 = xa_ctx_restore_car(Saved, R1),
    Sp = xa_ctx_alloc_slot(Ctx1),
    Sl = al_car(Sp),
    M1 = xa_f64abi_emit_store_xmm(Sl, 0, al_cdr(R1)),
    R2 = xa_cg_f64abi_emit_f64(E2, 0, nil, al_cdr(Sp), M1),
    Ctx2 = xa_ctx_restore_car(Saved, R2),
    M2 = xa_emit(al_cdr(R2), movsd_xx(1, 0)),
    M3 = xa_f64abi_emit_load_xmm(Sl, 0, M2),
    case ((Hn =:= "f64<") orelse (Hn =:= "<")) of
        true -> case al_truthy(Wt) of
            true -> [Ctx2 | xa_emit(M3, ucomisd_xx(1, 0), jcc("a", Lbl))];
            false -> [Ctx2 | xa_emit(M3, ucomisd_xx(1, 0), jcc("be", Lbl))]
        end;
        false -> case ((Hn =:= "f64<=") orelse (Hn =:= "<=")) of
            true -> case al_truthy(Wt) of
                true -> [Ctx2 | xa_emit(M3, ucomisd_xx(1, 0), jcc("ae", Lbl))];
                false -> [Ctx2 | xa_emit(M3, ucomisd_xx(1, 0), jcc("b", Lbl))]
            end;
            false -> case ((Hn =:= "f64>") orelse (Hn =:= ">")) of
                true -> case al_truthy(Wt) of
                    true -> [Ctx2 | xa_emit(M3, ucomisd_xx(0, 1), jcc("a", Lbl))];
                    false -> [Ctx2 | xa_emit(M3, ucomisd_xx(0, 1), jcc("be", Lbl))]
                end;
                false -> case ((Hn =:= "f64>=") orelse (Hn =:= ">=")) of
                    true -> case al_truthy(Wt) of
                        true -> [Ctx2 | xa_emit(M3, ucomisd_xx(0, 1), jcc("ae", Lbl))];
                        false -> [Ctx2 | xa_emit(M3, ucomisd_xx(0, 1), jcc("b", Lbl))]
                    end;
                    false -> case al_truthy(Wt) of
                        true -> Lp = xa_cmod_label(".Lfbf", M3),
                        Lfail = al_car(Lp),
                        [Ctx2 | xa_emit(xa_emit(al_cdr(Lp), ucomisd_xx(0, 1)), jcc("b", Lfail), jcc("e", Lbl), label(Lfail))];
                        false -> [Ctx2 | xa_emit(M3, ucomisd_xx(0, 1), jcc("b", Lbl), jcc("ne", Lbl))]
                    end
                end
            end
        end
    end.

%% Fused conditional-branch codegen inside a `$f64` ABI function handling `and`/`or`/`not`, `f64` and fixnum comparisons, and GPR tests.
xa_cg_f64abi_branch(Expr, Wt, Lbl, Ctx, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> [Ctx | case al_truthy(Wt) of
    true -> Mod;
    false -> xa_emit(Mod, jmp(Lbl))
end];
        false -> case (is_number(Expr) orelse (Expr =:= true)) of
            true -> [Ctx | case al_truthy(Wt) of
    true -> xa_emit(Mod, jmp(Lbl));
    false -> Mod
end];
            false -> case (is_atom(Expr) andalso al_null(xa_lex_lookup(al_str(Expr), xa_fnctx_xfcenv(Ctx)))) of
                true -> IsT = (al_str(Expr) =:= "t"),
                [Ctx | case (IsT =:= Wt) of
    true -> xa_emit(Mod, jmp(Lbl));
    false -> Mod
end];
                false -> case ((is_list(Expr) andalso Expr =/= []) andalso is_atom(al_car(Expr))) of
                    true -> Hn = al_str(al_car(Expr)),
                    Args = al_cdr(Expr),
                    Argc = xa_list_len(Args),
                    case (Hn =:= "and") of
                        true -> xa_cg_f64abi_branch_and(Args, Wt, Lbl, Ctx, Mod);
                        false -> case (Hn =:= "or") of
                            true -> xa_cg_f64abi_branch_or(Args, Wt, Lbl, Ctx, Mod);
                            false -> case ((Argc =:= 1) andalso ((Hn =:= "not") orelse (Hn =:= "null"))) of
                                true -> xa_cg_f64abi_branch(al_car(Args), (Wt =:= nil orelse Wt =:= []), Lbl, Ctx, Mod);
                                false -> case ((Argc =:= 2) andalso ((Hn =:= "f64<") orelse (Hn =:= "f64<=") orelse (Hn =:= "f64>") orelse (Hn =:= "f64>=") orelse (Hn =:= "f64=") orelse (((Hn =:= "<") orelse (Hn =:= ">") orelse (Hn =:= "=")) andalso al_truthy(xa_f64abi_rt_is_f64_p(al_car(Args), Ctx, Mod)) andalso al_truthy(xa_f64abi_rt_is_f64_p(al_nth(1, Args), Ctx, Mod))))) of
                                    true -> xa_cg_f64abi_branch_f64cmp(Hn, al_car(Args), al_nth(1, Args), Wt, Lbl, Ctx, Mod);
                                    false -> case ((Argc =:= 2) andalso ((Hn =:= "fx<") orelse (Hn =:= "<") orelse (Hn =:= "fx<=") orelse (Hn =:= "<=") orelse (Hn =:= "fx>") orelse (Hn =:= ">") orelse (Hn =:= "fx>=") orelse (Hn =:= ">=") orelse (Hn =:= "fx=") orelse (Hn =:= "="))) of
                                        true -> Cc = case ((Hn =:= "fx<") orelse (Hn =:= "<")) of
                                            true -> "l";
                                            false -> case ((Hn =:= "fx<=") orelse (Hn =:= "<=")) of
                                                true -> "le";
                                                false -> case ((Hn =:= "fx>") orelse (Hn =:= ">")) of
                                                    true -> "g";
                                                    false -> case ((Hn =:= "fx>=") orelse (Hn =:= ">=")) of
                                                        true -> "ge";
                                                        false -> "e"
                                                    end
                                                end
                                            end
                                        end,
                                        Jcc = xa_pick_cc(Cc, Wt),
                                        E1 = al_car(Args),
                                        E2 = al_nth(1, Args),
                                        case (al_truthy(xa_small_fix_imm_p(E2)) andalso al_truthy(xa_expr_fixnum_p(E1, Ctx, Mod))) of
                                            true ->
                                                Saved = xa_fnctx_xfcslot(Ctx),
                                                R1 = xa_cg_f64abi_emit_gpr(E1, Ctx, Mod),
                                                Ctx1 = xa_ctx_restore_car(Saved, R1),
                                                M1 = xa_emit(al_cdr(R1), cmp_ri(0, (E2 * 8))),
                                                [Ctx1 | xa_emit(M1, Jcc(Jcc, Lbl))];
                                            false ->
                                                Isf1 = xa_expr_fixnum_p(E1, Ctx, Mod),
                                                Isf2 = xa_expr_fixnum_p(E2, Ctx, Mod),
                                                Pr = xa_f64abi_pair_args(E1, E2, Ctx, Mod),
                                                M0 = xa_cg_chk_fix2(Isf1, Isf2, al_cdr(Pr)),
                                                M1_1 = xa_emit(M0, cmp_rr(7, 6)),
                                                [al_car(Pr) | xa_emit(M1_1, Jcc(Jcc, Lbl))]
                                        end;
                                        false -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                                        R1_1 = xa_cg_f64abi_emit_gpr(Expr, Ctx, Mod),
                                        Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                                        M1_2 = xa_emit(al_cdr(R1_1), cmp_ri(0, 7)),
                                        [Ctx1_1 | xa_emit(M1_2, jcc(xa_pick_cc("ne", Wt), Lbl))]
                                    end
                                end
                            end
                        end
                    end;
                    false -> Saved_2 = xa_fnctx_xfcslot(Ctx),
                    R1_2 = xa_cg_f64abi_emit_gpr(Expr, Ctx, Mod),
                    Ctx1_2 = xa_ctx_restore_car(Saved_2, R1_2),
                    M1_3 = xa_emit(al_cdr(R1_2), cmp_ri(0, 7)),
                    [Ctx1_2 | xa_emit(M1_3, jcc(xa_pick_cc("ne", Wt), Lbl))]
                end
            end
        end
    end.

%% Compile an expression sequence yielding a tagged GPR value in rax inside a `$f64` ABI function.
xa_cg_f64abi_emit_gpr_seq(Forms, Ctx, Mod) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Ctx | xa_emit(Mod, mov_ri(0, 7))];
        false -> case al_null(al_cdr(Forms)) of
            true -> xa_cg_f64abi_emit_gpr(al_car(Forms), Ctx, Mod);
            false -> Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_emit_gpr(al_car(Forms), Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            xa_cg_f64abi_emit_gpr_seq(al_cdr(Forms), Ctx1, al_cdr(R1))
        end
    end.

%% Compile value-producing short-circuiting `and`/`or` yielding a tagged GPR value inside a `$f64` ABI function.
xa_cg_f64abi_emit_andor(Isand, Args, Ctx, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Ctx | case al_truthy(Isand) of
    true -> xa_emit(Mod, mov_rrip(0, "rt_val_t"));
    false -> xa_emit(Mod, mov_ri(0, 7))
end];
        false -> case al_null(al_cdr(Args)) of
            true -> xa_cg_f64abi_emit_gpr(al_car(Args), Ctx, Mod);
            false -> Savedfix = xa_fnctx_xfcfix(Ctx),
            Lp = xa_cmod_label(".Lfao", Mod),
            Ldone = al_car(Lp),
            Rr = xa_cg_f64abi_emit_andor_loop(Isand, Args, Ldone, Ctx, al_cdr(Lp)),
            Ctxf = xa_ctx_with_fix(al_car(Rr), Savedfix),
            [Ctxf | xa_emit(al_cdr(Rr), label(Ldone))]
        end
    end.

%% Emit short-circuit steps with true/false flow narrowing for GPR `and`/`or` inside a `$f64` ABI function.
xa_cg_f64abi_emit_andor_loop(Isand, Args, Ldone, Ctx, Mod) ->
    case al_null(al_cdr(Args)) of
        true -> xa_cg_f64abi_emit_gpr(al_car(Args), Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_emit_gpr(al_car(Args), Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            M1 = xa_emit(al_cdr(R1), cmp_ri(0, 7)),
            M2 = xa_emit(M1, jcc(case al_truthy(Isand) of
    true -> "e";
    false -> "ne"
end, Ldone)),
            Ctx2 = case al_truthy(Isand) of
                true -> xa_narrow_ctx_for_test(al_car(Args), Ctx1, M2);
                false -> xa_narrow_ctx_for_false(al_car(Args), Ctx1, M2)
            end,
            xa_cg_f64abi_emit_andor_loop(Isand, al_cdr(Args), Ldone, Ctx2, M2)
    end.

%% Compile a tagged GPR-returning `cond` inside a `$f64` ABI function.
xa_cg_f64abi_emit_gpr_cond(Cls, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Ctx | xa_emit(Mod, mov_ri(0, 7))];
        false ->
            Savedfix = xa_fnctx_xfcfix(Ctx),
            Lp = xa_cmod_label(".Lfcg", Mod),
            Ldone = al_car(Lp),
            Rr = xa_cg_f64abi_emit_gpr_cond_loop(Cls, Ldone, Ctx, al_cdr(Lp)),
            [xa_ctx_with_fix(al_car(Rr), Savedfix) | xa_emit(al_cdr(Rr), label(Ldone))]
    end.

%% Emit clauses of a GPR-returning `cond` with branch fusion and flow narrowing inside a `$f64` ABI function.
xa_cg_f64abi_emit_gpr_cond_loop(Cls, Ldone, Ctx, Mod) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> [Ctx | xa_emit(Mod, mov_ri(0, 7))];
        false ->
            Cl = al_car(Cls),
            Tst = al_car(Cl),
            Body = al_cdr(Cl),
            case ((Tst =:= true) andalso al_null(xa_lex_lookup("t", xa_fnctx_xfcenv(Ctx)))) of
                true -> xa_cg_f64abi_emit_gpr_seq(Body, Ctx, Mod);
                false ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    Np = xa_cmod_label(".Lfcn", Mod),
                    Lnxt = al_car(Np),
                    Rtst = xa_cg_f64abi_branch(Tst, nil, Lnxt, Ctx, al_cdr(Np)),
                    Ctx1 = xa_ctx_restore_car(Saved, Rtst),
                    CtxThn = xa_narrow_ctx_for_test(Tst, Ctx1, al_cdr(Rtst)),
                    Rb = xa_cg_f64abi_emit_gpr_seq(Body, CtxThn, al_cdr(Rtst)),
                    Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rb), xa_fnctx_xfcfix(Ctx1)),
                    M1 = xa_emit(al_cdr(Rb), jmp(Ldone)),
                    M2 = xa_emit(M1, label(Lnxt)),
                    CtxEls = xa_narrow_ctx_for_false(Tst, Ctx2, M2),
                    xa_cg_f64abi_emit_gpr_cond_loop(al_cdr(Cls), Ldone, CtxEls, M2)
            end
    end.

%% Emit inline `u8-vec-ref`/`i32-vec-ref`/`vec-ref` inside a `$f64` ABI function using `rsp`-relative spills and BCE.
xa_cg_f64abi_gpr_pvecref(Ty, Sub, Isbytes, Isi32, Slowlbl, Args, Ctx, Mod) ->
    Vexpr = al_car(Args),
    Iexpr = al_nth(1, Args),
    Ispv = (xa_expr_type(Vexpr, Ctx, Mod) =:= Ty),
    Ifix = xa_expr_fixnum_p(Iexpr, Ctx, Mod),
    Inb = xa_bce_inbounds_p(Vexpr, Iexpr, Ctx, Mod),
    Pr = xa_f64abi_pair_args(Vexpr, Iexpr, Ctx, Mod),
    Ctx1 = al_car(Pr),
    case (al_truthy(Ispv) andalso al_truthy(Ifix) andalso al_truthy(Inb)) of
        true ->
            case al_truthy(Isbytes) of
                true ->
                    [Ctx1 | xa_emit(xa_emit(al_cdr(Pr), mov_rr(1, 6)), sar_ri(1, 3), lea_rm(2, 7, 11), xa_cmod_emit([case al_truthy(Isi32) of
    true -> 120;
    false -> 40
end, 0, 2, 1]), shl_ri(0, 3))];
                false -> [Ctx1 | xa_emit(xa_emit(al_cdr(Pr), lea_rm(2, 7, 11)), add_rr(2, 6), mov_rm(0, 2, 0))]
            end;
        false ->
            Lp1 = xa_cmod_label(".Ls", al_cdr(Pr)),
            Lslow = al_car(Lp1),
            Lp2 = xa_cmod_label(".Ld", al_cdr(Lp1)),
            Ldone = al_car(Lp2),
            M7 = xa_cg_pvec_tag5_chk(Ispv, Sub, 7, Lslow, al_cdr(Lp2)),
            M8 = xa_cg_vecref_idx_tag(Ifix, Lslow, M7),
            case al_truthy(Isbytes) of
                true ->
                    M9 = xa_emit(M8, mov_rr(1, 6)),
                    M10 = xa_emit(M9, sar_ri(1, 3)),
                    [Ctx1 | xa_emit(case al_truthy(Inb) of
    true -> M10;
    false -> xa_emit(M10, mov_rm(2, 7, 3), cmp_rr(1, 2), jcc("ae", Lslow))
end, lea_rm(2, 7, 11), xa_cmod_emit([case al_truthy(Isi32) of
    true -> 120;
    false -> 40
end, 0, 2, 1]), shl_ri(0, 3), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone]))];
                false ->
                    [Ctx1 | xa_emit(case al_truthy(Inb) of
    true -> M8;
    false -> xa_emit(M8, mov_rm(1, 7, 3), shl_ri(1, 3), cmp_rr(6, 1), jcc("ae", Lslow))
end, lea_rm(2, 7, 11), add_rr(2, 6), mov_rm(0, 2, 0), label(Ldone), xa_cmod_emit_cold([0, Lslow]), xa_cmod_emit_cold([9, Slowlbl]), xa_cmod_emit_cold([7, Ldone]))]
            end
    end.

%% Dispatch compound GPR-valued expressions (`if`/`cond`/`let`/`let*`/`and`/`or`/`$f64` calls/builtins) inside a `$f64` ABI function.
xa_cg_f64abi_emit_gpr_form(Expr, Ctx, Mod) ->
    Hn = al_str(al_car(Expr)),
    Args = al_cdr(Expr),
    Argc = xa_list_len(Args),
    case (Hn =:= "quote") of
        true -> [Ctx | xa_cg_quote_into(al_car(Args), 0, Mod)];
        false -> case (Hn =:= "progn") of
            true -> xa_cg_f64abi_emit_gpr_seq(Args, Ctx, Mod);
            false -> case (Hn =:= "and") of
                true -> xa_cg_f64abi_emit_andor(true, Args, Ctx, Mod);
                false -> case (Hn =:= "or") of
                    true -> xa_cg_f64abi_emit_andor(nil, Args, Ctx, Mod);
                    false -> case (Hn =:= "cond") of
                        true -> xa_cg_f64abi_emit_gpr_cond(Args, Ctx, Mod);
                        false -> case (Hn =:= "if") of
                            true -> Saved = xa_fnctx_xfcslot(Ctx),
                            Savedfix = xa_fnctx_xfcfix(Ctx),
                            Lepair = xa_cmod_label(".Lfge", Mod),
                            Lels = al_car(Lepair),
                            Rtst = xa_cg_f64abi_branch(al_car(Args), nil, Lels, Ctx, al_cdr(Lepair)),
                            Ctx1 = xa_ctx_restore_car(Saved, Rtst),
                            CtxThn = xa_narrow_ctx_for_test(al_car(Args), Ctx1, al_cdr(Rtst)),
                            Rthn = xa_cg_f64abi_emit_gpr(al_nth(1, Args), CtxThn, al_cdr(Rtst)),
                            Ctx2 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rthn), Savedfix),
                            Ldpair = xa_cmod_label(".Lfgd", al_cdr(Rthn)),
                            Ldone = al_car(Ldpair),
                            M1 = xa_emit(al_cdr(Ldpair), jmp(Ldone)),
                            M2 = xa_emit(M1, label(Lels)),
                            CtxEls = xa_narrow_ctx_for_false(al_car(Args), Ctx2, M2),
                            Rels = case (Argc =:= 3) of
                                true -> xa_cg_f64abi_emit_gpr(al_nth(2, Args), CtxEls, M2);
                                false -> [CtxEls | xa_emit(M2, mov_ri(0, 7))]
                            end,
                            Ctx3 = xa_ctx_with_fix(xa_ctx_restore_car(Saved, Rels), Savedfix),
                            [Ctx3 | xa_emit(al_cdr(Rels), label(Ldone))];
                            false -> case (Hn =:= "let") of
                                true -> Savedenv = xa_fnctx_xfcenv(Ctx),
                                Savedslot = xa_fnctx_xfcslot(Ctx),
                                Savedfix_1 = xa_fnctx_xfcfix(Ctx),
                                Ev = xa_cg_f64abi_bind_let_eval(al_car(Args), Ctx, Ctx, Mod, nil),
                                Ctx1_1 = xa_cg_f64abi_bind_let_apply(al_nth(0, Ev), Ctx, Savedfix_1, al_nth(1, Ev), al_nth(2, Ev)),
                                Rb = xa_cg_f64abi_emit_gpr_seq(al_cdr(Args), Ctx1_1, al_nth(2, Ev)),
                                Ctxf = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(Savedslot, Rb), Savedenv), Savedfix_1),
                                [Ctxf | al_cdr(Rb)];
                                false -> case (Hn =:= "let*") of
                                    true -> Savedenv_1 = xa_fnctx_xfcenv(Ctx),
                                    Savedslot_1 = xa_fnctx_xfcslot(Ctx),
                                    Savedfix_2 = xa_fnctx_xfcfix(Ctx),
                                    Bd = xa_cg_f64abi_bind_letstar(al_car(Args), Ctx, Mod),
                                    Rb_1 = xa_cg_f64abi_emit_gpr_seq(al_cdr(Args), al_car(Bd), al_cdr(Bd)),
                                    Ctxf_1 = xa_ctx_with_fix(xa_ctx_with_env(xa_ctx_restore_car(Savedslot_1, Rb_1), Savedenv_1), Savedfix_2),
                                    [Ctxf_1 | al_cdr(Rb_1)];
                                    false -> case (al_null(xa_unshadowed_builtin_p(Hn, Ctx, Mod)) andalso al_truthy(xa_o2_fn_f64abi_p(Hn, Mod))) of
                                        true -> xa_cg_f64abi_call_other(Hn, Args, 0, nil, Ctx, Mod);
                                        false -> xa_cg_f64abi_emit_gpr_bi(Hn, Args, Argc, Ctx, Mod)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Entry point compiling a tagged GPR expression into rax inside a `$f64` ABI function.
xa_cg_f64abi_emit_gpr(Expr, Ctx, Mod) ->
    case (is_atom(Expr) andalso (xa_lex_lookup(al_str(Expr), xa_fnctx_xfcfix(Ctx)) =:= "f64")) of
        true -> [Ctx | Mod];
        false -> case ((Expr =:= nil orelse Expr =:= []) orelse is_number(Expr) orelse is_atom(Expr) orelse (Expr =:= true)) of
            true -> [Ctx | xa_emit_atom_into(Expr, 0, Ctx, Mod)];
            false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
                true -> [Ctx | xa_emit(Mod, mov_ri(0, 7))];
                false -> xa_cg_f64abi_emit_gpr_form(Expr, Ctx, Mod)
            end
        end
    end.

%% Whitelist pure 1-3 argument builtins callable via `xa-f64abi-fixed*` inside a `$f64` ABI function.
xa_f64abi_safe_fixed_bi_p(Hn, Argc) ->
    case (Argc =:= 1) of
        true -> ((Hn =:= "car") orelse (Hn =:= "cdr") orelse (Hn =:= "pairp") orelse (Hn =:= "symbolp") orelse (Hn =:= "stringp") orelse (Hn =:= "numberp") orelse (Hn =:= "vecp") orelse (Hn =:= "mapp") orelse (Hn =:= "slicep") orelse (Hn =:= "f64p") orelse (Hn =:= "i64-vecp") orelse (Hn =:= "f64-vecp") orelse (Hn =:= "f32-vecp") orelse (Hn =:= "i32-vecp") orelse (Hn =:= "u8-vecp") orelse (Hn =:= "string-length") orelse (Hn =:= "vec-len") orelse (Hn =:= "f64-vec-len") orelse (Hn =:= "i64-vec-len") orelse (Hn =:= "f32-vec-len") orelse (Hn =:= "i32-vec-len") orelse (Hn =:= "u8-vec-len") orelse (Hn =:= "u8-vec-sum") orelse (Hn =:= "slice-len") orelse (Hn =:= "len") orelse (Hn =:= "length"));
        false -> case (Argc =:= 2) of
            true -> ((Hn =:= "fx/") orelse (Hn =:= "fxmod") orelse (Hn =:= "char-code-at") orelse (Hn =:= "byte"));
            false -> ((Argc =:= 3) andalso (Hn =:= "u8-vec-find"))
        end
    end.

%% Compile inline fixnum ops, boolean/eq ops, packed-vec refs, and whitelisted runtime builtins in `$f64` ABI GPR mode.
xa_cg_f64abi_emit_gpr_bi(Hn, Args, Argc, Ctx, Mod) ->
    case ((Argc =:= 1) andalso (Hn =:= "fx-")) of
        true -> Isf = xa_expr_fixnum_p(al_car(Args), Ctx, Mod),
        Saved = xa_fnctx_xfcslot(Ctx),
        R1 = xa_cg_f64abi_emit_gpr(al_car(Args), Ctx, Mod),
        Ctx1 = xa_ctx_restore_car(Saved, R1),
        M0 = xa_cg_chk_fix_reg(0, Isf, al_cdr(R1)),
        [Ctx1 | xa_emit(M0, neg_r(0))];
        false -> case ((Argc =:= 2) andalso ((Hn =:= "fx+") orelse (Hn =:= "fx-") orelse (Hn =:= "fxand") orelse (Hn =:= "fxor") orelse (Hn =:= "fxxor"))) of
            true -> Op = case (Hn =:= "fx+") of
                true -> 23;
                false -> case (Hn =:= "fx-") of
                    true -> 24;
                    false -> case (Hn =:= "fxand") of
                        true -> 26;
                        false -> case (Hn =:= "fxor") of
                            true -> 25;
                            false -> 27
                        end
                    end
                end
            end,
            Isf1 = xa_expr_fixnum_p(al_car(Args), Ctx, Mod),
            Isf2 = xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod),
            Pr = xa_f64abi_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
            M0_1 = xa_cg_chk_fix2(Isf1, Isf2, al_cdr(Pr)),
            M1 = xa_emit(M0_1, mov_rr(0, 7)),
            [al_car(Pr) | xa_cmod_emit([Op, 0, 6], M1)];
            false -> case ((Argc =:= 2) andalso (Hn =:= "fx*")) of
                true -> Isf1_1 = xa_expr_fixnum_p(al_car(Args), Ctx, Mod),
                Isf2_1 = xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod),
                Pr_1 = xa_f64abi_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
                M0_2 = xa_cg_chk_fix2(Isf1_1, Isf2_1, al_cdr(Pr_1)),
                M1_1 = xa_emit(M0_2, mov_rr(0, 7)),
                M2 = xa_emit(M1_1, sar_ri(0, 3)),
                [al_car(Pr_1) | xa_emit(M2, imul_rr(0, 6))];
                false -> case ((Argc =:= 2) andalso (Hn =:= "fxshl")) of
                    true -> Isf1_2 = xa_expr_fixnum_p(al_car(Args), Ctx, Mod),
                    Isf2_2 = xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod),
                    Pr_2 = xa_f64abi_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
                    M0_3 = xa_cg_chk_fix2(Isf1_2, Isf2_2, al_cdr(Pr_2)),
                    M1_2 = xa_emit(M0_3, mov_rr(1, 6)),
                    M2_1 = xa_emit(M1_2, sar_ri(1, 3)),
                    M3 = xa_emit(M2_1, mov_rr(0, 7)),
                    [al_car(Pr_2) | xa_emit(M3, shl_rcl(0))];
                    false -> case ((Argc =:= 2) andalso (Hn =:= "fxshr")) of
                        true -> Isf1_3 = xa_expr_fixnum_p(al_car(Args), Ctx, Mod),
                        Isf2_3 = xa_expr_fixnum_p(al_nth(1, Args), Ctx, Mod),
                        Pr_3 = xa_f64abi_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
                        M0_4 = xa_cg_chk_fix2(Isf1_3, Isf2_3, al_cdr(Pr_3)),
                        M1_3 = xa_emit(M0_4, mov_rr(1, 6)),
                        M2_2 = xa_emit(M1_3, sar_ri(1, 3)),
                        M3_1 = xa_emit(M2_2, mov_rr(0, 7)),
                        M4 = xa_emit(M3_1, sar_ri(0, 3)),
                        M5 = xa_emit(M4, sar_rcl(0)),
                        [al_car(Pr_3) | xa_emit(M5, shl_ri(0, 3))];
                        false -> case ((Argc =:= 1) andalso ((Hn =:= "not") orelse (Hn =:= "null"))) of
                            true -> Saved_1 = xa_fnctx_xfcslot(Ctx),
                            R1_1 = xa_cg_f64abi_emit_gpr(al_car(Args), Ctx, Mod),
                            Ctx1_1 = xa_ctx_restore_car(Saved_1, R1_1),
                            M0_5 = xa_emit(al_cdr(R1_1), cmp_ri(0, 7)),
                            [Ctx1_1 | xa_emit_bool_cmov("e", M0_5)];
                            false -> case ((Argc =:= 2) andalso (Hn =:= "eq")) of
                                true -> Pr_4 = xa_f64abi_pair_args(al_car(Args), al_nth(1, Args), Ctx, Mod),
                                M1_4 = xa_emit(al_cdr(Pr_4), cmp_rr(7, 6)),
                                [al_car(Pr_4) | xa_emit_bool_cmov("e", M1_4)];
                                false -> case ((Argc =:= 2) andalso (Hn =:= "u8-vec-ref")) of
                                    true -> xa_cg_f64abi_gpr_pvecref("u8-vec", 248, true, nil, "rt_b_u8_vec_ref", Args, Ctx, Mod);
                                    false -> case ((Argc =:= 2) andalso (Hn =:= "i32-vec-ref")) of
                                        true -> xa_cg_f64abi_gpr_pvecref("i32-vec", 184, true, true, "rt_b_i32_vec_ref", Args, Ctx, Mod);
                                        false -> case ((Argc =:= 2) andalso (Hn =:= "vec-ref")) of
                                            true -> xa_cg_f64abi_gpr_pvecref("vec", 104, nil, nil, "rt_b_vec_ref", Args, Ctx, Mod);
                                            false -> case ((Argc =:= 2) andalso (Hn =:= "at")) of
                                                true -> At = xa_expr_type(al_car(Args), Ctx, Mod),
                                                case (At =:= "u8-vec") of
                                                    true -> xa_cg_f64abi_gpr_pvecref("u8-vec", 248, true, nil, "rt_b_u8_vec_ref", Args, Ctx, Mod);
                                                    false -> case (At =:= "i32-vec") of
                                                        true -> xa_cg_f64abi_gpr_pvecref("i32-vec", 184, true, true, "rt_b_i32_vec_ref", Args, Ctx, Mod);
                                                        false -> case (At =:= "vec") of
                                                            true -> xa_cg_f64abi_gpr_pvecref("vec", 104, nil, nil, "rt_b_vec_ref", Args, Ctx, Mod);
                                                            false -> xa_f64abi_fixed2("rt_b_at", al_car(Args), al_nth(1, Args), Ctx, Mod)
                                                        end
                                                    end
                                                end;
                                                false -> case (((Argc =:= 2) andalso ((Hn =:= "f64<") orelse (Hn =:= "f64<=") orelse (Hn =:= "f64>") orelse (Hn =:= "f64>=") orelse (Hn =:= "f64="))) orelse ((Argc =:= 2) andalso ((Hn =:= "fx<") orelse (Hn =:= "fx<=") orelse (Hn =:= "fx>") orelse (Hn =:= "fx>=") orelse (Hn =:= "fx=") orelse (Hn =:= "<") orelse (Hn =:= "<=") orelse (Hn =:= ">") orelse (Hn =:= ">=") orelse (Hn =:= "=")))) of
                                                    true -> Lp1 = xa_cmod_label(".Lbt", Mod),
                                                    Ltrue = al_car(Lp1),
                                                    Lp2 = xa_cmod_label(".Lbd", al_cdr(Lp1)),
                                                    Ldone = al_car(Lp2),
                                                    Rb = xa_cg_f64abi_branch([al_sym(Hn) | Args], true, Ltrue, Ctx, al_cdr(Lp2)),
                                                    M1_5 = xa_emit(al_cdr(Rb), mov_ri(0, 7)),
                                                    M2_3 = xa_emit(M1_5, jmp(Ldone)),
                                                    M3_2 = xa_emit(M2_3, label(Ltrue)),
                                                    M4_1 = xa_emit(M3_2, mov_rrip(0, "rt_val_t")),
                                                    [al_car(Rb) | xa_emit(M4_1, label(Ldone))];
                                                    false -> case al_null(xa_f64abi_safe_fixed_bi_p(Hn, Argc)) of
                                                        true -> error(("f64abi: forbidden runtime call in $f64 body: " ++ Hn));
                                                        false -> Binfo = xa_builtin_info(Hn),
                                                        Flbl = al_nth(1, Binfo),
                                                        case (Argc =:= 1) of
                                                            true -> xa_f64abi_fixed1(Flbl, al_car(Args), Ctx, Mod);
                                                            false -> case (Argc =:= 2) of
                                                                true -> xa_f64abi_fixed2(Flbl, al_car(Args), al_nth(1, Args), Ctx, Mod);
                                                                false -> xa_f64abi_fixed3(Flbl, al_car(Args), al_nth(1, Args), al_nth(2, Args), Ctx, Mod)
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Compile a top-level `$f64` ABI function body sequence, emitting intermediate forms for GPR effects and the final form into `xmm0`.
xa_cg_f64abi_seq(Forms, Intail, Ctx, Mod) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Ctx | Mod];
        false -> case al_null(al_cdr(Forms)) of
            true -> xa_cg_f64abi_emit_f64(al_car(Forms), 0, Intail, Ctx, Mod);
            false -> Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_cg_f64abi_emit_gpr(al_car(Forms), Ctx, Mod),
            Ctx1 = xa_ctx_restore_car(Saved, R1),
            xa_cg_f64abi_seq(al_cdr(Forms), Intail, Ctx1, al_cdr(R1))
        end
    end.

%% Top-level driver compiling an unboxed `$f64` ABI function body and returning its final context, tail thunks, and updated module.
xa_cg_f64abi_fn(Body, Retlbl, Ctx0, Mod) ->
    Ctxin = xa_fnctx_upd(Ctx0, ':boxed', nil, ':capt', [Retlbl], ':mut', nil, ':leaf', nil, ':freeregs', nil, ':inlinedepth', 0),
    Res = xa_cg_f64abi_seq(Body, true, Ctxin, Mod),
    Ctxf = al_car(Res),
    [Ctxf, xa_f64abi_ctx_thunks(Ctxf), al_cdr(Res)].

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

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

