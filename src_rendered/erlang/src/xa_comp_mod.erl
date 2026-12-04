% [Alien pure view (erlang) | 950 fns, 0 structs | 142 effectful]
% effects: sys-exec=2, xa-jit-call=2, io=8
-module(alien_mod).
-export([xa_assign_params/6, xa_assign_param_reg/8, xa_assign_param_slot/8, xa_add_fvar_env/3, xa_emit_tg_tag/4, xa_emit_tg_box_sub/4, xa_struct_tag_sym_name/1, xa_emit_tg_struct_tag/7, xa_emit_tg_pvec/6, xa_emit_tg_anyvec/4, xa_emit_tg_pvec_fields/5, xa_emit_tg_pvec_shift_loop/4, xa_emit_tg_struct/6, xa_emit_raw_i64_guard/5, xa_tg_parse_uint_loop/4, xa_tg_parse_uint/1, xa_tg_strip_opt_pfx/1, xa_emit_type_guard_nonopt/8, xa_emit_type_guard_core/8, xa_emit_param_type_guard/7, xa_parlocs_has_ext_nonleaf_p/3, xa_emit_param_guards_pass/7, xa_cf_src_reg/1, xa_emit_param_stores_cf/3, xa_emit_param_entry_typed/7, xa_emit_param_entry/3, xa_emit_store_loc_acc/3, xa_emit_reset_extra/2, xa_orig_fn_body/3, xa_body_is_raw_i64_ref_p/1, xa_fn_returns_raw_i64_p/2, xa_body_is_raw_i64_ctor_p/3, xa_seed_param_fix_loop/6, xa_seed_uniq_param_fix_loop/4, xa_seed_uniq_param_fix/5, xa_seed_param_fix/5, xa_mk_dummy_env/2, xa_fn_ret_guard_type/7, xa_fn_needs_ret_guard_p/2, xa_emit_prof_entry/3, xa_emit_sandbox_fuel/2, xa_emit_prologue_stack_guard/2, xa_emit_sandbox_stackchk/3, xa_compile_fn_nonleaf/10, xa_fspecs_names/2, xa_f64abi_split_params/7, xa_f64abi_bind_f64s/5, xa_f64abi_bind_gprs/5, xa_f64abi_order_parlocs/3, xa_f64abi_emit_unbox_f64s/2, xa_f64abi_emit_pack_gprs/2, xa_f64abi_ir_has_calls_p/1, xa_f64abi_emit_thunks/3, xa_compile_f64abi_fn/5, xa_compile_fn_common/7, xa_o2_retguard_o2val/2, xa_compile_leaf_fn/5, xa_fn_emit_u_entry_p/4, xa_seed_bce_ge0_loop/3, xa_seed_bce_lelen_loop/3, xa_seed_o2_bce_facts/3, xa_fn_body_label/2, xa_compile_leaf_fn_o2/5, xa_emit_charstr_fn/3, xa_o2_alist_get/2, xa_o2_build_regmap/3, xa_assign_params_o2/7, xa_assign_params_o2_entry/7, xa_filter_nonf64_params/3, xa_filter_unboxed_names/3, xa_assign_params_xmm_loop/9, xa_assign_params_xmm/9, xa_o2_cf_loop_regs/5, xa_maybe_licm_fn/7, xa_compile_fn_setup/11, xa_rt_pro_noalloc/2, xa_sw_unshad_p/3, xa_sw_qval_atom/1, xa_sw_leaf_val/3, xa_sw_fx_operand/4, xa_sw_match_eq_args/4, xa_sw_match_fx_args/5, xa_sw_tag_of_pred/1, xa_sw_fxcmp_cc/1, xa_sw_push_args_depth/3, xa_sw_test_loop/5, xa_sw_is_if3_p/3, xa_sw_branch1/5, xa_sw_analyze/5, xa_sw_emit_val_into/3, xa_sw_flip_cmp_cc/1, xa_sw_emit_cmp_reg_val/5, xa_sw_emit_eq/5, xa_sw_emit_fxcmp/6, xa_sw_emit_nump/4, xa_sw_push_chain_brs/6, xa_sw_push_andor/6, xa_sw_emit_br_head/8, xa_sw_br_loop/5, xa_sw_plan_loop/6, xa_maybe_emit_shrinkwrap/5, xa_compile_fn_body/14, xa_rt_pro_dyn/5, xa_prof_raw_bytes/2, xa_emit_lam_clo_save/2, xa_emit_opt_label/2, xa_hex_digit/1, xa_json_u00/1, xa_json_esc_loop/4, xa_json_esc_str/1, xa_trace_fresh_params/3, xa_trace_param_bnds/3, xa_trace_retcnt_defs/4, xa_trace_retcounts/1, xa_cli_val_flag_p/1, xa_cli_no_typecheck_loop/1, xa_cli_no_typecheck_direct_p/0, xa_cli_no_typecheck_p/0, xa_cli_strict_types_loop/1, xa_cli_strict_types_direct_p/0, xa_cli_strict_types_p/0, xa_cflags_with_tc/3, xa_cflags_with_no_tc/2, xa_cmod_no_typecheck_p/1, xa_cmod_strict_types_p/1, xa_trace_cache_retcounts/1, xa_trace_retcnt/4, xa_trace_result_names/3, xa_wrap_trace_body/5, xa_maybe_trace_fn/4, xa_compile_defuns_loop/2, xa_compile_lambdas_loop/1, xa_compile_lam_batch/2, xa_emit_hook_alias/3, xa_emit_stdlib_hooks_in/1, xa_obj_sym/3, xa_is_local_fn_p/2, xa_fn_lbl_of/3, xa_clo_lbl_of/3, xa_ctx_alloc_slot/1, xa_ctx_alloc_slots/2, xa_ctx_restore_slot/2, xa_cg_int_into/3, xa_cg_int_fix_into/3, xa_cg_int/2, xa_cg_str_into/3, xa_cg_str/2, xa_cg_sym_lit_into/3, xa_cg_sym_lit/2, xa_init_syms_buf/3, xa_init_bigs_buf/3, xa_init_qenv_lbl/3, xa_init_preintern_qelems/5, xa_init_preintern_qmap/5, xa_init_preintern_qvec/5, xa_init_preintern_qlist/5, xa_init_preintern_qval/5, xa_init_preintern_quotes/6, xa_init_emit_str_buf/4, xa_init_qval_atom_p/1, xa_init_emit_qmap_buf/4, xa_init_emit_qvec_loop_buf/5, xa_init_emit_qvec_buf/4, xa_init_emit_qlist_cons_buf/5, xa_init_emit_qlist_buf/4, xa_init_emit_qval_dst/5, xa_init_emit_qval_buf/4, xa_init_par_quotes_loop/5, xa_init_par_quote_chunk/1, xa_init_split_wquos/6, xa_init_mk_qtasks/5, xa_init_merge_qchunks/7, xa_init_stream_par_quotes/7, xa_init_syms_loop/2, xa_init_bigs_loop/2, xa_init_build_qval/3, xa_init_build_qmap/3, xa_init_build_qvec_loop/4, xa_init_build_qvec/3, xa_init_build_qvec0_in/2, xa_qpair_split/2, xa_init_qlist_cons_loop/4, xa_init_build_qlist_spine/3, xa_init_quotes_loop/3, xa_init_tops_loop/3, xa_emit_init_topcode/4, xa_compile_init_program_as/2, xa_compile_init_program/1, xa_emit_data_globs/3, xa_emit_data_bigslots/3, xa_emit_data_quoslots/3, xa_emit_data_symslots/3, xa_emit_data_symstrs/3, xa_emit_data_bigstrs/3, xa_emit_data_strs/3, xa_emit_data_fnclos/3, xa_build_name_set/2, xa_filter_export_names/3, xa_export_names_for/1, xa_jit_export_uniq_loop/2, xa_check_jit_export_uniq/1, xa_emit_data_exports_body/3, xa_emit_data_exports/3, xa_emit_exports_term_onto/1, xa_emit_exports_btbl_term_onto/1, xa_parse_uint_until/6, xa_parse_lam_btbl_fid/2, xa_emit_data_lam_btbl_loop/3, xa_emit_data_prof_loop/3, xa_emit_data_prof_table/2, xa_build_user_data/1, xa_rt_build_prefix/0, xa_peephole_for_mod/2, xa_filter_untraced_names/3, xa_build_inline_tbl_mod/2, xa_build_user_ir/1, xa_build_user_ir_shk/2, xa_build_module_ir/1, xa_rt_stream_prefix/0, xa_stream_flush_mod/3, xa_stream_compile_lambdas/3, xa_stream_lam_batch/4, xa_stream_compile_defuns/4, xa_take_drop/3, xa_par_reset_code/1, xa_par_clear_lams/1, xa_par_collect_str_defs/3, xa_par_stream_fn/3, xa_par_add_event_defs/3, xa_par_flush_ir/3, xa_par_lam_batch/4, xa_par_compile_lambdas/3, xa_par_compile_defuns_loop/4, xa_par_pack_cacc/4, xa_push_nops/2, xa_par_compile_chunk/1, xa_par_shift_defs/3, xa_par_unpack_pvec/7, xa_par_merge_intern_map/2, xa_par_push_vec/3, xa_par_preintern_case_key/2, xa_par_preintern_case_keys/2, xa_par_preintern_case_cls/3, xa_par_preintern_head/1, xa_par_preintern_node/3, xa_par_preintern_loop/2, xa_par_preintern_defuns/2, xa_par_merge_chunks_opts/17, xa_par_merge_chunks/16, xa_par_mk_defun_tasks/8, xa_par_compile_defuns/4, xa_emit_pure_flag/4, xa_emit_sb_sort_hook/2, xa_stream_compile_init_as/4, xa_compile_stream_opts3/7, xa_compile_stream_opts3_pre/7, xa_o2_precheck_types_with/2, xa_o2_precheck_types/1, xa_o2_reuse_prety/2, xa_compile_stream_opts3_core_opts/8, xa_compile_stream_opts2/6, xa_compile_stream_opts/5, xa_compile_stream_core/4, xa_stream_compile_pfx/2, xa_compile_to_gas/1, xa_compile_to_elf_res/1, xa_compile_stream_opts3_core/7, xa_compile_to_elf_packed/1, xa_compile_to_elf_eval/1, xa_compile_to_elf_shaken/1, xa_compile_to_elf_o2/1, xa_compile_to_elf_shaken_o2/1, xa_compile_to_elf_profiled/1, xa_compile_to_elf_shaken_profiled/1, xa_compile_to_elf_contracts/1, xa_compile_to_elf_contracts_o2/1, xa_compile_to_elf_full_prof/8, xa_compile_to_elf_full/7, xa_compile_to_elf_caps/6, xa_compile_to_elf_hex_str/1, xa_compile_pfx/2, xa_compile_air_a64_to_jit/3, xa_compile_air_a64_to_jit_sandbox/4, xa_compile_air_x64_to_jit/3, xa_compile_air_x64_to_jit_sandbox/4, xa_jit_host_kind/2, xa_jit_compile/3, xa_sbx_push_kids/8, xa_sbx_head_is/2, xa_sbx_arith_head_p/1, xa_sbx_msg_shape/0, xa_sbx_msg_cost/0, xa_sbx_step/7, xa_sbx_depth_loop/5, xa_sbx_check_depth/1, xa_jit_compile_sandbox/4, xa_xao_text_rel5/8, xa_xao_text_jcc/8, xa_xao_text_jcc_ext/8, xa_xao_text_ripop/9, xa_xao_text_ripop_ext/9, xa_xao_text_loop/6, xa_xao_text_lbl/7, xa_xao_enc_text_chs/1, xa_xao_enc_text/1, xa_xao_enc_text_bin/1, xa_xao_data_loop/5, xa_xao_data_lbl/6, xa_xao_enc_data_chs/1, xa_xao_enc_data/1, xa_xao_enc_data_bin/1, xa_xao_esc_rep/1, xa_xao_esc_loop/5, xa_xao_esc/1, xa_xao_fmt_defs/3, xa_xao_fmt_rels/3, xa_xao_fmt_exports/3, xa_xao_extract_user_text_end/3, xa_xao_fmt_btbl_funs/3, xa_xao_fmt_btbl_lams/3, xa_xao_fmt_user_text_end/2, xa_xao_pu_mask/3, xa_xao_fmt_uniq_exports/3, xa_xao_ins_pair_loop/3, xa_xao_sort_pairs/2, xa_xao_collect_checked_uniq/3, xa_xao_emit_uniq_checked/2, xa_xao_fmt_uniq_checked/2, xa_xao_fmt_cap_exports/3, xa_xao_collect_checked_caps/3, xa_xao_emit_cap_checked/2, xa_xao_fmt_cap_checked/2, xa_xao_fmt_glob_flag/4, xa_xao_format/9, xa_xao_seed_externs/2, xa_xao_ext_name/1, xa_xao_opt_hooks/2, xa_zero_bytes_loop/2, xa_pk_bytes_loop/3, xa_chunks_to_bytes_loop/2, xa_chunks_to_bytes/1, xa_xao6_hex_nib/1, xa_xao6_hex_dec_tail/4, xa_xao6_hex_dec_u32/5, xa_xao6_hex_decode/1, xa_xao6_str_cmp_loop/4, xa_xao6_str_lt_/2, xa_xao6_merge_str/3, xa_xao6_merge_str_pass/2, xa_xao6_runs_str/3, xa_xao6_msort_str_runs/1, xa_xao6_sort_str_list/1, xa_xao6_merge_fx/3, xa_xao6_merge_fx_pass/2, xa_xao6_runs_fx/3, xa_xao6_msort_fx_runs/1, xa_xao6_sort_by_car_fx/1, xa_xao6_has_start_def/1, xa_xao6_obj_has_local_pfx/1, xa_xao6_is_private_sym/4, xa_xao6_split_defs_loop/7, xa_xao6_split_cdata_defs_loop/8, xa_xao6_a64_rel_kind/1, xa_xao6_pack_a64_trels/2, xa_xao6_intern_rels_loop/6, xa_xao6_pack_rel_pairs_loop/2, xa_xao6_pack_rel_pairs/1, xa_xao6_tag_off29/2, xa_xao6_untag_rel_pairs/2, xa_xao6_pack_rel_pairs_a64/1, xa_xao6_pack_syms_loop/2, xa_xao6_pack_exports_loop/5, xa_xao6_pack_u64_map_loop/3, xa_xao6_pack_u64_map/1, xa_xao6_collect_uexp/3, xa_xao6_pairs_to_map/2, xa_xao6_collect_uchk/1, xa_xao6_collect_cexp/3, xa_xao6_collect_cchk/1, xa_xao6_glob_flag_p/2, xa_xao7_build_cdata_map/2, xa_xao7_pack_btbl_field/5, xa_xao7_pack_btbl_funs/5, xa_xao7_pack_btbl_lams/5, xa_xao7_format/11, xa_compile_xao_core_fmt/6, xa_xao_std_conflict/2, xa_xao_chk_reserved_defs/1, xa_xao_has_xa_def_p/1, xa_compile_xao_core/5, xa_compile_xao7_core/5, xa_compile_rt_xao/0, xa_compile_rt_xao7/0, xa_compile_stdlib_xao/0, xa_compile_stdlib_xao7/0, xa_xao_chk_extalist/1, xa_xao_chk_ifitems/1, xa_xao_unpack_extforms/1, xa_compile_xao/3, xa_compile_xao7/3, xa_xao_fmt_rels_a64/2, xa_xao_format_a64/9, xa_xao_a64_mv_ret_map/2, xa_xao_a64_ext_sigs_loop/4, xa_xao_a64_ext_lbls_loop/3, xa_xao_a64_overlay_map/3, xa_xao_opt_hooks_a64/2, xa_compile_xao_a64_core_fmt/6, xa_compile_xao_a64_core/5, xa_compile_xao7_a64_core/5, xa_compile_rt_xao_a64_fmt/1, xa_compile_rt_xao_a64/0, xa_compile_rt_xao7_a64/0, xa_compile_stdlib_xao_a64/0, xa_compile_stdlib_xao7_a64/0, xa_compile_xao_a64/3, xa_compile_xao7_a64/3, xa_xao_opt_hooks_air_x64/2, xa_air_xao_x64_flatten_irs/3, xa_air_xao_x64_quotes_buf/3, xa_air_xao_x64_init_ir_as/5, xa_air_xao_x64_par_chunk/1, xa_air_xao_x64_par_merge/14, xa_air_xao_x64_compile_par/5, xa_compile_xao_air_x64_core_fmt/6, xa_compile_xao_air_x64_core/5, xa_compile_xao7_air_x64_core/5, xa_compile_rt_xao_air_x64_fmt/1, xa_compile_rt_xao_air_x64/0, xa_compile_rt_xao7_air_x64/0, xa_compile_stdlib_xao_air_x64/0, xa_compile_stdlib_xao7_air_x64/0, xa_compile_xao_air_x64/3, xa_compile_xao7_air_x64/3, xa_xif_head_in_p/2, xa_xif_name_in_p/2, xa_xif_pick/3, xa_xif_strip_params/2, xa_xif_params_typed_p/1, xa_xif_strip_ret_ref/2, xa_xif_hdr_tpset/2, xa_xif_hdr_has_effvar_p/1, xa_xif_raw_has_fn_eff_p/1, xa_xif_esc_line_rep/1, xa_xif_esc_line_loop/5, xa_xif_esc_line/1, xa_xif_sig_line/3, xa_xif_sig_lines/5, xa_xif_variant_names/2, xa_xif_meta_triggers/2, xa_xif_def_triggers/2, xa_xif_mod_triggers/3, xa_xif_slash_mod_triggers/3, xa_xif_meta_lines/2, xa_xif_join_names/2, xa_xif_strip_forms/2, xa_xif_strip_def/1, xa_xao_iface/1, xa_xao_iface_with/2, xa_xao_iface_core/3, xa_xif_item_kind_p/2, xa_xif_pick_item_metas/2, xa_xif_record_xu/3, xa_xif_raw_has_param_p/2, xa_xif_record_gfn/7, xa_xif_type_known_p/3, xa_xif_chk_known_type/4, xa_xif_sanitize_params/5, xa_xif_apply_sig_if/4, xa_xif_apply_sig/3, xa_xif_put_extft/5, xa_xif_apply_sigs_loop/3, xa_xif_stub_raw_types/1, xa_xif_param_raw_types/2, xa_xif_sigs_need_gen_p/3, xa_xif_pre_mark_gen/3, xa_xif_apply_sigs/2, xa_xif_scan_unit/5, xa_uxd_ws_p/1, xa_uxd_skip_ws_l/3, xa_uxd_trim_ws_r/3, xa_uxd_join_path/2, xa_uxd_regfile_p/1, xa_uxd_man_loop/5, xa_uxd_read_manifest/2, xa_uxd_one_line_loop/4, xa_uxd_one_line/1, xa_uxd_reply_close/2, xa_uxd_eval_cap_safe_p/1, xa_uxd_eval_caps_list_ok_p/1, xa_uxd_eval_caps_ok_p/1, xa_uxd_absolute_path_p/1, xa_uxd_req_backend/1, xa_uxd_read_compile_req/3, xa_uxd_handle_compile_pre/3, xa_uxd_handle_compile_air/2, xa_uxd_err_text/1, xa_uxd_err_line/1, xa_uxd_compile_air_reply/2, xa_uxd_compile_elf_reply/4, xa_uxd_eval_parse/1, xa_uxd_run_eval/1, xa_uxd_eval_worker/0, xa_uxd_eval_tc_mode/1, xa_uxd_eval_no_tc_p/1, xa_uxd_handle_eval/2, xa_uxd_prep_compile/3, xa_uxd_dispatch_control/4, xa_uxd_dispatch_air/3, xa_uxd_dispatch/4, xa_uxd_shutdown/2, xa_uxd_loop_air/3, xa_uxd_loop/4, xa_uxd_self_fingerprint/0, xa_unix_daemon_serve_air/1, xa_unix_daemon_serve/1, xa_comp_filter_list/3, xa_comp_std_funname_p/1, xa_comp_user_funname_p/1, xa_filter_user_funnames/2, xa_filter_std_funnames/2, xa_lean_nat/1, xa_lean_int/1, xa_lean_push_invalid/2, xa_lean_push_br/5, xa_lean_push_br8/5, xa_lean_push_regreg/4, xa_lean_push_regmem/5, xa_lean_push_memimm/5, xa_lean_push_sib/7, xa_lean_push_vex/5, xa_lean_push_veximm/5, xa_lean_push_aluimm/4, xa_lean_push_shiftimm/4, xa_lean_push_movimm/3, xa_lean_inst_checks/4, xa_lean_collect_ir_raw/5, xa_lean_collect_ir_loop/5, xa_lean_collect_rt_vex_loop/5, xa_lean_fmt_items_loop/3, xa_lean_fmt_checks/1, xa_lean_format_live_ir/1, xa_build_user_ir_for_lean/2, xa_dump_ir_lean_core/2, xa_dump_ir_lean/1, xa_dump_ir_lean_o2/1, xa_dump_ir_lean_to/2, xa_dump_ir_lean_o2_to/2, xa_ir_sexp_esc_loop/5, xa_ir_sexp_esc/1, xa_ir_sexp_arg/1, xa_ir_sexp_args_loop/2, xa_ir_sexp_inst/1, xa_ir_sexp_list_loop/2, xa_ir_sexp_list/1, xa_dump_ir_sexp_core/2, xa_dump_ir_sexp_to/2, xa_dump_ir_sexp_o2_to/2, xa_assemble_raw_ir_elf/1, xa_emit_raw_ir_gas_to/2, xa_enc_chunk_len/1, xa_enc_chunks_len/2, xa_check_enc_sizes_loop/5, xa_check_enc_sizes/1, xa_umac_form_is_defmacro_p/1, xa_umac_has_defmacro_loop/1, xa_umac_has_defmacro_p/1, xa_umac_push_vec/4, xa_umac_xam_pfx_p/1, xa_umac_xam_pre_digits_p/3, xa_umac_xam_pre_p/1, xa_umac_xam_bad_p/2, xa_umac_chk_no_xam_in/2, xa_umac_chk_no_xam_pre_only/1, xa_umac_chk_no_xam_loop/1, xa_umac_cap_atom_p/1, xa_umac_cap_spec_p/1, xa_umac_reserved_p/1, xa_umac_parse_params_loop/4, xa_umac_gs_prefix/1, xa_umac_rw_gs_eval/4, xa_umac_rw_gs_cont/2, xa_umac_parse_mg_id_loop/4, xa_umac_max_mg_loop/2, xa_umac_mg_uniq_loop/3, xa_umac_list_to_avl/2, xa_umac_mg_ids_loop/2, xa_umac_add_struct_ops/4, xa_umac_add_data_ops/3, xa_umac_index_helpers_in/4, xa_umac_index_helpers/2, xa_umac_bind_one_avl/2, xa_umac_bind_ps_avl/2, xa_umac_pat_lex_avl/2, xa_umac_clause_pat_lex_avl/2, xa_umac_push_lex_list/3, xa_umac_push_qq_unq/3, xa_umac_scan_let_bnds/5, xa_umac_scan_case_cls/3, xa_umac_push_pat_ctors/3, xa_umac_scan_match_cls/4, xa_umac_scan_eval_syms/2, xa_umac_syms_hit_mset_p/2, xa_umac_all_syms_loop/2, xa_umac_tag_type_syms/2, xa_umac_tag_val_syms/2, xa_umac_struct_field_type_syms/2, xa_umac_data_var_type_syms/2, xa_umac_param_type_syms/2, xa_umac_param_ref_evals/3, xa_umac_ret_ref_p/1, xa_umac_ret_type_syms/2, xa_umac_ret_ref_evals/3, xa_umac_filter_data_syms/3, xa_umac_helper_extra_syms/2, xa_umac_reach_loop/7, xa_umac_merge_helpers/3, xa_umac_collect_macros/3, xa_umac_filter_type_syms/3, xa_umac_split_ready/8, xa_umac_build_bnds/4, xa_umac_compile_one/2, xa_umac_compile_ready/6, xa_umac_walker_src/0, xa_umac_ready_set/2, xa_umac_mentions_spine/3, xa_umac_mentions_any/2, xa_umac_partition/5, xa_umac_take_n/3, xa_umac_put_batch/2, xa_umac_splice_skel/3, xa_umac_is_oom_err_p/1, xa_umac_batch_fuel/0, xa_umac_total_fuel/0, xa_umac_site_fuel/0, xa_umac_fuel_cap/0, xa_umac_pair_fuel/0, xa_umac_fuel_err_p/1, xa_umac_unq_forms/2, xa_umac_count_sites/4, xa_umac_allow/2, xa_umac_exec_batches/10, xa_umac_chk_no_xam_defs_loop/1, xa_umac_chk_no_xam_defs/1, xa_umac_prep_opts/3, xa_umac_prep/1, xa_umac_top_macro_names/2, xa_umac_chk_fn_macro_clash/2, xa_umac_priv_def_name/1, xa_umac_any_def_name/1, xa_umac_mh_orig_name/1, xa_umac_record_priv_helpers/2, xa_umac_params_have_ref_p/1, xa_umac_def_has_spec_p/1, xa_umac_index_prune_cands/4, xa_umac_is_prunable_cand_p/3, xa_umac_all_syms_in_loop/3, xa_umac_collect_noncand_syms/4, xa_umac_live_priv_loop/4, xa_umac_filter_live_privs/5, xa_umac_prune_dead_helpers/2, xa_umac_plan_pass_in/2, xa_umac_plan_pass/1, xa_umac_run_pass_h/6, xa_umac_run_pass_in/5, xa_umac_run_pass/3, xa_umac_run_pass_try_h/5, xa_umac_run_pass_try/4, xa_mh_copy_form_p/1, xa_mh_strip_loop/2, xa_mh_strip/1, xa_expand_user_macros_safe_opts/3, xa_expand_user_macros_safe/1, xa_expand_user_macros_try/1, xa_expand_user_macros_opts/2, xa_expand_user_macros_if/3, xa_expand_user_macros/1, xa_expand_program/1, xa_expand_program_if/2, xa_fmt_f64_has_dot_exp_p/3, xa_fmt_src_f64/1, xa_fmt_src_is_veclit_p/1, xa_fmt_src_push_rev_elems/3, xa_fmt_src_push_vec_elems/3, xa_fmt_src_pair_tail/3, xa_fmt_src_collect_list/2, xa_fmt_src_pair/6, xa_fmt_src_loop/4, xa_fmt_src_sexp/1, xa_fmt_src_prog_loop/4, xa_expand_program_source/1, xa_xao_add_mod_exps/3, xa_xao_scan_mod_exps/3, xa_xao_unit_mod_exports/2, xa_xao_collect_priv_rmap/3, xa_xao_arw_list/4, xa_xao_arw_qq/5, xa_xao_arw_let_step/9, xa_xao_arw_case/4, xa_xao_arw_match_cl/7, xa_xao_arw_ev/4, xa_xao_arw_co/2, xa_xao_append_dotted/2, xa_xao_rev_dotted/2, xa_xao_arw_exprs/4, xa_xao_arw_params_loop/4, xa_xao_arw_ret/3, xa_xao_arw_def_form/2, xa_xao_arw_mac_form/2, xa_xao_mac_exported_p/2, xa_xao_collect_pub_rmap/3, xa_xao_merge_avl_keys/3, xa_xao_merge_avl/2, xa_xao_split_unit_macs/5, xa_xao_pick_mset_macs/3, xa_xao_run_base_waves/6, xa_xao_expand_priv_mod_macs/2, xa_xao_index_unit_helpers/7, xa_xao_collect_unit_macs/6, xa_xao_prescan_types/2, xa_xao_pass1_units/5, xa_xao_pass2_units/8, xa_xao_index_mac_map/2, xa_xao_sym_in_list_p/2, xa_xao_filter_tagged_data_syms/3, xa_xao_seed_mac_syms/4, xa_xao_tagged_extra_syms/2, xa_xao_reach_all/8, xa_xao_macgen_set/2, xa_xao_pick_top_calls/3, xa_xao_strip_tags/2, xa_xao_pick_gen_macs/6, xa_xao_harvest_macgen_units/7, xa_xao_param_names_only/2, xa_xao_collect_mg_pub_syms/5, xa_xao_collect_mg_pub/6, xa_xao_collect_mg_priv_syms/8, xa_xao_collect_mg_priv/8, xa_xao_collect_mg_aliases/4, xa_xao_wrap_pre_items/2, xa_xao_mac_names_set/2, xa_xao_mangled_orig_name/1, xa_xao_collect_pub_aliases/4, xa_xao_pre_type_entries/3, xa_xao_macro_prelude/1, xa_xao_macro_prelude_with_types/2, xa_xao_check_unit_srcs/2, xa_xao_parse_unit_worker/1, xa_xao_vec_to_list_rev/4, xa_xao_parse_unit_srcs/2, xa_xao_parse_unit_srcs_seq/2, xa_xao_macro_prelude_srcs/1, xa_xao_alias_names_set/2, xa_xao_after_sep/1, xa_xao_unit_fn_names/2, xa_xao_is_mangled_helper_p/1, xa_xao_extract_other_prelude/4, xa_xao_read_pre_types/2, xa_xao_expand_unit/3, xa_air_drv_join_errs/2, xa_air_type_code_to_sym/1, xa_air_in_str_list_p/2, xa_air_struct_guard_expr/3, xa_air_body_expr/1, xa_air_wrap_ret_guard/3, xa_air_rev_param_types/4, xa_air_wrap_param_guards_rev/4, xa_air_pick_top_fn/2, xa_air_pick_top_fn_pfx/4, xa_air_rebuild_params/4, xa_air_caps_to_form/2, xa_air_has_struct_param_p/2, xa_air_reconstruct_def/3, xa_air_reconstruct_defs_loop/3, xa_air_reconstruct_forms/1, xa_air_build_fn_lbl_map_loop/3, xa_air_build_fn_lbl_map/2, xa_air_build_data_map_loop/2, xa_air_extra_pub_std_p/1, xa_air_embedded_std_fn_p/2, xa_air_collect_user_roots/3, xa_air_hook_mask_sym/2, xa_air_hook_mask_walk/4, xa_air_needed_hook_mask/3, xa_air_std_roots/3, xa_air_shake_all_loop/4, xa_air_shake_all_std/1, xa_air_shake_mod/4, xa_air_prep_cmod_opts/9, xa_air_prep_cmod_tc/11, xa_air_prep_cmod/8, xa_air_opt_hl_fns_loop/3, xa_air_opt_compile_hmod_opts/3, xa_air_opt_compile_hmod/2, xa_air_opt_verify_hmod_opts/3, xa_air_opt_verify_hmod/2, xa_air_lower_and_opt/3, xa_str_last_byte/3, xa_air_lam_owner/1, xa_air_reg_lifted_lams_pfx_loop/4, xa_air_reg_lifted_lams_loop/3, xa_air_emit_lam_clos_loop/5, xa_air_emit_lam_clos/4, xa_air_attach_prof_fid_one/3, xa_air_attach_prof_fids_loop/4, xa_air_preintern_data_loop/2, xa_emit_air_text/4, xa_emit_air_l_text/4, xa_air_h2l_text/1, xa_air_lower_src_h_text/1, xa_air_lower_src_l_text/1, xa_dump_air_mir_fns_loop/5, xa_dump_air_mir_sexp_core/3, xa_dump_air_mir_to/2, xa_dump_air_mir_o2_to/2, xa_dump_air_m4b_mir_to/2, xa_air_compile_fns_tgt_loop/7, xa_air_compile_fns_loop/6, xa_air_par_compile_chunk_loop/8, xa_air_par_compile_chunk/1, xa_air_rr_deal_loop/4, xa_air_rr_build_chunks_loop/11, xa_air_split_chunks_rr/9, xa_air_strip_cmod_worker/2, xa_air_par_compile_fns/7, xa_air_par_rt_compile_one/7, xa_air_par_rt_lower_compile_loop/12, xa_air_par_rt_lower_compile_chunk/1, xa_air_rr_unchunk_loop/5, xa_air_rr_chunk_vecs_loop/3, xa_air_par_lower_compile_rt/9, xa_air_compile_init_program/3, xa_air_build_fn_hdr_map_loop/3, xa_air_par_flatten_vec/3, xa_air_par_vhl_list/4, xa_air_par_vhl_chunk/1, xa_air_par_opt_compile_chunk_loop/9, xa_air_par_opt_compile_chunk/1, xa_air_split_chunks_loop/13, xa_air_par_lower_chunk/1, xa_air_merge_lower_chunks/4, xa_air_par_lower_mod_opts/3, xa_air_par_lower_cmod_opts/3, xa_air_par_lower_mod/2, xa_air_rr_build_fused_loop/10, xa_air_split_fused_chunks_loop/12, xa_air_par_fused_chunk_loop/11, xa_air_par_fused_chunk/1, xa_air_top_fn_p/3, xa_air_split_top_fn/5, xa_air_split_top_defs/4, xa_air_compile_top_irs/6, xa_air_stream_irs/2, xa_air_merge_chunk_cmod/2, xa_air_append_chunk_code/3, xa_compile_air_to_elf_full_prof/8, xa_compile_air_to_elf_full/7, xa_compile_air_to_elf_packed/1, xa_air_m4a_rt_data/0, xa_asm_m4a_tail/1, xa_air_m4a_trampoline_ir/0, xa_air_m4a_stream_rt_irs/3, xa_air_m4a_compile_init_program/3, xa_air_m4a_missing_rt_label_p/2, xa_air_m4a_missing_code_rt_p/2, xa_air_m4a_missing_data_rt_p/2, xa_air_m4a_finish_elf/5, xa_compile_air_m4a_elf_full_prof/8, xa_compile_air_m4a_elf_full/5, xa_compile_air_m4a_elf_packed/1, xa_compile_air_m4a_elf/1, xa_compile_air_a64_to_elf_full_prof/8, xa_compile_air_a64_to_elf_full/5, xa_compile_air_a64_to_elf_packed/1, xa_compile_air_a64_to_elf/1, xa_air_m4b_data_tstr/3, xa_air_m4b_data_bclos/3, xa_air_m4b_data_z/3, xa_air_m4b_rt_data_scalars/1, xa_air_m4b_rt_data_cstrs/1, xa_air_m4b_rt_jsym_strs/3, xa_air_m4b_rt_jsym_ents/3, xa_air_m4b_rt_symtab_onto/2, xa_asm_lbl/2, xa_air_m4b_collect_data_lbls/2, xa_air_m4b_rt_data_opts/2, xa_air_m4b_rt_data/1, xa_air_m4b_tramp_start_ir/1, xa_air_m4b_tramp_cli_helpers_ir/1, xa_air_m4b_tramp_cli_call_ir/1, xa_air_m4b_tramp_clo_ir/1, xa_air_m4b_tramp_try_unwind_ir/1, xa_air_m4b_tramp_par_sb_ir/1, xa_air_m4b_tramp_shani_ir/1, xa_air_m4b_trampoline_ir/0, xa_air_m4b_compile_init_program/3, xa_air_m4b_bclo_target_fns/3, xa_air_m4b_merge_bclos_loop/3, xa_air_m4b_merge_bclos/2, xa_air_m4b_extra_roots_opts/4, xa_air_m4b_extra_roots/3, xa_air_m4b_nonjit_stubs_ir/1, xa_air_m4b_jit_err_i64_stubs/2, xa_air_m4b_jit_compat_ir/0, xa_air_m4b_dedup_refs_loop/3, xa_air_m4b_par_fused_chunk_loop/15, xa_air_m4b_no_inline_p/2, xa_air_m4b_inline_candidates/5, xa_air_m4b_inline_plan/1, xa_air_m4b_inline_private/4, xa_air_m4b_inline_safe_insts/5, xa_air_m4b_inline_returning_block/6, xa_air_m4b_inline_results/4, xa_air_m4b_inline_result_ops/2, xa_air_m4b_inline_callee_blocks/10, xa_air_m4b_inline_air_candidates/5, xa_air_m4b_inline_call_candidate/3, xa_air_m4b_inline_block/11, xa_air_m4b_inline_clones/4, xa_air_m4b_inline_post_params/3, xa_air_m4b_inline_blocks/6, xa_air_m4b_inline_air_fns/3, xa_air_m4b_inline_module/3, xa_air_m4b_inline_live_name/4, xa_air_m4b_inline_live_insts/5, xa_air_m4b_inline_live_blocks/5, xa_air_m4b_inline_live_fns/3, xa_air_m4b_inline_shake_fns/5, xa_air_m4b_inline_keep_ord/3, xa_air_m4b_worker_cmod/2, xa_air_m4b_par_fused_chunk/1, xa_air_m4b_unpack_fused_loop/10, xa_air_m4b_select_rt_raw/6, xa_air_m4b_stage2_rt_from_refs/6, xa_air_m4b_par_vhl_chunk/1, xa_air_m4b_stage1_user/5, xa_air_m4b_stage2_rt_opts/5, xa_air_m4b_stage2_rt/4, xa_air_m4b_jit_note_p/2, xa_air_m4b_stage3_compile/6, xa_compile_air_m4b_elf_full_prof/8, xa_compile_air_m4b_cmod_elf/2, xa_air_m4b_inline_elf/2, xa_compile_air_m4b_cmod_elf_plan/2, xa_air_m4b_finish_hmod/6, xa_compile_air_m4b_elf_full/5, xa_compile_air_m4b_elf_packed/1, xa_compile_air_m4b_elf/1, xa_daemon_prefix/0, xa_daemon_compile/2]).
-export_type([xa_comp_str_list/0, xa_comp_str_pair/0, xa_comp_u64_map/0, xa_comp_alist/2, xa_comp_str_alist/1, xa_comp_fx_alist/1, xa_comp_pred/1]).

%% List of strings used across compiler-driver symbol, export, and path tables.
-type xa_comp_str_list() :: list(string()).

%% Pair of strings used for compiler-driver name/label mappings.
-type xa_comp_str_pair() :: {string(), string()}.

%% Map from string labels or symbols to 64-bit offsets or indices.
-type xa_comp_u64_map() :: #{string() => integer()}.

%% Generic association list mapping keys of type `k` to values of type `v`.
-type xa_comp_alist(K, V) :: list({K, V}).

%% String-keyed association list alias for compiler-driver tables.
-type xa_comp_str_alist(V) :: list({string(), V}).

%% Fixnum-keyed association list alias for compiler-driver tables.
-type xa_comp_fx_alist(V) :: list({integer(), V}).

%% Checked unary predicate function type used by compiler-driver filters.
-type xa_comp_pred(A) :: fun((A) -> boolean()).

%% Assign function parameters to available GPRs or frame spill slots (always spilling boxed parameters).
xa_assign_params(Params, Regs, Boxed, Slot, Env, Locs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Env, lists:reverse(Locs), Slot, Regs];
        false ->
            Pname = al_str(al_car(Params)),
            Isbox = al_null(al_null(xa_avl_get(Pname, Boxed))),
            case ((Isbox =:= nil orelse Isbox =:= []) andalso al_null((Regs =:= nil orelse Regs =:= []))) of
                true -> xa_assign_param_reg(Pname, al_car(Regs), al_cdr(Params), al_cdr(Regs), Boxed, Slot, Env, Locs);
                false ->
                    Boxflag = 0,
                    case al_truthy(Isbox) of
                        true -> xa_assign_param_slot(Pname, 1, al_cdr(Params), Regs, Boxed, Slot, Env, Locs);
                        false -> xa_assign_param_slot(Pname, 0, al_cdr(Params), Regs, Boxed, Slot, Env, Locs)
                    end
            end
    end.

%% Bind one parameter to a GPR location (`kind 0`) and recurse on the remaining parameters.
xa_assign_param_reg(Pname, Reg, Rem, Rregs, Boxed, Slot, Env, Locs) ->
    Loc = [0, Reg, 0],
    Nenv = al_cons(al_cons(Pname, Loc), Env),
    xa_assign_params(Rem, Rregs, Boxed, Slot, Nenv, al_cons(Loc, Locs)).

%% Bind one parameter to a stack frame slot (`kind 1`, recording its boxed flag) and advance the slot counter.
xa_assign_param_slot(Pname, Bflag, Rem, Regs, Boxed, Slot, Env, Locs) ->
    Loc = [1, Slot, Bflag],
    Nenv = al_cons(al_cons(Pname, Loc), Env),
    xa_assign_params(Rem, Regs, Boxed, (Slot + 1), Nenv, al_cons(Loc, Locs)).

%% Populate a lambda's initial lexical environment with closure-captured free-variable slots (`kind 2`).
xa_add_fvar_env(Fspecs, Idx, Env) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> Env;
        false ->
            Sp = al_car(Fspecs),
            Nm = al_car(Sp),
            Box = al_cdr(Sp),
            Loc = [2, Idx, Box],
            xa_add_fvar_env(al_cdr(Fspecs), (Idx + 1), al_cons(al_cons(Nm, Loc), Env))
    end.

%% Emit a 3-bit low-tag runtime type check on `reg`, jumping to `rt_err_type` on mismatch.
xa_emit_tg_tag(Reg, Scr, Tag, Acc) ->
    xa_asm(Acc, lea_rm(Scr, Reg, (0 - Tag)), test_ri(Scr, 7), jcc("ne", "rt_err_type")).

%% Emit a tag-5 heap object + header subtag type check on `reg`, jumping to `rt_err_type` on mismatch.
xa_emit_tg_box_sub(Reg, Scr, Sub, Acc) ->
    xa_asm(
        Acc,
        xa_emit_tg_tag(Reg, Scr, 5),
        mov_rm(Scr, Reg, -5),
        and_ri(Scr, 248),
        cmp_ri(Scr, Sub),
        jcc("ne", "rt_err_type")
    ).

%% Map a `struct:<name>` type string to its runtime tag symbol name (`__struct_<name>`).
xa_struct_tag_sym_name(Pt) ->
    Low = string:lowercase(Pt),
    case ((al_len(Low) >= 7) andalso (al_sub(Low, 0, 7) =:= "struct:")) of
        true -> ("__struct_" ++ al_sub(Low, 7, al_len(Low)));
        false -> ("__struct_" ++ Low)
    end.

%% Emit a struct-tag symbol pointer comparison at `off` against the interned `__struct_*` global slot.
xa_emit_tg_struct_tag(Reg, Scr, Scr2, Off, Pt, Mod, Acc) ->
    Symnm = xa_struct_tag_sym_name(Pt),
    Hit = xa_sb_get(Symnm, xa_cmod_xcmsyms(Mod)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Acc;
        false ->
            Slbl = xa_obj_sym("xsym_", al_cdr(Hit), Mod),
            xa_asm(
                Acc,
                mov_rm(Scr, Reg, Off),
                mov_rrip(Scr2, Slbl),
                cmp_rr(Scr, Scr2),
                jcc("ne", "rt_err_type")
            )
    end.

%% Emit a runtime type guard for persistent vectors (`vec` subtag 104, length 5, slot 0 == `'__pvec`) that also
%% enforces the `xa-pvec-ok-p` invariants (N-10): a forged pvec never passes a `(pvec T)` parameter/return guard.
xa_emit_tg_pvec(Reg, Scr, Scr2, Lok, Mod, Acc) ->
    Hit = case (Mod =:= nil orelse Mod =:= []) of
        true -> nil;
        false -> xa_sb_get("__pvec", xa_cmod_xcmsyms(Mod))
    end,
    B1 = xa_asm(
        Acc,
        xa_emit_tg_box_sub(Reg, Scr, 104),
        mov_rm(Scr, Reg, 3),
        cmp_ri(Scr, 5),
        jcc("ne", "rt_err_type")
    ),
    B2 = case (not (Hit =:= nil orelse Hit =:= [])) of
        true ->
            Slbl = xa_obj_sym("xsym_", al_cdr(Hit), Mod),
            xa_asm(B1, mov_rm(Scr, Reg, 11), mov_rrip(Scr2, Slbl), cmp_rr(Scr, Scr2), jcc("ne", "rt_err_type"));
        false ->
            xa_asm(
                B1,
                mov_rm(Scr, Reg, 11),
                lea_rm(Scr2, Scr, -3),
                test_ri(Scr2, 7),
                jcc("ne", "rt_err_type"),
                mov_rm(Scr, Scr, 5),
                mov_rm(Scr2, Scr, 6),
                cmp_ri(Scr2, 6),
                jcc("ne", "rt_err_type"),
                mov_rm(Scr2, Scr, 14),
                shl_ri(Scr2, 16),
                shr_ri(Scr2, 16),
                mov_ri(Scr, 109287429922655),
                cmp_rr(Scr2, Scr),
                jcc("ne", "rt_err_type")
            )
    end,
    xa_emit_tg_pvec_fields(Reg, Scr, Scr2, Lok, B2).

%% Emit a heap vector check (tag 5, vec subtag 104/120/152, like the `vec` guard) on `reg` using scratch `scr`.
xa_emit_tg_anyvec(Reg, Scr, Lok, Acc) ->
    xa_asm(
        Acc,
        xa_emit_tg_tag(Reg, Scr, 5),
        mov_rm(Scr, Reg, -5),
        and_ri(Scr, 248),
        cmp_ri(Scr, 104),
        jcc("e", Lok),
        cmp_ri(Scr, 120),
        jcc("e", Lok),
        cmp_ri(Scr, 152),
        jcc("ne", "rt_err_type"),
        label(Lok)
    ).

%% Emit the pvec field checks: `cnt` a non-negative fixnum, `shift` one of 5,10,...,60 (tagged 40..480), `tail` a
%% 32-slot vector and `root` nil or a 32-slot vector; any violation jumps to `rt_err_type`. Local labels derive from
%% the guard's unique label `lok` (a string or a numeric label id).
xa_emit_tg_pvec_fields(Reg, Scr, Scr2, Lok, Acc) ->
    Base = (".Lpv" ++ al_str(Lok)),
    Ls = (Base ++ "s"),
    Lt = (Base ++ "t"),
    Lr = (Base ++ "r"),
    Lr1 = (Base ++ "q"),
    B1 = xa_asm(
        Acc,
        mov_rm(Scr, Reg, 19),
        test_ri(Scr, 7),
        jcc("ne", "rt_err_type"),
        test_rr(Scr, Scr),
        jcc("s", "rt_err_type"),
        mov_rm(Scr, Reg, 27)
    ),
    B2 = xa_emit_tg_pvec_shift_loop(Scr, 40, Ls, B1),
    xa_asm(
        B2,
        jmp("rt_err_type"),
        label(Ls),
        mov_rm(Scr, Reg, 43),
        xa_emit_tg_anyvec(Scr, Scr2, Lt),
        mov_rm(Scr2, Scr, 3),
        cmp_ri(Scr2, 32),
        jcc("ne", "rt_err_type"),
        mov_rm(Scr, Reg, 35),
        cmp_ri(Scr, 7),
        jcc("e", Lr),
        xa_emit_tg_anyvec(Scr, Scr2, Lr1),
        mov_rm(Scr2, Scr, 3),
        cmp_ri(Scr2, 32),
        jcc("ne", "rt_err_type"),
        label(Lr)
    ).

%% Emit `cmp scr, v; je ls` for every tagged shift value v = 40, 80, ..., 480 (shift 5..60 in steps of 5).
xa_emit_tg_pvec_shift_loop(Scr, V, Ls, Acc) ->
    case (V > 480) of
        true -> Acc;
        false -> xa_emit_tg_pvec_shift_loop(Scr, (V + 40), Ls, xa_asm(Acc, cmp_ri(Scr, V), jcc("e", Ls)))
    end.

%% Emit runtime type guards for raw `f64`/`i64` structs, boxed structs (length + tag symbol), and ADTs (variant tag range).
xa_emit_tg_struct(Reg, Scr, Scr2, Pt, Mod, Acc) ->
    Nf = xa_typ_struct_nf(Pt, Mod),
    case is_number(Nf) of
        true -> case al_truthy(xa_raw_f64_struct_p(Pt, Mod)) of
            true -> xa_asm(
                Acc,
                xa_emit_tg_box_sub(Reg, Scr, 120),
                mov_rm(Scr, Reg, -5),
                shr_ri(Scr, 8),
                cmp_ri(Scr, (16 + (Nf * 8))),
                jcc("ne", "rt_err_type"),
                xa_emit_tg_struct_tag(Reg, Scr, Scr2, 3, Pt, Mod)
            );
            false -> case al_truthy(xa_raw_i64_struct_p(Pt, Mod)) of
                true -> xa_asm(
                    Acc,
                    xa_emit_tg_box_sub(Reg, Scr, 152),
                    mov_rm(Scr, Reg, -5),
                    shr_ri(Scr, 8),
                    cmp_ri(Scr, (16 + (Nf * 8))),
                    jcc("ne", "rt_err_type"),
                    xa_emit_tg_struct_tag(Reg, Scr, Scr2, 3, Pt, Mod)
                );
                false -> xa_asm(
                    Acc,
                    xa_emit_tg_box_sub(Reg, Scr, 104),
                    mov_rm(Scr, Reg, 3),
                    cmp_ri(Scr, (Nf + 1)),
                    jcc("ne", "rt_err_type"),
                    xa_emit_tg_struct_tag(Reg, Scr, Scr2, 11, Pt, Mod)
                )
            end
        end;
        false -> case al_truthy(xa_adt_type_p(Pt, Mod)) of
            true -> B1 = xa_emit_tg_box_sub(Reg, Scr, 104, Acc),
            B2 = xa_asm(B1, mov_rm(Scr, Reg, 3)),
            B3 = xa_asm(B2, cmp_ri(Scr, 1)),
            B4 = xa_asm(B3, jcc("b", "rt_err_type")),
            Drec = xa_typ_data_rec(Pt, Mod),
            Base = al_car(Drec),
            Nvars = xa_list_len(al_nth(1, Drec)),
            xa_asm(
                B4,
                mov_rm(Scr, Reg, 11),
                test_ri(Scr, 7),
                jcc("ne", "rt_err_type"),
                cmp_ri(Scr, (Base * 8)),
                jcc("l", "rt_err_type"),
                cmp_ri(Scr, ((Base + Nvars) * 8)),
                jcc("ge", "rt_err_type")
            );
            false -> Acc
        end
    end.

%% Parameter guard of a raw all-i64 struct constructor / -with- updater: the value must be a fixnum or a bignum that fits
%% in 64 bits. A non-integer raises the same "Type error: expected i64, got <type>" as every other typed i64 field
%% (rt_err_i64_r<reg>); a bignum outside the 64-bit range raises one "i64 overflow" message from every entry point.
xa_emit_raw_i64_guard(Reg, Scr, Scr2, Lok, Acc) ->
    Errn = ("rt_err_i64_r" ++ al_str(Reg)),
    Lneg = (Lok ++ "n"),
    xa_asm(
        Acc,
        test_ri(Reg, 7),
        jcc("e", Lok),
        lea_rm(Scr, Reg, -6),
        test_ri(Scr, 7),
        jcc("ne", Errn),
        mov_rm(Scr, Reg, 10),
        cmp_ri(Scr, 2),
        jcc("a", "rt_err_i64raw_ovf"),
        jcc("b", Lok),
        mov_rm(Scr, Reg, 18),
        mov_rm(Scr2, Reg, 2),
        cmp_ri(Scr2, 0),
        jcc("l", Lneg),
        test_rr(Scr, Scr),
        jcc("s", "rt_err_i64raw_ovf"),
        jmp(Lok),
        label(Lneg),
        mov_ri(Scr2, -9223372036854775808),
        cmp_rr(Scr, Scr2),
        jcc("a", "rt_err_i64raw_ovf"),
        label(Lok)
    ).

%% Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters.
xa_tg_parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xa_tg_parse_uint_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))));
                false -> nil
            end
    end.

%% Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal.
xa_tg_parse_uint(S) ->
    case (is_list(S) andalso (al_len(S) > 0)) of
        true -> xa_tg_parse_uint_loop(S, 0, al_len(S), 0);
        false -> nil
    end.

%% Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string.
xa_tg_strip_opt_pfx(S) ->
    case (is_list(S) andalso (al_len(S) >= 5) andalso (al_sub(S, 0, 4) =:= "opt:")) of
        true -> xa_tg_strip_opt_pfx(al_sub(S, 4, al_len(S)));
        false -> S
    end.

%% Non-optional runtime type guard emitter for fixnums, raw i64s, primitives, futures, tuples, vectors, structs, and ADTs.
xa_emit_type_guard_nonopt(Pt, Reg, Scr, Scr2, Lok, Allowbig, Mod, Acc) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> Acc;
        false -> case (Pt =:= 1) of
            true -> case al_truthy(Allowbig) of
                true -> xa_emit_raw_i64_guard(Reg, Scr, Scr2, Lok, Acc);
                false ->
                    B1 = xa_asm(Acc, test_ri(Reg, 7)),
                    xa_asm(B1, jcc("ne", ("rt_err_i64_r" ++ al_str(Reg))))
            end;
            false -> case (Pt =:= "f64") of
                true -> xa_emit_tg_box_sub(Reg, Scr, 216, Acc);
                false -> case (Pt =:= "str") of
                    true -> xa_emit_tg_tag(Reg, Scr, 2, Acc);
                    false -> case (Pt =:= "sym") of
                        true -> xa_emit_tg_tag(Reg, Scr, 3, Acc);
                        false -> case (Pt =:= "pair") of
                            true -> xa_emit_tg_tag(Reg, Scr, 1, Acc);
                            false -> case (Pt =:= "fn") of
                                true -> xa_emit_tg_tag(Reg, Scr, 4, Acc);
                                false -> case (Pt =:= "list") of
                                    true -> xa_asm(Acc, cmp_ri(Reg, 7), jcc("e", Lok), xa_emit_tg_tag(Reg, Scr, 1), label(Lok));
                                    false -> case (Pt =:= "f64-vec") of
                                        true -> xa_emit_tg_box_sub(Reg, Scr, 56, Acc);
                                        false -> case (Pt =:= "i64-vec") of
                                            true -> xa_emit_tg_box_sub(Reg, Scr, 136, Acc);
                                            false -> case (Pt =:= "f32-vec") of
                                                true -> xa_emit_tg_box_sub(Reg, Scr, 88, Acc);
                                                false -> case (Pt =:= "i32-vec") of
                                                    true -> xa_emit_tg_box_sub(Reg, Scr, 184, Acc);
                                                    false -> case (Pt =:= "u8-vec") of
                                                        true -> xa_emit_tg_box_sub(Reg, Scr, 248, Acc);
                                                        false -> case (Pt =:= "map") of
                                                            true -> xa_emit_tg_box_sub(Reg, Scr, 168, Acc);
                                                            false -> case (Pt =:= "slice") of
                                                                true -> xa_emit_tg_box_sub(Reg, Scr, 200, Acc);
                                                                false -> case (Pt =:= "pid") of
                                                                    true -> xa_emit_tg_box_sub(Reg, Scr, 72, Acc);
                                                                    false -> case (Pt =:= "future") of
                                                                        true -> xa_emit_tg_box_sub(Reg, Scr, 176, Acc);
                                                                        false -> case (Pt =:= "vec") of
                                                                            true -> xa_asm(
                                                                                Acc,
                                                                                xa_emit_tg_tag(Reg, Scr, 5),
                                                                                mov_rm(Scr, Reg, -5),
                                                                                and_ri(Scr, 248),
                                                                                cmp_ri(Scr, 104),
                                                                                jcc("e", Lok),
                                                                                cmp_ri(Scr, 120),
                                                                                jcc("e", Lok),
                                                                                cmp_ri(Scr, 152),
                                                                                jcc("ne", "rt_err_type"),
                                                                                label(Lok)
                                                                            );
                                                                            false -> case (Pt =:= "pvec") of
                                                                                true -> xa_emit_tg_pvec(Reg, Scr, Scr2, Lok, Mod, Acc);
                                                                                false -> case (is_list(Pt) andalso (al_len(Pt) >= 5) andalso (al_sub(Pt, 0, 4) =:= "tup:")) of
                                                                                    true -> N = xa_tg_parse_uint(al_sub(Pt, 4, al_len(Pt))),
                                                                                    case (N =:= nil orelse N =:= []) of
                                                                                        true -> Acc;
                                                                                        false ->
                                                                                            xa_asm(
                                                                                                Acc,
                                                                                                xa_emit_tg_box_sub(Reg, Scr, 104),
                                                                                                mov_rm(Scr, Reg, 3),
                                                                                                cmp_ri(Scr, N),
                                                                                                jcc("ne", "rt_err_type")
                                                                                            )
                                                                                    end;
                                                                                    false -> case is_list(Pt) of
                                                                                        true -> xa_emit_tg_struct(Reg, Scr, Scr2, Pt, Mod, Acc);
                                                                                        false -> Acc
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Core emitter for declared parameter/return runtime type guards across fixnums, raw i64s, primitives, futures, tuples, optionals, vectors, structs, and ADTs.
xa_emit_type_guard_core(Pt, Reg, Scr, Scr2, Lok, Allowbig, Mod, Acc) ->
    case (is_list(Pt) andalso (al_len(Pt) >= 5) andalso (al_sub(Pt, 0, 4) =:= "opt:")) of
        true ->
            Inner = xa_tg_strip_opt_pfx(Pt),
            case ((Inner =:= "") orelse (Inner =:= "any") orelse (Inner =:= "bool")) of
                true -> Acc;
                false ->
                    InnerPt = case (Inner =:= "i64") of
                        true -> 1;
                        false -> Inner
                    end,
                    InnerLok = case is_list(Lok) of
                        true -> (Lok ++ "o");
                        false -> al_wrap((Lok + 536870912))
                    end,
                    B1 = xa_asm(Acc, cmp_ri(Reg, 7), jcc("e", Lok)),
                    B2 = xa_emit_type_guard_nonopt(InnerPt, Reg, Scr, Scr2, InnerLok, nil, Mod, B1),
                    xa_asm(B2, label(Lok))
            end;
        false -> xa_emit_type_guard_nonopt(Pt, Reg, Scr, Scr2, Lok, Allowbig, Mod, Acc)
    end.

%% Emit a labeled runtime type guard for a single function parameter at entry, choosing non-clobbering scratch registers.
xa_emit_param_type_guard(Pt, Reg, Idx, Flbl, Allowbig, Mod, Acc) ->
    case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
        true -> Acc;
        false ->
            Scr = case (Reg =:= 0) of
                true -> 11;
                false -> 0
            end,
            Scr2 = case (Reg =:= 0) of
                true -> 7;
                false -> 11
            end,
            Lok = xa_cat3(Flbl, "_tg", al_str(Idx)),
            xa_emit_type_guard_core(Pt, Reg, Scr, Scr2, Lok, Allowbig, Mod, Acc)
    end.

%% Detect whether a call-free `-O2` self-TCO function allocates parameters into caller-saved `r8`/`r9`/`r11` (and not leaf `r10`).
xa_parlocs_has_ext_nonleaf_p(Parlocs, Hasext, Has10) ->
    case (Parlocs =:= nil orelse Parlocs =:= []) of
        true -> case al_truthy(Hasext) of true -> (Has10 =:= nil orelse Has10 =:= []); false -> nil end;
        false ->
            Loc = al_car(Parlocs),
            case (al_car(Loc) =:= 0) of
                true ->
                    R = al_nth(1, Loc),
                    Nh10 = case Has10 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (R =:= 10) end,
                    Nhext = case Hasext of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((R =:= 8) orelse (R =:= 9) orelse (R =:= 11))
                    end,
                    xa_parlocs_has_ext_nonleaf_p(al_cdr(Parlocs), Nhext, Nh10);
                false -> xa_parlocs_has_ext_nonleaf_p(al_cdr(Parlocs), Hasext, Has10)
            end
    end.

%% Run all parameter entry type guards on System V argument registers before moving arguments into their home locations.
xa_emit_param_guards_pass(Ptypes, Idx, Flbl, Allowbig, Mod, Acc, Arity) ->
    case (Idx >= Arity) of
        true -> Acc;
        false ->
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            Reg = xa_arg_reg(Idx),
            B1 = xa_emit_param_type_guard(Pt, Reg, Idx, Flbl, Allowbig, Mod, Acc),
            xa_emit_param_guards_pass(Rpt, (Idx + 1), Flbl, Allowbig, Mod, B1, Arity)
    end.

%% Map parameter index to its staged source register (`r10` for arg 4, `rax` for arg 5) when `r8`/`r9` are used as parameter homes.
xa_cf_src_reg(Idx) ->
    case (Idx =:= 4) of
        true -> 10;
        false -> case (Idx =:= 5) of
            true -> 0;
            false -> xa_arg_reg(Idx)
        end
    end.

%% Move staged arguments into their call-free extended parameter homes after preserving `r8`/`r9`.
xa_emit_param_stores_cf(Parlocs, Idx, Acc) ->
    case (Parlocs =:= nil orelse Parlocs =:= []) of
        true -> Acc;
        false ->
            B1 = xa_emit_store_loc_acc(al_car(Parlocs), xa_cf_src_reg(Idx), Acc),
            xa_emit_param_stores_cf(al_cdr(Parlocs), (Idx + 1), B1)
    end.

%% Emit function-entry parameter type guards and stores from System V regs (0..5) and thread-local extra-arg slots (`gs:[512+]`).
xa_emit_param_entry_typed(Parlocs, Ptypes, Idx, Flbl, Allowbig, Mod, Acc) ->
    case ((Idx =:= 0) andalso
        (xa_list_len(Parlocs) =< 6) andalso
        al_truthy(xa_parlocs_has_ext_nonleaf_p(Parlocs, nil, nil))) of
        true -> Arity = xa_list_len(Parlocs),
        B1 = xa_emit_param_guards_pass(Ptypes, 0, Flbl, Allowbig, Mod, Acc, Arity),
        B2 = case (Arity >= 5) of
            true -> xa_asm(B1, mov_rr(10, 8));
            false -> B1
        end,
        B3 = case (Arity >= 6) of
            true -> xa_asm(B2, mov_rr(0, 9));
            false -> B2
        end,
        xa_emit_param_stores_cf(Parlocs, 0, B3);
        false -> case (Parlocs =:= nil orelse Parlocs =:= []) of
            true -> Acc;
            false -> Loc = al_car(Parlocs),
            Pt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> 0;
                false -> al_car(Ptypes)
            end,
            Rpt = case (Ptypes =:= nil orelse Ptypes =:= []) of
                true -> nil;
                false -> al_cdr(Ptypes)
            end,
            case (Idx < 6) of
                true ->
                    Reg = xa_arg_reg(Idx),
                    _Th1 = Acc,
                    _Th2 = xa_emit_param_type_guard(Pt, Reg, Idx, Flbl, Allowbig, Mod, _Th1),
                    _Th3 = xa_emit_store_loc_acc(Loc, Reg, _Th2),
                    xa_emit_param_entry_typed(al_cdr(Parlocs), Rpt, (Idx + 1), Flbl, Allowbig, Mod, _Th3);
                false ->
                    Xidx = (Idx - 6),
                    case (Xidx >= 1024) of
                        true -> error("Too many function parameters (max 1030)");
                        false ->
                            X8 = (Xidx * 8),
                            Xoff = (512 + X8),
                            xa_asm(
                                Acc,
                                mov_rgs(11, 0),
                                mov_rm(0, 11, Xoff),
                                xa_emit_param_type_guard(Pt, 0, Idx, Flbl, Allowbig, Mod),
                                xa_emit_store_loc_acc(Loc, 0),
                                xa_emit_param_entry_typed(al_cdr(Parlocs), Rpt, (Idx + 1), Flbl, Allowbig, Mod)
                            )
                    end
            end
        end
    end.

%% Emit unchecked function-entry parameter stores (used by `$u` unchecked entries after guards already ran).
xa_emit_param_entry(Parlocs, Idx, Acc) ->
    xa_emit_param_entry_typed(Parlocs, nil, Idx, "", nil, nil, Acc).

%% Append a single parameter-entry move into a GPR, unboxed XMM (`movsd [reg+3]`), `rsp`-relative slot, or `rbp` frame slot.
xa_emit_store_loc_acc(Loc, Reg, Acc) ->
    Kind = al_car(Loc),
    Idx = al_nth(1, Loc),
    case (Kind =:= 0) of
        true -> xa_asm(Acc, mov_rr(Idx, Reg));
        false -> case (Kind =:= 3) of
            true -> al_cons([95, Idx, Reg, 3], Acc);
            false -> case (Kind =:= 4) of
                true -> xa_asm(Acc, mov_mr(4, (Idx * 8), Reg));
                false -> xa_asm(Acc, mov_mr(5, xa_slot_off(Idx), Reg))
            end
        end
    end.

%% Clear the thread-local extra-argument count (`gs:[200]`) after copying arguments beyond index 5.
xa_emit_reset_extra(Arity, Acc) ->
    case (Arity =< 6) of
        true -> Acc;
        false ->
            Buf = xa_asm(Acc, mov_ri(0, 0)),
            xa_asm(Buf, mov_gsr(200, 0))
    end.

%% Look up a function's original uninstrumented body in the module table (used when `--trace` wraps the compiled body).
xa_orig_fn_body(Fname, Body, Mod) ->
    case (al_len(Fname) =:= 0) of
        true -> Body;
        false ->
            Fhit = xa_sb_get(Fname, xa_cmod_xcmfuns(Mod)),
            case (Fhit =:= nil orelse Fhit =:= []) of
                true -> Body;
                false -> al_nth(3, al_cdr(Fhit))
            end
    end.

%% Check whether a single-expression body is an internal `__xa_raw_i64_ref` getter (which may return a bignum outside fixnum range).
xa_body_is_raw_i64_ref_p(Body) ->
    case ((is_list(Body) andalso Body =/= []) andalso al_null(al_cdr(Body))) of
        true ->
            E = al_car(Body),
            ((is_list(E) andalso E =/= []) andalso
                is_atom(al_car(E)) andalso
                (al_str(al_car(E)) =:= "__xa_raw_i64_ref"));
        false -> nil
    end.

%% Check whether a named function is a raw `i64` struct field getter whose return value can promote to a bignum.
xa_fn_returns_raw_i64_p(Fname, Mod) ->
    Fhit = xa_sb_get(Fname, xa_cmod_xcmfuns(Mod)),
    case (Fhit =:= nil orelse Fhit =:= []) of
        true -> nil;
        false -> xa_body_is_raw_i64_ref_p(al_nth(3, al_cdr(Fhit)))
    end.

%% Identify generated raw `i64` struct constructors and `-with-` updaters whose `i64` parameters accept 64-bit bignums.
xa_body_is_raw_i64_ctor_p(Fname, Body, Mod) ->
    case al_null(xa_raw_i64_struct_p(xa_typ_fn_ret(Fname, Mod), Mod)) of
        true -> nil;
        false -> case ((is_list(Body) andalso Body =/= []) andalso al_null(al_cdr(Body))) of
            true -> E = al_car(Body),
            case ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E))) of
                true ->
                    Hn = al_str(al_car(E)),
                    case (Hn =:= "__xa_raw_i64_struct") of
                        true -> true;
                        false -> case (Hn =:= "vec-set") of
                            true -> ((xa_list_len(al_cdr(E)) =:= 3) andalso
                                is_atom(al_nth(1, E)) andalso
                                is_number(al_nth(2, E)) andalso
                                is_atom(al_nth(3, E)));
                            false -> nil
                        end
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Seed the initial static type/fixnum table for function parameters from inferred fixnum flags and declared parameter types.
xa_seed_param_fix_loop(Pnames, Flags, Typs, Mset, Allowbig, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Acc;
        false ->
            Pn = al_car(Pnames),
            FpFlag = case (Flags =:= nil orelse Flags =:= []) of
                true -> 0;
                false -> al_car(Flags)
            end,
            DeclType = case (Typs =:= nil orelse Typs =:= []) of
                true -> nil;
                false -> al_car(Typs)
            end,
            RemFlags = case (Flags =:= nil orelse Flags =:= []) of
                true -> nil;
                false -> al_cdr(Flags)
            end,
            RemTyps = case (Typs =:= nil orelse Typs =:= []) of
                true -> nil;
                false -> al_cdr(Typs)
            end,
            Ismut = (not al_null(xa_avl_get(Pn, Mset))),
            Val = case al_truthy(Ismut) of
                true -> 0;
                false -> case ((not (DeclType =:= nil orelse DeclType =:= [])) andalso (not (DeclType =:= 0))) of
                    true -> case (al_truthy(Allowbig) andalso (DeclType =:= 1)) of
                        true -> 0;
                        false -> DeclType
                    end;
                    false -> case ((FpFlag =:= 1) andalso (Allowbig =:= nil orelse Allowbig =:= [])) of
                        true -> 1;
                        false -> 0
                    end
                end
            end,
            Ent = al_cons(Pn, Val),
            xa_seed_param_fix_loop(al_cdr(Pnames), RemFlags, RemTyps, Mset, Allowbig, al_cons(Ent, Acc))
    end.

%% Seed initial FBIP unique-ownership entries (`__u:<param>`) at arena depth 0 for immutable `!`-annotated parameters.
xa_seed_uniq_param_fix_loop(Pnames, Puniqs, Mset, Acc) ->
    case ((Pnames =:= nil orelse Pnames =:= []) orelse (Puniqs =:= nil orelse Puniqs =:= [])) of
        true -> Acc;
        false ->
            Pn = al_car(Pnames),
            Ub = al_car(Puniqs),
            Nacc = case ((not (Ub =:= nil orelse Ub =:= [])) andalso al_null(xa_avl_get(Pn, Mset))) of
                true -> al_cons([("__u:" ++ Pn) | al_cons(Ub, 0)], Acc);
                false -> Acc
            end,
            xa_seed_uniq_param_fix_loop(al_cdr(Pnames), al_cdr(Puniqs), Mset, Nacc)
    end.

%% Look up a function's uniqueness signature in `utbl` and add its unique-parameter entries to the initial fix map.
xa_seed_uniq_param_fix(Fname, Pnames, Mset, Mod, Acc) ->
    Uhit = xa_uq_utbl_get(Fname, xa_cmod_utbl(Mod)),
    case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
        true -> Acc;
        false -> xa_seed_uniq_param_fix_loop(Pnames, al_car(al_cdr(Uhit)), Mset, Acc)
    end.

%% Build the complete initial flow-sensitive type and uniqueness fact table for compiling a function body.
xa_seed_param_fix(Fname, Pnames, Mset, Allowbig, Mod) ->
    case (al_len(Fname) =:= 0) of
        true -> nil;
        false ->
            Hit = xa_sb_get(Fname, xa_cmod_xcmfixparams(Mod)),
            Flags = case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> al_cdr(Hit)
            end,
            Typs = xa_typ_fn_params(Fname, Mod),
            Base = case ((Flags =:= nil orelse Flags =:= []) andalso (Typs =:= nil orelse Typs =:= [])) of
                true -> nil;
                false -> xa_seed_param_fix_loop(Pnames, Flags, Typs, Mset, Allowbig, nil)
            end,
            xa_seed_uniq_param_fix(Fname, Pnames, Mset, Mod, Base)
    end.

%% Construct a placeholder lexical environment for a parameter list to support static return-type and call-free pre-checks.
xa_mk_dummy_env(Pnames, Acc) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> Acc;
        false -> xa_mk_dummy_env(al_cdr(Pnames), al_cons([al_car(Pnames) | [0, 0, 0]], Acc))
    end.

%% Determine whether a function needs a runtime return-type guard or whether static inference already proves its declared return type.
xa_fn_ret_guard_type(Fname, Params, Body, Origbody, Mset, Allowbig, Mod) ->
    case ((al_len(Fname) =:= 0) orelse (Body =:= nil orelse Body =:= [])) of
        true -> nil;
        false ->
            Rt = xa_typ_fn_ret(Fname, Mod),
            case ((Rt =:= nil orelse Rt =:= []) orelse (Rt =:= 0) orelse (Rt =:= "bool")) of
                true -> nil;
                false -> case ((Rt =:= 1) andalso al_truthy(xa_body_is_raw_i64_ref_p(Origbody))) of
                    true -> nil;
                    false -> Pnames = xa_param_names_list(Params, nil),
                    Pfix = xa_seed_param_fix(Fname, Pnames, Mset, Allowbig, Mod),
                    Env = xa_mk_dummy_env(Pnames, nil),
                    Tctx = make_xa_fnctx(Fname, "", Env, nil, 0, 0, nil, nil, Pnames, Mset, nil, nil, 0, Pfix),
                    Bty = xa_expr_type(xa_type_last_expr(Body), Tctx, Mod),
                    case (Bty =:= Rt) of
                        true -> nil;
                        false -> Rt
                    end
                end
            end
    end.

%% Predicate checking whether calling/inlining a function requires enforcing a runtime return-type guard.
xa_fn_needs_ret_guard_p(Fname, Mod) ->
    Rt = xa_typ_fn_ret(Fname, Mod),
    case ((Rt =:= nil orelse Rt =:= []) orelse (Rt =:= 0) orelse (Rt =:= "bool")) of
        true -> nil;
        false ->
            Fhit = xa_sb_get(Fname, xa_cmod_xcmfuns(Mod)),
            case (Fhit =:= nil orelse Fhit =:= []) of
                true -> nil;
                false ->
                    Frec = al_cdr(Fhit),
                    Params = al_nth(2, Frec),
                    Body = al_nth(3, Frec),
                    Mset = al_nth(2, xa_analyze_fn_body_with(Params, Body)),
                    Allowbig = xa_body_is_raw_i64_ctor_p(Fname, Body, Mod),
                    (not al_null(xa_fn_ret_guard_type(Fname, Params, Body, Body, Mset, Allowbig, Mod)))
            end
    end.

%% Emit function-entry profiling instrumentation incrementing the call counter and recording entry RDTSC at `[rsp]`.
xa_emit_prof_entry(Fname, Mod, Acc) ->
    case al_null(xa_cmod_xcmprof(Mod)) of
        true -> Acc;
        false -> case (al_len(Fname) =:= 0) of
            true -> Acc;
            false -> Hit = xa_sb_get(Fname, xa_cmod_xcmfuns(Mod)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> Acc;
                false ->
                    Fid = al_car(al_cdr(Hit)),
                    Clbl = xa_cat3("xpc_", al_str(Fid), "_c"),
                    xa_asm(
                        Acc,
                        mov_rrip(10, Clbl),
                        add_ri(10, 1),
                        mov_ripr(Clbl, 10),
                        rdtsc(),
                        shl_ri(2, 32),
                        or_rr(0, 2),
                        mov_mr(4, 0, 0)
                    )
            end
        end
    end.

%% Emit function-entry sandbox fuel decrement and stack-limit check into an accumulator.
xa_emit_sandbox_fuel(Mod, Acc) ->
    case al_null(xa_cmod_sandbox_p(Mod)) of
        true -> Acc;
        false ->
            xa_asm(
                Acc,
                mov_rgs(0, 328),
                sub_ri(0, 1),
                mov_gsr(328, 0),
                jcc("l", "rt_sandbox_fuel_err"),
                mov_rgs(0, 504),
                cmp_rr(4, 0),
                jcc("be", "rt_sb_stack_err")
            )
    end.

%% Emit a non-sandbox stack-overflow check comparing `rsp` against `gs:[504]` at function entry.
xa_emit_prologue_stack_guard(Mod, Acc) ->
    case al_truthy(xa_cmod_sandbox_p(Mod)) of
        true -> Acc;
        false -> xa_asm(Acc, mov_rgs(11, 504), cmp_rr(4, 11), jcc("be", "rt_sb_stack_err"))
    end.

%% Sandbox stack budget: reject huge frames (> 4096 slots) at compile time and before the frame
%% is built check that rsp minus the frame size stays above gs:[65472] (the 16 MiB sandbox stack
%% limit published by rt_b_xa_jit_sandbox); r11 is dead at function entry.
xa_emit_sandbox_stackchk(Mod, Nslots, Acc) ->
    case al_null(xa_cmod_sandbox_p(Mod)) of
        true -> Acc;
        false -> case (Nslots > 4096) of
            true -> error("Sandbox frame size limit exceeded");
            false -> xa_asm(
                Acc,
                mov_rgs(11, 65472),
                add_ri(11, (8 * (Nslots + 4))),
                cmp_rr(4, 11),
                jcc("be", "rt_sb_stack_err")
            )
        end
    end.

%% Dispatch a non-leaf function or lambda to `xa-compile-fn-setup` (reserving frame slot 0 for a lambda's closure pointer).
xa_compile_fn_nonleaf(Flbl, Fname, Params, Body, Fspecs, Islam, Boxed, Cset, Mset, Mod) ->
    case al_truthy(Islam) of
        true -> xa_compile_fn_setup(Flbl, Fname, Params, Body, Fspecs, true, Boxed, Cset, Mset, 1, Mod);
        false -> xa_compile_fn_setup(Flbl, Fname, Params, Body, Fspecs, nil, Boxed, Cset, Mset, 0, Mod)
    end.

%% Extract the list of captured free-variable names from a lambda's `(name . boxed)` free-variable spec list.
xa_fspecs_names(Fspecs, Acc) ->
    case (Fspecs =:= nil orelse Fspecs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_fspecs_names(al_cdr(Fspecs), al_cons(al_car(al_car(Fspecs)), Acc))
    end.

%% Partition a `$f64` ABI function's parameters into GPR parameters and unboxed XMM `f64` parameters with their ABI indices.
xa_f64abi_split_params(Params, Ptypes, Idx, Gidx, Fidx, Gprs, F64s) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(lists:reverse(Gprs), lists:reverse(F64s));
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
            case (Pt =:= "f64") of
                true ->
                    xa_f64abi_split_params(
                        al_cdr(Params),
                        Rpt,
                        (Idx + 1),
                        Gidx,
                        (Fidx + 1),
                        Gprs,
                        al_cons([Pn, Idx, Fidx], F64s)
                    );
                false ->
                    xa_f64abi_split_params(
                        al_cdr(Params),
                        Rpt,
                        (Idx + 1),
                        (Gidx + 1),
                        Fidx,
                        al_cons([Pn, Pt, Idx, Gidx], Gprs),
                        F64s
                    )
            end
    end.

%% Allocate `rsp`-relative slots for unboxed `f64` parameters and emit entry stores from `xmm0..k-1`.
xa_f64abi_bind_f64s(F64s, Slot, Env, Fix, Acc) ->
    case (F64s =:= nil orelse F64s =:= []) of
        true -> [Env, Fix, Slot, Acc];
        false ->
            It = al_car(F64s),
            Pn = al_nth(0, It),
            Fidx = al_nth(2, It),
            Loc = [4, Slot, 0],
            Nacc = xa_asm(Acc, movsd_mx(4, (Slot * 8), Fidx)),
            xa_f64abi_bind_f64s(
                al_cdr(F64s),
                (Slot + 1),
                al_cons(al_cons(Pn, Loc), Env),
                al_cons(al_cons(Pn, "f64"), Fix),
                Nacc
            )
    end.

%% Allocate `rsp`-relative slots for GPR parameters of a `$f64` ABI function and emit entry stores from System V regs.
xa_f64abi_bind_gprs(Gprs, Slot, Env, Fix, Acc) ->
    case (Gprs =:= nil orelse Gprs =:= []) of
        true -> [Env, Fix, Slot, Acc];
        false ->
            It = al_car(Gprs),
            Pn = al_nth(0, It),
            Pt = al_nth(1, It),
            Gidx = al_nth(3, It),
            Loc = [4, Slot, 0],
            Ft = case ((Pt =:= nil orelse Pt =:= []) orelse (Pt =:= 0) orelse (Pt =:= "bool")) of
                true -> 0;
                false -> Pt
            end,
            Nacc = xa_asm(Acc, mov_mr(4, (Slot * 8), xa_arg_reg(Gidx))),
            xa_f64abi_bind_gprs(
                al_cdr(Gprs),
                (Slot + 1),
                al_cons(al_cons(Pn, Loc), Env),
                al_cons(al_cons(Pn, Ft), Fix),
                Nacc
            )
    end.

%% Build the parameter-location vector in source parameter order from a `$f64` ABI lexical environment.
xa_f64abi_order_parlocs(Params, Env, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Loc = xa_lex_lookup(al_str(al_car(Params)), Env),
            xa_f64abi_order_parlocs(al_cdr(Params), Env, al_cons(Loc, Acc))
    end.

%% Emit the boxed-wrapper stub instructions unboxing tagged `f64` arguments into `xmm0..k-1` before calling `$f64`.
xa_f64abi_emit_unbox_f64s(F64s, Acc) ->
    case (F64s =:= nil orelse F64s =:= []) of
        true -> Acc;
        false ->
            It = al_car(F64s),
            Oidx = al_nth(1, It),
            Fidx = al_nth(2, It),
            xa_f64abi_emit_unbox_f64s(al_cdr(F64s), xa_asm(Acc, movsd_xm(Fidx, xa_arg_reg(Oidx), 3)))
    end.

%% Compact remaining GPR arguments into contiguous System V registers for the boxed-to-`$f64` wrapper stub.
xa_f64abi_emit_pack_gprs(Gprs, Acc) ->
    case (Gprs =:= nil orelse Gprs =:= []) of
        true -> Acc;
        false ->
            It = al_car(Gprs),
            Oidx = al_nth(2, It),
            Gidx = al_nth(3, It),
            Nacc = case (Oidx =:= Gidx) of
                true -> Acc;
                false -> xa_asm(Acc, mov_rr(xa_arg_reg(Gidx), xa_arg_reg(Oidx)))
            end,
            xa_f64abi_emit_pack_gprs(al_cdr(Gprs), Nacc)
    end.

%% Scan compiled `$f64` ABI IR for `call` instructions (opcode 9) to decide whether 16-byte stack alignment padding is needed.
xa_f64abi_ir_has_calls_p(Insts) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Insts)) =:= 9) of
            true -> true;
            false -> xa_f64abi_ir_has_calls_p(al_cdr(Insts))
        end
    end.

%% Emit deferred tail-call trampolines that deallocate the frameless `$f64` stack frame before jumping to callee `$f64` entries.
xa_f64abi_emit_thunks(Thunks, Framesz, Acc) ->
    case (Thunks =:= nil orelse Thunks =:= []) of
        true -> Acc;
        false ->
            It = al_car(Thunks),
            B1 = xa_asm(Acc, label(al_car(It))),
            xa_asm(
                case (Framesz > 0) of
                    true -> xa_asm(B1, add_ri(4, Framesz));
                    false -> B1
                end,
                jmp(al_cdr(It)),
                xa_f64abi_emit_thunks(al_cdr(Thunks), Framesz)
            )
    end.

%% Compile an `-O2` dual-entry `$f64` function: guarded boxed wrapper (`flbl`/`flbl$u`) plus unboxed XMM body (`flbl$f64`).
xa_compile_f64abi_fn(Flbl, Fname, Params, Body, Mod) ->
    Ptypes = xa_typ_fn_params(Fname, Mod),
    Arity = xa_list_len(Params),
    Pnames = xa_param_names_list(Params, nil),
    Sp = xa_f64abi_split_params(Params, Ptypes, 0, 0, 0, nil, nil),
    Gprs = al_car(Sp),
    F64s = al_cdr(Sp),
    Bf = xa_f64abi_bind_f64s(F64s, 0, nil, nil, nil),
    Bg = xa_f64abi_bind_gprs(Gprs, al_nth(2, Bf), al_nth(0, Bf), al_nth(1, Bf), al_nth(3, Bf)),
    Env1 = al_nth(0, Bg),
    Pfix = xa_seed_uniq_param_fix(Fname, Pnames, nil, Mod, al_nth(1, Bg)),
    Nslot0 = al_nth(2, Bg),
    Psavecode = lists:reverse(al_nth(3, Bg)),
    Parlocs = xa_f64abi_order_parlocs(Params, Env1, nil),
    Bodylbl = (Flbl ++ "$f64_body"),
    Retlbl = (Flbl ++ "$f64_ret"),
    Ctx0 = make_xa_fnctx(
        Fname,
        Bodylbl,
        Env1,
        Parlocs,
        Nslot0,
        Nslot0,
        nil,
        nil,
        Pnames,
        nil,
        nil,
        nil,
        0,
        Pfix
    ),
    Savedcode = xa_cmod_xcmcode(Mod),
    Savedcold = xa_cmod_xcmcold(Mod),
    Bmod0 = xa_cmod_upd(Mod, ':code', nil, ':cold', nil),
    Res = xa_cg_f64abi_fn(Body, Retlbl, Ctx0, Bmod0),
    Ctxf = al_car(Res),
    Thunks = al_nth(1, Res),
    Bmod1 = al_nth(2, Res),
    Bodycode = lists:reverse(xa_cmod_xcmcode(Bmod1)),
    Coldcode = lists:reverse(xa_cmod_xcmcold(Bmod1)),
    Mx = xa_fnctx_xfcmaxslot(Ctxf),
    Hascalls = case xa_f64abi_ir_has_calls_p(Bodycode) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_f64abi_ir_has_calls_p(Coldcode)
    end,
    Slots = case (al_truthy(Hascalls) andalso (al_mod(Mx, 2) =:= 0)) of
        true -> (Mx + 1);
        false -> Mx
    end,
    Framesz = (Slots * 8),
    F64lbl = (Flbl ++ "$f64"),
    Buf = xa_asm(Savedcode, label(Flbl)),
    Buf_1 = xa_emit_param_guards_pass(Ptypes, 0, Flbl, nil, Bmod1, Buf, Arity),
    Buf_2 = xa_asm(Buf_1, label((Flbl ++ "$u"))),
    Buf_3 = xa_f64abi_emit_unbox_f64s(F64s, Buf_2),
    Buf_4 = xa_f64abi_emit_pack_gprs(Gprs, Buf_3),
    Buf_5 = xa_asm(Buf_4, sub_ri(4, 8)),
    Buf_6 = xa_asm(Buf_5, call(F64lbl)),
    Buf_7 = xa_asm(Buf_6, add_ri(4, 8)),
    Buf_8 = xa_asm(Buf_7, jmp("rt_f64_box")),
    Buf_9 = xa_asm(Buf_8, align16()),
    Buf_10 = xa_asm(Buf_9, label(F64lbl)),
    Buf_11 = xa_emit_prologue_stack_guard(Bmod1, Buf_10),
    Buf_12 = case (Framesz > 0) of
        true -> xa_asm(Buf_11, sub_ri(4, Framesz));
        false -> Buf_11
    end,
    Buf_13 = xa_rev_prepend(Psavecode, Buf_12),
    Buf_14 = xa_asm(Buf_13, label(Bodylbl)),
    Buf_15 = xa_rev_prepend(Bodycode, Buf_14),
    Buf_16 = xa_asm(Buf_15, label(Retlbl)),
    Buf_17 = case (Framesz > 0) of
        true -> xa_asm(Buf_16, add_ri(4, Framesz));
        false -> Buf_16
    end,
    Buf_18 = xa_asm(Buf_17, ret()),
    Buf_19 = xa_f64abi_emit_thunks(lists:reverse(Thunks), Framesz, Buf_18),
    Buf_20 = xa_rev_prepend(Coldcode, Buf_19),
    xa_cmod_upd(Bmod1, ':code', Buf_20, ':cold', Savedcold, ':o2', xa_cmod_xcmo2(Mod)).

%% Top-level function/lambda compiler routing to charstr stubs, `$f64` dual-entry, leaf (`-O1`/`-O2`), or full frame setup.
xa_compile_fn_common(Flbl, Fname, Params, Body, Fspecs, Islam, Mod) ->
    case (Fname =:= "xa-std-lparen") of
        true -> xa_emit_charstr_fn(Flbl, 33600, Mod);
        false -> case (Fname =:= "xa-std-rparen") of
            true -> xa_emit_charstr_fn(Flbl, 33608, Mod);
            false -> Fres = xa_analyze_fn_body_with(xa_append_fast(Params, xa_fspecs_names(Fspecs, nil)), Body),
            Boxed = al_car(Fres),
            Cset = al_nth(1, Fres),
            Mset = al_nth(2, Fres),
            case al_null((Boxed =:= nil orelse Boxed =:= [])) of
                true -> error("Pure error: TAG_CELL mutable closure box is not supported");
                false -> case al_truthy(xa_cmod_sandbox_p(Mod)) of
                    true -> xa_compile_fn_nonleaf(Flbl, Fname, Params, Body, Fspecs, Islam, Boxed, Cset, Mset, Mod);
                    false -> Profon = case al_truthy(xa_cmod_xcmprof(Mod)) of true -> (al_len(Fname) > 0); false -> nil end,
                    case ((Profon =:= nil orelse Profon =:= []) andalso
                        al_truthy(xa_cmod_o2_p(Mod)) andalso
                        (Islam =:= nil orelse Islam =:= []) andalso
                        (Boxed =:= nil orelse Boxed =:= []) andalso
                        (Cset =:= nil orelse Cset =:= []) andalso
                        (al_len(xa_cmod_xcmobjpfx(Mod)) =:= 0) andalso
                        al_null(xa_cmod_retguard(Mod)) andalso
                        al_null(xa_cmod_contracts_p(Mod)) andalso
                        al_truthy(xa_o2_fn_f64abi_p(Fname, Mod))) of
                        true -> xa_compile_f64abi_fn(Flbl, Fname, Params, Body, Mod);
                        false ->
                            Isxmm = xa_xmm_tco_eligible_p(Fname, Params, Body, Mset, Boxed, Mod),
                            case ((Profon =:= nil orelse Profon =:= []) andalso al_truthy(xa_cmod_o2_p(Mod))) of
                                true ->
                                    case ((Isxmm =:= nil orelse Isxmm =:= []) andalso
                                        al_truthy(xa_is_leaf_fn_o2_p(Fname, Params, Body, Mset, Cset, Islam, xa_cmod_xcmfuns(Mod)))) of
                                        true -> xa_compile_leaf_fn_o2(Flbl, Fname, Params, Body, Mod);
                                        false -> xa_compile_fn_nonleaf(Flbl, Fname, Params, Body, Fspecs, Islam, Boxed, Cset, Mset, Mod)
                                    end;
                                false ->
                                    Isleaf = case (Profon =:= nil orelse Profon =:= []) of
                                        true ->
                                            case (Isxmm =:= nil orelse Isxmm =:= []) of
                                                true ->
                                                    xa_is_leaf_fn_p(Params, Body, Mset, Cset, Islam, xa_cmod_xcmfuns(Mod));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end,
                                    case al_truthy(Isleaf) of
                                        true -> xa_compile_leaf_fn(Flbl, Fname, Params, Body, Mod);
                                        false -> xa_compile_fn_nonleaf(Flbl, Fname, Params, Body, Fspecs, Islam, Boxed, Cset, Mset, Mod)
                                    end
                            end
                    end
                end
            end
        end
    end.

%% Encode an optional return-type guard into the module's `o2` metadata word for expression codegen.
xa_o2_retguard_o2val(Rg, Mod) ->
    case (Rg =:= nil orelse Rg =:= []) of
        true -> xa_cmod_xcmo2(Mod);
        false -> xa_cmod_xcmo2(xa_cmod_set_retguard(Mod, Rg))
    end.

%% Compile a frameless `-O1` leaf function using scratch registers `r9`/`r10`/`r11` without building an `rbp` stack frame.
xa_compile_leaf_fn(Flbl, Fname, Params, Body, Mod) ->
    Lregs = [9, 10, 11],
    Pas = xa_assign_params(Params, Lregs, nil, 0, nil, nil),
    Env1 = al_car(Pas),
    Parlocs = al_nth(1, Pas),
    Pnames = xa_param_names_list(Params, nil),
    Origbody = xa_orig_fn_body(Fname, Body, Mod),
    Allowbig = xa_body_is_raw_i64_ctor_p(Fname, Origbody, Mod),
    Pfix = xa_seed_param_fix(Fname, Pnames, nil, Allowbig, Mod),
    Rg = xa_fn_ret_guard_type(Fname, Params, Body, Origbody, nil, Allowbig, Mod),
    Ctx0 = make_xa_fnctx(Fname, "", Env1, Parlocs, 0, 0, nil, nil, Pnames, nil, true, nil, 0, Pfix),
    Savedcode = xa_cmod_xcmcode(Mod),
    Savedcold = xa_cmod_xcmcold(Mod),
    Bo2 = xa_o2_retguard_o2val(Rg, Mod),
    Bmod0 = xa_cmod_upd(Mod, ':code', nil, ':cold', nil, ':o2', Bo2),
    Rb = xa_cg_seq(Body, true, Ctx0, Bmod0),
    Bmod1 = al_cdr(Rb),
    Bodycode = lists:reverse(xa_cmod_xcmcode(Bmod1)),
    Coldcode = lists:reverse(xa_cmod_xcmcold(Bmod1)),
    Buf = xa_asm(Savedcode, label(Flbl)),
    Buf_1 = xa_emit_param_entry_typed(Parlocs, xa_typ_fn_params(Fname, Bmod1), 0, Flbl, Allowbig, Bmod1, Buf),
    Buf_2 = xa_rev_prepend(Bodycode, Buf_1),
    Buf_3 = xa_rev_prepend(Coldcode, Buf_2),
    xa_cmod_upd(Bmod1, ':code', Buf_3, ':cold', Savedcold, ':o2', xa_cmod_xcmo2(Mod)).

%% Decide whether to emit a dual unchecked `$u` entry point bypassing parameter type guards at `-O2`.
xa_fn_emit_u_entry_p(Ptypes, Arity, Islam, Mod) ->
    case al_truthy(xa_cmod_o2_p(Mod)) of
        true ->
            case (Islam =:= nil orelse Islam =:= []) of
                true ->
                    case (Arity =< 6) of
                        true ->
                            case al_null(xa_cmod_xcmprof(Mod)) of
                                true ->
                                    case al_null(xa_cmod_sandbox_p(Mod)) of
                                        true ->
                                            case al_null(xa_trace_active_p(Mod)) of true -> xa_ptypes_has_guard_p(Ptypes); false -> nil end;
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

%% Seed interprocedural `-O2` non-negativity (`>= 0`) BCE facts onto function parameters at function entry.
xa_seed_bce_ge0_loop(Ge0s, Fix, Ctx) ->
    case (Ge0s =:= nil orelse Ge0s =:= []) of
        true -> Fix;
        false -> xa_seed_bce_ge0_loop(al_cdr(Ge0s), xa_bce_add_ge0(al_car(Ge0s), Fix, Ctx), Ctx)
    end.

%% Seed interprocedural `-O2` `n <= len v` BCE facts onto function parameters at function entry.
xa_seed_bce_lelen_loop(Pairs, Fix, Ctx) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Fix;
        false ->
            P = al_car(Pairs),
            Nnm = al_car(P),
            Vnm = al_cdr(P),
            Nst = xa_bce_var_stamp(Nnm, Ctx),
            Nf = xa_bce_add_lelen(Nnm, Vnm, Nst, Fix, Ctx),
            xa_seed_bce_lelen_loop(al_cdr(Pairs), Nf, Ctx)
    end.

%% Enrich a function's initial context with module-inferred interprocedural BCE parameter facts at `-O2`.
xa_seed_o2_bce_facts(Fname, Ctx, Mod) ->
    case (al_null(xa_cmod_o2_p(Mod)) orelse (al_len(Fname) =:= 0)) of
        true -> Ctx;
        false ->
            Facts = xa_o2_fn_bce_facts(Fname, Mod),
            case (Facts =:= nil orelse Facts =:= []) of
                true -> Ctx;
                false ->
                    Fix1 = xa_seed_bce_ge0_loop(al_car(Facts), xa_fnctx_xfcfix(Ctx), Ctx),
                    Fix2 = xa_seed_bce_lelen_loop(al_cdr(Facts), Fix1, Ctx),
                    xa_ctx_with_fix(Ctx, Fix2)
            end
    end.

%% Construct the self-TCO loop-target label (`<flbl>_body` or `xbody:<flbl>` in XAO object mode).
xa_fn_body_label(Flbl, Mod) ->
    case (al_len(xa_cmod_xcmobjpfx(Mod)) =:= 0) of
        true -> (Flbl ++ "_body");
        false -> ("xbody:" ++ Flbl)
    end.

%% Compile a frameless `-O2` leaf function with scratch regs `r8..r11`, `$u` entry, interprocedural BCE, and tight-TCO unrolling.
xa_compile_leaf_fn_o2(Flbl, Fname, Params, Body, Mod) ->
    Lregs = [8, 9, 10, 11],
    Pas = xa_assign_params(Params, Lregs, nil, 0, nil, nil),
    Env1 = al_car(Pas),
    Parlocs = al_nth(1, Pas),
    Freeregs = al_nth(3, Pas),
    Pnames = xa_param_names_list(Params, nil),
    Origbody = xa_orig_fn_body(Fname, Body, Mod),
    Allowbig = xa_body_is_raw_i64_ctor_p(Fname, Origbody, Mod),
    Pfix = xa_seed_param_fix(Fname, Pnames, nil, Allowbig, Mod),
    Rg = xa_fn_ret_guard_type(Fname, Params, Body, Origbody, nil, Allowbig, Mod),
    Bodylbl = case (al_len(Fname) > 0) of
        true -> xa_fn_body_label(Flbl, Mod);
        false -> ""
    end,
    Ctx00 = make_xa_fnctx(Fname, Bodylbl, Env1, Parlocs, 0, 0, nil, nil, Pnames, nil, true, Freeregs, 0, Pfix),
    Ctx0 = xa_seed_o2_bce_facts(Fname, Ctx00, Mod),
    Savedcode = xa_cmod_xcmcode(Mod),
    Savedcold = xa_cmod_xcmcold(Mod),
    Bo2 = xa_o2_retguard_o2val(Rg, Mod),
    Bmod0 = xa_cmod_upd(Mod, ':code', nil, ':cold', nil, ':o2', Bo2),
    Rb = xa_cg_tight_tco_seq(Body, true, Ctx0, Bmod0),
    Bmod1 = al_cdr(Rb),
    Bodycode = lists:reverse(xa_cmod_xcmcode(Bmod1)),
    Coldcode = lists:reverse(xa_cmod_xcmcold(Bmod1)),
    Ptypes = xa_typ_fn_params(Fname, Bmod1),
    Arity = xa_list_len(Params),
    Hasu = xa_fn_emit_u_entry_p(Ptypes, Arity, nil, Bmod1),
    Buf = xa_asm(Savedcode, label(Flbl)),
    Buf_1 = case al_truthy(Hasu) of
        true ->
            xa_asm(
                xa_emit_param_guards_pass(Ptypes, 0, Flbl, Allowbig, Bmod1, Buf, Arity),
                label((Flbl ++ "$u"))
            );
        false -> Buf
    end,
    Buf_2 = case al_truthy(Hasu) of
        true -> xa_emit_param_entry(Parlocs, 0, Buf_1);
        false -> xa_emit_param_entry_typed(Parlocs, Ptypes, 0, Flbl, Allowbig, Bmod1, Buf_1)
    end,
    Buf_3 = xa_emit_opt_label(Bodylbl, Buf_2),
    Buf_4 = xa_rev_prepend(Bodycode, Buf_3),
    Buf_5 = xa_rev_prepend(Coldcode, Buf_4),
    xa_cmod_upd(Bmod1, ':code', Buf_5, ':cold', Savedcold, ':o2', xa_cmod_xcmo2(Mod)).

%% Emit a tiny 3-instruction stub function returning the preallocated singleton `(` or `)` string from `xa_bss_base`.
xa_emit_charstr_fn(Flbl, Bssoff, Mod) ->
    xa_emit(Mod, label(Flbl), lea_rip(0, "xa_bss_base"), mov_rm(0, 0, Bssoff), ret()).

%% Look up a parameter name in the `-O2` register-assignment alist.
xa_o2_alist_get(K, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (K =:= al_car(al_car(Al))) of
            true -> al_car(Al);
            false -> xa_o2_alist_get(K, al_cdr(Al))
        end
    end.

%% Pair priority-ordered parameter names with available registers, returning the assignment alist and leftover registers.
% -spec xa_o2_build_regmap(list(A), list(B), xa_comp_alist(A, B)) -> {xa_comp_alist(A, B), list(B)}.
xa_o2_build_regmap(Names, Regs, Rmap) ->
    case ((Names =:= nil orelse Names =:= []) orelse (Regs =:= nil orelse Regs =:= [])) of
        true -> al_cons(Rmap, Regs);
        false -> xa_o2_build_regmap(al_cdr(Names), al_cdr(Regs), al_cons(al_cons(al_car(Names), al_car(Regs)), Rmap))
    end.

%% Assign parameters using the `-O2` hotness-ordered register map, spilling remaining or boxed parameters to frame slots.
xa_assign_params_o2(Params, Rmap, Boxed, Slot, Env, Locs, Remregs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Env, lists:reverse(Locs), Slot, Remregs];
        false ->
            Pname = al_str(al_car(Params)),
            Isbox = al_null(al_null(xa_avl_get(Pname, Boxed))),
            Hit = case al_truthy(Isbox) of
                true -> nil;
                false -> xa_o2_alist_get(Pname, Rmap)
            end,
            case al_null((Hit =:= nil orelse Hit =:= [])) of
                true ->
                    Loc = [0, al_cdr(Hit), 0],
                    xa_assign_params_o2(
                        al_cdr(Params),
                        Rmap,
                        Boxed,
                        Slot,
                        al_cons(al_cons(Pname, Loc), Env),
                        al_cons(Loc, Locs),
                        Remregs
                    );
                false ->
                    Bflag = case al_truthy(Isbox) of
                        true -> 1;
                        false -> 0
                    end,
                    Loc_1 = [1, Slot, Bflag],
                    xa_assign_params_o2(
                        al_cdr(Params),
                        Rmap,
                        Boxed,
                        (Slot + 1),
                        al_cons(al_cons(Pname, Loc_1), Env),
                        al_cons(Loc_1, Locs),
                        Remregs
                    )
            end
    end.

%% Order function parameters by `-O2` hotness/usage frequency and assign the hottest ones to available registers.
xa_assign_params_o2_entry(Fname, Params, Body, Regs, Boxed, Startslot, Env0) ->
    Ordered = xa_o2_order_params(Fname, Params, Body, Boxed),
    Mp = xa_o2_build_regmap(Ordered, Regs, nil),
    xa_assign_params_o2(Params, al_car(Mp), Boxed, Startslot, Env0, nil, al_cdr(Mp)).

%% Filter out `f64`-typed parameters so GPR register prioritization runs only on non-`f64` parameters.
xa_filter_nonf64_params(Params, Ptypes, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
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
                true -> xa_filter_nonf64_params(al_cdr(Params), Rpt, Acc);
                false -> xa_filter_nonf64_params(al_cdr(Params), Rpt, al_cons(al_car(Params), Acc))
            end
    end.

%% Collect parameter names that do not require heap boxing for linear register assignment.
xa_filter_unboxed_names(Params, Boxed, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Pn = al_str(al_car(Params)),
            case al_null(xa_avl_get(Pn, Boxed)) of
                true -> xa_filter_unboxed_names(al_cdr(Params), Boxed, al_cons(Pn, Acc));
                false -> xa_filter_unboxed_names(al_cdr(Params), Boxed, Acc)
            end
    end.

%% Assign `f64` parameters to unboxed `xmm8+` registers (`kind 3`) and remaining parameters to GPRs or frame slots.
xa_assign_params_xmm_loop(Params, Ptypes, Rmap, Boxed, Slot, Env, Locs, Xmmreg, Remregs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Env, lists:reverse(Locs), Slot, Remregs];
        false ->
            Pname = al_str(al_car(Params)),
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
                    Loc = [3, Xmmreg, 0],
                    xa_assign_params_xmm_loop(
                        al_cdr(Params),
                        Rpt,
                        Rmap,
                        Boxed,
                        Slot,
                        al_cons(al_cons(Pname, Loc), Env),
                        al_cons(Loc, Locs),
                        (Xmmreg + 1),
                        Remregs
                    );
                false ->
                    Isbox = al_null(al_null(xa_avl_get(Pname, Boxed))),
                    Hit = case al_truthy(Isbox) of
                        true -> nil;
                        false -> xa_o2_alist_get(Pname, Rmap)
                    end,
                    case al_null((Hit =:= nil orelse Hit =:= [])) of
                        true ->
                            Loc_1 = [0, al_cdr(Hit), 0],
                            xa_assign_params_xmm_loop(
                                al_cdr(Params),
                                Rpt,
                                Rmap,
                                Boxed,
                                Slot,
                                al_cons(al_cons(Pname, Loc_1), Env),
                                al_cons(Loc_1, Locs),
                                Xmmreg,
                                Remregs
                            );
                        false ->
                            Bflag = case al_truthy(Isbox) of
                                true -> 1;
                                false -> 0
                            end,
                            Loc_2 = [1, Slot, Bflag],
                            xa_assign_params_xmm_loop(
                                al_cdr(Params),
                                Rpt,
                                Rmap,
                                Boxed,
                                (Slot + 1),
                                al_cons(al_cons(Pname, Loc_2), Env),
                                al_cons(Loc_2, Locs),
                                Xmmreg,
                                Remregs
                            )
                    end
            end
    end.

%% Entry point assigning mixed XMM (`f64`) and GPR/slot parameter locations for XMM-TCO functions.
xa_assign_params_xmm(Fname, Params, Body, Ptypes, Regs, Boxed, Startslot, Env0, Mod) ->
    Nonf64 = xa_filter_nonf64_params(Params, Ptypes, nil),
    Mp = case (al_truthy(xa_cmod_o2_p(Mod)) andalso (xa_list_len(Nonf64) > 3)) of
        true -> xa_o2_build_regmap(xa_o2_order_params(Fname, Nonf64, Body, Boxed), Regs, nil);
        false -> xa_o2_build_regmap(xa_filter_unboxed_names(Nonf64, Boxed, nil), Regs, nil)
    end,
    xa_assign_params_xmm_loop(Params, Ptypes, al_car(Mp), Boxed, Startslot, Env0, nil, 8, al_cdr(Mp)).

%% Determine whether a 4-6 arg self-TCO function is call-free and can safely use caller-saved `r11`/`r9`/`r8` as parameter homes.
xa_o2_cf_loop_regs(Fname, Params, Body, Mset, Mod) ->
    Pnames = xa_param_names_list(Params, nil),
    Origbody = xa_orig_fn_body(Fname, Body, Mod),
    Allowbig = xa_body_is_raw_i64_ctor_p(Fname, Origbody, Mod),
    Pfix = xa_seed_param_fix(Fname, Pnames, Mset, Allowbig, Mod),
    Env = xa_mk_dummy_env(Pnames, nil),
    Ctx0 = make_xa_fnctx(Fname, "", Env, nil, 0, 0, nil, nil, Pnames, Mset, nil, nil, 0, Pfix),
    xa_o2_cf_loop_ext_regs(Fname, Body, Ctx0, Mod).

%% Run `-O2` self-TCO LICM on a function body: collect hoistable candidates, emit preheader code, and rewrite the body.
xa_maybe_licm_fn(Body, Bodylbl, Pnames, Mset, Boxed, Ctx0, Bmod0) ->
    case (al_null(xa_cmod_o2_p(Bmod0)) orelse (al_len(Bodylbl) =:= 0)) of
        true -> [Body, Ctx0, nil, nil, Bmod0];
        false -> case (al_truthy(xa_str_is_licm_p(xa_fnctx_xfcfn(Ctx0))) orelse
            al_truthy(xa_str_list_mentions_licm_p(Pnames)) orelse
            al_truthy(xa_expr_mentions_licm_p(Body))) of
            true -> [Body, Ctx0, nil, nil, Bmod0];
            false -> Invset = xa_licm_inv_params(xa_fnctx_xfcfn(Ctx0), Pnames, Mset, Boxed, Body),
            case (Invset =:= nil orelse Invset =:= []) of
                true -> [Body, Ctx0, nil, nil, Bmod0];
                false ->
                    Cands = xa_licm_collect_cands(Body, Invset, Ctx0, Bmod0),
                    case (Cands =:= nil orelse Cands =:= []) of
                        true -> [Body, Ctx0, nil, nil, Bmod0];
                        false ->
                            Al = xa_licm_assign_locs(Cands, 0, Ctx0, nil),
                            Acands = al_car(Al),
                            Ctxa = al_cdr(Al),
                            Pr = xa_licm_emit_preheader(Acands, xa_fnctx_xfcslot(Ctxa), Ctxa, Bmod0),
                            Bm = al_cdr(Pr),
                            Licmcode = lists:reverse(xa_cmod_xcmcode(Bm)),
                            Licmcold = lists:reverse(xa_cmod_xcmcold(Bm)),
                            Bmod1 = xa_cmod_upd(Bm, ':code', nil, ':cold', nil),
                            Ctx1 = xa_licm_bind_ctx(Acands, 0, al_car(Pr), Bmod1),
                            Compbody = xa_licm_subst_seq(Body, xa_licm_extract_exprs(Acands, nil)),
                            [Compbody, Ctx1, Licmcode, Licmcold, Bmod1]
                    end
            end
        end
    end.

%% Choose parameter register strategy (XMM-TCO, call-free extended regs, `-O2` hotness ordering, or default) and invoke body compilation.
xa_compile_fn_setup(Flbl, Fname, Params, Body, Fspecs, Islam, Boxed, Cset, Mset, Startslot, Mod) ->
    Env0 = xa_add_fvar_env(Fspecs, 0, nil),
    Isxmm = xa_xmm_tco_eligible_p(Fname, Params, Body, Mset, Boxed, Mod),
    Arity = xa_list_len(Params),
    Cfregs = case (al_truthy(xa_cmod_o2_p(Mod)) andalso
        (Islam =:= nil orelse Islam =:= []) andalso
        (Cset =:= nil orelse Cset =:= []) andalso
        (Mset =:= nil orelse Mset =:= []) andalso
        (Boxed =:= nil orelse Boxed =:= []) andalso
        al_null(xa_cmod_xcmprof(Mod)) andalso
        al_null(xa_cmod_sandbox_p(Mod)) andalso
        (xa_cmod_trace_fn(Mod) =:= nil) andalso
        (al_len(Fname) > 0) andalso
        (Isxmm =:= nil orelse Isxmm =:= []) andalso
        (Arity >= 4) andalso
        (Arity =< 6) andalso
        al_truthy(xa_fn_has_self_tco(Fname, Arity, Body))) of
        true -> xa_o2_cf_loop_regs(Fname, Params, Body, Mset, Mod);
        false -> nil
    end,
    Regs = case (Cfregs =:= nil orelse Cfregs =:= []) of
        true -> [3, 14, 15];
        false -> Cfregs
    end,
    Pas = case al_truthy(Isxmm) of
        true -> xa_assign_params_xmm(
            Fname,
            Params,
            Body,
            xa_typ_fn_params(Fname, Mod),
            Regs,
            Boxed,
            Startslot,
            Env0,
            Mod
        );
        false -> case (al_truthy(xa_cmod_o2_p(Mod)) andalso (Arity > 3)) of
            true -> xa_assign_params_o2_entry(Fname, Params, Body, Regs, Boxed, Startslot, Env0);
            false -> xa_assign_params(Params, Regs, Boxed, Startslot, Env0, nil)
        end
    end,
    Env1 = al_car(Pas),
    Parlocs = al_nth(1, Pas),
    Nextslot = al_nth(2, Pas),
    Freeregs = al_nth(3, Pas),
    Canself = ((Islam =:= nil orelse Islam =:= []) andalso (Cset =:= nil orelse Cset =:= [])),
    case al_truthy(Canself) of
        true ->
            xa_compile_fn_body(
                Flbl,
                Fname,
                xa_fn_body_label(Flbl, Mod),
                Params,
                Body,
                Islam,
                Boxed,
                Cset,
                Mset,
                Env1,
                Parlocs,
                Nextslot,
                Freeregs,
                Mod
            );
        false ->
            xa_compile_fn_body(
                Flbl,
                Fname,
                "",
                Params,
                Body,
                Islam,
                Boxed,
                Cset,
                Mset,
                Env1,
                Parlocs,
                Nextslot,
                Freeregs,
                Mod
            )
    end.

%% Emit a streamlined `-O2` function prologue for proven non-allocating functions without zero-initializing GC spill slots.
xa_rt_pro_noalloc(Nslots, Acc) ->
    Buf = xa_asm(Acc, push(5)),
    Buf_1 = xa_asm(Buf, mov_rr(5, 4)),
    Buf_2 = xa_asm(Buf_1, push_i(0)),
    Buf_3 = xa_asm(Buf_2, push(3)),
    Buf_4 = xa_asm(Buf_3, push(14)),
    Buf_5 = xa_asm(Buf_4, push(15)),
    Extra = (Nslots - 3),
    case (Extra > 0) of
        true -> xa_asm(Buf_5, sub_ri(4, (Extra * 8)));
        false -> Buf_5
    end.

%% Check that a form or builtin name is not shadowed by function parameters, module functions, or globals for shrink-wrapping.
xa_sw_unshad_p(Hn, Pnames, Mod) ->
    Low = string:lowercase(Hn),
    (al_null(xa_pnames_find_idx(Hn, Pnames, 0)) andalso
        al_null(xa_pnames_find_idx(Low, Pnames, 0)) andalso
        al_null(xa_sb_get(Hn, xa_cmod_xcmfuns(Mod))) andalso
        al_null(xa_sb_get(Low, xa_cmod_xcmfuns(Mod))) andalso
        al_null(xa_sb_get(Low, xa_cmod_xcmglobs(Mod)))).

%% Classify a quoted datum (`nil`, fixnum, or symbol) as a shrink-wrap fast-return atom descriptor.
xa_sw_qval_atom(Qv) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> [imm, 7];
        false -> case (is_number(Qv) andalso al_truthy(xa_fixnum_fits(Qv))) of
            true -> [imm, (Qv * 8)];
            false -> case is_atom(Qv) of
                true -> Low = string:lowercase(al_str(Qv)),
                case (Low =:= "t") of
                    true -> ['rt-t'];
                    false -> [sym, Low]
                end;
                false -> nil
            end
        end
    end.

%% Classify a trivial expression (parameter register, `nil`, `t`, fixnum, or quoted atom) returnable without building a frame.
xa_sw_leaf_val(Expr, Pnames, Mod) ->
    case (Expr =:= nil orelse Expr =:= []) of
        true -> [imm, 7];
        false -> case (is_number(Expr) andalso al_truthy(xa_fixnum_fits(Expr))) of
            true -> [imm, (Expr * 8)];
            false -> case is_atom(Expr) of
                true -> Nm = al_str(Expr),
                Pidx = xa_pnames_find_idx(Nm, Pnames, 0),
                case al_null((Pidx =:= nil orelse Pidx =:= [])) of
                    true -> [reg, xa_arg_reg(Pidx)];
                    false -> case ((Nm =:= "nil") andalso al_null(xa_sb_get("nil", xa_cmod_xcmglobs(Mod)))) of
                        true -> [imm, 7];
                        false -> case ((Nm =:= "t") andalso al_null(xa_sb_get("t", xa_cmod_xcmglobs(Mod)))) of
                            true -> ['rt-t'];
                            false -> nil
                        end
                    end
                end;
                false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                    is_atom(al_car(Expr)) andalso
                    (al_str(al_car(Expr)) =:= "quote") andalso
                    al_pairp(al_cdr(Expr)) andalso
                    al_null(al_cdr(al_cdr(Expr)))) of
                    true -> xa_sw_qval_atom(al_nth(1, Expr));
                    false -> nil
                end
            end
        end
    end.

%% Match a shrink-wrap fixnum comparison operand (literal or unboxed fixnum-typed parameter register).
xa_sw_fx_operand(E, Pnames, Ctx, Allowbig) ->
    case (is_number(E) andalso al_truthy(xa_fixnum_fits(E))) of
        true -> [imm, (E * 8)];
        false -> case is_atom(E) of
            true -> Nm = al_str(E),
            Pidx = xa_pnames_find_idx(Nm, Pnames, 0),
            case (al_null((Pidx =:= nil orelse Pidx =:= [])) andalso
                (Allowbig =:= nil orelse Allowbig =:= []) andalso
                (xa_lex_lookup(Nm, xa_fnctx_xfcfix(Ctx)) =:= 1)) of
                true -> [reg, xa_arg_reg(Pidx)];
                false -> nil
            end;
            false -> case ((is_list(E) andalso E =/= []) andalso
                is_atom(al_car(E)) andalso
                (al_str(al_car(E)) =:= "quote") andalso
                al_pairp(al_cdr(E)) andalso
                al_null(al_cdr(al_cdr(E))) andalso
                is_number(al_nth(1, E)) andalso
                al_truthy(xa_fixnum_fits(al_nth(1, E)))) of
                true -> [imm, (al_nth(1, E) * 8)];
                false -> nil
            end
        end
    end.

%% Match both operands of an `(eq a b)` shrink-wrap guard as register/immediate/symbol atoms.
xa_sw_match_eq_args(E1, E2, Pnames, Mod) ->
    V1 = xa_sw_leaf_val(E1, Pnames, Mod),
    case (V1 =:= nil orelse V1 =:= []) of
        true -> nil;
        false ->
            V2 = xa_sw_leaf_val(E2, Pnames, Mod),
            case (V2 =:= nil orelse V2 =:= []) of
                true -> nil;
                false -> al_cons(V1, V2)
            end
    end.

%% Match both operands of a fixnum comparison shrink-wrap guard as fixnum literals or fixnum-typed parameters.
xa_sw_match_fx_args(E1, E2, Pnames, Ctx, Allowbig) ->
    V1 = xa_sw_fx_operand(E1, Pnames, Ctx, Allowbig),
    case (V1 =:= nil orelse V1 =:= []) of
        true -> nil;
        false ->
            V2 = xa_sw_fx_operand(E2, Pnames, Ctx, Allowbig),
            case (V2 =:= nil orelse V2 =:= []) of
                true -> nil;
                false -> al_cons(V1, V2)
            end
    end.

%% Map a low-tag predicate name (`pairp`/`stringp`/`symbolp`/`functionp`) to its 3-bit runtime tag for shrink-wrapping.
xa_sw_tag_of_pred(Hn) ->
    case (Hn =:= "pairp") of
        true -> 1;
        false -> case (Hn =:= "stringp") of
            true -> 2;
            false -> case (Hn =:= "symbolp") of
                true -> 3;
                false -> case (Hn =:= "functionp") of
                    true -> 4;
                    false -> nil
                end
            end
        end
    end.

%% Map a fixnum comparison builtin name to its x86-64 condition code string for shrink-wrapping.
xa_sw_fxcmp_cc(Hn) ->
    case (Hn =:= "fx<") of
        true -> "l";
        false -> case (Hn =:= "fx<=") of
            true -> "le";
            false -> case (Hn =:= "fx>") of
                true -> "g";
                false -> case (Hn =:= "fx>=") of
                    true -> "ge";
                    false -> case (Hn =:= "fx=") of
                        true -> "e";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Push sub-conditions of `and`/`or` with incremented nesting depth onto the shrink-wrap guard validator worklist.
xa_sw_push_args_depth(Args, Depth, Wl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Wl;
        false -> xa_sw_push_args_depth(al_cdr(Args), Depth, al_cons(al_cons(al_car(Args), Depth), Wl))
    end.

%% Validate that an entry branch condition (up to depth 4) can execute framelessly using only argument registers and `r10`.
xa_sw_test_loop(Wl, Pnames, Ctx, Allowbig, Mod) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            It = al_car(Wl),
            Rem = al_cdr(Wl),
            Expr = al_car(It),
            Depth = al_cdr(It),
            case (Depth > 4) of
                true -> nil;
                false -> case ((Expr =:= nil orelse Expr =:= []) orelse
                    (is_number(Expr) andalso al_truthy(xa_fixnum_fits(Expr)))) of
                    true -> xa_sw_test_loop(Rem, Pnames, Ctx, Allowbig, Mod);
                    false -> case is_atom(Expr) of
                        true -> Nm = al_str(Expr),
                        case (al_null(al_null(xa_pnames_find_idx(Nm, Pnames, 0))) orelse
                            (((Nm =:= "t") orelse (Nm =:= "nil")) andalso
                                al_null(xa_sb_get(string:lowercase(Nm), xa_cmod_xcmglobs(Mod))))) of
                            true -> xa_sw_test_loop(Rem, Pnames, Ctx, Allowbig, Mod);
                            false -> nil
                        end;
                        false -> case (al_null((is_list(Expr) andalso Expr =/= [])) orelse al_null(is_atom(al_car(Expr)))) of
                            true -> nil;
                            false -> Hn = al_str(al_car(Expr)),
                            Args = al_cdr(Expr),
                            Argc = xa_list_len(Args),
                            case al_null(xa_sw_unshad_p(Hn, Pnames, Mod)) of
                                true -> nil;
                                false -> case ((Hn =:= "and") orelse (Hn =:= "or")) of
                                    true -> xa_sw_test_loop(xa_sw_push_args_depth(Args, (Depth + 1), Rem), Pnames, Ctx, Allowbig, Mod);
                                    false -> case ((Argc =:= 1) andalso ((Hn =:= "null") orelse (Hn =:= "not"))) of
                                        true -> xa_sw_test_loop(al_cons(al_cons(al_car(Args), (Depth + 1)), Rem), Pnames, Ctx, Allowbig, Mod);
                                        false -> case ((Argc =:= 1) andalso (not al_null(xa_sw_tag_of_pred(Hn)))) of
                                            true -> case (is_atom(al_car(Args)) andalso
                                                (not al_null(xa_pnames_find_idx(al_str(al_car(Args)), Pnames, 0)))) of
                                                true -> xa_sw_test_loop(Rem, Pnames, Ctx, Allowbig, Mod);
                                                false -> nil
                                            end;
                                            false -> case ((Argc =:= 1) andalso (Hn =:= "numberp")) of
                                                true -> case (is_atom(al_car(Args)) andalso
                                                    (not al_null(xa_pnames_find_idx(al_str(al_car(Args)), Pnames, 0)))) of
                                                    true -> xa_sw_test_loop(Rem, Pnames, Ctx, Allowbig, Mod);
                                                    false -> nil
                                                end;
                                                false -> case ((Argc =:= 2) andalso (Hn =:= "eq")) of
                                                    true -> case al_null(al_null(xa_sw_match_eq_args(al_car(Args), al_nth(1, Args), Pnames, Mod))) of
                                                        true -> xa_sw_test_loop(Rem, Pnames, Ctx, Allowbig, Mod);
                                                        false -> nil
                                                    end;
                                                    false -> case ((Argc =:= 2) andalso
                                                        (not al_null(xa_sw_fxcmp_cc(Hn))) andalso
                                                        al_null(al_null(xa_sw_match_fx_args(al_car(Args), al_nth(1, Args), Pnames, Ctx, Allowbig)))) of
                                                        true -> xa_sw_test_loop(Rem, Pnames, Ctx, Allowbig, Mod);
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

%% Recognize an unshadowed 3-argument `(if test then else)` form for shrink-wrap analysis.
xa_sw_is_if3_p(Expr, Pnames, Mod) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true ->
            case is_atom(al_car(Expr)) of
                true ->
                    case (al_str(al_car(Expr)) =:= "if") of
                        true ->
                            case (xa_list_len(al_cdr(Expr)) =:= 3) of
                                true ->
                                    xa_sw_unshad_p("if", Pnames, Mod);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Recognize a frameless leaf return or 1-level nested `(if ...)` with at least one frameless leaf arm for shrink-wrapping.
xa_sw_branch1(E, Pnames, Ctx, Allowbig, Mod) ->
    Lv = xa_sw_leaf_val(E, Pnames, Mod),
    case al_null((Lv =:= nil orelse Lv =:= [])) of
        true -> [leaf, Lv];
        false -> case al_truthy(xa_sw_is_if3_p(E, Pnames, Mod)) of
            true -> Tst = al_nth(1, E),
            case al_null(xa_sw_test_loop([al_cons(Tst, 0)], Pnames, Ctx, Allowbig, Mod)) of
                true -> nil;
                false ->
                    L1 = xa_sw_leaf_val(al_nth(2, E), Pnames, Mod),
                    L2 = xa_sw_leaf_val(al_nth(3, E), Pnames, Mod),
                    case ((L1 =:= nil orelse L1 =:= []) andalso (L2 =:= nil orelse L2 =:= [])) of
                        true -> nil;
                        false ->
                            P1 = case (L1 =:= nil orelse L1 =:= []) of
                                true -> nil;
                                false -> [leaf, L1]
                            end,
                            P2 = case (L2 =:= nil orelse L2 =:= []) of
                                true -> nil;
                                false -> [leaf, L2]
                            end,
                            ['if', Tst, P1, P2]
                    end
            end;
            false -> nil
        end
    end.

%% Analyze a function body for `-O2` shrink-wrapping: detect an entry `(if ...)` whose fast path returns without a stack frame.
xa_sw_analyze(Body, Pnames, Ctx, Allowbig, Mod) ->
    case (al_null((is_list(Body) andalso Body =/= [])) orelse (not al_null(al_cdr(Body)))) of
        true -> nil;
        false ->
            E0 = al_car(Body),
            case al_null(xa_sw_is_if3_p(E0, Pnames, Mod)) of
                true -> nil;
                false ->
                    Tst = al_nth(1, E0),
                    case al_null(xa_sw_test_loop([al_cons(Tst, 0)], Pnames, Ctx, Allowbig, Mod)) of
                        true -> nil;
                        false ->
                            Tp = xa_sw_branch1(al_nth(2, E0), Pnames, Ctx, Allowbig, Mod),
                            Ep = xa_sw_branch1(al_nth(3, E0), Pnames, Ctx, Allowbig, Mod),
                            case ((Tp =:= nil orelse Tp =:= []) andalso (Ep =:= nil orelse Ep =:= [])) of
                                true -> nil;
                                false -> ['if', Tst, Tp, Ep]
                            end
                    end
            end
    end.

%% Emit frameless shrink-wrap code loading an atom descriptor (`reg`/`imm`/`rt-t`/`sym`) into a register.
xa_sw_emit_val_into(Val, Reg, Mod) ->
    K = al_car(Val),
    case (K =:= reg) of
        true -> case (al_nth(1, Val) =:= Reg) of
            true -> Mod;
            false -> xa_emit(Mod, mov_rr(Reg, al_nth(1, Val)))
        end;
        false -> case (K =:= imm) of
            true -> xa_emit(Mod, mov_ri(Reg, al_nth(1, Val)));
            false -> case (K =:= 'rt-t') of
                true -> xa_emit(Mod, mov_rrip(Reg, "rt_val_t"));
                false -> Pair = xa_cmod_intern_sym(al_nth(1, Val), Mod),
                Slbl = xa_obj_sym("xsym_", al_car(Pair), al_cdr(Pair)),
                xa_emit(al_cdr(Pair), mov_rrip(Reg, Slbl))
            end
        end
    end.

%% Swap `<`/`>` and `<=`/`>=` condition codes when commuting operands of a shrink-wrap comparison.
xa_sw_flip_cmp_cc(Cc) ->
    case (Cc =:= "l") of
        true -> "g";
        false -> case (Cc =:= "g") of
            true -> "l";
            false -> case (Cc =:= "le") of
                true -> "ge";
                false -> case (Cc =:= "ge") of
                    true -> "le";
                    false -> Cc
                end
            end
        end
    end.

%% Emit a shrink-wrap comparison between an argument register and a register/immediate/symbol value followed by `jcc`.
xa_sw_emit_cmp_reg_val(Reg, Val, Cc, Lbl, Mod) ->
    K = al_car(Val),
    case (K =:= reg) of
        true -> M1 = xa_emit(Mod, cmp_rr(Reg, al_nth(1, Val))),
        xa_emit(M1, jcc(Cc, Lbl));
        false -> case ((K =:= imm) andalso al_truthy(xa_i32_fits(al_nth(1, Val)))) of
            true -> M1_1 = xa_emit(Mod, cmp_ri(Reg, al_nth(1, Val))),
            xa_emit(M1_1, jcc(Cc, Lbl));
            false -> xa_emit(Mod, xa_sw_emit_val_into(Val, 10), cmp_rr(Reg, 10), jcc(Cc, Lbl))
        end
    end.

%% Emit a frameless `(eq a b)` shrink-wrap conditional branch.
xa_sw_emit_eq(V1, V2, Wanttrue, Lbl, Mod) ->
    Cc = case al_truthy(Wanttrue) of
        true -> "e";
        false -> "ne"
    end,
    case (al_car(V1) =:= reg) of
        true -> xa_sw_emit_cmp_reg_val(al_nth(1, V1), V2, Cc, Lbl, Mod);
        false -> case (al_car(V2) =:= reg) of
            true -> xa_sw_emit_cmp_reg_val(al_nth(1, V2), V1, Cc, Lbl, Mod);
            false -> xa_emit(Mod, xa_sw_emit_val_into(V1, 0), xa_sw_emit_val_into(V2, 10), cmp_rr(0, 10), jcc(Cc, Lbl))
        end
    end.

%% Emit a frameless fixnum comparison shrink-wrap conditional branch.
xa_sw_emit_fxcmp(V1, V2, Cc, Wanttrue, Lbl, Mod) ->
    Jcc = case al_truthy(Wanttrue) of
        true -> Cc;
        false -> xa_inv_cc(Cc)
    end,
    case (al_car(V1) =:= reg) of
        true -> xa_sw_emit_cmp_reg_val(al_nth(1, V1), V2, Jcc, Lbl, Mod);
        false -> case (al_car(V2) =:= reg) of
            true -> xa_sw_emit_cmp_reg_val(al_nth(1, V2), V1, xa_sw_flip_cmp_cc(Jcc), Lbl, Mod);
            false -> xa_emit(Mod, xa_sw_emit_val_into(V1, 0), xa_sw_emit_val_into(V2, 10), cmp_rr(0, 10), Jcc(Jcc, Lbl))
        end
    end.

%% Emit a frameless `numberp` (fixnum tag 0 or bignum tag 6) shrink-wrap conditional branch.
xa_sw_emit_nump(Reg, Wanttrue, Lbl, Mod) ->
    case al_truthy(Wanttrue) of
        true -> xa_emit(Mod, test_ri(Reg, 7), jcc("e", Lbl), lea_rm(10, Reg, -6), test_ri(10, 7), jcc("e", Lbl));
        false ->
            Lp = xa_cmod_label(".Lsn", Mod),
            Lok = al_car(Lp),
            xa_emit(
                xa_emit(al_cdr(Lp), test_ri(Reg, 7)),
                jcc("e", Lok),
                lea_rm(10, Reg, -6),
                test_ri(10, 7),
                jcc("ne", Lbl),
                label(Lok)
            )
    end.

%% Push a sequence of short-circuit branch items onto the shrink-wrap branch emission stack.
xa_sw_push_chain_brs(Revargs, Lastwt, Lastlbl, Midwt, Midlbl, Rem) ->
    case (Revargs =:= nil orelse Revargs =:= []) of
        true -> Rem;
        false ->
            It = [
                br,
                al_car(Revargs),
                case (Rem =:= nil orelse Rem =:= []) of
                    true -> Lastwt;
                    false -> Midwt
                end,
                case (Rem =:= nil orelse Rem =:= []) of
                    true -> Lastlbl;
                    false -> Midlbl
                end
            ],
            xa_sw_push_chain_brs(al_cdr(Revargs), Lastwt, Lastlbl, Midwt, Midlbl, al_cons(It, Rem))
    end.

%% Expand `and`/`or` into short-circuit branch items and optional skip labels for shrink-wrap emission.
xa_sw_push_andor(Isand, Args, Wanttrue, Lbl, Rem, Mod) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Hits = case al_truthy(Isand) of
            true -> Wanttrue;
            false -> (Wanttrue =:= nil orelse Wanttrue =:= [])
        end,
        al_cons(case al_truthy(Hits) of
    true -> xa_emit(Mod, jmp(Lbl));
    false -> Mod
end, Rem);
        false -> case al_null(al_cdr(Args)) of
            true -> [Mod | al_cons([br, al_car(Args), Wanttrue, Lbl], Rem)];
            false -> case al_truthy(case al_truthy(Isand) of
                true -> (Wanttrue =:= nil orelse Wanttrue =:= []);
                false -> Wanttrue
            end) of
                true -> al_cons(Mod, xa_sw_push_chain_brs(lists:reverse(Args), Wanttrue, Lbl, Wanttrue, Lbl, Rem));
                false -> Lp = xa_cmod_label(".Lsws", Mod),
                Lskip = al_car(Lp),
                Nrem = al_cons([lbl, Lskip], Rem),
                Midwt = case al_truthy(Isand) of
                    true -> nil;
                    false -> true
                end,
                S1 = al_cons([br, al_car(lists:reverse(Args)), Wanttrue, Lbl], Nrem),
                al_cons(al_cdr(Lp), xa_sw_push_chain_brs(al_cdr(lists:reverse(Args)), Midwt, Lskip, Midwt, Lskip, S1))
            end
        end
    end.

%% Emit frameless shrink-wrap branch instructions for `and`/`or`/`not`/tag-pred/`numberp`/`eq`/`fx*` comparisons.
xa_sw_emit_br_head(Expr, Wanttrue, Lbl, Rem, Pnames, Ctx, Allowbig, Mod) ->
    Hn = al_str(al_car(Expr)),
    Args = al_cdr(Expr),
    case (Hn =:= "and") of
        true -> Ar = xa_sw_push_andor(true, Args, Wanttrue, Lbl, Rem, Mod),
        xa_sw_br_loop(al_cdr(Ar), Pnames, Ctx, Allowbig, al_car(Ar));
        false -> case (Hn =:= "or") of
            true -> Ar_1 = xa_sw_push_andor(nil, Args, Wanttrue, Lbl, Rem, Mod),
            xa_sw_br_loop(al_cdr(Ar_1), Pnames, Ctx, Allowbig, al_car(Ar_1));
            false -> case ((Hn =:= "null") orelse (Hn =:= "not")) of
                true -> xa_sw_br_loop(
                    al_cons([br, al_car(Args), (Wanttrue =:= nil orelse Wanttrue =:= []), Lbl], Rem),
                    Pnames,
                    Ctx,
                    Allowbig,
                    Mod
                );
                false -> Tag = xa_sw_tag_of_pred(Hn),
                case al_null((Tag =:= nil orelse Tag =:= [])) of
                    true -> Reg = xa_arg_reg(xa_pnames_find_idx(al_str(al_car(Args)), Pnames, 0)),
                    xa_emit(
                        Mod,
                        lea_rm(10, Reg, (0 - Tag)),
                        test_ri(10, 7),
                        jcc(
                            case al_truthy(Wanttrue) of
                                true -> "e";
                                false -> "ne"
                            end,
                            Lbl
                        ),
                        xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig)
                    );
                    false -> case (Hn =:= "numberp") of
                        true -> Reg_1 = xa_arg_reg(xa_pnames_find_idx(al_str(al_car(Args)), Pnames, 0)),
                        xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig, xa_sw_emit_nump(Reg_1, Wanttrue, Lbl, Mod));
                        false -> case (Hn =:= "eq") of
                            true -> Ep = xa_sw_match_eq_args(al_car(Args), al_nth(1, Args), Pnames, Mod),
                            xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig, xa_sw_emit_eq(al_car(Ep), al_cdr(Ep), Wanttrue, Lbl, Mod));
                            false -> Cc = xa_sw_fxcmp_cc(Hn),
                            Fp = xa_sw_match_fx_args(al_car(Args), al_nth(1, Args), Pnames, Ctx, Allowbig),
                            xa_sw_br_loop(
                                Rem,
                                Pnames,
                                Ctx,
                                Allowbig,
                                xa_sw_emit_fxcmp(al_car(Fp), al_cdr(Fp), Cc, Wanttrue, Lbl, Mod)
                            )
                        end
                    end
                end
            end
        end
    end.

%% Worklist emitter lowering validated shrink-wrap test expressions into conditional branches without clobbering arg regs.
xa_sw_br_loop(Stk, Pnames, Ctx, Allowbig, Mod) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Mod;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            case (al_car(It) =:= lbl) of
                true -> xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig, xa_emit(Mod, label(al_nth(1, It))));
                false ->
                    Expr = al_nth(1, It),
                    Wanttrue = al_nth(2, It),
                    Lbl = al_nth(3, It),
                    case (Expr =:= nil orelse Expr =:= []) of
                        true -> M1 = case (Wanttrue =:= nil orelse Wanttrue =:= []) of
                            true -> xa_emit(Mod, jmp(Lbl));
                            false -> Mod
                        end,
                        xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig, M1);
                        false -> case is_number(Expr) of
                            true -> M1_1 = case al_truthy(Wanttrue) of
                                true -> xa_emit(Mod, jmp(Lbl));
                                false -> Mod
                            end,
                            xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig, M1_1);
                            false -> case is_atom(Expr) of
                                true -> Nm = al_str(Expr),
                                Pidx = xa_pnames_find_idx(Nm, Pnames, 0),
                                case al_null((Pidx =:= nil orelse Pidx =:= [])) of
                                    true ->
                                        xa_emit(
                                            Mod,
                                            cmp_ri(xa_arg_reg(Pidx), 7),
                                            jcc(
                                                case al_truthy(Wanttrue) of
                                                    true -> "ne";
                                                    false -> "e"
                                                end,
                                                Lbl
                                            ),
                                            xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig)
                                        );
                                    false ->
                                        Truthy = (Nm =:= "t"),
                                        M1_2 = case (Truthy =:= Wanttrue) of
                                            true -> xa_emit(Mod, jmp(Lbl));
                                            false -> Mod
                                        end,
                                        xa_sw_br_loop(Rem, Pnames, Ctx, Allowbig, M1_2)
                                end;
                                false -> xa_sw_emit_br_head(Expr, Wanttrue, Lbl, Rem, Pnames, Ctx, Allowbig, Mod)
                            end
                        end
                    end
            end
    end.

%% Lower a shrink-wrap decision tree into frameless fast-return `ret` paths and jumps to the heavy prologue label `lheavy`.
xa_sw_plan_loop(Stk, Lheavy, Pnames, Ctx, Allowbig, Mod) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Mod;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            case (al_car(It) =:= lbl) of
                true -> xa_sw_plan_loop(Rem, Lheavy, Pnames, Ctx, Allowbig, xa_emit(Mod, label(al_nth(1, It))));
                false ->
                    P = al_nth(1, It),
                    case (P =:= nil orelse P =:= []) of
                        true -> xa_sw_plan_loop(Rem, Lheavy, Pnames, Ctx, Allowbig, xa_emit(Mod, jmp(Lheavy)));
                        false -> case (al_car(P) =:= leaf) of
                            true -> M1 = xa_sw_emit_val_into(al_nth(1, P), 0, Mod),
                            xa_sw_plan_loop(Rem, Lheavy, Pnames, Ctx, Allowbig, xa_emit(M1, ret()));
                            false -> Tst = al_nth(1, P),
                            Tp = al_nth(2, P),
                            Ep = al_nth(3, P),
                            case (Tp =:= nil orelse Tp =:= []) of
                                true -> M1_1 = xa_sw_br_loop([[br, Tst, true, Lheavy]], Pnames, Ctx, Allowbig, Mod),
                                xa_sw_plan_loop(al_cons([plan, Ep], Rem), Lheavy, Pnames, Ctx, Allowbig, M1_1);
                                false -> case (Ep =:= nil orelse Ep =:= []) of
                                    true -> M1_2 = xa_sw_br_loop([[br, Tst, nil, Lheavy]], Pnames, Ctx, Allowbig, Mod),
                                    xa_sw_plan_loop(al_cons([plan, Tp], Rem), Lheavy, Pnames, Ctx, Allowbig, M1_2);
                                    false -> Lp = xa_cmod_label(".Lswe", Mod),
                                    Lels = al_car(Lp),
                                    M1_3 = xa_sw_br_loop([[br, Tst, nil, Lels]], Pnames, Ctx, Allowbig, al_cdr(Lp)),
                                    S1 = [[plan, Tp] | [[lbl, Lels] | al_cons([plan, Ep], Rem)]],
                                    xa_sw_plan_loop(S1, Lheavy, Pnames, Ctx, Allowbig, M1_3)
                                end
                            end
                        end
                    end
            end
    end.

%% Attempt `-O2` shrink-wrapping on a function body, returning `(lheavy . swmod)` when a frameless fast path is emitted.
xa_maybe_emit_shrinkwrap(Compbody, Pnames, Ctx0, Allowbig, Mod) ->
    Plan = xa_sw_analyze(Compbody, Pnames, Ctx0, Allowbig, Mod),
    case (Plan =:= nil orelse Plan =:= []) of
        true -> nil;
        false ->
            Swmod0 = xa_cmod_upd(Mod, ':code', nil, ':cold', nil),
            Lp = xa_cmod_label(".LswH", Swmod0),
            Lheavy = al_car(Lp),
            Swmod1 = xa_sw_plan_loop([[plan, Plan]], Lheavy, Pnames, Ctx0, Allowbig, al_cdr(Lp)),
            al_cons(Lheavy, Swmod1)
    end.

%% Compile a full non-leaf function: LICM preheader, body + cold paths, `$u` entry, shrink-wrap prefix, prologue, and entry guards.
xa_compile_fn_body(Flbl, Fname, Bodylbl, Params, Body, Islam, Boxed, Cset, Mset, Env1, Parlocs, Nextslot, Freeregs, Mod) ->
    Pnames = xa_param_names_list(Params, nil),
    Origbody = xa_orig_fn_body(Fname, Body, Mod),
    Allowbig = xa_body_is_raw_i64_ctor_p(Fname, Origbody, Mod),
    Pfix = xa_seed_param_fix(Fname, Pnames, Mset, Allowbig, Mod),
    Rg = xa_fn_ret_guard_type(Fname, Params, Body, Origbody, Mset, Allowbig, Mod),
    Ctx00 = make_xa_fnctx(
        Fname,
        Bodylbl,
        Env1,
        Parlocs,
        Nextslot,
        Nextslot,
        Boxed,
        Cset,
        Pnames,
        Mset,
        nil,
        Freeregs,
        0,
        Pfix
    ),
    Ctx0 = xa_seed_o2_bce_facts(Fname, Ctx00, Mod),
    Savedcode = xa_cmod_xcmcode(Mod),
    Savedcold = xa_cmod_xcmcold(Mod),
    Bo2 = xa_o2_retguard_o2val(Rg, Mod),
    Bmod0 = xa_cmod_upd(Mod, ':code', nil, ':cold', nil, ':o2', Bo2),
    Lr = xa_maybe_licm_fn(Body, Bodylbl, Pnames, Mset, Boxed, Ctx0, Bmod0),
    Compbody = al_car(Lr),
    CtxIn = al_nth(1, Lr),
    Licmcode = al_nth(2, Lr),
    Licmcold = al_nth(3, Lr),
    BmodIn = al_nth(4, Lr),
    Rb = xa_cg_tight_tco_seq(Compbody, true, CtxIn, BmodIn),
    Ctxf = al_car(Rb),
    Bmod1 = al_cdr(Rb),
    Bodycode = lists:reverse(xa_cmod_xcmcode(Bmod1)),
    Coldcode = lists:reverse(xa_cmod_xcmcold(Bmod1)),
    Nslots = (3 + xa_fnctx_xfcmaxslot(Ctxf)),
    Arity = xa_list_len(Params),
    Profraw = xa_prof_raw_bytes(Fname, Bmod1),
    Ptypes = xa_typ_fn_params(Fname, Bmod1),
    Hasu = xa_fn_emit_u_entry_p(Ptypes, Arity, Islam, Bmod1),
    Cansw = case al_truthy(xa_cmod_o2_p(Bmod1)) of
        true ->
            (al_null(xa_cmod_xcmprof(Bmod1)) andalso
                al_null(xa_cmod_sandbox_p(Bmod1)) andalso
                al_null(xa_trace_active_p(Bmod1)) andalso
                (Islam =:= nil orelse Islam =:= []) andalso
                (Boxed =:= nil orelse Boxed =:= []) andalso
                (Cset =:= nil orelse Cset =:= []) andalso
                al_null(xa_parlocs_has_kind3_p(Parlocs)) andalso
                (Rg =:= nil orelse Rg =:= []) andalso
                (Arity =< 6));
        false -> nil
    end,
    Swres = case al_truthy(Cansw) of
        true -> xa_maybe_emit_shrinkwrap(Compbody, Pnames, Ctx0, Allowbig, Bmod1);
        false -> nil
    end,
    Bmod2 = case (Swres =:= nil orelse Swres =:= []) of
        true -> Bmod1;
        false -> al_cdr(Swres)
    end,
    Buf = xa_asm(Savedcode, label(Flbl)),
    Buf_1 = case al_truthy(Hasu) of
        true ->
            xa_asm(
                xa_emit_param_guards_pass(Ptypes, 0, Flbl, Allowbig, Bmod2, Buf, Arity),
                label((Flbl ++ "$u"))
            );
        false -> Buf
    end,
    Buf_2 = case (Swres =:= nil orelse Swres =:= []) of
        true -> Buf_1;
        false -> xa_asm(xa_rev_prepend(lists:reverse(xa_cmod_xcmcode(Bmod2)), Buf_1), label(al_car(Swres)))
    end,
    Isnoalloc = case al_truthy(xa_cmod_o2_p(Bmod2)) of
        true ->
            case al_null(xa_cmod_xcmprof(Bmod2)) of
                true ->
                    case al_null(xa_cmod_sandbox_p(Bmod2)) of
                        true ->
                            case (Islam =:= nil orelse Islam =:= []) of
                                true ->
                                    case (Boxed =:= nil orelse Boxed =:= []) of
                                        true ->
                                            case (Cset =:= nil orelse Cset =:= []) of
                                                true ->
                                                    case al_null(xa_parlocs_has_kind3_p(Parlocs)) of
                                                        true ->
                                                            case (not al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(Bmod2), Fname))) of
                                                                true ->
                                                                    xa_o2_fn_noalloc_p(Fname, Bmod2);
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
    Pfx = xa_emit_prologue_stack_guard(Bmod2, nil),
    Pfx_1 = xa_emit_lam_clo_save(Islam, Pfx),
    Pfx_2 = case al_truthy(Hasu) of
        true -> xa_emit_param_entry(Parlocs, 0, Pfx_1);
        false -> xa_emit_param_entry_typed(Parlocs, Ptypes, 0, Flbl, Allowbig, Bmod2, Pfx_1)
    end,
    Pfx_3 = xa_emit_reset_extra(Arity, Pfx_2),
    Pfx_4 = xa_emit_prof_entry(Fname, Bmod2, Pfx_3),
    Pfx_5 = xa_rev_prepend(Licmcode, Pfx_4),
    Pfx_6 = xa_emit_opt_label(Bodylbl, Pfx_5),
    Pfx_7 = xa_emit_sandbox_fuel(Bmod2, Pfx_6),
    Chunks = [lists:reverse(Pfx_7), Bodycode, Coldcode, Licmcold],
    Dyn = case (al_truthy(Isnoalloc) orelse (not al_truthy(xa_cmod_o2_p(Bmod2)))) of
        true -> nil;
        false ->
            xa_gcd_run(
                Chunks,
                Nslots,
                3,
                xa_cmod_xcmdata(Bmod2),
                xa_cmod_xcmdata(Mod),
                #{},
                al_wrap((al_len(al_car(Chunks)) + al_len(Bodycode)))
            )
    end,
    Buf_3 = case al_truthy(Isnoalloc) of
        true -> xa_rt_pro_noalloc(Nslots, Buf_2);
        false -> case (Dyn =:= nil orelse Dyn =:= []) of
            true -> xa_rt_pro_with(Nslots, Profraw, xa_emit_sandbox_stackchk(Bmod2, Nslots, Buf_2));
            false -> xa_rt_pro_dyn(
                Nslots,
                Profraw,
                al_nth(2, Dyn),
                al_car(Dyn),
                xa_emit_sandbox_stackchk(Bmod2, Nslots, Buf_2)
            )
        end
    end,
    Buf_4 = case (Dyn =:= nil orelse Dyn =:= []) of
        true -> xa_gcd_push_chunks(Chunks, Buf_3);
        false -> xa_gcd_rewrite(al_car(Chunks), al_cdr(Chunks), 0, al_nth(1, Dyn), Buf_3)
    end,
    xa_cmod_upd(Bmod2, ':code', Buf_4, ':cold', Savedcold, ':o2', xa_cmod_xcmo2(Mod)).

%% Emit the counted-frame prologue of xa-gcd-run: push rbp, the initial count (3 = rbx/r14/r15 in running mode, the
%% largest needed count in static mode) and rbx/r14/r15, then reserve the other GC slots and raw scratch without
%% nil-filling them, nil-filling only the slots in INITMASK.
xa_rt_pro_dyn(Nslots, Rawb, Count, Initmask, Acc) ->
    Buf = xa_asm(Acc, push(5)),
    Buf_1 = xa_asm(Buf, mov_rr(5, 4)),
    Buf_2 = xa_asm(Buf_1, push_i(Count)),
    Buf_3 = xa_asm(Buf_2, push(3)),
    Buf_4 = xa_asm(Buf_3, push(14)),
    Buf_5 = xa_asm(Buf_4, push(15)),
    Sub = ((8 * (Nslots - 3)) + Rawb),
    Buf_6 = case (Sub > 0) of
        true -> xa_asm(Buf_5, sub_ri(4, Sub));
        false -> Buf_5
    end,
    xa_gcd_emit_fills(Initmask, 0, Buf_6).

%% Reserve 8 raw stack bytes for the entry RDTSC timestamp when profiling a named function.
xa_prof_raw_bytes(Fname, Mod) ->
    case (al_truthy(xa_cmod_xcmprof(Mod)) andalso (al_len(Fname) > 0)) of
        true -> 8;
        false -> 0
    end.

%% Store a lambda's incoming closure pointer (`r10`) into frame slot 0 (`[rbp-40]`) at lambda entry.
xa_emit_lam_clo_save(Islam, Acc) ->
    case (Islam =:= nil orelse Islam =:= []) of
        true -> Acc;
        false -> xa_asm(Acc, mov_mr(5, -40, 10))
    end.

%% Emit a 16-byte-aligned label when non-empty (used for self-TCO loop headers).
xa_emit_opt_label(Lbl, Acc) ->
    case (al_len(Lbl) =:= 0) of
        true -> Acc;
        false ->
            Buf = xa_asm(Acc, align16()),
            xa_asm(Buf, label(Lbl))
    end.

%% Convert a 0..15 nibble to its lowercase hexadecimal character for JSON string escaping.
xa_hex_digit(D) ->
    al_sub("0123456789abcdef", D, (D + 1)).

%% Format a control character code (`< 32`) as a JSON `\u00xx` escape sequence.
xa_json_u00(C) ->
    Hi = al_div(C, 16),
    Lo = al_mod(C, 16),
    ("\\u00" ++ (xa_hex_digit(Hi) ++ xa_hex_digit(Lo))).

%% Iteratively escape quotes, backslashes, and control characters for `--trace` JSON output.
xa_json_esc_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> xa_join_rev(Acc);
        false ->
            C = al_at(S, I),
            P = case (C =:= 34) of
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
                                    true -> xa_json_u00(C);
                                    false -> al_sub(S, I, (I + 1))
                                end
                            end
                        end
                    end
                end
            end,
            xa_json_esc_loop(S, (I + 1), N, al_cons(P, Acc))
    end.

%% Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
xa_json_esc_str(S) ->
    xa_std_jx_loop(S, 0, al_len(S), nil).

%% Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
xa_trace_fresh_params(Params, Idx, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_trace_fresh_params(al_cdr(Params), (Idx + 1), al_cons(al_sym(("__xa_tr_p" ++ al_str(Idx))), Acc))
    end.

%% Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
xa_trace_param_bnds(Params, Tparams, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_trace_param_bnds(
                al_cdr(Params),
                al_cdr(Tparams),
                al_cons([al_car(Params), al_car(Tparams)], Acc)
            )
    end.

%% Reuse AIR's return-arity analysis on the uninstrumented functions. A
%% dynamic tail call reserves all result slots so its caller can still bind
%% any of the values, including the nils supplied for unavailable slots.
xa_trace_retcnt_defs(Names, Funs, Declarations, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            Fn = xa_sb_get_val(Name, Funs),
            Body = al_nth(3, Fn),
            ExternP = (Body =:= nil orelse Body =:= []),
            Params = xa_param_names_list(al_nth(2, Fn), nil),
            ScalarP = (xa_sb_get_val(Name, Declarations) =:= 1),
            Arity = case (al_truthy(ExternP) andalso (not al_truthy(ScalarP))) of
                true -> -1;
                false -> 1
            end,
            Item = [
                Name,
                nil,
                Arity,
                0,
                Body,
                nil,
                nil,
                nil,
                case ExternP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ScalarP end,
                Params
            ],
            xa_trace_retcnt_defs(al_cdr(Names), Funs, Declarations, al_cons(Item, Acc))
    end.

%% Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
xa_trace_retcounts(Mod) ->
    Funs = xa_cmod_xcmfuns(Mod),
    Declarations = xa_nth_safe(5, xa_cmod_cflags(Mod)),
    Defs = xa_trace_retcnt_defs(
        case (Funs =:= nil orelse Funs =:= []) of
            true -> nil;
            false -> maps:keys(Funs)
        end,
        Funs,
        Declarations,
        nil
    ),
    Seed = xa_air_l_fnsigs_to_retmap_defs(Defs, #{}),
    xa_air_l_retcnt_fp_loop(Defs, Seed, al_wrap((xa_list_len(Defs) + 2))).

%% Test whether a compiler runtime flag consumes the following argv element as its value.
xa_cli_val_flag_p(A) ->
    xa_str_in(
        A,
        "--call",
        "--args",
        "--arg",
        "--int-arg",
        "--file-arg",
        "--file-arg2",
        "--aln-file-arg",
        "--aln-manifest",
        "--out",
        "--out-elf",
        "--out-elf-hex",
        "--out-elf-raw",
        "--jit-aln",
        "--gc-size",
        "--gc-thresh",
        "-s",
        "--bench",
        "--repl-init",
        "--repl-step",
        "--repl-reply",
        "--turn-sep",
        "--script-file"
    ).

%% Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
xa_cli_no_typecheck_loop(Argv) ->
    case al_null((is_list(Argv) andalso Argv =/= [])) of
        true -> nil;
        false ->
            A = al_car(Argv),
            case (A =:= "--") of
                true -> nil;
                false -> case (A =:= "--no-typecheck") of
                    true -> true;
                    false -> case al_truthy(xa_cli_val_flag_p(A)) of
                        true -> Rest = al_cdr(Argv),
                        case (is_list(Rest) andalso Rest =/= []) of
                            true -> xa_cli_no_typecheck_loop(al_cdr(Rest));
                            false -> nil
                        end;
                        false -> xa_cli_no_typecheck_loop(al_cdr(Argv))
                    end
                end
            end
    end.

%% Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
% !caps: !io
xa_cli_no_typecheck_direct_p() ->
    Av = sys_argv(),
    case (is_list(Av) andalso Av =/= []) of
        true -> xa_cli_no_typecheck_loop(al_cdr(Av));
        false -> nil
    end.

%% Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
% !caps: (!io !try)
xa_cli_no_typecheck_p() ->
    R = al_try(fun() -> sys_argv() end),
    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
        true -> xa_cli_no_typecheck_loop(al_cdr(al_at(R, 1)));
        false -> nil
    end.

%% Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
xa_cli_strict_types_loop(Argv) ->
    case al_null((is_list(Argv) andalso Argv =/= [])) of
        true -> nil;
        false ->
            A = al_car(Argv),
            case (A =:= "--") of
                true -> nil;
                false -> case (A =:= "--strict-types") of
                    true -> true;
                    false -> case al_truthy(xa_cli_val_flag_p(A)) of
                        true -> Rest = al_cdr(Argv),
                        case (is_list(Rest) andalso Rest =/= []) of
                            true -> xa_cli_strict_types_loop(al_cdr(Rest));
                            false -> nil
                        end;
                        false -> xa_cli_strict_types_loop(al_cdr(Argv))
                    end
                end
            end
    end.

%% Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
% !caps: !io
xa_cli_strict_types_direct_p() ->
    Av = sys_argv(),
    case (is_list(Av) andalso Av =/= []) of
        true -> xa_cli_strict_types_loop(al_cdr(Av));
        false -> nil
    end.

%% Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
% !caps: (!io !try)
xa_cli_strict_types_p() ->
    R = al_try(fun() -> sys_argv() end),
    case ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1))) of
        true -> xa_cli_strict_types_loop(al_cdr(al_at(R, 1)));
        false -> nil
    end.

%% Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5 and slot 7 (`pend`).
xa_cflags_with_tc(Cflags, NoTc, StrictTc) ->
    Pend = xa_nth_safe(7, Cflags),
    case ((NoTc =:= nil orelse NoTc =:= []) andalso (StrictTc =:= nil orelse StrictTc =:= [])) of
        true -> Cflags;
        false -> case (StrictTc =:= nil orelse StrictTc =:= []) of
            true -> case (Pend =:= nil orelse Pend =:= []) of
                true ->
                    [
                        xa_nth_safe(0, Cflags),
                        xa_nth_safe(1, Cflags),
                        xa_nth_safe(2, Cflags),
                        xa_nth_safe(3, Cflags),
                        xa_nth_safe(4, Cflags),
                        xa_nth_safe(5, Cflags),
                        true
                    ];
                false ->
                    [
                        xa_nth_safe(0, Cflags),
                        xa_nth_safe(1, Cflags),
                        xa_nth_safe(2, Cflags),
                        xa_nth_safe(3, Cflags),
                        xa_nth_safe(4, Cflags),
                        xa_nth_safe(5, Cflags),
                        true,
                        Pend
                    ]
            end;
            false -> [
                xa_nth_safe(0, Cflags),
                xa_nth_safe(1, Cflags),
                xa_nth_safe(2, Cflags),
                xa_nth_safe(3, Cflags),
                xa_nth_safe(4, Cflags),
                xa_nth_safe(5, Cflags),
                (not (NoTc =:= nil orelse NoTc =:= [])),
                Pend,
                true
            ]
        end
    end.

%% Return `cflags` with slot 6 (`no-tc`) set to `t` when `no-tc` is truthy, preserving slots 0..5, slot 7 (`pend`), and slot 8 (`strict-tc`).
xa_cflags_with_no_tc(Cflags, NoTc) ->
    case (NoTc =:= nil orelse NoTc =:= []) of
        true -> Cflags;
        false -> xa_cflags_with_tc(Cflags, true, xa_nth_safe(8, Cflags))
    end.

%% Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
xa_cmod_no_typecheck_p(Mod) ->
    (not al_null(xa_nth_safe(6, xa_cmod_cflags(Mod)))).

%% Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
xa_cmod_strict_types_p(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    (al_null(xa_nth_safe(6, Cf)) andalso (not al_null(xa_nth_safe(8, Cf)))).

%% Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
xa_trace_cache_retcounts(Mod) ->
    case al_null(xa_cmod_trace_fn(Mod)) of
        true -> Mod;
        false ->
            Cf = xa_cmod_cflags(Mod),
            xa_cmod_set_cflags(
                Mod,
                xa_cflags_with_tc(
                    [
                        al_nth(0, Cf),
                        al_nth(1, Cf),
                        al_nth(2, Cf),
                        al_nth(3, Cf),
                        xa_trace_retcounts(Mod),
                        xa_nth_safe(5, Cf),
                        nil,
                        xa_nth_safe(7, Cf)
                    ],
                    xa_nth_safe(6, Cf),
                    xa_nth_safe(8, Cf)
                )
            )
    end.

%% Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
xa_trace_retcnt(Name, Params, Body, Mod) ->
    case (xa_cmod_declared_retcnt(Name, Mod) =:= 1) of
        true -> 1;
        false ->
            Cached = xa_nth_safe(4, xa_cmod_cflags(Mod)),
            Counts = case (Cached =:= nil orelse Cached =:= []) of
                true -> xa_trace_retcounts(Mod);
                false -> Cached
            end,
            xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(Body, xa_param_names_list(Params, nil), Counts))
    end.

%% Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
xa_trace_result_names(N, Idx, Acc) ->
    case (Idx >= N) of
        true -> lists:reverse(Acc);
        false -> xa_trace_result_names(N, al_wrap((Idx + 1)), al_cons(al_sym(("__xa_tr_r" ++ al_str(Idx))), Acc))
    end.

%% Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
xa_wrap_trace_body(Fname, Params, Tparams, Body, Retcnt) ->
    Pbnds = xa_trace_param_bnds(Params, Tparams, nil),
    BodyExpr = case (Pbnds =:= nil orelse Pbnds =:= []) of
        true -> case (Body =:= nil orelse Body =:= []) of
            true -> nil;
            false -> case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> ['let' | al_cons(nil, Body)]
            end
        end;
        false -> case (Body =:= nil orelse Body =:= []) of
            true -> ['let', Pbnds, nil];
            false -> ['let' | al_cons(Pbnds, Body)]
        end
    end,
    Efn = xa_json_esc_str(Fname),
    Results = xa_trace_result_names(Retcnt, 0, nil),
    Primary = al_car(Results),
    Emit = [
        'print-err',
        [
            cat,
            ("TRACE {\"fn\":\"" ++ (Efn ++ "\",\"args\":")),
            [
                cat,
                '__xa_tr_args',
                [
                    cat,
                    ",\"ret\":",
                    [
                        cat,
                        ['xa-std-json-str', ['format-sexp', Primary]],
                        [cat, ",\"ns\":", [cat, [str, ['-', ['sys-time-ns'], '__xa_tr_t0']], "}"]]
                    ]
                ]
            ]
        ]
    ],
    ResultExpr = case (Retcnt =:= 1) of
        true -> ['let', [[Primary, BodyExpr]], Emit, Primary];
        false -> ['mv-let', Results, BodyExpr, Emit, al_cons(values, Results)]
    end,
    [
        [
            'let',
            [['__xa_tr_args', ['xa-std-json-str', ['format-sexp', al_cons(list, Tparams)]]]],
            ['let', [['__xa_tr_t0', ['sys-time-ns']]], ResultExpr]
        ]
    ].

%% Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
xa_maybe_trace_fn(Fname, Params, Body, Mod) ->
    case al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(Mod), Fname)) of
        true ->
            Tparams = xa_trace_fresh_params(Params, 0, nil),
            Retcnt = xa_trace_retcnt(Fname, Params, Body, Mod),
            al_cons(Tparams, xa_wrap_trace_body(Fname, Params, Tparams, Body, Retcnt));
        false -> al_cons(Params, Body)
    end.

%% Compile every top-level function and its immediate lifted lambdas in module order into the module's IR buffer.
xa_compile_defuns_loop(Names, Mod) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Mod;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Params = al_nth(2, Frec),
            Body = al_nth(3, Frec),
            Flbl = xa_fn_lbl_of(Fid, Fname, Mod),
            Tr = xa_maybe_trace_fn(Fname, Params, Body, Mod),
            _Th1 = Mod,
            _Th2 = xa_compile_fn_common(Flbl, Fname, al_car(Tr), al_cdr(Tr), nil, nil, _Th1),
            _Th3 = xa_compile_lambdas_loop(_Th2),
            xa_compile_defuns_loop(al_cdr(Names), _Th3)
    end.

%% Drain and compile all lifted lambda bodies (including nested lambdas discovered during lambda compilation) until empty.
xa_compile_lambdas_loop(Mod) ->
    Lams = xa_cmod_xcmlams(Mod),
    case (Lams =:= nil orelse Lams =:= []) of
        true -> Mod;
        false ->
            _Th1 = xa_cmod_upd(Mod, ':lams', nil),
            _Th2 = xa_compile_lam_batch(lists:reverse(Lams), _Th1),
            xa_compile_lambdas_loop(_Th2)
    end.

%% Compile one batch of lifted `(lid params body fspecs)` lambda records into `xlam_*` functions.
xa_compile_lam_batch(Lams, Mod) ->
    case (Lams =:= nil orelse Lams =:= []) of
        true -> Mod;
        false ->
            Lr = al_car(Lams),
            Lid = al_car(Lr),
            Ps = al_nth(1, Lr),
            Body = al_nth(2, Lr),
            Fspecs = al_nth(3, Lr),
            Llbl = xa_obj_sym("xlam_", Lid, Mod),
            Mod2 = xa_compile_fn_common(Llbl, "", Ps, Body, Fspecs, true, Mod),
            xa_compile_lam_batch(al_cdr(Lams), Mod2)
    end.

%% Emit a fixed runtime-hook trampoline (`xfn___xa_*`) jumping to the stdlib implementation or `rt_err_type` if shaken out.
xa_emit_hook_alias(Hlbl, Fname, Mod) ->
    case al_truthy(xa_str_in_list_p(Fname, xa_cmod_xcmfunord(Mod))) of
        true ->
            Hit = xa_sb_get(Fname, xa_cmod_xcmfuns(Mod)),
            Fid = al_car(al_cdr(Hit)),
            Flbl = xa_fn_lbl_of(Fid, Fname, Mod),
            M1 = xa_emit(Mod, label(Hlbl)),
            xa_emit(M1, jmp(Flbl));
        false ->
            M1_1 = xa_emit(Mod, label(Hlbl)),
            xa_emit(M1_1, jmp("rt_err_type"))
    end.

%% Emit all fixed runtime-to-stdlib bridge hooks (`parse-lisp`, `format-sexp`, `format-program`, `sort-keys`, `f64-parse`).
xa_emit_stdlib_hooks_in(Mod) ->
    _Th1 = Mod,
    _Th2 = xa_emit_hook_alias("xfn___xa_parse_lisp", "xa-std-parse-lisp", _Th1),
    _Th3 = xa_emit_hook_alias("xfn___xa_format_sexp", "xa-std-format-sexp", _Th2),
    _Th4 = xa_emit_hook_alias("xfn___xa_format_program", "xa-std-format-program", _Th3),
    _Th5 = xa_emit_hook_alias("xfn___xa_sort_keys", "xa-std-sort-keys", _Th4),
    xa_emit_hook_alias("xfn___xa_f64_parse", "xa-std-f64-parse", _Th5).

%% Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
xa_obj_sym(Pfx, Id, Mod) ->
    Op = xa_cmod_xcmobjpfx(Mod),
    case (al_len(Op) =:= 0) of
        true -> (Pfx ++ al_str(Id));
        false -> xa_cat3(Op, Pfx, al_str(Id))
    end.

%% Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
xa_is_local_fn_p(Fname, Mod) ->
    Hit = xa_sb_get(Fname, xa_cmod_xcmlocals(Mod)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> nil;
        false -> al_cdr(Hit)
    end.

%% Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
xa_fn_lbl_of(Fid, Fname, Mod) ->
    Op = xa_cmod_xcmobjpfx(Mod),
    case (al_len(Op) =:= 0) of
        true -> ("xfn_" ++ al_str(Fid));
        false -> case al_truthy(xa_is_local_fn_p(Fname, Mod)) of
            true -> xa_cat3(Op, "xfn:", Fname);
            false -> ("xfn:" ++ Fname)
        end
    end.

%% Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
xa_clo_lbl_of(Fid, Fname, Mod) ->
    Op = xa_cmod_xcmobjpfx(Mod),
    case (al_len(Op) =:= 0) of
        true -> ("xclo_" ++ al_str(Fid));
        false -> case al_truthy(xa_is_local_fn_p(Fname, Mod)) of
            true -> xa_cat3(Op, "xclo:", Fname);
            false -> ("xclo:" ++ Fname)
        end
    end.

%% Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
xa_ctx_alloc_slot(Ctx) ->
    S = xa_fnctx_xfcslot(Ctx),
    Ns = (S + 1),
    Mx = xa_max2(xa_fnctx_xfcmaxslot(Ctx), Ns),
    Nctx = xa_fnctx_upd(Ctx, ':slot', Ns, ':maxslot', Mx),
    al_cons(S, Nctx).

%% Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
xa_ctx_alloc_slots(Cnt, Ctx) ->
    S = xa_fnctx_xfcslot(Ctx),
    Ns = (S + Cnt),
    Mx = xa_max2(xa_fnctx_xfcmaxslot(Ctx), Ns),
    Nctx = xa_fnctx_upd(Ctx, ':slot', Ns, ':maxslot', Mx),
    al_cons(S, Nctx).

%% Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
xa_ctx_restore_slot(Saved, Ctx) ->
    xa_fnctx_upd(Ctx, ':slot', Saved).

%% Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
xa_cg_int_into(N, Reg, Mod) ->
    case al_truthy(xa_fixnum_fits(N)) of
        true -> xa_cg_int_fix_into(N, Reg, Mod);
        false ->
            Pair = xa_cmod_intern_big(al_str(N), Mod),
            Bid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            Lbl = xa_obj_sym("xbig_", Bid, Mod2),
            xa_emit(Mod2, mov_rrip(Reg, Lbl))
    end.

%% Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
xa_cg_int_fix_into(N, Reg, Mod) ->
    N8 = (N * 8),
    xa_emit(Mod, mov_ri(Reg, N8)).

%% Materialize an integer literal into the primary result register rax.
xa_cg_int(N, Mod) ->
    xa_cg_int_into(N, 0, Mod).

%% Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
xa_cg_str_into(S, Reg, Mod) ->
    case (al_len(S) =:= 0) of
        true -> xa_emit(Mod, mov_rrip(Reg, "rt_val_empty_str"));
        false ->
            Pair = xa_cmod_intern_str(S, Mod),
            Sid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            Lbl = xa_obj_sym("xstr_", Sid, Mod2),
            Mod3 = xa_emit(Mod2, lea_rip(Reg, Lbl)),
            xa_emit(Mod3, add_ri(Reg, 2))
    end.

%% Materialize a string literal into rax.
xa_cg_str(S, Mod) ->
    xa_cg_str_into(S, 0, Mod).

%% Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
xa_cg_sym_lit_into(Sname, Reg, Mod) ->
    Low = string:lowercase(Sname),
    case (Low =:= "t") of
        true -> xa_emit(Mod, mov_rrip(Reg, "rt_val_t"));
        false ->
            Pair = xa_cmod_intern_sym(Low, Mod),
            Sid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            Lbl = xa_obj_sym("xsym_", Sid, Mod2),
            xa_emit(Mod2, mov_rrip(Reg, Lbl))
    end.

%% Materialize a symbol literal into rax.
xa_cg_sym_lit(Sname, Mod) ->
    xa_cg_sym_lit_into(Sname, 0, Mod).

%% Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
xa_init_syms_buf(Symord, Objpfx, Buf) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Buf;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Nm = al_cdr(Ent),
            Idstr = al_str(Sid),
            Slbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xsym_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xsym_", Idstr)
            end,
            Nlbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xsymn_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xsymn_", Idstr)
            end,
            B1 = xa_asm(Buf, lea_rip(7, Nlbl), mov_ri(6, al_len(Nm)), call("rt_intern_buf"), mov_ripr(Slbl, 0)),
            xa_init_syms_buf(al_cdr(Symord), Objpfx, B1)
    end.

%% Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
xa_init_bigs_buf(Bigord, Objpfx, Buf) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Buf;
        false ->
            Ent = al_car(Bigord),
            Bid = al_car(Ent),
            Dec = al_cdr(Ent),
            Idstr = al_str(Bid),
            Blbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xbig_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xbig_", Idstr)
            end,
            Nlbl = case (al_len(Objpfx) =:= 0) of
                true -> ("xbign_" ++ Idstr);
                false -> xa_cat3(Objpfx, "xbign_", Idstr)
            end,
            B1 = xa_asm(Buf, lea_rip(7, Nlbl), mov_ri(6, al_len(Dec)), call("rt_cstr_to_num"), mov_ripr(Blbl, 0)),
            xa_init_bigs_buf(al_cdr(Bigord), Objpfx, B1)
    end.

%% Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
xa_init_qenv_lbl(Pfx, Id, Objpfx) ->
    case (al_len(Objpfx) =:= 0) of
        true -> (Pfx ++ al_str(Id));
        false -> xa_cat3(Objpfx, Pfx, al_str(Id))
    end.

%% Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
xa_init_preintern_qelems(Xs, Slot, Maxs, W, Mod) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [Maxs, W, Mod];
        false ->
            R = xa_init_preintern_qval(al_car(Xs), Slot, Maxs, W, Mod),
            xa_init_preintern_qelems(al_cdr(Xs), Slot, al_nth(0, R), al_nth(1, R), al_nth(2, R))
    end.

%% Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
xa_init_preintern_qmap(Pairs, Slot, Maxs, W, Mod) ->
    xa_init_preintern_qval(Pairs, Slot, Maxs, al_wrap((W + 2)), Mod).

%% Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark.
xa_init_preintern_qvec(Elems, Slot, Maxs, W, Mod) ->
    case (xa_chk_plen(Elems, 0) < 0) of
        true -> error("Malformed vector literal: improper argument list");
        false ->
            N = xa_list_len(Elems),
            case (N =:= 0) of
                true -> [Maxs, al_wrap((W + 3)), Mod];
                false ->
                    Slot1 = al_wrap((Slot + N)),
                    Max1 = case (Slot1 > Maxs) of
                        true -> Slot1;
                        false -> Maxs
                    end,
                    xa_init_preintern_qelems(Elems, Slot1, Max1, al_wrap((W + 3)), Mod)
            end
    end.

%% Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
xa_init_preintern_qlist(Qv, Slot, Maxs, W, Mod) ->
    Sp = xa_qpair_split(Qv, nil),
    Revs = al_car(Sp),
    Tail = al_cdr(Sp),
    Slot1 = al_wrap((Slot + 1)),
    Max1 = case (Slot1 > Maxs) of
        true -> Slot1;
        false -> Maxs
    end,
    Rt = xa_init_preintern_qval(Tail, Slot1, Max1, al_wrap((W + 1)), Mod),
    xa_init_preintern_qelems(Revs, Slot1, al_nth(0, Rt), al_nth(1, Rt), al_nth(2, Rt)).

%% Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
xa_init_preintern_qval(Qv, Slot, Maxs, W, Mod) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> [Maxs, al_wrap((W + 1)), Mod];
        false -> case is_number(Qv) of
            true -> [
                Maxs,
                al_wrap((W + 1)),
                case al_truthy(xa_fixnum_fits(Qv)) of
                    true -> Mod;
                    false -> al_cdr(xa_cmod_intern_big(al_str(Qv), Mod))
                end
            ];
            false -> case is_list(Qv) of
                true -> [
                    Maxs,
                    al_wrap((W + 1)),
                    case (al_len(Qv) =:= 0) of
                        true -> Mod;
                        false -> al_cdr(xa_cmod_intern_str(Qv, Mod))
                    end
                ];
                false -> case is_atom(Qv) of
                    true -> Low = string:lowercase(al_str(Qv)),
                    [
                        Maxs,
                        al_wrap((W + 1)),
                        case (Low =:= "t") of
                            true -> Mod;
                            false -> al_cdr(xa_cmod_intern_sym(Low, Mod))
                        end
                    ];
                    false -> case is_float(Qv) of
                        true -> Fs = al_str(Qv),
                        [
                            Maxs,
                            al_wrap((W + 2)),
                            case (al_len(Fs) =:= 0) of
                                true -> Mod;
                                false -> al_cdr(xa_cmod_intern_str(Fs, Mod))
                            end
                        ];
                        false -> case al_null((is_list(Qv) andalso Qv =/= [])) of
                            true -> error(("Unsupported quoted literal value: " ++ format_sexp(Qv)));
                            false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_vec_lit")) of
                                true -> xa_init_preintern_qvec(al_cdr(Qv), Slot, Maxs, W, Mod);
                                false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_map_lit")) of
                                    true -> xa_init_preintern_qmap(al_cdr(Qv), Slot, Maxs, W, Mod);
                                    false -> xa_init_preintern_qlist(Qv, Slot, Maxs, W, Mod)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
xa_init_preintern_quotes(Quos, Slot, Maxs, Totw, Wacc, Mod) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> [Maxs, Totw, lists:reverse(Wacc), Mod];
        false ->
            Ent = al_car(Quos),
            R = xa_init_preintern_qval(al_cdr(Ent), Slot, Maxs, 0, Mod),
            Nmax = al_nth(0, R),
            Qw = al_nth(1, R),
            Nmod = al_nth(2, R),
            xa_init_preintern_quotes(
                al_cdr(Quos),
                Slot,
                Nmax,
                al_wrap((Totw + Qw)),
                al_cons(al_cons(Qw, Ent), Wacc),
                Nmod
            )
    end.

%% Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
xa_init_emit_str_buf(S, Reg, Qenv, Acc) ->
    case (al_len(S) =:= 0) of
        true -> al_cons([16, Reg, "rt_val_empty_str"], Acc);
        false ->
            Lbl = xa_init_qenv_lbl("xstr_", maps:get(S, al_at(Qenv, 1), nil), al_at(Qenv, 3)),
            [[11, Reg, 2] | al_cons([15, Reg, Lbl], Acc)]
    end.

%% Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
xa_init_qval_atom_p(Qv) ->
    ((Qv =:= nil orelse Qv =:= []) orelse
        (is_number(Qv) andalso (not is_float(Qv))) orelse
        is_list(Qv) orelse
        is_atom(Qv)).

%% Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
xa_init_emit_qmap_buf(Pairs, Slot, Qenv, Acc) ->
    A1 = xa_init_emit_qval_dst(Pairs, 7, Slot, Qenv, Acc),
    al_cons([9, "rt_b_map_from_pairs"], A1).

%% Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
xa_init_emit_qvec_loop_buf(Elems, Sl, Slot1, Qenv, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xa_init_emit_qval_dst(al_car(Elems), 0, Slot1, Qenv, _Th1),
            _Th3 = al_cons([3, 5, xa_slot_off(Sl), 0], _Th2),
            xa_init_emit_qvec_loop_buf(al_cdr(Elems), al_wrap((Sl - 1)), Slot1, Qenv, _Th3)
    end.

%% Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator.
xa_init_emit_qvec_buf(Elems, Slot, Qenv, Acc) ->
    N = xa_list_len(Elems),
    case (N =:= 0) of
        true -> [[9, "rt_b_vec"] | [[4, 6, 0] | al_cons([4, 7, 0], Acc)]];
        false ->
            Slot1 = al_wrap((Slot + N)),
            Topsl = al_wrap((Slot1 - 1)),
            A1 = xa_init_emit_qvec_loop_buf(Elems, Topsl, Slot1, Qenv, Acc),
            [[9, "rt_b_vec"] | [[14, 6, 5, xa_slot_off(Topsl)] | al_cons([4, 7, N], A1)]]
    end.

%% Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
%% steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
xa_init_emit_qlist_cons_buf(Revs, Toff, Slot1, Qenv, Acc) ->
    case (Revs =:= nil orelse Revs =:= []) of
        true -> Acc;
        false ->
            El = al_car(Revs),
            case al_truthy(xa_init_qval_atom_p(El)) of
                true ->
                    _Th1 = Acc,
                    _Th2 = al_cons([1, 6, 0], _Th1),
                    _Th3 = xa_init_emit_qval_dst(El, 7, Slot1, Qenv, _Th2),
                    _Th4 = al_cons([9, "rt_b_cons"], _Th3),
                    xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, _Th4);
                false ->
                    A1 = al_cons([3, 5, Toff, 0], Acc),
                    A2 = xa_init_emit_qval_dst(El, 7, Slot1, Qenv, A1),
                    A3 = [[9, "rt_b_cons"] | al_cons([2, 6, 5, Toff], A2)],
                    xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, A3)
            end
    end.

%% Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
xa_init_emit_qlist_buf(Qv, Slot, Qenv, Acc) ->
    Sp = xa_qpair_split(Qv, nil),
    Revs = al_car(Sp),
    Tail = al_cdr(Sp),
    Toff = xa_slot_off(Slot),
    Slot1 = al_wrap((Slot + 1)),
    El0 = al_car(Revs),
    case al_truthy(xa_init_qval_atom_p(El0)) of
        true ->
            _Th1 = Acc,
            _Th2 = xa_init_emit_qval_dst(Tail, 6, Slot1, Qenv, _Th1),
            _Th3 = xa_init_emit_qval_dst(El0, 7, Slot1, Qenv, _Th2),
            _Th4 = al_cons([9, "rt_b_cons"], _Th3),
            xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, _Th4);
        false ->
            A1 = xa_init_emit_qval_dst(Tail, 0, Slot1, Qenv, Acc),
            A2 = al_cons([3, 5, Toff, 0], A1),
            A3 = xa_init_emit_qval_dst(El0, 7, Slot1, Qenv, A2),
            A4 = [[9, "rt_b_cons"] | al_cons([2, 6, 5, Toff], A3)],
            xa_init_emit_qlist_cons_buf(al_cdr(Revs), Toff, Slot1, Qenv, A4)
    end.

%% Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
xa_init_emit_qval_dst(Qv, Dst, Slot, Qenv, Acc) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> al_cons([4, Dst, 7], Acc);
        false -> case (is_number(Qv) andalso (not is_float(Qv))) of
            true -> case al_truthy(xa_fixnum_fits(Qv)) of
                true -> al_cons([4, Dst, (Qv * 8)], Acc);
                false ->
                    Lbl = xa_init_qenv_lbl("xbig_", maps:get(al_str(Qv), al_at(Qenv, 2), nil), al_at(Qenv, 3)),
                    al_cons([16, Dst, Lbl], Acc)
            end;
            false -> case is_list(Qv) of
                true -> xa_init_emit_str_buf(Qv, Dst, Qenv, Acc);
                false -> case is_atom(Qv) of
                    true -> Low = string:lowercase(al_str(Qv)),
                    case (Low =:= "t") of
                        true -> al_cons([16, Dst, "rt_val_t"], Acc);
                        false ->
                            Lbl_1 = xa_init_qenv_lbl("xsym_", maps:get(Low, al_at(Qenv, 0), nil), al_at(Qenv, 3)),
                            al_cons([16, Dst, Lbl_1], Acc)
                    end;
                    false -> case is_float(Qv) of
                        true -> A1 = al_cons([9, "rt_b_f64"], xa_init_emit_str_buf(al_str(Qv), 7, Qenv, Acc)),
                        case (Dst =:= 0) of
                            true -> A1;
                            false -> al_cons([1, Dst, 0], A1)
                        end;
                        false -> case al_null((is_list(Qv) andalso Qv =/= [])) of
                            true -> error(("Unsupported quoted literal value: " ++ format_sexp(Qv)));
                            false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_vec_lit")) of
                                true -> A1_1 = xa_init_emit_qvec_buf(al_cdr(Qv), Slot, Qenv, Acc),
                                case (Dst =:= 0) of
                                    true -> A1_1;
                                    false -> al_cons([1, Dst, 0], A1_1)
                                end;
                                false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_map_lit")) of
                                    true -> A1_2 = xa_init_emit_qmap_buf(al_cdr(Qv), Slot, Qenv, Acc),
                                    case (Dst =:= 0) of
                                        true -> A1_2;
                                        false -> al_cons([1, Dst, 0], A1_2)
                                    end;
                                    false -> A1_3 = xa_init_emit_qlist_buf(Qv, Slot, Qenv, Acc),
                                    case (Dst =:= 0) of
                                        true -> A1_3;
                                        false -> al_cons([1, Dst, 0], A1_3)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
xa_init_emit_qval_buf(Qv, Slot, Qenv, Acc) ->
    xa_init_emit_qval_dst(Qv, 0, Slot, Qenv, Acc).

%% Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
xa_init_par_quotes_loop(Quos, Slot, O2p, Qenv, Csst) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Csst;
        false ->
            Ent = al_car(Quos),
            Qid = al_car(Ent),
            Qv = al_cdr(Ent),
            Qlbl = xa_init_qenv_lbl("xq_", Qid, al_at(Qenv, 3)),
            A1 = xa_init_emit_qval_dst(Qv, 0, Slot, Qenv, nil),
            A2 = al_cons([17, Qlbl, 0], A1),
            Ir = lists:reverse(A2),
            Nsst = xa_stream_add_fn_ir_norm(Ir, al_car(Csst), 0, al_nth(1, Csst), al_nth(2, Csst)),
            xa_init_par_quotes_loop(al_cdr(Quos), Slot, O2p, Qenv, Nsst)
    end.

%% `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
xa_init_par_quote_chunk(Task) ->
    Quos = al_nth(0, Task),
    Slot = al_nth(1, Task),
    O2p = al_nth(2, Task),
    Qenv = al_nth(3, Task),
    Csst = xa_init_par_quotes_loop(Quos, Slot, O2p, Qenv, xa_stream_new(0, nil)),
    Cpos = al_car(Csst),
    Packed = xa_par_pack_cacc(al_nth(2, Csst), 0, nil, nil),
    [Cpos, al_nth(0, Packed), al_nth(1, Packed), al_nth(2, Packed)].

%% Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
xa_init_split_wquos(Wquos, Remk, Target, Cur, Curw, Acc) ->
    case (Wquos =:= nil orelse Wquos =:= []) of
        true -> lists:reverse(case (Cur =:= nil orelse Cur =:= []) of
    true -> Acc;
    false -> al_cons(lists:reverse(Cur), Acc)
end);
        false -> case (Remk =< 1) of
            true -> xa_init_split_wquos(al_cdr(Wquos), 1, Target, al_cons(al_cdr(al_car(Wquos)), Cur), Curw, Acc);
            false -> It = al_car(Wquos),
            W = al_car(It),
            Ent = al_cdr(It),
            Nw = al_wrap((Curw + W)),
            case ((not (Cur =:= nil orelse Cur =:= [])) andalso (Nw >= Target)) of
                true ->
                    xa_init_split_wquos(
                        al_cdr(Wquos),
                        al_wrap((Remk - 1)),
                        Target,
                        [Ent],
                        W,
                        al_cons(lists:reverse(Cur), Acc)
                    );
                false -> xa_init_split_wquos(al_cdr(Wquos), Remk, Target, al_cons(Ent, Cur), Nw, Acc)
            end
        end
    end.

%% Build a vector of parallel quote-worker tasks from partitioned quote chunks.
xa_init_mk_qtasks(Chunks, Slot, O2p, Qenv, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false -> xa_init_mk_qtasks(al_cdr(Chunks), Slot, O2p, Qenv, al_cons([al_car(Chunks), Slot, O2p, Qenv], Acc))
    end.

%% Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
xa_init_merge_qchunks(ResVec, Idx, N, Vbase, Pos, Gtbl, Acc) ->
    case (Idx >= N) of
        true -> [Pos, Gtbl, Acc];
        false ->
            Ch = al_at(ResVec, Idx),
            Cpos = al_nth(0, Ch),
            Plen = al_nth(1, Ch),
            Pvec = al_nth(2, Ch),
            Rels = al_nth(3, Ch),
            Cvbase = al_wrap((Vbase + Pos)),
            Nacc = case (Plen =:= 0) of
                true -> Acc;
                false -> al_cons(al_vec([Pvec, Plen, Rels, Cvbase]), Acc)
            end,
            xa_init_merge_qchunks(ResVec, al_wrap((Idx + 1)), N, Vbase, al_wrap((Pos + Cpos)), Gtbl, Nacc)
    end.

%% Compile pre-interned weighted quotes in parallel chunks and stream their packed byte chunks onto `sst`.
xa_init_stream_par_quotes(Wquos, Totw, Slot, O2p, Mod, Vbase, Sst) ->
    Nw = case (Totw >= 4000) of
        true -> 8;
        false -> 4
    end,
    Target = begin
        T0 = al_wrap(al_div(al_wrap((Totw + al_wrap((Nw - 1)))), Nw)),
        case (T0 < 1) of
            true -> 1;
            false -> T0
        end
    end,
    Chunks = xa_init_split_wquos(Wquos, Nw, Target, nil, 0, nil),
    Qenv = al_vec([xa_cmod_xcmsyms(Mod), xa_cmod_xcmstrs(Mod), xa_cmod_xcmbigs(Mod), xa_cmod_xcmobjpfx(Mod)]),
    Tasks = xa_init_mk_qtasks(Chunks, Slot, O2p, Qenv, nil),
    ResVec = pmap_vec(fun xa_init_par_quote_chunk/1, Tasks),
    xa_init_merge_qchunks(ResVec, 0, al_len(ResVec), Vbase, al_car(Sst), al_nth(1, Sst), al_nth(2, Sst)).

%% Emit startup code interning every module symbol literal via `rt_intern_buf` into its `xsym_*` global slot.
xa_init_syms_loop(Symord, Mod) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Mod;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Nm = al_cdr(Ent),
            Slbl = xa_obj_sym("xsym_", Sid, Mod),
            Nlbl = xa_obj_sym("xsymn_", Sid, Mod),
            xa_emit(
                Mod,
                lea_rip(7, Nlbl),
                mov_ri(6, al_len(Nm)),
                call("rt_intern_buf"),
                mov_ripr(Slbl, 0),
                xa_init_syms_loop(al_cdr(Symord))
            )
    end.

%% Emit startup code parsing every module bignum literal via `rt_cstr_to_num` into its `xbig_*` global slot.
xa_init_bigs_loop(Bigord, Mod) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Mod;
        false ->
            Ent = al_car(Bigord),
            Bid = al_car(Ent),
            Dec = al_cdr(Ent),
            Blbl = xa_obj_sym("xbig_", Bid, Mod),
            Nlbl = xa_obj_sym("xbign_", Bid, Mod),
            xa_emit(
                Mod,
                lea_rip(7, Nlbl),
                mov_ri(6, al_len(Dec)),
                call("rt_cstr_to_num"),
                mov_ripr(Blbl, 0),
                xa_init_bigs_loop(al_cdr(Bigord))
            )
    end.

%% Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
%% An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
xa_init_build_qval(Qv, Ctx, Mod) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> al_cons(Ctx, xa_emit(Mod, mov_ri(0, 7)));
        false -> case is_number(Qv) of
            true -> al_cons(Ctx, xa_cg_int(Qv, Mod));
            false -> case is_list(Qv) of
                true -> al_cons(Ctx, xa_cg_str(Qv, Mod));
                false -> case is_atom(Qv) of
                    true -> al_cons(Ctx, xa_cg_sym_lit(al_str(Qv), Mod));
                    false -> case is_float(Qv) of
                        true -> al_cons(Ctx, xa_emit(xa_cg_str_into(al_str(Qv), 7, Mod), call("rt_b_f64")));
                        false -> case al_null((is_list(Qv) andalso Qv =/= [])) of
                            true -> error(("Unsupported quoted literal value: " ++ format_sexp(Qv)));
                            false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_vec_lit")) of
                                true -> xa_init_build_qvec(al_cdr(Qv), Ctx, Mod);
                                false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_map_lit")) of
                                    true -> xa_init_build_qmap(al_cdr(Qv), Ctx, Mod);
                                    false -> xa_init_build_qlist_spine(Qv, Ctx, Mod)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
xa_init_build_qmap(Pairs, Ctx, Mod) ->
    Saved = xa_fnctx_xfcslot(Ctx),
    Rr = xa_init_build_qval(Pairs, Ctx, Mod),
    Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
    M1 = xa_emit(al_cdr(Rr), mov_rr(7, 0), call("rt_b_map_from_pairs")),
    al_cons(Ctx1, M1).

%% Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
xa_init_build_qvec_loop(Elems, Sl, Ctx, Mod) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_init_build_qval(al_car(Elems), Ctx, Mod),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
            M1 = xa_emit(al_cdr(Rr), mov_mr(5, xa_slot_off(Sl), 0)),
            xa_init_build_qvec_loop(al_cdr(Elems), (Sl - 1), Ctx1, M1)
    end.

%% Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`.
xa_init_build_qvec(Elems, Ctx, Mod) ->
    case (xa_chk_plen(Elems, 0) < 0) of
        true -> error("Malformed vector literal: improper argument list");
        false ->
            N = xa_list_len(Elems),
            case (N =:= 0) of
                true -> xa_init_build_qvec0_in(Ctx, Mod);
                false ->
                    Saved = xa_fnctx_xfcslot(Ctx),
                    Sp = xa_ctx_alloc_slots(N, Ctx),
                    Base = al_car(Sp),
                    Ctx1 = al_cdr(Sp),
                    Topsl = ((Base + N) - 1),
                    Ev = xa_init_build_qvec_loop(Elems, Topsl, Ctx1, Mod),
                    Ctx2 = xa_ctx_restore_slot(Saved, al_car(Ev)),
                    al_cons(Ctx2, xa_emit(xa_emit(al_cdr(Ev), mov_ri(7, N)), lea_rm(6, 5, xa_slot_off(Topsl)), call("rt_b_vec")))
            end
    end.

%% Fast path emitting startup construction of an empty quoted vector `#()`.
xa_init_build_qvec0_in(Ctx, Mod) ->
    al_cons(Ctx, xa_emit(Mod, mov_ri(7, 0), mov_ri(6, 0), call("rt_b_vec"))).

%% Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
xa_qpair_split(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> al_cons(Acc, Xs);
        false -> case (is_atom(al_car(Xs)) andalso
            ((al_str(al_car(Xs)) =:= "__xa_vec_lit") orelse (al_str(al_car(Xs)) =:= "__xa_map_lit"))) of
            true -> al_cons(Acc, Xs);
            false -> xa_qpair_split(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
xa_init_qlist_cons_loop(Revs, Stail, Ctx, Mod) ->
    case (Revs =:= nil orelse Revs =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            R1 = xa_init_build_qval(al_car(Revs), Ctx, Mod),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(R1)),
            M1 = xa_emit(al_cdr(R1), mov_rr(7, 0)),
            M2 = xa_emit(M1, mov_rm(6, 5, xa_slot_off(Stail))),
            M3 = xa_emit(M2, call("rt_b_cons")),
            case al_null(al_cdr(Revs)) of
                true -> al_cons(Ctx1, M3);
                false ->
                    M4 = xa_emit(M3, mov_mr(5, xa_slot_off(Stail), 0)),
                    xa_init_qlist_cons_loop(al_cdr(Revs), Stail, Ctx1, M4)
            end
    end.

%% Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
xa_init_build_qlist_spine(Qv, Ctx, Mod) ->
    Sp = xa_qpair_split(Qv, nil),
    Revs = al_car(Sp),
    Tail = al_cdr(Sp),
    Saved = xa_fnctx_xfcslot(Ctx),
    Slp = xa_ctx_alloc_slot(Ctx),
    Stail = al_car(Slp),
    Ctx1 = al_cdr(Slp),
    Rt = xa_init_build_qval(Tail, Ctx1, Mod),
    Ctx2 = xa_ctx_restore_slot(xa_fnctx_xfcslot(Ctx1), al_car(Rt)),
    M1 = xa_emit(al_cdr(Rt), mov_mr(5, xa_slot_off(Stail), 0)),
    Rl = xa_init_qlist_cons_loop(Revs, Stail, Ctx2, M1),
    al_cons(xa_ctx_restore_slot(Saved, al_car(Rl)), al_cdr(Rl)).

%% Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
xa_init_quotes_loop(Quos, Ctx, Mod) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Ent = al_car(Quos),
            Qid = al_car(Ent),
            Qv = al_cdr(Ent),
            Saved = xa_fnctx_xfcslot(Ctx),
            Rr = xa_init_build_qval(Qv, Ctx, Mod),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
            Qlbl = xa_obj_sym("xq_", Qid, al_cdr(Rr)),
            M1 = xa_emit(al_cdr(Rr), mov_ripr(Qlbl, 0)),
            xa_init_quotes_loop(al_cdr(Quos), Ctx1, M1)
    end.

%% Emit startup code executing top-level expressions in source order (with sandbox fuel checks when sandboxed).
xa_init_tops_loop(Tops, Ctx, Mod) ->
    case (Tops =:= nil orelse Tops =:= []) of
        true -> al_cons(Ctx, Mod);
        false ->
            Saved = xa_fnctx_xfcslot(Ctx),
            M0 = xa_cg_emit_sandbox_fuel(Mod),
            Rr = xa_cg_expr(al_car(Tops), nil, Ctx, M0),
            Ctx1 = xa_ctx_restore_slot(Saved, al_car(Rr)),
            xa_init_tops_loop(al_cdr(Tops), Ctx1, al_cdr(Rr))
    end.

%% Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
xa_emit_init_topcode(Topcode, Allowskip, Mod, Buf) ->
    case (Topcode =:= nil orelse Topcode =:= []) of
        true -> al_cons(Buf, Mod);
        false -> case (Allowskip =:= nil orelse Allowskip =:= []) of
            true -> al_cons(xa_rev_prepend(Topcode, Buf), Mod);
            false -> Lp = xa_cmod_label(".Lst", Mod),
            Skiplbl = al_car(Lp),
            Mod2 = al_cdr(Lp),
            B1 = al_cons([16, 0, "rt_opt_sbworker"], Buf),
            B2 = al_cons([10, 0, 0], B1),
            B3 = al_cons([5, "ne", Skiplbl], B2),
            B4 = xa_rev_prepend(Topcode, B3),
            al_cons(al_cons([0, Skiplbl], B4), Mod2)
        end
    end.

%% Compile module initialization under `initlbl`; for XAO units, split top-level exprs into `xa_top_<objid>` so the linker freezes all units' constants first.
xa_compile_init_program_as(Initlbl, Mod) ->
    Fres = xa_analyze_fn_body_with(nil, xa_cmod_xcmtops(Mod)),
    Boxed = al_car(Fres),
    Cset = al_nth(1, Fres),
    Mset = al_nth(2, Fres),
    case (al_truthy(xa_cmod_xcmpure(Mod)) andalso al_null((Boxed =:= nil orelse Boxed =:= []))) of
        true -> error("Pure mode forbids captured mutable cell");
        false ->
            Initregs = [3, 14, 15],
            Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, Boxed, Cset, nil, Mset, nil, Initregs, 0, nil),
            Savedcode = xa_cmod_xcmcode(Mod),
            Tmod0 = xa_cmod_upd(Mod, ':code', nil, ':cold', nil),
            Rtop = xa_init_tops_loop(xa_cmod_xcmtops(Tmod0), Ctx0, Tmod0),
            Ctx1 = al_car(Rtop),
            Tmod1 = al_cdr(Rtop),
            Topcode = lists:reverse(xa_cmod_xcmcode(Tmod1)),
            Topcold = lists:reverse(xa_cmod_xcmcold(Tmod1)),
            HasTlam = ((Initlbl =:= "xa_init_program") andalso (not al_null(xa_cmod_xcmlams(Tmod1)))),
            Tmod2 = xa_cmod_upd(
                Tmod1,
                ':code',
                case al_truthy(HasTlam) of
                    true -> al_cons([0, "xa_bt_top_bar"], Savedcode);
                    false -> Savedcode
                end,
                ':cold',
                nil
            ),
            Tmod2b = case al_truthy(HasTlam) of
                true -> xa_cmod_emit_data([0, "xa_bt_top_bar_mark"], Tmod2);
                false -> Tmod2
            end,
            Tmod3 = xa_compile_lambdas_loop(Tmod2b),
            Savedcode2 = xa_cmod_xcmcode(Tmod3),
            Qmod0 = xa_cmod_upd(Tmod3, ':code', nil),
            Rq = xa_init_quotes_loop(lists:reverse(xa_cmod_xcmquos(Qmod0)), Ctx1, Qmod0),
            Ctx2 = al_car(Rq),
            Qmod1 = al_cdr(Rq),
            Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
            Smod0 = xa_cmod_upd(Qmod1, ':code', nil),
            Smod1 = xa_init_syms_loop(lists:reverse(xa_cmod_xcmsymord(Smod0)), Smod0),
            Smod2 = xa_init_bigs_loop(lists:reverse(xa_cmod_xcmbigord(Smod1)), Smod1),
            Symbigcode = lists:reverse(xa_cmod_xcmcode(Smod2)),
            Nslots0 = (3 + xa_fnctx_xfcmaxslot(Ctx2)),
            Nslots = case ((Nslots0 band 1) =:= 0) of
                true -> al_wrap((Nslots0 + 1));
                false -> Nslots0
            end,
            SplitXao = (al_null(xa_cmod_sandbox_p(Smod2)) andalso (not (Initlbl =:= "xa_init_program"))),
            Buf = xa_asm(Savedcode2, label(Initlbl)),
            Buf_1 = xa_emit_sandbox_stackchk(Smod2, Nslots, Buf),
            Buf_2 = xa_rt_pro_with(Nslots, 0, Buf_1),
            Buf_3 = xa_rev_prepend(Symbigcode, Buf_2),
            Buf_4 = xa_rev_prepend(Quocode, Buf_3),
            case al_truthy(SplitXao) of
                true ->
                    Buf1 = xa_rt_epi_onto(Buf_4),
                    case (Topcode =:= nil orelse Topcode =:= []) of
                        true -> xa_cmod_upd(Smod2, ':code', Buf1);
                        false ->
                            Toplbl = ("xa_top_" ++ xa_cmod_xcmobjpfx(Smod2)),
                            Buf2 = xa_rt_pro_with(Nslots, 0, xa_asm(Buf1, label(Toplbl))),
                            Tpr = xa_emit_init_topcode(Topcode, true, Smod2, Buf2),
                            Smod2b = al_cdr(Tpr),
                            Buf3 = xa_rev_prepend(Topcold, xa_rt_epi_onto(al_car(Tpr))),
                            xa_cmod_upd(Smod2b, ':code', Buf3)
                    end;
                false ->
                    Buf1_1 = case (al_null(xa_cmod_sandbox_p(Smod2)) andalso (Initlbl =:= "xa_init_program")) of
                        true -> xa_asm(Buf_4, call("rt_freeze_const_globals"));
                        false -> Buf_4
                    end,
                    Tpr_1 = xa_emit_init_topcode(Topcode, al_null(xa_cmod_sandbox_p(Smod2)), Smod2, Buf1_1),
                    Smod2b_1 = al_cdr(Tpr_1),
                    Buf2_1 = xa_rev_prepend(Topcold, xa_rt_epi_onto(al_car(Tpr_1))),
                    xa_cmod_upd(Smod2b_1, ':code', Buf2_1)
            end
    end.

%% Compile the standard standalone program entry initializer `xa_init_program`.
xa_compile_init_program(Mod) ->
    xa_compile_init_program_as("xa_init_program", Mod).

%% Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
xa_emit_data_globs(Globord, Mod, Acc) ->
    case (Globord =:= nil orelse Globord =:= []) of
        true -> Acc;
        false -> error(("Pure error: mutable globals are not supported: " ++ al_cdr(al_car(Globord))))
    end.

%% Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
xa_emit_data_bigslots(Bigord, Mod, Acc) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Acc;
        false ->
            Bid = al_car(al_car(Bigord)),
            Lbl = xa_obj_sym("xbig_", Bid, Mod),
            xa_asm(Acc, label(Lbl), quad_data(0), xa_emit_data_bigslots(al_cdr(Bigord), Mod))
    end.

%% Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
xa_emit_data_quoslots(Quos, Mod, Acc) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Acc;
        false ->
            Qid = al_car(al_car(Quos)),
            Lbl = xa_obj_sym("xq_", Qid, Mod),
            xa_asm(Acc, label(Lbl), quad_data(7), xa_emit_data_quoslots(al_cdr(Quos), Mod))
    end.

%% Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
xa_emit_data_symslots(Symord, Mod, Acc) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Slbl = xa_obj_sym("xsym_", Sid, Mod),
            xa_asm(Acc, label(Slbl), quad_data(7), xa_emit_data_symslots(al_cdr(Symord), Mod))
    end.

%% Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
xa_emit_data_symstrs(Symord, Mod, Acc) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Nm = al_cdr(Ent),
            Nlbl = xa_obj_sym("xsymn_", Sid, Mod),
            Buf = xa_rt_data_cstr(Nlbl, Nm, Acc),
            xa_emit_data_symstrs(al_cdr(Symord), Mod, Buf)
    end.

%% Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
xa_emit_data_bigstrs(Bigord, Mod, Acc) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Bigord),
            Bid = al_car(Ent),
            Dec = al_cdr(Ent),
            Nlbl = xa_obj_sym("xbign_", Bid, Mod),
            Buf = xa_rt_data_cstr(Nlbl, Dec, Acc),
            xa_emit_data_bigstrs(al_cdr(Bigord), Mod, Buf)
    end.

%% Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
xa_emit_data_strs(Strord, Mod, Acc) ->
    case (Strord =:= nil orelse Strord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Strord),
            Sid = al_car(Ent),
            Sval = al_cdr(Ent),
            Slen = al_len(Sval),
            Rawlen = (17 + Slen),
            Pad8 = xa_align8_pad(Rawlen),
            Aligned = (Rawlen + Pad8),
            Hshift = (Aligned * 256),
            Hdr = (Hshift + 16),
            Zpad = (1 + Pad8),
            Lbl = xa_obj_sym("xstr_", Sid, Mod),
            xa_asm(
                Acc,
                label(Lbl),
                quad_data(Hdr),
                quad_data(Slen),
                ascii(Sval),
                zero_bytes(Zpad),
                xa_emit_data_strs(al_cdr(Strord), Mod)
            )
    end.

%% Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
xa_emit_data_fnclos(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Arity = al_nth(1, Frec),
            Flbl = xa_fn_lbl_of(Fid, Fname, Mod),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            _Th1 = Acc,
            _Th2 = xa_rt_data_cstr(Elbl, Fname, _Th1),
            _Th3 = xa_rt_data_bclo(Clbl, Flbl, Arity, _Th2),
            xa_emit_data_fnclos(al_cdr(Names), Mod, _Th3)
    end.

%% Convert a list of exported function names into an AVL string set for O(log n) filtering.
xa_build_name_set(Names, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false -> xa_build_name_set(al_cdr(Names), xa_sb_put(al_car(Names), true, Tbl))
    end.

%% Filter the module's function order down to names present in the explicit `(export ...)` set.
xa_filter_export_names(Names, Eset, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            case al_null(al_null(xa_sb_get(Nm, Eset))) of
                true -> xa_filter_export_names(al_cdr(Names), Eset, al_cons(Nm, Acc));
                false -> xa_filter_export_names(al_cdr(Names), Eset, Acc)
            end
    end.

%% Determine the list of externally visible exported function names (explicit exports, or all non-private functions).
xa_export_names_for(Mod) ->
    Exps = xa_cmod_xcmexports(Mod),
    case al_null((Exps =:= nil orelse Exps =:= [])) of
        true -> xa_filter_export_names(xa_cmod_xcmfunord(Mod), xa_build_name_set(Exps, nil), nil);
        false -> xa_shake_collect_pub(xa_cmod_xcmfunord(Mod), xa_cmod_xcmlocals(Mod), nil)
    end.

%% Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
xa_jit_export_uniq_loop(Names, Utbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Uhit = xa_uq_utbl_get(al_car(Names), Utbl),
            case ((not (Uhit =:= nil orelse Uhit =:= [])) andalso
                (not al_null(al_cdr(Uhit))) andalso
                al_truthy(xa_uq_any_nonnull_p(al_car(al_cdr(Uhit))))) of
                true -> error(("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: " ++ (al_car(Names) ++ " (host-provided arguments are shared; use def- for helpers that take unique parameters)")));
                false -> xa_jit_export_uniq_loop(al_cdr(Names), Utbl)
            end
    end.

%% JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
%% check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
%% updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
%% xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
xa_check_jit_export_uniq(Mod) ->
    _Ok = xa_jit_export_uniq_loop(xa_export_names_for(Mod), xa_cmod_utbl(Mod)),
    Mod.

%% Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
xa_emit_data_exports_body(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Arity = al_nth(1, Frec),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            xa_asm(
                Acc,
                quad_label(Elbl),
                quad_label(Clbl),
                quad_data(Arity),
                xa_emit_data_exports_body(al_cdr(Names), Mod)
            )
    end.

%% Emit the function exports table entries followed by the three-qword zero terminator.
xa_emit_data_exports(Names, Mod, Acc) ->
    xa_emit_exports_term_onto(xa_emit_data_exports_body(Names, Mod, Acc)).

%% Emit the three-qword zero terminator closing an exports or profiling table.
xa_emit_exports_term_onto(Acc) ->
    xa_asm(Acc, quad_data(0), quad_data(0), quad_data(0)).

%% Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
xa_emit_exports_btbl_term_onto(Acc) ->
    xa_asm(Acc, quad_data(0), quad_data(1112817986), quad_data(0)).

%% Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
xa_parse_uint_until(S, I, N, EndCh, Acc, GotP) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(S, I),
            case (C =:= EndCh) of
                true -> case al_truthy(GotP) of
                    true -> Acc;
                    false -> nil
                end;
                false -> case ((C >= 48) andalso (C =< 57)) of
                    true -> xa_parse_uint_until(
                        S,
                        al_wrap((I + 1)),
                        N,
                        EndCh,
                        al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))),
                        true
                    );
                    false -> nil
                end
            end
    end.

%% Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`.
xa_parse_lam_btbl_fid(Lbl, Objpfx) ->
    Pl = al_len(Objpfx),
    N = al_len(Lbl),
    case ((N >= al_wrap((Pl + 12))) andalso
        ((Pl =:= 0) orelse al_truthy(string_eq_at(Lbl, 0, Objpfx))) andalso
        al_truthy(string_eq_at(Lbl, Pl, "xclo_lam_f"))) of
        true -> xa_parse_uint_until(Lbl, al_wrap((Pl + 10)), N, 95, 0, nil);
        false -> nil
    end.

%% Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
%% plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
xa_emit_data_lam_btbl_loop(Items, Mod, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso
                (al_car(It) =:= 0) andalso
                al_pairp(al_cdr(It)) andalso
                is_list(al_nth(1, It))) of
                true ->
                    Clbl = al_nth(1, It),
                    case (Clbl =:= "xa_bt_top_bar_mark") of
                        true ->
                            xa_asm(
                                Acc,
                                quad_data(1),
                                quad_data(0),
                                quad_label("xa_bt_top_bar"),
                                xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod)
                            );
                        false ->
                            Fid = xa_parse_lam_btbl_fid(Clbl, xa_cmod_xcmobjpfx(Mod)),
                            case (Fid =:= nil orelse Fid =:= []) of
                                true -> xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod, Acc);
                                false ->
                                    Elbl = xa_obj_sym("xen_", Fid, Mod),
                                    xa_asm(
                                        Acc,
                                        quad_label(Elbl),
                                        quad_label(Clbl),
                                        quad_data(0),
                                        xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod)
                                    )
                            end
                    end;
                false -> xa_emit_data_lam_btbl_loop(al_cdr(Items), Mod, Acc)
            end
    end.

%% Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
xa_emit_data_prof_loop(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> xa_emit_exports_term_onto(Acc);
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            Clbl = xa_cat3("xpc_", al_str(Fid), "_c"),
            Tlbl = xa_cat3("xpc_", al_str(Fid), "_t"),
            xa_asm(
                Acc,
                quad_label(Elbl),
                label(Clbl),
                quad_data(0),
                label(Tlbl),
                quad_data(0),
                xa_emit_data_prof_loop(al_cdr(Names), Mod)
            )
    end.

%% Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
xa_emit_data_prof_table(Mod, Acc) ->
    B0 = xa_asm(Acc, align8()),
    B1 = xa_asm(B0, label("xa_prof_table")),
    case al_null(xa_cmod_xcmprof(Mod)) of
        true -> xa_asm(B1, quad_data(0));
        false -> xa_emit_data_prof_loop(xa_cmod_xcmfunord(Mod), Mod, B1)
    end.

%% Assemble the entire user `.data` IR section: GC-root global ranges, strings, jump tables, closures, exports, and prof table.
xa_build_user_data(Mod) ->
    D0 = xa_asm(nil, label("xa_user_globals_start")),
    D1 = xa_asm(D0, label("xa_const_globals_start")),
    D2 = xa_emit_data_bigslots(lists:reverse(xa_cmod_xcmbigord(Mod)), Mod, D1),
    D3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Mod)), Mod, D2),
    D4 = xa_emit_data_symslots(lists:reverse(xa_cmod_xcmsymord(Mod)), Mod, D3),
    D4b = xa_asm(D4, label("xa_const_globals_end")),
    D4c = xa_asm(D4b, label("xa_mut_globals_start")),
    D4d = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod)), Mod, D4c),
    D4e = xa_asm(D4d, label("xa_mut_globals_end")),
    D5 = xa_asm(D4e, label("xa_user_globals_end")),
    D6 = xa_emit_data_symstrs(lists:reverse(xa_cmod_xcmsymord(Mod)), Mod, D5),
    D7 = xa_emit_data_bigstrs(lists:reverse(xa_cmod_xcmbigord(Mod)), Mod, D6),
    D8 = xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Mod)), Mod, D7),
    D8b = xa_rev_prepend(lists:reverse(xa_cmod_xcmdata(Mod)), D8),
    D9 = xa_emit_data_fnclos(xa_cmod_xcmfunord(Mod), Mod, D8b),
    D10 = xa_asm(D9, label("xa_exports_table")),
    Expnames = xa_export_names_for(Mod),
    _Th1 = D10,
    _Th2 = xa_emit_data_exports_body(Expnames, Mod, _Th1),
    _Th3 = xa_emit_exports_btbl_term_onto(_Th2),
    _Th4 = xa_emit_data_exports_body(xa_cmod_xcmfunord(Mod), Mod, _Th3),
    _Th5 = xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(Mod), Mod, _Th4),
    _Th6 = xa_emit_exports_term_onto(_Th5),
    _Th7 = xa_emit_data_prof_table(Mod, _Th6),
    lists:reverse(_Th7).

%% Pre-emit and relax the shared runtime code and data prefix once at virtual base `0x400000` for fast repeated compiles.
xa_rt_build_prefix() ->
    Rtcode = lists:reverse(xa_rt_emit_all_code_onto(nil)),
    Rel = xa_relax_code_chunk(Rtcode, 176, 4194304, nil),
    Rtend = al_car(Rel),
    Rttbl = al_nth(1, Rel),
    Rtrcode = al_nth(2, Rel),
    Rtdata = lists:reverse(xa_rt_emit_all_data_onto(nil)),
    [Rtrcode, Rtend, Rttbl, Rtdata].

%% Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
xa_peephole_for_mod(Insts, Mod) ->
    case al_truthy(xa_cmod_o2_p(Mod)) of
        true -> xa_peephole_o2(Insts);
        false -> xa_peephole(Insts)
    end.

%% Exclude functions matched by `--trace` from the inline table so traced calls are never silently inlined away.
xa_filter_untraced_names(Names, Tfn, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            case al_truthy(xa_trace_matches_p(Tfn, Nm)) of
                true -> xa_filter_untraced_names(al_cdr(Names), Tfn, Acc);
                false -> xa_filter_untraced_names(al_cdr(Names), Tfn, al_cons(Nm, Acc))
            end
    end.

%% Build the module's function-inlining table (`-O1` or `-O2`), excluding traced functions.
xa_build_inline_tbl_mod(Mod, O2) ->
    Tfn = xa_cmod_trace_fn(Mod),
    Names = case ((Tfn =:= nil orelse Tfn =:= []) orelse (al_len(Tfn) =:= 0)) of
        true -> xa_cmod_xcmfunord(Mod);
        false -> xa_filter_untraced_names(xa_cmod_xcmfunord(Mod), Tfn, nil)
    end,
    case al_truthy(O2) of
        true -> xa_build_inline_tbl_o2(Names, xa_cmod_xcmfuns(Mod), nil);
        false -> xa_build_inline_tbl_loop(Names, xa_cmod_xcmfuns(Mod), nil)
    end.

%% Compile user S-expression forms into `(code-ir . data-ir)` without tree-shaking.
% !caps: (!jit !io !try)
xa_build_user_ir(Forms) ->
    xa_build_user_ir_shk(Forms, nil).

%% Full non-streaming frontend+codegen pipeline compiling user forms (with optional tree-shaking) into `(code-ir . data-ir)`.
% !caps: (!jit !io !try)
xa_build_user_ir_shk(Forms, Shk) ->
    Uforms = xa_expand_user_macros(Forms),
    Pforms = xa_prep_forms(Uforms),
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    Mod0a = xa_cmod_new(),
    Mod0 = case (al_truthy(NoTc) orelse al_truthy(StrictTc)) of
        true -> xa_cmod_upd(Mod0a, ':o2', [nil, nil, nil, xa_cflags_with_tc(nil, NoTc, StrictTc)]);
        false -> Mod0a
    end,
    Mod1 = xa_scan_top_loop_pre(Pforms, Mod0),
    Mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(Mod1, nil)), Shk),
    Mod1f = xa_infer_fixparams(Mod1s),
    Mod1ty = xa_infer_types_mod(Mod1f),
    Inltbl = xa_build_inline_tbl_mod(Mod1ty, nil),
    Mod1b = xa_cmod_upd(Mod1ty, ':inline', Inltbl),
    Mod2 = xa_compile_defuns_loop(xa_cmod_xcmfunord(Mod1b), Mod1b),
    Mod3 = xa_compile_lambdas_loop(Mod2),
    Mod4 = xa_emit_stdlib_hooks_in(Mod3),
    Mod5 = xa_compile_init_program(Mod4),
    Optuser = xa_peephole_for_mod(lists:reverse(xa_cmod_xcmcode(Mod5)), Mod5),
    Udata = xa_build_user_data(Mod5),
    al_cons(Optuser, Udata).

%% Combine user-compiled IR with the full runtime code and data IR into a standalone `(fullcode . fulldata)` pair.
% !caps: (!jit !io !try)
xa_build_module_ir(Forms) ->
    Uir = xa_build_user_ir(Forms),
    Rtcode = xa_rt_emit_all_code_onto(nil),
    Fullcode = xa_rev_prepend(Rtcode, al_car(Uir)),
    Rtdata = xa_rt_emit_all_data_onto(nil),
    Fulldata = xa_rev_prepend(Rtdata, al_cdr(Uir)),
    al_cons(Fullcode, Fulldata).

%% Pre-stream the runtime code IR into a reusable streaming-assembler state paired with runtime data IR.
xa_rt_stream_prefix() ->
    Rtcode = lists:reverse(xa_rt_emit_all_code_onto(nil)),
    Sst0 = xa_stream_new(176, nil),
    Sst1 = xa_stream_add_ir(Rtcode, 4194304, Sst0),
    Rtdata = lists:reverse(xa_rt_emit_all_data_onto(nil)),
    al_cons(Sst1, Rtdata).

%% Peephole-optimize and feed the module's accumulated code IR into the streaming assembler, then clear the buffer.
xa_stream_flush_mod(Mod, Vbase, Sst) ->
    Raw = xa_cmod_xcmcode(Mod),
    case (Raw =:= nil orelse Raw =:= []) of
        true -> al_cons(Mod, Sst);
        false ->
            Opt = xa_peephole_for_mod(lists:reverse(Raw), Mod),
            Nsst = xa_stream_add_ir(Opt, Vbase, Sst),
            Mod2 = xa_cmod_upd(Mod, ':code', nil),
            al_cons(Mod2, Nsst)
    end.

%% Compile and stream all lifted lambda bodies (including nested ones) into the streaming assembler.
xa_stream_compile_lambdas(Mod, Vbase, Sst) ->
    Lams = xa_cmod_xcmlams(Mod),
    case (Lams =:= nil orelse Lams =:= []) of
        true -> al_cons(Mod, Sst);
        false ->
            Mod0 = xa_cmod_upd(Mod, ':lams', nil),
            Pr = xa_stream_lam_batch(lists:reverse(Lams), Mod0, Vbase, Sst),
            xa_stream_compile_lambdas(al_car(Pr), Vbase, al_cdr(Pr))
    end.

%% Compile and flush one batch of lifted lambda bodies into the streaming assembler.
xa_stream_lam_batch(Lams, Mod, Vbase, Sst) ->
    case (Lams =:= nil orelse Lams =:= []) of
        true -> al_cons(Mod, Sst);
        false ->
            Lr = al_car(Lams),
            Lid = al_car(Lr),
            Ps = al_nth(1, Lr),
            Body = al_nth(2, Lr),
            Fspecs = al_nth(3, Lr),
            Llbl = xa_obj_sym("xlam_", Lid, Mod),
            M0 = xa_cmod_upd(Mod, ':code', nil),
            M1 = xa_compile_fn_common(Llbl, "", Ps, Body, Fspecs, true, M0),
            Fl = xa_stream_flush_mod(M1, Vbase, Sst),
            xa_stream_lam_batch(al_cdr(Lams), al_car(Fl), Vbase, al_cdr(Fl))
    end.

%% Compile each top-level function and its nested lambdas one at a time, streaming bytes incrementally to bound memory.
xa_stream_compile_defuns(Names, Mod, Vbase, Sst) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Mod, Sst);
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Params = al_nth(2, Frec),
            Body = al_nth(3, Frec),
            Flbl = xa_fn_lbl_of(Fid, Fname, Mod),
            M0 = xa_cmod_upd(Mod, ':code', nil),
            Tr = xa_maybe_trace_fn(Fname, Params, Body, M0),
            M1 = xa_compile_fn_common(Flbl, Fname, al_car(Tr), al_cdr(Tr), nil, nil, M0),
            Fl = xa_stream_flush_mod(M1, Vbase, Sst),
            Lm = xa_stream_compile_lambdas(al_car(Fl), Vbase, al_cdr(Fl)),
            xa_stream_compile_defuns(al_cdr(Names), al_car(Lm), Vbase, al_cdr(Lm))
    end.

%% Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
xa_take_drop(Xs, K, Acc) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> al_cons(lists:reverse(Acc), Xs);
        false -> xa_take_drop(al_cdr(Xs), (K - 1), al_cons(al_car(Xs), Acc))
    end.

%% Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
xa_par_reset_code(Mod) ->
    al_cons(nil, al_cdr(Mod)).

%% Clear the pending lambda list in `cmod` slot 5 during parallel chunk compilation.
xa_par_clear_lams(Mod) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    xa_cmod_with_v(Mod, al_put(V, 5, nil)).

%% Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
xa_par_collect_str_defs(Insts, Tbl, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            case (al_car(Ins) =:= 0) of
                true ->
                    Lbl = al_nth(1, Ins),
                    case is_list(Lbl) of
                        true ->
                            Addr = xa_sb_get_val(Lbl, Tbl),
                            case (Addr =:= nil orelse Addr =:= []) of
                                true -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, Acc);
                                false -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, al_cons(al_cons(Lbl, Addr), Acc))
                            end;
                        false -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, Acc)
                    end;
                false -> xa_par_collect_str_defs(al_cdr(Insts), Tbl, Acc)
            end
    end.

%% Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
xa_par_stream_fn(Insts, Sst, Sdefs) ->
    Pos = al_car(Sst),
    Gtbl = al_nth(1, Sst),
    Acc = al_nth(2, Sst),
    P1 = xa_stream_pass1_align_fn(Insts, Pos, 0, nil, 0),
    case (P1 =:= nil orelse P1 =:= []) of
        true ->
            Out = xa_stream_add_fn_ir(Insts, 0, Sst),
            al_cons(Out, xa_par_collect_str_defs(Insts, al_nth(1, Out), Sdefs));
        false ->
            Nlbls = al_nth(3, P1),
            case (Nlbls =:= 0) of
                true -> al_cons([al_car(P1), Gtbl, xa_stream_fn_pass2_loop(Insts, Pos, Gtbl, nil, nil, Acc)], Sdefs);
                false ->
                    Evts = lists:reverse(al_nth(2, P1)),
                    Usemap = (Nlbls > 8),
                    Ltbl = case al_truthy(Usemap) of
                        true -> #{};
                        false -> nil
                    end,
                    Lay = case al_truthy(al_nth(4, P1)) of
                        true ->
                            Tbla = case al_truthy(Usemap) of
                                true -> xa_build_tbla_map(Evts, #{});
                                false -> xa_build_tbla_alist(Evts, nil)
                            end,
                            Rel = xa_relax_fn_events(Evts, Pos, 0, Tbla, Usemap, Gtbl, Ltbl, nil),
                            al_cons(al_wrap((al_car(Rel) + al_nth(1, P1))), al_cdr(Rel));
                        false ->
                            Tp = xa_apply_evts_nobr(Evts, 0, Usemap, Gtbl, Ltbl),
                            [al_car(P1), al_car(Tp), al_cdr(Tp), nil]
                    end,
                    G1 = al_nth(1, Lay),
                    A1 = xa_stream_fn_pass2_loop(Insts, Pos, G1, al_nth(2, Lay), al_nth(3, Lay), Acc),
                    al_cons([al_car(Lay), G1, A1], xa_par_add_event_defs(Evts, G1, Sdefs))
            end
    end.

%% Export only named labels, in reverse definition order matching the worker's original IR walk.
xa_par_add_event_defs(Evts, Tbl, Acc) ->
    case (Evts =:= nil orelse Evts =:= []) of
        true -> Acc;
        false ->
            Ev = al_car(Evts),
            case ((is_list(Ev) andalso Ev =/= []) andalso ((al_car(Ev) band 63) =:= 0)) of
                true ->
                    Lbl = al_cdr(al_cdr(Ev)),
                    case is_list(Lbl) of
                        true -> xa_par_add_event_defs(al_cdr(Evts), Tbl, al_cons(al_cons(Lbl, maps:get(Lbl, Tbl, nil)), Acc));
                        false -> xa_par_add_event_defs(al_cdr(Evts), Tbl, Acc)
                    end;
                false -> xa_par_add_event_defs(al_cdr(Evts), Tbl, Acc)
            end
    end.

%% Peephole-optimize and assemble one function into a parallel worker's chunk stream, recording exported string label offsets.
xa_par_flush_ir(Mod, Sst, Sdefs) ->
    Raw = xa_cmod_xcmcode(Mod),
    case (Raw =:= nil orelse Raw =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Opt = xa_peephole_for_mod(lists:reverse(Raw), Mod),
            Out = xa_par_stream_fn(Opt, Sst, Sdefs),
            [xa_par_reset_code(Mod), al_car(Out), al_cdr(Out)]
    end.

%% Compile and flush a batch of lifted lambdas inside a parallel chunk worker.
xa_par_lam_batch(Lams, Mod, Sst, Sdefs) ->
    case (Lams =:= nil orelse Lams =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Lr = al_car(Lams),
            Lid = al_car(Lr),
            Ps = al_nth(1, Lr),
            Body = al_nth(2, Lr),
            Fspecs = al_nth(3, Lr),
            Llbl = xa_obj_sym("xlam_", Lid, Mod),
            M0 = xa_par_reset_code(Mod),
            M1 = xa_compile_fn_common(Llbl, "", Ps, Body, Fspecs, true, M0),
            Fl = xa_par_flush_ir(M1, Sst, Sdefs),
            xa_par_lam_batch(al_cdr(Lams), al_car(Fl), al_nth(1, Fl), al_nth(2, Fl))
    end.

%% Drain and compile all lifted lambdas generated inside a parallel chunk worker.
xa_par_compile_lambdas(Mod, Sst, Sdefs) ->
    Lams = xa_cmod_xcmlams(Mod),
    case (Lams =:= nil orelse Lams =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Mod0 = xa_par_clear_lams(Mod),
            Pr = xa_par_lam_batch(lists:reverse(Lams), Mod0, Sst, Sdefs),
            xa_par_compile_lambdas(al_car(Pr), al_nth(1, Pr), al_nth(2, Pr))
    end.

%% Compile a worker's assigned slice of top-level functions and their lambdas into a relocatable chunk byte stream.
xa_par_compile_defuns_loop(Names, Mod, Sst, Sdefs) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Params = al_nth(2, Frec),
            Body = al_nth(3, Frec),
            Flbl = xa_fn_lbl_of(Fid, Fname, Mod),
            M0 = xa_par_reset_code(Mod),
            Tr = xa_maybe_trace_fn(Fname, Params, Body, M0),
            M1 = xa_compile_fn_common(Flbl, Fname, al_car(Tr), al_cdr(Tr), nil, nil, M0),
            Fl = xa_par_flush_ir(M1, Sst, Sdefs),
            Lm = xa_par_compile_lambdas(al_car(Fl), al_nth(1, Fl), al_nth(2, Fl)),
            xa_par_compile_defuns_loop(al_cdr(Names), al_car(Lm), al_nth(1, Lm), al_nth(2, Lm))
    end.

%% Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
xa_par_pack_cacc(Cacc, RevIdx, PkFwd, RelsFwd) ->
    case (Cacc =:= nil orelse Cacc =:= []) of
        true -> [RevIdx, al_vec(PkFwd), RelsFwd];
        false ->
            El = al_car(Cacc),
            case (is_list(El) andalso El =/= []) of
                true ->
                    xa_par_pack_cacc(
                        al_cdr(Cacc),
                        al_wrap((RevIdx + 1)),
                        al_cons(0, PkFwd),
                        al_cons(al_cons(RevIdx, El), RelsFwd)
                    );
                false -> xa_par_pack_cacc(al_cdr(Cacc), al_wrap((RevIdx + 1)), al_cons(El, PkFwd), RelsFwd)
            end
    end.

%% Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
xa_push_nops(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_push_nops(al_wrap((N - 1)), al_cons(xa_pk1(144), Acc))
    end.

%% Parallel worker entry point compiling one slice of defuns into packed code bytes, relocations, label offsets, and interned tables.
xa_par_compile_chunk(Task) ->
    BaseId = al_car(Task),
    ChunkNames = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    M0 = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    Res = xa_par_compile_defuns_loop(ChunkNames, M0, xa_stream_new(0, nil), nil),
    Mf = al_car(Res),
    Csst = al_nth(1, Res),
    Sdefs = al_nth(2, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        Sdefs,
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf)
    ].

%% Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
xa_par_shift_defs(Sdefs, ChunkVbase, Gtbl) ->
    case (Sdefs =:= nil orelse Sdefs =:= []) of
        true -> Gtbl;
        false ->
            D = al_car(Sdefs),
            xa_par_shift_defs(
                al_cdr(Sdefs),
                ChunkVbase,
                xa_lbl_put(al_car(D), al_wrap((ChunkVbase + al_cdr(D))), Gtbl)
            )
    end.

%% Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
xa_par_unpack_pvec(Pvec, Idx, Plen, Last, Rels, ChunkVbase, Acc) ->
    case (Idx >= Plen) of
        true -> Acc;
        false -> case ((not (Rels =:= nil orelse Rels =:= [])) andalso
            (Idx =:= al_wrap((Last - al_car(al_car(Rels)))))) of
            true -> El = al_cdr(al_car(Rels)),
            Ref = al_cons(al_car(El), al_wrap((ChunkVbase + al_cdr(El)))),
            xa_par_unpack_pvec(
                Pvec,
                al_wrap((Idx + 1)),
                Plen,
                Last,
                al_cdr(Rels),
                ChunkVbase,
                al_cons(Ref, Acc)
            );
            false -> xa_par_unpack_pvec(
                Pvec,
                al_wrap((Idx + 1)),
                Plen,
                Last,
                Rels,
                ChunkVbase,
                al_cons(al_at(Pvec, Idx), Acc)
            )
        end
    end.

%% Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
xa_par_merge_intern_map(Ord, Tbl) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Tbl;
        false ->
            It = al_car(Ord),
            case al_null(xa_sb_get(al_cdr(It), Tbl)) of
                true -> xa_par_merge_intern_map(al_cdr(Ord), xa_sb_put(al_cdr(It), al_car(It), Tbl));
                false -> xa_par_merge_intern_map(al_cdr(Ord), Tbl)
            end
    end.

%% Push all elements of a vector onto the pre-interning traversal stack.
xa_par_push_vec(V, Idx, Acc) ->
    case (Idx < 0) of
        true -> Acc;
        false -> xa_par_push_vec(V, (Idx - 1), al_cons(al_at(V, Idx), Acc))
    end.

%% Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
xa_par_preintern_case_key(K, Mod) ->
    case (K =:= nil orelse K =:= []) of
        true -> Mod;
        false -> case is_list(K) of
            true -> al_cdr(xa_cmod_intern_str(K, Mod));
            false -> case is_number(K) of
                true -> case al_truthy(xa_fixnum_fits(K)) of
                    true -> Mod;
                    false -> al_cdr(xa_cmod_intern_big(al_str(K), Mod))
                end;
                false -> case is_atom(K) of
                    true -> Low = string:lowercase(al_str(K)),
                    case ((K =:= true) orelse (Low =:= "else") orelse (Low =:= "otherwise") orelse (Low =:= "default")) of
                        true -> Mod;
                        false -> al_cdr(xa_cmod_intern_sym(Low, Mod))
                    end;
                    false -> Mod
                end
            end
        end
    end.

%% Pre-intern a list of `case` datums before parallel compilation.
xa_par_preintern_case_keys(Ks, Mod) ->
    case al_null((is_list(Ks) andalso Ks =/= [])) of
        true -> Mod;
        false -> xa_par_preintern_case_keys(al_cdr(Ks), xa_par_preintern_case_key(al_car(Ks), Mod))
    end.

%% Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
xa_par_preintern_case_cls(Cls, Mod, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> al_cons(Mod, Stk);
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true ->
                    Kh = al_car(Cl),
                    M1 = case (is_list(Kh) andalso Kh =/= []) of
                        true -> xa_par_preintern_case_keys(Kh, Mod);
                        false -> xa_par_preintern_case_key(Kh, Mod)
                    end,
                    xa_par_preintern_case_cls(al_cdr(Cls), M1, al_cons(al_cdr(Cl), Stk));
                false -> xa_par_preintern_case_cls(al_cdr(Cls), Mod, Stk)
            end
    end.

%% Read a pair head only when its length could match a special literal form.
xa_par_preintern_head(Hd) ->
    case is_atom(Hd) of
        true ->
            S = al_str(Hd),
            N = al_len(S),
            case ((N =:= 4) orelse (N =:= 5)) of
                true -> string:lowercase(S);
                false -> ""
            end;
        false -> ""
    end.

%% Pre-intern one node; descend into its left child without consing it onto the traversal stack.
xa_par_preintern_node(Cur, Rem, Mod) ->
    case is_list(Cur) of
        true -> xa_par_preintern_loop(Rem, al_cdr(xa_cmod_intern_str(Cur, Mod)));
        false -> case is_number(Cur) of
            true -> case al_truthy(xa_fixnum_fits(Cur)) of
                true -> xa_par_preintern_loop(Rem, Mod);
                false -> xa_par_preintern_loop(Rem, al_cdr(xa_cmod_intern_big(al_str(Cur), Mod)))
            end;
            false -> case (is_list(Cur) andalso Cur =/= []) of
                true -> Hd = al_car(Cur),
                Tl = al_cdr(Cur),
                Name = xa_par_preintern_head(Hd),
                case (Name =:= "quote") of
                    true -> xa_par_preintern_loop(
                        Rem,
                        case (is_list(Tl) andalso Tl =/= []) of
                            true ->
                                Qv = al_car(Tl),
                                case is_list(Qv) of
                                    true -> al_cdr(xa_cmod_intern_str(Qv, Mod));
                                    false -> case is_number(Qv) of
                                        true -> case al_truthy(xa_fixnum_fits(Qv)) of
                                            true -> Mod;
                                            false -> al_cdr(xa_cmod_intern_big(al_str(Qv), Mod))
                                        end;
                                        false -> case (is_atom(Qv) andalso (not (Qv =:= nil orelse Qv =:= [])) andalso (not (Qv =:= true))) of
                                            true -> al_cdr(xa_cmod_intern_sym(al_str(Qv), Mod));
                                            false -> Mod
                                        end
                                    end
                                end;
                            false -> Mod
                        end
                    );
                    false -> case ((Name =:= "case") andalso (is_list(Tl) andalso Tl =/= [])) of
                        true -> Pr = xa_par_preintern_case_cls(al_cdr(Tl), Mod, al_cons(al_car(Tl), Rem)),
                        xa_par_preintern_loop(al_cdr(Pr), al_car(Pr));
                        false -> case is_atom(Hd) of
                            true -> xa_par_preintern_node(Tl, Rem, Mod);
                            false -> xa_par_preintern_node(Hd, al_cons(Tl, Rem), Mod)
                        end
                    end
                end;
                false -> case (is_tuple(Cur) andalso element(1, Cur) =:= al_vec) of
                    true -> xa_par_preintern_loop(xa_par_push_vec(Cur, (al_len(Cur) - 1), Rem), Mod);
                    false -> xa_par_preintern_loop(Rem, Mod)
                end
            end
        end
    end.

%% Visit literals in source order so parallel workers share the same pre-assigned IDs.
xa_par_preintern_loop(Stk, Mod) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Mod;
        false -> xa_par_preintern_node(al_car(Stk), al_cdr(Stk), Mod)
    end.

%% Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
xa_par_preintern_defuns(Names, Mod) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Mod;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Tr = xa_maybe_trace_fn(Fname, al_nth(2, Frec), al_nth(3, Frec), Mod),
            xa_par_preintern_defuns(al_cdr(Names), xa_par_preintern_loop([al_cdr(Tr)], Mod))
    end.

%% Merge 4 parallel worker chunk outputs (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
xa_par_merge_chunks_opts(ResVec, Idx, Mod1b, Vbase, Pos, Gtbl, Acc, Cold, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data, KeepVecP) ->
    case (Idx >= al_len(ResVec)) of
        true ->
            Mod2 = xa_cmod_upd(
                Mod1b,
                ':code',
                nil,
                ':cold',
                Cold,
                ':id',
                (xa_cmod_xcmid(Mod1b) + ((al_len(ResVec) + 1) * 10000000)),
                ':lams',
                nil,
                ':syms',
                Syms,
                ':symord',
                Symord,
                ':strs',
                Strs,
                ':strord',
                Strord,
                ':bigs',
                Bigs,
                ':bigord',
                Bigord,
                ':quos',
                Quos,
                ':data',
                Data
            ),
            [Mod2 | [Pos, Gtbl, Acc]];
        false ->
            Cres = al_at(ResVec, Idx),
            Cpos = al_nth(0, Cres),
            Plen = al_nth(1, Cres),
            Pvec = al_nth(2, Cres),
            Rels = al_nth(3, Cres),
            Sdefs = al_nth(4, Cres),
            Cvbase = al_wrap((Vbase + Pos)),
            Gtbl1 = xa_par_shift_defs(Sdefs, Cvbase, Gtbl),
            Acc1 = case al_truthy(KeepVecP) of
                true ->
                    case (Plen =:= 0) of
                        true -> Acc;
                        false -> al_cons(al_vec([Pvec, Plen, Rels, Cvbase]), Acc)
                    end;
                false -> xa_par_unpack_pvec(Pvec, 0, Plen, al_wrap((Plen - 1)), Rels, Cvbase, Acc)
            end,
            Cold1 = xa_append_fast(al_nth(5, Cres), Cold),
            Csyms = al_nth(6, Cres),
            Cstrs = al_nth(7, Cres),
            Cbigs = al_nth(8, Cres),
            Syms1 = xa_par_merge_intern_map(Csyms, Syms),
            Symord1 = xa_append_fast(Csyms, Symord),
            Strs1 = xa_par_merge_intern_map(Cstrs, Strs),
            Strord1 = xa_append_fast(Cstrs, Strord),
            Bigs1 = xa_par_merge_intern_map(Cbigs, Bigs),
            Bigord1 = xa_append_fast(Cbigs, Bigord),
            Quos1 = xa_append_fast(al_nth(9, Cres), Quos),
            Data1 = xa_append_fast(al_nth(10, Cres), Data),
            xa_par_merge_chunks_opts(
                ResVec,
                (Idx + 1),
                Mod1b,
                Vbase,
                al_wrap((Pos + Cpos)),
                Gtbl1,
                Acc1,
                Cold1,
                Syms1,
                Symord1,
                Strs1,
                Strord1,
                Bigs1,
                Bigord1,
                Quos1,
                Data1,
                KeepVecP
            )
    end.

%% Merge parallel worker chunks unpacking each chunk's `i64-vec` directly into the streaming code accumulator.
xa_par_merge_chunks(ResVec, Idx, Mod1b, Vbase, Pos, Gtbl, Acc, Cold, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    xa_par_merge_chunks_opts(
        ResVec,
        Idx,
        Mod1b,
        Vbase,
        Pos,
        Gtbl,
        Acc,
        Cold,
        Syms,
        Symord,
        Strs,
        Strord,
        Bigs,
        Bigord,
        Quos,
        Data,
        nil
    ).

%% Partition top-level function names into `nw` contiguous parallel codegen tasks with disjoint label ID ranges.
xa_par_mk_defun_tasks(Names, Idx, Nw, Q, R, Id0, Mod1p, Acc) ->
    case (Idx >= Nw) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Sz = al_wrap((Q + case (Idx < R) of
    true -> 1;
    false -> 0
end)),
            Sp = xa_take_drop(Names, Sz, nil),
            BaseId = (Id0 + ((Idx + 1) * 10000000)),
            xa_par_mk_defun_tasks(
                al_cdr(Sp),
                al_wrap((Idx + 1)),
                Nw,
                Q,
                R,
                Id0,
                Mod1p,
                al_cons([BaseId, al_car(Sp), Mod1p], Acc)
            )
    end.

%% Compile top-level functions via parallel `pmap-vec` workers (16-way work-stealing for >=640 defs, 8-way for >=320, 4-way for >=160) when non-sandbox, else stream sequentially.
xa_par_compile_defuns(Names, Mod1b, Vbase, Sst0) ->
    NDefuns = xa_list_len(Names),
    case ((NDefuns >= 160) andalso al_null(xa_cmod_sandbox_p(Mod1b))) of
        true ->
            Mod1p = xa_par_preintern_defuns(Names, Mod1b),
            Nw = case (NDefuns >= 640) of
                true -> 16;
                false -> case (NDefuns >= 320) of
                    true -> 8;
                    false -> 4
                end
            end,
            Q = al_wrap(al_div(NDefuns, Nw)),
            R = al_mod(NDefuns, Nw),
            Tasks = xa_par_mk_defun_tasks(Names, 0, Nw, Q, R, xa_cmod_xcmid(Mod1p), Mod1p, nil),
            ResVec = pmap_vec(fun xa_par_compile_chunk/1, Tasks),
            Pos0 = al_car(Sst0),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst0)),
            xa_par_merge_chunks_opts(
                ResVec,
                0,
                Mod1p,
                Vbase,
                Pos0a,
                al_nth(1, Sst0),
                Acc0a,
                xa_cmod_xcmcold(Mod1p),
                xa_cmod_xcmsyms(Mod1p),
                xa_cmod_xcmsymord(Mod1p),
                xa_cmod_xcmstrs(Mod1p),
                xa_cmod_xcmstrord(Mod1p),
                xa_cmod_xcmbigs(Mod1p),
                xa_cmod_xcmbigord(Mod1p),
                xa_cmod_xcmquos(Mod1p),
                xa_cmod_xcmdata(Mod1p),
                true
            );
        false -> xa_stream_compile_defuns(Names, Mod1b, Vbase, Sst0)
    end.

%% Emit startup code setting `rt_flag_pure_binary = 1` in standalone `--pure` ELF binaries.
xa_emit_pure_flag(Initlbl, Vbase, Mod, Acc) ->
    case (al_truthy(xa_cmod_xcmpure(Mod)) andalso
        al_null(xa_cmod_sandbox_p(Mod)) andalso
        (Initlbl =:= "xa_init_program") andalso
        (Vbase =:= 4194304)) of
        true -> xa_asm(Acc, mov_ri(0, 1), mov_ripr("rt_flag_pure_binary", 0));
        false -> Acc
    end.

%% Install the compiled `xa-std-sort-keys` function pointer into the sandbox TLS hook slot at sandbox unit initialization.
xa_emit_sb_sort_hook(Mod, Acc) ->
    case al_null(xa_cmod_sandbox_p(Mod)) of
        true -> Acc;
        false ->
            Hit = xa_sb_get("xa-std-sort-keys", xa_cmod_xcmfuns(Mod)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> Acc;
                false ->
                    Flbl = xa_fn_lbl_of(al_car(al_cdr(Hit)), "xa-std-sort-keys", Mod),
                    xa_asm(Acc, lea_rip(0, Flbl), mov_gsr(xa_rt_tls_sortkeys_off(), 0))
            end
    end.

%% Compile and stream the module init routine (`initlbl`) along with its lambdas, quotes, symbols, bignums, and top-level forms.
xa_stream_compile_init_as(Initlbl, Mod, Vbase, Sst) ->
    Fres = xa_analyze_fn_body_with(nil, xa_cmod_xcmtops(Mod)),
    Boxed = al_car(Fres),
    Cset = al_nth(1, Fres),
    Mset = al_nth(2, Fres),
    case (al_truthy(xa_cmod_xcmpure(Mod)) andalso al_null((Boxed =:= nil orelse Boxed =:= []))) of
        true -> error("Pure mode forbids captured mutable cell");
        false ->
            Initregs = [3, 14, 15],
            Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, Boxed, Cset, nil, Mset, nil, Initregs, 0, nil),
            Tmod0 = xa_cmod_upd(Mod, ':code', nil, ':cold', nil),
            Rtop = xa_init_tops_loop(xa_cmod_xcmtops(Tmod0), Ctx0, Tmod0),
            Ctx1 = al_car(Rtop),
            Tmod1 = al_cdr(Rtop),
            Topcode = lists:reverse(xa_cmod_xcmcode(Tmod1)),
            Topcold = lists:reverse(xa_cmod_xcmcold(Tmod1)),
            Tmod2 = xa_cmod_upd(Tmod1, ':code', nil, ':cold', nil),
            HasTlam = ((Initlbl =:= "xa_init_program") andalso (not al_null(xa_cmod_xcmlams(Tmod2)))),
            Sst0b = case al_truthy(HasTlam) of
                true -> xa_stream_add_ir([[0, "xa_bt_top_bar"]], Vbase, Sst);
                false -> Sst
            end,
            Tmod2b = case al_truthy(HasTlam) of
                true -> xa_cmod_emit_data([0, "xa_bt_top_bar_mark"], Tmod2);
                false -> Tmod2
            end,
            Lpr = xa_stream_compile_lambdas(Tmod2b, Vbase, Sst0b),
            Tmod3 = al_car(Lpr),
            Sst1 = al_cdr(Lpr),
            Qmod0 = xa_cmod_upd(Tmod3, ':code', nil),
            Rquos = lists:reverse(xa_cmod_xcmquos(Qmod0)),
            Allowskip = (al_null(xa_cmod_sandbox_p(Qmod0)) andalso
                (Initlbl =:= "xa_init_program") andalso
                (Vbase =:= 4194304)),
            case (al_null(xa_cmod_sandbox_p(Qmod0)) andalso
                (Vbase =:= 4194304) andalso
                (xa_list_len(Rquos) >= 16)) of
                true ->
                    Pi = xa_init_preintern_quotes(Rquos, xa_fnctx_xfcslot(Ctx1), xa_fnctx_xfcmaxslot(Ctx1), 0, nil, Qmod0),
                    Maxs = al_nth(0, Pi),
                    Totw = al_nth(1, Pi),
                    Wquos = al_nth(2, Pi),
                    Smod2 = al_nth(3, Pi),
                    Nslots0 = (3 + Maxs),
                    Nslots = case ((Nslots0 band 1) =:= 0) of
                        true -> al_wrap((Nslots0 + 1));
                        false -> Nslots0
                    end,
                    Objpfx = xa_cmod_xcmobjpfx(Smod2),
                    Pbuf0 = xa_asm(nil, label(Initlbl)),
                    Pbuf1 = xa_rt_pro_with(Nslots, 0, Pbuf0),
                    Pbuf2 = xa_emit_sb_sort_hook(Smod2, xa_emit_pure_flag(Initlbl, Vbase, Smod2, Pbuf1)),
                    Pbuf3 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2)), Objpfx, Pbuf2),
                    Pbuf4 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2)), Objpfx, Pbuf3),
                    Sst2 = xa_stream_add_ir(xa_peephole_for_mod(lists:reverse(Pbuf4), Smod2), Vbase, Sst1),
                    Sst3 = xa_init_stream_par_quotes(
                        Wquos,
                        Totw,
                        xa_fnctx_xfcslot(Ctx1),
                        xa_cmod_o2_p(Smod2),
                        Smod2,
                        Vbase,
                        Sst2
                    ),
                    Fbuf = case al_truthy(Allowskip) of
                        true -> xa_asm(nil, call("rt_freeze_const_globals"));
                        false -> nil
                    end,
                    Tpr = xa_emit_init_topcode(Topcode, Allowskip, Smod2, Fbuf),
                    Smod2b = al_cdr(Tpr),
                    Tbuf = xa_rev_prepend(Topcold, xa_rt_epi_onto(al_car(Tpr))),
                    Sst4 = xa_stream_add_ir(xa_peephole_for_mod(lists:reverse(Tbuf), Smod2b), Vbase, Sst3),
                    Smod3 = xa_cmod_upd(Smod2b, ':code', nil),
                    al_cons(Smod3, Sst4);
                false ->
                    Rq = xa_init_quotes_loop(Rquos, Ctx1, Qmod0),
                    Ctx2 = al_car(Rq),
                    Qmod1 = al_cdr(Rq),
                    Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
                    Smod2_1 = xa_cmod_upd(Qmod1, ':code', nil),
                    Objpfx_1 = xa_cmod_xcmobjpfx(Smod2_1),
                    Nslots0_1 = (3 + xa_fnctx_xfcmaxslot(Ctx2)),
                    Nslots_1 = case ((Nslots0_1 band 1) =:= 0) of
                        true -> al_wrap((Nslots0_1 + 1));
                        false -> Nslots0_1
                    end,
                    Buf = xa_asm(nil, label(Initlbl)),
                    Buf_1 = xa_emit_sandbox_stackchk(Smod2_1, Nslots_1, Buf),
                    Buf_2 = xa_rt_pro_with(Nslots_1, 0, Buf_1),
                    Buf_3 = xa_emit_sb_sort_hook(Smod2_1, xa_emit_pure_flag(Initlbl, Vbase, Smod2_1, Buf_2)),
                    Buf_4 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2_1)), Objpfx_1, Buf_3),
                    Buf_5 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2_1)), Objpfx_1, Buf_4),
                    Buf_6 = xa_rev_prepend(Quocode, Buf_5),
                    Buf_7 = case al_truthy(Allowskip) of
                        true -> xa_asm(Buf_6, call("rt_freeze_const_globals"));
                        false -> Buf_6
                    end,
                    Tpr_1 = xa_emit_init_topcode(Topcode, Allowskip, Smod2_1, Buf_7),
                    Smod2b_1 = al_cdr(Tpr_1),
                    Buf_8 = xa_rt_epi_onto(al_car(Tpr_1)),
                    Buf_9 = xa_rev_prepend(Topcold, Buf_8),
                    Opt = xa_peephole_for_mod(lists:reverse(Buf_9), Smod2b_1),
                    Sst2_1 = xa_stream_add_ir(Opt, Vbase, Sst1),
                    Smod3_1 = xa_cmod_upd(Smod2b_1, ':code', nil),
                    al_cons(Smod3_1, Sst2_1)
            end
    end.

%% Expand user macros and compile forms into a streaming ELF/JIT image with full option flags (`pfx`, `shk`, `prof`, `pure`, `o2`, `cflags`).
% !caps: (!jit !io !try)
xa_compile_stream_opts3(Forms, Pfx, Shk, Prof, Pure, O2, Cflags) ->
    Cf = xa_cflags_with_tc(
        Cflags,
        case xa_nth_safe(6, Cflags) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                xa_cli_no_typecheck_p()
        end,
        case xa_nth_safe(8, Cflags) of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                xa_cli_strict_types_p()
        end
    ),
    xa_compile_stream_opts3_core(xa_expand_user_macros(Forms), Pfx, Shk, Prof, Pure, O2, Cf).

%% Compile pre-macro-expanded forms into a streaming ELF/JIT image with full option flags.
xa_compile_stream_opts3_pre(Forms, Pfx, Shk, Prof, Pure, O2, Cflags) ->
    xa_compile_stream_opts3_core(Forms, Pfx, Shk, Prof, Pure, O2, Cflags).

%% Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
%% reusing precomputed `mres-tbl` entries during fixparam inference.
xa_o2_precheck_types_with(Mod, MresTbl) ->
    case (al_truthy(xa_cmod_no_typecheck_p(Mod)) orelse
        al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(Mod)))) of
        true -> nil;
        false -> xa_infer_types_mod_opts(xa_infer_fixparams_with(Mod, MresTbl), true, nil)
    end.

%% Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away.
xa_o2_precheck_types(Mod) ->
    xa_o2_precheck_types_with(Mod, nil).

%% Transfer precomputed fixparams and inferred types from `prety` onto an unchanged `-O2` module and attach `$f64` ABI.
xa_o2_reuse_prety(Mod1t, Prety) ->
    V = al_cdr(al_cdr(al_cdr(Mod1t))),
    Mod1f = xa_cmod_with_v(Mod1t, al_put(V, 17, xa_cmod_xcmfixparams(Prety))),
    Mod1ty = xa_cmod_set_typtbl(Mod1f, xa_cmod_typtbl(Prety)),
    xa_o2_attach_f64abi(Mod1ty).

%% Core streaming compilation pipeline: scan, uniqueness/caps/shake, `-O2` transforms, type/fixnum inference,
%% parallel codegen, and ELF finish (optionally allowing host stash ops in trusted evaluator builds).
xa_compile_stream_opts3_core_opts(Forms, Pfx, Shk, Prof, Pure, O2, Cflags, AllowStash) ->
    Pforms = xa_prep_forms_opts(Forms, true, AllowStash),
    Mod0a = xa_cmod_new(),
    Xcmo2 = case (al_truthy(O2) orelse (not (Cflags =:= nil orelse Cflags =:= []))) of
        true -> [O2, nil, nil, Cflags];
        false -> nil
    end,
    Mod0 = xa_cmod_upd(Mod0a, ':prof', Prof, ':pure', true, ':o2', Xcmo2),
    Mod1 = xa_scan_top_loop_pre(Pforms, Mod0),
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(Mod1, (Shk =:= nil orelse Shk =:= []))),
    Mod1s = xa_shake_mod(Mod1u, Shk),
    Mod1c = xa_check_caps_mod(
        case ((Shk =:= nil orelse Shk =:= []) orelse al_null(xa_cmod_caps(Mod1s))) of
            true -> Mod1s;
            false -> xa_check_fn_caps_mod(Mod1s, true)
        end
    ),
    Mres0 = case al_truthy(O2) of
        true -> xa_o2_mres_build(xa_cmod_xcmfunord(Mod1c), xa_cmod_xcmfuns(Mod1c), nil);
        false -> nil
    end,
    Prety = case al_truthy(O2) of
        true -> xa_o2_precheck_types_with(Mod1c, Mres0);
        false -> nil
    end,
    Mod1pre = case al_truthy(O2) of
        true -> xa_o2_precheck_mod_with(Mod1c, Mres0);
        false -> Mod1c
    end,
    Tr = case al_truthy(O2) of
        true -> xa_o2_transform_mod_mres_opts(Mod1pre, Mres0, (not (Prety =:= nil orelse Prety =:= [])));
        false -> [Mod1pre, true, nil]
    end,
    Mod1t = al_nth(0, Tr),
    Rwchg = al_nth(1, Tr),
    Mres1 = al_nth(2, Tr),
    Mod1ty = case (al_truthy(O2) andalso
        (not (Prety =:= nil orelse Prety =:= [])) andalso
        (Rwchg =:= nil orelse Rwchg =:= [])) of
        true -> xa_o2_reuse_prety(Mod1t, Prety);
        false ->
            xa_infer_types_mod_opts(
                xa_infer_fixparams_with(Mod1t, Mres1),
                (Prety =:= nil orelse Prety =:= []),
                true
            )
    end,
    Inltbl = xa_build_inline_tbl_mod(Mod1ty, O2),
    Mod1b = xa_cmod_upd(Mod1ty, ':inline', Inltbl),
    Sst0 = al_car(Pfx),
    Rtdata = al_cdr(Pfx),
    Dpr = xa_par_compile_defuns(xa_cmod_xcmfunord(Mod1b), xa_trace_cache_retcounts(Mod1b), 4194304, Sst0),
    Mod2 = al_car(Dpr),
    Sst1 = al_cdr(Dpr),
    Mod2c = xa_cmod_upd(Mod2, ':code', nil),
    Hmod = xa_emit_stdlib_hooks_in(Mod2c),
    Hpr = xa_stream_flush_mod(Hmod, 4194304, Sst1),
    Ipr = xa_stream_compile_init_as("xa_init_program", al_car(Hpr), 4194304, al_cdr(Hpr)),
    Modf = al_car(Ipr),
    Sstf = al_cdr(Ipr),
    Udata = xa_build_user_data(Modf),
    xa_stream_finish_elf(Sstf, Rtdata, Udata, 180224).

%% Compile forms into a streaming ELF image with optional shaking, profiling, purity, and `-O2` (no extra `cflags`).
% !caps: (!jit !io !try)
xa_compile_stream_opts2(Forms, Pfx, Shk, Prof, Pure, O2) ->
    xa_compile_stream_opts3(Forms, Pfx, Shk, Prof, Pure, O2, nil).

%% Compile forms into a streaming ELF image at `-O1` with shaking, profiling, and purity options.
% !caps: (!jit !io !try)
xa_compile_stream_opts(Forms, Pfx, Shk, Prof, Pure) ->
    xa_compile_stream_opts2(Forms, Pfx, Shk, Prof, Pure, nil).

%% Compile forms into a pure streaming ELF image at `-O1` using a pre-built runtime stream prefix.
% !caps: (!jit !io !try)
xa_compile_stream_core(Forms, Pfx, Shk, Prof) ->
    xa_compile_stream_opts(Forms, Pfx, Shk, Prof, true).

%% Compile forms at `-O1` without shaking or profiling against a pre-built runtime stream prefix.
% !caps: (!jit !io !try)
xa_stream_compile_pfx(Forms, Pfx) ->
    xa_compile_stream_core(Forms, Pfx, nil, nil).

%% Compile forms into GNU assembler (`.s`) text using the non-streaming full module IR builder.
% !caps: (!jit !io !try)
xa_compile_to_gas(Forms) ->
    Ir = xa_build_module_ir(Forms),
    Code = al_car(Ir),
    Data = al_cdr(Ir),
    xa_emit_gas(Code, Data, 180224).

%% Compile forms into a hex-encoded ELF64 binary string via the non-streaming module IR path.
% !caps: (!jit !io !try)
xa_compile_to_elf_res(Forms) ->
    Ir = xa_build_module_ir(Forms),
    Code = al_car(Ir),
    Data = al_cdr(Ir),
    xa_emit_elf_hex(Code, Data, 180224).

%% Core streaming compilation pipeline for normal user code (strict internal-op checks).
xa_compile_stream_opts3_core(Forms, Pfx, Shk, Prof, Pure, O2, Cflags) ->
    xa_compile_stream_opts3_core_opts(Forms, Pfx, Shk, Prof, Pure, O2, Cflags, nil).

%% Compile forms at `-O1` into a packed `(size . byte-chunks)` ELF64 image with a fresh runtime stream prefix.
% !caps: (!jit !io !try)
xa_compile_to_elf_packed(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_core(Forms, Pfx, nil, nil).

%% Compile trusted `tools/xa_eval_ext.aln` into a packed ELF64 image with host `TLS[65480]` stash ops enabled.
% !caps: (!jit !io !try)
xa_compile_to_elf_eval(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    Cf = xa_cflags_with_tc(nil, xa_cli_no_typecheck_p(), xa_cli_strict_types_p()),
    xa_compile_stream_opts3_core_opts(
        xa_expand_user_macros_opts(Forms, true),
        Pfx,
        nil,
        nil,
        nil,
        nil,
        Cf,
        true
    ).

%% Compile forms at `-O1` with tree-shaking enabled into a packed ELF64 image.
% !caps: (!jit !io !try)
xa_compile_to_elf_shaken(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_core(Forms, Pfx, true, nil).

%% Compile forms at `-O2` without tree-shaking into a packed ELF64 image.
% !caps: (!jit !io !try)
xa_compile_to_elf_o2(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_opts2(Forms, Pfx, nil, nil, nil, true).

%% Compile forms at `-O2` with tree-shaking enabled into a packed ELF64 image.
% !caps: (!jit !io !try)
xa_compile_to_elf_shaken_o2(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_opts2(Forms, Pfx, true, nil, nil, true).

%% Compile forms at `-O1` with `--profile` RDTSC instrumentation into a packed ELF64 image.
% !caps: (!jit !io !try)
xa_compile_to_elf_profiled(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_core(Forms, Pfx, nil, true).

%% Compile forms at `-O1` with both tree-shaking and `--profile` enabled into a packed ELF64 image.
% !caps: (!jit !io !try)
xa_compile_to_elf_shaken_profiled(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_core(Forms, Pfx, true, true).

%% Compile forms at `-O1` with runtime `requires`/`ensures` contract checks enabled.
% !caps: (!jit !io !try)
xa_compile_to_elf_contracts(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_opts3(Forms, Pfx, nil, nil, nil, nil, [true, nil, nil]).

%% Compile forms at `-O2` with runtime `requires`/`ensures` contract checks enabled.
% !caps: (!jit !io !try)
xa_compile_to_elf_contracts_o2(Forms) ->
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_opts3(Forms, Pfx, nil, nil, nil, true, [true, nil, nil]).

%% Full-featured ELF64 entrypoint accepting capability specs, shaking, profiling, purity, `-O2`, contracts, and `--trace`.
% !caps: (!jit !io !try)
xa_compile_to_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    Cspec = xa_parse_caps_spec(CapsStr),
    Tfn = case (is_list(TraceFn) andalso (al_len(TraceFn) > 0)) of
        true -> TraceFn;
        false -> nil
    end,
    Cflags = case (al_truthy(Contracts) orelse
        (not (Cspec =:= nil orelse Cspec =:= [])) orelse
        (not (Tfn =:= nil orelse Tfn =:= []))) of
        true -> [Contracts, Cspec, nil, Tfn];
        false -> nil
    end,
    Pfx = xa_rt_stream_prefix(),
    xa_compile_stream_opts3(Forms, Pfx, Shk, Prof, Pure, O2, Cflags).

%% ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, contracts, and `--trace` flags (profiling off).
% !caps: (!jit !io !try)
xa_compile_to_elf_full(Forms, CapsStr, Shk, Pure, O2, Contracts, TraceFn) ->
    xa_compile_to_elf_full_prof(Forms, CapsStr, Shk, nil, Pure, O2, Contracts, TraceFn).

%% ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, and contracts flags (profiling and tracing off).
% !caps: (!jit !io !try)
xa_compile_to_elf_caps(Forms, CapsStr, Shk, Pure, O2, Contracts) ->
    xa_compile_to_elf_full(Forms, CapsStr, Shk, Pure, O2, Contracts, nil).

%% Compile forms at `-O1` and serialize the resulting ELF64 image to a lowercase hex string.
% !caps: (!jit !io !try)
xa_compile_to_elf_hex_str(Forms) ->
    Packed = xa_compile_to_elf_packed(Forms),
    xa_chunks_to_hex_loop(al_cdr(Packed), nil).

%% Compile forms via non-streaming user IR against a pre-relaxed runtime prefix into an ELF64 image.
% !caps: (!jit !io !try)
xa_compile_pfx(Forms, Pfx) ->
    Uir = xa_build_user_ir(Forms),
    xa_emit_elf_pfx(Pfx, al_car(Uir), al_cdr(Uir), 180224).

%% Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_jit(Forms, Symalist, Jitvbase) ->
    xa_be_a64_compile_jit(Forms, Symalist, Jitvbase).

%% Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
% !caps: !io
xa_compile_air_a64_to_jit_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
    xa_be_a64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps).

%% Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
% !caps: (!jit !io !try)
xa_compile_air_x64_to_jit(Forms, Symalist, Jitvbase) ->
    xa_be_x64_compile_jit(Forms, Symalist, Jitvbase).

%% Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
% !caps: !io
xa_compile_air_x64_to_jit_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
    xa_be_x64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps).

%% Find the two runtime architecture markers without building a throwaway assembler label map.
%% AArch64 takes precedence if both markers are present, just as in the legacy table lookup.
xa_jit_host_kind(Symalist, AirX64P) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true ->
            case al_truthy(AirX64P) of
                true -> 'air-x64';
                false -> legacy
            end;
        false ->
            Nm = al_car(al_car(Symalist)),
            case (Nm =:= "__xa_arch_a64") of
                true -> 'air-a64';
                false -> case (Nm =:= "__xa_arch_x64_air") of
                    true -> xa_jit_host_kind(al_cdr(Symalist), true);
                    false -> xa_jit_host_kind(al_cdr(Symalist), AirX64P)
                end
            end
    end.

%% Compile user forms into a relocatable W^X JIT code/data payload at `jitvbase`, routed by the host runtime's
%% `rt_jit_symtab` marker. Only the legacy path needs an assembler label map here.
% !caps: (!jit !io !try)
xa_jit_compile(Forms, Symalist, Jitvbase) ->
    case xa_jit_host_kind(Symalist, nil) of
        'air-a64' -> xa_be_a64_compile_jit(Forms, Symalist, Jitvbase);
        'air-x64' -> xa_be_x64_compile_jit(Forms, Symalist, Jitvbase);
        _ -> Seedtbl = xa_build_sym_tbl_loop(Symalist, nil),
        Uforms = xa_expand_user_macros(Forms),
        Mforms = xa_prep_forms_with(Uforms, xa_forms_use_std_p([Uforms])),
        NoTc = xa_cli_no_typecheck_p(),
        StrictTc = xa_cli_strict_types_p(),
        Mod0a = xa_cmod_new(),
        Mod0 = case (al_truthy(NoTc) orelse al_truthy(StrictTc)) of
            true -> xa_cmod_upd(Mod0a, ':o2', [nil, nil, nil, xa_cflags_with_tc(nil, NoTc, StrictTc)]);
            false -> Mod0a
        end,
        Mod1 = xa_scan_top_loop_pre(Mforms, Mod0),
        Mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), nil)), nil),
        Mod1f = xa_infer_fixparams(Mod1s),
        Mod1ty = xa_infer_types_mod(Mod1f),
        Inltbl = xa_build_inline_tbl_mod(Mod1ty, nil),
        Mod1b = xa_cmod_upd(Mod1ty, ':inline', Inltbl),
        Sst0 = xa_stream_new(0, Seedtbl),
        Dpr = xa_stream_compile_defuns(xa_cmod_xcmfunord(Mod1b), Mod1b, Jitvbase, Sst0),
        Ipr = xa_stream_compile_init_as("xa_init_program", al_car(Dpr), Jitvbase, al_cdr(Dpr)),
        Modf = al_car(Ipr),
        Sstf = al_cdr(Ipr),
        Udata = xa_build_user_data(Modf),
        xa_stream_finish_jit(Sstf, Udata, Jitvbase)
    end.

%% Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
%% source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
%% deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
%% minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
%% nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
%% capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
%% Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
%% list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
%% total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
%% form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
%% captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
%% the captured references). Worst-case compile time at the limits is
%% ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
xa_sbx_push_kids(X, D, Ld, Inq, Wlim, N, Syms, Stk) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case (N >= Wlim) of
                true -> "wide";
                false ->
                    Stk1 = case al_pairp(al_car(X)) of
                        true -> al_cons([al_car(X), D, Ld, Inq], Stk);
                        false -> Stk
                    end,
                    Syms1 = case is_atom(al_car(X)) of
                        true -> (Syms + 1);
                        false -> Syms
                    end,
                    xa_sbx_push_kids(al_cdr(X), D, Ld, Inq, Wlim, (N + 1), Syms1, Stk1)
            end;
        false -> [Stk, N, Syms]
    end.

%% Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
xa_sbx_head_is(Form, Nm) ->
    case (is_list(Form) andalso Form =/= []) of
        true ->
            Hd = al_car(Form),
            case is_atom(Hd) of
                true -> (al_str(Hd) =:= Nm);
                false -> nil
            end;
        false -> nil
    end.

%% Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
xa_sbx_arith_head_p(Form) ->
    case al_truthy(xa_sbx_head_is(Form, "+")) of
        true -> true;
        false -> case al_truthy(xa_sbx_head_is(Form, "-")) of
            true -> true;
            false -> xa_sbx_head_is(Form, "*")
        end
    end.

%% Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
xa_sbx_msg_shape() ->
    "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)".

%% Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
xa_sbx_msg_cost() ->
    "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)".

%% Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
xa_sbx_step(R, Form, Ld, Tot, Wtot, Lw, Maxd) ->
    Tot2 = (Tot + al_nth(1, R)),
    case (Tot2 > 10000) of
        true -> xa_sbx_msg_shape();
        false ->
            Argc = (al_nth(1, R) - 1),
            W2 = case al_truthy(xa_sbx_arith_head_p(Form)) of
                true -> (Wtot + (Argc * Argc));
                false -> Wtot
            end,
            Lw2 = (Lw + (Ld * al_nth(2, R))),
            case (W2 > 131072) of
                true -> xa_sbx_msg_cost();
                false -> case (Lw2 > 1500) of
                    true -> xa_sbx_msg_cost();
                    false -> xa_sbx_depth_loop(al_car(R), Maxd, Tot2, W2, Lw2)
                end
            end
    end.

%% Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
xa_sbx_depth_loop(Stk, Maxd, Tot, Wtot, Lw) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Top = al_car(Stk),
            Form = al_car(Top),
            D = al_nth(1, Top),
            Ld = (al_nth(2, Top) + case al_truthy(xa_sbx_head_is(Form, "lambda")) of
    true -> 1;
    false -> 0
end),
            Inq = case al_nth(3, Top) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_sbx_head_is(Form, "quote")
            end,
            case (D > Maxd) of
                true -> xa_sbx_msg_shape();
                false -> case (Ld > 24) of
                    true -> xa_sbx_msg_cost();
                    false -> R = xa_sbx_push_kids(
                        Form,
                        (D + 1),
                        Ld,
                        Inq,
                        case al_truthy(Inq) of
                            true -> 4096;
                            false -> 2048
                        end,
                        0,
                        0,
                        al_cdr(Stk)
                    ),
                    case is_list(R) of
                        true -> xa_sbx_msg_shape();
                        false -> xa_sbx_step(R, Form, Ld, Tot, Wtot, Lw, Maxd)
                    end
                end
            end
    end.

%% Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
xa_sbx_check_depth(Forms) ->
    R = xa_sbx_depth_loop([[Forms, 0, 0, nil]], 256, 0, 0, 0),
    case is_list(R) of
        true -> error(R);
        false -> true
    end.

%% Hardened sandbox JIT compiler enforcing AST shape/cost limits, purity, capability isolation, fuel checks, and
%% no-defmacro rules, routed like `xa-jit-compile` (AIR AArch64, AIR x86-64 on air-m4b hosts, else legacy x86-64).
% !caps: !io
xa_jit_compile_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
    case xa_jit_host_kind(Symalist, nil) of
        'air-a64' -> xa_be_a64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps);
        'air-x64' -> xa_be_x64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps);
        _ -> Seedtbl = xa_build_sym_tbl_loop(Symalist, nil),
        Forms = xa_norm_vec_lits(Forms0),
        _Dchk = xa_sbx_check_depth(Forms),
        _Chk = xa_check_no_internal_ops(Forms),
        _Pchk = xa_check_pure_syntax(Forms),
        _Sbok = xa_sb_validate_ast(Forms),
        _Nchk = xa_mod_chk_nested_modimp(Forms),
        Mforms = case al_truthy(xa_mod_has_forms_p(Forms)) of
            true -> xa_expand_modules(Forms);
            false -> Forms
        end,
        _Nomac = case al_truthy(xa_umac_has_defmacro_p(Mforms)) of
            true -> error("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first");
            false -> true
        end,
        Expanded = xa_expand_macros_lim(Mforms, 20000),
        _Dchk2 = xa_sbx_check_depth(Expanded),
        _Nstd = xa_sb_check_no_std_redef(Expanded),
        Pforms = xa_append_fast(xa_prep_std_forms(Expanded), Expanded),
        Cspec = xa_sandbox_caps_spec(Caps),
        Cf = xa_cflags_with_tc(
            [nil, Cspec, true],
            xa_cli_no_typecheck_direct_p(),
            xa_cli_strict_types_direct_p()
        ),
        Mod0a = xa_cmod_new(),
        Mod0 = xa_cmod_upd(Mod0a, ':pure', true, ':o2', [nil, nil, nil, Cf]),
        Mod1 = xa_scan_top_loop(Pforms, Mod0),
        Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), true)),
        Mod1s = xa_shake_mod(Mod1u, nil),
        Mod1c = xa_check_caps_mod(Mod1s),
        Mod1f = xa_infer_fixparams(Mod1c),
        Mod1ty = xa_infer_types_mod(Mod1f),
        Inltbl = nil,
        Mod1b = xa_cmod_upd(Mod1ty, ':inline', Inltbl),
        Sst0 = xa_stream_new(0, Seedtbl),
        Dpr = xa_stream_compile_defuns(xa_cmod_xcmfunord(Mod1b), Mod1b, Jitvbase, Sst0),
        Ipr = xa_stream_compile_init_as("xa_init_program", al_car(Dpr), Jitvbase, al_cdr(Dpr)),
        Modf = al_car(Ipr),
        Sstf = al_cdr(Ipr),
        Udata = xa_build_user_data(Modf),
        xa_stream_finish_jit(Sstf, Udata, Jitvbase)
    end.

%% Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external.
xa_xao_text_rel5(Opc, Lbl, Pos, Rem, Tbl, Chs, Defs, Rels) ->
    case (not al_truthy(xa_sb_has_p(Lbl, Tbl))) of
        true ->
            xa_xao_text_loop(
                Rem,
                (Pos + 5),
                Tbl,
                al_cons(xa_pk1_u32(Opc, 0), Chs),
                Defs,
                al_cons(al_cons((Pos + 1), Lbl), Rels)
            );
        false -> xa_xao_text_loop(Rem, (Pos + 5), Tbl, xa_enc_rel5_raw(Opc, Lbl, Pos, Tbl, Chs), Defs, Rels)
    end.

%% Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations.
xa_xao_text_jcc(Cc, Lbl, Pos, Rem, Tbl, Chs, Defs, Rels) ->
    case (not al_truthy(xa_sb_has_p(Lbl, Tbl))) of
        true -> xa_xao_text_jcc_ext(Cc, Lbl, Pos, Rem, Tbl, Chs, Defs, Rels);
        false -> xa_xao_text_loop(Rem, (Pos + 6), Tbl, xa_enc_jcc_raw(Cc, Lbl, Pos, Tbl, Chs), Defs, Rels)
    end.

%% Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry.
xa_xao_text_jcc_ext(Cc, Lbl, Pos, Rem, Tbl, Chs, Defs, Rels) ->
    Ccnum = xa_cc_code(Cc),
    Opc2 = (128 + Ccnum),
    Pk = xa_pk2_u32(15, Opc2, 0),
    xa_xao_text_loop(
        Rem,
        (Pos + 6),
        Tbl,
        al_cons(Pk, Chs),
        Defs,
        al_cons(al_cons((Pos + 2), Lbl), Rels)
    ).

%% Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external.
xa_xao_text_ripop(Opc, R, Lbl, Pos, Rem, Tbl, Chs, Defs, Rels) ->
    case (not al_truthy(xa_sb_has_p(Lbl, Tbl))) of
        true -> xa_xao_text_ripop_ext(Opc, R, Lbl, Pos, Rem, Tbl, Chs, Defs, Rels);
        false -> xa_xao_text_loop(Rem, (Pos + 7), Tbl, xa_enc_ripop_raw(Opc, R, Lbl, Pos, Tbl, Chs), Defs, Rels)
    end.

%% Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry.
xa_xao_text_ripop_ext(Opc, R, Lbl, Pos, Rem, Tbl, Chs, Defs, Rels) ->
    Rex = xa_rex(1, xa_reg_hi(R), 0, 0),
    Mrm = xa_modrm(0, xa_reg_lo(R), 5),
    Pk = xa_pk3_u32(Rex, Opc, Mrm, 0),
    xa_xao_text_loop(
        Rem,
        (Pos + 7),
        Tbl,
        al_cons(Pk, Chs),
        Defs,
        al_cons(al_cons((Pos + 3), Lbl), Rels)
    ).

%% Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations.
xa_xao_text_loop(Insts, Pos, Tbl, Chs, Defs, Rels) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Pos, lists:reverse(Chs), lists:reverse(Defs), lists:reverse(Rels)];
        false ->
            Ins = al_car(Insts),
            Rem = al_cdr(Insts),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> xa_xao_text_lbl(al_nth(1, Ins), Pos, Rem, Tbl, Chs, Defs, Rels);
                false -> case (Op =:= 7) of
                    true -> xa_xao_text_rel5(233, al_nth(1, Ins), Pos, Rem, Tbl, Chs, Defs, Rels);
                    false -> case (Op =:= 9) of
                        true -> xa_xao_text_rel5(232, al_nth(1, Ins), Pos, Rem, Tbl, Chs, Defs, Rels);
                        false -> case (Op =:= 5) of
                            true -> xa_xao_text_jcc(al_nth(1, Ins), al_nth(2, Ins), Pos, Rem, Tbl, Chs, Defs, Rels);
                            false -> case (Op =:= 15) of
                                true -> xa_xao_text_ripop(141, al_nth(1, Ins), al_nth(2, Ins), Pos, Rem, Tbl, Chs, Defs, Rels);
                                false -> case (Op =:= 16) of
                                    true -> xa_xao_text_ripop(139, al_nth(1, Ins), al_nth(2, Ins), Pos, Rem, Tbl, Chs, Defs, Rels);
                                    false -> case (Op =:= 17) of
                                        true -> xa_xao_text_ripop(137, al_nth(2, Ins), al_nth(1, Ins), Pos, Rem, Tbl, Chs, Defs, Rels);
                                        false -> Sz = xa_inst_size(Ins, Pos),
                                        Nchs = xa_enc_inst_raw(Ins, Pos, Tbl, Chs),
                                        xa_xao_text_loop(Rem, (Pos + Sz), Tbl, Nchs, Defs, Rels)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Record a string-named label's `.text` byte offset into the XAO symbol-definition list.
xa_xao_text_lbl(Lbl, Pos, Rem, Tbl, Chs, Defs, Rels) ->
    case is_list(Lbl) of
        true -> xa_xao_text_loop(Rem, Pos, Tbl, Chs, al_cons(al_cons(Lbl, Pos), Defs), Rels);
        false -> xa_xao_text_loop(Rem, Pos, Tbl, Chs, Defs, Rels)
    end.

%% Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations.
xa_xao_enc_text_chs(Codeinsts) ->
    Rel = xa_relax_code_chunk(Codeinsts, 0, 0, nil),
    Tbl = al_nth(1, Rel),
    Rcode = al_nth(2, Rel),
    xa_xao_text_loop(Rcode, 0, Tbl, nil, nil, nil).

%% Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
xa_xao_enc_text(Codeinsts) ->
    R = xa_xao_enc_text_chs(Codeinsts),
    [al_nth(0, R), xa_chunks_to_hex_loop(al_nth(1, R), nil), al_nth(2, R), al_nth(3, R)].

%% Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
xa_xao_enc_text_bin(Codeinsts) ->
    R = xa_xao_enc_text_chs(Codeinsts),
    [al_nth(0, R), xa_chunks_to_bytes(al_nth(1, R)), al_nth(2, R), al_nth(3, R)].

%% Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations.
xa_xao_data_loop(Insts, Pos, Chs, Defs, Rels) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Pos, lists:reverse(Chs), lists:reverse(Defs), lists:reverse(Rels)];
        false ->
            Ins = al_car(Insts),
            Rem = al_cdr(Insts),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> xa_xao_data_lbl(al_nth(1, Ins), Pos, Rem, Chs, Defs, Rels);
                false -> case (Op =:= 47) of
                    true -> xa_xao_data_loop(
                        Rem,
                        (Pos + 8),
                        al_cons(-8, Chs),
                        Defs,
                        al_cons(al_cons(Pos, al_nth(1, Ins)), Rels)
                    );
                    false -> Sz = xa_inst_size(Ins, Pos),
                    Nchs = xa_enc_inst_raw(Ins, Pos, nil, Chs),
                    xa_xao_data_loop(Rem, (Pos + Sz), Nchs, Defs, Rels)
                end
            end
    end.

%% Record a string-named label's data-section byte offset into the XAO symbol-definition list.
xa_xao_data_lbl(Lbl, Pos, Rem, Chs, Defs, Rels) ->
    case is_list(Lbl) of
        true -> xa_xao_data_loop(Rem, Pos, Chs, al_cons(al_cons(Lbl, Pos), Defs), Rels);
        false -> xa_xao_data_loop(Rem, Pos, Chs, Defs, Rels)
    end.

%% Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations.
xa_xao_enc_data_chs(Datainsts) ->
    Dnorm = xa_norm_insts(Datainsts),
    xa_xao_data_loop(Dnorm, 0, nil, nil, nil).

%% Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
xa_xao_enc_data(Datainsts) ->
    R = xa_xao_enc_data_chs(Datainsts),
    [al_nth(0, R), xa_chunks_to_hex_loop(al_nth(1, R), nil), al_nth(2, R), al_nth(3, R)].

%% Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
xa_xao_enc_data_bin(Datainsts) ->
    R = xa_xao_enc_data_chs(Datainsts),
    [al_nth(0, R), xa_chunks_to_bytes(al_nth(1, R)), al_nth(2, R), al_nth(3, R)].

%% XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
%% (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
xa_xao_esc_rep(C) ->
    case (C =:= 92) of
        true -> "\\\\";
        false -> case (C =:= 32) of
            true -> "\\s";
            false -> case (C =:= 9) of
                true -> "\\t";
                false -> case (C =:= 10) of
                    true -> "\\n";
                    false -> case (C =:= 13) of
                        true -> "\\r";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Iteratively escape whitespace/backslash characters in an XAO1 symbol token.
xa_xao_esc_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> xa_join_rev(al_cons(al_sub(S, Start, N), Acc));
        false ->
            R = xa_xao_esc_rep(al_at(S, I)),
            case (R =:= nil orelse R =:= []) of
                true -> xa_xao_esc_loop(S, (I + 1), N, Start, Acc);
                false -> xa_xao_esc_loop(S, (I + 1), N, (I + 1), [R | al_cons(al_sub(S, Start, I), Acc)])
            end
    end.

%% Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`).
xa_xao_esc(S) ->
    case (al_len(S) =:= 0) of
        true -> "\\e";
        false -> xa_xao_esc_loop(S, 0, al_len(S), 0, nil)
    end.

%% Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines.
xa_xao_fmt_defs(Tag, Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            D = al_car(Defs),
            Ln = xa_cat5(Tag, " ", xa_xao_esc(al_car(D)), " ", (al_str(al_cdr(D)) ++ "\n")),
            xa_xao_fmt_defs(Tag, al_cdr(Defs), al_cons(Ln, Acc))
    end.

%% Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines.
xa_xao_fmt_rels(Tag, Rels, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> Acc;
        false ->
            R = al_car(Rels),
            Ln = xa_cat5(Tag, " ", al_str(al_car(R)), " ", (xa_xao_esc(al_cdr(R)) ++ "\n")),
            xa_xao_fmt_rels(Tag, al_cdr(Rels), al_cons(Ln, Acc))
    end.

%% Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines.
xa_xao_fmt_exports(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Arity = al_nth(1, Frec),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            P1 = xa_cat4("EXPORT ", xa_xao_esc(Fname), " ", xa_xao_esc(Clbl)),
            P2 = xa_cat5(" ", xa_xao_esc(Elbl), " ", al_str(Arity), "\n"),
            xa_xao_fmt_exports(al_cdr(Names), Mod, al_cons((P1 ++ P2), Acc))
    end.

%% Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs.
xa_xao_extract_user_text_end(Defs, Lbl, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(nil, lists:reverse(Acc));
        false ->
            D = al_car(Defs),
            case (al_car(D) =:= Lbl) of
                true -> al_cons(al_cdr(D), xa_rev_prepend(Acc, al_cdr(Defs)));
                false -> xa_xao_extract_user_text_end(al_cdr(Defs), Lbl, al_cons(D, Acc))
            end
    end.

%% Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`).
xa_xao_fmt_btbl_funs(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            Ln = xa_cat5("BTBL ", xa_xao_esc(Clbl), " ", xa_xao_esc(Elbl), "\n"),
            xa_xao_fmt_btbl_funs(al_cdr(Names), Mod, al_cons(Ln, Acc))
    end.

%% Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions.
xa_xao_fmt_btbl_lams(Items, Mod, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso
                (al_car(It) =:= 0) andalso
                al_pairp(al_cdr(It)) andalso
                is_list(al_nth(1, It))) of
                true ->
                    Clbl = al_nth(1, It),
                    Fid = xa_parse_lam_btbl_fid(Clbl, xa_cmod_xcmobjpfx(Mod)),
                    case (Fid =:= nil orelse Fid =:= []) of
                        true -> xa_xao_fmt_btbl_lams(al_cdr(Items), Mod, Acc);
                        false ->
                            Elbl = xa_obj_sym("xen_", Fid, Mod),
                            Ln = xa_cat5("BTBL ", xa_xao_esc(Clbl), " ", xa_xao_esc(Elbl), "\n"),
                            xa_xao_fmt_btbl_lams(al_cdr(Items), Mod, al_cons(Ln, Acc))
                    end;
                false -> xa_xao_fmt_btbl_lams(al_cdr(Items), Mod, Acc)
            end
    end.

%% Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded.
xa_xao_fmt_user_text_end(Ute, Acc) ->
    case (Ute =:= nil orelse Ute =:= []) of
        true -> Acc;
        false -> al_cons(xa_cat3("USER_TEXT_END ", al_str(Ute), "\n"), Acc)
    end.

%% Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata.
xa_xao_pu_mask(Pu, Idx, Acc) ->
    case (Pu =:= nil orelse Pu =:= []) of
        true -> Acc;
        false ->
            Nacc = case ((Idx < 60) andalso (not al_null(al_car(Pu)))) of
                true -> (Acc bor al_wrap((1 bsl (Idx band 63))));
                false -> Acc
            end,
            xa_xao_pu_mask(al_cdr(Pu), (Idx + 1), Nacc)
    end.

%% Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters.
xa_xao_fmt_uniq_exports(Names, Utbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Uhit = case (Utbl =:= nil orelse Utbl =:= []) of
                true -> nil;
                false ->
                    H1 = xa_sb_get(Fname, Utbl),
                    case (H1 =:= nil orelse H1 =:= []) of
                        true -> xa_sb_get(string:lowercase(Fname), Utbl);
                        false -> H1
                    end
            end,
            case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                true -> xa_xao_fmt_uniq_exports(al_cdr(Names), Utbl, Acc);
                false ->
                    Umask = xa_xao_pu_mask(al_car(al_cdr(Uhit)), 0, 0),
                    case (Umask > 0) of
                        true ->
                            Ln = xa_cat5("UNIQ_EXPORT ", xa_xao_esc(string:lowercase(Fname)), " ", al_str(Umask), "\n"),
                            xa_xao_fmt_uniq_exports(al_cdr(Names), Utbl, al_cons(Ln, Acc));
                        false -> xa_xao_fmt_uniq_exports(al_cdr(Names), Utbl, Acc)
                    end
            end
    end.

%% Insertion-sort helper placing a `(key . val)` pair in lexicographical key order.
% -spec xa_xao_ins_pair_loop({string(), V}, xa_comp_str_alist(V), xa_comp_str_alist(V)) -> xa_comp_str_alist(V).
xa_xao_ins_pair_loop(P, Xs, Revpfx) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (xa_str_cmp(al_car(P), al_car(al_car(Xs))) =< 0)) of
        true -> xa_rev_prepend(Revpfx, al_cons(P, Xs));
        false -> xa_xao_ins_pair_loop(P, al_cdr(Xs), al_cons(al_car(Xs), Revpfx))
    end.

%% Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible.
% -spec xa_xao_sort_pairs(xa_comp_str_alist(V), xa_comp_str_alist(V)) -> xa_comp_str_alist(V).
xa_xao_sort_pairs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_xao_sort_pairs(al_cdr(Xs), xa_xao_ins_pair_loop(al_car(Xs), Acc, nil))
    end.

%% Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map.
xa_xao_collect_checked_uniq(Ks, Globs, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case ((al_len(K) >= 6) andalso (al_sub(K, 0, 5) =:= " ?xu ")) of
                true ->
                    Vhit = xa_sb_get(K, Globs),
                    Umask = case (Vhit =:= nil orelse Vhit =:= []) of
                        true -> 0;
                        false -> al_cdr(Vhit)
                    end,
                    case (is_number(Umask) andalso (Umask > 0)) of
                        true ->
                            xa_xao_collect_checked_uniq(
                                al_cdr(Ks),
                                Globs,
                                al_cons(al_cons(al_sub(K, 5, al_len(K)), Umask), Acc)
                            );
                        false -> xa_xao_collect_checked_uniq(al_cdr(Ks), Globs, Acc)
                    end;
                false -> xa_xao_collect_checked_uniq(al_cdr(Ks), Globs, Acc)
            end
    end.

%% Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines.
xa_xao_emit_uniq_checked(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pairs),
            Ln = xa_cat5("UNIQ_CHECKED ", xa_xao_esc(al_car(P)), " ", al_str(al_cdr(P)), "\n"),
            xa_xao_emit_uniq_checked(al_cdr(Pairs), al_cons(Ln, Acc))
    end.

%% Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs.
xa_xao_fmt_uniq_checked(Mod, Acc) ->
    Globs = xa_cmod_xcmglobs(Mod),
    case (Globs =:= nil orelse Globs =:= []) of
        true -> Acc;
        false ->
            Pairs = xa_xao_collect_checked_uniq(maps:keys(Globs), Globs, nil),
            case (Pairs =:= nil orelse Pairs =:= []) of
                true -> Acc;
                false -> xa_xao_emit_uniq_checked(xa_xao_sort_pairs(Pairs, nil), Acc)
            end
    end.

%% Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask.
xa_xao_fmt_cap_exports(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Low = string:lowercase(Fname),
            Globs = xa_cmod_xcmglobs(Mod),
            Xhit = case (Globs =:= nil orelse Globs =:= []) of
                true -> nil;
                false -> xa_sb_get((" ?xf " ++ Low), Globs)
            end,
            Xmask = case (Xhit =:= nil orelse Xhit =:= []) of
                true -> 0;
                false -> al_cdr(Xhit)
            end,
            Fchit = xa_sb_get(Fname, xa_cmod_fncaps(Mod)),
            Dcaps = case ((Fchit =:= nil orelse Fchit =:= []) orelse al_null(al_cdr(Fchit))) of
                true -> nil;
                false -> al_car(al_cdr(Fchit))
            end,
            Cmask = (Xmask bor xa_caps_to_mask(Dcaps)),
            case (Cmask > 0) of
                true ->
                    Ln = xa_cat5("CAP_EXPORT ", xa_xao_esc(Low), " ", al_str(Cmask), "\n"),
                    xa_xao_fmt_cap_exports(al_cdr(Names), Mod, al_cons(Ln, Acc));
                false -> xa_xao_fmt_cap_exports(al_cdr(Names), Mod, Acc)
            end
    end.

%% Collect `?xc <name>` cross-module capability masks checked against external callees.
xa_xao_collect_checked_caps(Ks, Globs, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case ((al_len(K) >= 6) andalso (al_sub(K, 0, 5) =:= " ?xc ")) of
                true ->
                    Vhit = xa_sb_get(K, Globs),
                    Cmask = case (Vhit =:= nil orelse Vhit =:= []) of
                        true -> 0;
                        false -> al_cdr(Vhit)
                    end,
                    case (is_number(Cmask) andalso (Cmask > 0)) of
                        true ->
                            xa_xao_collect_checked_caps(
                                al_cdr(Ks),
                                Globs,
                                al_cons(al_cons(al_sub(K, 5, al_len(K)), Cmask), Acc)
                            );
                        false -> xa_xao_collect_checked_caps(al_cdr(Ks), Globs, Acc)
                    end;
                false -> xa_xao_collect_checked_caps(al_cdr(Ks), Globs, Acc)
            end
    end.

%% Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines.
xa_xao_emit_cap_checked(Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pairs),
            Ln = xa_cat5("CAP_CHECKED ", xa_xao_esc(al_car(P)), " ", al_str(al_cdr(P)), "\n"),
            xa_xao_emit_cap_checked(al_cdr(Pairs), al_cons(Ln, Acc))
    end.

%% Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees.
xa_xao_fmt_cap_checked(Mod, Acc) ->
    Globs = xa_cmod_xcmglobs(Mod),
    case (Globs =:= nil orelse Globs =:= []) of
        true -> Acc;
        false ->
            Pairs = xa_xao_collect_checked_caps(maps:keys(Globs), Globs, nil),
            case (Pairs =:= nil orelse Pairs =:= []) of
                true -> Acc;
                false -> xa_xao_emit_cap_checked(xa_xao_sort_pairs(Pairs, nil), Acc)
            end
    end.

%% Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals.
xa_xao_fmt_glob_flag(Mod, Key, Line, Acc) ->
    Globs = xa_cmod_xcmglobs(Mod),
    Hit = case (Globs =:= nil orelse Globs =:= []) of
        true -> nil;
        false -> xa_sb_get(Key, Globs)
    end,
    case ((not (Hit =:= nil orelse Hit =:= [])) andalso (al_cdr(Hit) =:= 1)) of
        true -> al_cons(Line, Acc);
        false -> Acc
    end.

%% Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`.
xa_xao_format(Objid, Initsym, Tres, Gres, Mres, Cres, Expnames, Mod, UserTextEnd) ->
    A0 = [xa_cat3("XAO1 ", Objid, "\n")],
    A1 = al_cons(xa_cat3("INIT ", Initsym, "\n"), A0),
    A2 = al_cons(xa_cat3("TEXT_LEN ", al_str(al_car(Tres)), "\n"), A1),
    A3 = al_cons(xa_cat3("TEXT_HEX ", al_nth(1, Tres), "\n"), A2),
    A4 = xa_xao_fmt_defs("TEXT_DEF", al_nth(2, Tres), A3),
    A5 = xa_xao_fmt_rels("TEXT_REL32", al_nth(3, Tres), A4),
    A6 = al_cons(xa_cat3("GDATA_LEN ", al_str(al_car(Gres)), "\n"), A5),
    A7 = al_cons(xa_cat3("GDATA_HEX ", al_nth(1, Gres), "\n"), A6),
    A8 = xa_xao_fmt_defs("GDATA_DEF", al_nth(2, Gres), A7),
    A8b = al_cons(xa_cat3("MDATA_LEN ", al_str(al_car(Mres)), "\n"), A8),
    A8c = al_cons(xa_cat3("MDATA_HEX ", al_nth(1, Mres), "\n"), A8b),
    A8d = xa_xao_fmt_defs("MDATA_DEF", al_nth(2, Mres), A8c),
    A9 = al_cons(xa_cat3("CDATA_LEN ", al_str(al_car(Cres)), "\n"), A8d),
    A10 = al_cons(xa_cat3("CDATA_HEX ", al_nth(1, Cres), "\n"), A9),
    A11 = xa_xao_fmt_defs("CDATA_DEF", al_nth(2, Cres), A10),
    A12 = xa_xao_fmt_rels("CDATA_REL64", al_nth(3, Cres), A11),
    A13 = xa_xao_fmt_exports(Expnames, Mod, A12),
    A13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(Mod), Mod, A13),
    A13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(Mod), Mod, A13b),
    A13d = xa_xao_fmt_user_text_end(UserTextEnd, A13c),
    Pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(Mod), xa_cmod_xcmlocals(Mod), nil),
    _Th1 = A13d,
    _Th2 = xa_xao_fmt_uniq_exports(Pubs, xa_cmod_utbl(Mod), _Th1),
    _Th3 = xa_xao_fmt_uniq_checked(Mod, _Th2),
    _Th4 = xa_xao_fmt_cap_exports(Pubs, Mod, _Th3),
    _Th5 = xa_xao_fmt_cap_checked(Mod, _Th4),
    _Th6 = xa_xao_fmt_glob_flag(Mod, " ?xe ", "EFF_ESCAPE 1\n", _Th5),
    _Th7 = xa_xao_fmt_glob_flag(Mod, " ?xi ", "PURE_IND_CALL 1\n", _Th6),
    _Th8 = al_cons("END\n", _Th7),
    xa_join_rev(_Th8).

%% Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks.
xa_xao_seed_externs(Extlist, Mod) ->
    case (Extlist =:= nil orelse Extlist =:= []) of
        true -> Mod;
        false ->
            Ent = al_car(Extlist),
            Sym = al_car(Ent),
            Raw = al_cdr(Ent),
            Ar = case (is_list(Raw) andalso Raw =/= []) of
                true -> al_car(Raw);
                false -> Raw
            end,
            Rest = case (is_list(Raw) andalso Raw =/= []) of
                true -> al_cdr(Raw);
                false -> 0
            end,
            Umask = case (is_list(Rest) andalso Rest =/= []) of
                true -> al_car(Rest);
                false -> Rest
            end,
            Cmask0 = case (is_list(Rest) andalso Rest =/= []) of
                true -> al_cdr(Rest);
                false -> 0
            end,
            Cmask = case is_number(Cmask0) of
                true -> Cmask0;
                false -> 0
            end,
            Nm = xa_xao_ext_name(Sym),
            case (Ar =:= -2) of
                true -> error(("Pure error: extern mutable globals are not supported: " ++ Nm));
                false ->
                    Rec = [0, Ar, nil, nil],
                    Nfuns = xa_sb_put(Nm, Rec, xa_cmod_xcmfuns(Mod)),
                    Nglobs0 = case ((Ar > 0) andalso is_number(Umask) andalso (Umask > 0)) of
                        true -> xa_sb_put((" ?xu " ++ Nm), Umask, xa_cmod_xcmglobs(Mod));
                        false -> xa_cmod_xcmglobs(Mod)
                    end,
                    Nglobs = xa_sb_put((" ?xc " ++ Nm), Cmask, Nglobs0),
                    Mod2 = xa_cmod_upd(Mod, ':funs', Nfuns, ':globs', Nglobs),
                    xa_xao_seed_externs(al_cdr(Extlist), Mod2)
            end
    end.

%% Normalize an external symbol or string name to lowercase for XAO extern table lookup.
xa_xao_ext_name(Sym) ->
    case is_atom(Sym) of
        true -> string:lowercase(al_str(Sym));
        false -> string:lowercase(Sym)
    end.

%% Emit stdlib runtime-bridge hooks into an XAO unit when forced or when the unit defines `xa-std-parse-lisp`.
xa_xao_opt_hooks(Mod, Force) ->
    case al_truthy(Force) of
        true -> xa_emit_stdlib_hooks_in(Mod);
        false ->
            Hit = xa_sb_get("xa-std-parse-lisp", xa_cmod_xcmfuns(Mod)),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> Mod;
                false -> case (al_car(al_cdr(Hit)) > 0) of
                    true -> xa_emit_stdlib_hooks_in(Mod);
                    false -> Mod
                end
            end
    end.

%% Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads.
xa_zero_bytes_loop(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> case (N >= 8) of
            true -> xa_zero_bytes_loop(al_wrap((N - 8)), al_cons(bytes_u64(0), Acc));
            false -> case (N >= 4) of
                true -> xa_zero_bytes_loop(al_wrap((N - 4)), al_cons(bytes_u32(0), Acc));
                false -> xa_zero_bytes_loop(al_wrap((N - 1)), al_cons(bytes_byte(0), Acc))
            end
        end
    end.

%% Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks.
xa_pk_bytes_loop(Val, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> Acc;
        false -> case (Cnt >= 4) of
            true -> xa_pk_bytes_loop((Val bsr 32), al_wrap((Cnt - 4)), al_cons(bytes_u32((Val band 4294967295)), Acc));
            false -> xa_pk_bytes_loop((Val bsr 8), al_wrap((Cnt - 1)), al_cons(bytes_byte((Val band 255)), Acc))
        end
    end.

%% Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string.
xa_chunks_to_bytes_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            Ch = al_car(Xs),
            case is_list(Ch) of
                true -> xa_chunks_to_bytes_loop(al_cdr(Xs), al_cons(Ch, Acc));
                false -> case (Ch < 0) of
                    true -> xa_chunks_to_bytes_loop(al_cdr(Xs), xa_zero_bytes_loop((0 - Ch), Acc));
                    false -> Cnt = (Ch bsr 56),
                    case (Cnt =:= 4) of
                        true -> xa_chunks_to_bytes_loop(al_cdr(Xs), al_cons(bytes_u32((Ch band 4294967295)), Acc));
                        false -> xa_chunks_to_bytes_loop(al_cdr(Xs), xa_pk_bytes_loop(Ch, Cnt, Acc))
                    end
                end
            end
    end.

%% Entry point materializing an assembler chunk list into a contiguous raw binary string.
xa_chunks_to_bytes(Xs) ->
    xa_chunks_to_bytes_loop(Xs, nil).

%% Decode one ASCII hexadecimal character into its 0..15 nibble value.
xa_xao6_hex_nib(C) ->
    case ((C >= 48) andalso (C =< 57)) of
        true -> al_wrap((C - 48));
        false -> case ((C >= 97) andalso (C =< 102)) of
            true -> al_wrap((C - 87));
            false -> case ((C >= 65) andalso (C =< 70)) of
                true -> al_wrap((C - 55));
                false -> error("Invalid hex digit in XAO7")
            end
        end
    end.

%% Decode the trailing `< 4` bytes of a hex string into raw bytes.
xa_xao6_hex_dec_tail(S, I, End, Acc) ->
    case (I >= End) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            Hi = xa_xao6_hex_nib(al_at(S, I)),
            Lo = xa_xao6_hex_nib(al_at(S, al_wrap((I + 1)))),
            xa_xao6_hex_dec_tail(
                S,
                al_wrap((I + 2)),
                End,
                al_cons(bytes_byte((al_wrap((Hi bsl 4)) bor Lo)), Acc)
            )
    end.

%% Fast-path decode 8 hex characters at a time into little-endian 32-bit binary chunks.
xa_xao6_hex_dec_u32(S, I, Lim, End, Acc) ->
    case (I > Lim) of
        true -> xa_xao6_hex_dec_tail(S, I, End, Acc);
        false ->
            B0 = (al_wrap((xa_xao6_hex_nib(al_at(S, I)) bsl 4)) bor xa_xao6_hex_nib(al_at(S, al_wrap((I + 1))))),
            B1 = (al_wrap((xa_xao6_hex_nib(al_at(S, al_wrap((I + 2)))) bsl 4)) bor xa_xao6_hex_nib(al_at(S, al_wrap((I + 3))))),
            B2 = (al_wrap((xa_xao6_hex_nib(al_at(S, al_wrap((I + 4)))) bsl 4)) bor xa_xao6_hex_nib(al_at(S, al_wrap((I + 5))))),
            B3 = (al_wrap((xa_xao6_hex_nib(al_at(S, al_wrap((I + 6)))) bsl 4)) bor xa_xao6_hex_nib(al_at(S, al_wrap((I + 7))))),
            W = (B0 bor (al_wrap((B1 bsl 8)) bor (al_wrap((B2 bsl 16)) bor al_wrap((B3 bsl 24))))),
            xa_xao6_hex_dec_u32(S, al_wrap((I + 8)), Lim, End, al_cons(bytes_u32(W), Acc))
    end.

%% Decode an even-length hexadecimal string into a raw byte string.
xa_xao6_hex_decode(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> "";
        false -> xa_xao6_hex_dec_u32(S, 0, al_wrap((N - 8)), N, nil)
    end.

%% Lexicographically compare two strings byte-by-byte up to `lim`.
xa_xao6_str_cmp_loop(A, B, I, Lim) ->
    case (I >= Lim) of
        true -> 0;
        false ->
            Ca = al_at(A, I),
            Cb = al_at(B, I),
            case (Ca =:= Cb) of
                true -> xa_xao6_str_cmp_loop(A, B, al_wrap((I + 1)), Lim);
                false -> case (Ca < Cb) of
                    true -> -1;
                    false -> 1
                end
            end
    end.

%% Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting.
xa_xao6_str_lt_(A, B) ->
    La = al_len(A),
    Lb = al_len(B),
    Lim = case (La < Lb) of
        true -> La;
        false -> Lb
    end,
    C = xa_xao6_str_cmp_loop(A, B, 0, Lim),
    case (C =:= 0) of
        true -> (La < Lb);
        false -> (C < 0)
    end.

%% Merge two sorted lists of strings in ascending lexicographical order.
% -spec xa_xao6_merge_str(xa_comp_str_list(), xa_comp_str_list(), xa_comp_str_list()) -> xa_comp_str_list().
xa_xao6_merge_str(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case al_truthy(xa_xao6_str_lt_(al_car(B), al_car(A))) of
                true -> xa_xao6_merge_str(A, al_cdr(B), al_cons(al_car(B), Acc));
                false -> xa_xao6_merge_str(al_cdr(A), B, al_cons(al_car(A), Acc))
            end
        end
    end.

%% Perform one bottom-up natural merge-sort pass over sorted string runs.
% -spec xa_xao6_merge_str_pass(list(xa_comp_str_list()), list(xa_comp_str_list())) -> list(xa_comp_str_list()).
xa_xao6_merge_str_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_xao6_merge_str_pass(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_xao6_merge_str(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Partition a string list into ascending runs for bottom-up natural merge sort.
% -spec xa_xao6_runs_str(xa_comp_str_list(), xa_comp_str_list(), list(xa_comp_str_list())) -> list(xa_comp_str_list()).
xa_xao6_runs_str(Xs, CurRev, Runs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            lists:reverse(case (CurRev =:= nil orelse CurRev =:= []) of
    true -> Runs;
    false -> al_cons(lists:reverse(CurRev), Runs)
end);
        false ->
            X = al_car(Xs),
            case ((CurRev =:= nil orelse CurRev =:= []) orelse
                (not al_truthy(xa_xao6_str_lt_(X, al_car(CurRev))))) of
                true -> xa_xao6_runs_str(al_cdr(Xs), al_cons(X, CurRev), Runs);
                false -> xa_xao6_runs_str(al_cdr(Xs), [X], al_cons(lists:reverse(CurRev), Runs))
            end
    end.

%% Repeatedly merge string runs until a single sorted list remains.
% -spec xa_xao6_msort_str_runs(list(xa_comp_str_list())) -> xa_comp_str_list().
xa_xao6_msort_str_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_xao6_msort_str_runs(xa_xao6_merge_str_pass(Runs, nil))
        end
    end.

%% Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps.
% -spec xa_xao6_sort_str_list(xa_comp_str_list()) -> xa_comp_str_list().
xa_xao6_sort_str_list(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xa_xao6_msort_str_runs(xa_xao6_runs_str(Xs, nil, nil))
    end.

%% Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`.
% -spec xa_xao6_merge_fx(xa_comp_fx_alist(V), xa_comp_fx_alist(V), xa_comp_fx_alist(V)) -> xa_comp_fx_alist(V).
xa_xao6_merge_fx(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xa_rev_prepend(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xa_rev_prepend(Acc, A);
            false -> case (al_car(al_car(B)) < al_car(al_car(A))) of
                true -> xa_xao6_merge_fx(A, al_cdr(B), al_cons(al_car(B), Acc));
                false -> xa_xao6_merge_fx(al_cdr(A), B, al_cons(al_car(A), Acc))
            end
        end
    end.

%% Perform one pairwise merge pass over sorted fixnum-keyed runs.
% -spec xa_xao6_merge_fx_pass(list(xa_comp_fx_alist(V)), list(xa_comp_fx_alist(V))) -> list(xa_comp_fx_alist(V)).
xa_xao6_merge_fx_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Runs)) of
            true -> lists:reverse(al_cons(al_car(Runs), Acc));
            false -> xa_xao6_merge_fx_pass(
                al_cdr(al_cdr(Runs)),
                al_cons(xa_xao6_merge_fx(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc)
            )
        end
    end.

%% Split a fixnum-keyed pair list into ascending runs for natural merge sort.
% -spec xa_xao6_runs_fx(xa_comp_fx_alist(V), xa_comp_fx_alist(V), list(xa_comp_fx_alist(V))) -> list(xa_comp_fx_alist(V)).
xa_xao6_runs_fx(Xs, CurRev, Runs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            lists:reverse(case (CurRev =:= nil orelse CurRev =:= []) of
    true -> Runs;
    false -> al_cons(lists:reverse(CurRev), Runs)
end);
        false ->
            X = al_car(Xs),
            case ((CurRev =:= nil orelse CurRev =:= []) orelse (al_car(X) >= al_car(al_car(CurRev)))) of
                true -> xa_xao6_runs_fx(al_cdr(Xs), al_cons(X, CurRev), Runs);
                false -> xa_xao6_runs_fx(al_cdr(Xs), [X], al_cons(lists:reverse(CurRev), Runs))
            end
    end.

%% Iteratively merge fixnum-keyed runs until one sorted list remains.
% -spec xa_xao6_msort_fx_runs(list(xa_comp_fx_alist(V))) -> xa_comp_fx_alist(V).
xa_xao6_msort_fx_runs(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> xa_xao6_msort_fx_runs(xa_xao6_merge_fx_pass(Runs, nil))
        end
    end.

%% Sort relocation pairs ascending by byte offset via natural merge sort.
% -spec xa_xao6_sort_by_car_fx(xa_comp_fx_alist(V)) -> xa_comp_fx_alist(V).
xa_xao6_sort_by_car_fx(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false -> xa_xao6_msort_fx_runs(xa_xao6_runs_fx(Xs, nil, nil))
    end.

%% Detect whether a `.text` symbol table defines `_start` (identifying the runtime object).
xa_xao6_has_start_def(Defs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Defs)) =:= "_start") of
            true -> true;
            false -> xa_xao6_has_start_def(al_cdr(Defs))
        end
    end.

%% Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`.
xa_xao6_obj_has_local_pfx(ObjId) ->
    N = al_len(ObjId),
    ((N >= 3) andalso
        (not (ObjId =:= "_runtime")) andalso
        (al_at(ObjId, 0) =:= 111) andalso
        (al_at(ObjId, al_wrap((N - 1))) =:= 95)).

%% Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label).
xa_xao6_is_private_sym(Sym, ObjId, HasPfx, IsText) ->
    case case al_truthy(HasPfx) of true -> string_eq_at(Sym, 0, ObjId); false -> nil end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(IsText) of true -> string_eq_at(Sym, 0, "xbody:"); false -> nil end
    end.

%% Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`.
xa_xao6_split_defs_loop(Defs, ObjId, HasPfx, Sec, SecLen, LocMap, Gacc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true ->
            al_cons(case (Gacc =:= nil orelse Gacc =:= []) of
    true -> "";
    false -> bytes_concat(lists:reverse(Gacc))
end, LocMap);
        false ->
            D = al_car(Defs),
            Sym = al_car(D),
            Off = al_cdr(D),
            case ((Off < 0) orelse
                (Off > SecLen) orelse
                (Off >= 536870912) orelse
                (((Sec =:= 1) orelse (Sec =:= 2)) andalso (SecLen =:= 0))) of
                true -> error(("Object " ++ (ObjId ++ (": def " ++ (Sym ++ (" offset " ++ (al_str(Off) ++ " out of range")))))));
                false -> case al_truthy(xa_xao6_is_private_sym(Sym, ObjId, HasPfx, (Sec =:= 0))) of
                    true -> Code = (2147483648 bor (al_wrap((Sec bsl 29)) bor Off)),
                    xa_xao6_split_defs_loop(al_cdr(Defs), ObjId, HasPfx, Sec, SecLen, al_put(LocMap, Sym, Code), Gacc);
                    false -> xa_xao6_split_defs_loop(
                        al_cdr(Defs),
                        ObjId,
                        HasPfx,
                        Sec,
                        SecLen,
                        LocMap,
                        [Sym | [bytes_u32(al_len(Sym)) | al_cons(bytes_u32(Off), Gacc)]]
                    )
                end
            end
    end.

%% Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs.
xa_xao6_split_cdata_defs_loop(Defs, ObjId, HasPfx, Clen, LocMap, XcloMap, Gacc, Xacc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true ->
            [
                case (Gacc =:= nil orelse Gacc =:= []) of
                    true -> "";
                    false -> bytes_concat(lists:reverse(Gacc))
                end,
                case (Xacc =:= nil orelse Xacc =:= []) of
                    true -> "";
                    false -> bytes_concat(lists:reverse(Xacc))
                end,
                LocMap,
                XcloMap
            ];
        false ->
            D = al_car(Defs),
            Sym = al_car(D),
            Off = al_cdr(D),
            case ((Off < 0) orelse (Off > Clen) orelse (Off >= 536870912) orelse (Clen =:= 0)) of
                true -> error(("Object " ++ (ObjId ++ (": CDATA_DEF " ++ (Sym ++ (" offset " ++ (al_str(Off) ++ " out of range")))))));
                false -> case al_truthy(xa_xao6_is_private_sym(Sym, ObjId, HasPfx, nil)) of
                    true -> Code = (2147483648 bor (1610612736 bor Off)),
                    xa_xao6_split_cdata_defs_loop(
                        al_cdr(Defs),
                        ObjId,
                        HasPfx,
                        Clen,
                        al_put(LocMap, Sym, Code),
                        XcloMap,
                        Gacc,
                        Xacc
                    );
                    false -> case ((al_len(Sym) >= 5) andalso al_truthy(string_eq_at(Sym, 0, "xclo:"))) of
                        true -> xa_xao6_split_cdata_defs_loop(
                            al_cdr(Defs),
                            ObjId,
                            HasPfx,
                            Clen,
                            LocMap,
                            al_put(XcloMap, Sym, Off),
                            Gacc,
                            [Sym | [bytes_u32(al_len(Sym)) | al_cons(bytes_u32(Off), Xacc)]]
                        );
                        false -> xa_xao6_split_cdata_defs_loop(
                            al_cdr(Defs),
                            ObjId,
                            HasPfx,
                            Clen,
                            LocMap,
                            XcloMap,
                            [Sym | [bytes_u32(al_len(Sym)) | al_cons(bytes_u32(Off), Gacc)]],
                            Xacc
                        )
                    end
                end
            end
    end.

%% Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3).
xa_xao6_a64_rel_kind(Tag) ->
    case (Tag =:= "TEXT_REL_A64_CALL26") of
        true -> 0;
        false -> case (Tag =:= "TEXT_REL_A64_JUMP26") of
            true -> 1;
            false -> case (Tag =:= "TEXT_REL_A64_ADR21") of
                true -> 2;
                false -> case (Tag =:= "TEXT_REL_A64_ABS64") of
                    true -> 3;
                    false -> error(("Unknown AArch64 reloc tag: " ++ Tag))
                end
            end
        end
    end.

%% Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`.
xa_xao6_pack_a64_trels(Rels, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> lists:reverse(Acc);
        false ->
            R = al_car(Rels),
            Kind = xa_xao6_a64_rel_kind(al_nth(0, R)),
            Off = al_nth(1, R),
            Sym = al_nth(2, R),
            case ((Off >= 0) andalso (Off < 536870912) andalso ((Kind =:= 3) orelse ((Off band 3) =:= 0))) of
                true -> xa_xao6_pack_a64_trels(al_cdr(Rels), al_cons(al_cons((al_wrap((Kind bsl 29)) bor Off), Sym), Acc));
                false -> error(("Malformed AArch64 XAO7 text reloc offset: " ++ al_str(Off)))
            end
    end.

%% Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`.
xa_xao6_intern_rels_loop(Rels, LocMap, Smap, Srev, Cnt, Out) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> [lists:reverse(Out), Smap, Srev, Cnt];
        false ->
            R = al_car(Rels),
            Off = al_car(R),
            Sym = al_cdr(R),
            Lv = maps:get(Sym, LocMap, nil),
            case al_truthy(Lv) of
                true -> xa_xao6_intern_rels_loop(al_cdr(Rels), LocMap, Smap, Srev, Cnt, al_cons(al_cons(Off, Lv), Out));
                false ->
                    Sv = maps:get(Sym, Smap, nil),
                    case al_truthy(Sv) of
                        true -> xa_xao6_intern_rels_loop(al_cdr(Rels), LocMap, Smap, Srev, Cnt, al_cons(al_cons(Off, Sv), Out));
                        false ->
                            xa_xao6_intern_rels_loop(
                                al_cdr(Rels),
                                LocMap,
                                al_put(Smap, Sym, Cnt),
                                al_cons(Sym, Srev),
                                al_wrap((Cnt + 1)),
                                al_cons(al_cons(Off, Cnt), Out)
                            )
                    end
            end
    end.

%% Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records.
xa_xao6_pack_rel_pairs_loop(Rps, Acc) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            P = al_car(Rps),
            xa_xao6_pack_rel_pairs_loop(
                al_cdr(Rps),
                [bytes_u32(al_cdr(P)) | al_cons(bytes_u32(al_car(P)), Acc)]
            )
    end.

%% Sort x86-64 relocations by offset and serialize them into `XAO7` binary format.
xa_xao6_pack_rel_pairs(Rps) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> "";
        false -> xa_xao6_pack_rel_pairs_loop(xa_xao6_sort_by_car_fx(Rps), nil)
    end.

%% Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key.
xa_xao6_tag_off29(Rps, Acc) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Rps),
            xa_xao6_tag_off29(al_cdr(Rps), al_cons(al_cons((al_car(P) band 536870911), P), Acc))
    end.

%% Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations.
xa_xao6_untag_rel_pairs(Tagged, Acc) ->
    case (Tagged =:= nil orelse Tagged =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_xao6_untag_rel_pairs(al_cdr(Tagged), al_cons(al_cdr(al_car(Tagged)), Acc))
    end.

%% Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format.
xa_xao6_pack_rel_pairs_a64(Rps) ->
    case (Rps =:= nil orelse Rps =:= []) of
        true -> "";
        false ->
            xa_xao6_pack_rel_pairs_loop(
                xa_xao6_untag_rel_pairs(xa_xao6_sort_by_car_fx(xa_xao6_tag_off29(Rps, nil)), nil),
                nil
            )
    end.

%% Serialize the deduplicated external relocation symbol table as length-prefixed binary strings.
xa_xao6_pack_syms_loop(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            S = al_car(Syms),
            xa_xao6_pack_syms_loop(al_cdr(Syms), [S | al_cons(bytes_u32(al_len(S)), Acc)])
    end.

%% Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible.
xa_xao6_pack_exports_loop(Names, Mod, LocMap, XcloMap, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            Fn = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fn, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Ar = al_nth(1, Frec),
            Clo = xa_clo_lbl_of(Fid, Fn, Mod),
            Cstr = xa_obj_sym("xen_", Fid, Mod),
            A0 = [Fn | al_cons(bytes_u32(al_len(Fn)), Acc)],
            Xoff = maps:get(Clo, XcloMap, nil),
            A1 = case al_truthy(Xoff) of
                true -> al_cons(bytes_u32(Xoff), A0);
                false -> [Clo | [bytes_u32(al_len(Clo)) | al_cons(bytes_u32(4294967295), A0)]]
            end,
            Lv = maps:get(Cstr, LocMap, nil),
            case (al_truthy(Lv) andalso (((Lv bsr 29) band 3) =:= 3)) of
                true ->
                    Coff = (Lv band 536870911),
                    xa_xao6_pack_exports_loop(
                        al_cdr(Names),
                        Mod,
                        LocMap,
                        XcloMap,
                        [bytes_u32(Ar) | al_cons(bytes_u32(Coff), A1)]
                    );
                false ->
                    xa_xao6_pack_exports_loop(
                        al_cdr(Names),
                        Mod,
                        LocMap,
                        XcloMap,
                        [bytes_u32(Ar) | [Cstr | [bytes_u32(al_len(Cstr)) | al_cons(bytes_u32(4294967295), A1)]]]
                    )
            end
    end.

%% Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records.
% -spec xa_xao6_pack_u64_map_loop(xa_comp_str_list(), xa_comp_u64_map(), xa_comp_str_list()) -> string().
xa_xao6_pack_u64_map_loop(Keys, Mp, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "";
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            K = al_car(Keys),
            xa_xao6_pack_u64_map_loop(
                al_cdr(Keys),
                Mp,
                [bytes_u64(maps:get(K, Mp, nil)) | [K | al_cons(bytes_u32(al_len(K)), Acc)]]
            )
    end.

%% Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections.
% -spec xa_xao6_pack_u64_map(xa_comp_u64_map()) -> string().
xa_xao6_pack_u64_map(Mp) ->
    Keys = maps:keys(Mp),
    case (Keys =:= nil orelse Keys =:= []) of
        true -> "";
        false -> xa_xao6_pack_u64_map_loop(xa_xao6_sort_str_list(Keys), Mp, nil)
    end.

%% Collect exported functions' unique-parameter bitmasks into a map for `XAO7`.
xa_xao6_collect_uexp(Names, Utbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Uhit = case (Utbl =:= nil orelse Utbl =:= []) of
                true -> nil;
                false ->
                    H1 = xa_sb_get(Fname, Utbl),
                    case (H1 =:= nil orelse H1 =:= []) of
                        true -> xa_sb_get(string:lowercase(Fname), Utbl);
                        false -> H1
                    end
            end,
            case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                true -> xa_xao6_collect_uexp(al_cdr(Names), Utbl, Acc);
                false ->
                    Umask = xa_xao_pu_mask(al_car(al_cdr(Uhit)), 0, 0),
                    xa_xao6_collect_uexp(
                        al_cdr(Names),
                        Utbl,
                        case (Umask > 0) of
                            true -> al_put(Acc, string:lowercase(Fname), Umask);
                            false -> Acc
                        end
                    )
            end
    end.

%% Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization.
% -spec xa_xao6_pairs_to_map(xa_comp_str_alist(V), #{string() => V}) -> #{string() => V}.
xa_xao6_pairs_to_map(Pairs, Mp) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Mp;
        false ->
            P = al_car(Pairs),
            xa_xao6_pairs_to_map(al_cdr(Pairs), al_put(Mp, string:lowercase(al_car(P)), al_cdr(P)))
    end.

%% Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`.
xa_xao6_collect_uchk(Mod) ->
    Globs = xa_cmod_xcmglobs(Mod),
    case (Globs =:= nil orelse Globs =:= []) of
        true -> #{};
        false -> xa_xao6_pairs_to_map(xa_xao_collect_checked_uniq(maps:keys(Globs), Globs, nil), #{})
    end.

%% Collect exported functions' required capability bitmasks into a map for `XAO7`.
xa_xao6_collect_cexp(Names, Mod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Low = string:lowercase(Fname),
            Globs = xa_cmod_xcmglobs(Mod),
            Xhit = case (Globs =:= nil orelse Globs =:= []) of
                true -> nil;
                false -> xa_sb_get((" ?xf " ++ Low), Globs)
            end,
            Xmask = case (Xhit =:= nil orelse Xhit =:= []) of
                true -> 0;
                false -> al_cdr(Xhit)
            end,
            Fchit = xa_sb_get(Fname, xa_cmod_fncaps(Mod)),
            Dcaps = case ((Fchit =:= nil orelse Fchit =:= []) orelse al_null(al_cdr(Fchit))) of
                true -> nil;
                false -> al_car(al_cdr(Fchit))
            end,
            Cmask = (Xmask bor xa_caps_to_mask(Dcaps)),
            xa_xao6_collect_cexp(
                al_cdr(Names),
                Mod,
                case (Cmask > 0) of
                    true -> al_put(Acc, Low, Cmask);
                    false -> Acc
                end
            )
    end.

%% Collect caller-checked extern capability bitmasks into a map for `XAO7`.
xa_xao6_collect_cchk(Mod) ->
    Globs = xa_cmod_xcmglobs(Mod),
    case (Globs =:= nil orelse Globs =:= []) of
        true -> #{};
        false -> xa_xao6_pairs_to_map(xa_xao_collect_checked_caps(maps:keys(Globs), Globs, nil), #{})
    end.

%% Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map.
xa_xao6_glob_flag_p(Mod, Key) ->
    Globs = xa_cmod_xcmglobs(Mod),
    Hit = case (Globs =:= nil orelse Globs =:= []) of
        true -> nil;
        false -> xa_sb_get(Key, Globs)
    end,
    ((not (Hit =:= nil orelse Hit =:= [])) andalso (al_cdr(Hit) =:= 1)).

%% Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing.
xa_xao7_build_cdata_map(Defs, Mp) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Mp;
        false ->
            D = al_car(Defs),
            xa_xao7_build_cdata_map(al_cdr(Defs), al_put(Mp, al_car(D), al_cdr(D)))
    end.

%% Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name.
xa_xao7_pack_btbl_field(Sym, Cmap, Clen, Need, Acc) ->
    Off = maps:get(Sym, Cmap, nil),
    case (not (Off =:= nil orelse Off =:= [])) of
        true ->
            case ((Off >= 0) andalso (al_wrap((Off + Need)) =< Clen)) of
                true -> al_cons(bytes_u32(Off), Acc);
                false -> error(("Malformed XAO7 BTBL local .cdata offset: " ++ Sym))
            end;
        false -> [Sym | [bytes_u32(al_len(Sym)) | al_cons(bytes_u32(4294967295), Acc)]]
    end.

%% Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks.
xa_xao7_pack_btbl_funs(Names, Mod, Cmap, Clen, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Fid = al_car(Frec),
            Clbl = xa_clo_lbl_of(Fid, Fname, Mod),
            Elbl = xa_obj_sym("xen_", Fid, Mod),
            _Th1 = Acc,
            _Th2 = xa_xao7_pack_btbl_field(Clbl, Cmap, Clen, 16, _Th1),
            _Th3 = xa_xao7_pack_btbl_field(Elbl, Cmap, Clen, 1, _Th2),
            xa_xao7_pack_btbl_funs(al_cdr(Names), Mod, Cmap, Clen, _Th3)
    end.

%% Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks.
xa_xao7_pack_btbl_lams(Items, Mod, Cmap, Clen, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso
                (al_car(It) =:= 0) andalso
                al_pairp(al_cdr(It)) andalso
                is_list(al_nth(1, It))) of
                true ->
                    Clbl = al_nth(1, It),
                    Fid = xa_parse_lam_btbl_fid(Clbl, xa_cmod_xcmobjpfx(Mod)),
                    case (Fid =:= nil orelse Fid =:= []) of
                        true -> xa_xao7_pack_btbl_lams(al_cdr(Items), Mod, Cmap, Clen, Acc);
                        false ->
                            Elbl = xa_obj_sym("xen_", Fid, Mod),
                            _Th1 = Acc,
                            _Th2 = xa_xao7_pack_btbl_field(Clbl, Cmap, Clen, 16, _Th1),
                            _Th3 = xa_xao7_pack_btbl_field(Elbl, Cmap, Clen, 1, _Th2),
                            xa_xao7_pack_btbl_lams(al_cdr(Items), Mod, Cmap, Clen, _Th3)
                    end;
                false -> xa_xao7_pack_btbl_lams(al_cdr(Items), Mod, Cmap, Clen, Acc)
            end
    end.

%% Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps).
xa_xao7_format(Objid, Initsym, IsRt, Tres, Gres, Mres, Cres, Expnames, Mod, IsA64, UserTextEnd) ->
    Tb = al_nth(1, Tres),
    Tdefs = al_nth(2, Tres),
    Trels0 = al_nth(3, Tres),
    Gb = al_nth(1, Gres),
    Gdefs = al_nth(2, Gres),
    Mb = al_nth(1, Mres),
    Mdefs = al_nth(2, Mres),
    Cb = al_nth(1, Cres),
    Cdefs = al_nth(2, Cres),
    Crels = al_nth(3, Cres),
    Rt = case IsRt of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Objid =:= "_runtime") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Objid =:= "rt") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Objid =:= "runtime") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xa_xao6_has_start_def(Tdefs)
                            end
                    end
            end
    end,
    HasPfx = case (not al_truthy(Rt)) of true -> xa_xao6_obj_has_local_pfx(Objid); false -> nil end,
    TdPr = xa_xao6_split_defs_loop(Tdefs, Objid, HasPfx, 0, al_len(Tb), #{}, nil),
    GdPr = xa_xao6_split_defs_loop(Gdefs, Objid, HasPfx, 1, al_len(Gb), al_cdr(TdPr), nil),
    MdPr = xa_xao6_split_defs_loop(Mdefs, Objid, HasPfx, 2, al_len(Mb), al_cdr(GdPr), nil),
    CdRes = xa_xao6_split_cdata_defs_loop(Cdefs, Objid, HasPfx, al_len(Cb), al_cdr(MdPr), #{}, nil, nil),
    Lm4 = al_nth(2, CdRes),
    XcloMap = al_nth(3, CdRes),
    Trels = case al_truthy(IsA64) of
        true -> xa_xao6_pack_a64_trels(Trels0, nil);
        false -> Trels0
    end,
    Ir1 = xa_xao6_intern_rels_loop(Trels, Lm4, #{}, nil, 0, nil),
    Ir2 = xa_xao6_intern_rels_loop(Crels, Lm4, al_nth(1, Ir1), al_nth(2, Ir1), al_nth(3, Ir1), nil),
    TrBin = case al_truthy(IsA64) of
        true -> xa_xao6_pack_rel_pairs_a64(al_nth(0, Ir1));
        false -> xa_xao6_pack_rel_pairs(al_nth(0, Ir1))
    end,
    CrBin = xa_xao6_pack_rel_pairs(al_nth(0, Ir2)),
    Srev2 = al_nth(2, Ir2),
    RsBin = case (Srev2 =:= nil orelse Srev2 =:= []) of
        true -> "";
        false -> xa_xao6_pack_syms_loop(lists:reverse(Srev2), nil)
    end,
    ExBin = case (Expnames =:= nil orelse Expnames =:= []) of
        true -> "";
        false -> xa_xao6_pack_exports_loop(Expnames, Mod, Lm4, XcloMap, nil)
    end,
    Cmap = xa_xao7_build_cdata_map(Cdefs, #{}),
    BtAcc0 = xa_xao7_pack_btbl_funs(xa_cmod_xcmfunord(Mod), Mod, Cmap, al_len(Cb), nil),
    BtAcc1 = xa_xao7_pack_btbl_lams(xa_cmod_xcmdata(Mod), Mod, Cmap, al_len(Cb), BtAcc0),
    BtBin = case (BtAcc1 =:= nil orelse BtAcc1 =:= []) of
        true -> "";
        false -> bytes_concat(lists:reverse(BtAcc1))
    end,
    UteU32 = case (UserTextEnd =:= nil orelse UserTextEnd =:= []) of
        true -> 4294967295;
        false -> UserTextEnd
    end,
    TdBin = al_car(TdPr),
    GdBin = al_car(GdPr),
    MdBin = al_car(MdPr),
    CdBin = al_nth(0, CdRes),
    XcBin = al_nth(1, CdRes),
    Pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(Mod), xa_cmod_xcmlocals(Mod), nil),
    UeBin = xa_xao6_pack_u64_map(xa_xao6_collect_uexp(Pubs, xa_cmod_utbl(Mod), #{})),
    UcBin = xa_xao6_pack_u64_map(xa_xao6_collect_uchk(Mod)),
    CeBin = xa_xao6_pack_u64_map(xa_xao6_collect_cexp(Pubs, Mod, #{})),
    CcBin = xa_xao6_pack_u64_map(xa_xao6_collect_cchk(Mod)),
    EffEsc = xa_xao6_glob_flag_p(Mod, " ?xe "),
    PureInd = xa_xao6_glob_flag_p(Mod, " ?xi "),
    InitS = case al_truthy(Initsym) of
        true -> Initsym;
        false -> ""
    end,
    Flags = (case al_truthy(Rt) of
    true -> 1;
    false -> 0
end bor (case al_truthy(Initsym) of
    true -> 2;
    false -> 0
end bor (case al_truthy(EffEsc) of
    true -> 4;
    false -> 0
end bor (case al_truthy(PureInd) of
    true -> 8;
    false -> 0
end bor case al_truthy(IsA64) of
    true -> 16;
    false -> 0
end)))),
    bytes_concat(
        [
            "XAO7",
            bytes_u32(Flags),
            bytes_u32(al_len(Objid)),
            bytes_u32(al_len(InitS)),
            bytes_u32(al_len(Tb)),
            bytes_u32(al_len(Gb)),
            bytes_u32(al_len(Mb)),
            bytes_u32(al_len(Cb)),
            bytes_u32(al_len(TdBin)),
            bytes_u32(al_len(GdBin)),
            bytes_u32(al_len(MdBin)),
            bytes_u32(al_len(CdBin)),
            bytes_u32(al_len(TrBin)),
            bytes_u32(al_len(CrBin)),
            bytes_u32(al_len(RsBin)),
            bytes_u32(al_len(ExBin)),
            bytes_u32(al_len(XcBin)),
            bytes_u32(al_len(UeBin)),
            bytes_u32(al_len(UcBin)),
            bytes_u32(al_len(CeBin)),
            bytes_u32(al_len(CcBin)),
            bytes_u32(al_len(BtBin)),
            bytes_u32(UteU32),
            Objid,
            InitS,
            Tb,
            Gb,
            Mb,
            Cb,
            TdBin,
            GdBin,
            MdBin,
            CdBin,
            TrBin,
            CrBin,
            RsBin,
            ExBin,
            XcBin,
            UeBin,
            UcBin,
            CeBin,
            CcBin,
            BtBin
        ]
    ).

%% Compile one x86-64 incremental module with externs and cross-module interface items into either `XAO1` text or `XAO7` binary.
% !caps: (!jit !io !try)
xa_compile_xao_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, Xao7P) ->
    Ifm = xa_xif_pick_item_metas(Ifitems, nil),
    Mforms = xa_expand_program_if(Forms0, Ifm),
    _Pchk = xa_check_pure_syntax(Mforms),
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    Mod0a = xa_cmod_new(),
    Mod0b = case (al_truthy(NoTc) orelse al_truthy(StrictTc)) of
        true -> xa_cmod_upd(Mod0a, ':o2', [nil, nil, nil, xa_cflags_with_tc(nil, NoTc, StrictTc)]);
        false -> Mod0a
    end,
    Mod0 = xa_cmod_upd(Mod0b, ':objpfx', Objid),
    Mod0e = xa_xao_seed_externs(Extalist, Mod0),
    Mod1a = xa_xif_scan_unit(Mforms, Objid, Ifitems, Ifm, Mod0e),
    Mod1 = case (not al_null(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(Mod1a)))) of
        true -> Mod1a;
        false -> xa_xao_seed_externs([al_cons("xa-std-proper-list-p", 1)], Mod1a)
    end,
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(Mod1, nil)),
    Mod1s0 = xa_shake_mod(Mod1u, nil),
    Mod1s = case (xa_cmod_xcmfunord(Mod1s0) =:= xa_cmod_xcmfunord(Mod1u)) of
        true -> Mod1s0;
        false -> xa_check_fn_caps_mod(Mod1s0, nil)
    end,
    Mod1f = xa_infer_fixparams(Mod1s),
    Mod1ty = xa_infer_types_mod(Mod1f),
    Inltbl = xa_build_inline_tbl_mod(Mod1ty, nil),
    Mod1b = xa_cmod_upd(Mod1ty, ':inline', Inltbl),
    Mod2 = xa_compile_defuns_loop(xa_cmod_xcmfunord(Mod1b), Mod1b),
    Mod3 = xa_compile_lambdas_loop(Mod2),
    BtEndLbl = (Objid ++ "xbt_end"),
    Mod3b = xa_emit(Mod3, label(BtEndLbl)),
    Mod4 = xa_xao_opt_hooks(Mod3b, Forcehooks),
    Initlbl = ("xa_init_" ++ Objid),
    Mod5 = xa_compile_init_program_as(Initlbl, Mod4),
    Optcode = xa_peephole_for_mod(lists:reverse(xa_cmod_xcmcode(Mod5)), Mod5),
    Tres0 = case al_truthy(Xao7P) of
        true -> xa_xao_enc_text_bin(Optcode);
        false -> xa_xao_enc_text(Optcode)
    end,
    UtePr = xa_xao_extract_user_text_end(al_nth(2, Tres0), BtEndLbl, nil),
    UserTextEnd = al_car(UtePr),
    Tres = [al_nth(0, Tres0), al_nth(1, Tres0), al_cdr(UtePr), al_nth(3, Tres0)],
    G2 = xa_emit_data_bigslots(lists:reverse(xa_cmod_xcmbigord(Mod5)), Mod5, nil),
    G3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Mod5)), Mod5, G2),
    G4 = xa_emit_data_symslots(lists:reverse(xa_cmod_xcmsymord(Mod5)), Mod5, G3),
    Gres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_data_bin(lists:reverse(G4));
        false -> xa_xao_enc_data(lists:reverse(G4))
    end,
    M1 = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod5)), Mod5, nil),
    Mres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_data_bin(lists:reverse(M1));
        false -> xa_xao_enc_data(lists:reverse(M1))
    end,
    C1 = xa_emit_data_symstrs(lists:reverse(xa_cmod_xcmsymord(Mod5)), Mod5, nil),
    C2 = xa_emit_data_bigstrs(lists:reverse(xa_cmod_xcmbigord(Mod5)), Mod5, C1),
    C3 = xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Mod5)), Mod5, C2),
    C4 = xa_rev_prepend(lists:reverse(xa_cmod_xcmdata(Mod5)), C3),
    C5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(Mod5), Mod5, C4),
    Cres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_data_bin(lists:reverse(C5));
        false -> xa_xao_enc_data(lists:reverse(C5))
    end,
    Expnames = xa_export_names_for(Mod5),
    case al_truthy(Xao7P) of
        true -> xa_xao7_format(Objid, Initlbl, nil, Tres, Gres, Mres, Cres, Expnames, Mod5, nil, UserTextEnd);
        false -> xa_xao_format(Objid, Initlbl, Tres, Gres, Mres, Cres, Expnames, Mod5, UserTextEnd)
    end.

%% Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix.
xa_xao_std_conflict(Std, Defs) ->
    case (Std =:= nil orelse Std =:= []) of
        true -> nil;
        false ->
            F = al_car(Std),
            case ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F)) andalso is_atom(al_nth(1, F))) of
                true ->
                    Nm = string:lowercase(al_str(al_nth(1, F))),
                    case (al_truthy(xa_prep_std_name_p(Nm)) andalso al_truthy(xa_sb_has_p(Nm, Defs))) of
                        true -> Nm;
                        false -> xa_xao_std_conflict(al_cdr(Std), Defs)
                    end;
                false -> xa_xao_std_conflict(al_cdr(Std), Defs)
            end
    end.

%% Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
%% self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
xa_xao_chk_reserved_defs(Forms) ->
    case al_null(xa_xao_has_xa_def_p(Forms)) of
        true -> true;
        false ->
            Defs = xa_prep_user_std_defs(Forms, nil),
            Std = xa_std_embedded_forms(),
            Pdef = xa_prep_first_private_def(Forms, xa_prep_std_private_names(Std, nil)),
            Conflict = case (Defs =:= nil orelse Defs =:= []) of
                true -> nil;
                false -> xa_xao_std_conflict(Std, Defs)
            end,
            case al_truthy(Pdef) of
                true -> error(("Reserved internal name: " ++ Pdef));
                false -> case (al_truthy(Conflict) andalso al_truthy(xa_prep_std_missing(Std, Defs))) of
                    true -> error(("Reserved internal name: " ++ Conflict));
                    false -> true
                end
            end
    end.

%% Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`?
xa_xao_has_xa_def_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            F = al_car(Forms),
            Nm = case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F)) andalso
                al_truthy(xa_prep_def_head_p(string:lowercase(al_str(al_car(F)))))) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            Ns = case (Nm =:= nil orelse Nm =:= []) of
                true -> "";
                false -> string:lowercase(al_str(Nm))
            end,
            case ((al_len(Ns) >= 3) andalso (al_sub(Ns, 0, 3) =:= "xa-")) of
                true -> true;
                false -> xa_xao_has_xa_def_p(al_cdr(Forms))
            end
    end.

%% Compile one x86-64 module into text-format `XAO1` object representation.
% !caps: (!jit !io !try)
xa_compile_xao_core(Forms0, Objid, Extalist, Forcehooks, Ifitems) ->
    xa_compile_xao_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, nil).

%% Compile one x86-64 module into compact binary `XAO7` object representation.
% !caps: (!jit !io !try)
xa_compile_xao7_core(Forms0, Objid, Extalist, Forcehooks, Ifitems) ->
    xa_compile_xao_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, true).

%% Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO1` text object.
xa_compile_rt_xao() ->
    Rtcode = lists:reverse(xa_rt_emit_all_code_onto(nil)),
    Rtdata = lists:reverse(xa_rt_emit_all_data_onto(nil)),
    Tres = xa_xao_enc_text(Rtcode),
    Gres = [0, "", nil, nil],
    Mres = [0, "", nil, nil],
    Cres = xa_xao_enc_data(Rtdata),
    xa_xao_format("_runtime", "NONE", Tres, Gres, Mres, Cres, nil, xa_cmod_new(), 0).

%% Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO7` binary object.
xa_compile_rt_xao7() ->
    Rtcode = lists:reverse(xa_rt_emit_all_code_onto(nil)),
    Rtdata = lists:reverse(xa_rt_emit_all_data_onto(nil)),
    Tres = xa_xao_enc_text_bin(Rtcode),
    Gres = [0, "", nil, nil],
    Mres = [0, "", nil, nil],
    Cres = xa_xao_enc_data_bin(Rtdata),
    xa_xao7_format("_runtime", nil, true, Tres, Gres, Mres, Cres, nil, xa_cmod_new(), nil, 0).

%% Compile the embedded standard library into a linkable `std_` `XAO1` text object with stdlib hooks enabled.
% !caps: (!jit !io !try)
xa_compile_stdlib_xao() ->
    xa_compile_xao_core(xa_std_embedded_forms(), "std_", nil, true, nil).

%% Compile the embedded standard library into a linkable `std_` `XAO7` binary object with stdlib hooks enabled.
% !caps: (!jit !io !try)
xa_compile_stdlib_xao7() ->
    xa_compile_xao7_core(xa_std_embedded_forms(), "std_", nil, true, nil).

%% Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair.
xa_xao_chk_extalist(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> error("Malformed XAO externs list");
            false -> E = al_car(Xs),
            case (not (is_list(E) andalso E =/= [])) of
                true -> error("Malformed XAO externs entry");
                false ->
                    K = al_car(E),
                    V = al_cdr(E),
                    Kok = ((is_atom(K) andalso (not (K =:= nil orelse K =:= []))) orelse is_list(K)),
                    Vok = case is_number(V) of
                        true -> true;
                        false -> case ((is_list(V) andalso V =/= []) andalso is_number(al_car(V))) of
                            true -> R = al_cdr(V),
                            (is_number(R) orelse
                                ((is_list(R) andalso R =/= []) andalso is_number(al_car(R)) andalso is_number(al_cdr(R))));
                            false -> nil
                        end
                    end,
                    case (al_truthy(Kok) andalso al_truthy(Vok)) of
                        true -> xa_xao_chk_extalist(al_cdr(Xs));
                        false -> error("Malformed XAO externs entry")
                    end
            end
        end
    end.

%% Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple.
xa_xao_chk_ifitems(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> error("Malformed XAO interface items");
            false -> It = al_car(Xs),
            case al_truthy(xa_xif_item_kind_p(It, "xif-meta")) of
                true -> case (al_pairp(al_cdr(It)) andalso
                    al_null(al_cdr(al_cdr(It))) andalso
                    al_truthy(begin
                        M = al_nth(1, It),
                        case (is_list(M) andalso M =/= []) of
                            true ->
                                case is_atom(al_car(M)) of
                                    true ->
                                        begin
                                            Mh = string:lowercase(al_str(al_car(M))),
                                            case (Mh =:= "__xa_struct_meta") of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    case (Mh =:= "__xa_data_meta") of
                                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                        _ ->
                                                            case (Mh =:= "__xa_type_meta") of true -> xa_ta_valid_meta_p(M); false -> nil end
                                                    end
                                            end
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end)) of
                    true -> xa_xao_chk_ifitems(al_cdr(Xs));
                    false -> error("Malformed XAO interface meta item")
                end;
                false -> case al_truthy(xa_xif_item_kind_p(It, "xif-sig")) of
                    true -> case (al_pairp(al_cdr(It)) andalso
                        al_pairp(al_cdr(al_cdr(It))) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(It)))) andalso
                        al_null(al_cdr(al_cdr(al_cdr(al_cdr(It))))) andalso
                        is_list(al_nth(1, It)) andalso
                        is_number(al_nth(2, It)) andalso
                        al_truthy(begin
                            St = al_nth(3, It),
                            case (is_list(St) andalso St =/= []) of
                                true ->
                                    case is_atom(al_car(St)) of
                                        true ->
                                            case al_truthy(begin
                                                Sh = string:lowercase(al_str(al_car(St))),
                                                ((Sh =:= "def") orelse (Sh =:= "defun"))
                                            end) of
                                                true ->
                                                    case al_pairp(al_cdr(St)) of
                                                        true ->
                                                            case al_pairp(al_cdr(al_cdr(St))) of
                                                                true ->
                                                                    begin
                                                                        Hdn = xa_def_hdr_name(al_nth(1, St)),
                                                                        (is_atom(Hdn) andalso (string:lowercase(al_str(Hdn)) =:= string:lowercase(al_nth(1, It))))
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
                        end)) of
                        true -> xa_xao_chk_ifitems(al_cdr(Xs));
                        false -> error("Malformed XAO interface sig item")
                    end;
                    false -> case al_truthy(xa_xif_item_kind_p(It, "xif-ustd")) of
                        true -> case (al_pairp(al_cdr(It)) andalso
                            al_null(al_cdr(al_cdr(It))) andalso
                            is_list(al_nth(1, It)) andalso
                            (al_len(al_nth(1, It)) > 0)) of
                            true -> xa_xao_chk_ifitems(al_cdr(Xs));
                            false -> error("Malformed XAO interface ustd item")
                        end;
                        false -> error("Unknown XAO interface item")
                    end
                end
            end
        end
    end.

%% Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items.
xa_xao_unpack_extforms(Extforms) ->
    case (Extforms =:= nil orelse Extforms =:= []) of
        true -> [nil];
        false -> case (not (is_list(Extforms) andalso Extforms =/= [])) of
            true -> error("Malformed XAO extforms");
            false -> case al_null(al_cdr(Extforms)) of
                true -> _Ok = xa_xao_chk_extalist(al_car(Extforms)),
                [al_car(Extforms)];
                false -> case (al_pairp(al_cdr(Extforms)) andalso al_null(al_cdr(al_cdr(Extforms)))) of
                    true -> _Ok1 = xa_xao_chk_extalist(al_car(Extforms)),
                    _Ok2 = xa_xao_chk_ifitems(al_car(al_cdr(Extforms))),
                    al_cons(al_car(Extforms), al_car(al_cdr(Extforms)));
                    false -> error("Malformed XAO extforms: unexpected trailing forms")
                end
            end
        end
    end.

%% Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO1` text object.
% !caps: (!jit !io !try)
xa_compile_xao(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao_core(Forms, Objid, al_car(U), nil, al_cdr(U)).

%% Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO7` binary object.
% !caps: (!jit !io !try)
xa_compile_xao7(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao7_core(Forms, Objid, al_car(U), nil, al_cdr(U)).

%% Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines.
xa_xao_fmt_rels_a64(Rels, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> Acc;
        false ->
            R = al_car(Rels),
            Ln = xa_cat5(al_nth(0, R), " ", al_str(al_nth(1, R)), " ", (xa_xao_esc(al_nth(2, R)) ++ "\n")),
            xa_xao_fmt_rels_a64(al_cdr(Rels), al_cons(Ln, Acc))
    end.

%% Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format.
xa_xao_format_a64(Objid, Initsym, Tres, Gres, Mres, Cres, Expnames, Mod, UserTextEnd) ->
    A0 = [xa_cat3("XAO1 ", Objid, "\n")],
    A0a = al_cons("ARCH aarch64\n", A0),
    A1 = al_cons(xa_cat3("INIT ", Initsym, "\n"), A0a),
    A2 = al_cons(xa_cat3("TEXT_LEN ", al_str(al_car(Tres)), "\n"), A1),
    A3 = al_cons(xa_cat3("TEXT_HEX ", al_nth(1, Tres), "\n"), A2),
    A4 = xa_xao_fmt_defs("TEXT_DEF", al_nth(2, Tres), A3),
    A5 = xa_xao_fmt_rels_a64(al_nth(3, Tres), A4),
    A6 = al_cons(xa_cat3("GDATA_LEN ", al_str(al_car(Gres)), "\n"), A5),
    A7 = al_cons(xa_cat3("GDATA_HEX ", al_nth(1, Gres), "\n"), A6),
    A8 = xa_xao_fmt_defs("GDATA_DEF", al_nth(2, Gres), A7),
    A8b = al_cons(xa_cat3("MDATA_LEN ", al_str(al_car(Mres)), "\n"), A8),
    A8c = al_cons(xa_cat3("MDATA_HEX ", al_nth(1, Mres), "\n"), A8b),
    A8d = xa_xao_fmt_defs("MDATA_DEF", al_nth(2, Mres), A8c),
    A9 = al_cons(xa_cat3("CDATA_LEN ", al_str(al_car(Cres)), "\n"), A8d),
    A10 = al_cons(xa_cat3("CDATA_HEX ", al_nth(1, Cres), "\n"), A9),
    A11 = xa_xao_fmt_defs("CDATA_DEF", al_nth(2, Cres), A10),
    A12 = xa_xao_fmt_rels("CDATA_REL64", al_nth(3, Cres), A11),
    A13 = xa_xao_fmt_exports(Expnames, Mod, A12),
    A13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(Mod), Mod, A13),
    A13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(Mod), Mod, A13b),
    A13d = xa_xao_fmt_user_text_end(UserTextEnd, A13c),
    Pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(Mod), xa_cmod_xcmlocals(Mod), nil),
    _Th1 = A13d,
    _Th2 = xa_xao_fmt_uniq_exports(Pubs, xa_cmod_utbl(Mod), _Th1),
    _Th3 = xa_xao_fmt_uniq_checked(Mod, _Th2),
    _Th4 = xa_xao_fmt_cap_exports(Pubs, Mod, _Th3),
    _Th5 = xa_xao_fmt_cap_checked(Mod, _Th4),
    _Th6 = xa_xao_fmt_glob_flag(Mod, " ?xe ", "EFF_ESCAPE 1\n", _Th5),
    _Th7 = xa_xao_fmt_glob_flag(Mod, " ?xi ", "PURE_IND_CALL 1\n", _Th6),
    _Th8 = al_cons("END\n", _Th7),
    xa_join_rev(_Th8).

%% Extract non-scalar return counts from sibling `xif-sig` interface stubs so AArch64 AIR lowering knows extern MV arities.
xa_xao_a64_mv_ret_map(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            case al_truthy(xa_xif_item_kind_p(It, "xif-sig")) of
                true ->
                    Nm = string:lowercase(al_nth(1, It)),
                    Stub = al_nth(3, It),
                    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(Stub)))),
                    Rawret = case al_truthy(al_car(Sig)) of
                        true -> al_nth(1, Sig);
                        false -> nil
                    end,
                    Rc = case al_truthy(al_car(Sig)) of
                        true -> xa_air_l_ret_count_from_type(Rawret);
                        false -> 1
                    end,
                    Sname = case (al_pairp(al_cdr(Stub)) andalso is_atom(al_nth(1, Stub))) of
                        true -> string:lowercase(al_str(al_nth(1, Stub)));
                        false -> Nm
                    end,
                    Acc1 = case (not (Rc =:= 1)) of
                        true -> xa_sb_put(Nm, Rc, Acc);
                        false -> Acc
                    end,
                    Acc2 = case ((not (Rc =:= 1)) andalso (not (Sname =:= Nm))) of
                        true -> xa_sb_put(Sname, Rc, Acc1);
                        false -> Acc1
                    end,
                    xa_xao_a64_mv_ret_map(al_cdr(Items), Acc2);
                false -> xa_xao_a64_mv_ret_map(al_cdr(Items), Acc)
            end
    end.

%% Build the extern `(arity retcnt capmask)` signature table consumed by AArch64 AIR lowering.
xa_xao_a64_ext_sigs_loop(Extlist, LocalSet, MvRetMap, Acc) ->
    case (Extlist =:= nil orelse Extlist =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Extlist),
            Sym = al_car(Ent),
            Raw = al_cdr(Ent),
            Ar = case (is_list(Raw) andalso Raw =/= []) of
                true -> al_car(Raw);
                false -> Raw
            end,
            Rest = case (is_list(Raw) andalso Raw =/= []) of
                true -> al_cdr(Raw);
                false -> 0
            end,
            Cmask0 = case (is_list(Rest) andalso Rest =/= []) of
                true -> al_cdr(Rest);
                false -> 0
            end,
            Cmask = case is_number(Cmask0) of
                true -> Cmask0;
                false -> 0
            end,
            Nm = xa_xao_ext_name(Sym),
            case (not al_null(xa_sb_get(Nm, LocalSet))) of
                true -> xa_xao_a64_ext_sigs_loop(al_cdr(Extlist), LocalSet, MvRetMap, Acc);
                false ->
                    Mvh = xa_sb_get(Nm, MvRetMap),
                    Rc = case (Mvh =:= nil orelse Mvh =:= []) of
                        true -> 1;
                        false -> al_cdr(Mvh)
                    end,
                    xa_xao_a64_ext_sigs_loop(al_cdr(Extlist), LocalSet, MvRetMap, xa_sb_put(Nm, [Ar, Rc, Cmask], Acc))
            end
    end.

%% Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels.
xa_xao_a64_ext_lbls_loop(Extlist, LocalSet, Acc) ->
    case (Extlist =:= nil orelse Extlist =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Extlist),
            Sym = al_car(Ent),
            Raw = al_cdr(Ent),
            Ar = case (is_list(Raw) andalso Raw =/= []) of
                true -> al_car(Raw);
                false -> Raw
            end,
            Nm = xa_xao_ext_name(Sym),
            case (not al_null(xa_sb_get(Nm, LocalSet))) of
                true -> xa_xao_a64_ext_lbls_loop(al_cdr(Extlist), LocalSet, Acc);
                false ->
                    xa_xao_a64_ext_lbls_loop(
                        al_cdr(Extlist),
                        LocalSet,
                        xa_sb_put(Nm, [("xfn:" ++ Nm), ("xclo:" ++ Nm), Ar], Acc)
                    )
            end
    end.

%% Overlay local module function labels on top of the extern label map so local definitions shadow externs.
% -spec xa_xao_a64_overlay_map(list(Tk), #{Tk => Tv}, #{Tk => Tv}) -> #{Tk => Tv}.
xa_xao_a64_overlay_map(Keys, Src, Dst) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Dst;
        false ->
            K = al_car(Keys),
            H = xa_sb_get(K, Src),
            xa_xao_a64_overlay_map(
                al_cdr(Keys),
                Src,
                case (H =:= nil orelse H =:= []) of
                    true -> Dst;
                    false -> xa_sb_put(K, al_cdr(H), Dst)
                end
            )
    end.

%% Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object.
xa_xao_opt_hooks_a64(LocalSet, Force) ->
    case (not (al_truthy(Force) orelse (not al_null(xa_sb_get("xa-std-parse-lisp", LocalSet))))) of
        true -> nil;
        false ->
            [
                [lbl, "xfn___xa_parse_lisp"],
                [b, "xfn:xa-std-parse-lisp"],
                [lbl, "xfn___xa_format_sexp"],
                [b, "xfn:xa-std-format-sexp"],
                [lbl, "xfn___xa_format_program"],
                [b, "xfn:xa-std-format-program"],
                [lbl, "xfn___xa_sort_keys"],
                [b, "xfn:xa-std-sort-keys"],
                [lbl, "xfn___xa_f64_parse"],
                [b, "xfn:xa-std-f64-parse"]
            ]
    end.

%% Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`.
% !caps: (!jit !io !try)
xa_compile_xao_a64_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, Xao7P) ->
    Ifm = xa_xif_pick_item_metas(Ifitems, nil),
    Mforms = xa_expand_program_if(Forms0, Ifm),
    _Pchk = xa_check_pure_syntax(Mforms),
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    Mod0a = xa_cmod_new(),
    Mod0b = case (al_truthy(NoTc) orelse al_truthy(StrictTc)) of
        true -> xa_cmod_upd(Mod0a, ':o2', [nil, nil, nil, xa_cflags_with_tc(nil, NoTc, StrictTc)]);
        false -> Mod0a
    end,
    Mod0 = xa_cmod_upd(Mod0b, ':objpfx', Objid),
    Mod0e = xa_xao_seed_externs(Extalist, Mod0),
    Mod1a = xa_xif_scan_unit(Mforms, Objid, Ifitems, Ifm, Mod0e),
    Mod1 = case (not al_null(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(Mod1a)))) of
        true -> Mod1a;
        false -> xa_xao_seed_externs([al_cons("xa-std-proper-list-p", 1)], Mod1a)
    end,
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(Mod1, nil)),
    Mod1s0 = xa_shake_mod(Mod1u, nil),
    Mod1s = case (xa_cmod_xcmfunord(Mod1s0) =:= xa_cmod_xcmfunord(Mod1u)) of
        true -> Mod1s0;
        false -> xa_check_fn_caps_mod(Mod1s0, nil)
    end,
    Mod1f = xa_infer_fixparams(Mod1s),
    Mod1ty = xa_infer_types_mod(Mod1f),
    LocalSet = xa_build_name_set(xa_cmod_xcmfunord(Mod1ty), nil),
    Extalist1 = case (not al_null(xa_sb_get("xa-std-proper-list-p", LocalSet))) of
        true -> Extalist;
        false -> al_cons(al_cons("xa-std-proper-list-p", 1), Extalist)
    end,
    MvRetMap = xa_xao_a64_mv_ret_map(Ifitems, #{}),
    ExtSigs = xa_xao_a64_ext_sigs_loop(Extalist1, LocalSet, MvRetMap, #{}),
    FnLblMapExt = xa_xao_a64_ext_lbls_loop(Extalist1, LocalSet, #{}),
    TopFn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(Mod1ty), FnLblMapExt, ("xa_top_" ++ Objid), 0),
    Lr = xa_air_l_lower_mod_cmod_opts(Mod1ty, TopFn, [("xao_" ++ Objid), true, ExtSigs]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    ModData = xa_air_mod_data(Hmod),
    FnLblMapLoc = xa_air_build_fn_lbl_map(Mod1ty, TopFn),
    FnLblMap0 = xa_xao_a64_overlay_map(maps:keys(FnLblMapLoc), FnLblMapLoc, FnLblMapExt),
    FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs0, FnLblMap0, Objid, 0),
    LamDacc = xa_air_emit_lam_clos_loop(
        Hfuncs0,
        FnLblMap,
        TopFn,
        xa_cmod_xcmfuns(Mod1ty),
        xa_cmod_xcmdata(Mod1ty)
    ),
    Cmod0b = xa_be_a64_cmod_set_data(Mod1ty, LamDacc),
    DataMap = xa_be_a64_build_data_map_loop(ModData, #{}),
    Lmod = xa_air_opt_compile_hmod(nil, Hmod),
    Lfuncs = xa_air_mod_funcs(Lmod),
    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
    URes = xa_be_a64_compile_mod_loop_opts(al_car(FSp), FnLblMap, DataMap, Cmod0b, nil, nil, nil),
    UPl = case al_truthy(xa_air_err_p(URes)) of
        true -> error(al_cdr(URes));
        false -> al_cdr(URes)
    end,
    UIrs = al_nth(0, UPl),
    Cmod0c1 = xa_be_a64_cmod_reset_code(al_nth(1, UPl)),
    TRes = case al_null(al_cdr(FSp)) of
        true -> xa_air_ok([nil, Cmod0c1]);
        false -> xa_be_a64_compile_mod_loop_opts(al_cdr(FSp), FnLblMap, DataMap, Cmod0c1, nil, nil, nil)
    end,
    TPl = case al_truthy(xa_air_err_p(TRes)) of
        true -> error(al_cdr(TRes));
        false -> al_cdr(TRes)
    end,
    TIrs = al_nth(0, TPl),
    Cmod0c = xa_be_a64_cmod_reset_code(al_nth(1, TPl)),
    HookIr = xa_xao_opt_hooks_a64(LocalSet, Forcehooks),
    Initlbl = ("xa_init_" ++ Objid),
    Ipr = xa_be_a64_init_program_ir_as(Initlbl, true, Cmod0c, TopFn, FnLblMap),
    Mod5 = al_car(Ipr),
    InitIr = al_cdr(Ipr),
    BtEndLbl = (Objid ++ "xbt_end"),
    CodeForms = lists:reverse(xa_rev_prepend(
    InitIr,
    xa_rev_prepend(
        HookIr,
        xa_be_a64_flatten_irs(TIrs, al_cons([lbl, BtEndLbl], xa_be_a64_flatten_irs(UIrs, nil)))
    )
)),
    Tres0 = case al_truthy(Xao7P) of
        true -> xa_be_a64_enc_text_xao_bin(CodeForms);
        false -> xa_be_a64_enc_text_xao(CodeForms)
    end,
    UtePr = xa_xao_extract_user_text_end(al_nth(2, Tres0), BtEndLbl, nil),
    UserTextEnd = al_car(UtePr),
    Tres = [al_nth(0, Tres0), al_nth(1, Tres0), al_cdr(UtePr), al_nth(3, Tres0)],
    G2 = xa_emit_data_bigslots(lists:reverse(xa_cmod_xcmbigord(Mod5)), Mod5, nil),
    G3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Mod5)), Mod5, G2),
    G4 = xa_emit_data_symslots(lists:reverse(xa_cmod_xcmsymord(Mod5)), Mod5, G3),
    Ga = xa_be_a64_x86data_to_a64_loop(lists:reverse(G4), nil),
    Gres = case al_truthy(Xao7P) of
        true -> xa_be_a64_enc_data_xao_bin(Ga);
        false -> xa_be_a64_enc_data_xao(Ga)
    end,
    M1 = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod5)), Mod5, nil),
    Ma = xa_be_a64_x86data_to_a64_loop(lists:reverse(M1), nil),
    Mres = case al_truthy(Xao7P) of
        true -> xa_be_a64_enc_data_xao_bin(Ma);
        false -> xa_be_a64_enc_data_xao(Ma)
    end,
    C1 = xa_emit_data_symstrs(lists:reverse(xa_cmod_xcmsymord(Mod5)), Mod5, nil),
    C2 = xa_emit_data_bigstrs(lists:reverse(xa_cmod_xcmbigord(Mod5)), Mod5, C1),
    C3 = xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Mod5)), Mod5, C2),
    C4 = xa_rev_prepend(lists:reverse(xa_cmod_xcmdata(Mod5)), C3),
    C5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(Mod5), Mod5, C4),
    Ca = xa_be_a64_x86data_to_a64_loop(lists:reverse(C5), nil),
    Cres = case al_truthy(Xao7P) of
        true -> xa_be_a64_enc_data_xao_bin(Ca);
        false -> xa_be_a64_enc_data_xao(Ca)
    end,
    Expnames = xa_export_names_for(Mod5),
    case al_truthy(Xao7P) of
        true -> xa_xao7_format(Objid, Initlbl, nil, Tres, Gres, Mres, Cres, Expnames, Mod5, true, UserTextEnd);
        false -> xa_xao_format_a64(Objid, Initlbl, Tres, Gres, Mres, Cres, Expnames, Mod5, UserTextEnd)
    end.

%% Compile one AArch64 module into `XAO1` text format.
% !caps: (!jit !io !try)
xa_compile_xao_a64_core(Forms0, Objid, Extalist, Forcehooks, Ifitems) ->
    xa_compile_xao_a64_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, nil).

%% Compile one AArch64 module into `XAO7` binary format.
% !caps: (!jit !io !try)
xa_compile_xao7_a64_core(Forms0, Objid, Extalist, Forcehooks, Ifitems) ->
    xa_compile_xao_a64_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, true).

%% Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`.
xa_compile_rt_xao_a64_fmt(Xao7P) ->
    RtPr = xa_air_rt_full_mod_and_lbl_map("aarch64"),
    RtMod = al_car(RtPr),
    RtFnLblMap = al_cdr(RtPr),
    Cmod0 = xa_cmod_upd(xa_cmod_new(), ':objpfx', "_rt_"),
    RtRes = xa_be_a64_compile_mod_par_opts(RtMod, RtFnLblMap, Cmod0, nil, true, nil, nil),
    RtPl = case al_truthy(xa_air_err_p(RtRes)) of
        true -> error(al_cdr(RtRes));
        false -> al_cdr(RtRes)
    end,
    RtIrs = al_nth(0, RtPl),
    Cmod1 = xa_be_a64_cmod_reset_code(al_nth(1, RtPl)),
    RtCode = lists:reverse(xa_be_a64_flatten_irs(RtIrs, xa_rev_prepend(xa_be_a64_trampoline_ir(), nil))),
    BcloRefs = maps:keys(xa_air_rt_bclo_table()),
    ExtraC = xa_be_a64_x86data_to_a64_loop(
        lists:reverse(xa_rev_prepend(
            lists:reverse(xa_cmod_xcmdata(Cmod1)),
            xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Cmod1)), Cmod1, nil)
        )),
        nil
    ),
    RtData0 = xa_append_fast(xa_be_a64_rt_data_for_opts(BcloRefs, nil), ExtraC),
    DefLbls = begin
        _Th1 = xa_sb_put("xa_bss_base", true, #{}),
        _Th2 = xa_be_a64_collect_lbls_into(RtCode, _Th1),
        xa_be_a64_collect_lbls_into(RtData0, _Th2)
    end,
    JitSyms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(RtFnLblMap), DefLbls, nil),
    RtData = xa_append_fast(xa_be_a64_rt_data_for_opts(BcloRefs, JitSyms), ExtraC),
    Tres = case al_truthy(Xao7P) of
        true -> xa_be_a64_enc_text_xao_bin(RtCode);
        false -> xa_be_a64_enc_text_xao(RtCode)
    end,
    Gres = [0, "", nil, nil],
    Mres = [0, "", nil, nil],
    Cres = case al_truthy(Xao7P) of
        true -> xa_be_a64_enc_data_xao_bin(RtData);
        false -> xa_be_a64_enc_data_xao(RtData)
    end,
    case al_truthy(Xao7P) of
        true -> xa_xao7_format("_runtime", nil, true, Tres, Gres, Mres, Cres, nil, xa_cmod_new(), true, 0);
        false -> xa_xao_format_a64("_runtime", "NONE", Tres, Gres, Mres, Cres, nil, xa_cmod_new(), 0)
    end.

%% Compile the AArch64 runtime into `XAO1` text format.
xa_compile_rt_xao_a64() ->
    xa_compile_rt_xao_a64_fmt(nil).

%% Compile the AArch64 runtime into `XAO7` binary format.
xa_compile_rt_xao7_a64() ->
    xa_compile_rt_xao_a64_fmt(true).

%% Compile the embedded standard library for AArch64 into a `std_` `XAO1` object.
% !caps: (!jit !io !try)
xa_compile_stdlib_xao_a64() ->
    xa_compile_xao_a64_core(xa_std_embedded_forms(), "std_", nil, true, nil).

%% Compile the embedded standard library for AArch64 into a `std_` `XAO7` object.
% !caps: (!jit !io !try)
xa_compile_stdlib_xao7_a64() ->
    xa_compile_xao7_a64_core(xa_std_embedded_forms(), "std_", nil, true, nil).

%% Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object.
% !caps: (!jit !io !try)
xa_compile_xao_a64(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao_a64_core(Forms, Objid, al_car(U), nil, al_cdr(U)).

%% Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object.
% !caps: (!jit !io !try)
xa_compile_xao7_a64(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao7_a64_core(Forms, Objid, al_car(U), nil, al_cdr(U)).

%% Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
%% when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
xa_xao_opt_hooks_air_x64(LocalSet, Force) ->
    case (not (al_truthy(Force) orelse (not al_null(xa_sb_get("xa-std-parse-lisp", LocalSet))))) of
        true -> nil;
        false ->
            lists:reverse(xa_asm(
    nil,
    label("xfn___xa_parse_lisp"),
    jmp("xfn:xa-std-parse-lisp"),
    label("xfn___xa_format_sexp"),
    jmp("xfn:xa-std-format-sexp"),
    label("xfn___xa_format_program"),
    jmp("xfn:xa-std-format-program"),
    label("xfn___xa_sort_keys"),
    jmp("xfn:xa-std-sort-keys"),
    label("xfn___xa_f64_parse"),
    jmp("xfn:xa-std-f64-parse")
))
    end.

%% Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator.
xa_air_xao_x64_flatten_irs(Irs, Mod, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Acc;
        false ->
            Opt = xa_peephole_for_mod(al_car(Irs), Mod),
            xa_air_xao_x64_flatten_irs(al_cdr(Irs), Mod, xa_rev_prepend(Opt, Acc))
    end.

%% Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
%% accumulator, using M4b's buffer-based quote emitter so AIR XAO7 init never reaches the legacy code generator.
xa_air_xao_x64_quotes_buf(Wquos, Qenv, Acc) ->
    case (Wquos =:= nil orelse Wquos =:= []) of
        true -> Acc;
        false ->
            Ent = al_cdr(al_car(Wquos)),
            Qlbl = xa_init_qenv_lbl("xq_", al_car(Ent), al_at(Qenv, 3)),
            A1 = xa_init_emit_qval_buf(al_cdr(Ent), 0, Qenv, Acc),
            xa_air_xao_x64_quotes_buf(al_cdr(Wquos), Qenv, xa_asm(A1, mov_ripr(Qlbl, 0)))
    end.

%% Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
%% a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
%% the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
%% any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
%% 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
xa_air_xao_x64_init_ir_as(Initlbl, Allowskip, Cmod, TopFn, FnLblMap) ->
    Qmod0 = xa_cmod_upd(Cmod, ':code', nil, ':cold', nil),
    Pi = xa_init_preintern_quotes(lists:reverse(xa_cmod_xcmquos(Qmod0)), 0, 0, 0, nil, Qmod0),
    Smod2 = al_nth(3, Pi),
    Objpfx = xa_cmod_xcmobjpfx(Smod2),
    Qenv = al_vec([xa_cmod_xcmsyms(Smod2), xa_cmod_xcmstrs(Smod2), xa_cmod_xcmbigs(Smod2), Objpfx]),
    Nslots0 = (3 + al_nth(0, Pi)),
    Nslots = case ((Nslots0 band 1) =:= 0) of
        true -> al_wrap((Nslots0 + 1));
        false -> Nslots0
    end,
    Buf = xa_asm(nil, label(Initlbl)),
    Buf_1 = xa_rt_pro_with(Nslots, 0, Buf),
    Buf_2 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2)), Objpfx, Buf_1),
    Buf_3 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2)), Objpfx, Buf_2),
    Buf_4 = xa_air_xao_x64_quotes_buf(al_nth(2, Pi), Qenv, Buf_3),
    HasTop = case (not al_null(xa_cmod_xcmtops(Smod2))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_sb_has_p(TopFn, FnLblMap)
    end,
    Topcode = case al_truthy(HasTop) of
        true -> xa_asm(nil, call(xa_be_x64_fn_lbl(TopFn, FnLblMap)));
        false -> nil
    end,
    SplitP = case al_truthy(Allowskip) of true -> al_null(xa_cmod_sandbox_p(Smod2)); false -> nil end,
    Tpr = case (not al_truthy(SplitP)) of
        true -> xa_emit_init_topcode(Topcode, Allowskip, Smod2, Buf_4);
        false -> case (Topcode =:= nil orelse Topcode =:= []) of
            true -> al_cons(Buf_4, Smod2);
            false -> xa_emit_init_topcode(
                Topcode,
                true,
                Smod2,
                xa_rt_pro_with(Nslots, 0, xa_asm(xa_rt_epi_onto(Buf_4), label(("xa_top_" ++ Objpfx))))
            )
        end
    end,
    Smod2b = al_cdr(Tpr),
    Buf_5 = xa_rt_epi_onto(al_car(Tpr)),
    Opt = xa_peephole_for_mod(lists:reverse(Buf_5), Smod2b),
    Smod3 = xa_cmod_upd(Smod2b, ':code', nil),
    al_cons(Smod3, Opt).

%% Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
%% the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
xa_air_xao_x64_par_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Cmod = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    M0 = xa_cmod_upd(
        Cmod,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    xa_be_x64_compile_mod_loop_opts(ChunkFuncs, FnLblMap, DataMap, M0, nil, nil, nil).

%% Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
%% symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
xa_air_xao_x64_par_merge(ResVec, Idx, Nchunks, Cmod, NewId, IrsRev, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true ->
            xa_air_ok(
                [
                    lists:reverse(IrsRev),
                    xa_cmod_upd(
                        Cmod,
                        ':code',
                        nil,
                        ':cold',
                        nil,
                        ':id',
                        NewId,
                        ':syms',
                        Syms,
                        ':symord',
                        Symord,
                        ':strs',
                        Strs,
                        ':strord',
                        Strord,
                        ':bigs',
                        Bigs,
                        ':bigord',
                        Bigord,
                        ':quos',
                        Quos,
                        ':data',
                        Data
                    )
                ]
            );
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Cirs = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    xa_air_xao_x64_par_merge(
                        ResVec,
                        al_wrap((Idx + 1)),
                        Nchunks,
                        Cmod,
                        NewId,
                        xa_rev_prepend(Cirs, IrsRev),
                        xa_par_merge_intern_map(Csymord, Syms),
                        xa_append_fast(Csymord, Symord),
                        xa_par_merge_intern_map(Cstrord, Strs),
                        xa_append_fast(Cstrord, Strord),
                        xa_par_merge_intern_map(Cbigord, Bigs),
                        xa_append_fast(Cbigord, Bigord),
                        xa_append_fast(xa_cmod_xcmquos(Cm), Quos),
                        xa_append_fast(xa_cmod_xcmdata(Cm), Data)
                    )
            end
    end.

%% Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
%% else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
xa_air_xao_x64_compile_par(Funcs, ModData, FnLblMap, DataMap, Cmod) ->
    Nfuncs = xa_list_len(Funcs),
    case (Nfuncs < 32) of
        true -> xa_be_x64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, nil, nil, nil);
        false ->
            Cmodp = case (ModData =:= nil orelse ModData =:= []) of
                true -> Cmod;
                false -> xa_air_preintern_data_loop(ModData, Cmod)
            end,
            Nworkers = 8,
            Q = al_div(Nfuncs, Nworkers),
            R = al_mod(Nfuncs, Nworkers),
            Id0 = xa_cmod_xcmid(Cmodp),
            Tasks = xa_air_split_chunks_loop(
                Funcs,
                0,
                Nworkers,
                Q,
                R,
                Id0,
                10000000,
                Cmodp,
                FnLblMap,
                DataMap,
                nil,
                nil,
                nil
            ),
            ResVec = pmap_vec(fun xa_air_xao_x64_par_chunk/1, Tasks),
            NewId = (Id0 + ((Nworkers + 1) * 10000000)),
            xa_air_xao_x64_par_merge(
                ResVec,
                0,
                Nworkers,
                Cmodp,
                NewId,
                nil,
                xa_cmod_xcmsyms(Cmodp),
                xa_cmod_xcmsymord(Cmodp),
                xa_cmod_xcmstrs(Cmodp),
                xa_cmod_xcmstrord(Cmodp),
                xa_cmod_xcmbigs(Cmodp),
                xa_cmod_xcmbigord(Cmodp),
                xa_cmod_xcmquos(Cmodp),
                xa_cmod_xcmdata(Cmodp)
            )
    end.

%% Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
%% x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
% !caps: (!jit !io !try)
xa_compile_xao_air_x64_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, Xao7P) ->
    Ifm = xa_xif_pick_item_metas(Ifitems, nil),
    Mforms = xa_expand_program_if(Forms0, Ifm),
    _Pchk = xa_check_pure_syntax(Mforms),
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    Mod0a = xa_cmod_new(),
    Mod0b = case (al_truthy(NoTc) orelse al_truthy(StrictTc)) of
        true -> xa_cmod_upd(Mod0a, ':o2', [nil, nil, nil, xa_cflags_with_tc(nil, NoTc, StrictTc)]);
        false -> Mod0a
    end,
    Mod0 = xa_cmod_upd(Mod0b, ':objpfx', Objid),
    Mod0e = xa_xao_seed_externs(Extalist, Mod0),
    Mod1a = xa_xif_scan_unit(Mforms, Objid, Ifitems, Ifm, Mod0e),
    Mod1 = case (not al_null(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(Mod1a)))) of
        true -> Mod1a;
        false -> xa_xao_seed_externs([al_cons("xa-std-proper-list-p", 1)], Mod1a)
    end,
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(Mod1, nil)),
    Mod1s0 = xa_shake_mod(Mod1u, nil),
    Mod1s = case (xa_cmod_xcmfunord(Mod1s0) =:= xa_cmod_xcmfunord(Mod1u)) of
        true -> Mod1s0;
        false -> xa_check_fn_caps_mod(Mod1s0, nil)
    end,
    Mod1f = xa_infer_fixparams(Mod1s),
    Mod1ty = xa_infer_types_mod(Mod1f),
    LocalSet = xa_build_name_set(xa_cmod_xcmfunord(Mod1ty), nil),
    Extalist1 = case (not al_null(xa_sb_get("xa-std-proper-list-p", LocalSet))) of
        true -> Extalist;
        false -> al_cons(al_cons("xa-std-proper-list-p", 1), Extalist)
    end,
    MvRetMap = xa_xao_a64_mv_ret_map(Ifitems, #{}),
    ExtSigs = xa_xao_a64_ext_sigs_loop(Extalist1, LocalSet, MvRetMap, #{}),
    FnLblMapExt = xa_xao_a64_ext_lbls_loop(Extalist1, LocalSet, #{}),
    TopFn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(Mod1ty), FnLblMapExt, ("xa_top_" ++ Objid), 0),
    Lr = xa_air_l_lower_mod_cmod_opts(Mod1ty, TopFn, [("xao_" ++ Objid), true, ExtSigs]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    ModData = xa_air_mod_data(Hmod),
    FnLblMapLoc = xa_air_build_fn_lbl_map(Mod1ty, TopFn),
    FnLblMap0 = xa_xao_a64_overlay_map(maps:keys(FnLblMapLoc), FnLblMapLoc, FnLblMapExt),
    FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs0, FnLblMap0, Objid, 0),
    Cmod0b = xa_air_emit_lam_clos(Hfuncs0, FnLblMap, TopFn, Mod1ty),
    DataMap = xa_air_build_data_map_loop(ModData, #{}),
    Lmod = xa_air_opt_compile_hmod(nil, Hmod),
    Lfuncs = xa_air_mod_funcs(Lmod),
    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
    URes = xa_air_xao_x64_compile_par(al_car(FSp), ModData, FnLblMap, DataMap, Cmod0b),
    UPl = case al_truthy(xa_air_err_p(URes)) of
        true -> error(al_cdr(URes));
        false -> al_cdr(URes)
    end,
    UIrs = al_nth(0, UPl),
    Cmod0c1 = xa_cmod_upd(al_nth(1, UPl), ':code', nil),
    TRes = case al_null(al_cdr(FSp)) of
        true -> xa_air_ok([nil, Cmod0c1]);
        false -> xa_air_xao_x64_compile_par(al_cdr(FSp), ModData, FnLblMap, DataMap, Cmod0c1)
    end,
    TPl = case al_truthy(xa_air_err_p(TRes)) of
        true -> error(al_cdr(TRes));
        false -> al_cdr(TRes)
    end,
    TIrs = al_nth(0, TPl),
    Cmod0c = xa_cmod_upd(al_nth(1, TPl), ':code', nil),
    HookIr = xa_xao_opt_hooks_air_x64(LocalSet, Forcehooks),
    Initlbl = ("xa_init_" ++ Objid),
    Ipr = xa_air_xao_x64_init_ir_as(Initlbl, true, Cmod0c, TopFn, FnLblMap),
    Mod5 = al_car(Ipr),
    InitIr = al_cdr(Ipr),
    BtEndLbl = (Objid ++ "xbt_end"),
    CodeForms = lists:reverse(xa_rev_prepend(
    InitIr,
    xa_rev_prepend(
        HookIr,
        xa_air_xao_x64_flatten_irs(
            TIrs,
            Mod5,
            xa_asm(xa_air_xao_x64_flatten_irs(UIrs, Mod5, nil), label(BtEndLbl))
        )
    )
)),
    Tres0 = case al_truthy(Xao7P) of
        true -> xa_xao_enc_text_bin(CodeForms);
        false -> xa_xao_enc_text(CodeForms)
    end,
    UtePr = xa_xao_extract_user_text_end(al_nth(2, Tres0), BtEndLbl, nil),
    UserTextEnd = al_car(UtePr),
    Tres = [al_nth(0, Tres0), al_nth(1, Tres0), al_cdr(UtePr), al_nth(3, Tres0)],
    G2 = xa_emit_data_bigslots(lists:reverse(xa_cmod_xcmbigord(Mod5)), Mod5, nil),
    G3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Mod5)), Mod5, G2),
    G4 = xa_emit_data_symslots(lists:reverse(xa_cmod_xcmsymord(Mod5)), Mod5, G3),
    Gres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_data_bin(lists:reverse(G4));
        false -> xa_xao_enc_data(lists:reverse(G4))
    end,
    M1 = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod5)), Mod5, nil),
    Mres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_data_bin(lists:reverse(M1));
        false -> xa_xao_enc_data(lists:reverse(M1))
    end,
    C1 = xa_emit_data_symstrs(lists:reverse(xa_cmod_xcmsymord(Mod5)), Mod5, nil),
    C2 = xa_emit_data_bigstrs(lists:reverse(xa_cmod_xcmbigord(Mod5)), Mod5, C1),
    C3 = xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Mod5)), Mod5, C2),
    C4 = xa_rev_prepend(lists:reverse(xa_cmod_xcmdata(Mod5)), C3),
    C5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(Mod5), Mod5, C4),
    Cres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_data_bin(lists:reverse(C5));
        false -> xa_xao_enc_data(lists:reverse(C5))
    end,
    Expnames = xa_export_names_for(Mod5),
    case al_truthy(Xao7P) of
        true -> xa_xao7_format(Objid, Initlbl, nil, Tres, Gres, Mres, Cres, Expnames, Mod5, nil, UserTextEnd);
        false -> xa_xao_format(Objid, Initlbl, Tres, Gres, Mres, Cres, Expnames, Mod5, UserTextEnd)
    end.

%% Compile one x86-64 AIR module into text-format `XAO1`.
% !caps: (!jit !io !try)
xa_compile_xao_air_x64_core(Forms0, Objid, Extalist, Forcehooks, Ifitems) ->
    xa_compile_xao_air_x64_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, nil).

%% Compile one x86-64 AIR module into binary `XAO7`.
% !caps: (!jit !io !try)
xa_compile_xao7_air_x64_core(Forms0, Objid, Extalist, Forcehooks, Ifitems) ->
    xa_compile_xao_air_x64_core_fmt(Forms0, Objid, Extalist, Forcehooks, Ifitems, true).

%% Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
%% a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
xa_compile_rt_xao_air_x64_fmt(Xao7P) ->
    RtPr = xa_air_rt_full_mod_and_lbl_map("x86-64"),
    RtMod = al_car(RtPr),
    RtFnLblMap = al_cdr(RtPr),
    Cmod0 = xa_cmod_upd(xa_cmod_new(), ':objpfx', "_rt_"),
    RtDm = xa_be_x64_build_data_map_loop(xa_air_mod_data(RtMod), #{}),
    RtRes = xa_air_xao_x64_compile_par(xa_air_mod_funcs(RtMod), xa_air_mod_data(RtMod), RtFnLblMap, RtDm, Cmod0),
    RtPl = case al_truthy(xa_air_err_p(RtRes)) of
        true -> error(al_cdr(RtRes));
        false -> al_cdr(RtRes)
    end,
    RtIrs = al_nth(0, RtPl),
    Cmod1 = xa_cmod_upd(al_nth(1, RtPl), ':code', nil),
    NeedInit = ((not al_null(xa_cmod_xcmquos(Cmod1))) orelse
        (not al_null(xa_cmod_xcmsymord(Cmod1))) orelse
        (not al_null(xa_cmod_xcmbigord(Cmod1)))),
    Ipr = case al_truthy(NeedInit) of
        true -> xa_air_xao_x64_init_ir_as("xa_init__rt_", nil, Cmod1, "", #{});
        false -> [Cmod1]
    end,
    Cmod2 = al_car(Ipr),
    InitIr = al_cdr(Ipr),
    TrampCode = xa_append_fast(xa_air_m4b_trampoline_ir(), xa_air_m4b_jit_compat_ir()),
    RtCode0 = xa_air_xao_x64_flatten_irs(RtIrs, Cmod2, xa_rev_prepend(TrampCode, nil)),
    RtCode = lists:reverse(case al_truthy(NeedInit) of
    true -> xa_rev_prepend(InitIr, RtCode0);
    false -> RtCode0
end),
    BcloRefs = maps:keys(xa_air_rt_bclo_table()),
    G2 = xa_emit_data_bigslots(lists:reverse(xa_cmod_xcmbigord(Cmod2)), Cmod2, nil),
    G3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Cmod2)), Cmod2, G2),
    G4 = xa_emit_data_symslots(lists:reverse(xa_cmod_xcmsymord(Cmod2)), Cmod2, G3),
    Ec1 = xa_emit_data_symstrs(lists:reverse(xa_cmod_xcmsymord(Cmod2)), Cmod2, nil),
    Ec2 = xa_emit_data_bigstrs(lists:reverse(xa_cmod_xcmbigord(Cmod2)), Cmod2, Ec1),
    Ec3 = xa_emit_data_strs(lists:reverse(xa_cmod_xcmstrord(Cmod2)), Cmod2, Ec2),
    ExtraC = lists:reverse(xa_rev_prepend(lists:reverse(xa_cmod_xcmdata(Cmod2)), Ec3)),
    RtData0 = xa_append_fast(xa_air_m4b_rt_data_opts(BcloRefs, nil), ExtraC),
    DefLbls = xa_air_m4b_collect_data_lbls(
        RtCode,
        xa_air_m4b_collect_data_lbls(RtData0, xa_lbl_put("xa_bss_base", true, nil))
    ),
    JitSyms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(RtFnLblMap), DefLbls, nil),
    RtData = xa_append_fast(xa_air_m4b_rt_data_opts(BcloRefs, JitSyms), ExtraC),
    Tres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_text_bin(RtCode);
        false -> xa_xao_enc_text(RtCode)
    end,
    Gres = case (G4 =:= nil orelse G4 =:= []) of
        true -> [0, "", nil, nil];
        false -> case al_truthy(Xao7P) of
            true -> xa_xao_enc_data_bin(lists:reverse(G4));
            false -> xa_xao_enc_data(lists:reverse(G4))
        end
    end,
    Mres = [0, "", nil, nil],
    Cres = case al_truthy(Xao7P) of
        true -> xa_xao_enc_data_bin(RtData);
        false -> xa_xao_enc_data(RtData)
    end,
    case al_truthy(Xao7P) of
        true ->
            xa_xao7_format(
                "_runtime",
                case al_truthy(NeedInit) of
                    true -> "xa_init__rt_";
                    false -> nil
                end,
                true,
                Tres,
                Gres,
                Mres,
                Cres,
                nil,
                xa_cmod_new(),
                nil,
                0
            );
        false ->
            xa_xao_format(
                "_runtime",
                case al_truthy(NeedInit) of
                    true -> "xa_init__rt_";
                    false -> "NONE"
                end,
                Tres,
                Gres,
                Mres,
                Cres,
                nil,
                xa_cmod_new(),
                0
            )
    end.

%% Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object.
xa_compile_rt_xao_air_x64() ->
    xa_compile_rt_xao_air_x64_fmt(nil).

%% Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object.
xa_compile_rt_xao7_air_x64() ->
    xa_compile_rt_xao_air_x64_fmt(true).

%% Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled.
% !caps: (!jit !io !try)
xa_compile_stdlib_xao_air_x64() ->
    xa_compile_xao_air_x64_core(xa_std_embedded_forms(), "std_", nil, true, nil).

%% Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled.
% !caps: (!jit !io !try)
xa_compile_stdlib_xao7_air_x64() ->
    xa_compile_xao7_air_x64_core(xa_std_embedded_forms(), "std_", nil, true, nil).

%% Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`.
% !caps: (!jit !io !try)
xa_compile_xao_air_x64(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao_air_x64_core(Forms, Objid, al_car(U), nil, al_cdr(U)).

%% Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`.
% !caps: (!jit !io !try)
xa_compile_xao7_air_x64(Forms, Objid, Extforms) ->
    U = xa_xao_unpack_extforms(Extforms),
    xa_compile_xao7_air_x64_core(Forms, Objid, al_car(U), nil, al_cdr(U)).

%% Check whether a form's head symbol (case-insensitively) matches one of the names in `names`.
xa_xif_head_in_p(F, Names) ->
    case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
        true ->
            Hn = string:lowercase(al_str(al_car(F))),
            xa_xif_name_in_p(Hn, Names);
        false -> nil
    end.

%% Linear membership test for a lowercased string in a list of head names.
xa_xif_name_in_p(Hn, Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false -> case (Hn =:= al_car(Names)) of
            true -> true;
            false -> xa_xif_name_in_p(Hn, al_cdr(Names))
        end
    end.

%% Filter a list of top-level forms down to those whose head symbol appears in `names`.
xa_xif_pick(Forms, Names, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_xif_pick(
                al_cdr(Forms),
                Names,
                case al_truthy(xa_xif_head_in_p(al_car(Forms), Names)) of
                    true -> al_cons(al_car(Forms), Acc);
                    false -> Acc
                end
            )
    end.

%% Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs.
xa_xif_strip_params(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            xa_xif_strip_params(
                al_cdr(Ps),
                al_cons(case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                    true -> [al_car(P), al_nth(1, P)];
                    false -> P
                end, Acc)
            )
    end.

%% Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`.
xa_xif_params_typed_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case al_pairp(al_car(Ps)) of
            true -> true;
            false -> xa_xif_params_typed_p(al_cdr(Ps))
        end
    end.

%% Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
xa_xif_strip_ret_ref(Rawret, Fntpset) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso
        al_truthy(xa_proper_list_p(Rawret)) andalso
        al_pairp(al_cdr(Rawret)) andalso
        al_null(al_cdr(al_cdr(Rawret))) andalso
        al_pairp(al_nth(1, Rawret))) of
        true ->
            T0 = al_car(Rawret),
            P0 = al_nth(1, Rawret),
            ResIsTp = ((not (Fntpset =:= nil orelse Fntpset =:= [])) andalso
                (not al_null(xa_sb_has_p("result", Fntpset)))),
            MentRes = case (ResIsTp =:= nil orelse ResIsTp =:= []) of
                true ->
                    xa_ret_mentions_result_p(P0);
                false -> nil
            end,
            case (is_atom(T0) andalso
                ((string:lowercase(al_str(T0)) =:= "values") orelse
                    (string:lowercase(al_str(T0)) =:= "fn") orelse
                    (string:lowercase(al_str(T0)) =:= "struct") orelse
                    (string:lowercase(al_str(T0)) =:= "?") orelse
                    (string:lowercase(al_str(T0)) =:= "tuple") orelse
                    (string:lowercase(al_str(T0)) =:= "future"))) of
                true -> Rawret;
                false -> case (al_truthy(MentRes) orelse al_truthy(xa_ret_pred_head_p(P0))) of
                    true -> T0;
                    false -> Rawret
                end
            end;
        false -> Rawret
    end.

%% Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect vars.
xa_xif_hdr_tpset(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            case (is_atom(P) andalso al_null(xa_sym_bang_p(P))) of
                true -> xa_xif_hdr_tpset(al_cdr(Ps), xa_avl_put(string:lowercase(al_str(P)), true, Acc));
                false -> xa_xif_hdr_tpset(al_cdr(Ps), Acc)
            end
    end.

%% Test whether a generic function header tail declares any `!e` effect variable.
xa_xif_hdr_has_effvar_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_sym_bang_p(al_car(Ps))) of
            true -> true;
            false -> xa_xif_hdr_has_effvar_p(al_cdr(Ps))
        end
    end.

%% Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form.
xa_xif_raw_has_fn_eff_p(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((is_list(X) andalso X =/= []) andalso
                is_atom(al_car(X)) andalso
                (string:lowercase(al_str(al_car(X))) =:= "fn") andalso
                al_pairp(al_cdr(X)) andalso
                al_pairp(al_cdr(al_cdr(X))) andalso
                al_pairp(al_cdr(al_cdr(al_cdr(X)))) andalso
                al_truthy(begin
                    Ef = al_nth(3, X),
                    case xa_sym_bang_p(Ef) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (is_list(Ef) andalso Ef =/= []) of true -> xa_sym_bang_p(al_car(Ef)); false -> nil end
                    end
                end)) of
                true -> true;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_xif_raw_has_fn_eff_p([al_car(X) | al_cons(al_cdr(X), Rem)]);
                    false -> xa_xif_raw_has_fn_eff_p(Rem)
                end
            end
    end.

%% Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing.
xa_xif_esc_line_rep(C) ->
    case (C =:= 92) of
        true -> "\\\\";
        false -> case (C =:= 10) of
            true -> "\\n";
            false -> case (C =:= 13) of
                true -> "\\r";
                false -> nil
            end
        end
    end.

%% Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload.
xa_xif_esc_line_loop(S, I, N, Start, Acc) ->
    case (I >= N) of
        true -> xa_join_rev(al_cons(al_sub(S, Start, N), Acc));
        false ->
            R = xa_xif_esc_line_rep(al_at(S, I)),
            case (R =:= nil orelse R =:= []) of
                true -> xa_xif_esc_line_loop(S, (I + 1), N, Start, Acc);
                false -> xa_xif_esc_line_loop(S, (I + 1), N, (I + 1), [R | al_cons(al_sub(S, Start, I), Acc)])
            end
    end.

%% Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing.
xa_xif_esc_line(S) ->
    xa_xif_esc_line_loop(S, 0, al_len(S), 0, nil).

%% Format a typed, generic, unique-annotated, effect-polymorphic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
%% without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
xa_xif_sig_line(F, Stypes, Isgen) ->
    Hdr = al_nth(1, F),
    Isgenfn = (is_list(Hdr) andalso Hdr =/= []),
    Hdn = xa_def_hdr_name(Hdr),
    Fname = case is_atom(Hdn) of
        true -> string:lowercase(al_str(Hdn));
        false -> string:lowercase(al_str(Hdr))
    end,
    Fntpset = case al_truthy(Isgenfn) of
        true -> xa_xif_hdr_tpset(al_cdr(Hdr), nil);
        false -> nil
    end,
    Params = al_nth(2, F),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
    Hasret = al_car(Sig),
    Rawret = case al_truthy(Hasret) of
        true -> xa_xif_strip_ret_ref(al_nth(1, Sig), Fntpset);
        false -> nil
    end,
    Hascap = al_nth(2, Sig),
    Rawcap = al_nth(3, Sig),
    case (al_truthy(Isgen) orelse
        al_truthy(Isgenfn) orelse
        al_truthy(Hasret) orelse
        al_truthy(xa_xif_params_typed_p(Params))) of
        true ->
            Sp = xa_xif_strip_params(Params, nil),
            Pts = xa_xif_param_raw_types(Sp, nil),
            Rawtypes = case al_truthy(Hasret) of
                true -> al_cons(Rawret, Pts);
                false -> Pts
            end,
            KeepCap = case al_truthy(Hascap) of
                true ->
                    case case al_truthy(Isgenfn) of true -> xa_xif_hdr_has_effvar_p(al_cdr(Hdr)); false -> nil end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_xif_raw_has_fn_eff_p(Rawtypes)
                    end;
                false -> nil
            end,
            Stub = case (al_truthy(Hasret) andalso al_truthy(KeepCap)) of
                true -> [def, Hdr, Sp, '->', Rawret, Rawcap, nil];
                false -> case al_truthy(Hasret) of
                    true -> [def, Hdr, Sp, '->', Rawret, nil];
                    false -> case al_truthy(KeepCap) of
                        true -> [def, Hdr, Sp, Rawcap, nil];
                        false -> [def, Hdr, Sp, nil]
                    end
                end
            end,
            xa_cat5(
                "S ",
                xa_xao_esc(Fname),
                " ",
                al_str(xa_list_len(Params)),
                (" " ++ xa_xif_esc_line(xa_std_format_sexp(Stub)) ++ "\n")
            );
        false -> nil
    end.

%% Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator.
xa_xif_sig_lines(Defs, Stypes, Isgen, Seen, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(Acc, Seen);
        false ->
            F = al_car(Defs),
            Nm = string:lowercase(al_str(xa_def_hdr_name(al_nth(1, F)))),
            case al_truthy(xa_sb_get(Nm, Seen)) of
                true -> xa_xif_sig_lines(al_cdr(Defs), Stypes, Isgen, Seen, Acc);
                false ->
                    Ln = xa_xif_sig_line(F, Stypes, Isgen),
                    case (Ln =:= nil orelse Ln =:= []) of
                        true -> xa_xif_sig_lines(al_cdr(Defs), Stypes, Isgen, Seen, Acc);
                        false -> xa_xif_sig_lines(al_cdr(Defs), Stypes, Isgen, xa_sb_put(Nm, true, Seen), al_cons(Ln, Acc))
                    end
            end
    end.

%% Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list.
xa_xif_variant_names(Vmeta, Acc) ->
    case (Vmeta =:= nil orelse Vmeta =:= []) of
        true -> Acc;
        false -> xa_xif_variant_names(al_cdr(Vmeta), al_cons(string:lowercase(al_str(al_car(al_car(Vmeta)))), Acc))
    end.

%% Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines.
xa_xif_meta_triggers(Metas, Acc) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> Acc;
        false ->
            M = al_car(Metas),
            case (al_car(M) =:= '__xa_data_meta') of
                true ->
                    xa_xif_meta_triggers(
                        al_cdr(Metas),
                        xa_xif_variant_names(al_nth(3, M), al_cons(string:lowercase(al_str(al_nth(1, M))), Acc))
                    );
                false -> xa_xif_meta_triggers(al_cdr(Metas), al_cons(string:lowercase(al_str(al_nth(1, M))), Acc))
            end
    end.

%% Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names.
xa_xif_def_triggers(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            xa_xif_def_triggers(
                al_cdr(Defs),
                al_cons(string:lowercase(al_str(xa_def_hdr_name(al_nth(1, al_car(Defs))))), Acc)
            )
    end.

%% Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas.
xa_xif_mod_triggers(Forms, Seen, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "module") andalso
                al_pairp(al_cdr(F))) of
                true ->
                    Mp = string:lowercase(al_str(al_nth(1, F))),
                    case al_null(xa_avl_get(Mp, Seen)) of
                        true -> xa_xif_mod_triggers(al_cdr(Forms), xa_avl_put(Mp, true, Seen), al_cons(("mod:" ++ Mp), Acc));
                        false -> xa_xif_mod_triggers(al_cdr(Forms), Seen, Acc)
                    end;
                false -> xa_xif_mod_triggers(al_cdr(Forms), Seen, Acc)
            end
    end.

%% Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened.
xa_xif_slash_mod_triggers(Names, Seen, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Names),
            Sl = string_find(Nm, "/", 0),
            case ((Sl > 0) andalso al_null(xa_avl_get(al_sub(Nm, 0, Sl), Seen))) of
                true ->
                    Mp = al_sub(Nm, 0, Sl),
                    xa_xif_slash_mod_triggers(al_cdr(Names), xa_avl_put(Mp, true, Seen), al_cons(("mod:" ++ Mp), Acc));
                false -> xa_xif_slash_mod_triggers(al_cdr(Names), Seen, Acc)
            end
    end.

%% Format expanded struct/data metadata forms as `M <meta>` XIF1 lines.
xa_xif_meta_lines(Metas, Acc) ->
    case (Metas =:= nil orelse Metas =:= []) of
        true -> Acc;
        false ->
            xa_xif_meta_lines(
                al_cdr(Metas),
                al_cons(("M " ++ xa_xif_esc_line(xa_std_format_sexp(al_car(Metas))) ++ "\n"), Acc)
            )
    end.

%% Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line.
% -spec xa_xif_join_names(xa_comp_str_list(), xa_comp_str_list()) -> xa_comp_str_list().
xa_xif_join_names(Ns, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Acc;
        false -> xa_xif_join_names(al_cdr(Ns), al_cons((" " ++ xa_xao_esc(al_car(Ns))), Acc))
    end.

%% Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction.
xa_xif_strip_forms(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_xif_strip_forms(al_cdr(Forms), al_cons(xa_xif_strip_def(al_car(Forms)), Acc))
    end.

%% Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction.
xa_xif_strip_def(F) ->
    case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F))) of
        true ->
            Hn = string:lowercase(al_str(al_car(F))),
            case ((Hn =:= "def") orelse (Hn =:= "defun")) of
                true -> case (al_pairp(al_cdr(F)) andalso
                    al_pairp(al_cdr(al_cdr(F))) andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
                    true ->
                        Tail = al_cdr(al_cdr(al_cdr(F))),
                        Sig = xa_split_defun_sig(Tail),
                        case (al_truthy(al_car(Sig)) andalso al_truthy(al_nth(2, Sig))) of
                            true -> [al_car(F), al_nth(1, F), al_nth(2, F), '->', al_nth(1, Sig), al_nth(3, Sig), nil];
                            false -> case al_truthy(al_car(Sig)) of
                                true -> [al_car(F), al_nth(1, F), al_nth(2, F), '->', al_nth(1, Sig), nil];
                                false -> case al_truthy(al_nth(2, Sig)) of
                                    true -> [al_car(F), al_nth(1, F), al_nth(2, F), al_nth(3, Sig), nil];
                                    false -> [al_car(F), al_nth(1, F), al_nth(2, F), nil]
                                end
                            end
                        end;
                    false -> F
                end;
                false -> case ((Hn =:= "module") andalso al_pairp(al_cdr(F))) of
                    true -> [al_car(F) | al_cons(al_nth(1, F), xa_xif_strip_forms(al_cdr(al_cdr(F)), nil))];
                    false -> F
                end
            end;
        false -> F
    end.

%% Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking.
% !caps: !jit
xa_xao_iface(Forms0) ->
    xa_xao_iface_core(Forms0, nil, true).

%% Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
%% unit's own compile will see, so its struct/data metas use cross-unit aliases and type names exactly as compiled.
% !caps: !jit
xa_xao_iface_with(Forms0, Extforms) ->
    _Shape = case ((Extforms =:= nil orelse Extforms =:= []) orelse
        ((is_list(Extforms) andalso Extforms =/= []) andalso al_null(al_cdr(Extforms)))) of
        true -> true;
        false -> error("Malformed XAO extforms")
    end,
    Items = case (is_list(Extforms) andalso Extforms =/= []) of
        true -> al_car(Extforms);
        false -> nil
    end,
    _Ok = xa_xao_chk_ifitems(Items),
    xa_xao_iface_core(Forms0, xa_xif_pick_item_metas(Items, nil), nil).

%% Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table.
% !caps: !jit
xa_xao_iface_core(Forms0, Ifm, Partial) ->
    HasMac = xa_umac_has_defmacro_p(Forms0),
    HasMod = case al_truthy(HasMac) of
        true -> nil;
        false -> xa_mod_has_forms_p(Forms0)
    end,
    Mforms0 = case al_truthy(HasMac) of
        true -> xa_expand_program_if(Forms0, Ifm);
        false -> case al_truthy(HasMod) of
            true -> xa_expand_modules_if_opt(xa_xif_strip_forms(Forms0, nil), Ifm, Partial);
            false -> Forms0
        end
    end,
    Tares = xa_ta_xif_expand_if(Mforms0, Ifm),
    Mforms = al_car(Tares),
    Tmetas = al_cdr(Tares),
    Sd0 = xa_xif_pick(Mforms, ["struct", "defstruct", "data"], nil),
    Sd = case al_truthy(HasMac) of
        true -> Sd0;
        false -> xa_norm_vec_lits(Sd0)
    end,
    Init = case al_truthy(Partial) of
        true -> xa_avl_put("__xif_partial_fields", true, nil);
        false -> nil
    end,
    Seed = xa_mac_seed_metas(Ifm, Init, nil),
    Alltp = al_cdr(xa_avl_get("__all_tparams", Seed)),
    Stbl = xa_mac_collect_bodies(Sd, xa_mac_collect_hdrs(Sd, Seed, Alltp)),
    Exp = xa_mac_expand_top_loop(Sd, Stbl, [1], nil),
    Sdmetas = xa_xif_pick(Exp, ["__xa_struct_meta", "__xa_data_meta"], nil),
    Metas = xa_append_fast(Tmetas, Sdmetas),
    Mod1 = xa_scan_pre_metas(Sdmetas, xa_cmod_new()),
    Tt = xa_cmod_typtbl(Mod1),
    Stypes = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    Gdefs = xa_xif_pick(Exp, ["defun"], nil),
    _Rsv = xa_xao_chk_reserved_defs(xa_append_fast(Mforms, Gdefs)),
    Udefs = xa_xif_pick(Mforms, ["def", "defun"], nil),
    R1 = xa_xif_sig_lines(Gdefs, Stypes, true, nil, nil),
    R2 = xa_xif_sig_lines(Udefs, Stypes, nil, al_cdr(R1), al_car(R1)),
    Trigs0 = xa_xif_def_triggers(Gdefs, xa_xif_meta_triggers(Metas, nil)),
    Mtrig = xa_xif_mod_triggers(Forms0, nil, Trigs0),
    Trigs = xa_xif_slash_mod_triggers(Trigs0, al_car(Mtrig), al_cdr(Mtrig)),
    Tline = xa_join_rev(al_cons("\n", xa_xif_join_names(Trigs, ["T"]))),
    Mlines = xa_xif_meta_lines(Metas, nil),
    xa_join_rev(xa_rev_prepend(lists:reverse(al_car(R2)), xa_rev_prepend(lists:reverse(Mlines), [Tline, "XIF1\n"]))).

%% Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
%% Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
xa_xif_item_kind_p(It, Kind) ->
    ((is_list(It) andalso It =/= []) andalso
        is_atom(al_car(It)) andalso
        (string:lowercase(al_str(al_car(It))) =:= Kind)).

%% Extract the list of raw `__xa_struct_meta`/`__xa_data_meta` forms from XIF interface items.
xa_xif_pick_item_metas(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Items),
            xa_xif_pick_item_metas(
                al_cdr(Items),
                case al_truthy(xa_xif_item_kind_p(It, "xif-meta")) of
                    true -> al_cons(al_nth(1, It), Acc);
                    false -> Acc
                end
            )
    end.

%% Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map.
xa_xif_record_xu(Name, Pu, Mod) ->
    Umask = xa_xao_pu_mask(Pu, 0, 0),
    case (Umask > 0) of
        true ->
            K = (" ?xu " ++ string:lowercase(Name)),
            Nglobs = xa_sb_put(K, Umask, xa_cmod_xcmglobs(Mod)),
            xa_cmod_upd(Mod, ':globs', Nglobs);
        false -> Mod
    end.

%% Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
xa_xif_raw_has_param_p(Stk, Stypes) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((is_list(X) andalso X =/= []) andalso is_atom(al_car(X)) andalso al_pairp(al_cdr(X))) of
                true -> Hs = string:lowercase(al_str(al_car(X))),
                case ((Hs =:= "vec") orelse
                    (Hs =:= "!vec") orelse
                    (Hs =:= "list") orelse
                    (Hs =:= "pvec") orelse
                    (Hs =:= "map") orelse
                    (Hs =:= "!map") orelse
                    (Hs =:= "pair") orelse
                    (Hs =:= "slice") orelse
                    (Hs =:= "fn") orelse
                    (Hs =:= "?") orelse
                    (Hs =:= "tuple") orelse
                    (Hs =:= "future") orelse
                    (Hs =:= "values")) of
                    true -> true;
                    false -> case (Hs =:= "struct") of
                        true -> xa_xif_raw_has_param_p(Rem, Stypes);
                        false -> Tm = case (Stypes =:= nil orelse Stypes =:= []) of
                            true -> nil;
                            false -> xa_sb_get_val((" ?typmeta:" ++ Hs), Stypes)
                        end,
                        case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_nth(0, Tm) > 0)) of
                            true -> true;
                            false -> xa_xif_raw_has_param_p(xa_rev_prepend(al_cdr(X), Rem), Stypes)
                        end
                    end
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_xif_raw_has_param_p([al_car(X) | al_cons(al_cdr(X), Rem)], Stypes);
                    false -> xa_xif_raw_has_param_p(Rem, Stypes)
                end
            end
    end.

%% Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed).
xa_xif_record_gfn(Fname, Rawptypes, Rawret, Hasret, Fntps, NeedGen, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    Ft = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(Tt)
    end,
    St0 = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    St1 = case ((al_truthy(NeedGen) orelse (not (Fntps =:= nil orelse Fntps =:= []))) andalso
        ((St0 =:= nil orelse St0 =:= []) orelse al_null(xa_sb_get(" ?has_gen", St0)))) of
        true -> xa_sb_put(" ?has_gen", true, St0);
        false -> St0
    end,
    case ((St1 =:= nil orelse St1 =:= []) orelse al_null(xa_sb_get(" ?has_gen", St1))) of
        true -> Mod;
        false ->
            St2 = xa_sb_put(
                (" ?gfn:" ++ Fname),
                al_cons(Rawptypes, case al_truthy(Hasret) of
                    true -> Rawret;
                    false -> nil
                end),
                St1
            ),
            St3 = case (Fntps =:= nil orelse Fntps =:= []) of
                true -> St2;
                false -> xa_sb_put((" ?gfntp:" ++ Fname), Fntps, St2)
            end,
            xa_cmod_set_typtbl(Mod, [Ft, St3])
    end.

%% Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
%% (strictly: an unknown bare name is not assumed to be a struct).
xa_xif_type_known_p(Rawt, Stypes, Fntpset) ->
    xa_is_type_expr_loop([[Rawt]], Stypes, true, Fntpset, true, true).

%% Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
%% struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
%% an alias name as a struct.
xa_xif_chk_known_type(Rawt, Stypes, Fntpset, Name) ->
    case al_truthy(xa_xif_type_known_p(Rawt, Stypes, Fntpset)) of
        true -> true;
        false -> error(("Link error: interface of " ++ (Name ++ (" references unknown type " ++ xa_std_format_sexp(Rawt)))))
    end.

%% Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a legacy string-spelled type
%% (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
xa_xif_sanitize_params(Ps, Stypes, Fntpset, Name, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            case al_null(((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)))) of
                true -> xa_xif_sanitize_params(al_cdr(Ps), Stypes, Fntpset, Name, al_cons(P, Acc));
                false -> case is_list(al_nth(1, P)) of
                    true -> xa_xif_sanitize_params(al_cdr(Ps), Stypes, Fntpset, Name, al_cons(al_car(P), Acc));
                    false -> _Ok = xa_xif_chk_known_type(al_nth(1, P), Stypes, Fntpset, Name),
                    xa_xif_sanitize_params(al_cdr(Ps), Stypes, Fntpset, Name, al_cons(P, Acc))
                end
            end
    end.

%% Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module.
xa_xif_apply_sig_if(Name, Stub0, Ifm, Mod) ->
    Stub = case (Ifm =:= nil orelse Ifm =:= []) of
        true -> Stub0;
        false ->
            Ex = xa_expand_type_aliases_if([Stub0], Ifm),
            case (is_list(Ex) andalso Ex =/= []) of
                true -> al_car(Ex);
                false -> Stub0
            end
    end,
    Tt0 = xa_cmod_typtbl(Mod),
    Stypes = case (Tt0 =:= nil orelse Tt0 =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt0))
    end,
    Hdr = case al_pairp(al_cdr(Stub)) of
        true -> al_nth(1, Stub);
        false -> nil
    end,
    Isgenfn = (is_list(Hdr) andalso Hdr =/= []),
    Hinfo = case al_truthy(Isgenfn) of
        true -> xa_parse_fn_hdr(Hdr, "Function error");
        false -> nil
    end,
    Fntps = case al_truthy(Isgenfn) of
        true -> al_nth(2, Hinfo);
        false -> nil
    end,
    Fneff = case al_truthy(Isgenfn) of
        true -> al_nth(3, Hinfo);
        false -> nil
    end,
    Fntpset = case (Fntps =:= nil orelse Fntps =:= []) of
        true -> nil;
        false -> xa_str_list_to_avl(Fntps, nil)
    end,
    Effset = case (Fneff =:= nil orelse Fneff =:= []) of
        true -> nil;
        false -> xa_str_list_to_avl(Fneff, nil)
    end,
    Rawparams = al_nth(2, Stub),
    Pu = xa_parse_param_uniques(Rawparams, nil, nil),
    Params = xa_xif_sanitize_params(Rawparams, Stypes, Fntpset, Name, nil),
    Pr = xa_parse_typed_params_tp(Params, Stypes, Fntpset, nil, nil, nil, nil, nil),
    Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(Stub)))),
    Rawret0 = case al_truthy(al_car(Sig)) of
        true -> al_car(xa_split_ret_refinement_tp(al_nth(1, Sig), Stypes, true, Fntpset));
        false -> nil
    end,
    RetOk = case al_truthy(al_car(Sig)) of
        true ->
            case (not is_list(Rawret0)) of
                true ->
                    xa_xif_chk_known_type(Rawret0, Stypes, Fntpset, Name);
                false -> nil
            end;
        false -> nil
    end,
    Rawret = case al_truthy(RetOk) of
        true -> Rawret0;
        false -> nil
    end,
    Rtype = case al_truthy(RetOk) of
        true -> xa_norm_type_val_in(Rawret, Stypes, true, Fntpset, true);
        false -> 0
    end,
    Runiq = case (al_truthy(al_car(Sig)) andalso al_truthy(xa_type_is_unique_p(Rawret0))) of
        true -> xa_type_unique_base(Rawret0);
        false -> nil
    end,
    Sname = case al_truthy(Isgenfn) of
        true -> al_str(al_car(Hdr));
        false -> case is_atom(Hdr) of
            true -> al_str(Hdr);
            false -> Name
        end
    end,
    Rawptypes = al_nth(4, Pr),
    _Effok = xa_validate_fn_type_effs(
        case al_truthy(RetOk) of
            true -> al_cons(Rawret, Rawptypes);
            false -> Rawptypes
        end,
        Effset
    ),
    Cres = case al_truthy(al_nth(2, Sig)) of
        true -> xa_parse_fn_cap_spec_in(al_nth(3, Sig), Effset);
        false -> nil
    end,
    Fneffdecl = case (Cres =:= nil orelse Cres =:= []) of
        true -> nil;
        false -> al_nth(1, Cres)
    end,
    NeedGen = case Isgenfn of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (Fneff =:= nil orelse Fneff =:= [])) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not (Fneffdecl =:= nil orelse Fneffdecl =:= [])) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_xif_raw_has_param_p(
                                case al_truthy(RetOk) of
                                    true -> al_cons(Rawret, Rawptypes);
                                    false -> Rawptypes
                                end,
                                Stypes
                            )
                    end
            end
    end,
    Mod1 = xa_xif_record_xu(
        Name,
        al_car(Pu),
        xa_scan_record_fnmeta(Sname, al_cons(al_cdr(Pu), al_car(Pu)), Runiq, nil, Mod)
    ),
    Mod2 = xa_xif_put_extft(Name, al_nth(1, Pr), Rtype, al_nth(2, Pr), Mod1),
    Mod3 = case (Sname =:= Name) of
        true -> Mod2;
        false -> xa_xif_put_extft(Sname, al_nth(1, Pr), Rtype, al_nth(2, Pr), Mod2)
    end,
    Mod4 = xa_xif_record_gfn(Name, Rawptypes, Rawret, RetOk, Fntps, NeedGen, Mod3),
    Mod5 = case (Sname =:= Name) of
        true -> Mod4;
        false -> xa_xif_record_gfn(Sname, Rawptypes, Rawret, RetOk, Fntps, NeedGen, Mod4)
    end,
    Mod6 = xa_scan_record_fneff(Name, Fneff, Fneffdecl, Mod5),
    case (Sname =:= Name) of
        true -> Mod6;
        false -> xa_scan_record_fneff(Sname, Fneff, Fneffdecl, Mod6)
    end.

%% Wrapper registering a single `xif-sig` stub without sibling type-alias metas.
xa_xif_apply_sig(Name, Stub, Mod) ->
    xa_xif_apply_sig_if(Name, Stub, nil, Mod).

%% Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table.
xa_xif_put_extft(Name, Ptypes, Rtype, Hastyp, Mod) ->
    case (al_truthy(Hastyp) orelse (not (Rtype =:= 0))) of
        true ->
            Tt = xa_cmod_typtbl(Mod),
            Ft = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(Tt)
            end,
            St = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(al_cdr(Tt))
            end,
            Old = begin
                H = xa_sb_get(" ?extft", St),
                case (H =:= nil orelse H =:= []) of
                    true -> nil;
                    false -> al_cdr(H)
                end
            end,
            xa_cmod_set_typtbl(
                Mod,
                [Ft, xa_sb_put(" ?extft", al_cons([Name | al_cons(Ptypes, Rtype)], Old), St)]
            );
        false -> Mod
    end.

%% Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
%% `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
xa_xif_apply_sigs_loop(Items, Ifm, Mod) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Mod;
        false ->
            It = al_car(Items),
            case al_truthy(xa_xif_item_kind_p(It, "xif-sig")) of
                true -> xa_xif_apply_sigs_loop(
                    al_cdr(Items),
                    Ifm,
                    xa_xif_apply_sig_if(al_nth(1, It), al_nth(3, It), Ifm, Mod)
                );
                false -> case al_truthy(xa_xif_item_kind_p(It, "xif-ustd")) of
                    true -> xa_xif_apply_sigs_loop(al_cdr(Items), Ifm, xa_scan_pre_mark_user_std(al_nth(1, It), Mod));
                    false -> xa_xif_apply_sigs_loop(al_cdr(Items), Ifm, Mod)
                end
            end
    end.

%% Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types.
xa_xif_stub_raw_types(Stub) ->
    Ps = case al_pairp(al_cdr(al_cdr(Stub))) of
        true -> al_nth(2, Stub);
        false -> nil
    end,
    Sig = xa_split_defun_sig(
        case al_pairp(al_cdr(al_cdr(Stub))) of
            true -> al_cdr(al_cdr(al_cdr(Stub)));
            false -> nil
        end
    ),
    Pts = xa_xif_param_raw_types(Ps, nil),
    case (al_truthy(al_car(Sig)) andalso (not is_list(al_nth(1, Sig)))) of
        true -> al_cons(al_nth(1, Sig), Pts);
        false -> Pts
    end.

%% Collects the declared raw types of a stub parameter list (non-string annotations only).
xa_xif_param_raw_types(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_pairp(al_cdr(al_car(Ps))) andalso
            (not is_list(al_nth(1, al_car(Ps))))) of
            true -> xa_xif_param_raw_types(al_cdr(Ps), al_cons(al_nth(1, al_car(Ps)), Acc));
            false -> xa_xif_param_raw_types(al_cdr(Ps), Acc)
        end
    end.

%% Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
%% whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
xa_xif_sigs_need_gen_p(Items, Ifm, Stypes) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> nil;
        false ->
            It = al_car(Items),
            case al_truthy(xa_xif_item_kind_p(It, "xif-sig")) of
                true ->
                    Stub0 = al_nth(3, It),
                    Stub = case (Ifm =:= nil orelse Ifm =:= []) of
                        true -> Stub0;
                        false ->
                            Ex = xa_expand_type_aliases_if([Stub0], Ifm),
                            case (is_list(Ex) andalso Ex =/= []) of
                                true -> al_car(Ex);
                                false -> Stub0
                            end
                    end,
                    Hdr = case al_pairp(al_cdr(Stub)) of
                        true -> al_nth(1, Stub);
                        false -> nil
                    end,
                    case ((is_list(Hdr) andalso Hdr =/= []) orelse
                        al_truthy(xa_xif_raw_has_param_p(xa_xif_stub_raw_types(Stub), Stypes))) of
                        true -> true;
                        false -> xa_xif_sigs_need_gen_p(al_cdr(Items), Ifm, Stypes)
                    end;
                false -> xa_xif_sigs_need_gen_p(al_cdr(Items), Ifm, Stypes)
            end
    end.

%% Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
%% BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
xa_xif_pre_mark_gen(Items, Ifm, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    St = case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> al_car(al_cdr(Tt))
    end,
    case ((not (St =:= nil orelse St =:= [])) andalso al_truthy(xa_sb_has_p(" ?has_gen", St))) of
        true -> Mod;
        false -> case al_truthy(xa_xif_sigs_need_gen_p(Items, Ifm, St)) of
            true -> xa_scan_pre_mark_gen(Mod);
            false -> Mod
        end
    end.

%% Apply all `xif-sig` items from sibling modules before scanning and type-checking the current XAO unit.
xa_xif_apply_sigs(Items, Mod) ->
    xa_xif_apply_sigs_loop(Items, xa_xif_pick_item_metas(Items, nil), Mod).

%% Expand built-in macros (`struct`/`data`/type aliases) against sibling metas, enforce reserved stdlib names on
%% expanded defs (unless compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
xa_xif_scan_unit(Forms, Objid, Items, Ifm, Mod) ->
    _Pchk = xa_check_pure_syntax(Forms),
    _Nchk = xa_mod_chk_nested_modimp(Forms),
    Mforms = case al_truthy(xa_mod_has_forms_p(Forms)) of
        true -> xa_expand_modules_if(Forms, Ifm);
        false -> Forms
    end,
    Xforms = xa_expand_macros_seeded(Mforms, Ifm),
    _Rsv = case (Objid =:= "std_") of
        true -> true;
        false -> xa_xao_chk_reserved_defs(Xforms)
    end,
    AliasMetas = xa_append_fast(Ifm, xa_ta_own_metas(Mforms, Ifm)),
    _Th1 = Mod,
    _Th2 = xa_scan_pre_metas(Ifm, _Th1),
    _Th3 = xa_xif_pre_mark_gen(Items, AliasMetas, _Th2),
    _Th4 = xa_scan_pre_metas(Xforms, _Th3),
    _Th5 = xa_scan_top_raw(Xforms, _Th4),
    xa_xif_apply_sigs_loop(Items, AliasMetas, _Th5).

%% Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing.
% -spec xa_uxd_ws_p(integer()) -> boolean().
xa_uxd_ws_p(Ch) ->
    ((Ch =:= 32) orelse (Ch =:= 9) orelse (Ch =:= 13)).

%% Advance an index past leading horizontal whitespace in a daemon manifest line.
% -spec xa_uxd_skip_ws_l(string(), integer(), integer()) -> integer().
xa_uxd_skip_ws_l(S, I, End) ->
    case (I >= End) of
        true -> I;
        false -> case al_truthy(xa_uxd_ws_p(al_at(S, I))) of
            true -> xa_uxd_skip_ws_l(S, (I + 1), End);
            false -> I
        end
    end.

%% Trim trailing horizontal whitespace from a daemon manifest line.
% -spec xa_uxd_trim_ws_r(string(), integer(), integer()) -> integer().
xa_uxd_trim_ws_r(S, L0, I) ->
    case (I =< L0) of
        true -> I;
        false -> case al_truthy(xa_uxd_ws_p(al_at(S, (I - 1)))) of
            true -> xa_uxd_trim_ws_r(S, L0, (I - 1));
            false -> I
        end
    end.

%% Join a base directory and relative file path for daemon manifest resolution.
% -spec xa_uxd_join_path(string(), string()) -> string().
xa_uxd_join_path(Dir, Rel) ->
    case (Dir =:= ".") of
        true -> Rel;
        false -> case (Dir =:= "/") of
            true -> ("/" ++ Rel);
            false -> (Dir ++ ("/" ++ Rel))
        end
    end.

%% Check via `sys-stat` whether a path exists and is a regular non-directory file.
% !caps: !fs-ro
xa_uxd_regfile_p(P) ->
    St = sys_stat(P),
    case (St =:= nil orelse St =:= []) of
        true -> nil;
        false -> al_null(al_nth(3, St))
    end.

%% Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files.
% !caps: !fs-ro
xa_uxd_man_loop(Text, Pos, N, Mdir, Acc) ->
    case (Pos >= N) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            Nl = string_find(Text, "\n", Pos),
            RawEnd = case (Nl < 0) of
                true -> N;
                false -> Nl
            end,
            Nxt = case (Nl < 0) of
                true -> N;
                false -> (Nl + 1)
            end,
            L0 = xa_uxd_skip_ws_l(Text, Pos, RawEnd),
            L1 = xa_uxd_trim_ws_r(Text, L0, RawEnd),
            case ((L0 >= L1) orelse (al_at(Text, L0) =:= 35)) of
                true -> xa_uxd_man_loop(Text, Nxt, N, Mdir, Acc);
                false ->
                    Entry = al_sub(Text, L0, L1),
                    Fpath = case (al_at(Entry, 0) =:= 47) of
                        true -> Entry;
                        false -> xa_uxd_join_path(Mdir, Entry)
                    end,
                    case al_null(xa_uxd_regfile_p(Fpath)) of
                        true -> al_cons(nil, ("manifest entry not found: " ++ Entry));
                        false ->
                            Pforms = xa_std_parse_lisp(read_file(Fpath)),
                            xa_uxd_man_loop(Text, Nxt, N, Mdir, xa_rev_prepend(Pforms, Acc))
                    end
            end
    end.

%% Load and parse all source files listed in a compiler-daemon manifest file.
% !caps: !fs-ro
xa_uxd_read_manifest(Mpath, Cwd) ->
    case al_null(xa_uxd_regfile_p(Mpath)) of
        true -> al_cons(nil, ("manifest file not found: " ++ Mpath));
        false ->
            Text = read_file(Mpath),
            xa_uxd_man_loop(Text, 0, al_len(Text), Cwd, nil)
    end.

%% Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed.
% -spec xa_uxd_one_line_loop(string(), integer(), integer(), xa_comp_str_list()) -> string().
xa_uxd_one_line_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> xa_join_rev(Acc);
        false ->
            C = al_at(S, I),
            P = case ((C =:= 10) orelse (C =:= 13)) of
                true -> " ";
                false -> al_sub(S, I, (I + 1))
            end,
            xa_uxd_one_line_loop(S, (I + 1), N, al_cons(P, Acc))
    end.

%% Sanitize an arbitrary message string into a single-line daemon response.
% -spec xa_uxd_one_line(string()) -> string().
xa_uxd_one_line(S) ->
    xa_uxd_one_line_loop(S, 0, al_len(S), nil).

%% Write a bounded-timeout reply to a client Unix socket fd and close it.
% !caps: !net
xa_uxd_reply_close(Cfd, Msg) ->
    _ = unix_write_bounded(Cfd, Msg, 2000),
    unix_close(Cfd).

%% Verify a single capability token requested for daemon eval is empty or `none`.
% -spec xa_uxd_eval_cap_safe_p(string()) -> boolean().
xa_uxd_eval_cap_safe_p(C) ->
    ((C =:= "") orelse (C =:= "none")).

%% Verify every comma-separated capability token in a daemon eval request is safe (`none`).
% -spec xa_uxd_eval_caps_list_ok_p(xa_comp_str_list()) -> boolean().
xa_uxd_eval_caps_list_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xa_uxd_eval_cap_safe_p(al_car(Xs))) of
            true -> xa_uxd_eval_caps_list_ok_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Reject any daemon `(eval ...)` request asking for capabilities beyond `none`.
xa_uxd_eval_caps_ok_p(Caps) ->
    case (Caps =:= nil orelse Caps =:= []) of
        true -> true;
        false -> case is_list(Caps) of
            true -> case ((Caps =:= "") orelse (Caps =:= "none")) of
                true -> true;
                false -> xa_uxd_eval_caps_list_ok_p(xa_split_comma(Caps))
            end;
            false -> nil
        end
    end.

%% Check that a daemon compile request path is a non-empty absolute path starting with `/`.
xa_uxd_absolute_path_p(Path) ->
    (is_list(Path) andalso (al_len(Path) > 0) andalso (al_at(Path, 0) =:= 47)).

%% Backend a `compile-v2` request selects: its optional 15th element ("elf" or "air-m4b"), "elf" for the 13- and
%% 14-element forms, or nil for any other value.
xa_uxd_req_backend(Req) ->
    B = xa_nth_safe(14, Req),
    case ((B =:= nil orelse B =:= []) orelse (B =:= "elf")) of
        true -> "elf";
        false -> case (B =:= "air-m4b") of
            true -> "air-m4b";
            false -> nil
        end
    end.

%% Validate a 13-, 14- or 15-element `compile-v2` daemon request (compiler binary fingerprint, a backend this daemon
%% serves: `elf` needs the legacy daemon, `legacy-p`) and read/parse its source or manifest.
% !caps: !fs
xa_uxd_read_compile_req(Req, Fingerprint, LegacyP) ->
    Rlen = xa_list_len(Req),
    Backend = xa_uxd_req_backend(Req),
    case (((not (Rlen =:= 13)) andalso (not (Rlen =:= 14)) andalso (not (Rlen =:= 15))) orelse
        (not (al_nth(11, Req) =:= Fingerprint))) of
        true -> al_cons(nil, "bad compile request or compiler identity mismatch");
        false -> case (Backend =:= nil orelse Backend =:= []) of
            true -> al_cons(nil, "unsupported compile backend");
            false -> case ((Backend =:= "elf") andalso (not al_truthy(LegacyP))) of
                true -> al_cons(nil, "backend elf unavailable: this daemon serves --backend air-m4b only");
                false -> SrcPath = al_nth(1, Req),
                OutPath = al_nth(2, Req),
                IsMan = al_nth(9, Req),
                case (al_null(xa_uxd_absolute_path_p(SrcPath)) orelse
                    al_null(xa_uxd_absolute_path_p(OutPath)) orelse
                    al_null(xa_uxd_absolute_path_p(al_nth(12, Req)))) of
                    true -> al_cons(nil, "bad compile paths");
                    false -> case al_truthy(IsMan) of
                        true -> xa_uxd_read_manifest(SrcPath, al_nth(12, Req));
                        false -> case al_null(xa_uxd_regfile_p(SrcPath)) of
                            true -> al_cons(nil, "file not found");
                            false -> al_cons(true, xa_std_parse_lisp(read_file(SrcPath)))
                        end
                    end
                end
            end
        end
    end.

%% Compile pre-macro-expanded forms for a daemon `compile-v2` request against the cached runtime prefix and write the ELF output.
% !caps: !fs
xa_uxd_handle_compile_pre(Forms, Req, Pfx) ->
    OutPath = al_nth(2, Req),
    Caps = al_nth(3, Req),
    Shk = al_nth(4, Req),
    Pure = al_nth(5, Req),
    O2 = al_nth(6, Req),
    Contracts = al_nth(7, Req),
    TraceFn = al_nth(8, Req),
    Prof = al_nth(10, Req),
    TcRaw = xa_nth_safe(13, Req),
    StrictTc = (TcRaw =:= strict),
    NoTc = ((not al_truthy(StrictTc)) andalso (not (TcRaw =:= nil orelse TcRaw =:= []))),
    Cspec = case (Caps =:= nil orelse Caps =:= []) of
        true -> nil;
        false -> xa_parse_caps_spec(Caps)
    end,
    Tfn = case (is_list(TraceFn) andalso (al_len(TraceFn) > 0)) of
        true -> TraceFn;
        false -> nil
    end,
    Cflags0 = case (al_truthy(Contracts) orelse
        (not (Cspec =:= nil orelse Cspec =:= [])) orelse
        (not (Tfn =:= nil orelse Tfn =:= []))) of
        true -> [Contracts, Cspec, nil, Tfn];
        false -> nil
    end,
    Cflags = xa_cflags_with_tc(Cflags0, NoTc, StrictTc),
    Packed = xa_compile_stream_opts3_pre(Forms, Pfx, Shk, Prof, Pure, O2, Cflags),
    _ = xa_write_elf_raw(OutPath, Packed),
    ("OK " ++ (al_str(al_car(Packed)) ++ "\n")).

%% Compile pre-macro-expanded forms for an `air-m4b` daemon request through the portable M4b pipeline (request caps,
%% shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold `alien --backend air-m4b` build) and write the ELF.
% !caps: (!jit !try !fs)
xa_uxd_handle_compile_air(Forms, Req) ->
    Caps = al_nth(3, Req),
    TraceFn = al_nth(8, Req),
    Tfn = case (is_list(TraceFn) andalso (al_len(TraceFn) > 0)) of
        true -> TraceFn;
        false -> nil
    end,
    TcRaw = xa_nth_safe(13, Req),
    TcMode = case (TcRaw =:= strict) of
        true -> strict;
        false -> case (not (TcRaw =:= nil orelse TcRaw =:= [])) of
            true -> true;
            false -> nil
        end
    end,
    Cmod = xa_air_prep_cmod_tc(
        Forms,
        case (Caps =:= nil orelse Caps =:= []) of
            true -> "all";
            false -> Caps
        end,
        al_nth(4, Req),
        al_nth(10, Req),
        al_nth(5, Req),
        al_nth(6, Req),
        al_nth(7, Req),
        Tfn,
        true,
        TcMode,
        true
    ),
    Packed = xa_compile_air_m4b_cmod_elf(Cmod, al_nth(10, Req)),
    _ = xa_write_elf_raw(al_nth(2, Req), Packed),
    ("OK " ++ (al_str(al_car(Packed)) ++ "\n")).

%% Error payload of a failed `xa-try` (or an error message) as text.
xa_uxd_err_text(V) ->
    case is_list(V) of
        true -> V;
        false -> format_sexp(V)
    end.

%% Single-line `ERR <msg>` daemon reply for an error payload.
xa_uxd_err_line(V) ->
    ("ERR " ++ (xa_uxd_one_line(xa_uxd_err_text(V)) ++ "\n")).

%% Compile a prepared `air-m4b` request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line.
% !caps: (!jit !try !fs)
xa_uxd_compile_air_reply(Req, Forms) ->
    Res = al_try(fun() -> xa_uxd_handle_compile_air(Forms, Req) end),
    case (al_at(Res, 0) =:= ok) of
        true -> al_at(Res, 1);
        false -> xa_uxd_err_line(al_at(Res, 1))
    end.

%% Compile a prepared `elf` request against the legacy runtime prefix `pfx` (built under `xa-try` on the first `elf`
%% request), reply, and return the prefix boxed in a list so the daemon keeps it warm for later `elf` requests.
% !caps: (!try !fs !net)
xa_uxd_compile_elf_reply(Cfd, Req, Forms, Pfx) ->
    Pres = case (Pfx =:= nil orelse Pfx =:= []) of
        true -> al_try(fun() -> xa_rt_stream_prefix() end);
        false -> al_vec([ok, Pfx])
    end,
    case (not (al_at(Pres, 0) =:= ok)) of
        true ->
            _ = xa_uxd_reply_close(Cfd, xa_uxd_err_line(al_at(Pres, 1))),
            [nil];
        false ->
            P = al_at(Pres, 1),
            Res = al_try(fun() -> xa_uxd_handle_compile_pre(Forms, Req, P) end),
            _ = xa_uxd_reply_close(
                Cfd,
                case (al_at(Res, 0) =:= ok) of
                    true -> al_at(Res, 1);
                    false -> xa_uxd_err_line(al_at(Res, 1))
                end
            ),
            [P]
    end.

%% Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`).
xa_uxd_eval_parse(Req) ->
    Rlen = xa_list_len(Req),
    case ((not (Rlen =:= 7)) andalso (not (Rlen =:= 8))) of
        true -> al_cons(nil, "bad eval request");
        false ->
            FormsRaw = al_nth(1, Req),
            FnName = al_nth(2, Req),
            ArgsRaw = al_nth(3, Req),
            Caps = al_nth(4, Req),
            MbRaw = al_nth(5, Req),
            MsRaw = al_nth(6, Req),
            TcRaw = xa_nth_safe(7, Req),
            TcMode = case (TcRaw =:= strict) of
                true -> strict;
                false -> case (not (TcRaw =:= nil orelse TcRaw =:= [])) of
                    true -> true;
                    false -> nil
                end
            end,
            case al_null(is_list(FnName)) of
                true -> al_cons(nil, "bad eval fn name");
                false -> case al_null(xa_uxd_eval_caps_ok_p(Caps)) of
                    true -> al_cons(nil, "eval daemon forbids requested capability");
                    false -> MaxBytes = case (is_number(MbRaw) andalso (MbRaw > 0)) of
                        true ->
                            case (MbRaw > 67108864) of
                                true -> 67108864;
                                false -> MbRaw
                            end;
                        false -> 1048576
                    end,
                    MaxSteps = case (is_number(MsRaw) andalso (MsRaw > 0)) of
                        true ->
                            case (MsRaw > 10000000) of
                                true -> 10000000;
                                false -> MsRaw
                            end;
                        false -> 1000000
                    end,
                    Forms = case is_list(FormsRaw) of
                        true -> xa_std_parse_lisp(FormsRaw);
                        false -> FormsRaw
                    end,
                    Args = case is_list(ArgsRaw) of
                        true ->
                            case ((ArgsRaw =:= "") orelse (ArgsRaw =:= "()")) of
                                true -> nil;
                                false ->
                                    Ap = xa_std_parse_lisp(ArgsRaw),
                                    case (Ap =:= nil orelse Ap =:= []) of
                                        true -> nil;
                                        false -> al_car(Ap)
                                    end
                            end;
                        false -> ArgsRaw
                    end,
                    [true | [
    Forms,
    FnName,
    Args,
    case (Caps =:= nil orelse Caps =:= []) of
        true -> "none";
        false -> Caps
    end,
    MaxBytes,
    MaxSteps,
    TcMode
]]
                end
            end
    end.

%% Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`.
% !caps: !jit
xa_uxd_run_eval(Line) ->
    Parsed = xa_std_parse_lisp(Line),
    case (al_null(al_pairp(al_car(Parsed))) orelse
        al_truthy(al_cdr(Parsed)) orelse
        (not (al_car(al_car(Parsed)) =:= eval))) of
        true -> "ERR bad eval request";
        false ->
            P = xa_uxd_eval_parse(al_car(Parsed)),
            case al_null(al_car(P)) of
                true -> ("ERR " ++ al_cdr(P));
                false ->
                    Spec = al_cdr(P),
                    Res = xa_jit_sandbox(
                        al_nth(0, Spec),
                        al_nth(1, Spec),
                        al_nth(2, Spec),
                        al_nth(3, Spec),
                        al_nth(4, Spec),
                        al_nth(5, Spec)
                    ),
                    case (al_at(Res, 0) =:= ok) of
                        true -> ("OK " ++ xa_uxd_one_line(format_sexp(al_at(Res, 1))));
                        false ->
                            Value = al_at(Res, 1),
                            ("ERR " ++ xa_uxd_one_line(
    case is_list(Value) of
        true -> Value;
        false -> format_sexp(Value)
    end
))
                    end
            end
    end.

%% Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin.
% !caps: (!io !jit)
xa_uxd_eval_worker() ->
    xa_uxd_run_eval(read_line()).

%% Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`).
% -spec xa_uxd_eval_tc_mode(string()) -> any().
xa_uxd_eval_tc_mode(Line) ->
    Pres = xa_std_parse_lisp_try(Line),
    case (not (al_at(Pres, 0) =:= ok)) of
        true -> nil;
        false ->
            Parsed = al_at(Pres, 1),
            case (al_pairp(al_car(Parsed)) andalso
                al_null(al_cdr(Parsed)) andalso
                (al_car(al_car(Parsed)) =:= eval)) of
                true ->
                    V = xa_nth_safe(7, al_car(Parsed)),
                    case (V =:= strict) of
                        true -> strict;
                        false -> case (not (V =:= nil orelse V =:= [])) of
                            true -> true;
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% Inspect a raw daemon `(eval ...)` wire line to check whether its optional 8th element requests `--no-typecheck`.
% -spec xa_uxd_eval_no_tc_p(string()) -> boolean().
xa_uxd_eval_no_tc_p(Line) ->
    (xa_uxd_eval_tc_mode(Line) =:= true).

%% Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely.
% !caps: (!exec !net)
% -spec xa_uxd_handle_eval(any(), string()) -> any().
xa_uxd_handle_eval(Cfd, Line) ->
    Tcm = xa_uxd_eval_tc_mode(Line),
    Cmd = case (Tcm =:= strict) of
        true -> "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker";
        false -> case (not (Tcm =:= nil orelse Tcm =:= [])) of
            true -> "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker";
            false -> "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker"
        end
    end,
    Res = sys_exec(["/bin/sh", "-c", Cmd], (Line ++ "\n")),
    Out = al_car(al_cdr(Res)),
    case ((al_car(Res) =:= 0) andalso (al_len(Out) > 0) andalso (al_len(Out) =< 262144)) of
        true -> xa_uxd_reply_close(Cfd, (xa_uxd_one_line(Out) ++ "\n"));
        false -> xa_uxd_reply_close(Cfd, "ERR eval worker failed or exceeded a resource limit\n")
    end.

%% Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try` (`legacy-p`: this
%% daemon also serves `elf`), read its sources and expand user macros: `(t req . forms)` or `(nil . err-msg)`.
% !caps: (!try !fs !jit)
% -spec xa_uxd_prep_compile(string(), any(), any()) -> any().
xa_uxd_prep_compile(Line, Fingerprint, LegacyP) ->
    Pres = xa_std_parse_lisp_try(Line),
    case (not (al_at(Pres, 0) =:= ok)) of
        true -> al_cons(nil, "parse error");
        false ->
            Parsed = al_at(Pres, 1),
            case (not (al_pairp(al_car(Parsed)) andalso
                al_null(al_cdr(Parsed)) andalso
                (al_car(al_car(Parsed)) =:= 'compile-v2'))) of
                true -> al_cons(nil, "bad compile request");
                false ->
                    Req = al_car(Parsed),
                    Rres = al_try(fun() -> xa_uxd_read_compile_req(Req, Fingerprint, LegacyP) end),
                    case (not (al_at(Rres, 0) =:= ok)) of
                        true -> al_cons(nil, xa_uxd_err_text(al_at(Rres, 1)));
                        false -> case al_null(al_car(al_at(Rres, 1))) of
                            true -> al_cons(nil, al_cdr(al_at(Rres, 1)));
                            false -> Ures = xa_expand_user_macros_try(al_cdr(al_at(Rres, 1))),
                            case al_null(al_car(Ures)) of
                                true -> Ures;
                                false -> [true | al_cons(Req, al_cdr(Ures))]
                            end
                        end
                    end
            end
    end.

%% Handle the backend-neutral daemon commands of one request line (`(ping)`, `(identity)`, `(flavor)` (the backend the
%% daemon compiles: "elf" or "air-m4b"), `(eval ...)`, oversized and unknown requests reply and return t; `(quit)`
%% replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
% !caps: (!exec !net)
xa_uxd_dispatch_control(Cfd, Line, Fingerprint, Flavor) ->
    case (Line =:= "(ping)") of
        true -> _ = xa_uxd_reply_close(Cfd, "PONG\n"),
        true;
        false -> case (Line =:= "(identity)") of
            true -> _ = xa_uxd_reply_close(Cfd, ("PONG " ++ (Fingerprint ++ "\n"))),
            true;
            false -> case (Line =:= "(flavor)") of
                true -> _ = xa_uxd_reply_close(Cfd, ("FLAVOR " ++ (Flavor ++ "\n"))),
                true;
                false -> case (Line =:= "(quit)") of
                    true -> _ = xa_uxd_reply_close(Cfd, "BYE\n"),
                    nil;
                    false -> case (al_len(Line) > 65535) of
                        true -> _ = xa_uxd_reply_close(Cfd, "ERR daemon request too large\n"),
                        true;
                        false -> case al_truthy(string_eq_at(Line, 0, "(eval ")) of
                            true -> _ = xa_uxd_handle_eval(Cfd, Line),
                            true;
                            false -> case al_truthy(string_eq_at(Line, 0, "(compile-v2 ")) of
                                true -> compile;
                                false -> _ = xa_uxd_reply_close(Cfd, "ERR unknown command\n"),
                                true
                            end
                        end
                    end
                end
            end
        end
    end.

%% Route one portable-daemon request: control and eval commands plus `air-m4b` compiles (an `elf` compile is refused,
%% so the client falls back to a cold compile); returns nil after `(quit)`.
% !caps: (!exec !net !try !fs !jit)
xa_uxd_dispatch_air(Cfd, Line, Fingerprint) ->
    Ctl = xa_uxd_dispatch_control(Cfd, Line, Fingerprint, "air-m4b"),
    case (not (Ctl =:= compile)) of
        true -> Ctl;
        false ->
            Pr = xa_uxd_prep_compile(Line, Fingerprint, nil),
            _ = xa_uxd_reply_close(
                Cfd,
                case al_truthy(al_car(Pr)) of
                    true -> xa_uxd_compile_air_reply(al_car(al_cdr(Pr)), al_cdr(al_cdr(Pr)));
                    false -> xa_uxd_err_line(al_cdr(Pr))
                end
            ),
            true
    end.

%% Route one legacy-daemon request like `xa-uxd-dispatch-air`, also serving `elf` compiles against the lazily built
%% legacy runtime prefix `pfx`; returns nil after `(quit)`, else the (possibly new) prefix boxed in a list.
% !caps: (!exec !net !try !fs !jit)
xa_uxd_dispatch(Cfd, Line, Pfx, Fingerprint) ->
    Ctl = xa_uxd_dispatch_control(Cfd, Line, Fingerprint, "elf"),
    case (Ctl =:= nil orelse Ctl =:= []) of
        true -> nil;
        false -> case (not (Ctl =:= compile)) of
            true -> [Pfx];
            false -> Pr = xa_uxd_prep_compile(Line, Fingerprint, true),
            case al_null(al_car(Pr)) of
                true -> _ = xa_uxd_reply_close(Cfd, xa_uxd_err_line(al_cdr(Pr))),
                [Pfx];
                false -> case (xa_uxd_req_backend(al_car(al_cdr(Pr))) =:= "air-m4b") of
                    true -> _ = xa_uxd_reply_close(Cfd, xa_uxd_compile_air_reply(al_car(al_cdr(Pr)), al_cdr(al_cdr(Pr)))),
                    [Pfx];
                    false -> xa_uxd_compile_elf_reply(Cfd, al_car(al_cdr(Pr)), al_cdr(al_cdr(Pr)), Pfx)
                end
            end
        end
    end.

%% Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0.
% !caps: (!net !fs)
xa_uxd_shutdown(Lfd, SockPath) ->
    _ = unix_close(Lfd),
    _2 = sys_unlink(SockPath),
    0.

%% Accept loop of the portable warm daemon: serve one bounded request line per connection until `(quit)`.
% !caps: (!exec !net !try !fs !jit)
xa_uxd_loop_air(Lfd, SockPath, Fingerprint) ->
    Cfd = unix_accept(Lfd),
    case (Cfd =:= nil orelse Cfd =:= []) of
        true -> xa_uxd_shutdown(Lfd, SockPath);
        false ->
            Line = unix_read_line_bounded(Cfd, 65535, 2000),
            case ((Line =:= nil orelse Line =:= []) orelse (al_len(Line) =:= 0)) of
                true -> _ = unix_close(Cfd),
                xa_uxd_loop_air(Lfd, SockPath, Fingerprint);
                false -> case al_truthy(xa_uxd_dispatch_air(Cfd, Line, Fingerprint)) of
                    true -> xa_uxd_loop_air(Lfd, SockPath, Fingerprint);
                    false -> xa_uxd_shutdown(Lfd, SockPath)
                end
            end
    end.

%% Accept loop of the legacy warm daemon, threading the lazily built legacy runtime prefix `pfx` between requests.
% !caps: (!exec !net !try !fs !jit)
xa_uxd_loop(Lfd, SockPath, Pfx, Fingerprint) ->
    Cfd = unix_accept(Lfd),
    case (Cfd =:= nil orelse Cfd =:= []) of
        true -> xa_uxd_shutdown(Lfd, SockPath);
        false ->
            Line = unix_read_line_bounded(Cfd, 65535, 2000),
            case ((Line =:= nil orelse Line =:= []) orelse (al_len(Line) =:= 0)) of
                true ->
                    _ = unix_close(Cfd),
                    xa_uxd_loop(Lfd, SockPath, Pfx, Fingerprint);
                false ->
                    St = xa_uxd_dispatch(Cfd, Line, Pfx, Fingerprint),
                    case (St =:= nil orelse St =:= []) of
                        true -> xa_uxd_shutdown(Lfd, SockPath);
                        false -> xa_uxd_loop(Lfd, SockPath, al_car(St), Fingerprint)
                    end
            end
    end.

%% Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`.
% !caps: !exec
xa_uxd_self_fingerprint() ->
    Identity = sys_exec(["/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""], ""),
    case (not (al_car(Identity) =:= 0)) of
        true -> error("could not fingerprint running compiler");
        false ->
            Fp = al_car(al_cdr(Identity)),
            al_sub(Fp, 0, (al_len(Fp) - 1))
    end.

%% Portable warm compiler daemon (`alien --backend air-m4b --daemon-start`): listens on `sock-path` and serves
%% `air-m4b` compiles, evals and control requests with zero legacy x86-64 codegen.
% !caps: (!exec !net !try !fs !jit)
xa_unix_daemon_serve_air(SockPath) ->
    Fingerprint = xa_uxd_self_fingerprint(),
    Lfd = unix_listen(SockPath),
    case (Lfd =:= nil orelse Lfd =:= []) of
        true -> error(("unix-listen failed: " ++ SockPath));
        false -> xa_uxd_loop_air(Lfd, SockPath, Fingerprint)
    end.

%% Legacy warm compiler daemon (`alien --daemon-start`): like `xa-unix-daemon-serve-air`, plus `elf` compiles against
%% the legacy runtime prefix, built on the first `elf` request.
% !caps: (!exec !net !try !fs !jit)
xa_unix_daemon_serve(SockPath) ->
    Fingerprint = xa_uxd_self_fingerprint(),
    Lfd = unix_listen(SockPath),
    case (Lfd =:= nil orelse Lfd =:= []) of
        true -> error(("unix-listen failed: " ++ SockPath));
        false -> xa_uxd_loop(Lfd, SockPath, nil, Fingerprint)
    end.

%% Tail-recursive generic list filter retaining elements satisfying `pred` in original order.
% -spec xa_comp_filter_list(xa_comp_pred(A), list(A), list(A)) -> list(A).
xa_comp_filter_list(Pred, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case al_truthy(Pred(X)) of
                true -> xa_comp_filter_list(Pred, al_cdr(Xs), al_cons(X, Acc));
                false -> xa_comp_filter_list(Pred, al_cdr(Xs), Acc)
            end
    end.

%% Predicate recognizing embedded `xa-std-*` stdlib function names.
% -spec xa_comp_std_funname_p(string()) -> boolean().
xa_comp_std_funname_p(Nm) ->
    ((al_len(Nm) >= 7) andalso (al_sub(Nm, 0, 7) =:= "xa-std-")).

%% Predicate recognizing non-stdlib (user/compiler) function names.
% -spec xa_comp_user_funname_p(string()) -> boolean().
xa_comp_user_funname_p(Nm) ->
    (not al_truthy(xa_comp_std_funname_p(Nm))).

%% Filter module function names to exclude embedded `xa-std-*` stdlib functions for Lean 4 IR export.
% -spec xa_filter_user_funnames(xa_comp_str_list(), xa_comp_str_list()) -> xa_comp_str_list().
xa_filter_user_funnames(Names, Acc) ->
    xa_comp_filter_list(fun xa_comp_user_funname_p/1, Names, Acc).

%% Filter module function names to keep only embedded `xa-std-*` stdlib functions for Lean 4 IR export.
% -spec xa_filter_std_funnames(xa_comp_str_list(), xa_comp_str_list()) -> xa_comp_str_list().
xa_filter_std_funnames(Names, Acc) ->
    xa_comp_filter_list(fun xa_comp_std_funname_p/1, Names, Acc).

%% Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed).
xa_lean_nat(N) ->
    case (is_number(N) andalso (N >= 0)) of
        true -> al_str(N);
        false -> "999"
    end.

%% Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel).
xa_lean_int(N) ->
    case al_null(is_number(N)) of
        true -> "18446744073709551616";
        false -> case (N < 0) of
            true -> xa_cat3("(", al_str(N), ")");
            false -> al_str(N)
        end
    end.

%% Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed.
xa_lean_push_invalid(Op, Acc) ->
    al_cons((".invalidOp " ++ xa_lean_nat(Op)), Acc).

%% Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement.
xa_lean_push_br(Op, Lbl, Nextva, Tbl, Acc) ->
    Dst = xa_sb_get_val(Lbl, Tbl),
    case (Dst =:= nil orelse Dst =:= []) of
        true -> xa_lean_push_invalid(Op, Acc);
        false ->
            Rel = (Dst - Nextva),
            al_cons(xa_cat4(".branchRel ", xa_lean_nat(Op), " ", xa_lean_int(Rel)), Acc)
    end.

%% Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement.
xa_lean_push_br8(Op, Lbl, Nextva, Tbl, Acc) ->
    Dst = xa_sb_get_val(Lbl, Tbl),
    case (Dst =:= nil orelse Dst =:= []) of
        true -> xa_lean_push_invalid(Op, Acc);
        false ->
            Rel = (Dst - Nextva),
            al_cons(xa_cat4(".branchRel8 ", xa_lean_nat(Op), " ", xa_lean_int(Rel)), Acc)
    end.

%% Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices.
xa_lean_push_regreg(Op, Dst, Src, Acc) ->
    al_cons(xa_cat5(".regReg ", xa_lean_nat(Op), " ", xa_lean_nat(Dst), (" " ++ xa_lean_nat(Src))), Acc).

%% Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement.
xa_lean_push_regmem(Op, Reg, Base, Disp, Acc) ->
    P1 = xa_cat5(".regMem ", xa_lean_nat(Op), " ", xa_lean_nat(Reg), " "),
    al_cons(xa_cat4(P1, xa_lean_nat(Base), " ", xa_lean_int(Disp)), Acc).

%% Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
%% `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
xa_lean_push_memimm(Op, Base, Disp, Imm, Acc) ->
    P1 = xa_cat5(".memImm32 ", xa_lean_nat(Op), " ", xa_lean_nat(Base), " "),
    al_cons(xa_cat4(P1, xa_lean_int(Disp), " ", xa_lean_int(Imm)), Acc).

%% Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement.
xa_lean_push_sib(Op, Reg, Base, Idx, Scale, Disp, Acc) ->
    P1 = xa_cat5(".sibOp ", xa_lean_nat(Op), " ", xa_lean_nat(Reg), " "),
    P2 = xa_cat5(xa_lean_nat(Base), " ", xa_lean_nat(Idx), " ", xa_lean_nat(Scale)),
    al_cons(xa_cat4(P1, P2, " ", xa_lean_int(Disp)), Acc).

%% Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices.
xa_lean_push_vex(Op, Dst, Src1, Src2, Acc) ->
    P1 = xa_cat5(".vexOp ", xa_lean_nat(Op), " ", xa_lean_nat(Dst), " "),
    al_cons(xa_cat4(P1, xa_lean_nat(Src1), " ", xa_lean_nat(Src2)), Acc).

%% Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate.
xa_lean_push_veximm(Op, Dst, Src, Imm8, Acc) ->
    P1 = xa_cat5(".vexImm ", xa_lean_nat(Op), " ", xa_lean_nat(Dst), " "),
    al_cons(xa_cat4(P1, xa_lean_nat(Src), " ", xa_lean_nat(Imm8)), Acc).

%% Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction.
xa_lean_push_aluimm(Op, Dst, Imm, Acc) ->
    P1 = xa_cat5(".aluImm32 ", xa_lean_nat(Op), " ", xa_lean_nat(Dst), " "),
    al_cons((P1 ++ xa_lean_int(Imm)), Acc).

%% Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction.
xa_lean_push_shiftimm(Op, Dst, Imm, Acc) ->
    P1 = xa_cat5(".shiftImm ", xa_lean_nat(Op), " ", xa_lean_nat(Dst), " "),
    al_cons((P1 ++ xa_lean_int(Imm)), Acc).

%% Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move.
xa_lean_push_movimm(Dst, Imm, Acc) ->
    al_cons(xa_cat4(".movImm64 ", xa_lean_nat(Dst), " ", xa_lean_int(Imm)), Acc).

%% Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations.
xa_lean_inst_checks(Ins, Va, Tbl, Acc) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 21; AlCase_1 =:= 46; AlCase_1 =:= 48; AlCase_1 =:= 49; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 52; AlCase_1 =:= 53; AlCase_1 =:= 54; AlCase_1 =:= 55; AlCase_1 =:= 68; AlCase_1 =:= 75; AlCase_1 =:= 103; AlCase_1 =:= 104; AlCase_1 =:= 105 -> Acc;
        47 -> case (not al_truthy(xa_sb_has_p(al_nth(1, Ins), Tbl))) of
            true -> xa_lean_push_invalid(47, Acc);
            false -> Acc
        end;
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 22; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 28; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 37; AlCase_2 =:= 56; AlCase_2 =:= 69; AlCase_2 =:= 78; AlCase_2 =:= 139; AlCase_2 =:= 79; AlCase_2 =:= 80; AlCase_2 =:= 82; AlCase_2 =:= 83; AlCase_2 =:= 84; AlCase_2 =:= 85; AlCase_2 =:= 86; AlCase_2 =:= 87; AlCase_2 =:= 88; AlCase_2 =:= 89; AlCase_2 =:= 90; AlCase_2 =:= 91; AlCase_2 =:= 92; AlCase_2 =:= 93; AlCase_2 =:= 94; AlCase_2 =:= 99; AlCase_2 =:= 100; AlCase_2 =:= 101; AlCase_2 =:= 102; AlCase_2 =:= 116; AlCase_2 =:= 117; AlCase_2 =:= 118; AlCase_2 =:= 119; AlCase_2 =:= 132; AlCase_2 =:= 133; AlCase_2 =:= 152; AlCase_2 =:= 153; AlCase_2 =:= 154; AlCase_2 =:= 156; AlCase_2 =:= 158; AlCase_2 =:= 159; AlCase_2 =:= 160; AlCase_2 =:= 163 -> xa_lean_push_regreg(Op, al_nth(1, Ins), al_nth(2, Ins), Acc);
        AlCase_3 when AlCase_3 =:= 2; AlCase_3 =:= 14; AlCase_3 =:= 38; AlCase_3 =:= 81; AlCase_3 =:= 95; AlCase_3 =:= 97; AlCase_3 =:= 106; AlCase_3 =:= 111; AlCase_3 =:= 114; AlCase_3 =:= 121; AlCase_3 =:= 126; AlCase_3 =:= 127; AlCase_3 =:= 134; AlCase_3 =:= 135 -> xa_lean_push_regmem(Op, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        AlCase_4 when AlCase_4 =:= 3; AlCase_4 =:= 39; AlCase_4 =:= 72; AlCase_4 =:= 73; AlCase_4 =:= 74; AlCase_4 =:= 96; AlCase_4 =:= 98; AlCase_4 =:= 107; AlCase_4 =:= 115; AlCase_4 =:= 122; AlCase_4 =:= 128; AlCase_4 =:= 151 -> xa_lean_push_regmem(Op, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        4 -> xa_lean_push_movimm(al_nth(1, Ins), al_nth(2, Ins), Acc);
        142 -> xa_lean_push_memimm(142, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        5 -> xa_lean_push_br(5, al_nth(2, Ins), (Va + 6), Tbl, Acc);
        6 -> xa_lean_push_br8(6, al_nth(2, Ins), (Va + 2), Tbl, Acc);
        7 -> xa_lean_push_br(7, al_nth(1, Ins), (Va + 5), Tbl, Acc);
        8 -> xa_lean_push_br8(8, al_nth(1, Ins), (Va + 2), Tbl, Acc);
        9 -> xa_lean_push_br(9, al_nth(1, Ins), (Va + 5), Tbl, Acc);
        AlCase_5 when AlCase_5 =:= 10; AlCase_5 =:= 11; AlCase_5 =:= 12; AlCase_5 =:= 13; AlCase_5 =:= 31; AlCase_5 =:= 32; AlCase_5 =:= 33; AlCase_5 =:= 70 -> xa_lean_push_aluimm(Op, al_nth(1, Ins), al_nth(2, Ins), Acc);
        AlCase_6 when AlCase_6 =:= 15; AlCase_6 =:= 16 -> A1 = xa_lean_push_regreg(Op, al_nth(1, Ins), al_nth(1, Ins), Acc),
        xa_lean_push_br(Op, al_nth(2, Ins), (Va + 7), Tbl, A1);
        17 -> A1_1 = xa_lean_push_regreg(17, al_nth(2, Ins), al_nth(2, Ins), Acc),
        xa_lean_push_br(17, al_nth(1, Ins), (Va + 7), Tbl, A1_1);
        AlCase_7 when AlCase_7 =:= 18; AlCase_7 =:= 19; AlCase_7 =:= 57; AlCase_7 =:= 58; AlCase_7 =:= 59; AlCase_7 =:= 60; AlCase_7 =:= 61; AlCase_7 =:= 62; AlCase_7 =:= 63; AlCase_7 =:= 64; AlCase_7 =:= 65; AlCase_7 =:= 66; AlCase_7 =:= 67 -> xa_lean_push_regreg(Op, al_nth(1, Ins), al_nth(1, Ins), Acc);
        20 -> xa_lean_push_aluimm(20, 0, al_nth(1, Ins), Acc);
        AlCase_8 when AlCase_8 =:= 34; AlCase_8 =:= 35; AlCase_8 =:= 36 -> xa_lean_push_shiftimm(Op, al_nth(1, Ins), al_nth(2, Ins), Acc);
        40 -> xa_lean_push_sib(40, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), 0, xa_idx_disp(Ins), Acc);
        41 -> xa_lean_push_sib(41, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), 0, xa_idx_disp(Ins), Acc);
        42 -> xa_lean_push_sib(42, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), 2, xa_idx_disp(Ins), Acc);
        120 -> xa_lean_push_sib(120, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), 2, xa_idx_disp(Ins), Acc);
        43 -> xa_lean_push_sib(43, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), 2, xa_idx_disp(Ins), Acc);
        44 -> xa_lean_push_sib(44, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), 3, xa_idx_disp(Ins), Acc);
        45 -> xa_lean_push_sib(45, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), 3, xa_idx_disp(Ins), Acc);
        71 -> xa_lean_push_aluimm(71, al_nth(2, Ins), al_nth(1, Ins), Acc);
        76 -> xa_lean_push_regreg(76, al_nth(2, Ins), al_nth(3, Ins), Acc);
        77 -> A1_2 = xa_lean_push_regreg(77, al_nth(1, Ins), al_nth(2, Ins), Acc),
        xa_lean_push_aluimm(77, al_nth(1, Ins), al_nth(3, Ins), A1_2);
        AlCase_9 when AlCase_9 =:= 108; AlCase_9 =:= 109; AlCase_9 =:= 110; AlCase_9 =:= 113; AlCase_9 =:= 123; AlCase_9 =:= 124; AlCase_9 =:= 125; AlCase_9 =:= 129; AlCase_9 =:= 130; AlCase_9 =:= 131; AlCase_9 =:= 161; AlCase_9 =:= 162 -> xa_lean_push_vex(Op, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        AlCase_10 when AlCase_10 =:= 112; AlCase_10 =:= 155; AlCase_10 =:= 157 -> xa_lean_push_veximm(Op, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        _ -> xa_lean_push_invalid(Op, Acc)
    end.

%% Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items.
xa_lean_collect_ir_raw(Insts, Pos, Vbase, Tbl, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Sz = xa_inst_size(Ins, Pos),
            Va = al_wrap((Vbase + Pos)),
            Nacc = xa_lean_inst_checks(Ins, Va, Tbl, Acc),
            xa_lean_collect_ir_raw(al_cdr(Insts), al_wrap((Pos + Sz)), Vbase, Tbl, Nacc)
    end.

%% Collect Lean 4 `RawEncCheck` items for an IR stream in forward instruction order.
xa_lean_collect_ir_loop(Insts, Pos, Vbase, Tbl, Acc) ->
    lists:reverse(xa_lean_collect_ir_raw(Insts, Pos, Vbase, Tbl, Acc)).

%% Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime.
xa_lean_collect_rt_vex_loop(Insts, Pos, Vbase, Tbl, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Sz = xa_inst_size(Ins, Pos),
            Op = al_car(Ins),
            case (((Op >= 106) andalso (Op =< 135)) orelse
                (Op =:= 142) orelse
                ((Op >= 151) andalso (Op =< 163)) orelse
                ((Op >= 40) andalso (Op =< 45))) of
                true ->
                    Va = al_wrap((Vbase + Pos)),
                    Nacc = xa_lean_inst_checks(Ins, Va, Tbl, Acc),
                    xa_lean_collect_rt_vex_loop(al_cdr(Insts), al_wrap((Pos + Sz)), Vbase, Tbl, Nacc);
                false -> xa_lean_collect_rt_vex_loop(al_cdr(Insts), al_wrap((Pos + Sz)), Vbase, Tbl, Acc)
            end
    end.

%% Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal.
xa_lean_fmt_items_loop(Items, First, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> xa_join_rev(al_cons("  ]\n", Acc));
        false ->
            Pfx = case al_truthy(First) of
                true -> "  [ ";
                false -> "  , "
            end,
            xa_lean_fmt_items_loop(al_cdr(Items), nil, al_cons(xa_cat3(Pfx, al_car(Items), "\n"), Acc))
    end.

%% Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty).
xa_lean_fmt_checks(Items) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> "  []\n";
        false -> xa_lean_fmt_items_loop(Items, true, nil)
    end.

%% Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`.
xa_lean_format_live_ir(Items) ->
    Hdr = "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n",
    Body = xa_lean_fmt_checks(Items),
    Ftr = "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n",
    xa_cat3(Hdr, Body, Ftr).

%% Compile forms separating stdlib (`optstd`) and user (`optuser`) IR + `udata` for Lean 4 live-IR verification.
% !caps: (!jit !io !try)
xa_build_user_ir_for_lean(Forms, O2) ->
    Uforms = xa_expand_user_macros(Forms),
    Pforms = xa_prep_forms(Uforms),
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    Cflags = xa_cflags_with_tc(nil, NoTc, StrictTc),
    Mod0a = xa_cmod_new(),
    Xcmo2 = case (al_truthy(O2) orelse (not (Cflags =:= nil orelse Cflags =:= []))) of
        true -> [O2, nil, nil, Cflags];
        false -> nil
    end,
    Mod0 = xa_cmod_upd(Mod0a, ':o2', Xcmo2),
    Mod1 = xa_scan_top_loop_pre(Pforms, Mod0),
    Mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(Mod1, nil)), nil),
    _Prety = case al_truthy(O2) of
        true -> xa_o2_precheck_types(Mod1s);
        false -> nil
    end,
    Mod1t = case al_truthy(O2) of
        true -> al_nth(0, xa_o2_transform_mod_mres_opts(Mod1s, nil, (not (_Prety =:= nil orelse _Prety =:= []))));
        false -> Mod1s
    end,
    Mod1f = xa_infer_fixparams(Mod1t),
    Mod1ty = xa_infer_types_mod(Mod1f),
    Inltbl = xa_build_inline_tbl_mod(Mod1ty, O2),
    Mod1b = xa_cmod_upd(Mod1ty, ':inline', Inltbl),
    Allnames = xa_cmod_xcmfunord(Mod1b),
    Unames = xa_filter_user_funnames(Allnames, nil),
    Snames = case (Unames =:= nil orelse Unames =:= []) of
        true -> nil;
        false -> xa_filter_std_funnames(Allnames, nil)
    end,
    Cnames = case (Unames =:= nil orelse Unames =:= []) of
        true -> Allnames;
        false -> Unames
    end,
    Mods1 = xa_compile_defuns_loop(Snames, Mod1b),
    Mods2 = xa_compile_lambdas_loop(Mods1),
    Mods3 = case (Snames =:= nil orelse Snames =:= []) of
        true -> Mods2;
        false -> xa_emit_stdlib_hooks_in(Mods2)
    end,
    Rawstd = xa_append_fast(lists:reverse(xa_cmod_xcmcode(Mods3)), lists:reverse(xa_cmod_xcmcold(Mods3))),
    Optstd = xa_peephole_for_mod(Rawstd, Mods3),
    Modu0 = xa_cmod_upd(Mods3, ':code', nil, ':cold', nil),
    Mod2 = xa_compile_defuns_loop(Cnames, Modu0),
    Mod3 = xa_compile_lambdas_loop(Mod2),
    Mod3h = case (Snames =:= nil orelse Snames =:= []) of
        true -> xa_emit_stdlib_hooks_in(Mod3);
        false -> Mod3
    end,
    Mod4 = xa_compile_init_program(Mod3h),
    Rawuser = xa_append_fast(lists:reverse(xa_cmod_xcmcode(Mod4)), lists:reverse(xa_cmod_xcmcold(Mod4))),
    Optuser = xa_peephole_for_mod(Rawuser, Mod4),
    Udata = xa_build_user_data(Mod4),
    [Optstd, Optuser, Udata].

%% Relax full runtime, stdlib, user code, and data sections to compute exact VAs and emit a Lean 4 verification file.
% !caps: (!jit !io !try)
xa_dump_ir_lean_core(Forms, O2) ->
    Pfx = xa_rt_build_prefix(),
    Rtrcode = al_car(Pfx),
    Rtend = al_nth(1, Pfx),
    Rttbl = al_nth(2, Pfx),
    Rtdata = al_nth(3, Pfx),
    Uir = xa_build_user_ir_for_lean(Forms, O2),
    Optstd = al_car(Uir),
    Optuser = al_nth(1, Uir),
    Udata = al_nth(2, Uir),
    Srel = xa_relax_code_chunk(Optstd, Rtend, 4194304, Rttbl),
    Stdend = al_car(Srel),
    Tbls = al_nth(1, Srel),
    Urel = xa_relax_code_chunk(Optuser, Stdend, 4194304, Tbls),
    Codeend = al_car(Urel),
    Tbl1 = al_nth(1, Urel),
    Rcode = al_nth(2, Urel),
    Rtnorm = xa_norm_insts(Rtdata),
    Unorm = xa_norm_insts(Udata),
    Dataoff = xa_page_align(Codeend),
    Datavaddr = (4194304 + Dataoff),
    P1rd = xa_pass1_loop(Rtnorm, 0, Datavaddr, Tbl1),
    Rtdsz = al_car(P1rd),
    P1ud = xa_pass1_loop(Unorm, Rtdsz, Datavaddr, al_cdr(P1rd)),
    Datasz = al_car(P1ud),
    Tbl2 = al_cdr(P1ud),
    Bsspad = xa_align8_pad(Datasz),
    Bssvaddr = ((Datavaddr + Datasz) + Bsspad),
    Fulltbl = xa_lbl_put("xa_bss_base", Bssvaddr, Tbl2),
    _Th1 = nil,
    _Th2 = xa_lean_collect_rt_vex_loop(Rtrcode, 176, 4194304, Fulltbl, _Th1),
    _Th3 = xa_lean_collect_ir_raw(Rcode, Stdend, 4194304, Fulltbl, _Th2),
    _Th4 = xa_lean_collect_ir_raw(Unorm, Rtdsz, Datavaddr, Fulltbl, _Th3),
    _Th5 = lists:reverse(_Th4),
    xa_lean_format_live_ir(_Th5).

%% Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O1`.
% !caps: (!jit !io !try)
xa_dump_ir_lean(Forms) ->
    xa_dump_ir_lean_core(Forms, nil).

%% Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O2`.
% !caps: (!jit !io !try)
xa_dump_ir_lean_o2(Forms) ->
    xa_dump_ir_lean_core(Forms, true).

%% Compile forms at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
% !caps: (!fs-rw !jit !io !try)
xa_dump_ir_lean_to(Forms, OutPath) ->
    Src = xa_dump_ir_lean_core(Forms, nil),
    _ = write_file(OutPath, Src),
    "OK".

%% Compile forms at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
% !caps: (!fs-rw !jit !io !try)
xa_dump_ir_lean_o2_to(Forms, OutPath) ->
    Src = xa_dump_ir_lean_core(Forms, true),
    _ = write_file(OutPath, Src),
    "OK".

%% Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions.
xa_ir_sexp_esc_loop(S, I, Start, N, Acc) ->
    case (I >= N) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> xa_cat3("\"", S, "\"");
                false ->
                    Tail = case (Start < N) of
                        true -> al_cons(al_sub(S, Start, N), Acc);
                        false -> Acc
                    end,
                    xa_join_rev(al_cons("\"", Tail))
            end;
        false ->
            C = al_at(S, I),
            Esc = case C of
                92 -> "\\\\";
                34 -> "\\\"";
                10 -> "\\n";
                13 -> "\\r";
                9 -> "\\t";
                _ -> nil
            end,
            case (Esc =:= nil orelse Esc =:= []) of
                true -> xa_ir_sexp_esc_loop(S, al_wrap((I + 1)), Start, N, Acc);
                false ->
                    A1 = case (Acc =:= nil orelse Acc =:= []) of
                        true -> al_cons("\"", Acc);
                        false -> Acc
                    end,
                    A2 = case (Start < I) of
                        true -> al_cons(al_sub(S, Start, I), A1);
                        false -> A1
                    end,
                    xa_ir_sexp_esc_loop(S, al_wrap((I + 1)), al_wrap((I + 1)), N, al_cons(Esc, A2))
            end
    end.

%% Serialize a string as a double-quoted escaped S-expression literal.
xa_ir_sexp_esc(S) ->
    xa_ir_sexp_esc_loop(S, 0, 0, al_len(S), nil).

%% Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text.
xa_ir_sexp_arg(V) ->
    case is_number(V) of
        true -> al_str(V);
        false -> case is_list(V) of
            true -> xa_ir_sexp_esc(V);
            false -> case (V =:= nil orelse V =:= []) of
                true -> "nil";
                false -> case (V =:= true) of
                    true -> "t";
                    false -> case is_atom(V) of
                        true -> al_str(V);
                        false -> xa_ir_sexp_esc(al_str(V))
                    end
                end
            end
        end
    end.

%% Format remaining operands of an instruction with 4+ arguments into an S-expression line.
xa_ir_sexp_args_loop(Args, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_join_rev(al_cons(")\n", Acc));
        false -> xa_ir_sexp_args_loop(al_cdr(Args), [xa_ir_sexp_arg(al_car(Args)) | al_cons(" ", Acc)])
    end.

%% Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length).
xa_ir_sexp_inst(Ins) ->
    Op = al_car(Ins),
    case (Op =:= 48) of
        true ->
            Arg = al_nth(1, Ins),
            N = case is_list(Arg) of
                true -> al_len(Arg);
                false -> case is_number(Arg) of
                    true -> Arg;
                    false -> 0
                end
            end,
            xa_cat3("(48 ", al_str(N), ")\n");
        false ->
            Args = al_cdr(Ins),
            case (Args =:= nil orelse Args =:= []) of
                true -> xa_cat3("(", al_str(Op), ")\n");
                false ->
                    A0 = xa_ir_sexp_arg(al_car(Args)),
                    R1 = al_cdr(Args),
                    case (R1 =:= nil orelse R1 =:= []) of
                        true -> xa_cat5("(", al_str(Op), " ", A0, ")\n");
                        false ->
                            A1 = xa_ir_sexp_arg(al_car(R1)),
                            R2 = al_cdr(R1),
                            case (R2 =:= nil orelse R2 =:= []) of
                                true -> xa_cat4(xa_cat4("(", al_str(Op), " ", A0), " ", A1, ")\n");
                                false ->
                                    A2 = xa_ir_sexp_arg(al_car(R2)),
                                    R3 = al_cdr(R2),
                                    case (R3 =:= nil orelse R3 =:= []) of
                                        true -> xa_cat4(xa_cat4("(", al_str(Op), " ", A0), xa_cat3(" ", A1, " "), A2, ")\n");
                                        false -> xa_ir_sexp_args_loop(Args, [al_str(Op) | ["("]])
                                    end
                            end
                    end
            end
    end.

%% Serialize a list of IR instructions into an S-expression list body.
xa_ir_sexp_list_loop(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> xa_join_rev(al_cons(")", Acc));
        false -> xa_ir_sexp_list_loop(al_cdr(Insts), al_cons(xa_ir_sexp_inst(al_car(Insts)), Acc))
    end.

%% Serialize an IR instruction sequence as a parenthesized S-expression list.
xa_ir_sexp_list(Insts) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> "()";
        false -> xa_ir_sexp_list_loop(Insts, ["(\n"])
    end.

%% Build `(xa-ir-dump <o2?> <std-ir> <user-ir>)` S-expression text for differential and encoder tooling.
% !caps: (!jit !io !try)
xa_dump_ir_sexp_core(Forms, O2) ->
    Uir = xa_build_user_ir_for_lean(Forms, O2),
    Optstd = xa_norm_insts(al_car(Uir)),
    Optuser = xa_norm_insts(al_nth(1, Uir)),
    Flag = case al_truthy(O2) of
        true -> "t";
        false -> "nil"
    end,
    Sstd = xa_ir_sexp_list(Optstd),
    Susr = xa_ir_sexp_list(Optuser),
    xa_cat5(xa_cat3("(xa-ir-dump ", Flag, "\n"), Sstd, "\n", Susr, ")\n").

%% Dump `-O1` compiled IR as S-expressions to `out-path`.
% !caps: (!fs-rw !jit !io !try)
xa_dump_ir_sexp_to(Forms, OutPath) ->
    Src = xa_dump_ir_sexp_core(Forms, nil),
    _ = write_file(OutPath, Src),
    "OK".

%% Dump `-O2` compiled IR as S-expressions to `out-path`.
% !caps: (!fs-rw !jit !io !try)
xa_dump_ir_sexp_o2_to(Forms, OutPath) ->
    Src = xa_dump_ir_sexp_core(Forms, true),
    _ = write_file(OutPath, Src),
    "OK".

%% Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests).
xa_assemble_raw_ir_elf(Codeinsts) ->
    xa_emit_elf_packed(Codeinsts, nil, 0).

%% Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`.
% !caps: !fs-rw
xa_emit_raw_ir_gas_to(Codeinsts, OutPath) ->
    Txt = xa_emit_gas(Codeinsts, nil, 0),
    _ = write_file(OutPath, Txt),
    "OK".

%% Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word).
xa_enc_chunk_len(Ch) ->
    case is_list(Ch) of
        true -> al_len(Ch);
        false -> case (Ch < 0) of
            true -> (0 - Ch);
            false -> (Ch bsr 56)
        end
    end.

%% Sum the encoded byte lengths of all chunks produced for a single IR instruction.
xa_enc_chunks_len(Chs, Acc) ->
    case (Chs =:= nil orelse Chs =:= []) of
        true -> Acc;
        false -> xa_enc_chunks_len(al_cdr(Chs), (Acc + xa_enc_chunk_len(al_car(Chs))))
    end.

%% Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`.
xa_check_enc_sizes_loop(Insts, Pos, Codeend, Tbl, Idx) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true ->
            case (not (Pos =:= Codeend)) of
                true -> error(xa_cat4("enc-size total mismatch: pos=", al_str(Pos), " codeend=", al_str(Codeend)));
                false -> ("OK:" ++ al_str(Idx))
            end;
        false ->
            Ins = al_car(Insts),
            Sz = xa_inst_size(Ins, Pos),
            Va = (4194304 + Pos),
            Chs = xa_enc_inst_raw(Ins, Va, Tbl, nil),
            Actual = xa_enc_chunks_len(Chs, 0),
            case (not (Actual =:= Sz)) of
                true ->
                    error(xa_cat5(
    xa_cat4("enc-size mismatch at idx=", al_str(Idx), " op=", al_str(al_car(Ins))),
    " expected=",
    al_str(Sz),
    " actual=",
    al_str(Actual)
));
                false -> xa_check_enc_sizes_loop(al_cdr(Insts), (Pos + Sz), Codeend, Tbl, (Idx + 1))
            end
    end.

%% Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence.
xa_check_enc_sizes(Codeinsts) ->
    Ninsts = xa_norm_insts(Codeinsts),
    Rel = xa_relax_code_chunk(Ninsts, 176, 4194304, nil),
    Codeend = al_car(Rel),
    Tbl1 = al_nth(1, Rel),
    Rcode = al_nth(2, Rel),
    xa_check_enc_sizes_loop(Rcode, 176, Codeend, Tbl1, 0).

%% Check whether an S-expression form is a `(defmacro ...)` definition.
xa_umac_form_is_defmacro_p(F) ->
    ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        (string:lowercase(al_str(al_car(F))) =:= "defmacro")).

%% Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition.
xa_umac_has_defmacro_loop(Stk) ->
    case al_null((is_list(Stk) andalso Stk =/= [])) of
        true -> nil;
        false ->
            F = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_truthy(xa_umac_form_is_defmacro_p(F)) of
                true -> true;
                false -> case ((is_list(F) andalso F =/= []) andalso
                    is_atom(al_car(F)) andalso
                    (string:lowercase(al_str(al_car(F))) =:= "module") andalso
                    al_pairp(al_cdr(F)) andalso
                    al_pairp(al_cdr(al_cdr(F)))) of
                    true -> xa_umac_has_defmacro_loop(xa_mod_push_any(al_cdr(al_cdr(F)), Rem));
                    false -> xa_umac_has_defmacro_loop(Rem)
                end
            end
    end.

%% Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion.
xa_umac_has_defmacro_p(Forms) ->
    xa_umac_has_defmacro_loop(Forms).

%% Push all elements of a vector literal onto a symbol-scanning worklist.
xa_umac_push_vec(V, I, N, Stk) ->
    case (I >= N) of
        true -> Stk;
        false -> xa_umac_push_vec(V, (I + 1), N, al_cons(al_at(V, I), Stk))
    end.

%% Check whether a symbol name begins with the expander's reserved `__xam_` prefix.
xa_umac_xam_pfx_p(S) ->
    ((al_len(S) >= 6) andalso
        (al_at(S, 0) =:= 95) andalso
        (al_at(S, 1) =:= 95) andalso
        (al_sub(string:lowercase(S), 0, 6) =:= "__xam_")).

%% Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter.
xa_umac_xam_pre_digits_p(Low, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            C = al_at(Low, I),
            case (C =:= 95) of
                true -> ((I > 7) andalso ((I + 1) < N));
                false -> case ((C >= 48) andalso (C =< 57)) of
                    true -> xa_umac_xam_pre_digits_p(Low, (I + 1), N);
                    false -> nil
                end
            end
    end.

%% Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol.
xa_umac_xam_pre_p(S) ->
    Low = string:lowercase(S),
    N = al_len(Low),
    case (N >= 10) of
        true ->
            case (al_sub(Low, 0, 7) =:= "__xam_p") of
                true ->
                    xa_umac_xam_pre_digits_p(Low, 7, N);
                false -> nil
            end;
        false -> nil
    end.

%% Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders).
xa_umac_xam_bad_p(S, AllowPre) ->
    case al_truthy(xa_umac_xam_pfx_p(S)) of
        true ->
            ((AllowPre =:= nil orelse AllowPre =:= []) orelse al_null(xa_umac_xam_pre_p(S)));
        false -> nil
    end.

%% Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol.
xa_umac_chk_no_xam_in(Stk, AllowPre) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> case al_truthy(xa_umac_xam_bad_p(al_str(E), AllowPre)) of
                    true -> error(("Forbidden internal macro symbol in user code: " ++ al_str(E)));
                    false -> xa_umac_chk_no_xam_in(Rem, AllowPre)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xa_umac_chk_no_xam_in([al_car(E) | al_cons(al_cdr(E), Rem)], AllowPre);
                    false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                        true -> xa_umac_chk_no_xam_in(xa_umac_push_vec(E, 0, al_len(E), Rem), AllowPre);
                        false -> xa_umac_chk_no_xam_in(Rem, AllowPre)
                    end
                end
            end
    end.

%% Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting.
xa_umac_chk_no_xam_pre_only(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> case al_truthy(xa_umac_xam_pre_p(al_str(E))) of
                    true -> error(("Forbidden internal macro symbol in user code: " ++ al_str(E)));
                    false -> xa_umac_chk_no_xam_pre_only(Rem)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xa_umac_chk_no_xam_pre_only([al_car(E) | al_cons(al_cdr(E), Rem)]);
                    false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                        true -> xa_umac_chk_no_xam_pre_only(xa_umac_push_vec(E, 0, al_len(E), Rem));
                        false -> xa_umac_chk_no_xam_pre_only(Rem)
                    end
                end
            end
    end.

%% Reject every `__xam_*` symbol anywhere in user source before macro expansion.
xa_umac_chk_no_xam_loop(Stk) ->
    xa_umac_chk_no_xam_in(Stk, nil).

%% Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`).
xa_umac_cap_atom_p(X) ->
    (is_atom(X) andalso (al_len(al_str(X)) > 1) andalso (al_at(al_str(X), 0) =:= 33)).

%% Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header.
xa_umac_cap_spec_p(X) ->
    case xa_umac_cap_atom_p(X) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of true -> xa_umac_cap_atom_p(al_car(X)); false -> nil end
    end.

%% Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine.
xa_umac_reserved_p(Hn) ->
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
        (Hn =:= "type") orelse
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
        ((al_len(Hn) >= 5) andalso (al_sub(Hn, 0, 5) =:= "__xa_")) orelse
        ((al_len(Hn) >= 6) andalso (al_sub(Hn, 0, 6) =:= "__xam_")) orelse
        ((al_len(Hn) >= 7) andalso (al_sub(Hn, 0, 7) =:= "xa-std-")) orelse
        ((al_len(Hn) >= 8) andalso (al_sub(Hn, 0, 8) =:= "xa-pvec-"))).

%% Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names.
xa_umac_parse_params_loop(Ps, Seen, Fixed, Mname) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [lists:reverse(Fixed)];
        false -> case is_atom(Ps) of
            true -> Pn = string:lowercase(al_str(Ps)),
            case ((Pn =:= "nil") orelse
                (Pn =:= "t") orelse
                (Pn =:= "&rest") orelse
                al_truthy(xa_umac_xam_pfx_p(Pn)) orelse
                al_truthy(xa_chk_bad_bind_p(Pn, nil))) of
                true -> error(("Invalid defmacro rest parameter in " ++ Mname));
                false -> case (not al_null(xa_avl_get(Pn, Seen))) of
                    true -> error(("Duplicate defmacro parameter " ++ (Pn ++ (" in " ++ Mname))));
                    false -> al_cons(lists:reverse(Fixed), Ps)
                end
            end;
            false -> case (is_list(Ps) andalso Ps =/= []) of
                true -> P = al_car(Ps),
                Tl = al_cdr(Ps),
                case (al_null(is_atom(P)) orelse (P =:= nil orelse P =:= []) orelse (P =:= true)) of
                    true -> error(("Invalid defmacro parameter in " ++ Mname));
                    false ->
                        Pn_1 = string:lowercase(al_str(P)),
                        case (Pn_1 =:= "&rest") of
                            true -> case (al_null((is_list(Tl) andalso Tl =/= [])) orelse
                                (not al_null(al_cdr(Tl))) orelse
                                al_null(is_atom(al_car(Tl))) orelse
                                al_null(al_car(Tl)) orelse
                                (al_car(Tl) =:= true)) of
                                true -> error(("Malformed &rest parameter in defmacro " ++ Mname));
                                false ->
                                    Rn = string:lowercase(al_str(al_car(Tl))),
                                    case ((Rn =:= "&rest") orelse
                                        al_truthy(xa_umac_xam_pfx_p(Rn)) orelse
                                        al_truthy(xa_chk_bad_bind_p(Rn, nil))) of
                                        true -> error(("Invalid &rest parameter name in defmacro " ++ Mname));
                                        false -> case (not al_null(xa_avl_get(Rn, Seen))) of
                                            true -> error(("Duplicate defmacro parameter " ++ (Rn ++ (" in " ++ Mname))));
                                            false -> al_cons(lists:reverse(Fixed), al_car(Tl))
                                        end
                                    end
                            end;
                            false -> case (al_truthy(xa_umac_xam_pfx_p(Pn_1)) orelse al_truthy(xa_chk_bad_bind_p(Pn_1, nil))) of
                                true -> error(("Invalid defmacro parameter " ++ (Pn_1 ++ (" in " ++ Mname))));
                                false -> case (not al_null(xa_avl_get(Pn_1, Seen))) of
                                    true -> error(("Duplicate defmacro parameter " ++ (Pn_1 ++ (" in " ++ Mname))));
                                    false -> xa_umac_parse_params_loop(Tl, xa_avl_put(Pn_1, true, Seen), al_cons(P, Fixed), Mname)
                                end
                            end
                        end
                end;
                false -> error(("Malformed parameter list in defmacro " ++ Mname))
            end
        end
    end.

%% Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem.
xa_umac_gs_prefix(S) ->
    case al_null(is_atom(S)) of
        true -> nil;
        false ->
            St = al_str(S),
            N = al_len(St),
            case ((N >= 2) andalso (al_at(St, (N - 1)) =:= 35)) of
                true -> al_sub(St, 0, (N - 1));
                false -> nil
            end
    end.

%% CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`.
xa_umac_rw_gs_eval(Expr, Qqmode, Depth, Kstk) ->
    case al_null((is_list(Expr) andalso Expr =/= [])) of
        true -> case (al_truthy(Qqmode) andalso (Depth =:= 0)) of
            true ->
                Pfx = xa_umac_gs_prefix(Expr),
                case (Pfx =:= nil orelse Pfx =:= []) of
                    true -> xa_umac_rw_gs_cont(Expr, Kstk);
                    false -> xa_umac_rw_gs_cont([unquote, ['__xam_mg', '__xam_mid', Pfx]], Kstk)
                end;
            false -> xa_umac_rw_gs_cont(Expr, Kstk)
        end;
        false -> case al_truthy(Qqmode) of
            true -> Hd = al_car(Expr),
            Tl = al_cdr(Expr),
            case (is_atom(Hd) andalso
                ((string:lowercase(al_str(Hd)) =:= "unquote") orelse
                    (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso
                (is_list(Tl) andalso Tl =/= []) andalso
                al_null(al_cdr(Tl))) of
                true -> case (Depth =:= 0) of
                    true ->
                        xa_umac_rw_gs_eval(
                            al_car(Tl),
                            nil,
                            0,
                            al_cons([
                                case (string:lowercase(al_str(Hd)) =:= "unquote-splicing") of
                                    true -> 3;
                                    false -> 2
                                end,
                                Hd
                            ], Kstk)
                        );
                    false -> xa_umac_rw_gs_eval(al_car(Tl), true, (Depth - 1), al_cons([2, Hd], Kstk))
                end;
                false -> case (is_atom(Hd) andalso
                    (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso
                    (is_list(Tl) andalso Tl =/= []) andalso
                    al_null(al_cdr(Tl))) of
                    true -> xa_umac_rw_gs_eval(al_car(Tl), true, (Depth + 1), al_cons([2, Hd], Kstk));
                    false -> xa_umac_rw_gs_eval(Hd, true, Depth, al_cons([0, Tl, true, Depth], Kstk))
                end
            end;
            false -> Hd_1 = al_car(Expr),
            Tl_1 = al_cdr(Expr),
            case (is_atom(Hd_1) andalso
                ((string:lowercase(al_str(Hd_1)) =:= "quote") orelse
                    (string:lowercase(al_str(Hd_1)) =:= "__xa_vec_lit"))) of
                true -> xa_umac_rw_gs_cont(Expr, Kstk);
                false -> case (is_atom(Hd_1) andalso
                    (string:lowercase(al_str(Hd_1)) =:= "quasiquote") andalso
                    (is_list(Tl_1) andalso Tl_1 =/= []) andalso
                    al_null(al_cdr(Tl_1))) of
                    true -> xa_umac_rw_gs_eval(al_car(Tl_1), true, 0, al_cons([2, Hd_1], Kstk));
                    false -> xa_umac_rw_gs_eval(Hd_1, nil, 0, al_cons([0, Tl_1, nil, 0], Kstk))
                end
            end
        end
    end.

%% Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter.
xa_umac_rw_gs_cont(Val, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            Kind = al_car(Fr),
            case (Kind =:= 0) of
                true -> xa_umac_rw_gs_eval(al_nth(1, Fr), al_nth(2, Fr), al_nth(3, Fr), al_cons([1, Val], Rem));
                false -> case (Kind =:= 1) of
                    true -> xa_umac_rw_gs_cont(al_cons(al_nth(1, Fr), Val), Rem);
                    false -> case (Kind =:= 3) of
                        true -> xa_umac_rw_gs_cont([al_nth(1, Fr), ['__xam_spl', Val]], Rem);
                        false -> xa_umac_rw_gs_cont([al_nth(1, Fr), Val], Rem)
                    end
                end
            end
    end.

%% Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch).
xa_umac_parse_mg_id_loop(S, I, N, Acc) ->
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
                    true -> xa_umac_parse_mg_id_loop(S, (I + 1), N, ((Acc * 10) + (C - 48)));
                    false -> -1
                end
            end
    end.

%% Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide.
xa_umac_max_mg_loop(Stk, Best) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Best;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> Raw = al_str(X),
                N = al_len(Raw),
                case ((N > 6) andalso (al_at(Raw, 0) =:= 95) andalso (al_at(Raw, 1) =:= 95)) of
                    true ->
                        S = string:lowercase(Raw),
                        case (al_sub(S, 0, 5) =:= "__mg_") of
                            true ->
                                V = xa_umac_parse_mg_id_loop(S, 5, N, 0),
                                xa_umac_max_mg_loop(
                                    Rem,
                                    case (V > Best) of
                                        true -> V;
                                        false -> Best
                                    end
                                );
                            false -> xa_umac_max_mg_loop(Rem, Best)
                        end;
                    false -> xa_umac_max_mg_loop(Rem, Best)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_umac_max_mg_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Best);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xa_umac_max_mg_loop(xa_umac_push_vec(X, 0, al_len(X), Rem), Best);
                        false -> xa_umac_max_mg_loop(Rem, Best)
                    end
                end
            end
    end.

%% Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions.
xa_umac_mg_uniq_loop(Stk, Seen, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> Raw = al_str(X),
                N = al_len(Raw),
                case ((N > 6) andalso (al_at(Raw, 0) =:= 95) andalso (al_at(Raw, 1) =:= 95)) of
                    true ->
                        S = string:lowercase(Raw),
                        V = case (al_sub(S, 0, 5) =:= "__mg_") of
                            true -> xa_umac_parse_mg_id_loop(S, 5, N, 0);
                            false -> -1
                        end,
                        case ((V >= 0) andalso al_null(xa_sb_has_p(S, Seen))) of
                            true -> xa_umac_mg_uniq_loop(Rem, xa_avl_put(S, true, Seen), al_cons(S, Acc));
                            false -> xa_umac_mg_uniq_loop(Rem, Seen, Acc)
                        end;
                    false -> xa_umac_mg_uniq_loop(Rem, Seen, Acc)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_umac_mg_uniq_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Seen, Acc);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xa_umac_mg_uniq_loop(xa_umac_push_vec(X, 0, al_len(X), Rem), Seen, Acc);
                        false -> xa_umac_mg_uniq_loop(Rem, Seen, Acc)
                    end
                end
            end
    end.

%% Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches.
xa_umac_list_to_avl(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_umac_list_to_avl(al_cdr(Xs), xa_avl_put(al_car(Xs), true, Acc))
    end.

%% Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them.
xa_umac_mg_ids_loop(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(X) of
                true -> Raw = al_str(X),
                N = al_len(Raw),
                case ((N > 6) andalso (al_at(Raw, 0) =:= 95) andalso (al_at(Raw, 1) =:= 95)) of
                    true ->
                        S = string:lowercase(Raw),
                        V = case (al_sub(S, 0, 5) =:= "__mg_") of
                            true -> xa_umac_parse_mg_id_loop(S, 5, N, 0);
                            false -> -1
                        end,
                        xa_umac_mg_ids_loop(
                            Rem,
                            case (V >= 0) of
                                true -> al_cons(S, Acc);
                                false -> Acc
                            end
                        );
                    false -> xa_umac_mg_ids_loop(Rem, Acc)
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_umac_mg_ids_loop([al_car(X) | al_cons(al_cdr(X), Rem)], Acc);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> xa_umac_mg_ids_loop(xa_umac_push_vec(X, 0, al_len(X), Rem), Acc);
                        false -> xa_umac_mg_ids_loop(Rem, Acc)
                    end
                end
            end
    end.

%% Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form.
xa_umac_add_struct_ops(Sname, Fields, F, Hmap) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Hmap;
        false ->
            Fl = al_car(Fields),
            Fn = string:lowercase(al_str(case (is_list(Fl) andalso Fl =/= []) of
    true -> al_car(Fl);
    false -> Fl
end)),
            _Th1 = Hmap,
            _Th2 = xa_avl_put((Sname ++ ("-" ++ Fn)), F, _Th1),
            _Th3 = xa_avl_put((Sname ++ ("-with-" ++ Fn)), F, _Th2),
            xa_umac_add_struct_ops(Sname, al_cdr(Fields), F, _Th3)
    end.

%% Index generated ADT constructor variant names back to their defining `data` form.
xa_umac_add_data_ops(Vars, F, Hmap) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> Hmap;
        false ->
            V = al_car(Vars),
            Vn = string:lowercase(al_str(case (is_list(V) andalso V =/= []) of
    true -> al_car(V);
    false -> V
end)),
            H1 = xa_avl_put(Vn, F, Hmap),
            xa_umac_add_data_ops(al_cdr(Vars), F, H1)
    end.

%% Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers.
xa_umac_index_helpers_in(Forms, Vmap, Tmap, AllowPre) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Vmap, Tmap);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                al_truthy(xa_proper_list_p(F)) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                        (xa_list_len(F) >= 4) andalso
                        (not al_null(xa_def_hdr_name(al_nth(1, F))))) of
                        true -> Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
                        Nm = string:lowercase(al_str(xa_def_hdr_name(al_nth(1, F)))),
                        case (al_truthy(al_nth(2, Sig)) orelse al_truthy(xa_umac_xam_bad_p(Nm, AllowPre))) of
                            true -> xa_umac_index_helpers_in(al_cdr(Forms), Vmap, Tmap, AllowPre);
                            false -> xa_umac_index_helpers_in(al_cdr(Forms), xa_avl_put(Nm, F, Vmap), Tmap, AllowPre)
                        end;
                        false -> case ((Hn =:= "type") andalso
                            (xa_list_len(F) =:= 3) andalso
                            (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                            true -> Hinfo = xa_parse_type_hdr(al_nth(1, F), "Type error"),
                            Tn = al_nth(0, Hinfo),
                            case al_truthy(xa_umac_xam_bad_p(Tn, AllowPre)) of
                                true -> xa_umac_index_helpers_in(al_cdr(Forms), Vmap, Tmap, AllowPre);
                                false -> xa_umac_index_helpers_in(al_cdr(Forms), Vmap, xa_avl_put(Tn, F, Tmap), AllowPre)
                            end;
                            false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct")) andalso
                                (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                                true -> Hinfo_1 = xa_parse_type_hdr(al_nth(1, F), "Struct error"),
                                Sn = al_nth(0, Hinfo_1),
                                case al_truthy(xa_umac_xam_bad_p(Sn, AllowPre)) of
                                    true -> xa_umac_index_helpers_in(al_cdr(Forms), Vmap, Tmap, AllowPre);
                                    false ->
                                        Tpset = xa_str_list_to_avl(al_nth(2, Hinfo_1), nil),
                                        Fields = xa_mac_struct_fields_in_with(F, nil, Tpset),
                                        V1 = xa_avl_put(("make-" ++ Sn), F, xa_avl_put((Sn ++ "-p"), F, Vmap)),
                                        V2 = xa_umac_add_struct_ops(Sn, Fields, F, V1),
                                        T1 = xa_avl_put(Sn, F, Tmap),
                                        xa_umac_index_helpers_in(al_cdr(Forms), V2, T1, AllowPre)
                                end;
                                false -> case ((Hn =:= "data") andalso
                                    (xa_list_len(F) >= 3) andalso
                                    (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                                    true -> Hinfo_2 = xa_parse_type_hdr(al_nth(1, F), "Data error"),
                                    Tn_1 = al_nth(0, Hinfo_2),
                                    case al_truthy(xa_umac_xam_bad_p(Tn_1, AllowPre)) of
                                        true -> xa_umac_index_helpers_in(al_cdr(Forms), Vmap, Tmap, AllowPre);
                                        false ->
                                            V1_1 = xa_avl_put((Tn_1 ++ "-p"), F, Vmap),
                                            V2_1 = xa_umac_add_data_ops(al_cdr(al_cdr(F)), F, V1_1),
                                            T1_1 = xa_avl_put(Tn_1, F, Tmap),
                                            xa_umac_index_helpers_in(al_cdr(Forms), V2_1, T1_1, AllowPre)
                                    end;
                                    false -> xa_umac_index_helpers_in(al_cdr(Forms), Vmap, Tmap, AllowPre)
                                end
                            end
                        end
                    end;
                false -> xa_umac_index_helpers_in(al_cdr(Forms), Vmap, Tmap, AllowPre)
            end
    end.

%% Wrapper around `xa-umac-index-helpers-in` disallowing `__xam_p*` placeholder names.
xa_umac_index_helpers(Forms, Vmap) ->
    xa_umac_index_helpers_in(Forms, Vmap, nil, nil).

%% Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis.
xa_umac_bind_one_avl(P, Lex) ->
    S = case (is_list(P) andalso P =/= []) of
        true -> al_car(P);
        false -> P
    end,
    case (is_atom(S) andalso (not (S =:= nil orelse S =:= []))) of
        true ->
            Sn = string:lowercase(al_str(S)),
            case (Sn =:= "&rest") of
                true -> Lex;
                false -> xa_avl_put(Sn, true, Lex)
            end;
        false -> Lex
    end.

%% Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set.
xa_umac_bind_ps_avl(Ps, Lex) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Lex;
        false -> case (is_list(Ps) andalso Ps =/= []) of
            true -> xa_umac_bind_ps_avl(al_cdr(Ps), xa_umac_bind_one_avl(al_car(Ps), Lex));
            false -> xa_umac_bind_one_avl(Ps, Lex)
        end
    end.

%% Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
%% a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
xa_umac_pat_lex_avl(Stk, Lex) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Lex;
        false ->
            P = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((P =:= nil orelse P =:= []) orelse (P =:= true) orelse is_number(P) orelse is_list(P)) of
                true -> xa_umac_pat_lex_avl(Rem, Lex);
                false -> case is_atom(P) of
                    true -> Sn = string:lowercase(al_str(P)),
                    case (Sn =:= "_") of
                        true -> xa_umac_pat_lex_avl(Rem, Lex);
                        false -> xa_umac_pat_lex_avl(Rem, xa_avl_put(Sn, true, Lex))
                    end;
                    false -> case (is_list(P) andalso P =/= []) of
                        true -> case (is_atom(al_car(P)) andalso
                            ((string:lowercase(al_str(al_car(P))) =:= "quote") orelse
                                (string:lowercase(al_str(al_car(P))) =:= "__xa_vec_lit"))) of
                            true -> xa_umac_pat_lex_avl(Rem, Lex);
                            false -> xa_umac_pat_lex_avl(xa_mod_push_any(al_cdr(P), Rem), Lex)
                        end;
                        false -> xa_umac_pat_lex_avl(Rem, Lex)
                    end
                end
            end
    end.

%% Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
%% `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
xa_umac_clause_pat_lex_avl(Pat, Lex) ->
    case (is_atom(Pat) andalso
        (not (Pat =:= nil orelse Pat =:= [])) andalso
        (string:lowercase(al_str(Pat)) =:= "else")) of
        true -> Lex;
        false -> xa_umac_pat_lex_avl([Pat], Lex)
    end.

%% Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist.
xa_umac_push_lex_list(Xs, Lex, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_umac_push_lex_list(al_cdr(Xs), Lex, al_cons(al_cons(al_car(Xs), Lex), Stk));
            false -> al_cons(al_cons(Xs, Lex), Stk)
        end
    end.

%% Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions.
xa_umac_push_qq_unq(Stk, Lex, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            D = al_cdr(It),
            case al_null((is_list(E) andalso E =/= [])) of
                true -> xa_umac_push_qq_unq(Rem, Lex, Out);
                false ->
                    Hd = al_car(E),
                    Tl = al_cdr(E),
                    case (is_atom(Hd) andalso
                        ((string:lowercase(al_str(Hd)) =:= "unquote") orelse
                            (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso
                        (is_list(Tl) andalso Tl =/= []) andalso
                        al_null(al_cdr(Tl))) of
                        true -> case (D =:= 0) of
                            true -> xa_umac_push_qq_unq(Rem, Lex, al_cons(al_cons(al_car(Tl), Lex), Out));
                            false -> xa_umac_push_qq_unq(al_cons(al_cons(al_car(Tl), (D - 1)), Rem), Lex, Out)
                        end;
                        false -> case (is_atom(Hd) andalso
                            (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso
                            (is_list(Tl) andalso Tl =/= []) andalso
                            al_null(al_cdr(Tl))) of
                            true -> xa_umac_push_qq_unq(al_cons(al_cons(al_car(Tl), (D + 1)), Rem), Lex, Out);
                            false -> xa_umac_push_qq_unq([al_cons(Hd, D) | al_cons(al_cons(Tl, D), Rem)], Lex, Out)
                        end
                    end
            end
    end.

%% Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set.
xa_umac_scan_let_bnds(Bnds, Lex, Blex, IsSt, Stk) ->
    case al_null((is_list(Bnds) andalso Bnds =/= [])) of
        true -> al_cons(Stk, Blex);
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)) andalso al_null(al_cdr(al_cdr(B)))) of
                true ->
                    S1 = al_cons(al_cons(al_nth(1, B), case al_truthy(IsSt) of
    true -> Blex;
    false -> Lex
end), Stk),
                    Nb = xa_umac_bind_one_avl(al_car(B), Blex),
                    xa_umac_scan_let_bnds(al_cdr(Bnds), Lex, Nb, IsSt, S1);
                false ->
                    Nb_1 = case (is_list(B) andalso B =/= []) of
                        true -> xa_umac_bind_one_avl(al_car(B), Blex);
                        false -> xa_umac_bind_one_avl(B, Blex)
                    end,
                    xa_umac_scan_let_bnds(al_cdr(Bnds), Lex, Nb_1, IsSt, Stk)
            end
    end.

%% Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning.
xa_umac_scan_case_cls(Cls, Lex, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_umac_scan_case_cls(al_cdr(Cls), Lex, xa_umac_push_lex_list(al_cdr(Cl), Lex, Stk));
                false -> xa_umac_scan_case_cls(al_cdr(Cls), Lex, Stk)
            end
    end.

%% Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in.
xa_umac_push_pat_ctors(Pstk, Lex, Stk) ->
    case (Pstk =:= nil orelse Pstk =:= []) of
        true -> Stk;
        false ->
            P = al_car(Pstk),
            Rem = al_cdr(Pstk),
            case al_null((is_list(P) andalso P =/= [])) of
                true -> xa_umac_push_pat_ctors(Rem, Lex, Stk);
                false ->
                    Hd = al_car(P),
                    case al_null(is_atom(Hd)) of
                        true -> xa_umac_push_pat_ctors(Rem, Lex, Stk);
                        false ->
                            Hn = string:lowercase(al_str(Hd)),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                                true -> xa_umac_push_pat_ctors(Rem, Lex, Stk);
                                false -> case ((Hn =:= "or") orelse
                                    (Hn =:= "cons") orelse
                                    (Hn =:= "list") orelse
                                    (Hn =:= "vec") orelse
                                    (Hn =:= "and") orelse
                                    (Hn =:= "as")) of
                                    true -> xa_umac_push_pat_ctors(xa_mod_push_any(al_cdr(P), Rem), Lex, Stk);
                                    false -> xa_umac_push_pat_ctors(xa_mod_push_any(al_cdr(P), Rem), Lex, al_cons(al_cons(Hd, Lex), Stk))
                                end
                            end
                    end
            end
    end.

%% Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed.
xa_umac_scan_match_cls(Cls, Isrecv, Lex, Stk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case al_null((is_list(Cl) andalso Cl =/= [])) of
                true -> xa_umac_scan_match_cls(al_cdr(Cls), Isrecv, Lex, Stk);
                false ->
                    Pat = al_car(Cl),
                    Crem = al_cdr(Cl),
                    case (al_truthy(Isrecv) andalso
                        (is_list(Pat) andalso Pat =/= []) andalso
                        is_atom(al_car(Pat)) andalso
                        (string:lowercase(al_str(al_car(Pat))) =:= ":after") andalso
                        al_pairp(al_cdr(Pat))) of
                        true ->
                            xa_umac_scan_match_cls(
                                al_cdr(Cls),
                                Isrecv,
                                Lex,
                                al_cons(al_cons(al_nth(1, Pat), Lex), xa_umac_push_lex_list(Crem, Lex, Stk))
                            );
                        false ->
                            Nlex = xa_umac_clause_pat_lex_avl(Pat, Lex),
                            Stk1 = xa_umac_push_pat_ctors([Pat], Lex, xa_umac_push_lex_list(Crem, Nlex, Stk)),
                            xa_umac_scan_match_cls(al_cdr(Cls), Isrecv, Lex, Stk1)
                    end
            end
    end.

%% Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability.
xa_umac_scan_eval_syms(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            Lex = al_cdr(It),
            case is_atom(E) of
                true -> Sn = string:lowercase(al_str(E)),
                case (not al_null(xa_avl_get(Sn, Lex))) of
                    true -> xa_umac_scan_eval_syms(Rem, Out);
                    false -> xa_umac_scan_eval_syms(Rem, al_cons(Sn, Out))
                end;
                false -> case al_null((is_list(E) andalso E =/= [])) of
                    true -> xa_umac_scan_eval_syms(Rem, Out);
                    false -> case al_null(is_atom(al_car(E))) of
                        true -> xa_umac_scan_eval_syms(xa_umac_push_lex_list(E, Lex, Rem), Out);
                        false -> Hd = al_car(E),
                        Args = al_cdr(E),
                        Hn = string:lowercase(al_str(al_car(E))),
                        case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> xa_umac_scan_eval_syms(Rem, Out);
                            false -> case ((Hn =:= "quasiquote") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_null(al_cdr(Args))) of
                                true -> xa_umac_scan_eval_syms(xa_umac_push_qq_unq([al_cons(al_car(Args), 0)], Lex, Rem), Out);
                                false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                    (is_list(Args) andalso Args =/= [])) of
                                    true -> Pr = xa_umac_scan_let_bnds(al_car(Args), Lex, Lex, (Hn =:= "let*"), Rem),
                                    xa_umac_scan_eval_syms(xa_umac_push_lex_list(al_cdr(Args), al_cdr(Pr), al_car(Pr)), Out);
                                    false -> case (((Hn =:= "mv-let") orelse (Hn =:= "bind")) andalso
                                        (is_list(Args) andalso Args =/= []) andalso
                                        al_pairp(al_cdr(Args))) of
                                        true -> Nlex = xa_umac_bind_ps_avl(al_car(Args), Lex),
                                        xa_umac_scan_eval_syms(
                                            al_cons(al_cons(al_nth(1, Args), Lex), xa_umac_push_lex_list(al_cdr(al_cdr(Args)), Nlex, Rem)),
                                            Out
                                        );
                                        false -> case ((Hn =:= "lambda") andalso (is_list(Args) andalso Args =/= [])) of
                                            true -> Nlex_1 = xa_umac_bind_ps_avl(al_car(Args), Lex),
                                            xa_umac_scan_eval_syms(xa_umac_push_lex_list(al_cdr(Args), Nlex_1, Rem), Out);
                                            false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                                true -> xa_umac_scan_eval_syms(
                                                    al_cons(al_cons(al_car(Args), Lex), xa_umac_scan_case_cls(al_cdr(Args), Lex, Rem)),
                                                    Out
                                                );
                                                false -> case ((Hn =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                                    true -> xa_umac_scan_eval_syms(
                                                        al_cons(al_cons(al_car(Args), Lex), xa_umac_scan_match_cls(al_cdr(Args), nil, Lex, Rem)),
                                                        Out
                                                    );
                                                    false -> case (Hn =:= "recv-match") of
                                                        true -> xa_umac_scan_eval_syms(xa_umac_scan_match_cls(Args, true, Lex, Rem), Out);
                                                        false -> xa_umac_scan_eval_syms(al_cons(al_cons(Hd, Lex), xa_umac_push_lex_list(Args, Lex, Rem)), Out)
                                                    end
                                                end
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

%% Check whether any symbol in a list matches an active macro name in `mset`.
xa_umac_syms_hit_mset_p(Syms, Mset) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> nil;
        false -> case (not al_null(xa_avl_get(al_car(Syms), Mset))) of
            true -> true;
            false -> xa_umac_syms_hit_mset_p(al_cdr(Syms), Mset)
        end
    end.

%% Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree.
xa_umac_all_syms_loop(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> xa_umac_all_syms_loop(Rem, al_cons(string:lowercase(al_str(E)), Out));
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xa_umac_all_syms_loop([al_car(E) | al_cons(al_cdr(E), Rem)], Out);
                    false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                        true -> xa_umac_all_syms_loop(xa_umac_push_vec(E, 0, al_len(E), Rem), Out);
                        false -> xa_umac_all_syms_loop(Rem, Out)
                    end
                end
            end
    end.

%% Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist.
xa_umac_tag_type_syms(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false -> xa_umac_tag_type_syms(al_cdr(Syms), al_cons(al_cons(true, al_car(Syms)), Acc))
    end.

%% Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist.
xa_umac_tag_val_syms(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false -> xa_umac_tag_val_syms(al_cdr(Syms), al_cons(al_cons(nil, al_car(Syms)), Acc))
    end.

%% Collect type-namespace symbols referenced in a `struct` definition's field annotations.
xa_umac_struct_field_type_syms(Fields, Acc) ->
    case al_null((is_list(Fields) andalso Fields =/= [])) of
        true -> Acc;
        false ->
            Fl = al_car(Fields),
            case ((is_list(Fl) andalso Fl =/= []) andalso al_pairp(al_cdr(Fl))) of
                true ->
                    xa_umac_struct_field_type_syms(
                        al_cdr(Fields),
                        xa_umac_tag_type_syms(xa_umac_all_syms_loop([al_nth(1, Fl)], nil), Acc)
                    );
                false -> xa_umac_struct_field_type_syms(al_cdr(Fields), Acc)
            end
    end.

%% Collect type-namespace symbols referenced in a `data` ADT's variant field annotations.
xa_umac_data_var_type_syms(Vars, Acc) ->
    case al_null((is_list(Vars) andalso Vars =/= [])) of
        true -> Acc;
        false ->
            V = al_car(Vars),
            case ((is_list(V) andalso V =/= []) andalso al_pairp(al_cdr(V))) of
                true -> xa_umac_data_var_type_syms(al_cdr(Vars), xa_umac_struct_field_type_syms(al_cdr(V), Acc));
                false -> xa_umac_data_var_type_syms(al_cdr(Vars), Acc)
            end
    end.

%% Collect type-namespace symbols referenced in a function's parameter type annotations.
xa_umac_param_type_syms(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                true ->
                    xa_umac_param_type_syms(
                        al_cdr(Ps),
                        xa_umac_tag_type_syms(xa_umac_all_syms_loop([al_nth(1, P)], nil), Acc)
                    );
                false -> xa_umac_param_type_syms(al_cdr(Ps), Acc)
            end
    end.

%% Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox.
xa_umac_param_ref_evals(Ps, Lex, Stk) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> Stk;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                true -> xa_umac_param_ref_evals(al_cdr(Ps), Lex, al_cons(al_cons(al_nth(2, P), Lex), Stk));
                false -> xa_umac_param_ref_evals(al_cdr(Ps), Lex, Stk)
            end
    end.

%% Check whether a return type annotation carries a refinement predicate.
xa_umac_ret_ref_p(Rt) ->
    (not al_null(al_cdr(xa_split_ret_refinement_in(Rt, nil, nil)))).

%% Collect type-namespace symbols referenced inside a return-type annotation.
xa_umac_ret_type_syms(Rt, Acc) ->
    xa_umac_tag_type_syms(xa_umac_all_syms_loop([Rt], nil), Acc).

%% Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability.
xa_umac_ret_ref_evals(Rt, Lex, Stk) ->
    case al_truthy(xa_umac_ret_ref_p(Rt)) of
        true -> al_cons(al_cons(al_nth(1, Rt), xa_avl_put("result", true, Lex)), Stk);
        false -> Stk
    end.

%% Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in.
xa_umac_filter_data_syms(Syms, Vmap, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Syms),
            Hit = xa_avl_get(Nm, Vmap),
            case ((not (Hit =:= nil orelse Hit =:= [])) andalso
                al_pairp(al_cdr(Hit)) andalso
                is_atom(al_car(al_cdr(Hit))) andalso
                (string:lowercase(al_str(al_car(al_cdr(Hit)))) =:= "data")) of
                true -> xa_umac_filter_data_syms(al_cdr(Syms), Vmap, al_cons(al_cons(nil, Nm), Acc));
                false -> xa_umac_filter_data_syms(al_cdr(Syms), Vmap, Acc)
            end
    end.

%% Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form.
xa_umac_helper_extra_syms(Hf, Vmap) ->
    Hhd = string:lowercase(al_str(al_car(Hf))),
    case ((Hhd =:= "struct") orelse (Hhd =:= "defstruct")) of
        true -> xa_umac_struct_field_type_syms(al_cdr(al_cdr(Hf)), nil);
        false -> case (Hhd =:= "data") of
            true -> xa_umac_data_var_type_syms(al_cdr(al_cdr(Hf)), nil);
            false -> case (Hhd =:= "type") of
                true -> xa_umac_tag_type_syms(xa_umac_all_syms_loop([al_nth(2, Hf)], nil), nil);
                false -> case ((Hhd =:= "def") orelse
                    (Hhd =:= "defun") orelse
                    (Hhd =:= "def-") orelse
                    (Hhd =:= "defun-local")) of
                    true -> Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(Hf)))),
                    Hlex = xa_umac_bind_ps_avl(al_nth(2, Hf), nil),
                    Ts1 = xa_umac_param_type_syms(al_nth(2, Hf), nil),
                    Ts2 = case al_truthy(al_car(Sig)) of
                        true -> xa_umac_ret_type_syms(al_nth(1, Sig), Ts1);
                        false -> Ts1
                    end,
                    Rstk0 = xa_umac_param_ref_evals(al_nth(2, Hf), Hlex, nil),
                    Rstk = case al_truthy(al_car(Sig)) of
                        true -> xa_umac_ret_ref_evals(al_nth(1, Sig), Hlex, Rstk0);
                        false -> Rstk0
                    end,
                    Rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(Rstk, nil), Ts2),
                    Hbody = al_nth(4, Sig),
                    xa_umac_filter_data_syms(xa_umac_all_syms_loop([Hbody], nil), Vmap, Rsyms);
                    false -> nil
                end
            end
        end
    end.

%% Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro).
xa_umac_reach_loop(Todo, Vmap, Tmap, AllMset, Vseen, Tseen, FormsAcc) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> al_cons(true, FormsAcc);
        false ->
            It = al_car(Todo),
            IsTreq = al_car(It),
            Nm = al_cdr(It),
            Rem = al_cdr(Todo),
            case al_truthy(IsTreq) of
                true -> case (not al_null(xa_avl_get(Nm, Tseen))) of
                    true -> xa_umac_reach_loop(Rem, Vmap, Tmap, AllMset, Vseen, Tseen, FormsAcc);
                    false ->
                        Hit = xa_avl_get(Nm, Tmap),
                        case (Hit =:= nil orelse Hit =:= []) of
                            true -> xa_umac_reach_loop(Rem, Vmap, Tmap, AllMset, Vseen, xa_avl_put(Nm, true, Tseen), FormsAcc);
                            false ->
                                Hf = al_cdr(Hit),
                                Hnm0 = string:lowercase(al_str(case al_pairp(al_nth(1, Hf)) of
    true -> al_car(al_nth(1, Hf));
    false -> al_nth(1, Hf)
end)),
                                Already = (not al_null(xa_avl_get(Hnm0, Tseen))),
                                Tseen1 = xa_avl_put(Nm, true, xa_avl_put(Hnm0, true, Tseen)),
                                Facc1 = case al_truthy(Already) of
                                    true -> FormsAcc;
                                    false -> al_cons(Hf, FormsAcc)
                                end,
                                Hsyms = case al_truthy(Already) of
                                    true -> nil;
                                    false -> xa_umac_helper_extra_syms(Hf, Vmap)
                                end,
                                xa_umac_reach_loop(xa_rev_prepend(Hsyms, Rem), Vmap, Tmap, AllMset, Vseen, Tseen1, Facc1)
                        end
                end;
                false -> case (not al_null(xa_avl_get(Nm, AllMset))) of
                    true -> [nil];
                    false -> case (not al_null(xa_avl_get(Nm, Vseen))) of
                        true -> xa_umac_reach_loop(Rem, Vmap, Tmap, AllMset, Vseen, Tseen, FormsAcc);
                        false -> Hit_1 = xa_avl_get(Nm, Vmap),
                        case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                            true -> xa_umac_reach_loop(Rem, Vmap, Tmap, AllMset, xa_avl_put(Nm, true, Vseen), Tseen, FormsAcc);
                            false ->
                                Hf_1 = al_cdr(Hit_1),
                                Hhd = string:lowercase(al_str(al_car(Hf_1))),
                                IsType = ((Hhd =:= "struct") orelse
                                    (Hhd =:= "defstruct") orelse
                                    (Hhd =:= "data") orelse
                                    (Hhd =:= "type")),
                                Hnm0_1 = string:lowercase(al_str(case al_pairp(al_nth(1, Hf_1)) of
    true -> al_car(al_nth(1, Hf_1));
    false -> al_nth(1, Hf_1)
end)),
                                Vseen1 = case al_truthy(IsType) of
                                    true -> xa_avl_put(Nm, true, Vseen);
                                    false -> xa_avl_put(Nm, true, xa_avl_put(Hnm0_1, true, Vseen))
                                end,
                                Tseen1_1 = case al_truthy(IsType) of
                                    true -> xa_avl_put(Hnm0_1, true, Tseen);
                                    false -> Tseen
                                end,
                                Already_1 = case al_truthy(IsType) of
                                    true -> (not al_null(xa_avl_get(Hnm0_1, Tseen)));
                                    false -> (not al_null(xa_avl_get(Hnm0_1, Vseen)))
                                end,
                                Facc1_1 = case al_truthy(Already_1) of
                                    true -> FormsAcc;
                                    false -> al_cons(Hf_1, FormsAcc)
                                end,
                                IsDef = ((Hhd =:= "def") orelse
                                    (Hhd =:= "defun") orelse
                                    (Hhd =:= "def-") orelse
                                    (Hhd =:= "defun-local")),
                                Hbody = case (al_truthy(IsDef) andalso (Already_1 =:= nil orelse Already_1 =:= [])) of
                                    true -> al_nth(4, xa_split_defun_sig(al_cdr(al_cdr(al_cdr(Hf_1)))));
                                    false -> nil
                                end,
                                Hlex = case (al_truthy(IsDef) andalso (Already_1 =:= nil orelse Already_1 =:= [])) of
                                    true -> xa_umac_bind_ps_avl(al_nth(2, Hf_1), nil);
                                    false -> nil
                                end,
                                Hsyms0 = case al_truthy(Already_1) of
                                    true -> nil;
                                    false -> xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(Hbody, Hlex, nil), nil), nil)
                                end,
                                Hsyms1 = case (al_truthy(IsDef) andalso (Already_1 =:= nil orelse Already_1 =:= [])) of
                                    true -> xa_umac_filter_type_syms(xa_umac_all_syms_loop([Hbody], nil), Tmap, Hsyms0);
                                    false -> Hsyms0
                                end,
                                Hsyms_1 = case al_truthy(Already_1) of
                                    true -> nil;
                                    false -> xa_rev_prepend(xa_umac_helper_extra_syms(Hf_1, Vmap), Hsyms1)
                                end,
                                xa_umac_reach_loop(xa_rev_prepend(Hsyms_1, Rem), Vmap, Tmap, AllMset, Vseen1, Tseen1_1, Facc1_1)
                        end
                    end
                end
            end
    end.

%% Deduplicate reachable helper forms across multiple ready macros in the same expansion wave.
xa_umac_merge_helpers(Hfs, Hseen, Acc) ->
    case (Hfs =:= nil orelse Hfs =:= []) of
        true -> al_cons(Hseen, Acc);
        false ->
            Hf = al_car(Hfs),
            Hhd = string:lowercase(al_str(al_car(Hf))),
            IsType = ((Hhd =:= "struct") orelse
                (Hhd =:= "defstruct") orelse
                (Hhd =:= "data") orelse
                (Hhd =:= "type")),
            Hnm0 = string:lowercase(al_str(case al_pairp(al_nth(1, Hf)) of
    true -> al_car(al_nth(1, Hf));
    false -> al_nth(1, Hf)
end)),
            Vs = al_car(Hseen),
            Ts = al_cdr(Hseen),
            case al_truthy(IsType) of
                true -> case (not al_null(xa_avl_get(Hnm0, Ts))) of
                    true -> xa_umac_merge_helpers(al_cdr(Hfs), Hseen, Acc);
                    false -> xa_umac_merge_helpers(al_cdr(Hfs), al_cons(Vs, xa_avl_put(Hnm0, true, Ts)), al_cons(Hf, Acc))
                end;
                false -> case (not al_null(xa_avl_get(Hnm0, Vs))) of
                    true -> xa_umac_merge_helpers(al_cdr(Hfs), Hseen, Acc);
                    false -> xa_umac_merge_helpers(al_cdr(Hfs), al_cons(xa_avl_put(Hnm0, true, Vs), Ts), al_cons(Hf, Acc))
                end
            end
    end.

%% Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params.
xa_umac_collect_macros(Forms, Mset, Macs) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Mset, lists:reverse(Macs));
        false ->
            F = al_car(Forms),
            case al_truthy(xa_umac_form_is_defmacro_p(F)) of
                true ->
                    case (al_null(xa_proper_list_p(F)) orelse (xa_list_len(F) < 4) orelse al_null(is_atom(al_nth(1, F)))) of
                        true -> error("Malformed defmacro: expected (defmacro name (params...) body...)");
                        false ->
                            Mnm = string:lowercase(al_str(al_nth(1, F))),
                            Body = al_cdr(al_cdr(al_cdr(F))),
                            case al_truthy(xa_umac_reserved_p(Mnm)) of
                                true -> error(("Cannot define defmacro with reserved name: " ++ Mnm));
                                false -> case (not al_null(xa_avl_get(Mnm, Mset))) of
                                    true -> error(("Duplicate defmacro: " ++ Mnm));
                                    false -> case (al_pairp(al_cdr(Body)) andalso al_truthy(xa_umac_cap_spec_p(al_car(Body)))) of
                                        true -> error(("defmacro must be pure; capability annotations are not allowed on " ++ Mnm));
                                        false -> _Pchk = xa_umac_parse_params_loop(al_nth(2, F), nil, nil, Mnm),
                                        xa_umac_collect_macros(al_cdr(Forms), xa_avl_put(Mnm, true, Mset), al_cons(F, Macs))
                                    end
                                end
                            end
                    end;
                false -> xa_umac_collect_macros(al_cdr(Forms), Mset, Macs)
            end
    end.

%% Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox.
xa_umac_filter_type_syms(Syms, Tmap, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Syms),
            case (not al_null(xa_avl_get(Nm, Tmap))) of
                true -> xa_umac_filter_type_syms(al_cdr(Syms), Tmap, al_cons(al_cons(true, Nm), Acc));
                false -> xa_umac_filter_type_syms(al_cdr(Syms), Tmap, Acc)
            end
    end.

%% Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves.
xa_umac_split_ready(Macs, AllMset, Vmap, Tmap, Ready, Defer, Hseen, Hacc) ->
    case (Macs =:= nil orelse Macs =:= []) of
        true -> [lists:reverse(Ready), lists:reverse(Defer), lists:reverse(Hacc)];
        false ->
            Mf = al_car(Macs),
            Body = al_cdr(al_cdr(al_cdr(Mf))),
            Mlex = xa_umac_bind_ps_avl(al_nth(2, Mf), nil),
            AllS = xa_umac_all_syms_loop([Body], nil),
            Bsyms0 = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(Body, Mlex, nil), nil), nil),
            Bsyms1 = xa_umac_filter_data_syms(AllS, Vmap, Bsyms0),
            Bsyms = xa_umac_filter_type_syms(AllS, Tmap, Bsyms1),
            Rr = xa_umac_reach_loop(Bsyms, Vmap, Tmap, AllMset, nil, nil, nil),
            case al_null(al_car(Rr)) of
                true -> xa_umac_split_ready(al_cdr(Macs), AllMset, Vmap, Tmap, Ready, al_cons(Mf, Defer), Hseen, Hacc);
                false ->
                    Mg = xa_umac_merge_helpers(al_cdr(Rr), Hseen, Hacc),
                    xa_umac_split_ready(
                        al_cdr(Macs),
                        AllMset,
                        Vmap,
                        Tmap,
                        al_cons(Mf, Ready),
                        Defer,
                        al_car(Mg),
                        al_cdr(Mg)
                    )
            end
    end.

%% Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function.
xa_umac_build_bnds(Fixed, RestSym, Idx, Acc) ->
    case (Fixed =:= nil orelse Fixed =:= []) of
        true ->
            lists:reverse(case (RestSym =:= nil orelse RestSym =:= []) of
    true -> Acc;
    false -> al_cons([RestSym, ['__xam_drop', Idx, '__xam_args']], Acc)
end);
        false ->
            xa_umac_build_bnds(
                al_cdr(Fixed),
                RestSym,
                (Idx + 1),
                al_cons([al_car(Fixed), [nth, Idx, '__xam_args']], Acc)
            )
    end.

%% Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite.
xa_umac_compile_one(Idx, Mf) ->
    Mname = string:lowercase(al_str(al_nth(1, Mf))),
    Ps = xa_umac_parse_params_loop(al_nth(2, Mf), nil, nil, Mname),
    Fixed = al_car(Ps),
    RestSym = al_cdr(Ps),
    Nfix = xa_list_len(Fixed),
    RawBody = al_cdr(al_cdr(al_cdr(Mf))),
    Body0 = case al_null(al_cdr(RawBody)) of
        true -> al_car(RawBody);
        false -> al_cons(progn, RawBody)
    end,
    Body1 = xa_umac_rw_gs_eval(Body0, nil, 0, nil),
    Bnds = xa_umac_build_bnds(Fixed, RestSym, 0, nil),
    Inner = case (Bnds =:= nil orelse Bnds =:= []) of
        true -> Body1;
        false -> ['let', Bnds, Body1]
    end,
    Chk = case (RestSym =:= nil orelse RestSym =:= []) of
        true ->
            [
                'if',
                ['not', ['fx=', ['__xam_len', '__xam_args', 0], Nfix]],
                [error, ("Macro " ++ (Mname ++ (" expects " ++ (al_str(Nfix) ++ " arg(s)"))))],
                Inner
            ];
        false ->
            [
                'if',
                ['fx<', ['__xam_len', '__xam_args', 0], Nfix],
                [error, ("Macro " ++ (Mname ++ (" expects at least " ++ (al_str(Nfix) ++ " arg(s)"))))],
                Inner
            ]
    end,
    FnSym = al_sym(("__xam_m" ++ al_str(Idx))),
    [def, FnSym, ['__xam_args', '__xam_mid'], Chk].

%% Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, and `__xam_defids` dispatchers.
xa_umac_compile_ready(Ready, Idx, FnsAcc, DispAcc, IsAcc, IdsAcc) ->
    case (Ready =:= nil orelse Ready =:= []) of
        true ->
            IsFn = [def, '__xam_is', [h], al_cons('or', lists:reverse(IsAcc))],
            DispFn = [
                def,
                '__xam_call',
                [h, a, m],
                al_cons('cond', lists:reverse(al_cons([true, [error, [cat, "Unknown macro: ", h]]], DispAcc)))
            ],
            IdsFn = [def, '__xam_defids', [h], al_cons('cond', lists:reverse(al_cons([true, nil], IdsAcc)))],
            xa_append_fast(lists:reverse(FnsAcc), [IsFn, DispFn, IdsFn]);
        false ->
            Mf = al_car(Ready),
            Mname = string:lowercase(al_str(al_nth(1, Mf))),
            FnSym = al_sym(("__xam_m" ++ al_str(Idx))),
            Fdef = xa_umac_compile_one(Idx, Mf),
            Dcl = [[equal, h, Mname], [FnSym, a, m]],
            Icl = [equal, h, Mname],
            Mids = xa_umac_mg_ids_loop([al_cdr(al_cdr(al_cdr(Mf)))], nil),
            Idcl = [[equal, h, Mname], [quote, Mids]],
            xa_umac_compile_ready(
                al_cdr(Ready),
                (Idx + 1),
                al_cons(Fdef, FnsAcc),
                al_cons(Dcl, DispAcc),
                al_cons(Icl, IsAcc),
                al_cons(Idcl, IdsAcc)
            )
    end.

%% Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks).
xa_umac_walker_src() ->
    xa_join_rev(
        begin
            _Th1 = nil,
            _Th2 = al_cons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", _Th1),
            _Th3 = al_cons("(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n", _Th2),
            _Th4 = al_cons("(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n", _Th3),
            _Th5 = al_cons("(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n", _Th4),
            _Th6 = al_cons("(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n", _Th5),
            _Th7 = al_cons("(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n", _Th6),
            _Th8 = al_cons("(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n", _Th7),
            _Th9 = al_cons("(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n", _Th8),
            _Th10 = al_cons("(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n", _Th9),
            _Th11 = al_cons("(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n", _Th10),
            _Th12 = al_cons("(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) (t (__xam_chk_out_l rem args mid am hn gm))))))\n", _Th11),
            _Th13 = al_cons("(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n", _Th12),
            _Th14 = al_cons("(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n", _Th13),
            _Th15 = al_cons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", _Th14),
            _Th16 = al_cons("(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n", _Th15),
            _Th17 = al_cons("(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n", _Th16),
            _Th18 = al_cons("(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n", _Th17),
            _Th19 = al_cons("(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n", _Th18),
            _Th20 = al_cons("(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n", _Th19),
            _Th21 = al_cons("(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n", _Th20),
            _Th22 = al_cons("(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n", _Th21),
            _Th23 = al_cons("(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n", _Th22),
            _Th24 = al_cons("(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n", _Th23),
            _Th25 = al_cons("(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n", _Th24),
            _Th26 = al_cons("(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n", _Th25),
            _Th27 = al_cons("(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n", _Th26),
            _Th28 = al_cons("(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n", _Th27),
            _Th29 = al_cons("(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n", _Th28),
            _Th30 = al_cons("(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n", _Th29),
            _Th31 = al_cons("(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (__xam_ev_list (cdr args) (__xam_bind_ps (car args) lex) mid tot (cons (list 1 (list hd (car args))) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n", _Th30),
            _Th32 = al_cons("(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n", _Th31),
            _Th33 = al_cons("(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n", _Th32),
            _Th34 = al_cons("(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n", _Th33),
            _Th35 = al_cons("(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n", _Th34),
            _Th36 = al_cons("(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n", _Th35),
            _Th37 = al_cons("(def __xam_tctor_p (x) (and (pairp x) (symbolp (car x)) (let ((hn (string-downcase (str (car x))))) (or (equal hn \"vec\") (equal hn \"list\") (equal hn \"values\") (equal hn \"fn\") (equal hn \"struct\")))))\n", _Th36),
            _Th38 = al_cons("(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (symbolp t0) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"struct\")) nil) ((or (equal ts \"list\") (equal ts \"vec\")) (or (__xam_has_res_l (list p0)) (not (__xam_tctor_p p0)))) (t t))) t)) nil))\n", _Th37),
            _Th39 = al_cons("(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n", _Th38),
            _Th40 = al_cons("(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"export\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n", _Th39),
            _Th41 = al_cons("(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n", _Th40),
            al_cons("(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n", _Th41)
        end
    ).

%% Build an AVL set of lowercase macro names ready to expand in the current wave.
xa_umac_ready_set(Ready, Acc) ->
    case (Ready =:= nil orelse Ready =:= []) of
        true -> Acc;
        false ->
            Mn = string:lowercase(al_str(al_nth(1, al_car(Ready)))),
            xa_umac_ready_set(al_cdr(Ready), xa_avl_put(Mn, true, Acc))
    end.

%% Scan one cdr spine for macro name mentions, queuing only nested pairs.
xa_umac_mentions_spine(X, Rem, Rset) ->
    case (is_list(X) andalso X =/= []) of
        true -> Hd = al_car(X),
        case (is_list(Hd) andalso Hd =/= []) of
            true -> xa_umac_mentions_spine(Hd, al_cons(al_cdr(X), Rem), Rset);
            false -> case (is_atom(Hd) andalso al_truthy(xa_sb_has_p(string:lowercase(al_str(Hd)), Rset))) of
                true -> true;
                false -> xa_umac_mentions_spine(al_cdr(X), Rem, Rset)
            end
        end;
        false -> case (is_atom(X) andalso al_truthy(xa_sb_has_p(string:lowercase(al_str(X)), Rset))) of
            true -> true;
            false -> xa_umac_mentions_any(Rem, Rset)
        end
    end.

%% Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox.
xa_umac_mentions_any(Stk, Rset) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> xa_umac_mentions_spine(al_car(Stk), al_cdr(Stk), Rset)
    end.

%% Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items.
xa_umac_partition(Forms, Rset, Idx, Skel, Work) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(lists:reverse(Skel), lists:reverse(Work));
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "defmacro") andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_nth(1, F)) andalso
                (not al_null(xa_avl_get(string:lowercase(al_str(al_nth(1, F))), Rset)))) of
                true -> xa_umac_partition(al_cdr(Forms), Rset, Idx, Skel, Work);
                false -> case al_truthy(xa_umac_mentions_any([F], Rset)) of
                    true -> xa_umac_partition(
                        al_cdr(Forms),
                        Rset,
                        (Idx + 1),
                        al_cons(al_cons(slot, Idx), Skel),
                        al_cons(al_cons(Idx, F), Work)
                    );
                    false -> xa_umac_partition(al_cdr(Forms), Rset, Idx, al_cons(al_cons(keep, F), Skel), Work)
                end
            end
    end.

%% Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch.
xa_umac_take_n(Xs, N, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> al_cons(lists:reverse(Acc), Xs);
        false -> xa_umac_take_n(al_cdr(Xs), (N - 1), al_cons(al_car(Xs), Acc))
    end.

%% Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map.
xa_umac_put_batch(Pairs, Amap) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Amap;
        false ->
            P = al_car(Pairs),
            xa_umac_put_batch(al_cdr(Pairs), xa_avl_put(al_str(al_car(P)), al_cdr(P), Amap))
    end.

%% Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order.
xa_umac_splice_skel(Skel, Amap, Acc) ->
    case (Skel =:= nil orelse Skel =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Skel),
            case (al_car(It) =:= keep) of
                true -> xa_umac_splice_skel(al_cdr(Skel), Amap, al_cons(al_cdr(It), Acc));
                false ->
                    Hit = xa_avl_get(al_str(al_cdr(It)), Amap),
                    xa_umac_splice_skel(
                        al_cdr(Skel),
                        Amap,
                        xa_rev_prepend(
                            case (Hit =:= nil orelse Hit =:= []) of
                                true -> nil;
                                false -> al_cdr(Hit)
                            end,
                            Acc
                        )
                    )
            end
    end.

%% Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry.
xa_umac_is_oom_err_p(Msg) ->
    (is_list(Msg) andalso (Msg =:= "Sandbox memory limit exceeded")).

%% Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
%% xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
%% head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
%% bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
%% xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
%% call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
xa_umac_batch_fuel() ->
    50000000.

%% Return the initial per-compilation macro-expansion CPU step pool (2e8 steps).
xa_umac_total_fuel() ->
    200000000.

%% Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool.
xa_umac_site_fuel() ->
    1000000.

%% Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool.
xa_umac_fuel_cap() ->
    1000000000.

%% Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size.
xa_umac_pair_fuel() ->
    30000.

%% Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry.
xa_umac_fuel_err_p(Msg) ->
    (is_list(Msg) andalso (Msg =:= "Sandbox fuel limit exceeded")).

%% Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting.
xa_umac_unq_forms(Ents, Acc) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> Acc;
        false -> xa_umac_unq_forms(al_cdr(Ents), al_cons(al_car(al_car(Ents)), Acc))
    end.

%% (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
%% operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
xa_umac_count_sites(Stk, Rset, N, P) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(N, P);
        false ->
            X = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_null((is_list(X) andalso X =/= [])) of
                true -> xa_umac_count_sites(Rem, Rset, N, P);
                false ->
                    Hd = al_car(X),
                    case (is_atom(Hd) andalso
                        ((string:lowercase(al_str(Hd)) =:= "quote") orelse
                            (string:lowercase(al_str(Hd)) =:= "__xa_vec_lit"))) of
                        true -> xa_umac_count_sites(Rem, Rset, N, (P + 1));
                        false -> case (is_atom(Hd) andalso
                            (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso
                            al_pairp(al_cdr(X)) andalso
                            al_null(al_cdr(al_cdr(X)))) of
                            true -> xa_umac_count_sites(
                                xa_umac_unq_forms(xa_umac_push_qq_unq([al_cons(al_nth(1, X), 0)], nil, nil), Rem),
                                Rset,
                                N,
                                (P + 1)
                            );
                            false -> xa_umac_count_sites(
                                xa_mod_push_any(X, Rem),
                                Rset,
                                case (is_atom(Hd) andalso (not al_null(xa_avl_get(string:lowercase(al_str(Hd)), Rset)))) of
                                    true -> (N + 1);
                                    false -> N
                                end,
                                (P + 1)
                            )
                        end
                    end
            end
    end.

%% Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`.
xa_umac_allow(Stk, Rset) ->
    Cp = xa_umac_count_sites(Stk, Rset, 0, 0),
    A = (xa_umac_site_fuel() * al_car(Cp)),
    B = (xa_umac_pair_fuel() * al_cdr(Cp)),
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Run macro-expansion batches inside `--caps none` `xa-jit-sandbox-stats`, halving batch size on OOM and accounting fuel.
% !caps: !jit
xa_umac_exec_batches(Bundle, Work, CurId, CurTot, Amap, FirstP, Bsize, Left, Rset, SeedMgs) ->
    case ((Work =:= nil orelse Work =:= []) andalso (FirstP =:= nil orelse FirstP =:= [])) of
        true -> [true | [Amap, CurId, CurTot, Left]];
        false ->
            Tk = xa_umac_take_n(Work, Bsize, nil),
            Chunk = al_car(Tk),
            Rem = al_cdr(Tk),
            Allow = xa_umac_allow([Chunk], Rset),
            Avail = begin
                A = (Left + Allow),
                case (A < xa_umac_fuel_cap()) of
                    true -> A;
                    false -> xa_umac_fuel_cap()
                end
            end,
            Blim = (xa_umac_batch_fuel() + Allow),
            Cap = case (Avail < Blim) of
                true -> Avail;
                false -> Blim
            end,
            Res = case (Cap =< 0) of
                true -> al_vec([err, "Macro expansion step budget exceeded", 0, 0]);
                false ->
                    xa_jit_sandbox_stats(
                        Bundle,
                        "__xam_expand_batch",
                        [Chunk, CurId, CurTot, SeedMgs],
                        "none",
                        67108864,
                        Cap
                    )
            end,
            Used = case ((is_tuple(Res) andalso element(1, Res) =:= al_vec) andalso
                (al_len(Res) > 2) andalso
                is_number(al_at(Res, 2))) of
                true -> al_at(Res, 2);
                false -> 0
            end,
            Left2 = (Avail - Used),
            case (not (al_at(Res, 0) =:= ok)) of
                true ->
                    Emsg0 = case is_list(al_at(Res, 1)) of
                        true -> al_at(Res, 1);
                        false -> format_sexp(al_at(Res, 1))
                    end,
                    Emsg = case (al_truthy(xa_umac_fuel_err_p(Emsg0)) andalso (Avail < Blim)) of
                        true -> "Macro expansion step budget exceeded";
                        false -> Emsg0
                    end,
                    Clen = xa_list_len(Chunk),
                    case ((Clen > 1) andalso al_truthy(xa_umac_is_oom_err_p(Emsg))) of
                        true ->
                            xa_umac_exec_batches(
                                Bundle,
                                Work,
                                CurId,
                                CurTot,
                                Amap,
                                FirstP,
                                al_div(Clen, 2),
                                Left2,
                                Rset,
                                SeedMgs
                            );
                        false -> al_cons(nil, Emsg)
                    end;
                false ->
                    Out = al_at(Res, 1),
                    Pairs = al_nth(0, Out),
                    Nid = al_nth(1, Out),
                    Ntot = al_nth(2, Out),
                    Amap2 = xa_umac_put_batch(Pairs, Amap),
                    Seed2 = case (Rem =:= nil orelse Rem =:= []) of
                        true -> SeedMgs;
                        false -> xa_umac_mg_uniq_loop([Pairs], xa_umac_list_to_avl(SeedMgs, nil), SeedMgs)
                    end,
                    xa_umac_exec_batches(Bundle, Rem, Nid, Ntot, Amap2, nil, Bsize, Left2, Rset, Seed2)
            end
    end.

%% Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions.
xa_umac_chk_no_xam_defs_loop(Stk) ->
    case al_null((is_list(Stk) andalso Stk =/= [])) of
        true -> true;
        false ->
            F = al_car(Stk),
            Rem = al_cdr(Stk),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                        true -> Fn = xa_def_hdr_name(al_nth(1, F)),
                        case ((not (Fn =:= nil orelse Fn =:= [])) andalso al_truthy(xa_umac_xam_pfx_p(al_str(Fn)))) of
                            true -> error(("Forbidden internal macro symbol in user code: " ++ al_str(Fn)));
                            false -> xa_umac_chk_no_xam_defs_loop(Rem)
                        end;
                        false -> case ((Hn =:= "module") andalso al_pairp(al_cdr(al_cdr(F)))) of
                            true -> xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(al_cdr(al_cdr(F)), Rem));
                            false -> case (Hn =:= "progn") of
                                true -> xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(al_cdr(F), Rem));
                                false -> case ((Hn =:= "__xa_mod_top") andalso al_pairp(al_cdr(al_cdr(F)))) of
                                    true -> xa_umac_chk_no_xam_defs_loop(al_cons(al_nth(2, F), Rem));
                                    false -> xa_umac_chk_no_xam_defs_loop(Rem)
                                end
                            end
                        end
                    end;
                false -> xa_umac_chk_no_xam_defs_loop(Rem)
            end
    end.

%% A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the
%% sandbox walker's helpers); matches alien-eval's "Forbidden internal macro symbol in user code".
xa_umac_chk_no_xam_defs(Forms) ->
    xa_umac_chk_no_xam_defs_loop(Forms).

%% Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
%% check fn/macro clashes), optionally allowing host stash ops in trusted evaluator builds.
xa_umac_prep_opts(Forms0, AllowStash, Ifm) ->
    Forms = xa_norm_vec_lits(Forms0),
    _Chk = xa_check_no_internal_syms_only_opts(Forms, AllowStash),
    _Chkx = xa_umac_chk_no_xam_defs(Forms),
    _Nchk = xa_mod_chk_nested_modimp(Forms),
    Hasm = xa_mod_has_forms_p(Forms),
    Mforms = case al_truthy(Hasm) of
        true -> xa_expand_modules_if(Forms, Ifm);
        false -> Forms
    end,
    _Pchk = case al_truthy(Hasm) of
        true -> xa_mod_enforce_privs(Mforms);
        false -> nil
    end,
    _Clash = xa_umac_chk_fn_macro_clash(Mforms, xa_umac_top_macro_names(Mforms, nil)),
    StartId = (xa_umac_max_mg_loop([Mforms], 0) + 1),
    [Hasm, Mforms, StartId].

%% Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes).
xa_umac_prep(Forms0) ->
    xa_umac_prep_opts(Forms0, nil, nil).

%% Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking.
xa_umac_top_macro_names(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case (al_truthy(xa_umac_form_is_defmacro_p(F)) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_nth(1, F))) of
                true ->
                    xa_umac_top_macro_names(
                        al_cdr(Forms),
                        xa_avl_put(string:lowercase(al_str(al_nth(1, F))), true, Acc)
                    );
                false -> xa_umac_top_macro_names(al_cdr(Forms), Acc)
            end
    end.

%% Reject programs that define the same name as both a function and a macro.
xa_umac_chk_fn_macro_clash(Forms, Mset) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> true;
        false ->
            F = al_car(Forms),
            Fn = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            case (not (Fn =:= nil orelse Fn =:= [])) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    Nm = string:lowercase(al_str(Fn)),
                    case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                        (not al_null(xa_avl_get(Nm, Mset)))) of
                        true -> error(("Name defined as both a function and a macro: " ++ Nm));
                        false -> xa_umac_chk_fn_macro_clash(al_cdr(Forms), Mset)
                    end;
                false -> xa_umac_chk_fn_macro_clash(al_cdr(Forms), Mset)
            end
    end.

%% Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
%% pulled into a macro expansion wave and are unreferenced by surviving runtime code.
xa_umac_priv_def_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        al_pairp(al_cdr(F)) andalso
        al_pairp(al_cdr(al_cdr(F))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(F))))) of
        true ->
            Hd = string:lowercase(al_str(al_car(F))),
            Fn = xa_def_hdr_name(al_nth(1, F)),
            case ((not (Fn =:= nil orelse Fn =:= [])) andalso ((Hd =:= "def-") orelse (Hd =:= "defun-local"))) of
                true -> string:lowercase(al_str(Fn));
                false -> nil
            end;
        false -> nil
    end.

%% Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form.
xa_umac_any_def_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
        true ->
            Hd = string:lowercase(al_str(al_car(F))),
            Fn = xa_def_hdr_name(al_nth(1, F)),
            case ((not (Fn =:= nil orelse Fn =:= [])) andalso
                ((Hd =:= "def") orelse (Hd =:= "defun") orelse (Hd =:= "def-") orelse (Hd =:= "defun-local"))) of
                true -> string:lowercase(al_str(Fn));
                false -> nil
            end;
        false -> nil
    end.

%% a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
%% the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
xa_umac_mh_orig_name(Nm) ->
    I = string_find(Nm, "/__xa_mh_", 0),
    case (I < 0) of
        true -> nil;
        false -> (al_sub(Nm, 0, (I + 1)) ++ al_sub(Nm, (I + 9), al_len(Nm)))
    end.

%% Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates.
xa_umac_record_priv_helpers(Helpers, Hset) ->
    case (Helpers =:= nil orelse Helpers =:= []) of
        true -> Hset;
        false ->
            Nm = xa_umac_priv_def_name(al_car(Helpers)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_umac_record_priv_helpers(al_cdr(Helpers), Hset);
                false ->
                    Orig = xa_umac_mh_orig_name(Nm),
                    xa_umac_record_priv_helpers(
                        al_cdr(Helpers),
                        xa_avl_put(
                            Nm,
                            true,
                            case (Orig =:= nil orelse Orig =:= []) of
                                true -> Hset;
                                false -> xa_avl_put(Orig, true, Hset)
                            end
                        )
                    )
            end
    end.

%% Check whether any parameter in a definition carries a refinement predicate.
xa_umac_params_have_ref_p(Ps) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> nil;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                true -> true;
                false -> xa_umac_params_have_ref_p(al_cdr(Ps))
            end
    end.

%% Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning).
xa_umac_def_has_spec_p(F) ->
    case (al_null((is_list(F) andalso F =/= [])) orelse
        al_null(al_pairp(al_cdr(F))) orelse
        al_null(al_pairp(al_cdr(al_cdr(F)))) orelse
        al_null(al_pairp(al_cdr(al_cdr(al_cdr(F)))))) of
        true -> nil;
        false ->
            Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
            Cs = xa_split_defun_contracts(al_nth(4, Sig), nil, nil, nil),
            case xa_umac_params_have_ref_p(al_nth(2, F)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case case al_truthy(al_car(Sig)) of true -> xa_umac_ret_ref_p(al_nth(1, Sig)); false -> nil end of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((not al_null(al_nth(0, Cs))) orelse
                                (not al_null(al_nth(1, Cs))) orelse
                                (not al_null(al_nth(2, Cs))))
                    end
            end
    end.

%% Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable.
xa_umac_index_prune_cands(Forms, Hset, Cmap, Dups) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Cmap, Dups);
        false ->
            F = al_car(Forms),
            Anm = xa_umac_any_def_name(F),
            case ((Anm =:= nil orelse Anm =:= []) orelse al_null(xa_avl_get(Anm, Hset))) of
                true -> xa_umac_index_prune_cands(al_cdr(Forms), Hset, Cmap, Dups);
                false ->
                    Pnm = xa_umac_priv_def_name(F),
                    case ((Pnm =:= nil orelse Pnm =:= []) orelse
                        al_truthy(xa_umac_def_has_spec_p(F)) orelse
                        (not al_null(xa_avl_get(Anm, Cmap))) orelse
                        (not al_null(xa_avl_get(Anm, Dups)))) of
                        true -> xa_umac_index_prune_cands(al_cdr(Forms), Hset, Cmap, xa_avl_put(Anm, true, Dups));
                        false -> xa_umac_index_prune_cands(al_cdr(Forms), Hset, xa_avl_put(Pnm, F, Cmap), Dups)
                    end
            end
    end.

%% Check whether a top-level form is a non-duplicate prunable private macro helper.
xa_umac_is_prunable_cand_p(F, Cmap, Dups) ->
    Nm = xa_umac_priv_def_name(F),
    ((not (Nm =:= nil orelse Nm =:= [])) andalso
        (not al_null(xa_avl_get(Nm, Cmap))) andalso
        al_null(xa_avl_get(Nm, Dups))).

%% Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list.
xa_umac_all_syms_in_loop(Stk, Cmap, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Out;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(E) of
                true -> S = string:lowercase(al_str(E)),
                case al_truthy(xa_sb_has_p(S, Cmap)) of
                    true -> xa_umac_all_syms_in_loop(Rem, Cmap, al_cons(S, Out));
                    false -> xa_umac_all_syms_in_loop(Rem, Cmap, Out)
                end;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> xa_umac_all_syms_in_loop([al_car(E) | al_cons(al_cdr(E), Rem)], Cmap, Out);
                    false -> case (is_tuple(E) andalso element(1, E) =:= al_vec) of
                        true -> xa_umac_all_syms_in_loop(xa_umac_push_vec(E, 0, al_len(E), Rem), Cmap, Out);
                        false -> xa_umac_all_syms_in_loop(Rem, Cmap, Out)
                    end
                end
            end
    end.

%% Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers.
xa_umac_collect_noncand_syms(Forms, Cmap, Dups, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case al_truthy(xa_umac_is_prunable_cand_p(F, Cmap, Dups)) of
                true -> xa_umac_collect_noncand_syms(al_cdr(Forms), Cmap, Dups, Acc);
                false -> xa_umac_collect_noncand_syms(al_cdr(Forms), Cmap, Dups, xa_umac_all_syms_in_loop([F], Cmap, Acc))
            end
    end.

%% Compute the transitive set of private macro helpers still referenced by surviving runtime code.
xa_umac_live_priv_loop(Todo, Cmap, Dups, Live) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> Live;
        false ->
            Nm = al_car(Todo),
            Rem = al_cdr(Todo),
            Hit = xa_avl_get(Nm, Cmap),
            case ((not (Hit =:= nil orelse Hit =:= [])) andalso
                al_null(xa_avl_get(Nm, Dups)) andalso
                al_null(xa_avl_get(Nm, Live))) of
                true ->
                    F = al_cdr(Hit),
                    xa_umac_live_priv_loop(
                        xa_umac_all_syms_loop([al_cdr(al_cdr(F))], Rem),
                        Cmap,
                        Dups,
                        xa_avl_put(Nm, true, Live)
                    );
                false -> xa_umac_live_priv_loop(Rem, Cmap, Dups, Live)
            end
    end.

%% Drop unreferenced compile-time-only private macro helpers from the post-expansion form list.
xa_umac_filter_live_privs(Forms, Cmap, Dups, Live, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case (al_truthy(xa_umac_is_prunable_cand_p(F, Cmap, Dups)) andalso
                al_null(xa_avl_get(xa_umac_priv_def_name(F), Live))) of
                true -> xa_umac_filter_live_privs(al_cdr(Forms), Cmap, Dups, Live, Acc);
                false -> xa_umac_filter_live_privs(al_cdr(Forms), Cmap, Dups, Live, al_cons(F, Acc))
            end
    end.

%% Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete.
xa_umac_prune_dead_helpers(Forms, Hset) ->
    case (Hset =:= nil orelse Hset =:= []) of
        true -> Forms;
        false ->
            Idx = xa_umac_index_prune_cands(Forms, Hset, nil, nil),
            Cmap = al_car(Idx),
            Dups = al_cdr(Idx),
            case (Cmap =:= nil orelse Cmap =:= []) of
                true -> Forms;
                false ->
                    Seeds = xa_umac_collect_noncand_syms(Forms, Cmap, Dups, nil),
                    Live = xa_umac_live_priv_loop(Seeds, Cmap, Dups, nil),
                    xa_umac_filter_live_privs(Forms, Cmap, Dups, Live, nil)
            end
    end.

%% Plan one macro-expansion wave: split ready macros, compile dispatchers+walker bundle, and partition forms into work batches.
xa_umac_plan_pass_in(Forms, AllowPre) ->
    Col = xa_umac_collect_macros(Forms, nil, nil),
    AllMset = al_car(Col),
    Macs = al_cdr(Col),
    Hm = xa_umac_index_helpers_in(Forms, nil, nil, AllowPre),
    Sp = xa_umac_split_ready(Macs, AllMset, al_car(Hm), al_cdr(Hm), nil, nil, [nil], nil),
    Ready = al_nth(0, Sp),
    Helpers = al_nth(2, Sp),
    case (Ready =:= nil orelse Ready =:= []) of
        true -> al_cons(nil, "Macro dependency cycle: no defmacro can compile without expanding another active defmacro");
        false ->
            _Xchk1 = xa_umac_chk_no_xam_in(Ready, AllowPre),
            _Xchk2 = xa_umac_chk_no_xam_in(Helpers, AllowPre),
            MacFns = xa_umac_compile_ready(Ready, 0, nil, nil, nil, nil),
            Walker = xa_std_parse_lisp(xa_umac_walker_src()),
            Bundle = xa_append_fast(Helpers, xa_append_fast(MacFns, Walker)),
            Rset = xa_umac_ready_set(Ready, nil),
            Part = xa_umac_partition(Forms, Rset, 0, nil, nil),
            [true | [Bundle, al_car(Part), al_cdr(Part), Rset, Helpers]]
    end.

%% Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed.
xa_umac_plan_pass(Forms) ->
    xa_umac_plan_pass_in(Forms, nil).

%% Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, accumulating private macro helper candidates.
% !caps: !jit
xa_umac_run_pass_h(Forms, StartId, PassNum, AllowPre, Hset, Left) ->
    case al_null(xa_umac_has_defmacro_p(Forms)) of
        true -> [true | al_cons(Forms, Hset)];
        false -> case (PassNum >= 16) of
            true -> al_cons(nil, "Macro expansion meta-pass limit exceeded (max 16)");
            false -> Plan = xa_umac_plan_pass_in(Forms, AllowPre),
            case al_null(al_car(Plan)) of
                true -> Plan;
                false ->
                    Pinfo = al_cdr(Plan),
                    Bundle = al_nth(0, Pinfo),
                    Skel = al_nth(1, Pinfo),
                    Work = al_nth(2, Pinfo),
                    Hset2 = xa_umac_record_priv_helpers(al_nth(4, Pinfo), Hset),
                    Smgs = xa_umac_mg_uniq_loop([Forms], nil, nil),
                    Bres = xa_umac_exec_batches(Bundle, Work, StartId, 0, nil, true, 512, Left, al_nth(3, Pinfo), Smgs),
                    case al_null(al_car(Bres)) of
                        true -> Bres;
                        false ->
                            Bo = al_cdr(Bres),
                            Nforms = xa_umac_splice_skel(Skel, al_nth(0, Bo), nil),
                            Nid = al_nth(1, Bo),
                            case al_truthy(xa_umac_has_defmacro_p(Nforms)) of
                                true -> xa_umac_run_pass_h(Nforms, Nid, (PassNum + 1), AllowPre, Hset2, al_nth(3, Bo));
                                false -> [true | al_cons(Nforms, Hset2)]
                            end
                    end
            end
        end
    end.

%% Run macro-expansion waves returning `(t . expanded-forms)` or `(nil . err-msg)` without exposing the helper set.
% !caps: !jit
xa_umac_run_pass_in(Forms, StartId, PassNum, AllowPre, Left) ->
    R = xa_umac_run_pass_h(Forms, StartId, PassNum, AllowPre, nil, Left),
    case al_truthy(al_car(R)) of
        true -> al_cons(true, al_car(al_cdr(R)));
        false -> R
    end.

%% Standard macro-expansion wave driver starting with the full per-compilation fuel budget.
% !caps: !jit
xa_umac_run_pass(Forms, StartId, PassNum) ->
    xa_umac_run_pass_in(Forms, StartId, PassNum, nil, xa_umac_total_fuel()).

%% Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server.
% !caps: (!try !jit)
xa_umac_run_pass_try_h(Forms, StartId, PassNum, Hset, Left) ->
    Htry = al_try(fun() -> xa_umac_has_defmacro_p(Forms) end),
    case (not (al_at(Htry, 0) =:= ok)) of
        true -> al_cons(nil, case is_list(al_at(Htry, 1)) of
    true -> al_at(Htry, 1);
    false -> format_sexp(al_at(Htry, 1))
end);
        false -> case al_null(al_at(Htry, 1)) of
            true -> [true | al_cons(Forms, Hset)];
            false -> case (PassNum >= 16) of
                true -> al_cons(nil, "Macro expansion meta-pass limit exceeded (max 16)");
                false -> Ptry = al_try(fun() -> xa_umac_plan_pass(Forms) end),
                case (not (al_at(Ptry, 0) =:= ok)) of
                    true ->
                        al_cons(nil, case is_list(al_at(Ptry, 1)) of
    true -> al_at(Ptry, 1);
    false -> format_sexp(al_at(Ptry, 1))
end);
                    false ->
                        Plan = al_at(Ptry, 1),
                        case al_null(al_car(Plan)) of
                            true -> Plan;
                            false ->
                                Pinfo = al_cdr(Plan),
                                Bundle = al_nth(0, Pinfo),
                                Skel = al_nth(1, Pinfo),
                                Work = al_nth(2, Pinfo),
                                Hset2 = xa_umac_record_priv_helpers(al_nth(4, Pinfo), Hset),
                                Smgs = xa_umac_mg_uniq_loop([Forms], nil, nil),
                                Bres = xa_umac_exec_batches(Bundle, Work, StartId, 0, nil, true, 512, Left, al_nth(3, Pinfo), Smgs),
                                case al_null(al_car(Bres)) of
                                    true -> Bres;
                                    false ->
                                        Bo = al_cdr(Bres),
                                        Stry = al_try(fun() -> xa_umac_splice_skel(Skel, al_nth(0, Bo), nil) end),
                                        case (not (al_at(Stry, 0) =:= ok)) of
                                            true ->
                                                al_cons(nil, case is_list(al_at(Stry, 1)) of
    true -> al_at(Stry, 1);
    false -> format_sexp(al_at(Stry, 1))
end);
                                            false ->
                                                Nforms = al_at(Stry, 1),
                                                Nid = al_nth(1, Bo),
                                                xa_umac_run_pass_try_h(Nforms, Nid, (PassNum + 1), Hset2, al_nth(3, Bo))
                                        end
                                end
                        end
                end
            end
        end
    end.

%% Exception-safe macro-expansion wave driver returning `(t . expanded-forms)` or `(nil . err-msg)`.
% !caps: (!try !jit)
xa_umac_run_pass_try(Forms, StartId, PassNum, Left) ->
    R = xa_umac_run_pass_try_h(Forms, StartId, PassNum, nil, Left),
    case al_truthy(al_car(R)) of
        true -> al_cons(true, al_car(al_cdr(R)));
        false -> R
    end.

%% macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
%% from the expanded program so the run-time code is exactly the module's own definitions
xa_mh_copy_form_p(F) ->
    Fn = case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso al_pairp(al_cdr(F))) of
        true -> xa_def_hdr_name(al_nth(1, F));
        false -> nil
    end,
    case (not (Fn =:= nil orelse Fn =:= [])) of
        true ->
            case al_truthy(begin
                Hn = string:lowercase(al_str(al_car(F))),
                ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local"))
            end) of
                true ->
                    (string_find(string:lowercase(al_str(Fn)), "/__xa_mh_", 0) >= 0);
                false -> nil
            end;
        false -> nil
    end.

%% Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list.
xa_mh_strip_loop(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_mh_copy_form_p(al_car(Forms))) of
            true -> xa_mh_strip_loop(al_cdr(Forms), Acc);
            false -> xa_mh_strip_loop(al_cdr(Forms), al_cons(al_car(Forms), Acc))
        end
    end.

%% Entry point removing module-internal macro-time helper copies after macro expansion finishes.
xa_mh_strip(Forms) ->
    xa_mh_strip_loop(Forms, nil).

%% Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
%% dead private helpers (optionally allowing host stash ops in trusted evaluator builds).
% !caps: !jit
xa_expand_user_macros_safe_opts(Forms0, AllowStash, Ifm) ->
    case al_null(xa_umac_has_defmacro_p(Forms0)) of
        true ->
            _Chkx = xa_umac_chk_no_xam_defs(Forms0),
            al_cons(true, Forms0);
        false ->
            Pr = xa_umac_prep_opts(Forms0, AllowStash, Ifm),
            Hasm = al_nth(0, Pr),
            Mforms = al_nth(1, Pr),
            StartId = al_nth(2, Pr),
            Res = xa_umac_run_pass_h(Mforms, StartId, 0, nil, nil, xa_umac_total_fuel()),
            case al_null(al_car(Res)) of
                true -> Res;
                false ->
                    Out0 = al_car(al_cdr(Res)),
                    Hset = al_cdr(al_cdr(Res)),
                    Out1 = case al_truthy(Hasm) of
                        true -> xa_mod_enforce_privs(xa_mh_strip(Out0));
                        false -> Out0
                    end,
                    _Chk = xa_check_no_internal_ops_opts(Out1, AllowStash),
                    Out = xa_umac_prune_dead_helpers(Out1, Hset),
                    al_cons(true, Out)
            end
    end.

%% Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune dead private helpers.
% !caps: !jit
xa_expand_user_macros_safe(Forms0) ->
    xa_expand_user_macros_safe_opts(Forms0, nil, nil).

%% Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t . forms)` or `(nil . err-msg)`.
% !caps: (!try !jit)
xa_expand_user_macros_try(Forms0) ->
    Htry = al_try(fun() -> xa_umac_has_defmacro_p(Forms0) end),
    case (not (al_at(Htry, 0) =:= ok)) of
        true -> al_cons(nil, case is_list(al_at(Htry, 1)) of
    true -> al_at(Htry, 1);
    false -> format_sexp(al_at(Htry, 1))
end);
        false -> case al_null(al_at(Htry, 1)) of
            true -> Xtry = al_try(fun() -> xa_umac_chk_no_xam_defs(Forms0) end),
            case (al_at(Xtry, 0) =:= ok) of
                true -> al_cons(true, Forms0);
                false ->
                    al_cons(nil, case is_list(al_at(Xtry, 1)) of
    true -> al_at(Xtry, 1);
    false -> format_sexp(al_at(Xtry, 1))
end)
            end;
            false -> Ptry = al_try(fun() -> xa_umac_prep(Forms0) end),
            case (not (al_at(Ptry, 0) =:= ok)) of
                true ->
                    al_cons(nil, case is_list(al_at(Ptry, 1)) of
    true -> al_at(Ptry, 1);
    false -> format_sexp(al_at(Ptry, 1))
end);
                false ->
                    Pr = al_at(Ptry, 1),
                    Hasm = al_nth(0, Pr),
                    Mforms = al_nth(1, Pr),
                    StartId = al_nth(2, Pr),
                    Res = xa_umac_run_pass_try_h(Mforms, StartId, 0, nil, xa_umac_total_fuel()),
                    case al_null(al_car(Res)) of
                        true -> Res;
                        false ->
                            Etry = al_try(fun() -> Out0 = al_car(al_cdr(Res)),
    Hset = al_cdr(al_cdr(Res)),
    Out1 = case al_truthy(Hasm) of
        true -> xa_mod_enforce_privs(xa_mh_strip(Out0));
        false -> Out0
    end,
    _Chk = xa_check_no_internal_ops(Out1),
    xa_umac_prune_dead_helpers(Out1, Hset) end),
                            case (al_at(Etry, 0) =:= ok) of
                                true -> al_cons(true, al_at(Etry, 1));
                                false ->
                                    al_cons(nil, case is_list(al_at(Etry, 1)) of
    true -> al_at(Etry, 1);
    false -> format_sexp(al_at(Etry, 1))
end)
                            end
                    end
            end
        end
    end.

%% Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops).
% !caps: !jit
xa_expand_user_macros_opts(Forms0, AllowStash) ->
    xa_expand_user_macros_if(Forms0, AllowStash, nil).

%% Expand user macros after recognizing field type names supplied by sibling XIF metadata.
% !caps: !jit
xa_expand_user_macros_if(Forms0, AllowStash, Ifm) ->
    case al_null(xa_umac_has_defmacro_p(Forms0)) of
        true ->
            _Chkx = xa_umac_chk_no_xam_defs(Forms0),
            Forms0;
        false ->
            R = xa_expand_user_macros_safe_opts(Forms0, AllowStash, Ifm),
            case al_truthy(al_car(R)) of
                true -> al_cdr(R);
                false -> error(("Macro expansion error: " ++ al_cdr(R)))
            end
    end.

%% Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists).
% !caps: !jit
xa_expand_user_macros(Forms0) ->
    xa_expand_user_macros_opts(Forms0, nil).

%% Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules.
% !caps: !jit
xa_expand_program(Forms0) ->
    xa_expand_program_if(Forms0, nil).

%% Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
% !caps: !jit
xa_expand_program_if(Forms0, Ifm) ->
    case al_truthy(xa_umac_has_defmacro_p(Forms0)) of
        true -> xa_expand_user_macros_if(Forms0, nil, Ifm);
        false ->
            Forms = xa_norm_vec_lits(Forms0),
            _Chk = xa_check_no_internal_ops(Forms),
            _Chkx = xa_umac_chk_no_xam_defs(Forms),
            _Nchk = xa_mod_chk_nested_modimp(Forms),
            Hasm = xa_mod_has_forms_p(Forms),
            case al_truthy(Hasm) of
                true -> xa_mod_enforce_privs(xa_expand_modules_if(Forms, Ifm));
                false -> Forms
            end
    end.

%% Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix.
xa_fmt_f64_has_dot_exp_p(S, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 46) orelse (Cc =:= 101) orelse (Cc =:= 69)) of
                true -> true;
                false -> xa_fmt_f64_has_dot_exp_p(S, (I + 1), N)
            end
    end.

%% Format an `f64` value as valid readable Alien source (`(f64 "nan")`, `1e999`, `-1e999`, or decimal with `.0`).
xa_fmt_src_f64(X) ->
    case (not (X == X)) of
        true -> "(f64 \"nan\")";
        false ->
            S = al_str(X),
            case (S =:= "inf") of
                true -> "1e999";
                false -> case (S =:= "-inf") of
                    true -> "-1e999";
                    false -> case al_truthy(xa_fmt_f64_has_dot_exp_p(S, 0, al_len(S))) of
                        true -> S;
                        false -> (S ++ ".0")
                    end
                end
            end
    end.

%% Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`.
xa_fmt_src_is_veclit_p(V) ->
    case al_null((is_list(V) andalso V =/= [])) of
        true -> nil;
        false ->
            Hd = al_car(V),
            case is_atom(Hd) of
                true ->
                    case (al_str(Hd) =:= "__xa_vec_lit") of
                        true ->
                            xa_std_proper_list_p(al_cdr(V));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist.
xa_fmt_src_push_rev_elems(Relems, Mode, Stk) ->
    case (Relems =:= nil orelse Relems =:= []) of
        true -> Stk;
        false ->
            Itm = al_car(Relems),
            Nxt = al_cdr(Relems),
            S1 = al_cons([1 | al_cons(Mode, Itm)], Stk),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> S1;
                false ->
                    S2 = al_cons(al_cons(0, " "), S1),
                    xa_fmt_src_push_rev_elems(Nxt, Mode, S2)
            end
    end.

%% Push vector elements separated by spaces onto the iterative source-printer worklist in quoted-datum mode.
xa_fmt_src_push_vec_elems(V, I, Stk) ->
    case (I < 0) of
        true -> Stk;
        false ->
            S1 = al_cons([1 | al_cons(4, al_at(V, I))], Stk),
            S2 = case (I > 0) of
                true -> al_cons(al_cons(0, " "), S1);
                false -> S1
            end,
            xa_fmt_src_push_vec_elems(V, (I - 1), S2)
    end.

%% Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist.
xa_fmt_src_pair_tail(Tail, Mode, Stk) ->
    case (Tail =:= nil orelse Tail =:= []) of
        true -> Stk;
        false ->
            S1 = al_cons([1 | al_cons(Mode, Tail)], Stk),
            al_cons(al_cons(0, " . "), S1)
    end.

%% Collect a list spine in reverse order paired with its terminating tail, stopping before embedded `__xa_vec_lit` forms.
xa_fmt_src_collect_list(Cur, Acc) ->
    case al_null((is_list(Cur) andalso Cur =/= [])) of
        true -> al_cons(Acc, Cur);
        false -> case al_truthy(xa_fmt_src_is_veclit_p(Cur)) of
            true -> al_cons(Acc, Cur);
            false -> xa_fmt_src_collect_list(al_cdr(Cur), al_cons(al_car(Cur), Acc))
        end
    end.

%% Render a pair form as `#(...)`, `'datum` (or unquoted f64 in code mode), or a proper/dotted parenthesized list.
xa_fmt_src_pair(Item, Mode, Stk, Out, Lp, Rp) ->
    case al_truthy(xa_fmt_src_is_veclit_p(Item)) of
        true -> Elems = al_cdr(Item),
        case (Elems =:= nil orelse Elems =:= []) of
            true -> xa_fmt_src_loop(Stk, al_cons("#()", Out), Lp, Rp);
            false ->
                S1 = al_cons(al_cons(0, Rp), Stk),
                S2 = xa_fmt_src_push_rev_elems(lists:reverse(Elems), 4, S1),
                xa_fmt_src_loop(S2, al_cons(("#" ++ Lp), Out), Lp, Rp)
        end;
        false -> case al_truthy(xa_std_is_quote_form(Item)) of
            true -> Qval = al_nth(1, Item),
            case ((Mode =:= 1) andalso is_float(Qval)) of
                true -> xa_fmt_src_loop(Stk, al_cons(xa_fmt_src_f64(Qval), Out), Lp, Rp);
                false -> xa_fmt_src_loop(al_cons([1 | al_cons(4, Qval)], Stk), al_cons("'", Out), Lp, Rp)
            end;
            false -> Col = xa_fmt_src_collect_list(Item, nil),
            Relems = al_car(Col),
            Tail = al_cdr(Col),
            S1_1 = al_cons(al_cons(0, Rp), Stk),
            S2_1 = xa_fmt_src_pair_tail(Tail, Mode, S1_1),
            S3 = xa_fmt_src_push_rev_elems(Relems, Mode, S2_1),
            xa_fmt_src_loop(S3, al_cons(Lp, Out), Lp, Rp)
        end
    end.

%% Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text.
xa_fmt_src_loop(Stk, Out, Lp, Rp) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> xa_std_join_rev(Out);
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Top),
            case (Tag =:= 0) of
                true -> xa_fmt_src_loop(Rem, al_cons(al_cdr(Top), Out), Lp, Rp);
                false ->
                    Payload = al_cdr(Top),
                    Mode = al_car(Payload),
                    Item = al_cdr(Payload),
                    case (Item =:= nil orelse Item =:= []) of
                        true -> xa_fmt_src_loop(Rem, al_cons("nil", Out), Lp, Rp);
                        false -> case is_atom(Item) of
                            true -> xa_fmt_src_loop(Rem, al_cons(xa_std_sym_repr(al_str(Item)), Out), Lp, Rp);
                            false -> case is_float(Item) of
                                true -> xa_fmt_src_loop(Rem, al_cons(xa_fmt_src_f64(Item), Out), Lp, Rp);
                                false -> case is_number(Item) of
                                    true -> xa_fmt_src_loop(Rem, al_cons(al_str(Item), Out), Lp, Rp);
                                    false -> case is_list(Item) of
                                        true -> xa_fmt_src_loop(Rem, al_cons(xa_std_escape_str(Item), Out), Lp, Rp);
                                        false -> case (is_tuple(Item) andalso element(1, Item) =:= al_vec) of
                                            true -> N = al_len(Item),
                                            case (N =:= 0) of
                                                true -> xa_fmt_src_loop(Rem, al_cons("#()", Out), Lp, Rp);
                                                false ->
                                                    S1 = al_cons(al_cons(0, Rp), Rem),
                                                    S2 = xa_fmt_src_push_vec_elems(Item, (N - 1), S1),
                                                    xa_fmt_src_loop(S2, al_cons(("#" ++ Lp), Out), Lp, Rp)
                                            end;
                                            false -> case (is_list(Item) andalso Item =/= []) of
                                                true -> xa_fmt_src_pair(Item, Mode, Rem, Out, Lp, Rp);
                                                false -> xa_fmt_src_loop(Rem, al_cons(format_sexp(Item), Out), Lp, Rp)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Format a single expanded AST expression as Alien source text.
xa_fmt_src_sexp(Val) ->
    Lp = xa_std_lparen(),
    Rp = xa_std_rparen(),
    Job = [1 | al_cons(1, Val)],
    xa_fmt_src_loop([Job], nil, Lp, Rp).

%% Format a sequence of top-level expanded forms separated by blank lines into a source program string.
xa_fmt_src_prog_loop(Forms, Acc, Lp, Rp) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> xa_std_join_rev(al_cons("\n", Acc));
        false ->
            Job = [1 | al_cons(1, al_car(Forms))],
            Fstr = xa_fmt_src_loop([Job], nil, Lp, Rp),
            Nxt = al_cdr(Forms),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> xa_fmt_src_prog_loop(Nxt, al_cons(Fstr, Acc), Lp, Rp);
                false -> xa_fmt_src_prog_loop(Nxt, ["\n\n" | al_cons(Fstr, Acc)], Lp, Rp)
            end
    end.

%% Expand macros and modules in `forms0` and print the resulting canonical Alien source program.
% !caps: !jit
xa_expand_program_source(Forms0) ->
    Forms = xa_expand_program(Forms0),
    case (Forms =:= nil orelse Forms =:= []) of
        true -> "";
        false ->
            Lp = xa_std_lparen(),
            Rp = xa_std_rparen(),
            xa_fmt_src_prog_loop(Forms, nil, Lp, Rp)
    end.

%% Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set.
xa_xao_add_mod_exps(Mname, Syms, Acc) ->
    case al_null((is_list(Syms) andalso Syms =/= [])) of
        true -> Acc;
        false ->
            S = al_car(Syms),
            case is_atom(S) of
                true ->
                    xa_xao_add_mod_exps(
                        Mname,
                        al_cdr(Syms),
                        xa_avl_put((Mname ++ ("/" ++ string:lowercase(al_str(S)))), true, Acc)
                    );
                false -> xa_xao_add_mod_exps(Mname, al_cdr(Syms), Acc)
            end
    end.

%% Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported.
xa_xao_scan_mod_exps(Mname, Body, Acc) ->
    case al_null((is_list(Body) andalso Body =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Body),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "export")) of
                true -> xa_xao_scan_mod_exps(Mname, al_cdr(Body), xa_xao_add_mod_exps(Mname, al_cdr(F), Acc));
                false -> xa_xao_scan_mod_exps(Mname, al_cdr(Body), Acc)
            end
    end.

%% Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit.
xa_xao_unit_mod_exports(Forms, Acc) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "module") andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_nth(1, F))) of
                true ->
                    xa_xao_unit_mod_exports(
                        al_cdr(Forms),
                        xa_xao_scan_mod_exps(string:lowercase(al_str(al_nth(1, F))), al_cdr(al_cdr(F)), Acc)
                    );
                false -> xa_xao_unit_mod_exports(al_cdr(Forms), Acc)
            end
    end.

%% Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`).
xa_xao_collect_priv_rmap(Forms, Uid, Rmap) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> Rmap;
        false ->
            F = al_car(Forms),
            Fn = case ((is_list(F) andalso F =/= []) andalso
                al_truthy(xa_proper_list_p(F)) andalso
                is_atom(al_car(F)) andalso
                (xa_list_len(F) >= 4)) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            case (not (Fn =:= nil orelse Fn =:= [])) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "def-") orelse (Hn =:= "defun-local")) of
                        true ->
                            Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
                            Nm = string:lowercase(al_str(Fn)),
                            case al_truthy(al_nth(2, Sig)) of
                                true -> xa_xao_collect_priv_rmap(al_cdr(Forms), Uid, Rmap);
                                false ->
                                    Mangled = al_sym(("__xam_p" ++ (al_str(Uid) ++ ("_" ++ Nm)))),
                                    xa_xao_collect_priv_rmap(al_cdr(Forms), Uid, xa_avl_put(Nm, Mangled, Rmap))
                            end;
                        false -> xa_xao_collect_priv_rmap(al_cdr(Forms), Uid, Rmap)
                    end;
                false -> xa_xao_collect_priv_rmap(al_cdr(Forms), Uid, Rmap)
            end
    end.

%% CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling.
xa_xao_arw_list(Xs, Rmap, Lex, Kstk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_xao_arw_co(nil, Kstk);
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_xao_arw_ev(al_car(Xs), Rmap, Lex, al_cons([0, nil, al_cdr(Xs), Rmap, Lex], Kstk));
            false -> xa_xao_arw_ev(Xs, Rmap, Lex, Kstk)
        end
    end.

%% CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes.
xa_xao_arw_qq(Form, Depth, Rmap, Lex, Kstk) ->
    case al_null((is_list(Form) andalso Form =/= [])) of
        true -> xa_xao_arw_co(Form, Kstk);
        false ->
            Hd = al_car(Form),
            Tl = al_cdr(Form),
            case (is_atom(Hd) andalso
                ((string:lowercase(al_str(Hd)) =:= "unquote") orelse
                    (string:lowercase(al_str(Hd)) =:= "unquote-splicing")) andalso
                (is_list(Tl) andalso Tl =/= []) andalso
                al_null(al_cdr(Tl))) of
                true -> case (Depth =:= 0) of
                    true -> xa_xao_arw_ev(al_car(Tl), Rmap, Lex, al_cons([5, Hd], Kstk));
                    false -> xa_xao_arw_qq(al_car(Tl), (Depth - 1), Rmap, Lex, al_cons([5, Hd], Kstk))
                end;
                false -> case (is_atom(Hd) andalso
                    (string:lowercase(al_str(Hd)) =:= "quasiquote") andalso
                    (is_list(Tl) andalso Tl =/= []) andalso
                    al_null(al_cdr(Tl))) of
                    true -> xa_xao_arw_qq(al_car(Tl), (Depth + 1), Rmap, Lex, al_cons([5, Hd], Kstk));
                    false -> xa_xao_arw_qq(Hd, Depth, Rmap, Lex, al_cons([3, Tl, Depth, Rmap, Lex], Kstk))
                end
            end
    end.

%% CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing.
xa_xao_arw_let_step(Hd, Nd, Td, Body, Blex, IsSt, Olex, Rmap, Kstk) ->
    case (Td =:= nil orelse Td =:= []) of
        true -> xa_xao_arw_list(Body, Rmap, Blex, al_cons([1, [Hd, lists:reverse(Nd)]], Kstk));
        false ->
            B0 = al_car(Td),
            Nlex = case al_truthy(IsSt) of
                true -> Blex;
                false -> Olex
            end,
            case ((is_list(B0) andalso B0 =/= []) andalso
                al_pairp(al_cdr(B0)) andalso
                al_null(al_cdr(al_cdr(B0)))) of
                true -> xa_xao_arw_ev(
                    al_nth(1, B0),
                    Rmap,
                    Nlex,
                    al_cons([2, Hd, Nd, al_cdr(Td), Body, al_car(B0), xa_umac_bind_one_avl(al_car(B0), Blex), IsSt, Olex, Rmap], Kstk)
                );
                false -> case ((is_list(B0) andalso B0 =/= []) andalso al_null(al_cdr(B0))) of
                    true -> xa_xao_arw_let_step(
                        Hd,
                        al_cons(B0, Nd),
                        al_cdr(Td),
                        Body,
                        xa_umac_bind_one_avl(al_car(B0), Blex),
                        IsSt,
                        Olex,
                        Rmap,
                        Kstk
                    );
                    false -> case is_atom(B0) of
                        true -> xa_xao_arw_let_step(
                            Hd,
                            al_cons(B0, Nd),
                            al_cdr(Td),
                            Body,
                            xa_umac_bind_one_avl(B0, Blex),
                            IsSt,
                            Olex,
                            Rmap,
                            Kstk
                        );
                        false -> xa_xao_arw_list(Body, Rmap, Blex, al_cons([1, [Hd, xa_append_fast(lists:reverse(Nd), Td)]], Kstk))
                    end
                end
            end
    end.

%% CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched.
xa_xao_arw_case(Cls, Rmap, Lex, Kstk) ->
    case al_null((is_list(Cls) andalso Cls =/= [])) of
        true -> xa_xao_arw_co(Cls, Kstk);
        false ->
            Cl = al_car(Cls),
            case (is_list(Cl) andalso Cl =/= []) of
                true -> xa_xao_arw_list(al_cdr(Cl), Rmap, Lex, al_cons([6, nil, al_cdr(Cls), al_car(Cl), Rmap, Lex], Kstk));
                false -> xa_xao_arw_co(Cls, Kstk)
            end
    end.

%% CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables.
xa_xao_arw_match_cl(Cl, Done, Rest, Isrecv, Rmap, Lex, Kstk) ->
    case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_pairp(al_cdr(Cl)))) of
        true -> xa_xao_arw_co(Cl, al_cons([8, Done, Rest, Isrecv, Rmap, Lex], Kstk));
        false ->
            Pat = al_car(Cl),
            Crem = al_cdr(Cl),
            case (al_truthy(Isrecv) andalso
                (is_list(Pat) andalso Pat =/= []) andalso
                is_atom(al_car(Pat)) andalso
                (string:lowercase(al_str(al_car(Pat))) =:= ":after") andalso
                al_pairp(al_cdr(Pat))) of
                true ->
                    xa_xao_arw_ev(
                        al_nth(1, Pat),
                        Rmap,
                        Lex,
                        al_cons([9, Done, Rest, al_car(Pat), Crem, Isrecv, Rmap, Lex], Kstk)
                    );
                false ->
                    Nlex = xa_umac_clause_pat_lex_avl(Pat, Lex),
                    xa_xao_arw_list(Crem, Rmap, Nlex, al_cons([7, Done, Rest, Pat, Isrecv, Rmap, Lex], Kstk))
            end
    end.

%% CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies.
xa_xao_arw_ev(Expr, Rmap, Lex, Kstk) ->
    case is_atom(Expr) of
        true -> Sn = string:lowercase(al_str(Expr)),
        case al_null(xa_avl_get(Sn, Lex)) of
            true ->
                Hit = xa_avl_get(Sn, Rmap),
                xa_xao_arw_co(
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> Expr;
                        false -> al_cdr(Hit)
                    end,
                    Kstk
                );
            false -> xa_xao_arw_co(Expr, Kstk)
        end;
        false -> case al_null((is_list(Expr) andalso Expr =/= [])) of
            true -> xa_xao_arw_co(Expr, Kstk);
            false -> case al_null(is_atom(al_car(Expr))) of
                true -> xa_xao_arw_list(Expr, Rmap, Lex, Kstk);
                false -> Hd = al_car(Expr),
                Args = al_cdr(Expr),
                Hn = string:lowercase(al_str(al_car(Expr))),
                case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit")) of
                    true -> xa_xao_arw_co(Expr, Kstk);
                    false -> case ((Hn =:= "quasiquote") andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        al_null(al_cdr(Args))) of
                        true -> xa_xao_arw_qq(al_car(Args), 0, Rmap, Lex, al_cons([5, Hd], Kstk));
                        false -> case (((Hn =:= "let") orelse (Hn =:= "par-let") orelse (Hn =:= "let*")) andalso
                            (is_list(Args) andalso Args =/= [])) of
                            true -> case al_pairp(al_car(Args)) of
                                true -> xa_xao_arw_let_step(Hd, nil, al_car(Args), al_cdr(Args), Lex, (Hn =:= "let*"), Lex, Rmap, Kstk);
                                false -> xa_xao_arw_list(al_cdr(Args), Rmap, Lex, al_cons([1, [Hd, al_car(Args)]], Kstk))
                            end;
                            false -> case (((Hn =:= "bind") orelse (Hn =:= "mv-let")) andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_pairp(al_cdr(Args))) of
                                true -> Nlex = xa_umac_bind_ps_avl(al_car(Args), Lex),
                                xa_xao_arw_ev(
                                    al_nth(1, Args),
                                    Rmap,
                                    Lex,
                                    al_cons([10, Hd, al_car(Args), al_cdr(al_cdr(Args)), Rmap, Nlex], Kstk)
                                );
                                false -> case ((Hn =:= "lambda") andalso (is_list(Args) andalso Args =/= [])) of
                                    true -> Nlex_1 = xa_umac_bind_ps_avl(al_car(Args), Lex),
                                    xa_xao_arw_list(al_cdr(Args), Rmap, Nlex_1, al_cons([1, [Hd, al_car(Args)]], Kstk));
                                    false -> case ((Hn =:= "case") andalso (is_list(Args) andalso Args =/= [])) of
                                        true -> xa_xao_arw_ev(al_car(Args), Rmap, Lex, al_cons([11, Hd, al_cdr(Args), Rmap, Lex], Kstk));
                                        false -> case ((Hn =:= "match") andalso (is_list(Args) andalso Args =/= [])) of
                                            true -> xa_xao_arw_ev(al_car(Args), Rmap, Lex, al_cons([12, Hd, al_cdr(Args), Rmap, Lex], Kstk));
                                            false -> case (Hn =:= "recv-match") of
                                                true -> case (is_list(Args) andalso Args =/= []) of
                                                    true -> xa_xao_arw_match_cl(al_car(Args), nil, al_cdr(Args), true, Rmap, Lex, al_cons([1, [Hd]], Kstk));
                                                    false -> xa_xao_arw_co(Expr, Kstk)
                                                end;
                                                false -> Hit_1 = case al_null(xa_avl_get(Hn, Lex)) of
                                                    true -> xa_avl_get(Hn, Rmap);
                                                    false -> nil
                                                end,
                                                Nhd = case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                                                    true -> Hd;
                                                    false -> al_cdr(Hit_1)
                                                end,
                                                xa_xao_arw_list(Args, Rmap, Lex, al_cons([1, [Nhd]], Kstk))
                                            end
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

%% Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer.
xa_xao_arw_co(Val, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> Val;
        false ->
            Fr = al_car(Kstk),
            Rem = al_cdr(Kstk),
            K = al_car(Fr),
            case (K =:= 0) of
                true -> Nd = al_cons(Val, al_nth(1, Fr)),
                Td = al_nth(2, Fr),
                case (Td =:= nil orelse Td =:= []) of
                    true -> xa_xao_arw_co(lists:reverse(Nd), Rem);
                    false -> case (is_list(Td) andalso Td =/= []) of
                        true -> xa_xao_arw_ev(
                            al_car(Td),
                            al_nth(3, Fr),
                            al_nth(4, Fr),
                            al_cons([0, Nd, al_cdr(Td), al_nth(3, Fr), al_nth(4, Fr)], Rem)
                        );
                        false -> xa_xao_arw_ev(Td, al_nth(3, Fr), al_nth(4, Fr), al_cons([13, lists:reverse(Nd)], Rem))
                    end
                end;
                false -> case (K =:= 1) of
                    true -> xa_xao_arw_co(xa_append_fast(al_nth(1, Fr), Val), Rem);
                    false -> case (K =:= 2) of
                        true -> xa_xao_arw_let_step(
                            al_nth(1, Fr),
                            al_cons([al_nth(5, Fr), Val], al_nth(2, Fr)),
                            al_nth(3, Fr),
                            al_nth(4, Fr),
                            al_nth(6, Fr),
                            al_nth(7, Fr),
                            al_nth(8, Fr),
                            al_nth(9, Fr),
                            Rem
                        );
                        false -> case (K =:= 3) of
                            true -> xa_xao_arw_qq(al_nth(1, Fr), al_nth(2, Fr), al_nth(3, Fr), al_nth(4, Fr), al_cons([4, Val], Rem));
                            false -> case (K =:= 4) of
                                true -> xa_xao_arw_co(al_cons(al_nth(1, Fr), Val), Rem);
                                false -> case (K =:= 5) of
                                    true -> xa_xao_arw_co([al_nth(1, Fr), Val], Rem);
                                    false -> case (K =:= 6) of
                                        true -> Nd_1 = al_cons(al_cons(al_nth(3, Fr), Val), al_nth(1, Fr)),
                                        Td_1 = al_nth(2, Fr),
                                        case al_null((is_list(Td_1) andalso Td_1 =/= [])) of
                                            true -> xa_xao_arw_co(lists:reverse(Nd_1), Rem);
                                            false ->
                                                Cl = al_car(Td_1),
                                                case (is_list(Cl) andalso Cl =/= []) of
                                                    true ->
                                                        xa_xao_arw_list(
                                                            al_cdr(Cl),
                                                            al_nth(4, Fr),
                                                            al_nth(5, Fr),
                                                            al_cons([6, Nd_1, al_cdr(Td_1), al_car(Cl), al_nth(4, Fr), al_nth(5, Fr)], Rem)
                                                        );
                                                    false -> xa_xao_arw_co(xa_append_fast(lists:reverse(Nd_1), Td_1), Rem)
                                                end
                                        end;
                                        false -> case (K =:= 7) of
                                            true -> Nd_2 = al_cons(al_cons(al_nth(3, Fr), Val), al_nth(1, Fr)),
                                            Td_2 = al_nth(2, Fr),
                                            case al_null((is_list(Td_2) andalso Td_2 =/= [])) of
                                                true -> xa_xao_arw_co(lists:reverse(Nd_2), Rem);
                                                false ->
                                                    xa_xao_arw_match_cl(
                                                        al_car(Td_2),
                                                        Nd_2,
                                                        al_cdr(Td_2),
                                                        al_nth(4, Fr),
                                                        al_nth(5, Fr),
                                                        al_nth(6, Fr),
                                                        Rem
                                                    )
                                            end;
                                            false -> case (K =:= 8) of
                                                true -> Nd_3 = al_cons(Val, al_nth(1, Fr)),
                                                Td_3 = al_nth(2, Fr),
                                                case al_null((is_list(Td_3) andalso Td_3 =/= [])) of
                                                    true -> xa_xao_arw_co(lists:reverse(Nd_3), Rem);
                                                    false ->
                                                        xa_xao_arw_match_cl(
                                                            al_car(Td_3),
                                                            Nd_3,
                                                            al_cdr(Td_3),
                                                            al_nth(3, Fr),
                                                            al_nth(4, Fr),
                                                            al_nth(5, Fr),
                                                            Rem
                                                        )
                                                end;
                                                false -> case (K =:= 9) of
                                                    true -> xa_xao_arw_list(
                                                        al_nth(4, Fr),
                                                        al_nth(6, Fr),
                                                        al_nth(7, Fr),
                                                        al_cons([7, al_nth(1, Fr), al_nth(2, Fr), [al_nth(3, Fr), Val], al_nth(5, Fr), al_nth(6, Fr), al_nth(7, Fr)], Rem)
                                                    );
                                                    false -> case (K =:= 10) of
                                                        true -> xa_xao_arw_list(
                                                            al_nth(3, Fr),
                                                            al_nth(4, Fr),
                                                            al_nth(5, Fr),
                                                            al_cons([1, [al_nth(1, Fr), al_nth(2, Fr), Val]], Rem)
                                                        );
                                                        false -> case (K =:= 11) of
                                                            true -> xa_xao_arw_case(
                                                                al_nth(2, Fr),
                                                                al_nth(3, Fr),
                                                                al_nth(4, Fr),
                                                                al_cons([1, [al_nth(1, Fr), Val]], Rem)
                                                            );
                                                            false -> case (K =:= 12) of
                                                                true -> Cls = al_nth(2, Fr),
                                                                case (is_list(Cls) andalso Cls =/= []) of
                                                                    true ->
                                                                        xa_xao_arw_match_cl(
                                                                            al_car(Cls),
                                                                            nil,
                                                                            al_cdr(Cls),
                                                                            nil,
                                                                            al_nth(3, Fr),
                                                                            al_nth(4, Fr),
                                                                            al_cons([1, [al_nth(1, Fr), Val]], Rem)
                                                                        );
                                                                    false -> xa_xao_arw_co([al_nth(1, Fr), Val], Rem)
                                                                end;
                                                                false -> xa_xao_arw_co(xa_xao_append_dotted(al_nth(1, Fr), Val), Rem)
                                                            end
                                                        end
                                                    end
                                                end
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

%% Prepend a proper list prefix onto an arbitrary (possibly dotted) tail.
xa_xao_append_dotted(Xs, Tl) ->
    xa_xao_rev_dotted(lists:reverse(Xs), Tl).

%% Tail-recursive helper reversing a prefix onto a possibly improper tail.
xa_xao_rev_dotted(Rxs, Acc) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Acc;
        false -> xa_xao_rev_dotted(al_cdr(Rxs), al_cons(al_car(Rxs), Acc))
    end.

%% Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope.
xa_xao_arw_exprs(Exprs, Rmap, Lex, Acc) ->
    case (Exprs =:= nil orelse Exprs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_xao_arw_exprs(
                al_cdr(Exprs),
                Rmap,
                Lex,
                al_cons(xa_xao_arw_ev(al_car(Exprs), Rmap, Lex, nil), Acc)
            )
    end.

%% Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails.
xa_xao_arw_params_loop(Ps, Rmap, Lex, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true ->
            case (Ps =:= nil orelse Ps =:= []) of
                true -> lists:reverse(Acc);
                false -> xa_xao_append_dotted(lists:reverse(Acc), Ps)
            end;
        false ->
            P = al_car(Ps),
            case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                true ->
                    Np = [al_car(P), al_nth(1, P), xa_xao_arw_ev(al_nth(2, P), Rmap, Lex, nil)],
                    xa_xao_arw_params_loop(al_cdr(Ps), Rmap, Lex, al_cons(Np, Acc));
                false -> xa_xao_arw_params_loop(al_cdr(Ps), Rmap, Lex, al_cons(P, Acc))
            end
    end.

%% Alpha-rename a return-type refinement predicate (with `result` shadowed).
xa_xao_arw_ret(Rt, Rmap, Lex) ->
    case al_truthy(xa_umac_ret_ref_p(Rt)) of
        true -> [al_car(Rt), xa_xao_arw_ev(al_nth(1, Rt), Rmap, xa_avl_put("result", true, Lex), nil)];
        false -> Rt
    end.

%% Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body.
xa_xao_arw_def_form(F, Rmap) ->
    case (Rmap =:= nil orelse Rmap =:= []) of
        true -> F;
        false ->
            Hdr = al_nth(1, F),
            Fn = xa_def_hdr_name(Hdr),
            Nm = string:lowercase(al_str(Fn)),
            Hit = xa_avl_get(Nm, Rmap),
            OutHd = case (Hit =:= nil orelse Hit =:= []) of
                true -> al_car(F);
                false -> def
            end,
            OutHdr = case (Hit =:= nil orelse Hit =:= []) of
                true -> Hdr;
                false -> case (is_list(Hdr) andalso Hdr =/= []) of
                    true -> al_cons(al_cdr(Hit), al_cdr(Hdr));
                    false -> al_cdr(Hit)
                end
            end,
            Ps = al_nth(2, F),
            Lex = xa_umac_bind_ps_avl(Ps, nil),
            Nps = xa_xao_arw_params_loop(Ps, Rmap, Lex, nil),
            Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
            Nret = case al_truthy(al_car(Sig)) of
                true -> xa_xao_arw_ret(al_nth(1, Sig), Rmap, Lex);
                false -> nil
            end,
            Nbody = xa_xao_arw_exprs(al_nth(4, Sig), Rmap, Lex, nil),
            Withcap = case al_truthy(al_nth(2, Sig)) of
                true -> al_cons(al_nth(3, Sig), Nbody);
                false -> Nbody
            end,
            Nrest = case al_truthy(al_car(Sig)) of
                true -> ['->' | al_cons(Nret, Withcap)];
                false -> Withcap
            end,
            [OutHd | [OutHdr | al_cons(Nps, Nrest)]]
    end.

%% Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies.
xa_xao_arw_mac_form(Mf, Rmap) ->
    case (Rmap =:= nil orelse Rmap =:= []) of
        true -> Mf;
        false ->
            Ps = al_nth(2, Mf),
            Lex = xa_umac_bind_ps_avl(Ps, nil),
            Nbody = xa_xao_arw_exprs(al_cdr(al_cdr(al_cdr(Mf))), Rmap, Lex, nil),
            [defmacro | [al_nth(1, Mf) | al_cons(Ps, Nbody)]]
    end.

%% Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`).
xa_xao_mac_exported_p(Mf, ModExps) ->
    Mnm = string:lowercase(al_str(al_nth(1, Mf))),
    Sl = string_find(Mnm, "/", 0),
    case (Sl < 0) of
        true -> true;
        false -> (not al_null(xa_avl_get(Mnm, ModExps)))
    end.

%% Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units.
xa_xao_collect_pub_rmap(Forms, Uid, Rmap) ->
    case al_null((is_list(Forms) andalso Forms =/= [])) of
        true -> Rmap;
        false ->
            F = al_car(Forms),
            Fn = case ((is_list(F) andalso F =/= []) andalso
                al_truthy(xa_proper_list_p(F)) andalso
                is_atom(al_car(F)) andalso
                (xa_list_len(F) >= 4)) of
                true -> xa_def_hdr_name(al_nth(1, F));
                false -> nil
            end,
            case (not (Fn =:= nil orelse Fn =:= [])) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case ((Hn =:= "def") orelse (Hn =:= "defun")) of
                        true ->
                            Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
                            Nm = string:lowercase(al_str(Fn)),
                            case al_truthy(al_nth(2, Sig)) of
                                true -> xa_xao_collect_pub_rmap(al_cdr(Forms), Uid, Rmap);
                                false ->
                                    Mangled = al_sym(("__xam_p" ++ (al_str(Uid) ++ ("_" ++ Nm)))),
                                    xa_xao_collect_pub_rmap(al_cdr(Forms), Uid, xa_avl_put(Nm, Mangled, Rmap))
                            end;
                        false -> xa_xao_collect_pub_rmap(al_cdr(Forms), Uid, Rmap)
                    end;
                false -> xa_xao_collect_pub_rmap(al_cdr(Forms), Uid, Rmap)
            end
    end.

%% Copy entries for `ks` from one AVL map into another.
xa_xao_merge_avl_keys(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            K = al_car(Ks),
            Hit = xa_avl_get(K, Src),
            xa_xao_merge_avl_keys(
                al_cdr(Ks),
                Src,
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> Dst;
                    false -> xa_avl_put(K, al_cdr(Hit), Dst)
                end
            )
    end.

%% Overlay a unit's private mangling map on top of the shared public mangling map.
xa_xao_merge_avl(Over, Base) ->
    case (Over =:= nil orelse Over =:= []) of
        true -> Base;
        false -> xa_xao_merge_avl_keys(xa_avl_keys_stk([Over], nil), Over, Base)
    end.

%% Partition a unit's forms into module-private macros, exported macros, and non-macro forms.
xa_xao_split_unit_macs(Forms, ModExps, PrivMacs, ExpMacs, OtherForms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [lists:reverse(PrivMacs), lists:reverse(ExpMacs), lists:reverse(OtherForms)];
        false ->
            F = al_car(Forms),
            case (al_truthy(xa_umac_form_is_defmacro_p(F)) andalso
                al_truthy(xa_proper_list_p(F)) andalso
                (xa_list_len(F) >= 4) andalso
                is_atom(al_nth(1, F))) of
                true ->
                    case al_truthy(xa_xao_mac_exported_p(F, ModExps)) of
                        true -> xa_xao_split_unit_macs(al_cdr(Forms), ModExps, PrivMacs, al_cons(F, ExpMacs), OtherForms);
                        false -> xa_xao_split_unit_macs(al_cdr(Forms), ModExps, al_cons(F, PrivMacs), ExpMacs, OtherForms)
                    end;
                false -> xa_xao_split_unit_macs(al_cdr(Forms), ModExps, PrivMacs, ExpMacs, al_cons(F, OtherForms))
            end
    end.

%% Filter a form list down to `defmacro` forms whose names appear in `mset`.
xa_xao_pick_mset_macs(Forms, Mset, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case (al_truthy(xa_umac_form_is_defmacro_p(F)) andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_nth(1, F)) andalso
                (not al_null(xa_avl_get(string:lowercase(al_str(al_nth(1, F))), Mset)))) of
                true -> xa_xao_pick_mset_macs(al_cdr(Forms), Mset, al_cons(F, Acc));
                false -> xa_xao_pick_mset_macs(al_cdr(Forms), Mset, Acc)
            end
    end.

%% Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active.
% !caps: !jit
xa_xao_run_base_waves(Forms, BaseMset, StartId, PassNum, AllowPre, Left) ->
    ActMacs = xa_xao_pick_mset_macs(Forms, BaseMset, nil),
    case (ActMacs =:= nil orelse ActMacs =:= []) of
        true -> al_cons(true, Forms);
        false -> case (PassNum >= 16) of
            true -> al_cons(nil, "Macro expansion meta-pass limit exceeded (max 16)");
            false -> Col = xa_umac_collect_macros(ActMacs, nil, nil),
            AllMset = al_car(Col),
            Macs = al_cdr(Col),
            Hm = xa_umac_index_helpers_in(Forms, nil, nil, AllowPre),
            Sp = xa_umac_split_ready(Macs, AllMset, al_car(Hm), al_cdr(Hm), nil, nil, [nil], nil),
            Ready = al_nth(0, Sp),
            Helpers = al_nth(2, Sp),
            case (Ready =:= nil orelse Ready =:= []) of
                true -> al_cons(nil, "Macro dependency cycle: no defmacro can compile without expanding another active defmacro");
                false ->
                    _Xchk1 = xa_umac_chk_no_xam_in(Ready, AllowPre),
                    _Xchk2 = xa_umac_chk_no_xam_in(Helpers, AllowPre),
                    MacFns = xa_umac_compile_ready(Ready, 0, nil, nil, nil, nil),
                    Walker = xa_std_parse_lisp(xa_umac_walker_src()),
                    Bundle = xa_append_fast(Helpers, xa_append_fast(MacFns, Walker)),
                    Rset = xa_umac_ready_set(Ready, nil),
                    Part = xa_umac_partition(Forms, Rset, 0, nil, nil),
                    Smgs = xa_umac_mg_uniq_loop([Forms], nil, nil),
                    Bres = xa_umac_exec_batches(Bundle, al_cdr(Part), StartId, 0, nil, true, 512, Left, Rset, Smgs),
                    case al_null(al_car(Bres)) of
                        true -> Bres;
                        false ->
                            Bo = al_cdr(Bres),
                            Nforms = xa_umac_splice_skel(al_car(Part), al_nth(0, Bo), nil),
                            Nid = al_nth(1, Bo),
                            xa_xao_run_base_waves(Nforms, BaseMset, Nid, (PassNum + 1), AllowPre, al_nth(3, Bo))
                    end
            end
        end
    end.

%% Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units.
% !caps: !jit
xa_xao_expand_priv_mod_macs(Um, ModExps) ->
    Sp = xa_xao_split_unit_macs(Um, ModExps, nil, nil, nil),
    Pmacs = al_nth(0, Sp),
    Emacs = al_nth(1, Sp),
    Others = al_nth(2, Sp),
    case (Pmacs =:= nil orelse Pmacs =:= []) of
        true -> Um;
        false ->
            Pmset = al_car(xa_umac_collect_macros(Pmacs, nil, nil)),
            case al_null(case xa_umac_mentions_any(Emacs, Pmset) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_umac_mentions_any(Others, Pmset)
            end) of
                true -> Um;
                false ->
                    StartId = (xa_umac_max_mg_loop([Um], 0) + 1),
                    Comb = xa_append_fast(Pmacs, al_cons(['__xa_xao_unit_sep__'], xa_append_fast(Others, Emacs))),
                    Res = xa_xao_run_base_waves(Comb, Pmset, StartId, 0, nil, xa_umac_total_fuel()),
                    case al_null(al_car(Res)) of
                        true -> error(("Macro expansion error: " ++ al_cdr(Res)));
                        false ->
                            NewAfter = xa_xao_after_sep(al_cdr(Res)),
                            xa_append_fast(Pmacs, NewAfter)
                    end
            end
    end.

%% Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction.
xa_xao_index_unit_helpers(Forms, Uid, Rmap, Hmap, Tmap, PrivRaw, PubRaw) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Hmap, Tmap, al_cons(PrivRaw, PubRaw)];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                al_truthy(xa_proper_list_p(F)) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                        (xa_list_len(F) >= 4) andalso
                        (not al_null(xa_def_hdr_name(al_nth(1, F))))) of
                        true -> Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
                        case al_truthy(al_nth(2, Sig)) of
                            true -> xa_xao_index_unit_helpers(al_cdr(Forms), Uid, Rmap, Hmap, Tmap, PrivRaw, PubRaw);
                            false ->
                                OrigNm = string:lowercase(al_str(xa_def_hdr_name(al_nth(1, F)))),
                                IsPub = ((Hn =:= "def") orelse (Hn =:= "defun")),
                                IsModPriv = ((IsPub =:= nil orelse IsPub =:= []) andalso (string_find(OrigNm, "/", 0) >= 0)),
                                Nf = xa_xao_arw_def_form(F, Rmap),
                                Nfn = xa_def_hdr_name(al_nth(1, Nf)),
                                Nm = string:lowercase(al_str(Nfn)),
                                Entry = [Uid, OrigNm, al_nth(2, F), Nfn],
                                Pr1 = case (al_truthy(IsPub) orelse al_truthy(IsModPriv)) of
                                    true -> PrivRaw;
                                    false -> xa_avl_put((al_str(Uid) ++ (":" ++ OrigNm)), Entry, PrivRaw)
                                end,
                                Pu1 = case al_truthy(IsPub) of
                                    true -> xa_avl_put(OrigNm, Entry, PubRaw);
                                    false -> PubRaw
                                end,
                                xa_xao_index_unit_helpers(
                                    al_cdr(Forms),
                                    Uid,
                                    Rmap,
                                    xa_avl_put(Nm, al_cons(Uid, Nf), Hmap),
                                    Tmap,
                                    Pr1,
                                    Pu1
                                )
                        end;
                        false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct")) andalso
                            (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                            true -> Hinfo = xa_parse_type_hdr(al_nth(1, F), "Struct error"),
                            Sn = al_nth(0, Hinfo),
                            Tpset = xa_str_list_to_avl(al_nth(2, Hinfo), nil),
                            Fields = xa_mac_struct_fields_in_with(F, nil, Tpset),
                            Tagf = al_cons(Uid, F),
                            H1 = xa_avl_put(("make-" ++ Sn), Tagf, xa_avl_put((Sn ++ "-p"), Tagf, Hmap)),
                            H2 = xa_umac_add_struct_ops(Sn, Fields, Tagf, H1),
                            T1 = xa_avl_put(Sn, Tagf, Tmap),
                            xa_xao_index_unit_helpers(al_cdr(Forms), Uid, Rmap, H2, T1, PrivRaw, PubRaw);
                            false -> case ((Hn =:= "data") andalso
                                (xa_list_len(F) >= 3) andalso
                                (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                                true -> Hinfo_1 = xa_parse_type_hdr(al_nth(1, F), "Data error"),
                                Tn = al_nth(0, Hinfo_1),
                                Tagf_1 = al_cons(Uid, F),
                                H1_1 = xa_avl_put((Tn ++ "-p"), Tagf_1, Hmap),
                                H2_1 = xa_umac_add_data_ops(al_cdr(al_cdr(F)), Tagf_1, H1_1),
                                T1_1 = xa_avl_put(Tn, Tagf_1, Tmap),
                                xa_xao_index_unit_helpers(al_cdr(Forms), Uid, Rmap, H2_1, T1_1, PrivRaw, PubRaw);
                                false -> case ((Hn =:= "type") andalso
                                    (xa_list_len(F) =:= 3) andalso
                                    (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                                    true -> Hinfo_2 = xa_parse_type_hdr(al_nth(1, F), "Type error"),
                                    Tn_1 = al_nth(0, Hinfo_2),
                                    Tagf_2 = al_cons(Uid, F),
                                    T1_2 = xa_avl_put(Tn_1, Tagf_2, Tmap),
                                    xa_xao_index_unit_helpers(al_cdr(Forms), Uid, Rmap, Hmap, T1_2, PrivRaw, PubRaw);
                                    false -> xa_xao_index_unit_helpers(al_cdr(Forms), Uid, Rmap, Hmap, Tmap, PrivRaw, PubRaw)
                                end
                            end
                        end
                    end;
                false -> xa_xao_index_unit_helpers(al_cdr(Forms), Uid, Rmap, Hmap, Tmap, PrivRaw, PubRaw)
            end
    end.

%% Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed.
xa_xao_collect_unit_macs(Forms, Uid, ModExps, Rmap, Mset, MacsAcc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Mset, MacsAcc);
        false ->
            F = al_car(Forms),
            case al_truthy(xa_umac_form_is_defmacro_p(F)) of
                true ->
                    case (al_null(xa_proper_list_p(F)) orelse (xa_list_len(F) < 4) orelse al_null(is_atom(al_nth(1, F)))) of
                        true -> error("Malformed defmacro: expected (defmacro name (params...) body...)");
                        false ->
                            Mnm = string:lowercase(al_str(al_nth(1, F))),
                            Body = al_cdr(al_cdr(al_cdr(F))),
                            case al_truthy(xa_umac_reserved_p(Mnm)) of
                                true -> error(("Cannot define defmacro with reserved name: " ++ Mnm));
                                false -> case (not al_null(xa_avl_get(Mnm, Mset))) of
                                    true -> error(("Duplicate defmacro: " ++ Mnm));
                                    false -> case (al_pairp(al_cdr(Body)) andalso al_truthy(xa_umac_cap_spec_p(al_car(Body)))) of
                                        true -> error(("defmacro must be pure; capability annotations are not allowed on " ++ Mnm));
                                        false -> _Pchk = xa_umac_parse_params_loop(al_nth(2, F), nil, nil, Mnm),
                                        case al_truthy(xa_xao_mac_exported_p(F, ModExps)) of
                                            true ->
                                                Nf = xa_xao_arw_mac_form(F, Rmap),
                                                xa_xao_collect_unit_macs(
                                                    al_cdr(Forms),
                                                    Uid,
                                                    ModExps,
                                                    Rmap,
                                                    xa_avl_put(Mnm, true, Mset),
                                                    al_cons(al_cons(Uid, Nf), MacsAcc)
                                                );
                                            false -> xa_xao_collect_unit_macs(al_cdr(Forms), Uid, ModExps, Rmap, Mset, MacsAcc)
                                        end
                                    end
                                end
                            end
                    end;
                false -> xa_xao_collect_unit_macs(al_cdr(Forms), Uid, ModExps, Rmap, Mset, MacsAcc)
            end
    end.

%% Collect global type headers before the macro pass flattens any unit's modules.
xa_xao_prescan_types(Units, Acc) ->
    case (Units =:= nil orelse Units =:= []) of
        true -> Acc;
        false -> xa_xao_prescan_types(al_cdr(Units), xa_mod_prescan_types(al_car(Units), Acc))
    end.

%% Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps.
% !caps: !jit
xa_xao_pass1_units(Units, Uid, PubRmap, UinfoAcc, OuterTypes) ->
    case (Units =:= nil orelse Units =:= []) of
        true -> al_cons(PubRmap, lists:reverse(UinfoAcc));
        false ->
            U0 = xa_norm_vec_lits(al_car(Units)),
            _Chk1 = xa_check_no_internal_syms_only(U0),
            _Chk2 = xa_mod_chk_nested_modimp(U0),
            _Chk3 = xa_umac_chk_no_xam_pre_only(U0),
            Hasm = xa_mod_has_forms_p(U0),
            ModExps = case al_truthy(Hasm) of
                true -> xa_xao_unit_mod_exports(U0, nil);
                false -> nil
            end,
            Um0 = case al_truthy(Hasm) of
                true -> xa_mod_enforce_privs(xa_expand_modules_with_types(U0, OuterTypes));
                false -> U0
            end,
            Um = case al_truthy(Hasm) of
                true -> xa_xao_expand_priv_mod_macs(Um0, ModExps);
                false -> Um0
            end,
            PrivRmap = xa_xao_collect_priv_rmap(Um, Uid, nil),
            PubRmap1 = xa_xao_collect_pub_rmap(Um, Uid, PubRmap),
            xa_xao_pass1_units(
                al_cdr(Units),
                (Uid + 1),
                PubRmap1,
                al_cons([Uid, ModExps, Um, PrivRmap], UinfoAcc),
                OuterTypes
            )
    end.

%% Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros.
xa_xao_pass2_units(Uinfos, PubRmap, Mset, MacsAcc, Hmap, Tmap, RawPair, RmapsAcc) ->
    case (Uinfos =:= nil orelse Uinfos =:= []) of
        true -> [lists:reverse(MacsAcc), Hmap, Tmap, RawPair, RmapsAcc];
        false ->
            Ui = al_car(Uinfos),
            Uid = al_nth(0, Ui),
            ModExps = al_nth(1, Ui),
            Um = al_nth(2, Ui),
            PrivRmap = al_nth(3, Ui),
            Rmap = xa_xao_merge_avl(PrivRmap, PubRmap),
            Hr = xa_xao_index_unit_helpers(Um, Uid, Rmap, Hmap, Tmap, al_car(RawPair), al_cdr(RawPair)),
            Mr = xa_xao_collect_unit_macs(Um, Uid, ModExps, Rmap, Mset, MacsAcc),
            xa_xao_pass2_units(
                al_cdr(Uinfos),
                PubRmap,
                al_car(Mr),
                al_cdr(Mr),
                al_nth(0, Hr),
                al_nth(1, Hr),
                al_nth(2, Hr),
                xa_avl_put(al_str(Uid), Rmap, RmapsAcc)
            )
    end.

%% Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map.
xa_xao_index_mac_map(Tmacs, Acc) ->
    case (Tmacs =:= nil orelse Tmacs =:= []) of
        true -> Acc;
        false ->
            Mf = al_cdr(al_car(Tmacs)),
            Mnm = string:lowercase(al_str(al_nth(1, Mf))),
            xa_xao_index_mac_map(al_cdr(Tmacs), xa_avl_put(Mnm, Mf, Acc))
    end.

%% Linear membership test checking whether `target` occurs in a list of lowercase symbol strings.
% -spec xa_xao_sym_in_list_p(string(), xa_comp_str_list()) -> boolean().
xa_xao_sym_in_list_p(Target, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Target) of
            true -> true;
            false -> xa_xao_sym_in_list_p(Target, al_cdr(Xs))
        end
    end.

%% Filter symbols down to ADT constructors registered in the unit-tagged helper map.
xa_xao_filter_tagged_data_syms(Syms, Hmap, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Syms),
            Hit = xa_avl_get(Nm, Hmap),
            case ((not (Hit =:= nil orelse Hit =:= [])) andalso
                al_pairp(al_cdr(Hit)) andalso
                al_pairp(al_cdr(al_cdr(Hit))) andalso
                is_atom(al_car(al_cdr(al_cdr(Hit)))) andalso
                (string:lowercase(al_str(al_car(al_cdr(al_cdr(Hit))))) =:= "data")) of
                true -> xa_xao_filter_tagged_data_syms(al_cdr(Syms), Hmap, al_cons(al_cons(nil, Nm), Acc));
                false -> xa_xao_filter_tagged_data_syms(al_cdr(Syms), Hmap, Acc)
            end
    end.

%% Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`).
xa_xao_seed_mac_syms(Tmacs, Hmap, Tmap, Acc) ->
    case (Tmacs =:= nil orelse Tmacs =:= []) of
        true -> Acc;
        false ->
            Mf = al_cdr(al_car(Tmacs)),
            Body = al_cdr(al_cdr(al_cdr(Mf))),
            Mlex = xa_umac_bind_ps_avl(al_nth(2, Mf), nil),
            Bsyms = xa_umac_scan_eval_syms(xa_umac_push_lex_list(Body, Mlex, nil), nil),
            AllS = xa_umac_all_syms_loop([Body], nil),
            Acc0 = xa_umac_tag_val_syms(Bsyms, Acc),
            Acc1 = xa_xao_filter_tagged_data_syms(AllS, Hmap, Acc0),
            Acc1b = xa_umac_filter_type_syms(AllS, Tmap, Acc1),
            Acc2 = case al_truthy(xa_xao_sym_in_list_p("defmacro", AllS)) of
                true -> xa_umac_tag_val_syms(AllS, Acc1b);
                false -> Acc1b
            end,
            xa_xao_seed_mac_syms(al_cdr(Tmacs), Hmap, Tmap, Acc2)
    end.

%% Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form.
xa_xao_tagged_extra_syms(Hf, Hmap) ->
    Hhd = string:lowercase(al_str(al_car(Hf))),
    case ((Hhd =:= "struct") orelse (Hhd =:= "defstruct")) of
        true -> xa_umac_struct_field_type_syms(al_cdr(al_cdr(Hf)), nil);
        false -> case (Hhd =:= "data") of
            true -> xa_umac_data_var_type_syms(al_cdr(al_cdr(Hf)), nil);
            false -> case (Hhd =:= "type") of
                true -> xa_umac_tag_type_syms(xa_umac_all_syms_loop([al_nth(2, Hf)], nil), nil);
                false -> case ((Hhd =:= "def") orelse
                    (Hhd =:= "defun") orelse
                    (Hhd =:= "def-") orelse
                    (Hhd =:= "defun-local")) of
                    true -> Sig = xa_split_defun_sig(al_cdr(al_cdr(al_cdr(Hf)))),
                    Hlex = xa_umac_bind_ps_avl(al_nth(2, Hf), nil),
                    Ts1 = xa_umac_param_type_syms(al_nth(2, Hf), nil),
                    Ts2 = case al_truthy(al_car(Sig)) of
                        true -> xa_umac_ret_type_syms(al_nth(1, Sig), Ts1);
                        false -> Ts1
                    end,
                    Rstk0 = xa_umac_param_ref_evals(al_nth(2, Hf), Hlex, nil),
                    Rstk = case al_truthy(al_car(Sig)) of
                        true -> xa_umac_ret_ref_evals(al_nth(1, Sig), Hlex, Rstk0);
                        false -> Rstk0
                    end,
                    Rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(Rstk, nil), Ts2),
                    Hbody = al_nth(4, Sig),
                    xa_xao_filter_tagged_data_syms(xa_umac_all_syms_loop([Hbody], nil), Hmap, Rsyms);
                    false -> nil
                end
            end
        end
    end.

%% Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros.
xa_xao_reach_all(Todo, Hmap, Tmap, Mmap, Vseen, Tseen, Mseen, Facc) ->
    case (Todo =:= nil orelse Todo =:= []) of
        true -> lists:reverse(Facc);
        false ->
            It = al_car(Todo),
            IsTreq = al_car(It),
            Nm = al_cdr(It),
            Rem = al_cdr(Todo),
            case al_truthy(IsTreq) of
                true ->
                    Tvis = al_car(Tseen),
                    Temit = al_cdr(Tseen),
                    case (not al_null(xa_avl_get(Nm, Tvis))) of
                        true -> xa_xao_reach_all(Rem, Hmap, Tmap, Mmap, Vseen, Tseen, Mseen, Facc);
                        false ->
                            Hit = xa_avl_get(Nm, Tmap),
                            case (Hit =:= nil orelse Hit =:= []) of
                                true ->
                                    xa_xao_reach_all(
                                        Rem,
                                        Hmap,
                                        Tmap,
                                        Mmap,
                                        Vseen,
                                        al_cons(xa_avl_put(Nm, true, Tvis), Temit),
                                        Mseen,
                                        Facc
                                    );
                                false ->
                                    Tagf = al_cdr(Hit),
                                    Uid = al_car(Tagf),
                                    Hf = al_cdr(Tagf),
                                    Hnm0 = string:lowercase(al_str(case al_pairp(al_nth(1, Hf)) of
    true -> al_car(al_nth(1, Hf));
    false -> al_nth(1, Hf)
end)),
                                    Tkey = (al_str(Uid) ++ (":" ++ Hnm0)),
                                    Already = (not al_null(xa_avl_get(Tkey, Temit))),
                                    Tseen1 = al_cons(xa_avl_put(Nm, true, Tvis), xa_avl_put(Tkey, true, Temit)),
                                    Facc1 = case al_truthy(Already) of
                                        true -> Facc;
                                        false -> al_cons(Tagf, Facc)
                                    end,
                                    Hsyms = case al_truthy(Already) of
                                        true -> nil;
                                        false -> xa_xao_tagged_extra_syms(Hf, Hmap)
                                    end,
                                    xa_xao_reach_all(xa_rev_prepend(Hsyms, Rem), Hmap, Tmap, Mmap, Vseen, Tseen1, Mseen, Facc1)
                            end
                    end;
                false ->
                    Vvis = al_car(Vseen),
                    Vemit = al_cdr(Vseen),
                    case (not al_null(xa_avl_get(Nm, Vvis))) of
                        true -> xa_xao_reach_all(Rem, Hmap, Tmap, Mmap, Vseen, Tseen, Mseen, Facc);
                        false ->
                            Mhit = xa_avl_get(Nm, Mmap),
                            case ((not (Mhit =:= nil orelse Mhit =:= [])) andalso al_null(xa_avl_get(Nm, Mseen))) of
                                true ->
                                    Mf = al_cdr(Mhit),
                                    Msyms = xa_umac_tag_val_syms(xa_umac_all_syms_loop([al_cdr(al_cdr(al_cdr(Mf)))], nil), nil),
                                    xa_xao_reach_all(
                                        xa_rev_prepend(Msyms, Rem),
                                        Hmap,
                                        Tmap,
                                        Mmap,
                                        al_cons(xa_avl_put(Nm, true, Vvis), Vemit),
                                        Tseen,
                                        xa_avl_put(Nm, true, Mseen),
                                        Facc
                                    );
                                false ->
                                    Hit_1 = xa_avl_get(Nm, Hmap),
                                    case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                                        true ->
                                            xa_xao_reach_all(
                                                Rem,
                                                Hmap,
                                                Tmap,
                                                Mmap,
                                                al_cons(xa_avl_put(Nm, true, Vvis), Vemit),
                                                Tseen,
                                                Mseen,
                                                Facc
                                            );
                                        false ->
                                            Tagf_1 = al_cdr(Hit_1),
                                            Uid_1 = al_car(Tagf_1),
                                            Hf_1 = al_cdr(Tagf_1),
                                            Hhd = string:lowercase(al_str(al_car(Hf_1))),
                                            IsType = ((Hhd =:= "struct") orelse
                                                (Hhd =:= "defstruct") orelse
                                                (Hhd =:= "data") orelse
                                                (Hhd =:= "type")),
                                            Hnm0_1 = string:lowercase(al_str(case al_pairp(al_nth(1, Hf_1)) of
    true -> al_car(al_nth(1, Hf_1));
    false -> al_nth(1, Hf_1)
end)),
                                            Fkey = (al_str(Uid_1) ++ (":" ++ Hnm0_1)),
                                            case al_truthy(IsType) of
                                                true ->
                                                    Tvis_1 = al_car(Tseen),
                                                    Temit_1 = al_cdr(Tseen),
                                                    Already_1 = (not al_null(xa_avl_get(Fkey, Temit_1))),
                                                    Vseen1 = al_cons(xa_avl_put(Nm, true, Vvis), Vemit),
                                                    Tseen1_1 = al_cons(Tvis_1, xa_avl_put(Fkey, true, Temit_1)),
                                                    Facc1_1 = case al_truthy(Already_1) of
                                                        true -> Facc;
                                                        false -> al_cons(Tagf_1, Facc)
                                                    end,
                                                    Hsyms_1 = case al_truthy(Already_1) of
                                                        true -> nil;
                                                        false -> xa_xao_tagged_extra_syms(Hf_1, Hmap)
                                                    end,
                                                    xa_xao_reach_all(xa_rev_prepend(Hsyms_1, Rem), Hmap, Tmap, Mmap, Vseen1, Tseen1_1, Mseen, Facc1_1);
                                                false ->
                                                    Already_2 = (not al_null(xa_avl_get(Fkey, Vemit))),
                                                    Vseen1_1 = al_cons(xa_avl_put(Nm, true, Vvis), xa_avl_put(Fkey, true, Vemit)),
                                                    Facc1_2 = case al_truthy(Already_2) of
                                                        true -> Facc;
                                                        false -> al_cons(Tagf_1, Facc)
                                                    end,
                                                    IsDef = ((Hhd =:= "def") orelse
                                                        (Hhd =:= "defun") orelse
                                                        (Hhd =:= "def-") orelse
                                                        (Hhd =:= "defun-local")),
                                                    Hbody = case (al_truthy(IsDef) andalso (Already_2 =:= nil orelse Already_2 =:= [])) of
                                                        true -> al_nth(4, xa_split_defun_sig(al_cdr(al_cdr(al_cdr(Hf_1)))));
                                                        false -> nil
                                                    end,
                                                    Hlex = case (al_truthy(IsDef) andalso (Already_2 =:= nil orelse Already_2 =:= [])) of
                                                        true -> xa_umac_bind_ps_avl(al_nth(2, Hf_1), nil);
                                                        false -> nil
                                                    end,
                                                    Hsyms0 = case al_truthy(Already_2) of
                                                        true -> nil;
                                                        false -> xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(Hbody, Hlex, nil), nil), nil)
                                                    end,
                                                    Hsyms_2 = case al_truthy(Already_2) of
                                                        true -> nil;
                                                        false -> xa_rev_prepend(xa_xao_tagged_extra_syms(Hf_1, Hmap), Hsyms0)
                                                    end,
                                                    xa_xao_reach_all(xa_rev_prepend(Hsyms_2, Rem), Hmap, Tmap, Mmap, Vseen1_1, Tseen, Mseen, Facc1_2)
                                            end
                                    end
                            end
                    end
            end
    end.

%% Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units.
xa_xao_macgen_set(Tmacs, Acc) ->
    case (Tmacs =:= nil orelse Tmacs =:= []) of
        true -> Acc;
        false ->
            Mf = al_cdr(al_car(Tmacs)),
            Mnm = string:lowercase(al_str(al_nth(1, Mf))),
            AllS = xa_umac_all_syms_loop([al_cdr(al_cdr(al_cdr(Mf)))], nil),
            case al_truthy(xa_xao_sym_in_list_p("defmacro", AllS)) of
                true -> xa_xao_macgen_set(al_cdr(Tmacs), xa_avl_put(Mnm, true, Acc));
                false -> xa_xao_macgen_set(al_cdr(Tmacs), Acc)
            end
    end.

%% Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested.
xa_xao_pick_top_calls(Forms, Mgset, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (not al_null(xa_avl_get(string:lowercase(al_str(al_car(F))), Mgset)))) of
                true -> xa_xao_pick_top_calls(al_cdr(Forms), Mgset, al_cons(F, Acc));
                false -> xa_xao_pick_top_calls(al_cdr(Forms), Mgset, Acc)
            end
    end.

%% Strip leading unit-id tags from `(uid . form)` pairs.
xa_xao_strip_tags(Tforms, Acc) ->
    case (Tforms =:= nil orelse Tforms =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_xao_strip_tags(al_cdr(Tforms), al_cons(al_cdr(al_car(Tforms)), Acc))
    end.

%% Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit.
xa_xao_pick_gen_macs(Forms, Uid, ModExps, Rmap, Mset, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Mset, Acc);
        false ->
            F = al_car(Forms),
            case al_truthy(xa_umac_form_is_defmacro_p(F)) of
                true ->
                    case (al_null(xa_proper_list_p(F)) orelse (xa_list_len(F) < 4) orelse al_null(is_atom(al_nth(1, F)))) of
                        true -> error("Malformed defmacro: expected (defmacro name (params...) body...)");
                        false ->
                            Mnm = string:lowercase(al_str(al_nth(1, F))),
                            Body = al_cdr(al_cdr(al_cdr(F))),
                            case al_truthy(xa_umac_reserved_p(Mnm)) of
                                true -> error(("Cannot define defmacro with reserved name: " ++ Mnm));
                                false -> case (not al_null(xa_avl_get(Mnm, Mset))) of
                                    true -> error(("Duplicate defmacro: " ++ Mnm));
                                    false -> case (al_pairp(al_cdr(Body)) andalso al_truthy(xa_umac_cap_spec_p(al_car(Body)))) of
                                        true -> error(("defmacro must be pure; capability annotations are not allowed on " ++ Mnm));
                                        false -> _Pchk = xa_umac_parse_params_loop(al_nth(2, F), nil, nil, Mnm),
                                        case al_truthy(xa_xao_mac_exported_p(F, ModExps)) of
                                            true ->
                                                Nf = xa_xao_arw_mac_form(F, Rmap),
                                                xa_xao_pick_gen_macs(
                                                    al_cdr(Forms),
                                                    Uid,
                                                    ModExps,
                                                    Rmap,
                                                    xa_avl_put(Mnm, true, Mset),
                                                    al_cons(al_cons(Uid, Nf), Acc)
                                                );
                                            false -> xa_xao_pick_gen_macs(al_cdr(Forms), Uid, ModExps, Rmap, Mset, Acc)
                                        end
                                    end
                                end
                            end
                    end;
                false -> xa_xao_pick_gen_macs(al_cdr(Forms), Uid, ModExps, Rmap, Mset, Acc)
            end
    end.

%% Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s.
% !caps: !jit
xa_xao_harvest_macgen_units(Uinfos, Mgset, BaseForms, BaseMset, Rmaps, Mset, Acc) ->
    case (Uinfos =:= nil orelse Uinfos =:= []) of
        true -> Acc;
        false ->
            Ui = al_car(Uinfos),
            Uid = al_nth(0, Ui),
            ModExps = al_nth(1, Ui),
            Uforms = al_nth(2, Ui),
            Calls = xa_xao_pick_top_calls(Uforms, Mgset, nil),
            case (Calls =:= nil orelse Calls =:= []) of
                true -> xa_xao_harvest_macgen_units(al_cdr(Uinfos), Mgset, BaseForms, BaseMset, Rmaps, Mset, Acc);
                false ->
                    StartId = (xa_umac_max_mg_loop([BaseForms, Calls], 0) + 1),
                    Combined = xa_append_fast(BaseForms, al_cons(['__xa_xao_unit_sep__'], Calls)),
                    Res = xa_xao_run_base_waves(Combined, BaseMset, StartId, 0, true, xa_umac_total_fuel()),
                    case al_null(al_car(Res)) of
                        true -> error(("Macro expansion error: " ++ al_cdr(Res)));
                        false ->
                            Out = xa_xao_after_sep(al_cdr(Res)),
                            Rhit = xa_avl_get(al_str(Uid), Rmaps),
                            Urmap = case (Rhit =:= nil orelse Rhit =:= []) of
                                true -> nil;
                                false -> al_cdr(Rhit)
                            end,
                            Pk = xa_xao_pick_gen_macs(Out, Uid, ModExps, Urmap, Mset, Acc),
                            xa_xao_harvest_macgen_units(
                                al_cdr(Uinfos),
                                Mgset,
                                BaseForms,
                                BaseMset,
                                Rmaps,
                                al_car(Pk),
                                al_cdr(Pk)
                            )
                    end
            end
    end.

%% Strip type/refinement wrappers from a parameter list to build forwarding alias definitions.
xa_xao_param_names_only(Ps, Acc) ->
    case al_null((is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            xa_xao_param_names_only(
                al_cdr(Ps),
                al_cons(case (is_list(P) andalso P =/= []) of
                    true -> al_car(P);
                    false -> P
                end, Acc)
            )
    end.

%% Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros.
xa_xao_collect_mg_pub_syms(Syms, PubRaw, Seen, ExtraTodo, Aliases) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> [Seen, ExtraTodo, Aliases];
        false ->
            Nm = al_car(Syms),
            case (not al_null(xa_avl_get(Nm, Seen))) of
                true -> xa_xao_collect_mg_pub_syms(al_cdr(Syms), PubRaw, Seen, ExtraTodo, Aliases);
                false ->
                    Hit = xa_avl_get(Nm, PubRaw),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xa_xao_collect_mg_pub_syms(al_cdr(Syms), PubRaw, Seen, ExtraTodo, Aliases);
                        false ->
                            Info = al_cdr(Hit),
                            Huid = al_nth(0, Info),
                            Onm = al_nth(1, Info),
                            Ps = xa_xao_param_names_only(al_nth(2, Info), nil),
                            Msym = al_nth(3, Info),
                            Fdef = [def, al_sym(Onm), Ps, al_cons(Msym, Ps)],
                            Aitem = ['xao-pre-alias', Huid, Onm, Fdef],
                            xa_xao_collect_mg_pub_syms(
                                al_cdr(Syms),
                                PubRaw,
                                xa_avl_put(Nm, true, Seen),
                                al_cons(al_cons(nil, string:lowercase(al_str(Msym))), ExtraTodo),
                                al_cons(Aitem, Aliases)
                            )
                    end
            end
    end.

%% Collect public helper forwarding aliases across all macro-generating macros.
xa_xao_collect_mg_pub(Tmacs, Mgset, PubRaw, Seen, ExtraTodo, Aliases) ->
    case (Tmacs =:= nil orelse Tmacs =:= []) of
        true -> [Seen, ExtraTodo, Aliases];
        false ->
            Tm = al_car(Tmacs),
            Mf = al_cdr(Tm),
            Mnm = string:lowercase(al_str(al_nth(1, Mf))),
            case al_null(xa_avl_get(Mnm, Mgset)) of
                true -> xa_xao_collect_mg_pub(al_cdr(Tmacs), Mgset, PubRaw, Seen, ExtraTodo, Aliases);
                false ->
                    AllS = xa_umac_all_syms_loop([al_cdr(al_cdr(al_cdr(Mf)))], nil),
                    R = xa_xao_collect_mg_pub_syms(AllS, PubRaw, Seen, ExtraTodo, Aliases),
                    xa_xao_collect_mg_pub(al_cdr(Tmacs), Mgset, PubRaw, al_nth(0, R), al_nth(1, R), al_nth(2, R))
            end
    end.

%% Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros.
xa_xao_collect_mg_priv_syms(Syms, Muid, PrivRaw, PubRaw, Seen, PrivOwners, ExtraTodo, Aliases) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> [Seen, PrivOwners, ExtraTodo, Aliases];
        false ->
            Nm = al_car(Syms),
            Phit = xa_avl_get((al_str(Muid) ++ (":" ++ Nm)), PrivRaw),
            case ((Phit =:= nil orelse Phit =:= []) orelse (not al_null(xa_avl_get(Nm, PubRaw)))) of
                true ->
                    xa_xao_collect_mg_priv_syms(
                        al_cdr(Syms),
                        Muid,
                        PrivRaw,
                        PubRaw,
                        Seen,
                        PrivOwners,
                        ExtraTodo,
                        Aliases
                    );
                false ->
                    Info = al_cdr(Phit),
                    Huid = al_nth(0, Info),
                    Ohit = xa_avl_get(Nm, PrivOwners),
                    case ((not (Ohit =:= nil orelse Ohit =:= [])) andalso (not (al_cdr(Ohit) =:= Huid))) of
                        true -> error(("Ambiguous cross-unit private macro-generator helper: " ++ Nm));
                        false -> case (not al_null(xa_avl_get(Nm, Seen))) of
                            true -> xa_xao_collect_mg_priv_syms(
                                al_cdr(Syms),
                                Muid,
                                PrivRaw,
                                PubRaw,
                                Seen,
                                PrivOwners,
                                ExtraTodo,
                                Aliases
                            );
                            false -> Onm = al_nth(1, Info),
                            Ps = xa_xao_param_names_only(al_nth(2, Info), nil),
                            Msym = al_nth(3, Info),
                            Fdef = [def, al_sym(Onm), Ps, al_cons(Msym, Ps)],
                            Aitem = ['xao-pre-alias', Huid, Onm, Fdef],
                            xa_xao_collect_mg_priv_syms(
                                al_cdr(Syms),
                                Muid,
                                PrivRaw,
                                PubRaw,
                                xa_avl_put(Nm, true, Seen),
                                xa_avl_put(Nm, Huid, PrivOwners),
                                al_cons(al_cons(nil, string:lowercase(al_str(Msym))), ExtraTodo),
                                al_cons(Aitem, Aliases)
                            )
                        end
                    end
            end
    end.

%% Collect private helper forwarding aliases across all macro-generating macros.
xa_xao_collect_mg_priv(Tmacs, Mgset, PrivRaw, PubRaw, Seen, PrivOwners, ExtraTodo, Aliases) ->
    case (Tmacs =:= nil orelse Tmacs =:= []) of
        true -> al_cons(ExtraTodo, lists:reverse(Aliases));
        false ->
            Tm = al_car(Tmacs),
            Muid = al_car(Tm),
            Mf = al_cdr(Tm),
            Mnm = string:lowercase(al_str(al_nth(1, Mf))),
            case al_null(xa_avl_get(Mnm, Mgset)) of
                true -> xa_xao_collect_mg_priv(al_cdr(Tmacs), Mgset, PrivRaw, PubRaw, Seen, PrivOwners, ExtraTodo, Aliases);
                false ->
                    AllS = xa_umac_all_syms_loop([al_cdr(al_cdr(al_cdr(Mf)))], nil),
                    R = xa_xao_collect_mg_priv_syms(AllS, Muid, PrivRaw, PubRaw, Seen, PrivOwners, ExtraTodo, Aliases),
                    xa_xao_collect_mg_priv(
                        al_cdr(Tmacs),
                        Mgset,
                        PrivRaw,
                        PubRaw,
                        al_nth(0, R),
                        al_nth(1, R),
                        al_nth(2, R),
                        al_nth(3, R)
                    )
            end
    end.

%% Collect both public and private forwarding aliases needed by macro-generating macros.
xa_xao_collect_mg_aliases(Tmacs, Mgset, PrivRaw, PubRaw) ->
    Pr = xa_xao_collect_mg_pub(Tmacs, Mgset, PubRaw, nil, nil, nil),
    xa_xao_collect_mg_priv(
        Tmacs,
        Mgset,
        PrivRaw,
        PubRaw,
        al_nth(0, Pr),
        nil,
        al_nth(1, Pr),
        al_nth(2, Pr)
    ).

%% Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering.
xa_xao_wrap_pre_items(Tforms, Acc) ->
    case (Tforms =:= nil orelse Tforms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Tforms),
            xa_xao_wrap_pre_items(al_cdr(Tforms), al_cons(['xao-pre-item', al_car(It), al_cdr(It)], Acc))
    end.

%% Build an AVL set of lowercase macro names from unit-tagged macro records.
xa_xao_mac_names_set(Tmacs, Acc) ->
    case (Tmacs =:= nil orelse Tmacs =:= []) of
        true -> Acc;
        false ->
            Mnm = string:lowercase(al_str(al_nth(1, al_cdr(al_car(Tmacs))))),
            xa_xao_mac_names_set(al_cdr(Tmacs), xa_avl_put(Mnm, true, Acc))
    end.

%% Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol.
xa_xao_mangled_orig_name(S) ->
    Low = string:lowercase(S),
    N = al_len(Low),
    case al_truthy(xa_umac_xam_pre_p(Low)) of
        true ->
            Us = string_find(Low, "_", 7),
            case ((Us > 7) andalso ((Us + 1) < N)) of
                true -> al_sub(Low, (Us + 1), N);
                false -> nil
            end;
        false -> nil
    end.

%% Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units.
xa_xao_collect_pub_aliases(Helpers, PubRaw, Seen, Acc) ->
    case (Helpers =:= nil orelse Helpers =:= []) of
        true -> al_cons(Seen, lists:reverse(Acc));
        false ->
            It = al_car(Helpers),
            Hf = al_cdr(It),
            case al_truthy(xa_xao_is_mangled_helper_p(Hf)) of
                true ->
                    Onm = xa_xao_mangled_orig_name(al_str(xa_def_hdr_name(al_nth(1, Hf)))),
                    case ((Onm =:= nil orelse Onm =:= []) orelse (not al_null(xa_avl_get(Onm, Seen)))) of
                        true -> xa_xao_collect_pub_aliases(al_cdr(Helpers), PubRaw, Seen, Acc);
                        false ->
                            Hit = xa_avl_get(Onm, PubRaw),
                            case ((Hit =:= nil orelse Hit =:= []) orelse (not (al_nth(0, al_cdr(Hit)) =:= al_car(It)))) of
                                true -> xa_xao_collect_pub_aliases(al_cdr(Helpers), PubRaw, Seen, Acc);
                                false ->
                                    Info = al_cdr(Hit),
                                    Huid = al_nth(0, Info),
                                    Ps = xa_xao_param_names_only(al_nth(2, Info), nil),
                                    Msym = al_nth(3, Info),
                                    Fdef = [def, al_sym(Onm), Ps, al_cons(Msym, Ps)],
                                    Aitem = ['xao-pre-alias', Huid, Onm, Fdef],
                                    xa_xao_collect_pub_aliases(
                                        al_cdr(Helpers),
                                        PubRaw,
                                        xa_avl_put(Onm, true, Seen),
                                        al_cons(Aitem, Acc)
                                    )
                            end
                    end;
                false -> xa_xao_collect_pub_aliases(al_cdr(Helpers), PubRaw, Seen, Acc)
            end
    end.

%% Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object.
xa_xao_pre_type_entries(Keys, Types, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Key = al_car(Keys),
            xa_xao_pre_type_entries(al_cdr(Keys), Types, al_cons([Key, al_cdr(xa_avl_get(Key, Types))], Acc))
    end.

%% Include the header lookup in the prelude so its consumer uses the same struct field syntax as prelude extraction.
% !caps: !jit
xa_xao_macro_prelude(Units) ->
    OuterTypes = xa_xao_prescan_types(Units, nil),
    Items = xa_xao_macro_prelude_with_types(Units, OuterTypes),
    case (al_truthy(Items) andalso al_truthy(OuterTypes)) of
        true -> al_cons(['xao-pre-types', xa_xao_pre_type_entries(xa_avl_keys_stk([OuterTypes], nil), OuterTypes, nil)], Items);
        false -> Items
    end.

%% Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds.
% !caps: !jit
xa_xao_macro_prelude_with_types(Units, OuterTypes) ->
    P1 = xa_xao_pass1_units(Units, 0, nil, nil, OuterTypes),
    PubRmap = al_car(P1),
    Uinfos = al_cdr(P1),
    P2 = xa_xao_pass2_units(Uinfos, PubRmap, nil, nil, nil, nil, [nil], nil),
    Tmacs0 = al_nth(0, P2),
    Hmap = al_nth(1, P2),
    Tmap = al_nth(2, P2),
    RawPair = al_nth(3, P2),
    PrivRaw = al_car(RawPair),
    PubRaw = al_cdr(RawPair),
    Rmaps = al_nth(4, P2),
    case (Tmacs0 =:= nil orelse Tmacs0 =:= []) of
        true -> nil;
        false ->
            Mmap0 = xa_xao_index_mac_map(Tmacs0, nil),
            Todo0 = xa_xao_seed_mac_syms(Tmacs0, Hmap, Tmap, nil),
            Helpers0 = xa_xao_reach_all(Todo0, Hmap, Tmap, Mmap0, [nil], [nil], nil, nil),
            Mgset = xa_xao_macgen_set(Tmacs0, nil),
            case (Mgset =:= nil orelse Mgset =:= []) of
                true ->
                    Pal = xa_xao_collect_pub_aliases(Helpers0, PubRaw, nil, nil),
                    Items = xa_xao_wrap_pre_items(xa_append_fast(Helpers0, Tmacs0), nil),
                    xa_append_fast(Items, al_cdr(Pal));
                false ->
                    Alr = xa_xao_collect_mg_aliases(Tmacs0, Mgset, PrivRaw, PubRaw),
                    AlTodo = al_car(Alr),
                    MgAliases = al_cdr(Alr),
                    BaseForms = xa_append_fast(xa_xao_strip_tags(Helpers0, nil), xa_xao_strip_tags(Tmacs0, nil)),
                    Mset0 = xa_xao_mac_names_set(Tmacs0, nil),
                    ExtraTmacs = xa_xao_harvest_macgen_units(Uinfos, Mgset, BaseForms, Mset0, Rmaps, Mset0, nil),
                    Tmacs1 = case (ExtraTmacs =:= nil orelse ExtraTmacs =:= []) of
                        true -> Tmacs0;
                        false -> xa_append_fast(Tmacs0, lists:reverse(ExtraTmacs))
                    end,
                    Mmap1 = xa_xao_index_mac_map(Tmacs1, nil),
                    Todo1 = xa_rev_prepend(AlTodo, xa_xao_seed_mac_syms(Tmacs1, Hmap, Tmap, nil)),
                    Helpers1 = xa_xao_reach_all(Todo1, Hmap, Tmap, Mmap1, [nil], [nil], nil, nil),
                    MgSeen = xa_xao_alias_names_set(MgAliases, nil),
                    Pal_1 = xa_xao_collect_pub_aliases(Helpers1, PubRaw, MgSeen, nil),
                    Items_1 = xa_xao_wrap_pre_items(xa_append_fast(Helpers1, Tmacs1), nil),
                    xa_append_fast(Items_1, xa_append_fast(MgAliases, al_cdr(Pal_1)))
            end
    end.

%% Validate that every entry in `srcs` is a string and count the list length before parallel parsing.
xa_xao_check_unit_srcs(Srcs, N) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> N;
        false -> case al_null((is_list(Srcs) andalso Srcs =/= [])) of
            true -> error("Malformed XAO unit source entry");
            false -> case al_null(is_list(al_car(Srcs))) of
                true -> error("Malformed XAO unit source entry");
                false -> xa_xao_check_unit_srcs(al_cdr(Srcs), al_wrap((N + 1)))
            end
        end
    end.

%% Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200.
xa_xao_parse_unit_worker(S) ->
    Parsed = xa_std_parse_lisp(S),
    case al_truthy(xa_ast_exceeds_depth_p(Parsed, 200)) of
        true -> '__xa_deep_unit';
        false -> Parsed
    end.

%% Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread.
xa_xao_vec_to_list_rev(V, Srcv, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            It = al_at(V, I),
            Val = case (It =:= '__xa_deep_unit') of
                true -> xa_std_parse_lisp(al_at(Srcv, I));
                false -> It
            end,
            xa_xao_vec_to_list_rev(V, Srcv, al_wrap((I - 1)), al_cons(Val, Acc))
    end.

%% Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units.
xa_xao_parse_unit_srcs(Srcs, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) andalso (is_list(Srcs) andalso Srcs =/= [])) of
        true ->
            N = xa_xao_check_unit_srcs(Srcs, 0),
            case (N >= 4) of
                true ->
                    Srcv = xa_air_list_to_vec(Srcs),
                    Pv = pmap_vec(fun xa_xao_parse_unit_worker/1, Srcv),
                    xa_xao_vec_to_list_rev(Pv, Srcv, al_wrap((al_len(Pv) - 1)), nil);
                false -> xa_xao_parse_unit_srcs_seq(Srcs, nil)
            end;
        false -> xa_xao_parse_unit_srcs_seq(Srcs, Acc)
    end.

%% Sequential fallback parsing unit source strings into S-expression lists.
xa_xao_parse_unit_srcs_seq(Srcs, Acc) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null((is_list(Srcs) andalso Srcs =/= [])) of
            true -> error("Malformed XAO unit source entry");
            false -> S = al_car(Srcs),
            case al_null(is_list(S)) of
                true -> error("Malformed XAO unit source entry");
                false -> xa_xao_parse_unit_srcs_seq(al_cdr(Srcs), al_cons(xa_std_parse_lisp(S), Acc))
            end
        end
    end.

%% Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings.
% !caps: !jit
xa_xao_macro_prelude_srcs(UnitSrcs) ->
    xa_xao_macro_prelude(xa_xao_parse_unit_srcs(UnitSrcs, nil)).

%% Build an AVL set of original function names covered by a list of `xao-pre-alias` items.
xa_xao_alias_names_set(Aliases, Acc) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> Acc;
        false -> xa_xao_alias_names_set(al_cdr(Aliases), xa_avl_put(al_nth(2, al_car(Aliases)), true, Acc))
    end.

%% Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`.
xa_xao_after_sep(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> error("Internal error: XAO macro unit separator missing");
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (string:lowercase(al_str(al_car(F))) =:= "__xa_xao_unit_sep__")) of
                true -> al_cdr(Forms);
                false -> xa_xao_after_sep(al_cdr(Forms))
            end
    end.

%% Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases.
xa_xao_unit_fn_names(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                al_truthy(xa_proper_list_p(F)) andalso
                is_atom(al_car(F)) andalso
                al_pairp(al_cdr(F))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                        (not al_null(xa_def_hdr_name(al_nth(1, F))))) of
                        true -> xa_xao_unit_fn_names(
                            al_cdr(Forms),
                            xa_avl_put(string:lowercase(al_str(xa_def_hdr_name(al_nth(1, F)))), true, Acc)
                        );
                        false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct")) andalso
                            (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                            true -> Hinfo = xa_parse_type_hdr(al_nth(1, F), "Struct error"),
                            Sn = al_nth(0, Hinfo),
                            Tpset = xa_str_list_to_avl(al_nth(2, Hinfo), nil),
                            Fields = xa_mac_struct_fields_in_with(F, nil, Tpset),
                            _Th1 = xa_avl_put(("make-" ++ Sn), true, xa_avl_put((Sn ++ "-p"), true, Acc)),
                            _Th2 = xa_umac_add_struct_ops(Sn, Fields, true, _Th1),
                            xa_xao_unit_fn_names(al_cdr(Forms), _Th2);
                            false -> case ((Hn =:= "data") andalso
                                (xa_list_len(F) >= 3) andalso
                                (is_atom(al_nth(1, F)) orelse (al_pairp(al_nth(1, F)) andalso is_atom(al_car(al_nth(1, F)))))) of
                                true -> Hinfo_1 = xa_parse_type_hdr(al_nth(1, F), "Data error"),
                                Tn = al_nth(0, Hinfo_1),
                                _Th1_1 = Acc,
                                _Th2_1 = xa_avl_put((Tn ++ "-p"), true, _Th1_1),
                                _Th3 = xa_umac_add_data_ops(al_cdr(al_cdr(F)), true, _Th2_1),
                                xa_xao_unit_fn_names(al_cdr(Forms), _Th3);
                                false -> xa_xao_unit_fn_names(al_cdr(Forms), Acc)
                            end
                        end
                    end;
                false -> xa_xao_unit_fn_names(al_cdr(Forms), Acc)
            end
    end.

%% Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition.
xa_xao_is_mangled_helper_p(F) ->
    Fn = case ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        al_pairp(al_cdr(F)) andalso
        (string:lowercase(al_str(al_car(F))) =:= "def")) of
        true -> xa_def_hdr_name(al_nth(1, F));
        false -> nil
    end,
    case (not (Fn =:= nil orelse Fn =:= [])) of
        true ->
            xa_umac_xam_pre_p(al_str(Fn));
        false -> nil
    end.

%% Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases.
xa_xao_extract_other_prelude(Pitems, UidStr, UfnNames, Acc) ->
    case (Pitems =:= nil orelse Pitems =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Pitems),
            case ((is_list(It) andalso It =/= []) andalso
                al_truthy(xa_proper_list_p(It)) andalso
                is_atom(al_car(It))) of
                true ->
                    Tag = string:lowercase(al_str(al_car(It))),
                    case ((Tag =:= "xao-pre-item") andalso (xa_list_len(It) =:= 3)) of
                        true -> Form = al_nth(2, It),
                        case ((al_str(al_nth(1, It)) =:= UidStr) andalso al_null(xa_xao_is_mangled_helper_p(Form))) of
                            true -> xa_xao_extract_other_prelude(al_cdr(Pitems), UidStr, UfnNames, Acc);
                            false -> xa_xao_extract_other_prelude(al_cdr(Pitems), UidStr, UfnNames, al_cons(Form, Acc))
                        end;
                        false -> case ((Tag =:= "xao-pre-alias") andalso (xa_list_len(It) =:= 4)) of
                            true -> case ((al_str(al_nth(1, It)) =:= UidStr) orelse
                                (not al_null(xa_avl_get(string:lowercase(al_str(al_nth(2, It))), UfnNames)))) of
                                true -> xa_xao_extract_other_prelude(al_cdr(Pitems), UidStr, UfnNames, Acc);
                                false -> xa_xao_extract_other_prelude(al_cdr(Pitems), UidStr, UfnNames, al_cons(al_nth(3, It), Acc))
                            end;
                            false -> error("Malformed XAO macro prelude item")
                        end
                    end;
                false -> error("Malformed XAO macro prelude item")
            end
    end.

%% Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation.
xa_xao_read_pre_types(Entries, Acc) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Acc;
        false -> case (not (is_list(Entries) andalso Entries =/= [])) of
            true -> error("Malformed XAO macro prelude type headers");
            false -> E = al_car(Entries),
            case ((is_list(E) andalso E =/= []) andalso
                is_list(al_car(E)) andalso
                al_pairp(al_cdr(E)) andalso
                al_null(al_cdr(al_cdr(E))) andalso
                is_number(al_nth(1, E)) andalso
                al_truthy(xa_fixnum_fits(al_nth(1, E))) andalso
                (al_nth(1, E) >= 0)) of
                true -> xa_xao_read_pre_types(al_cdr(Entries), xa_avl_put(string:lowercase(al_car(E)), al_nth(1, E), Acc));
                false -> error("Malformed XAO macro prelude type header")
            end
        end
    end.

%% Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers.
% !caps: !jit
xa_xao_expand_unit(UnitForms, PreludeItems, UnitIdxStr) ->
    Uforms = xa_norm_vec_lits(UnitForms),
    Prelude = xa_norm_vec_lits(PreludeItems),
    _Chk1 = xa_check_no_internal_syms_only(Uforms),
    _Chk2 = xa_check_no_internal_syms_only(Prelude),
    HasTypes = ((is_list(Prelude) andalso Prelude =/= []) andalso
        al_pairp(al_car(Prelude)) andalso
        (al_car(al_car(Prelude)) =:= 'xao-pre-types')),
    _Thdr = case (al_truthy(HasTypes) andalso
        (not (al_pairp(al_cdr(al_car(Prelude))) andalso al_null(al_cdr(al_cdr(al_car(Prelude))))))) of
        true -> error("Malformed XAO macro prelude type headers");
        false -> true
    end,
    OuterTypes = case al_truthy(HasTypes) of
        true -> xa_xao_read_pre_types(al_nth(1, al_car(Prelude)), nil);
        false -> nil
    end,
    Pitems = case al_truthy(HasTypes) of
        true -> al_cdr(Prelude);
        false -> Prelude
    end,
    _Chk3 = xa_umac_chk_no_xam_pre_only(Uforms),
    _Chk3b = xa_umac_chk_no_xam_defs(Uforms),
    _Chk3p = xa_umac_chk_no_xam_in(Pitems, true),
    _Nchk = xa_mod_chk_nested_modimp(Uforms),
    Hasm = xa_mod_has_forms_p(Uforms),
    Umforms = case al_truthy(Hasm) of
        true -> xa_expand_modules_with_types(Uforms, OuterTypes);
        false -> Uforms
    end,
    Umchk = case al_truthy(Hasm) of
        true -> xa_mod_enforce_privs(Umforms);
        false -> Umforms
    end,
    UfnNames = xa_xao_unit_fn_names(Umchk, nil),
    OtherP = xa_xao_extract_other_prelude(Pitems, UnitIdxStr, UfnNames, nil),
    Pcol = xa_umac_collect_macros(OtherP, nil, nil),
    Pmset = al_car(Pcol),
    case (al_null(xa_umac_has_defmacro_p(Uforms)) andalso
        (Hasm =:= nil orelse Hasm =:= []) andalso
        al_null(xa_umac_mentions_any(Uforms, Pmset))) of
        true -> Uforms;
        false ->
            _Clash0 = xa_umac_chk_fn_macro_clash(Umforms, xa_umac_top_macro_names(Umforms, nil)),
            StartId = (xa_umac_max_mg_loop([OtherP, Umforms], 0) + 1),
            Combined = xa_append_fast(OtherP, al_cons(['__xa_xao_unit_sep__'], Umforms)),
            Res = xa_umac_run_pass_h(Combined, StartId, 0, true, nil, xa_umac_total_fuel()),
            case al_null(al_car(Res)) of
                true -> error(("Macro expansion error: " ++ al_cdr(Res)));
                false ->
                    Uout0 = xa_xao_after_sep(al_car(al_cdr(Res))),
                    Hset = al_cdr(al_cdr(Res)),
                    Uout1 = case al_truthy(Hasm) of
                        true -> xa_mod_enforce_privs(xa_mh_strip(Uout0));
                        false -> Uout0
                    end,
                    _Chk4 = xa_check_no_internal_ops(Uout1),
                    xa_umac_prune_dead_helpers(Uout1, Hset)
            end
    end.

%% Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string.
xa_air_drv_join_errs(Errs, Acc) ->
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
            xa_air_drv_join_errs(al_cdr(Errs), Nxt);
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

%% Convert a legacy compiler type code (`1` -> `i64`, primitive string -> symbol; skip struct/adt/bool/pvec/future/tup/opt) for AIR def reconstruction.
xa_air_type_code_to_sym(Tc) ->
    case ((Tc =:= nil orelse Tc =:= []) orelse
        (Tc =:= 0) orelse
        (Tc =:= "bool") orelse
        (Tc =:= "pvec") orelse
        (Tc =:= "future")) of
        true -> nil;
        false -> case (Tc =:= 1) of
            true -> i64;
            false -> case is_list(Tc) of
                true -> case (((al_len(Tc) >= 7) andalso (al_sub(Tc, 0, 7) =:= "struct:")) orelse
                    ((al_len(Tc) >= 4) andalso (al_sub(Tc, 0, 4) =:= "adt:")) orelse
                    ((al_len(Tc) >= 5) andalso (al_sub(Tc, 0, 4) =:= "tup:")) orelse
                    ((al_len(Tc) >= 5) andalso (al_sub(Tc, 0, 4) =:= "opt:"))) of
                    true -> nil;
                    false -> al_sym(Tc)
                end;
                false -> nil
            end
        end
    end.

%% Linear membership test for a string in a capability list.
xa_air_in_str_list_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (S =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_in_str_list_p(S, al_cdr(Xs))
        end
    end.

%% Synthesize an explicit S-expression runtime type-check predicate for a struct, ADT, or `pvec` annotation lowered to AIR.
xa_air_struct_guard_expr(VarSym, Pt, Cmod) ->
    xa_air_l_cmod_struct_guard_expr(VarSym, Pt, Cmod).

%% Wrap a multi-expression function body list in `(progn ...)` (or return its single expression / `nil`).
xa_air_body_expr(Body) ->
    xa_air_l_cmod_body_expr(Body).

%% Wrap a function body with an explicit runtime struct/ADT return-type check when lowering to AIR.
xa_air_wrap_ret_guard(Body, Rtype, Cmod) ->
    xa_air_l_cmod_wrap_ret_guard(Body, Rtype, Cmod).

%% Pair and reverse parameter names with their declared types for nested guard wrapping.
xa_air_rev_param_types(Params, Ptypes, Pacc, Tacc) ->
    xa_air_l_cmod_rev_param_types(Params, Ptypes, Pacc, Tacc).

%% Wrap a function body in nested `(if guard ... (__xa_b_error ...))` checks for struct/ADT parameter annotations in AIR.
xa_air_wrap_param_guards_rev(Rparams, Rptypes, Body, Cmod) ->
    xa_air_l_cmod_wrap_param_guards_rev(Rparams, Rptypes, Body, Cmod).

%% Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`.
xa_air_pick_top_fn(Funs, Idx) ->
    Cand = case (Idx =:= 0) of
        true -> "__air_top_init";
        false -> ("__air_top_init_" ++ al_str(Idx))
    end,
    case al_null(xa_sb_get(Cand, Funs)) of
        true -> Cand;
        false -> xa_air_pick_top_fn(Funs, al_wrap((Idx + 1)))
    end.

%% Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
%% and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
xa_air_pick_top_fn_pfx(Funs, ExtMap, Pfx, Idx) ->
    Cand = case (Idx =:= 0) of
        true -> Pfx;
        false -> (Pfx ++ ("_" ++ al_str(Idx)))
    end,
    case (al_null(xa_sb_get(Cand, Funs)) andalso
        ((ExtMap =:= nil orelse ExtMap =:= []) orelse al_null(xa_sb_get(Cand, ExtMap)))) of
        true -> Cand;
        false -> xa_air_pick_top_fn_pfx(Funs, ExtMap, Pfx, al_wrap((Idx + 1)))
    end.

%% Reattach non-struct/non-ADT type annotations onto parameter names for AIR frontend reconstruction.
xa_air_rebuild_params(Params, Ptypes, Allowbig, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Params),
            Pt = case (is_list(Ptypes) andalso Ptypes =/= []) of
                true -> al_car(Ptypes);
                false -> 0
            end,
            Tsym = case (al_truthy(Allowbig) andalso (Pt =:= 1)) of
                true -> nil;
                false -> xa_air_type_code_to_sym(Pt)
            end,
            Item = case (Tsym =:= nil orelse Tsym =:= []) of
                true -> P;
                false -> [P, Tsym]
            end,
            Npt = case (is_list(Ptypes) andalso Ptypes =/= []) of
                true -> al_cdr(Ptypes);
                false -> nil
            end,
            xa_air_rebuild_params(al_cdr(Params), Npt, Allowbig, al_cons(Item, Acc))
    end.

%% Format a list of capability names as `!cap` or `(!cap ...)` syntax for AIR def reconstruction.
xa_air_caps_to_form(Dcaps, Acc) ->
    case (Dcaps =:= nil orelse Dcaps =:= []) of
        true ->
            Cs = lists:reverse(Acc),
            case al_null(al_cdr(Cs)) of
                true -> al_car(Cs);
                false -> Cs
            end;
        false -> xa_air_caps_to_form(al_cdr(Dcaps), al_cons(al_sym(("!" ++ al_car(Dcaps))), Acc))
    end.

%% Check whether any parameter type in `ptypes` needs a reconstructed struct, ADT, or `pvec` runtime guard.
xa_air_has_struct_param_p(Ptypes, Cmod) ->
    case (Ptypes =:= nil orelse Ptypes =:= []) of
        true -> nil;
        false ->
            Pt = al_car(Ptypes),
            case (is_list(Pt) andalso (not al_null(xa_air_struct_guard_expr(p, Pt, Cmod)))) of
                true -> true;
                false -> xa_air_has_struct_param_p(al_cdr(Ptypes), Cmod)
            end
    end.

%% Reconstruct a standalone typed, capability-annotated, guard-wrapped, optionally traced `(def ...)` form for AIR lowering.
xa_air_reconstruct_def(Fname, Frec, Cmod) ->
    case (Fname =:= "xa-std-lparen") of
        true -> [def, al_sym(Fname), nil, xa_std_lparen()];
        false -> case (Fname =:= "xa-std-rparen") of
            true -> [def, al_sym(Fname), nil, xa_std_rparen()];
            false -> Oparams0 = al_nth(2, Frec),
            Body0 = al_nth(3, Frec),
            Obody1 = case (Body0 =:= nil orelse Body0 =:= []) of
                true -> [nil];
                false -> Body0
            end,
            Tt = xa_cmod_typtbl(Cmod),
            Ftypes = case (Tt =:= nil orelse Tt =:= []) of
                true -> nil;
                false -> al_car(Tt)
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
            GuardP = case xa_air_l_cmod_has_struct_param_p(Ptypes, Cmod) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not al_null(xa_air_struct_guard_expr('__air_ret', Rtype, Cmod)))
            end,
            RenameP = case al_truthy(GuardP) of true -> xa_air_l_cmod_any_reserved_param_p(Oparams0); false -> nil end,
            Params0 = case al_truthy(RenameP) of
                true -> xa_air_l_cmod_guard_fresh_params(Oparams0, 0, nil);
                false -> Oparams0
            end,
            Body1 = case al_truthy(RenameP) of
                true -> [['let' | al_cons(xa_trace_param_bnds(Oparams0, Params0, nil), Obody1)]];
                false -> Obody1
            end,
            Body2 = xa_air_wrap_ret_guard(Body1, Rtype, Cmod),
            Tfn = xa_cmod_trace_fn(Cmod),
            TracedP = xa_trace_matches_p(Tfn, Fname),
            Tr = case al_truthy(TracedP) of
                true -> xa_maybe_trace_fn(Fname, Params0, Body2, Cmod);
                false -> al_cons(Params0, Body2)
            end,
            UseParams = al_car(Tr),
            Body3 = al_cdr(Tr),
            Body = case al_null(xa_air_l_cmod_has_struct_param_p(Ptypes, Cmod)) of
                true -> Body3;
                false ->
                    Rp = xa_air_rev_param_types(UseParams, Ptypes, nil, nil),
                    xa_air_wrap_param_guards_rev(al_car(Rp), al_cdr(Rp), Body3, Cmod)
            end,
            Allowbig = xa_body_is_raw_i64_ctor_p(Fname, Obody1, Cmod),
            Tparams = xa_air_rebuild_params(UseParams, Ptypes, Allowbig, nil),
            Rsym = case ((Rtype =:= 1) andalso al_truthy(xa_body_is_raw_i64_ref_p(Obody1))) of
                true -> nil;
                false -> case ((Rtype =:= 0) andalso (xa_cmod_declared_retcnt(Fname, Cmod) =:= 1)) of
                    true -> any;
                    false -> xa_air_type_code_to_sym(Rtype)
                end
            end,
            Fncaps = xa_cmod_fncaps(Cmod),
            Chit = case (Fncaps =:= nil orelse Fncaps =:= []) of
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
            NeedIo = case (not (Tfn =:= nil orelse Tfn =:= [])) of
                true ->
                    case TracedP of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((al_len(Fname) < 7) orelse (not (al_sub(Fname, 0, 7) =:= "xa-std-")))
                    end;
                false -> nil
            end,
            Dcaps = case (al_truthy(NeedIo) andalso al_null(xa_air_in_str_list_p("io", Dcaps0))) of
                true -> al_cons("io", Dcaps0);
                false -> Dcaps0
            end,
            Tail1 = case (Dcaps =:= nil orelse Dcaps =:= []) of
                true -> Body;
                false -> al_cons(xa_air_caps_to_form(Dcaps, nil), Body)
            end,
            Tail2 = case (Rsym =:= nil orelse Rsym =:= []) of
                true -> Tail1;
                false -> ['->' | al_cons(Rsym, Tail1)]
            end,
            [def | [al_sym(Fname) | al_cons(Tparams, Tail2)]]
        end
    end.

%% Reconstruct all top-level function definitions from a scanned `cmod` in declaration order for AIR lowering.
xa_air_reconstruct_defs_loop(Names, Cmod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fname = al_car(Names),
            Fhit = xa_sb_get(Fname, xa_cmod_xcmfuns(Cmod)),
            case (Fhit =:= nil orelse Fhit =:= []) of
                true -> xa_air_reconstruct_defs_loop(al_cdr(Names), Cmod, Acc);
                false ->
                    xa_air_reconstruct_defs_loop(
                        al_cdr(Names),
                        Cmod,
                        al_cons(xa_air_reconstruct_def(Fname, al_cdr(Fhit), Cmod), Acc)
                    )
            end
    end.

%% Reconstruct the full list of top-level defs and init expressions from a `cmod` for AIR lowering.
xa_air_reconstruct_forms(Cmod) ->
    xa_append_fast(
        xa_air_reconstruct_defs_loop(xa_cmod_xcmfunord(Cmod), Cmod, nil),
        xa_cmod_xcmtops(Cmod)
    ).

%% Build a map from function name to `(fn-label clo-label arity)` for AIR code generation.
xa_air_build_fn_lbl_map_loop(Names, Cmod, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Fhit = xa_sb_get(Fname, xa_cmod_xcmfuns(Cmod)),
            case (Fhit =:= nil orelse Fhit =:= []) of
                true -> xa_air_build_fn_lbl_map_loop(al_cdr(Names), Cmod, Acc);
                false ->
                    Frec = al_cdr(Fhit),
                    Fid = al_car(Frec),
                    Arity = al_nth(1, Frec),
                    Flbl = xa_fn_lbl_of(Fid, Fname, Cmod),
                    Clbl = xa_clo_lbl_of(Fid, Fname, Cmod),
                    xa_air_build_fn_lbl_map_loop(al_cdr(Names), Cmod, xa_sb_put(Fname, [Flbl, Clbl, Arity, Fid], Acc))
            end
    end.

%% Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist.
xa_air_build_fn_lbl_map(Cmod, TopFn) ->
    M0 = xa_air_build_fn_lbl_map_loop(xa_cmod_xcmfunord(Cmod), Cmod, #{}),
    case al_null(xa_cmod_xcmtops(Cmod)) of
        true -> M0;
        false -> xa_sb_put(TopFn, [("xfn_" ++ TopFn), ("xclo_" ++ TopFn), 0, nil], M0)
    end.

%% Index AIR module data items by label into `(kind payload)` entries for backend data lowering.
xa_air_build_data_map_loop(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false ->
            It = al_car(Items),
            Lbl = al_nth(0, It),
            Kind = al_nth(1, It),
            Payload = al_nth(2, It),
            xa_air_build_data_map_loop(al_cdr(Items), xa_sb_put(Lbl, [Kind, Payload], Acc))
    end.

%% Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds.
xa_air_extra_pub_std_p(Nm) ->
    ((Nm =:= "map-get-or") orelse
        (Nm =:= "get-or") orelse
        (Nm =:= "vec-get-or") orelse
        (Nm =:= "pvec-get-or") orelse
        (Nm =:= "list-head-or") orelse
        (Nm =:= "try-parse-lisp")).

%% Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
%% functions vs user-defined roots.
xa_air_embedded_std_fn_p(Nm, Locals) ->
    N = al_len(Nm),
    case ((N >= 7) andalso (al_sub(Nm, 0, 7) =:= "xa-std-")) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case case (N >= 8) of
                true ->
                    case (al_sub(Nm, 0, 8) =:= "xa-pvec-") of true -> xa_sb_get_val(Nm, Locals); false -> nil end;
                false -> nil
            end of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_std_twin_name_p(Nm) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_pub_std_name_p(Nm) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xa_air_extra_pub_std_p(Nm)
                            end
                    end
            end
    end.

%% Collect non-stdlib user function names as reachability roots for AIR dead-function shaking.
xa_air_collect_user_roots(Names, Locals, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Names),
            xa_air_collect_user_roots(
                al_cdr(Names),
                Locals,
                case al_truthy(xa_air_embedded_std_fn_p(Nm, Locals)) of
                    true -> Acc;
                    false -> al_cons(Nm, Acc)
                end
            )
    end.

%% Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a symbol needs.
xa_air_hook_mask_sym(Sn0, Mask) ->
    Sn = xa_bi_name(Sn0),
    case (Sn =:= "parse-lisp") of
        true -> (Mask bor 1);
        false -> case (Sn =:= "format-program") of
            true -> (Mask bor 2);
            false -> case (Sn =:= "map-keys") of
                true -> (Mask bor 4);
                false -> case ((Sn =:= "eval") orelse ((al_len(Sn) >= 7) andalso (al_sub(Sn, 0, 7) =:= "xa-jit-"))) of
                    true -> (Mask bor 16);
                    false -> case ((Sn =:= "try-parse-lisp") orelse (Sn =:= "xa-std-parse-lisp-try")) of
                        true -> (Mask bor 33);
                        false -> case al_truthy(xa_std_twin_name_p(Sn)) of
                            true -> (Mask bor 32);
                            false -> case (al_truthy(xa_pub_std_name_p(Sn)) orelse
                                al_truthy(xa_air_extra_pub_std_p(Sn)) orelse
                                (Sn =:= "unquote-splicing")) of
                                true -> (Mask bor 32);
                                false -> Mask
                            end
                        end
                    end
                end
            end
        end
    end.

%% Walk expanded forms only until all requested hooks are found. Keep the active subtree out of the worklist.
xa_air_hook_mask_walk(X, Stk, Mask, Want) ->
    case ((Mask band Want) =:= Want) of
        true -> Mask;
        false -> case (is_list(X) andalso X =/= []) of
            true -> xa_air_hook_mask_walk(al_car(X), al_cons(al_cdr(X), Stk), Mask, Want);
            false -> Next = case is_atom(X) of
                true -> xa_air_hook_mask_sym(string:lowercase(al_str(X)), Mask);
                false -> Mask
            end,
            case (Stk =:= nil orelse Stk =:= []) of
                true -> Next;
                false -> xa_air_hook_mask_walk(al_car(Stk), al_cdr(Stk), Next, Want)
            end
        end
    end.

%% Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary.
xa_air_needed_hook_mask(Forms, NoStdHooksP, HasUserStd) ->
    case al_truthy(HasUserStd) of
        true -> 0;
        false ->
            xa_air_hook_mask_walk(
                Forms,
                nil,
                0,
                case al_truthy(NoStdHooksP) of
                    true -> 32;
                    false -> 53
                end
            )
    end.

%% Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking.
xa_air_std_roots(NoStdHooksP, Mask, Tfn) ->
    R0 = case ((not (Tfn =:= nil orelse Tfn =:= [])) andalso (al_len(Tfn) > 0)) of
        true -> ["xa-std-json-str"];
        false -> nil
    end,
    R1 = case ((NoStdHooksP =:= nil orelse NoStdHooksP =:= []) andalso
        ((not ((Mask band 4) =:= 0)) orelse (not ((Mask band 16) =:= 0)))) of
        true -> al_cons("xa-std-sort-keys", R0);
        false -> R0
    end,
    R2 = case (NoStdHooksP =:= nil orelse NoStdHooksP =:= []) of
        true -> al_cons("xa-std-format-program", R1);
        false -> R1
    end,
    R3 = case ((NoStdHooksP =:= nil orelse NoStdHooksP =:= []) andalso
        ((not ((Mask band 1) =:= 0)) orelse (not ((Mask band 16) =:= 0)))) of
        true -> al_cons("xa-std-parse-lisp", R2);
        false -> R2
    end,
    R4 = case (NoStdHooksP =:= nil orelse NoStdHooksP =:= []) of
        true -> ["xa-std-f64-parse" | al_cons("xa-std-format-sexp", R3)];
        false -> R3
    end,
    case (not ((Mask band 32) =:= 0)) of
        true -> ["pvec-empty" | ["pvecp" | ["pvec-len" | ["pvec-ref" | ["pvec-set" | ["pvec-push" | ["map-get-or" | ["get-or" | ["vec-get-or" | ["pvec-get-or" | ["list-head-or" | al_cons("try-parse-lisp", R4)]]]]]]]]]]];
        false -> R4
    end.

%% Seed and visit public roots, stopping when every definition is already proven reachable.
xa_air_shake_all_loop(Work, Funs, Vis, Remaining) ->
    case (al_len(Vis) =:= Remaining) of
        true -> nil;
        false -> case (Work =:= nil orelse Work =:= []) of
            true -> Vis;
            false -> Frec = xa_sb_get_val(al_car(Work), Funs),
            Res = xa_ref_scan_loop(al_nth(3, Frec), Funs, Vis, al_cdr(Work)),
            xa_air_shake_all_loop(al_cdr(Res), Funs, al_car(Res), Remaining)
        end
    end.

%% Use a saturated reachable set to retain the original function order without walking every public body.
xa_air_shake_all_std(Mod) ->
    Names = xa_cmod_xcmfunord(Mod),
    Funs = xa_cmod_xcmfuns(Mod),
    Pubs = xa_shake_collect_pub(Names, xa_cmod_xcmlocals(Mod), nil),
    Stds = [
        "xa-std-parse-lisp",
        "xa-std-format-sexp",
        "xa-std-format-program",
        "xa-std-sort-keys",
        "xa-std-f64-parse"
    ],
    Tfn = xa_cmod_trace_fn(Mod),
    Roots = case ((not (Tfn =:= nil orelse Tfn =:= [])) andalso (al_len(Tfn) > 0)) of
        true -> al_cons("xa-std-json-str", Stds);
        false -> Stds
    end,
    Seeds = xa_shake_seed_names(Roots, Funs, #{}, nil),
    R1 = xa_shake_seed_names(Pubs, Funs, al_car(Seeds), al_cdr(Seeds)),
    R2 = xa_ref_scan_loop(xa_cmod_xcmtops(Mod), Funs, al_car(R1), al_cdr(R1)),
    Vis = xa_air_shake_all_loop(al_cdr(R2), Funs, al_car(R2), al_len(Funs)),
    case (Vis =:= nil orelse Vis =:= []) of
        true -> Mod;
        false ->
            Kept = xa_shake_filter_ord(Names, Vis, nil),
            V = al_cdr(al_cdr(al_cdr(Mod))),
            xa_cmod_with_v(Mod, al_put(V, 1, Kept))
    end.

%% Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required stdlib hook roots.
xa_air_shake_mod(Mod, Force, StdRoots, KeepAllStdP) ->
    case al_truthy(KeepAllStdP) of
        true ->
            case (al_truthy(Force) andalso
                al_null(xa_cmod_xcmexports(Mod)) andalso
                (not al_null(xa_cmod_xcmfuns(Mod)))) of
                true -> xa_air_shake_all_std(Mod);
                false -> xa_shake_mod_opts(Mod, Force, true)
            end;
        false ->
            Exps = xa_cmod_xcmexports(Mod),
            Funs = xa_cmod_xcmfuns(Mod),
            R0 = xa_shake_seed_names(StdRoots, Funs, nil, nil),
            case ((Exps =:= nil orelse Exps =:= []) andalso (Force =:= nil orelse Force =:= [])) of
                true -> xa_shake_mod_finish(
                    Mod,
                    xa_air_collect_user_roots(xa_cmod_xcmfunord(Mod), xa_cmod_xcmlocals(Mod), nil),
                    R0
                );
                false -> case (Exps =:= nil orelse Exps =:= []) of
                    true -> xa_shake_mod_pub(Mod, R0);
                    false -> xa_shake_mod_finish(Mod, Exps, R0)
                end
            end
    end.

%% Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR.
% !caps: (!jit !io !try)
xa_air_prep_cmod_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, NoStdHooksP) ->
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    TcMode = case (al_truthy(NoTc) andalso al_truthy(StrictTc)) of
        true -> error("CLI error: --strict-types cannot be combined with --no-typecheck");
        false -> case al_truthy(NoTc) of
            true -> true;
            false -> case al_truthy(StrictTc) of
                true -> strict;
                false -> nil
            end
        end
    end,
    xa_air_prep_cmod_tc(
        Forms,
        CapsStr,
        Shk,
        Prof,
        Pure,
        O2,
        Contracts,
        TraceFn,
        NoStdHooksP,
        TcMode,
        nil
    ).

%% `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
%% instead of reading process argv (so it needs no `!io`), and `pre-p` for pre-macro-expanded forms.
% !caps: (!jit !try)
xa_air_prep_cmod_tc(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, NoStdHooksP, TcMode, PreP) ->
    Cspec = xa_parse_caps_spec(CapsStr),
    Tfn = case (is_list(TraceFn) andalso (al_len(TraceFn) > 0)) of
        true -> TraceFn;
        false -> nil
    end,
    Cflags0 = case (al_truthy(Contracts) orelse
        (not (Cspec =:= nil orelse Cspec =:= [])) orelse
        (not (Tfn =:= nil orelse Tfn =:= []))) of
        true -> [Contracts, Cspec, nil, Tfn];
        false -> nil
    end,
    StrictTc = (TcMode =:= strict),
    NoTc = ((not al_truthy(StrictTc)) andalso (not (TcMode =:= nil orelse TcMode =:= []))),
    Cflags = xa_cflags_with_tc(Cflags0, NoTc, StrictTc),
    Uforms = case al_truthy(PreP) of
        true -> Forms;
        false -> xa_expand_user_macros(Forms)
    end,
    HasUserStd = (not al_null(xa_prep_user_std_defs(Uforms, nil))),
    Hmask = xa_air_needed_hook_mask(Uforms, NoStdHooksP, HasUserStd),
    NeedEmbed = case (NoStdHooksP =:= nil orelse NoStdHooksP =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case HasUserStd of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    ((not (Tfn =:= nil orelse Tfn =:= [])) orelse (not ((Hmask band 32) =:= 0)))
            end
    end,
    Pforms = xa_prep_forms_with(Uforms, NeedEmbed),
    StdRoots = xa_air_std_roots(NoStdHooksP, Hmask, Tfn),
    Mod0a = xa_cmod_new(),
    Xcmo2 = case (al_truthy(O2) orelse (not (Cflags =:= nil orelse Cflags =:= []))) of
        true -> [O2, nil, nil, Cflags];
        false -> nil
    end,
    Mod0 = xa_cmod_upd(
        Mod0a,
        ':prof',
        Prof,
        ':pure',
        case al_truthy(Pure) of
            true -> true;
            false -> true
        end,
        ':o2',
        Xcmo2
    ),
    Mod1 = xa_scan_top_loop_pre(Pforms, Mod0),
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(Mod1, (Shk =:= nil orelse Shk =:= []))),
    Mod1s = xa_air_shake_mod(Mod1u, Shk, StdRoots, HasUserStd),
    Mod1c = xa_check_caps_mod(
        case ((Shk =:= nil orelse Shk =:= []) orelse al_null(xa_cmod_caps(Mod1s))) of
            true -> Mod1s;
            false -> xa_check_fn_caps_mod(Mod1s, true)
        end
    ),
    Mres0 = case al_truthy(O2) of
        true -> xa_o2_mres_build(xa_cmod_xcmfunord(Mod1c), xa_cmod_xcmfuns(Mod1c), nil);
        false -> nil
    end,
    Prety = case al_truthy(O2) of
        true -> xa_o2_precheck_types_with(Mod1c, Mres0);
        false -> nil
    end,
    Mod1pre = case al_truthy(O2) of
        true -> xa_o2_precheck_mod_with(Mod1c, Mres0);
        false -> Mod1c
    end,
    Mod1t = case al_truthy(O2) of
        true -> al_nth(0, xa_o2_transform_mod_mres_opts(Mod1pre, Mres0, (not (Prety =:= nil orelse Prety =:= []))));
        false -> Mod1pre
    end,
    xa_trace_cache_retcounts(xa_infer_types_mod_opts(Mod1t, (Prety =:= nil orelse Prety =:= []), true)).

%% Standard AIR frontend preparation wrapper with stdlib hooks enabled.
% !caps: (!jit !io !try)
xa_air_prep_cmod(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    xa_air_prep_cmod_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, nil).

%% Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
%% function's intermediate forms are live at a time (no materialized H-opt or H2L module).
xa_air_opt_hl_fns_loop(Fns, DataKinds, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_hl_fns_loop(
                al_cdr(Fns),
                DataKinds,
                al_cons(xa_air_opt_l_fn(xa_air_h2l_fn_with_data(xa_air_opt_h_fn(al_car(Fns)), DataKinds)), Acc)
            )
    end.

%% Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
%% The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
%% final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
%% before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
xa_air_opt_compile_hmod_opts(FastP, Hmod, NoInlineP) ->
    case al_truthy(FastP) of
        true -> Hlr = xa_air_h2l_mod(Hmod),
        case al_truthy(xa_air_err_p(Hlr)) of
            true -> error(al_cdr(Hlr));
            false -> al_cdr(Hlr)
        end;
        false -> case (not ((is_list(Hmod) andalso Hmod =/= []) andalso (al_car(Hmod) =:= 'air-mod'))) of
            true -> error("xa-air-opt-h-mod: expected air-mod record");
            false -> Hmod1 = case al_truthy(NoInlineP) of
                true -> Hmod;
                false -> xa_air_opt_h_inline_mod(Hmod)
            end,
            DataKinds = xa_air_h2l_build_data_kinds(xa_air_mod_data(Hmod1), #{}),
            PrivP = xa_air_v_has_attr_p(xa_air_mod_attrs(Hmod1), "privileged"),
            Lfns = xa_air_l_fix_effects_opts(xa_air_opt_hl_fns_loop(xa_air_mod_funcs(Hmod1), DataKinds, nil), PrivP),
            xa_air_mk_mod(xa_air_mod_name(Hmod1), xa_air_mod_data(Hmod1), Lfns, xa_air_mod_attrs(Hmod1))
        end
    end.

%% Optimize and lower an AIR-H module to AIR-L with inlining enabled.
xa_air_opt_compile_hmod(FastP, Hmod) ->
    xa_air_opt_compile_hmod_opts(FastP, Hmod, nil).

%% Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds).
xa_air_opt_verify_hmod_opts(Sb, Hmod, NoInlineP) ->
    Hor = case al_truthy(Sb) of
        true -> xa_air_ok(Hmod);
        false -> xa_air_opt_h_mod_opts(Hmod, NoInlineP)
    end,
    case al_truthy(xa_air_err_p(Hor)) of
        true -> error(al_cdr(Hor));
        false ->
            Hmod1 = al_cdr(Hor),
            Vr1 = xa_air_verify_mod(Hmod1),
            case al_null(al_car(Vr1)) of
                true -> error(xa_air_drv_join_errs(al_nth(1, Vr1), ""));
                false ->
                    Hlr = xa_air_h2l_mod(Hmod1),
                    case al_truthy(xa_air_err_p(Hlr)) of
                        true -> error(al_cdr(Hlr));
                        false ->
                            Lor = case al_truthy(Sb) of
                                true -> Hlr;
                                false -> xa_air_opt_l_mod(al_cdr(Hlr))
                            end,
                            case al_truthy(xa_air_err_p(Lor)) of
                                true -> error(al_cdr(Lor));
                                false ->
                                    Lmod = al_cdr(Lor),
                                    Vr2 = xa_air_verify_mod(Lmod),
                                    case al_null(al_car(Vr2)) of
                                        true -> error(xa_air_drv_join_errs(al_nth(1, Vr2), ""));
                                        false -> Lmod
                                    end
                            end
                    end
            end
    end.

%% Optimize, lower, and verify an AIR-H module with inlining enabled.
xa_air_opt_verify_hmod(Sb, Hmod) ->
    xa_air_opt_verify_hmod_opts(Sb, Hmod, nil).

%% Lower reconstructed forms into AIR-H and run verified H->L optimization for AIR text emission.
xa_air_lower_and_opt(Cmod, Rforms, TopFn) ->
    Lr = xa_air_lower_mod_forms_opts("module", Rforms, TopFn, xa_air_l_cmod_pure_clo_p(Cmod, true)),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> xa_air_opt_verify_hmod(xa_cmod_sandbox_p(Cmod), al_cdr(Lr))
    end.

%% Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent.
xa_str_last_byte(S, Ch, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= Ch) of
            true -> I;
            false -> xa_str_last_byte(S, Ch, (I - 1))
        end
    end.

%% Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`.
xa_air_lam_owner(Fname) ->
    N = al_len(Fname),
    case ((N > 10) andalso (al_sub(Fname, 0, 10) =:= "__air_lam_")) of
        true ->
            Us = xa_str_last_byte(Fname, 95, al_wrap((N - 1))),
            case (Us > 10) of
                true -> al_sub(Fname, 10, Us);
                false -> nil
            end;
        false -> nil
    end.

%% Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering.
xa_air_reg_lifted_lams_pfx_loop(Funcs, FnLblMap, Objpfx, Idx) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> FnLblMap;
        false ->
            Afn = al_car(Funcs),
            Fname = xa_air_fn_name(Afn),
            case al_null(xa_sb_get(Fname, FnLblMap)) of
                true ->
                    Owner = xa_air_lam_owner(Fname),
                    Ohit = case (Owner =:= nil orelse Owner =:= []) of
                        true -> nil;
                        false -> xa_sb_get(Owner, FnLblMap)
                    end,
                    Ofid = case ((not (Ohit =:= nil orelse Ohit =:= [])) andalso al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Ohit)))))) of
                        true -> al_nth(3, al_cdr(Ohit));
                        false -> nil
                    end,
                    Flbl = xa_cat3(Objpfx, "xfn_lam_", al_str(Idx)),
                    Clbl = case (Ofid =:= nil orelse Ofid =:= []) of
                        true -> xa_cat3(Objpfx, "xclo_lam_t_", al_str(Idx));
                        false -> xa_cat4(Objpfx, "xclo_lam_f", al_str(Ofid), ("_" ++ al_str(Idx)))
                    end,
                    Arity = xa_list_len(xa_air_fn_params(Afn)),
                    xa_air_reg_lifted_lams_pfx_loop(
                        al_cdr(Funcs),
                        xa_sb_put(Fname, [Flbl, Clbl, Arity], FnLblMap),
                        Objpfx,
                        (Idx + 1)
                    );
                false -> xa_air_reg_lifted_lams_pfx_loop(al_cdr(Funcs), FnLblMap, Objpfx, Idx)
            end
    end.

%% Register lifted AIR lambda labels with an empty object prefix.
xa_air_reg_lifted_lams_loop(Funcs, FnLblMap, Idx) ->
    xa_air_reg_lifted_lams_pfx_loop(Funcs, FnLblMap, "", Idx).

%% Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions.
xa_air_emit_lam_clos_loop(Funcs, FnLblMap, TopFn, Funs, Dacc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> Dacc;
        false ->
            Afn = al_car(Funcs),
            Fname = xa_air_fn_name(Afn),
            case (al_null(xa_sb_get(Fname, Funs)) andalso (not (Fname =:= TopFn))) of
                true ->
                    Hit = xa_sb_get(Fname, FnLblMap),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xa_air_emit_lam_clos_loop(al_cdr(Funcs), FnLblMap, TopFn, Funs, Dacc);
                        false ->
                            Spec = al_cdr(Hit),
                            Flbl = al_nth(0, Spec),
                            Clbl = al_nth(1, Spec),
                            Arity = al_nth(2, Spec),
                            xa_air_emit_lam_clos_loop(
                                al_cdr(Funcs),
                                FnLblMap,
                                TopFn,
                                Funs,
                                xa_rt_data_bclo(Clbl, Flbl, Arity, Dacc)
                            )
                    end;
                false -> xa_air_emit_lam_clos_loop(al_cdr(Funcs), FnLblMap, TopFn, Funs, Dacc)
            end
    end.

%% Append static closure records for all lifted AIR lambdas onto `cmod`'s data section.
xa_air_emit_lam_clos(Funcs, FnLblMap, TopFn, Cmod) ->
    Dacc = xa_air_emit_lam_clos_loop(Funcs, FnLblMap, TopFn, xa_cmod_xcmfuns(Cmod), xa_cmod_xcmdata(Cmod)),
    xa_cmod_upd(Cmod, ':data', Dacc).

%% Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters.
xa_air_attach_prof_fid_one(Afn, Funs, TopFn) ->
    Fname = xa_air_fn_name(Afn),
    Fhit = case (Fname =:= TopFn) of
        true -> nil;
        false -> xa_sb_get(Fname, Funs)
    end,
    case (Fhit =:= nil orelse Fhit =:= []) of
        true -> Afn;
        false ->
            xa_air_mk_fn(
                xa_air_fn_name(Afn),
                xa_air_fn_params(Afn),
                xa_air_fn_rets(Afn),
                xa_air_fn_effects(Afn),
                xa_air_fn_caps(Afn),
                xa_air_fn_blocks(Afn),
                xa_air_fn_valtbl(Afn),
                xa_air_fn_valord(Afn),
                xa_air_fn_blkidx(Afn),
                al_cons(["prof-fid", al_car(al_cdr(Fhit))], xa_air_fn_attrs(Afn))
            )
    end.

%% Attach profiling function IDs across a list of AIR functions.
xa_air_attach_prof_fids_loop(Funcs, Funs, TopFn, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_attach_prof_fids_loop(
                al_cdr(Funcs),
                Funs,
                TopFn,
                al_cons(xa_air_attach_prof_fid_one(al_car(Funcs), Funs, TopFn), Acc)
            )
    end.

%% Pre-intern AIR module strings, symbols, and bignums into `cmod` before parallel x86-64 codegen workers fork.
xa_air_preintern_data_loop(Items, Mod) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Mod;
        false ->
            It = al_car(Items),
            Kind = al_nth(1, It),
            Payload = al_nth(2, It),
            case ((Kind =:= "string") orelse ((Kind =:= "bytes") andalso is_list(Payload))) of
                true -> case (al_len(Payload) > 0) of
                    true -> xa_air_preintern_data_loop(al_cdr(Items), al_cdr(xa_cmod_intern_str(Payload, Mod)));
                    false -> xa_air_preintern_data_loop(al_cdr(Items), Mod)
                end;
                false -> case (Kind =:= "symbol") of
                    true -> Low = string:lowercase(al_str(Payload)),
                    case (Low =:= "t") of
                        true -> xa_air_preintern_data_loop(al_cdr(Items), Mod);
                        false -> xa_air_preintern_data_loop(al_cdr(Items), al_cdr(xa_cmod_intern_sym(Low, Mod)))
                    end;
                    false -> case (Kind =:= "bigint") of
                        true -> Dec = case is_list(Payload) of
                            true -> Payload;
                            false -> number_to_string(Payload)
                        end,
                        xa_air_preintern_data_loop(al_cdr(Items), al_cdr(xa_cmod_intern_big(Dec, Mod)));
                        false -> xa_air_preintern_data_loop(al_cdr(Items), Mod)
                    end
                end
            end
    end.

%% Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`).
% !caps: (!jit !io !try)
xa_emit_air_text(Forms, CapsStr, Shk, O2) ->
    Cmod = xa_air_prep_cmod(Forms, CapsStr, Shk, nil, true, O2, nil, nil),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod), 0),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod, TopFn, ["module", true, nil]),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false ->
            Hmod = al_cdr(Lr),
            Vr = xa_air_verify_mod(Hmod),
            case al_null(al_car(Vr)) of
                true -> error(xa_air_drv_join_errs(al_nth(1, Vr), ""));
                false -> xa_air_print_mod(Hmod)
            end
    end.

%% Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`).
% !caps: (!jit !io !try)
xa_emit_air_l_text(Forms, CapsStr, Shk, O2) ->
    Cmod = xa_air_prep_cmod(Forms, CapsStr, Shk, nil, true, O2, nil, nil),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod), 0),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod, TopFn, ["module", true, nil]),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false ->
            Lmod = xa_air_opt_verify_hmod(xa_cmod_sandbox_p(Cmod), al_cdr(Lr)),
            xa_air_print_mod(Lmod)
    end.

%% Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text.
xa_air_h2l_text(Src) ->
    Pr = xa_air_parse_str(Src),
    case al_null(al_car(Pr)) of
        true -> error(al_cdr(Pr));
        false ->
            Hmod = al_cdr(Pr),
            Vr1 = xa_air_verify_mod(Hmod),
            case al_null(al_car(Vr1)) of
                true -> error(xa_air_drv_join_errs(al_nth(1, Vr1), ""));
                false ->
                    Lr = xa_air_h2l_mod(Hmod),
                    case al_truthy(xa_air_err_p(Lr)) of
                        true -> error(al_cdr(Lr));
                        false ->
                            Lmod = al_cdr(Lr),
                            Vr2 = xa_air_verify_mod(Lmod),
                            case al_null(al_car(Vr2)) of
                                true -> error(xa_air_drv_join_errs(al_nth(1, Vr2), ""));
                                false -> xa_air_print_mod(Lmod)
                            end
                    end
            end
    end.

%% Convenience wrapper lowering raw Alien source text directly to textual AIR-H.
xa_air_lower_src_h_text(Src) ->
    R = xa_air_lower_to_text("src_mod", Src),
    case al_truthy(xa_air_err_p(R)) of
        true -> error(al_cdr(R));
        false -> al_cdr(R)
    end.

%% Convenience wrapper lowering raw Alien source text directly to textual AIR-L.
xa_air_lower_src_l_text(Src) ->
    R = xa_air_lower_to_l_text("src_mod", Src),
    case al_truthy(xa_air_err_p(R)) of
        true -> error(al_cdr(R));
        false -> al_cdr(R)
    end.

%% Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --air).
%% Format:
%%   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts>) ...))
xa_dump_air_mir_fns_loop(Funcs, FnLblMap, DataMap, Cmod, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_join_rev(al_cons(")", Acc));
        false ->
            Afn = al_car(Funcs),
            Res = xa_be_x64_compile_fn_opts(Afn, FnLblMap, DataMap, Cmod, nil, true),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewCmod = al_nth(1, Payload),
                    Meta = al_nth(2, Payload),
                    NGcSlots = al_nth(1, Meta),
                    TotBytes = al_nth(2, Meta),
                    NoguardP = xa_air_v_has_attr_p(xa_air_fn_attrs(Afn), "noguard"),
                    Opt = xa_peephole_for_mod(IrList, NewCmod),
                    Ninsts = xa_norm_insts(Opt),
                    Flbl = xa_be_x64_fn_lbl(xa_air_fn_name(Afn), FnLblMap),
                    Entry = xa_cat5(
                        xa_cat5("(", xa_ir_sexp_esc(Flbl), " ", al_str(NGcSlots), " "),
                        al_str(TotBytes),
                        case al_truthy(NoguardP) of
                            true -> " t\n";
                            false -> " nil\n"
                        end,
                        xa_ir_sexp_list(Ninsts),
                        ")\n"
                    ),
                    xa_dump_air_mir_fns_loop(al_cdr(Funcs), FnLblMap, DataMap, NewCmod, al_cons(Entry, Acc))
            end
    end.

%% Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
%% stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
% !caps: (!jit !io !try)
xa_dump_air_mir_sexp_core(Forms, M4bP, O2) ->
    Cmod0 = case al_truthy(M4bP) of
        true -> xa_air_prep_cmod_opts(Forms, "all", true, nil, true, O2, nil, nil, true);
        false -> xa_air_prep_cmod(Forms, "all", nil, nil, true, O2, nil, nil)
    end,
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    ModData = xa_air_mod_data(Hmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(Hfuncs0, FnLblMap, TopFn, Cmod0),
    DataMap = xa_air_build_data_map_loop(ModData, #{}),
    Lmod = xa_air_opt_compile_hmod(nil, Hmod),
    Sh = xa_air_print_mod(Hmod),
    Sl = xa_air_print_mod(Lmod),
    Smir = xa_dump_air_mir_fns_loop(xa_air_mod_funcs(Lmod), FnLblMap, DataMap, Cmod0b, ["(\n"]),
    ModeStr = case al_truthy(M4bP) of
        true -> case al_truthy(O2) of
            true -> "\"air-m4b-o2\"";
            false -> "\"air-m4b\""
        end;
        false -> case al_truthy(O2) of
            true -> "\"air-o2\"";
            false -> "\"air\""
        end
    end,
    xa_cat5(xa_cat4("(xa-air-mir-dump ", ModeStr, "\n", Sh), "\n", Sl, "\n", (Smir ++ ")\n")).

%% Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`).
% !caps: (!fs-rw !jit !io !try)
xa_dump_air_mir_to(Forms, OutPath) ->
    Src = xa_dump_air_mir_sexp_core(Forms, nil, nil),
    _ = write_file(OutPath, Src),
    "OK".

%% Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing.
% !caps: (!fs-rw !jit !io !try)
xa_dump_air_mir_o2_to(Forms, OutPath) ->
    Src = xa_dump_air_mir_sexp_core(Forms, nil, true),
    _ = write_file(OutPath, Src),
    "OK".

%% Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks.
% !caps: (!fs-rw !jit !io !try)
xa_dump_air_m4b_mir_to(Forms, OutPath) ->
    Src = xa_dump_air_mir_sexp_core(Forms, true, nil),
    _ = write_file(OutPath, Src),
    "OK".

%% Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
xa_air_compile_fns_tgt_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst, Target) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Cmod, Sst);
        false ->
            Afn = al_car(Funcs),
            Res = xa_be_x64_compile_fn_with_tgt(
                Afn,
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                (not al_null(xa_cmod_sandbox_p(Cmod))),
                Target
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewCmod = al_nth(1, Payload),
                    Opt = xa_peephole_for_mod(IrList, NewCmod),
                    Nsst = xa_stream_add_fn_ir(Opt, 4194304, Sst),
                    xa_air_compile_fns_tgt_loop(al_cdr(Funcs), FnLblMap, DataMap, NewCmod, FastRaP, Nsst, Target)
            end
    end.

%% Sequentially compile AIR-L functions using the default x86-64 RA target.
xa_air_compile_fns_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst) ->
    xa_air_compile_fns_tgt_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst, xa_air_ra_target_x64()).

%% Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
xa_air_par_compile_chunk_loop(Funcs, FnLblMap, DataMap, Mod, FastRaP, Sst, Sdefs, Target) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Afn = al_car(Funcs),
            Res = xa_be_x64_compile_fn_with_tgt(
                Afn,
                FnLblMap,
                DataMap,
                Mod,
                FastRaP,
                (not al_null(xa_cmod_sandbox_p(Mod))),
                Target
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Opt = case al_truthy(xa_cmod_sandbox_p(NewMod)) of
                        true -> xa_peephole_for_mod(IrList, NewMod);
                        false -> xa_peephole_o2(IrList)
                    end,
                    Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
                    Nsst = al_car(Streamed),
                    Nsdefs = al_cdr(Streamed),
                    xa_air_par_compile_chunk_loop(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        xa_par_reset_code(NewMod),
                        FastRaP,
                        Nsst,
                        Nsdefs,
                        Target
                    )
            end
    end.

%% Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
xa_air_par_compile_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    FastRaP = al_nth(5, Task),
    M0 = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    Target = xa_air_ra_target_x64(),
    Res = xa_air_par_compile_chunk_loop(
        ChunkFuncs,
        FnLblMap,
        DataMap,
        M0,
        FastRaP,
        xa_stream_new(0, nil),
        nil,
        Target
    ),
    Mf = al_car(Res),
    Csst = al_nth(1, Res),
    Sdefs = al_nth(2, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        Sdefs,
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf)
    ].

%% Deterministic round-robin bucket distributor for balanced parallel compilation chunks
xa_air_rr_deal_loop(Items, K, Nworkers, Bmap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Bmap;
        false ->
            Cur = xa_sb_get_val(K, Bmap),
            Nbmap = xa_sb_put(K, al_cons(al_car(Items), Cur), Bmap),
            Nk = al_wrap((K + 1)),
            Nk2 = case (Nk >= Nworkers) of
                true -> 0;
                false -> Nk
            end,
            xa_air_rr_deal_loop(al_cdr(Items), Nk2, Nworkers, Nbmap)
    end.

%% Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
xa_air_rr_build_chunks_loop(Bmap, K, Nworkers, Id0, IdStep, A1, A2, A3, A4, A5, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Task = [(Id0 + ((K + 1) * IdStep)), lists:reverse(xa_sb_get_val(K, Bmap)), A1, A2, A3, A4, A5],
            xa_air_rr_build_chunks_loop(
                Bmap,
                al_wrap((K + 1)),
                Nworkers,
                Id0,
                IdStep,
                A1,
                A2,
                A3,
                A4,
                A5,
                al_cons(Task, Acc)
            )
    end.

%% Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
xa_air_split_chunks_rr(Items, Nworkers, Id0, IdStep, A1, A2, A3, A4, A5) ->
    Bmap = xa_air_rr_deal_loop(Items, 0, Nworkers, #{}),
    xa_air_rr_build_chunks_loop(Bmap, 0, Nworkers, Id0, IdStep, A1, A2, A3, A4, A5, nil).

%% Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
xa_air_strip_cmod_worker(Cmodp, Prof) ->
    case (Prof =:= nil orelse Prof =:= []) of
        true ->
            M1 = xa_cmod_upd(Cmodp, ':funs', nil, ':tops', nil),
            case al_null(xa_cmod_typtbl(M1)) of
                true -> M1;
                false -> xa_cmod_set_typtbl(M1, nil)
            end;
        false -> Cmodp
    end.

%% Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
xa_air_par_compile_fns(Funcs, ModData, FnLblMap, DataMap, Cmod, FastRaP, Sst0) ->
    NAirFns = xa_list_len(Funcs),
    case ((NAirFns >= 48) andalso al_null(xa_cmod_sandbox_p(Cmod))) of
        true ->
            Cmodp = xa_air_preintern_data_loop(ModData, Cmod),
            Cmodw = xa_air_strip_cmod_worker(Cmodp, xa_cmod_xcmprof(Cmodp)),
            Nworkers = 8,
            Id0 = xa_cmod_xcmid(Cmodp),
            Tasks = xa_air_split_chunks_rr(Funcs, Nworkers, Id0, 10000000, Cmodw, FnLblMap, DataMap, FastRaP, nil),
            ResVec = pmap_vec(fun xa_air_par_compile_chunk/1, Tasks),
            Pos0 = al_car(Sst0),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst0)),
            xa_par_merge_chunks_opts(
                ResVec,
                0,
                Cmodp,
                4194304,
                Pos0a,
                al_nth(1, Sst0),
                Acc0a,
                xa_cmod_xcmcold(Cmodp),
                xa_cmod_xcmsyms(Cmodp),
                xa_cmod_xcmsymord(Cmodp),
                xa_cmod_xcmstrs(Cmodp),
                xa_cmod_xcmstrord(Cmodp),
                xa_cmod_xcmbigs(Cmodp),
                xa_cmod_xcmbigord(Cmodp),
                xa_cmod_xcmquos(Cmodp),
                xa_cmod_xcmdata(Cmodp),
                true
            );
        false -> xa_air_compile_fns_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst0)
    end.

%% Compile one native runtime routine on the live path, retaining any module data it emits.
xa_air_par_rt_compile_one(Form, TargetS, Sigs, FnLblMap, DataMap, Mod, Target) ->
    Afn = xa_air_rt_lower_routine_sigs(Form, TargetS, Sigs),
    Res = xa_be_x64_compile_fn_with_tgt(
        Afn,
        FnLblMap,
        DataMap,
        Mod,
        nil,
        (not al_null(xa_cmod_sandbox_p(Mod))),
        Target
    ),
    case al_truthy(xa_air_err_p(Res)) of
        true -> error(al_cdr(Res));
        false ->
            Payload = al_cdr(Res),
            NewMod = al_nth(1, Payload),
            Ir = al_car(Payload),
            Opt = case al_truthy(xa_cmod_sandbox_p(NewMod)) of
                true -> xa_peephole_for_mod(Ir, NewMod);
                false -> xa_peephole_o2(Ir)
            end,
            [Opt, xa_par_reset_code(NewMod), Afn]
    end.

%% Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
%% has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
%% boundary, so a single template layout reproduces the live bytes at any chunk position.
xa_air_par_rt_lower_compile_loop(Rforms, TargetS, Sigs, BcloTbl, FnLblMap, DataMap, Mod, Sst, Sdefs, Target, Bacc, Tmpl) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> [Mod, Sst, Sdefs, lists:reverse(Bacc)];
        false ->
            Form = al_car(Rforms),
            Start = xa_air_m4b_tmpl_find(Tmpl, xa_air_rt_routine_name(Form), Mod),
            case (Start =:= nil orelse Start =:= []) of
                true ->
                    Res = xa_air_par_rt_compile_one(Form, TargetS, Sigs, FnLblMap, DataMap, Mod, Target),
                    Opt = al_car(Res),
                    Sst1 = case al_truthy(xa_air_m4b_tmpl_align_p(Opt)) of
                        true -> xa_air_m4b_tmpl_align(Sst);
                        false -> Sst
                    end,
                    Nsst = xa_stream_add_fn_ir(Opt, 0, Sst1),
                    Nsdefs = xa_par_collect_str_defs(Opt, al_nth(1, Nsst), Sdefs),
                    Nbacc = case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                        true -> Bacc;
                        false -> al_cons(xa_air_rt_fn_bclo_list(al_nth(2, Res), BcloTbl), Bacc)
                    end,
                    xa_air_par_rt_lower_compile_loop(
                        al_cdr(Rforms),
                        TargetS,
                        Sigs,
                        BcloTbl,
                        FnLblMap,
                        DataMap,
                        al_nth(1, Res),
                        Nsst,
                        Nsdefs,
                        Target,
                        Nbacc,
                        Tmpl
                    );
                false ->
                    Res_1 = xa_air_m4b_tmpl_link(Tmpl, Start, Mod, Sst, Sdefs),
                    xa_air_par_rt_lower_compile_loop(
                        al_cdr(Rforms),
                        TargetS,
                        Sigs,
                        BcloTbl,
                        FnLblMap,
                        DataMap,
                        al_car(Res_1),
                        al_nth(1, Res_1),
                        al_nth(2, Res_1),
                        Target,
                        case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                            true -> Bacc;
                            false -> al_cons(al_nth(3, Res_1), Bacc)
                        end,
                        Tmpl
                    )
            end
    end.

%% Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
%% record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
xa_air_par_rt_lower_compile_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkRforms = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    Sigs = al_nth(5, Task),
    Opts = al_nth(6, Task),
    M0 = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    Target = xa_air_ra_target_x64(),
    Res = xa_air_par_rt_lower_compile_loop(
        ChunkRforms,
        al_nth(0, Opts),
        Sigs,
        al_nth(1, Opts),
        FnLblMap,
        DataMap,
        M0,
        xa_stream_new(0, nil),
        nil,
        Target,
        nil,
        al_nth(2, Opts)
    ),
    Mf = al_nth(0, Res),
    Csst = al_nth(1, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        al_nth(2, Res),
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf),
        al_nth(3, Res)
    ].

%% Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
xa_air_rr_unchunk_loop(Cvecs, J, N, Nworkers, Acc) ->
    case (J >= N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rr_unchunk_loop(
                Cvecs,
                al_wrap((J + 1)),
                N,
                Nworkers,
                al_cons(al_at(al_at(Cvecs, al_mod(J, Nworkers)), al_div(J, Nworkers)), Acc)
            )
    end.

%% Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
xa_air_rr_chunk_vecs_loop(ResVec, Idx, Acc) ->
    case (Idx >= al_len(ResVec)) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_rr_chunk_vecs_loop(
                ResVec,
                al_wrap((Idx + 1)),
                al_cons(xa_air_list_to_vec(al_nth(11, al_at(ResVec, Idx))), Acc)
            )
    end.

%% Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
%% but with lowering fused into the parallel workers instead of serialized on the main thread.
%% Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
xa_air_par_lower_compile_rt(Rforms, TargetS, Sigs, BcloTbl, ModData, FnLblMap, DataMap, Cmod, Sst0) ->
    N = xa_list_len(Rforms),
    case ((N >= 48) andalso al_null(xa_cmod_sandbox_p(Cmod))) of
        true ->
            Cmodp = xa_air_preintern_data_loop(ModData, Cmod),
            Cmodw = xa_air_strip_cmod_worker(Cmodp, xa_cmod_xcmprof(Cmodp)),
            Nworkers = 8,
            Id0 = xa_cmod_xcmid(Cmodp),
            Tmpl = xa_air_m4b_tmpl_index(xa_air_m4b_tmpl_text()),
            Tasks = xa_air_split_chunks_rr(
                Rforms,
                Nworkers,
                Id0,
                10000000,
                Cmodw,
                FnLblMap,
                DataMap,
                Sigs,
                [TargetS, BcloTbl, Tmpl]
            ),
            ResVec = pmap_vec(fun xa_air_par_rt_lower_compile_chunk/1, Tasks),
            Pos0 = al_car(Sst0),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst0)),
            Mpr = xa_par_merge_chunks_opts(
                ResVec,
                0,
                Cmodp,
                4194304,
                Pos0a,
                al_nth(1, Sst0),
                Acc0a,
                xa_cmod_xcmcold(Cmodp),
                xa_cmod_xcmsyms(Cmodp),
                xa_cmod_xcmsymord(Cmodp),
                xa_cmod_xcmstrs(Cmodp),
                xa_cmod_xcmstrord(Cmodp),
                xa_cmod_xcmbigs(Cmodp),
                xa_cmod_xcmbigord(Cmodp),
                xa_cmod_xcmquos(Cmodp),
                xa_cmod_xcmdata(Cmodp),
                true
            ),
            [
                al_car(Mpr),
                al_cdr(Mpr),
                case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                    true -> nil;
                    false -> xa_air_rr_unchunk_loop(xa_air_rr_chunk_vecs_loop(ResVec, 0, nil), 0, N, Nworkers, nil)
                end
            ];
        false ->
            Fns = xa_air_rt_lower_routines(Rforms, TargetS, Sigs),
            Cpr = xa_air_compile_fns_loop(Fns, FnLblMap, DataMap, Cmod, nil, Sst0),
            [
                al_car(Cpr),
                al_cdr(Cpr),
                case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                    true -> nil;
                    false -> xa_air_rt_fns_bclo_lists(Fns, BcloTbl, nil)
                end
            ]
    end.

%% Compile the AIR ELF `xa_init_program` routine initializing symbols, bignums, quotes, pure/sandbox hooks, and calling `top-fn`.
xa_air_compile_init_program(Cmod, TopFn, Sst) ->
    Initregs = [3, 14, 15],
    Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, Initregs, 0, nil),
    Qmod0 = xa_cmod_upd(Cmod, ':code', nil, ':cold', nil),
    Rq = xa_init_quotes_loop(lists:reverse(xa_cmod_xcmquos(Qmod0)), Ctx0, Qmod0),
    Ctx2 = al_car(Rq),
    Qmod1 = al_cdr(Rq),
    Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
    Smod0 = xa_cmod_upd(Qmod1, ':code', nil),
    Smod1 = xa_init_syms_loop(lists:reverse(xa_cmod_xcmsymord(Smod0)), Smod0),
    Smod2 = xa_init_bigs_loop(lists:reverse(xa_cmod_xcmbigord(Smod1)), Smod1),
    Symbigcode = lists:reverse(xa_cmod_xcmcode(Smod2)),
    Nslots0 = (3 + xa_fnctx_xfcmaxslot(Ctx2)),
    Nslots = case ((Nslots0 band 1) =:= 0) of
        true -> al_wrap((Nslots0 + 1));
        false -> Nslots0
    end,
    Buf = xa_asm(nil, label("xa_init_program")),
    Buf_1 = xa_emit_sandbox_stackchk(Smod2, Nslots, Buf),
    Buf_2 = xa_rt_pro_with(Nslots, 0, Buf_1),
    Buf_3 = xa_emit_sb_sort_hook(Smod2, xa_emit_pure_flag("xa_init_program", 4194304, Smod2, Buf_2)),
    Buf_4 = xa_rev_prepend(Symbigcode, Buf_3),
    Buf_5 = xa_rev_prepend(Quocode, Buf_4),
    Allowskip = al_null(xa_cmod_sandbox_p(Smod2)),
    Buf_6 = case al_truthy(Allowskip) of
        true -> xa_asm(Buf_5, call("rt_freeze_const_globals"));
        false -> Buf_5
    end,
    Topcode = case al_null(xa_cmod_xcmtops(Smod2)) of
        true -> nil;
        false -> xa_asm(nil, call(("xfn_" ++ TopFn)))
    end,
    Tpr = xa_emit_init_topcode(Topcode, Allowskip, Smod2, Buf_6),
    Smod2b = al_cdr(Tpr),
    Buf_7 = xa_rt_epi_onto(al_car(Tpr)),
    Opt = xa_peephole_for_mod(lists:reverse(Buf_7), Smod2b),
    Sst2 = xa_stream_add_ir(Opt, 4194304, Sst),
    Smod3 = xa_cmod_upd(Smod2b, ':code', nil),
    al_cons(Smod3, Sst2).

%% Build a signature-only function header map (checking for duplicate names) for parallel per-function AIR verification.
xa_air_build_fn_hdr_map_loop(Fns, Fm, Errs) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(Fm, Errs);
        false ->
            F = al_car(Fns),
            Nm = xa_air_fn_name(F),
            Stub = xa_air_mk_fn(
                Nm,
                xa_air_fn_params(F),
                xa_air_fn_rets(F),
                xa_air_fn_effects(F),
                xa_air_fn_caps(F),
                al_vec([]),
                #{},
                #{},
                #{},
                xa_air_fn_attrs(F)
            ),
            case (not al_null(xa_sb_get(Nm, Fm))) of
                true -> xa_air_build_fn_hdr_map_loop(al_cdr(Fns), Fm, al_cons(("Duplicate AIR function: " ++ Nm), Errs));
                false -> xa_air_build_fn_hdr_map_loop(al_cdr(Fns), xa_sb_put(Nm, Stub, Fm), Errs)
            end
    end.

%% Concatenate a vector of worker-produced function lists back into a single flat list in chunk order.
xa_air_par_flatten_vec(V, Idx, AccRev) ->
    case (Idx >= al_len(V)) of
        true -> lists:reverse(AccRev);
        false -> xa_air_par_flatten_vec(V, al_wrap((Idx + 1)), xa_rev_prepend(al_at(V, Idx), AccRev))
    end.

%% Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
xa_air_par_vhl_list(Fns, DataKinds, Vctx, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Afn1 = xa_air_opt_h_fn(al_car(Fns)),
            _Vr1 = case (Vctx =:= nil orelse Vctx =:= []) of
                true -> nil;
                false ->
                    Vr = xa_air_v_verify_fn_opts(Afn1, al_nth(0, Vctx), al_nth(1, Vctx), al_nth(2, Vctx), nil),
                    case al_null(al_car(Vr)) of
                        true -> error(xa_air_drv_join_errs(al_nth(1, Vr), ""));
                        false -> nil
                    end
            end,
            Afn2 = xa_air_h2l_fn_with_data(Afn1, DataKinds),
            Afn3 = xa_air_opt_l_fn(Afn2),
            xa_air_par_vhl_list(al_cdr(Fns), DataKinds, Vctx, al_cons(Afn3, Acc))
    end.

%% Parallel worker entrypoint running H-opt -> verify -> H2L -> L-opt on one slice of AIR functions.
xa_air_par_vhl_chunk(Task) ->
    Fns = al_nth(1, Task),
    DataKinds = al_nth(2, Task),
    Vctx = al_nth(3, Task),
    xa_air_par_vhl_list(Fns, DataKinds, Vctx, nil).

%% Worker inner loop verifying AIR-L functions (when `vctx` is set) and compiling them to x86-64 IR/bytes.
xa_air_par_opt_compile_chunk_loop(Funcs, FnLblMap, DataMap, Vctx, Mod, FastRaP, Sst, Sdefs, Target) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Afn = al_car(Funcs),
            _Vr = case (Vctx =:= nil orelse Vctx =:= []) of
                true -> nil;
                false ->
                    Vr = xa_air_v_verify_fn_opts(Afn, al_nth(0, Vctx), al_nth(1, Vctx), al_nth(2, Vctx), nil),
                    case al_null(al_car(Vr)) of
                        true -> error(xa_air_drv_join_errs(al_nth(1, Vr), ""));
                        false -> nil
                    end
            end,
            Res = xa_be_x64_compile_fn_with_tgt(Afn, FnLblMap, DataMap, Mod, FastRaP, nil, Target),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Opt = case al_truthy(xa_cmod_sandbox_p(NewMod)) of
                        true -> xa_peephole_for_mod(IrList, NewMod);
                        false -> xa_peephole_o2(IrList)
                    end,
                    Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
                    Nsst = al_car(Streamed),
                    Nsdefs = al_cdr(Streamed),
                    xa_air_par_opt_compile_chunk_loop(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        Vctx,
                        xa_par_reset_code(NewMod),
                        FastRaP,
                        Nsst,
                        Nsdefs,
                        Target
                    )
            end
    end.

%% Parallel worker entrypoint combining optional AIR-L verification with x86-64 backend compilation into a packed chunk.
xa_air_par_opt_compile_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    Vctx = al_nth(5, Task),
    FastRaP = al_nth(6, Task),
    M0 = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    Target = xa_air_ra_target_x64(),
    Res = xa_air_par_opt_compile_chunk_loop(
        ChunkFuncs,
        FnLblMap,
        DataMap,
        Vctx,
        M0,
        FastRaP,
        xa_stream_new(0, nil),
        nil,
        Target
    ),
    Mf = al_car(Res),
    Csst = al_nth(1, Res),
    Sdefs = al_nth(2, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        Sdefs,
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf)
    ].

%% Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
xa_air_split_chunks_loop(Items, K, Nworkers, Q, R, Id0, IdStep, A1, A2, A3, A4, A5, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ck = (Q + case (K < R) of
    true -> 1;
    false -> 0
end),
            Pr = xa_take_drop(Items, Ck, nil),
            Task = [(Id0 + ((K + 1) * IdStep)), al_car(Pr), A1, A2, A3, A4, A5],
            xa_air_split_chunks_loop(
                al_cdr(Pr),
                (K + 1),
                Nworkers,
                Q,
                R,
                Id0,
                IdStep,
                A1,
                A2,
                A3,
                A4,
                A5,
                al_cons(Task, Acc)
            )
    end.

%% Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
xa_air_par_lower_chunk(Task) ->
    BaseDid = al_nth(0, Task),
    ChunkDefs = al_nth(1, Task),
    FnSigs = al_nth(2, Task),
    TopFn = al_nth(3, Task),
    PureCloP = al_nth(4, Task),
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, PureCloP, nil, nil, TopFn),
    xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil).

%% Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
xa_air_merge_lower_chunks(ResVec, Idx, FaccRev, DaccRev) ->
    case (Idx >= al_len(ResVec)) of
        true -> al_cons(lists:reverse(FaccRev), lists:reverse(DaccRev));
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> error(al_cdr(Cr));
                false ->
                    Payload = al_cdr(Cr),
                    xa_air_merge_lower_chunks(
                        ResVec,
                        al_wrap((Idx + 1)),
                        xa_rev_prepend(al_car(Payload), FaccRev),
                        xa_rev_prepend(al_cdr(Payload), DaccRev)
                    )
            end
    end.

%% Scan top-level forms and lower definitions in 8-way parallel into AIR-H, optionally running cross-function effect fixpoint.
xa_air_par_lower_mod_opts(Rforms, TopFn, FixEffP) ->
    Sr = xa_air_l_scan_top_loop(Rforms, #{}, nil, nil, TopFn),
    case al_truthy(xa_air_err_p(Sr)) of
        true -> error(al_cdr(Sr));
        false ->
            FnSigs = al_nth(0, al_cdr(Sr)),
            Defs = al_nth(1, al_cdr(Sr)),
            NDefs = xa_list_len(Defs),
            Nworkers = 8,
            Qd = al_div(NDefs, Nworkers),
            Rd = al_mod(NDefs, Nworkers),
            Tasks = xa_air_split_chunks_loop(Defs, 0, Nworkers, Qd, Rd, 0, 1000000, FnSigs, TopFn, nil, nil, nil, nil),
            ResVec = pmap_vec(fun xa_air_par_lower_chunk/1, Tasks),
            Mpr = xa_air_merge_lower_chunks(ResVec, 0, nil, nil),
            al_cons(case al_truthy(FixEffP) of
    true -> xa_air_l_fix_effects(al_car(Mpr));
    false -> al_car(Mpr)
end, al_cdr(Mpr))
    end.

%% Scan a compiled module (`cmod0`) directly and lower definitions in 8-way parallel into AIR-H with optional effect fixpoint.
xa_air_par_lower_cmod_opts(Cmod0, TopFn, FixEffP) ->
    Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
    case al_truthy(xa_air_err_p(Sr)) of
        true -> error(al_cdr(Sr));
        false ->
            FnSigs = al_nth(0, al_cdr(Sr)),
            Defs = al_nth(1, al_cdr(Sr)),
            PureCloP = xa_air_l_cmod_pure_clo_p(Cmod0, true),
            NDefs = xa_list_len(Defs),
            Nworkers = 8,
            Qd = al_div(NDefs, Nworkers),
            Rd = al_mod(NDefs, Nworkers),
            Tasks = xa_air_split_chunks_loop(
                Defs,
                0,
                Nworkers,
                Qd,
                Rd,
                0,
                1000000,
                FnSigs,
                TopFn,
                PureCloP,
                nil,
                nil,
                nil
            ),
            ResVec = pmap_vec(fun xa_air_par_lower_chunk/1, Tasks),
            Mpr = xa_air_merge_lower_chunks(ResVec, 0, nil, nil),
            al_cons(case al_truthy(FixEffP) of
    true -> xa_air_l_fix_effects(al_car(Mpr));
    false -> al_car(Mpr)
end, al_cdr(Mpr))
    end.

%% Parallel AIR-H module lowering wrapper with cross-function effect fixpoint enabled.
xa_air_par_lower_mod(Rforms, TopFn) ->
    xa_air_par_lower_mod_opts(Rforms, TopFn, true).

%% Partition definitions into 8 fused worker tasks carrying disjoint code IDs and data-label ID ranges.
xa_air_rr_build_fused_loop(Bmap, K, Nworkers, Id0, Cmodp, FnSigs, FnLblMap0, TopFn, Prof, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Task = [
                K,
                (Id0 + ((K + 1) * 10000000)),
                ((K + 1) * 1000000),
                lists:reverse(xa_sb_get_val(K, Bmap)),
                Cmodp,
                FnSigs,
                FnLblMap0,
                TopFn,
                Prof
            ],
            xa_air_rr_build_fused_loop(
                Bmap,
                al_wrap((K + 1)),
                Nworkers,
                Id0,
                Cmodp,
                FnSigs,
                FnLblMap0,
                TopFn,
                Prof,
                al_cons(Task, Acc)
            )
    end.

%% Partition definitions round-robin into fused parallel worker tasks with disjoint ID ranges.
xa_air_split_fused_chunks_loop(Items, K, Nworkers, Q, R, Id0, Cmodp, FnSigs, FnLblMap0, TopFn, Prof, Acc) ->
    Bmap = xa_air_rr_deal_loop(Items, 0, Nworkers, #{}),
    xa_air_rr_build_fused_loop(Bmap, 0, Nworkers, Id0, Cmodp, FnSigs, FnLblMap0, TopFn, Prof, nil).

%% Inner loop of a fused worker: H-opt -> H2L -> L-opt -> optional prof-fid -> x86-64 codegen -> peephole -> stream.
xa_air_par_fused_chunk_loop(Hfuncs, DataKinds, Funs, TopFn, Prof, FnLblMap, DataMap, Mod, Sst, Sdefs, Target) ->
    case (Hfuncs =:= nil orelse Hfuncs =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Afn1 = xa_air_opt_h_fn(al_car(Hfuncs)),
            Afn2 = xa_air_h2l_fn_with_data(Afn1, DataKinds),
            Afn3 = xa_air_opt_l_fn(Afn2),
            Afn4 = case (Prof =:= nil orelse Prof =:= []) of
                true -> Afn3;
                false -> xa_air_attach_prof_fid_one(Afn3, Funs, TopFn)
            end,
            Res = xa_be_x64_compile_fn_with_tgt(Afn4, FnLblMap, DataMap, Mod, nil, nil, Target),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Opt = case al_truthy(xa_cmod_sandbox_p(NewMod)) of
                        true -> xa_peephole_for_mod(IrList, NewMod);
                        false -> xa_peephole_o2(IrList)
                    end,
                    Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
                    Nsst = al_car(Streamed),
                    Nsdefs = al_cdr(Streamed),
                    xa_air_par_fused_chunk_loop(
                        al_cdr(Hfuncs),
                        DataKinds,
                        Funs,
                        TopFn,
                        Prof,
                        FnLblMap,
                        DataMap,
                        xa_par_reset_code(NewMod),
                        Nsst,
                        Nsdefs,
                        Target
                    )
            end
    end.

%% Fused 8-way worker performing lowering, lifted-lambda registration, H/L optimization, and x86-64 codegen in one pass.
xa_air_par_fused_chunk(Task) ->
    K = al_nth(0, Task),
    BaseId = al_nth(1, Task),
    BaseDid = al_nth(2, Task),
    ChunkDefs = al_nth(3, Task),
    Cmodp = al_nth(4, Task),
    FnSigs = al_nth(5, Task),
    FnLblMap0 = al_nth(6, Task),
    TopFn = al_nth(7, Task),
    Prof = al_nth(8, Task),
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, xa_air_l_cmod_pure_clo_p(Cmodp, true), nil, nil, TopFn),
    Lr = xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false ->
            Hfuncs = al_car(al_cdr(Lr)),
            ChunkData = al_cdr(al_cdr(Lr)),
            DataMap = xa_air_build_data_map_loop(ChunkData, #{}),
            DataKinds = xa_air_h2l_build_data_kinds(ChunkData, #{}),
            Objpfx = xa_cat3("_c", al_str(K), "_"),
            FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs, FnLblMap0, Objpfx, 0),
            M0a = xa_cmod_upd(
                Cmodp,
                ':code',
                nil,
                ':cold',
                nil,
                ':id',
                BaseId,
                ':lams',
                nil,
                ':symord',
                nil,
                ':strord',
                nil,
                ':bigord',
                nil,
                ':quos',
                nil,
                ':data',
                nil
            ),
            M0 = xa_cmod_upd(
                M0a,
                ':data',
                xa_air_emit_lam_clos_loop(Hfuncs, FnLblMap, TopFn, FnLblMap0, xa_cmod_xcmdata(M0a))
            ),
            Target = xa_air_ra_target_x64(),
            Res = xa_air_par_fused_chunk_loop(
                Hfuncs,
                DataKinds,
                xa_cmod_xcmfuns(M0),
                TopFn,
                Prof,
                FnLblMap,
                DataMap,
                M0,
                xa_stream_new(0, nil),
                nil,
                Target
            ),
            Mf = al_car(Res),
            Csst = al_nth(1, Res),
            Sdefs = al_nth(2, Res),
            Cpos0 = al_car(Csst),
            Cpad = xa_align16_pad(Cpos0),
            Cpos = al_wrap((Cpos0 + Cpad)),
            Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
            Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
            [
                Cpos,
                al_nth(0, Packed),
                al_nth(1, Packed),
                al_nth(2, Packed),
                Sdefs,
                xa_cmod_xcmcold(Mf),
                xa_cmod_xcmsymord(Mf),
                xa_cmod_xcmstrord(Mf),
                xa_cmod_xcmbigord(Mf),
                xa_cmod_xcmquos(Mf),
                xa_cmod_xcmdata(Mf)
            ]
    end.

%% Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
xa_air_top_fn_p(Fname, TopFn, Funs) ->
    case (Fname =:= TopFn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_null(xa_sb_get(Fname, Funs)) of
                true ->
                    begin
                        Pfx = ("__air_lam_" ++ (TopFn ++ "_")),
                        Pl = al_len(Pfx),
                        ((al_len(Fname) >= Pl) andalso (al_sub(Fname, 0, Pl) =:= Pfx))
                    end;
                false -> nil
            end
    end.

%% Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
xa_air_split_top_fn(Funcs, TopFn, Funs, NonAcc, TopAcc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(lists:reverse(NonAcc), lists:reverse(TopAcc));
        false ->
            Afn = al_car(Funcs),
            case al_truthy(xa_air_top_fn_p(xa_air_fn_name(Afn), TopFn, Funs)) of
                true -> xa_air_split_top_fn(al_cdr(Funcs), TopFn, Funs, NonAcc, al_cons(Afn, TopAcc));
                false -> xa_air_split_top_fn(al_cdr(Funcs), TopFn, Funs, al_cons(Afn, NonAcc), TopAcc)
            end
    end.

%% Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
xa_air_split_top_defs(Defs, TopFn, NonAcc, TopAcc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(lists:reverse(NonAcc), lists:reverse(TopAcc));
        false ->
            D = al_car(Defs),
            case (al_nth(0, D) =:= TopFn) of
                true -> xa_air_split_top_defs(al_cdr(Defs), TopFn, NonAcc, al_cons(D, TopAcc));
                false -> xa_air_split_top_defs(al_cdr(Defs), TopFn, al_cons(D, NonAcc), TopAcc)
            end
    end.

%% Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
xa_air_compile_top_irs(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Cmod, lists:reverse(Acc));
        false ->
            Res = xa_be_x64_compile_fn_opts(
                al_car(Funcs),
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                (not al_null(xa_cmod_sandbox_p(Cmod)))
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewCmod = al_nth(1, Payload),
                    xa_air_compile_top_irs(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        xa_cmod_upd(NewCmod, ':code', nil),
                        FastRaP,
                        al_cons(xa_peephole_for_mod(IrList, NewCmod), Acc)
                    )
            end
    end.

%% Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
xa_air_stream_irs(Irs, Sst) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Sst;
        false -> xa_air_stream_irs(al_cdr(Irs), xa_stream_add_fn_ir(al_car(Irs), 4194304, Sst))
    end.

%% Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
xa_air_merge_chunk_cmod(Cres, Mod) ->
    Csyms = al_nth(6, Cres),
    Cstrs = al_nth(7, Cres),
    Cbigs = al_nth(8, Cres),
    xa_cmod_upd(
        Mod,
        ':code',
        nil,
        ':cold',
        xa_append_fast(al_nth(5, Cres), xa_cmod_xcmcold(Mod)),
        ':id',
        (xa_cmod_xcmid(Mod) + 10000000),
        ':syms',
        xa_par_merge_intern_map(Csyms, xa_cmod_xcmsyms(Mod)),
        ':symord',
        xa_append_fast(Csyms, xa_cmod_xcmsymord(Mod)),
        ':strs',
        xa_par_merge_intern_map(Cstrs, xa_cmod_xcmstrs(Mod)),
        ':strord',
        xa_append_fast(Cstrs, xa_cmod_xcmstrord(Mod)),
        ':bigs',
        xa_par_merge_intern_map(Cbigs, xa_cmod_xcmbigs(Mod)),
        ':bigord',
        xa_append_fast(Cbigs, xa_cmod_xcmbigord(Mod)),
        ':quos',
        xa_append_fast(al_nth(9, Cres), xa_cmod_xcmquos(Mod)),
        ':data',
        xa_append_fast(al_nth(10, Cres), xa_cmod_xcmdata(Mod))
    ).

%% Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
xa_air_append_chunk_code(Cres, Vbase, Sst) ->
    Pos0 = al_car(Sst),
    Pad0 = xa_align16_pad(Pos0),
    Pos0a = al_wrap((Pos0 + Pad0)),
    Acc0a = xa_push_nops(Pad0, al_nth(2, Sst)),
    Cpos = al_nth(0, Cres),
    Plen = al_nth(1, Cres),
    Pvec = al_nth(2, Cres),
    Rels = al_nth(3, Cres),
    Sdefs = al_nth(4, Cres),
    Cvbase = al_wrap((Vbase + Pos0a)),
    Gtbl1 = xa_par_shift_defs(Sdefs, Cvbase, al_nth(1, Sst)),
    Acc1 = case (Plen =:= 0) of
        true -> Acc0a;
        false -> al_cons(al_vec([Pvec, Plen, Rels, Cvbase]), Acc0a)
    end,
    [al_wrap((Pos0a + Cpos)), Gtbl1, Acc1].

%% Full x86-64 AIR-to-ELF64 compiler choosing fused parallel, split parallel-verified, or sequential pipelines with full flags.
% !caps: (!jit !io !try)
xa_compile_air_to_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    Cmod0 = xa_air_prep_cmod(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod0)) + xa_list_len(xa_cmod_xcmtops(Cmod0)))),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Sb = xa_cmod_sandbox_p(Cmod0),
    VerifyP = case Sb of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_null(xa_cmod_caps(Cmod0)))
    end,
    ParLowerP = ((Sb =:= nil orelse Sb =:= []) andalso (NF0 >= 160)),
    Pfx = xa_rt_stream_prefix(),
    Sst0 = al_car(Pfx),
    Rtdata = al_cdr(Pfx),
    FastRaP = Sb,
    Fpr = case (al_truthy(ParLowerP) andalso (VerifyP =:= nil orelse VerifyP =:= [])) of
        true ->
            Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
            case al_truthy(xa_air_err_p(Sr)) of
                true -> error(al_cdr(Sr));
                false ->
                    FnSigs = al_nth(0, al_cdr(Sr)),
                    DSp = xa_air_split_top_defs(al_nth(1, al_cdr(Sr)), TopFn, nil, nil),
                    Defs = al_car(DSp),
                    TopDefs = al_cdr(DSp),
                    NDefs = xa_list_len(Defs),
                    Nworkers = 8,
                    Qd = al_div(NDefs, Nworkers),
                    Rd = al_mod(NDefs, Nworkers),
                    Cmodp = xa_par_preintern_loop(
                        xa_cmod_xcmtops(Cmod0),
                        xa_par_preintern_defuns(xa_cmod_xcmfunord(Cmod0), Cmod0)
                    ),
                    Cmodw = xa_air_strip_cmod_worker(Cmodp, Prof),
                    Id0 = xa_cmod_xcmid(Cmodp),
                    Tasks = xa_air_split_fused_chunks_loop(
                        Defs,
                        0,
                        Nworkers,
                        Qd,
                        Rd,
                        Id0,
                        Cmodw,
                        FnSigs,
                        FnLblMap0,
                        TopFn,
                        Prof,
                        nil
                    ),
                    ResVec = pmap_vec(fun xa_air_par_fused_chunk/1, Tasks),
                    TopCres = case (TopDefs =:= nil orelse TopDefs =:= []) of
                        true -> nil;
                        false ->
                            xa_air_par_fused_chunk(
                                [
                                    Nworkers,
                                    (Id0 + ((Nworkers + 1) * 10000000)),
                                    ((Nworkers + 1) * 1000000),
                                    TopDefs,
                                    Cmodw,
                                    FnSigs,
                                    FnLblMap0,
                                    TopFn,
                                    Prof
                                ]
                            )
                    end,
                    Pos0 = al_car(Sst0),
                    Pad0 = xa_align16_pad(Pos0),
                    Pos0a = al_wrap((Pos0 + Pad0)),
                    Acc0a = xa_push_nops(Pad0, al_nth(2, Sst0)),
                    Mpr = xa_par_merge_chunks_opts(
                        ResVec,
                        0,
                        Cmodp,
                        4194304,
                        Pos0a,
                        al_nth(1, Sst0),
                        Acc0a,
                        xa_cmod_xcmcold(Cmodp),
                        xa_cmod_xcmsyms(Cmodp),
                        xa_cmod_xcmsymord(Cmodp),
                        xa_cmod_xcmstrs(Cmodp),
                        xa_cmod_xcmstrord(Cmodp),
                        xa_cmod_xcmbigs(Cmodp),
                        xa_cmod_xcmbigord(Cmodp),
                        xa_cmod_xcmquos(Cmodp),
                        xa_cmod_xcmdata(Cmodp),
                        true
                    ),
                    Cm1 = case (TopCres =:= nil orelse TopCres =:= []) of
                        true -> al_car(Mpr);
                        false -> xa_air_merge_chunk_cmod(TopCres, al_car(Mpr))
                    end,
                    [
                        Cm1,
                        al_cdr(Mpr),
                        case (TopCres =:= nil orelse TopCres =:= []) of
                            true -> nil;
                            false -> chunk
                        end,
                        TopCres
                    ]
            end;
        false ->
            Lres = case al_truthy(ParLowerP) of
                true ->
                    Pr = xa_air_par_lower_cmod_opts(Cmod0, TopFn, VerifyP),
                    [nil, al_car(Pr), al_cdr(Pr)];
                false ->
                    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
                    case al_truthy(xa_air_err_p(Lr)) of
                        true -> error(al_cdr(Lr));
                        false ->
                            Hm = al_cdr(Lr),
                            [Hm, xa_air_mod_funcs(Hm), xa_air_mod_data(Hm)]
                    end
            end,
            Hmod = al_nth(0, Lres),
            Hfuncs0 = al_nth(1, Lres),
            ModData = al_nth(2, Lres),
            NAirFns = xa_list_len(Hfuncs0),
            FnLblMap = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
            Cmod0b = xa_air_emit_lam_clos(Hfuncs0, FnLblMap, TopFn, Cmod0),
            DataMap = xa_air_build_data_map_loop(ModData, #{}),
            case ((Sb =:= nil orelse Sb =:= []) andalso (al_truthy(ParLowerP) orelse (NAirFns >= 160))) of
                true ->
                    ModAttrs = case al_truthy(VerifyP) of
                        true -> ["target-independent"];
                        false -> nil
                    end,
                    VDataMap = case al_truthy(VerifyP) of
                        true ->
                            DmRes = xa_air_v_build_data_map(ModData, #{}, nil),
                            case al_null(al_cdr(DmRes)) of
                                true -> al_car(DmRes);
                                false -> error(xa_air_drv_join_errs(lists:reverse(al_cdr(DmRes)), ""))
                            end;
                        false -> nil
                    end,
                    DataKinds = xa_air_h2l_build_data_kinds(ModData, #{}),
                    VctxH = case al_truthy(VerifyP) of
                        true ->
                            FmRes = xa_air_build_fn_hdr_map_loop(Hfuncs0, #{}, nil),
                            case al_null(al_cdr(FmRes)) of
                                true -> [ModAttrs, al_car(FmRes), VDataMap];
                                false -> error(xa_air_drv_join_errs(lists:reverse(al_cdr(FmRes)), ""))
                            end;
                        false -> nil
                    end,
                    Nworkers_1 = 8,
                    Q = al_div(NAirFns, Nworkers_1),
                    R = al_mod(NAirFns, Nworkers_1),
                    TVhl = xa_air_split_chunks_loop(Hfuncs0, 0, Nworkers_1, Q, R, 0, 1, DataKinds, VctxH, nil, nil, nil, nil),
                    Lfuncs0 = begin
                        Lf0 = xa_air_par_flatten_vec(pmap_vec(fun xa_air_par_vhl_chunk/1, TVhl), 0, nil),
                        case al_truthy(VerifyP) of
                            true -> xa_air_l_fix_effects(Lf0);
                            false -> Lf0
                        end
                    end,
                    Lfuncs = case (Prof =:= nil orelse Prof =:= []) of
                        true -> Lfuncs0;
                        false -> xa_air_attach_prof_fids_loop(Lfuncs0, xa_cmod_xcmfuns(Cmod0b), TopFn, nil)
                    end,
                    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
                    Vctx = case al_truthy(VerifyP) of
                        true ->
                            LfmRes = xa_air_build_fn_hdr_map_loop(Lfuncs, #{}, nil),
                            case al_null(al_cdr(LfmRes)) of
                                true -> [ModAttrs, al_car(LfmRes), VDataMap];
                                false -> error(xa_air_drv_join_errs(lists:reverse(al_cdr(LfmRes)), ""))
                            end;
                        false -> nil
                    end,
                    Cmodp_1 = xa_air_preintern_data_loop(ModData, Cmod0b),
                    Cmodw_1 = xa_air_strip_cmod_worker(Cmodp_1, Prof),
                    Id0_1 = xa_cmod_xcmid(Cmodp_1),
                    NMain = xa_list_len(al_car(FSp)),
                    Qm = al_div(NMain, Nworkers_1),
                    Rm = al_mod(NMain, Nworkers_1),
                    Tasks_1 = xa_air_split_chunks_loop(
                        al_car(FSp),
                        0,
                        Nworkers_1,
                        Qm,
                        Rm,
                        Id0_1,
                        10000000,
                        Cmodw_1,
                        FnLblMap,
                        DataMap,
                        Vctx,
                        FastRaP,
                        nil
                    ),
                    ResVec_1 = pmap_vec(fun xa_air_par_opt_compile_chunk/1, Tasks_1),
                    TopCres_1 = case al_null(al_cdr(FSp)) of
                        true -> nil;
                        false -> xa_air_par_opt_compile_chunk([(Id0_1 + ((Nworkers_1 + 1) * 10000000)), al_cdr(FSp), Cmodw_1, FnLblMap, DataMap, Vctx, FastRaP])
                    end,
                    Pos0_1 = al_car(Sst0),
                    Pad0_1 = xa_align16_pad(Pos0_1),
                    Pos0a_1 = al_wrap((Pos0_1 + Pad0_1)),
                    Acc0a_1 = xa_push_nops(Pad0_1, al_nth(2, Sst0)),
                    Mpr_1 = xa_par_merge_chunks_opts(
                        ResVec_1,
                        0,
                        Cmodp_1,
                        4194304,
                        Pos0a_1,
                        al_nth(1, Sst0),
                        Acc0a_1,
                        xa_cmod_xcmcold(Cmodp_1),
                        xa_cmod_xcmsyms(Cmodp_1),
                        xa_cmod_xcmsymord(Cmodp_1),
                        xa_cmod_xcmstrs(Cmodp_1),
                        xa_cmod_xcmstrord(Cmodp_1),
                        xa_cmod_xcmbigs(Cmodp_1),
                        xa_cmod_xcmbigord(Cmodp_1),
                        xa_cmod_xcmquos(Cmodp_1),
                        xa_cmod_xcmdata(Cmodp_1),
                        true
                    ),
                    Cm1_1 = case (TopCres_1 =:= nil orelse TopCres_1 =:= []) of
                        true -> al_car(Mpr_1);
                        false -> xa_air_merge_chunk_cmod(TopCres_1, al_car(Mpr_1))
                    end,
                    [
                        Cm1_1,
                        al_cdr(Mpr_1),
                        case (TopCres_1 =:= nil orelse TopCres_1 =:= []) of
                            true -> nil;
                            false -> chunk
                        end,
                        TopCres_1
                    ];
                false ->
                    NoInl = (not (Prof =:= nil orelse Prof =:= [])),
                    Lmod = case al_truthy(VerifyP) of
                        true -> xa_air_opt_verify_hmod_opts(Sb, Hmod, NoInl);
                        false -> xa_air_opt_compile_hmod_opts(nil, Hmod, NoInl)
                    end,
                    Lfuncs0_1 = xa_air_mod_funcs(Lmod),
                    Lfuncs_1 = case (Prof =:= nil orelse Prof =:= []) of
                        true -> Lfuncs0_1;
                        false -> xa_air_attach_prof_fids_loop(Lfuncs0_1, xa_cmod_xcmfuns(Cmod0b), TopFn, nil)
                    end,
                    FSp_1 = xa_air_split_top_fn(Lfuncs_1, TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
                    Mpr_2 = xa_air_compile_fns_loop(al_car(FSp_1), FnLblMap, DataMap, Cmod0b, FastRaP, Sst0),
                    Tpr = xa_air_compile_top_irs(al_cdr(FSp_1), FnLblMap, DataMap, al_car(Mpr_2), FastRaP, nil),
                    [
                        al_car(Tpr),
                        al_cdr(Mpr_2),
                        case al_null(al_cdr(Tpr)) of
                            true -> nil;
                            false -> irs
                        end,
                        al_cdr(Tpr)
                    ]
            end
    end,
    Cmod1 = xa_cmod_upd(al_nth(0, Fpr), ':code', nil),
    Sst1 = al_nth(1, Fpr),
    TopKind = al_nth(2, Fpr),
    TopVal = al_nth(3, Fpr),
    HmodIr = xa_emit_stdlib_hooks_in(Cmod1),
    Hpr = xa_stream_flush_mod(HmodIr, 4194304, Sst1),
    Ipr = xa_air_compile_init_program(al_car(Hpr), TopFn, al_cdr(Hpr)),
    Modf = al_car(Ipr),
    SstInit = al_cdr(Ipr),
    Sstf = case (TopKind =:= chunk) of
        true -> xa_air_append_chunk_code(TopVal, 4194304, SstInit);
        false -> case (TopKind =:= irs) of
            true -> xa_air_stream_irs(TopVal, SstInit);
            false -> SstInit
        end
    end,
    Udata = xa_build_user_data(Modf),
    xa_stream_finish_elf(Sstf, Rtdata, Udata, 180224).

%% x86-64 AIR-to-ELF64 entrypoint with caps, shaking, purity, `-O2`, contracts, and `--trace` (profiling off).
% !caps: (!jit !io !try)
xa_compile_air_to_elf_full(Forms, CapsStr, Shk, Pure, O2, Contracts, TraceFn) ->
    xa_compile_air_to_elf_full_prof(Forms, CapsStr, Shk, nil, Pure, O2, Contracts, TraceFn).

%% Default x86-64 AIR-to-ELF64 packed-binary entrypoint (`--caps all`, pure, `-O1`).
% !caps: (!jit !io !try)
xa_compile_air_to_elf_packed(Forms) ->
    xa_compile_air_to_elf_full(Forms, "all", nil, true, nil, nil, nil).

%% Emit minimal static runtime `.data` symbols (`rt_str_empty`, `rt_val_empty_str`, `rt_val_t`) for M4a ELF binaries.
xa_air_m4a_rt_data() ->
    lists:reverse(begin
    _Th1 = xa_asm(nil, align8(), label("m4a_str_t_raw"), ascii("t"), zero_bytes(7)),
    _Th2 = xa_rt_data_cstr("m4a_fl_dashdash", "--", _Th1),
    _Th3 = xa_rt_data_cstr("m4a_fl_gcsize", "--gc-size", _Th2),
    _Th4 = xa_rt_data_cstr("m4a_fl_gcs", "-s", _Th3),
    _Th5 = xa_rt_data_cstr("m4a_fl_call", "--call", _Th4),
    _Th6 = xa_rt_data_cstr("m4a_fl_profile", "--profile", _Th5),
    _Th7 = xa_rt_data_cstr("m4a_fl_profjson", "--profile-json", _Th6),
    _Th8 = xa_air_m4b_data_tstr("m4a_msg_nl", "\n", _Th7),
    _Th9 = xa_air_m4b_data_tstr("m4a_msg_bad_call", "Unknown exported function", _Th8),
    _Th10 = xa_air_m4b_data_tstr("m4a_msg_bad_cli", "Invalid CLI option\n", _Th9),
    _Th11 = xa_rt_data_q("rt_cli_envp", 0, _Th10),
    _Th12 = xa_rt_data_q("m4a_opt_call_cstr", 0, _Th11),
    _Th13 = xa_rt_data_q("m4a_opt_profile", 0, _Th12),
    _Th14 = xa_rt_data_q("m4a_opt_profjson", 0, _Th13),
    xa_asm_m4a_tail(_Th14)
end).

%% Append the M4a static GC-root region (`rt_str_empty`, `rt_val_empty_str`, `m4a_static_roots_start`, `rt_val_t`).
xa_asm_m4a_tail(Acc) ->
    xa_asm(
        Acc,
        align8(),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("rt_val_empty_str"),
        quad_data(7),
        label("m4a_static_roots_start"),
        label("rt_val_t"),
        quad_data(7)
    ).

%% Emit the minimal M4a `_start` bootstrap (parsing `-s`/`--gc-size`, mmap TC+nursery, init, exit) and `rt_gc_entry`.
xa_air_m4a_trampoline_ir() ->
    lists:reverse(xa_asm(
    nil,
    label("_start"),
    mov_rm(14, 4, 0),
    lea_rm(15, 4, 8),
    mov_rr(2, 14),
    add_ri(2, 1),
    shl_ri(2, 3),
    add_rr(2, 15),
    mov_ripr("rt_cli_envp", 2),
    and_ri(4, -16),
    mov_ri(3, 4194304),
    mov_ri(8, 1),
    label(".Lm4a_arg_lp"),
    cmp_rr(8, 14),
    jcc("ge", ".Lm4a_arg_dn"),
    mov_rx64(9, 15, 8),
    cmp_ri(9, 0),
    jcc("e", ".Lm4a_arg_dn"),
    mov_rr(7, 9),
    lea_rip(6, "m4a_fl_dashdash"),
    call("m4a_cstr_eq"),
    cmp_ri(0, 0),
    jcc("ne", ".Lm4a_arg_dn"),
    mov_rr(7, 9),
    lea_rip(6, "m4a_fl_profile"),
    call("m4a_cstr_eq"),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_arg_pj"),
    mov_ri(0, 1),
    mov_ripr("m4a_opt_profile", 0),
    jmp(".Lm4a_arg_nx"),
    label(".Lm4a_arg_pj"),
    mov_rr(7, 9),
    lea_rip(6, "m4a_fl_profjson"),
    call("m4a_cstr_eq"),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_arg_cl"),
    mov_ri(0, 1),
    mov_ripr("m4a_opt_profile", 0),
    mov_ripr("m4a_opt_profjson", 0),
    jmp(".Lm4a_arg_nx"),
    label(".Lm4a_arg_cl"),
    mov_rr(7, 9),
    lea_rip(6, "m4a_fl_call"),
    call("m4a_cstr_eq"),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_arg_gc"),
    add_ri(8, 1),
    cmp_rr(8, 14),
    jcc("ge", ".Lm4a_bad_cli"),
    mov_rx64(0, 15, 8),
    mov_ripr("m4a_opt_call_cstr", 0),
    jmp(".Lm4a_arg_nx"),
    label(".Lm4a_arg_gc"),
    mov_rr(7, 9),
    lea_rip(6, "m4a_fl_gcsize"),
    call("m4a_cstr_eq"),
    cmp_ri(0, 0),
    jcc("ne", ".Lm4a_arg_sz"),
    mov_rr(7, 9),
    lea_rip(6, "m4a_fl_gcs"),
    call("m4a_cstr_eq"),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_arg_nx"),
    label(".Lm4a_arg_sz"),
    add_ri(8, 1),
    cmp_rr(8, 14),
    jcc("ge", ".Lm4a_bad_cli"),
    mov_rx64(9, 15, 8),
    cmp_ri(9, 0),
    jcc("e", ".Lm4a_arg_dn"),
    mov_ri(0, 0),
    mov_ri(1, 0),
    label(".Lm4a_num_lp"),
    movzx_rx8(2, 9, 1),
    sub_ri(2, 48),
    cmp_ri(2, 0),
    jcc("l", ".Lm4a_num_dn"),
    cmp_ri(2, 9),
    jcc("g", ".Lm4a_num_dn"),
    imul_rri(0, 0, 10),
    add_rr(0, 2),
    cmp_ri(0, 1073741824),
    jcc("le", ".Lm4a_num_nx"),
    mov_ri(0, 1073741824),
    label(".Lm4a_num_nx"),
    add_ri(1, 1),
    jmp(".Lm4a_num_lp"),
    label(".Lm4a_num_dn"),
    cmp_ri(1, 0),
    jcc("e", ".Lm4a_arg_nx"),
    cmp_ri(0, 65536),
    jcc("ae", ".Lm4a_num_ok"),
    mov_ri(0, 65536),
    label(".Lm4a_num_ok"),
    add_ri(0, 4095),
    and_ri(0, -4096),
    mov_rr(3, 0),
    label(".Lm4a_arg_nx"),
    add_ri(8, 1),
    jmp(".Lm4a_arg_lp"),
    label(".Lm4a_arg_dn"),
    mov_ri(7, 0),
    mov_ri(6, 131072),
    mov_ri(2, 3),
    mov_ri(10, 34),
    mov_ri(8, -1),
    mov_ri(9, 0),
    mov_ri(0, 9),
    syscall(),
    cmp_ri(0, 0),
    jcc("le", ".Lm4a_oom"),
    mov_rr(14, 0),
    mov_ri(7, 4097),
    mov_rr(6, 14),
    mov_ri(0, 158),
    syscall(),
    cmp_ri(0, 0),
    jcc("l", ".Lm4a_oom"),
    mov_gsr(0, 14),
    mov_ri(7, 0),
    mov_rr(6, 3),
    mov_ri(2, 3),
    mov_ri(10, 34),
    mov_ri(8, -1),
    mov_ri(9, 0),
    mov_ri(0, 9),
    syscall(),
    cmp_ri(0, 0),
    jcc("le", ".Lm4a_oom"),
    mov_rr(2, 0),
    add_rr(2, 3),
    mov_gsr(16, 0),
    mov_gsr(24, 2),
    mov_gsr(32, 3),
    mov_rr(12, 0),
    mov_rr(13, 2),
    mov_rr(0, 4),
    sub_ri(0, 6291456),
    mov_gsr(504, 0),
    lea_rip(0, "m4a_static_roots_start"),
    mov_gsr(280, 0),
    lea_rip(0, "xa_const_globals_end"),
    mov_gsr(288, 0),
    lea_rip(0, "rt_str_empty"),
    add_ri(0, 2),
    mov_ripr("rt_val_empty_str", 0),
    mov_ri(5, 0),
    mov_ri(3, 7),
    mov_ri(14, 7),
    mov_ri(15, 7),
    call("rt_cli_env_telemetry"),
    test_ri(0, 2),
    jcc("e", ".Lm4a_env_noprof"),
    mov_ri(1, 1),
    mov_ripr("m4a_opt_profile", 1),
    mov_ripr("m4a_opt_profjson", 1),
    label(".Lm4a_env_noprof"),
    lea_rip(7, "m4a_str_t_raw"),
    mov_ri(6, 1),
    call("rt_intern_buf"),
    mov_ripr("rt_val_t", 0),
    call("xa_init_program"),
    mov_rrip(0, "m4a_opt_call_cstr"),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_after_call"),
    call("m4a_run_call"),
    label(".Lm4a_after_call"),
    mov_rrip(0, "m4a_opt_profile"),
    mov_rrip(1, "m4a_opt_profjson"),
    or_rr(0, 1),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_exit0"),
    mov_rr(7, 1),
    call("rt_print_profile"),
    label(".Lm4a_exit0"),
    mov_ri(7, 0),
    mov_ri(0, 231),
    syscall(),
    label(".Lm4a_bad_cli"),
    mov_ri(7, 2),
    lea_rip(6, "m4a_msg_bad_cli"),
    add_ri(6, 16),
    mov_ri(2, 19),
    mov_ri(0, 1),
    syscall(),
    mov_ri(7, 2),
    mov_ri(0, 231),
    syscall(),
    label(".Lm4a_oom"),
    mov_ri(7, 1),
    mov_ri(0, 231),
    syscall(),
    label("m4a_cstr_eq"),
    mov_ri(2, 0),
    label(".Lm4a_ce_lp"),
    movzx_rx8(0, 7, 2),
    movzx_rx8(1, 6, 2),
    cmp_rr(0, 1),
    jcc("ne", ".Lm4a_ce_no"),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_ce_yes"),
    add_ri(2, 1),
    jmp(".Lm4a_ce_lp"),
    label(".Lm4a_ce_yes"),
    mov_ri(0, 1),
    ret(),
    label(".Lm4a_ce_no"),
    mov_ri(0, 0),
    ret(),
    label("m4a_run_call"),
    push(5),
    mov_rr(5, 4),
    push_i(0),
    sub_ri(4, 8),
    lea_rip(8, "xa_exports_table"),
    label(".Lm4a_fe_lp"),
    mov_rm(7, 8, 0),
    cmp_ri(7, 0),
    jcc("e", ".Lm4a_fe_miss"),
    mov_rrip(6, "m4a_opt_call_cstr"),
    call("m4a_cstr_eq"),
    cmp_ri(0, 0),
    jcc("ne", ".Lm4a_fe_hit"),
    add_ri(8, 24),
    jmp(".Lm4a_fe_lp"),
    label(".Lm4a_fe_miss"),
    lea_rip(7, "m4a_msg_bad_call"),
    add_ri(7, 2),
    call("rt_fatal_str"),
    label(".Lm4a_fe_hit"),
    mov_rm(0, 8, 16),
    cmp_ri(0, 0),
    jcc("e", ".Lm4a_fe_ar_ok"),
    call("rt_err_arity"),
    label(".Lm4a_fe_ar_ok"),
    mov_rm(10, 8, 8),
    mov_rm(11, 10, 8),
    add_ri(10, 4),
    call_r(11),
    mov_rr(7, 0),
    call("rt_b_format_sexp"),
    mov_ri(7, 1),
    mov_rr(6, 0),
    call("rt_write_cstr"),
    mov_ri(7, 1),
    lea_rip(6, "m4a_msg_nl"),
    add_ri(6, 2),
    call("rt_write_cstr"),
    mov_rr(4, 5),
    pop(5),
    ret(),
    label("rt_gc_entry"),
    push(5),
    mov_rr(5, 4),
    push_i(3),
    push(3),
    push(14),
    push(15),
    call("rt_gc_run"),
    pop(15),
    pop(14),
    pop(3),
    add_ri(4, 8),
    pop(5),
    ret(),
    'xa-air-rt-emit-tail-guard-x64-onto'
)).

%% Peephole-optimize and stream compiled M4a AIR core-runtime IR lists into the streaming assembler.
xa_air_m4a_stream_rt_irs(Irs, Cmod, Sst) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> al_cons(Cmod, Sst);
        false ->
            Opt = xa_peephole_for_mod(al_car(Irs), Cmod),
            Nsst = xa_stream_add_ir(Opt, 4194304, Sst),
            xa_air_m4a_stream_rt_irs(al_cdr(Irs), Cmod, Nsst)
    end.

%% Compile `xa_init_program` for M4a standalone AIR-runtime ELF binaries with odd-slot 16-byte stack alignment.
xa_air_m4a_compile_init_program(Cmod, TopFn, Sst) ->
    Initregs = [3, 14, 15],
    Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, Initregs, 0, nil),
    Qmod0 = xa_cmod_upd(Cmod, ':code', nil, ':cold', nil),
    Rq = xa_init_quotes_loop(lists:reverse(xa_cmod_xcmquos(Qmod0)), Ctx0, Qmod0),
    Ctx2 = al_car(Rq),
    Qmod1 = al_cdr(Rq),
    Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
    Smod0 = xa_cmod_upd(Qmod1, ':code', nil),
    Smod1 = xa_init_syms_loop(lists:reverse(xa_cmod_xcmsymord(Smod0)), Smod0),
    Smod2 = xa_init_bigs_loop(lists:reverse(xa_cmod_xcmbigord(Smod1)), Smod1),
    Symbigcode = lists:reverse(xa_cmod_xcmcode(Smod2)),
    Nslots0 = (3 + xa_fnctx_xfcmaxslot(Ctx2)),
    Nslots = case ((Nslots0 band 1) =:= 0) of
        true -> al_wrap((Nslots0 + 1));
        false -> Nslots0
    end,
    Buf = xa_asm(nil, label("xa_init_program")),
    Buf_1 = xa_rt_pro_with(Nslots, 0, Buf),
    Buf_2 = xa_rev_prepend(Symbigcode, Buf_1),
    Buf_3 = xa_rev_prepend(Quocode, Buf_2),
    Topcode = case al_null(xa_cmod_xcmtops(Smod2)) of
        true -> nil;
        false -> xa_asm(nil, call(("xfn_" ++ TopFn)))
    end,
    Tpr = xa_emit_init_topcode(Topcode, nil, Smod2, Buf_3),
    Smod2b = al_cdr(Tpr),
    Buf_4 = xa_rt_epi_onto(al_car(Tpr)),
    Opt = xa_peephole_for_mod(lists:reverse(Buf_4), Smod2b),
    Sst2 = xa_stream_add_ir(Opt, 4194304, Sst),
    Smod3 = xa_cmod_upd(Smod2b, ':code', nil),
    al_cons(Smod3, Sst2).

%% True if a relocation names a runtime symbol that the minimal M4a image does not define.
xa_air_m4a_missing_rt_label_p(Lbl, Tbl) ->
    (is_list(Lbl) andalso
        (al_len(Lbl) >= 3) andalso
        (al_sub(Lbl, 0, 3) =:= "rt_") andalso
        al_null(xa_lbl_get_val(Lbl, Tbl))).

%% Scan the serial M4a code stream's deferred rel32/RIP-relative references.
xa_air_m4a_missing_code_rt_p(RevCode, Tbl) ->
    case (RevCode =:= nil orelse RevCode =:= []) of
        true -> nil;
        false ->
            Chunk = al_car(RevCode),
            case ((is_list(Chunk) andalso Chunk =/= []) andalso
                al_truthy(xa_air_m4a_missing_rt_label_p(al_car(Chunk), Tbl))) of
                true -> true;
                false -> xa_air_m4a_missing_code_rt_p(al_cdr(RevCode), Tbl)
            end
    end.

%% Include absolute runtime relocations in static closure and export data.
xa_air_m4a_missing_data_rt_p(Data, Tbl) ->
    case (Data =:= nil orelse Data =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Data),
            case ((al_car(Ins) =:= 47) andalso al_truthy(xa_air_m4a_missing_rt_label_p(al_nth(1, Ins), Tbl))) of
                true -> true;
                false -> xa_air_m4a_missing_data_rt_p(al_cdr(Data), Tbl)
            end
    end.

%% Keep the historical small runtime for core-only binaries; link the shared full runtime on demand.
%% Inspect emitted relocations rather than maintaining a separate list of AIR-lowering dependencies.
% !caps: (!jit !try)
xa_air_m4a_finish_elf(Sst, Rtdata, Udata, Cmod, Prof) ->
    Rt = xa_norm_insts(Rtdata),
    User = xa_norm_insts(Udata),
    Tbl = xa_air_m4b_collect_data_lbls(User, xa_air_m4b_collect_data_lbls(Rt, al_nth(1, Sst))),
    case (al_truthy(xa_air_m4a_missing_code_rt_p(al_nth(2, Sst), Tbl)) orelse
        al_truthy(xa_air_m4a_missing_data_rt_p(Rt, Tbl)) orelse
        al_truthy(xa_air_m4a_missing_data_rt_p(User, Tbl))) of
        true -> xa_compile_air_m4b_cmod_elf(Cmod, Prof);
        false -> xa_stream_finish_elf(Sst, Rt, User, 0)
    end.

%% Compile forms into a self-contained M4a x86-64 ELF64 binary, honoring
%% `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
% !caps: (!jit !io !try)
xa_compile_air_m4a_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    Cmod0 = xa_air_prep_cmod_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, true),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    ModData = xa_air_mod_data(Hmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(Hfuncs0, FnLblMap, TopFn, Cmod0),
    DataMap = xa_air_build_data_map_loop(ModData, #{}),
    Sst0 = xa_stream_new(176, nil),
    Sst1 = xa_stream_add_ir(xa_air_m4a_trampoline_ir(), 4194304, Sst0),
    RtMod = xa_air_rt_core_mod("x86-64"),
    RtFnLblMap = xa_air_rt_core_fn_lbl_map(),
    RtRes = xa_be_x64_compile_mod_full_opts(RtMod, RtFnLblMap, Cmod0b, nil, true, nil, nil),
    RtPl = case al_truthy(xa_air_err_p(RtRes)) of
        true -> error(al_cdr(RtRes));
        false -> al_cdr(RtRes)
    end,
    RtIrs = al_nth(0, RtPl),
    Cmod0c = al_nth(1, RtPl),
    Rpr = xa_air_m4a_stream_rt_irs(RtIrs, Cmod0c, Sst1),
    Cmod0d = al_car(Rpr),
    Sst2 = al_cdr(Rpr),
    Rtdata = xa_air_m4a_rt_data(),
    NoInl = ((not (Prof =:= nil orelse Prof =:= [])) orelse (not al_null(xa_cmod_trace_fn(Cmod0)))),
    Lmod = xa_air_opt_compile_hmod_opts(nil, Hmod, NoInl),
    Lfuncs0 = xa_air_mod_funcs(Lmod),
    Lfuncs = case (Prof =:= nil orelse Prof =:= []) of
        true -> Lfuncs0;
        false -> xa_air_attach_prof_fids_loop(Lfuncs0, xa_cmod_xcmfuns(Cmod0d), TopFn, nil)
    end,
    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0d), nil, nil),
    Fpr = xa_air_compile_fns_loop(al_car(FSp), FnLblMap, DataMap, Cmod0d, nil, Sst2),
    Cmod1 = xa_cmod_upd(al_car(Fpr), ':code', nil),
    Sst3 = al_cdr(Fpr),
    Tpr = xa_air_compile_top_irs(al_cdr(FSp), FnLblMap, DataMap, Cmod1, nil, nil),
    Ipr = xa_air_m4a_compile_init_program(al_car(Tpr), TopFn, Sst3),
    Modf = al_car(Ipr),
    Sstf = xa_air_stream_irs(al_cdr(Tpr), al_cdr(Ipr)),
    Udata = xa_build_user_data(Modf),
    xa_air_m4a_finish_elf(Sstf, Rtdata, Udata, Cmod0, Prof).

%% Default-option M4a build (no profiling, contracts, or tracing).
% !caps: (!jit !io !try)
xa_compile_air_m4a_elf_full(Forms, CapsStr, Shk, Pure, O2) ->
    xa_compile_air_m4a_elf_full_prof(Forms, CapsStr, Shk, nil, Pure, O2, nil, nil).

%% Compile forms into a packed shaken M4a AIR-runtime ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_m4a_elf_packed(Forms) ->
    xa_compile_air_m4a_elf_full(Forms, "all", true, true, nil).

%% Compile forms into a hex-encoded M4a AIR-runtime ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_m4a_elf(Forms) ->
    Packed = xa_compile_air_m4a_elf_packed(Forms),
    xa_chunks_to_hex_loop(al_cdr(Packed), nil).

%% Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    xa_be_a64_build_elf_from_air_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn).

%% Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf_full(Forms, CapsStr, Shk, Pure, O2) ->
    xa_be_a64_build_elf_from_air(Forms, CapsStr, Shk, Pure, O2).

%% Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf_packed(Forms) ->
    xa_be_a64_compile_elf_packed(Forms).

%% Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf(Forms) ->
    Packed = xa_compile_air_a64_to_elf_packed(Forms),
    xa_chunks_to_hex_loop(al_cdr(Packed), nil).

%% Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
xa_air_m4b_data_tstr(Lbl, Sval, Acc) ->
    Slen = al_len(Sval),
    Rawlen = (17 + Slen),
    Pad8 = xa_align8_pad(Rawlen),
    Aligned = (Rawlen + Pad8),
    Hdr = ((Aligned * 256) + 16),
    Zpad = (1 + Pad8),
    xa_asm(Acc, align8(), label(Lbl), quad_data(Hdr), quad_data(Slen), ascii(Sval), zero_bytes(Zpad)).

%% Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
xa_air_m4b_data_bclos(Refs, Tbl, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Acc;
        false ->
            Clbl = al_car(Refs),
            Hit = xa_sb_get(Clbl, Tbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_air_m4b_data_bclos(al_cdr(Refs), Tbl, Acc);
                false ->
                    Spec = al_cdr(Hit),
                    Flbl = al_nth(0, Spec),
                    Arity = al_nth(1, Spec),
                    xa_air_m4b_data_bclos(al_cdr(Refs), Tbl, xa_rt_data_bclo(Clbl, Flbl, Arity, Acc))
            end
    end.

%% Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
xa_air_m4b_data_z(Lbl, N, Acc) ->
    xa_asm(Acc, label(Lbl), zero_bytes(N)).

%% Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
xa_air_m4b_rt_data_scalars(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_q("rt_cli_argc", 0, _Th1),
    _Th3 = xa_rt_data_q("rt_cli_argv", 0, _Th2),
    _Th4 = xa_rt_data_q("rt_cli_envp", 0, _Th3),
    _Th5 = xa_rt_data_q("rt_main_stk_limit", 0, _Th4),
    _Th6 = xa_rt_data_q("rt_const_frozen", 0, _Th5),
    _Th7 = xa_rt_data_q("rt_perm_lock", 0, _Th6),
    _Th8 = xa_rt_data_q("rt_perm_ptr", 0, _Th7),
    _Th9 = xa_rt_data_q("rt_perm_end", 0, _Th8),
    _Th10 = xa_rt_data_q("rt_sym_lock", 0, _Th9),
    _Th11 = xa_rt_data_q("rt_hash_seed", 0, _Th10),
    _Th12 = xa_rt_data_q("rt_semi_size", 33554432, _Th11),
    _Th13 = xa_rt_data_q("rt_multicore_active", 0, _Th12),
    _Th14 = xa_rt_data_q("rt_weak_swept", 0, _Th13),
    _Th15 = xa_rt_data_q("rt_node_id", 0, _Th14),
    _Th16 = xa_rt_data_q("rt_next_local_id", 2, _Th15),
    _Th17 = xa_rt_data_q("rt_actor_lock", 0, _Th16),
    _Th18 = xa_rt_data_q("rt_mon_fl_lock", 0, _Th17),
    _Th19 = xa_rt_data_q("rt_mon_freelist", 0, _Th18),
    _Th20 = xa_rt_data_q("rt_msg_slab_lock", 0, _Th19),
    _Th21 = xa_rt_data_q("rt_msg_slab_head", 0, _Th20),
    _Th22 = xa_rt_data_q("rt_msg_slab_cnt", 0, _Th21),
    _Th23 = xa_rt_data_q("rt_xf_blk_lock", 0, _Th22),
    _Th24 = xa_air_m4b_data_z("rt_xf_blk_head", 40, _Th23),
    _Th25 = xa_air_m4b_data_z("rt_xf_blk_cnt", 40, _Th24),
    _Th26 = xa_rt_data_q("rt_dead_thr_lock", 0, _Th25),
    _Th27 = xa_rt_data_q("rt_dead_thr_head", 0, _Th26),
    _Th28 = xa_rt_data_q("rt_pool_lock", 0, _Th27),
    _Th29 = xa_rt_data_q("rt_pool_inited", 0, _Th28),
    _Th30 = xa_rt_data_q("rt_pool_nworkers", 0, _Th29),
    _Th31 = xa_rt_data_q("rt_pool_wake_seq", 0, _Th30),
    _Th32 = xa_rt_data_q("rt_pool_l0_lock", 0, _Th31),
    _Th33 = xa_rt_data_q("rt_pool_l0_job", 0, _Th32),
    _Th34 = xa_rt_data_q("rt_pool_l0_gen", 0, _Th33),
    _Th35 = xa_rt_data_q("rt_pool_l0_done", 0, _Th34),
    _Th36 = xa_rt_data_q("rt_pool_l0_scratch", 0, _Th35),
    _Th37 = xa_rt_data_q("rt_pool_l1_lock", 0, _Th36),
    _Th38 = xa_rt_data_q("rt_pool_l1_job", 0, _Th37),
    _Th39 = xa_rt_data_q("rt_pool_l1_done", 0, _Th38),
    _Th40 = xa_rt_data_q("rt_pool_l1_helpers", 0, _Th39),
    _Th41 = xa_rt_data_q("rt_pool_fut_lock", 0, _Th40),
    _Th42 = xa_rt_data_q("rt_pool_fut_ring", 0, _Th41),
    _Th43 = xa_rt_data_q("rt_pool_fut_head", 0, _Th42),
    _Th44 = xa_rt_data_q("rt_pool_fut_tail", 0, _Th43),
    _Th45 = xa_rt_data_q("rt_peer_lock", 0, _Th44),
    _Th46 = xa_rt_data_q("rt_listen_fd", -1, _Th45),
    _Th47 = xa_rt_data_q("rt_listen_port", 0, _Th46),
    _Th48 = xa_rt_data_q("rt_tcp_conn_cnt", 0, _Th47),
    _Th49 = xa_rt_data_q("rt_remote_pend", 0, _Th48),
    _Th50 = xa_rt_data_q("rt_cpend_next", 0, _Th49),
    _Th51 = xa_rt_data_q("rt_hs_next", 0, _Th50),
    _Th52 = xa_rt_data_q("rt_ux_fd_lock", 0, _Th51),
    _Th53 = xa_rt_data_q("rt_ux_fd_generation", 0, _Th52),
    _Th54 = xa_rt_data_q("rt_proc_lock", 0, _Th53),
    _Th55 = xa_rt_data_q("rt_proc_generation", 0, _Th54),
    _Th56 = xa_rt_data_q("rt_rl_stdin_poison", 0, _Th55),
    _Th57 = xa_rt_data_q("rt_opt_sbworker", 0, _Th56),
    _Th58 = xa_rt_data_q("m4b_opt_call_cstr", 0, _Th57),
    _Th59 = xa_rt_data_q("m4b_opt_out_cstr", 0, _Th58),
    _Th60 = xa_rt_data_q("m4b_opt_outelf_cstr", 0, _Th59),
    _Th61 = xa_rt_data_q("m4b_opt_outelfhex_cstr", 0, _Th60),
    _Th62 = xa_rt_data_q("m4b_opt_jit_cstr", 0, _Th61),
    _Th63 = xa_rt_data_q("m4b_opt_bench", 0, _Th62),
    _Th64 = xa_rt_data_q("m4b_opt_gcstats", 0, _Th63),
    _Th65 = xa_rt_data_q("m4b_opt_raw", 0, _Th64),
    _Th66 = xa_rt_data_q("m4b_opt_fmtprog", 0, _Th65),
    _Th67 = xa_rt_data_q("m4b_opt_profile", 0, _Th66),
    _Th68 = xa_rt_data_q("m4b_opt_profjson", 0, _Th67),
    _Th69 = xa_rt_data_q("m4b_opt_compd", 0, _Th68),
    _Th70 = xa_rt_data_q("m4b_opt_rinit", 0, _Th69),
    _Th71 = xa_rt_data_q("m4b_opt_rstep", 0, _Th70),
    _Th72 = xa_rt_data_q("m4b_opt_rreply", 0, _Th71),
    _Th73 = xa_rt_data_q("m4b_opt_tsep", 0, _Th72),
    _Th74 = xa_rt_data_q("m4b_opt_sfile", 0, _Th73),
    _Th75 = xa_rt_data_q("rt_has_avx2_fma", 0, _Th74),
    _Th76 = xa_rt_data_q("rt_has_sha_ni", 0, _Th75),
    _Th77 = xa_rt_data_q("rt_nur_rsv_base", 0, _Th76),
    xa_rt_data_q("rt_nur_rsv_end", 0, _Th77).

%% Emit CLI flag C-strings and tagged runtime error/bench/GC-stats messages for M4b.
xa_air_m4b_rt_data_cstrs(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_cstr("m4b_str_t_raw", "t", _Th1),
    _Th3 = xa_rt_data_cstr("m4b_str_ok_raw", "ok", _Th2),
    _Th4 = xa_rt_data_cstr("m4b_str_err_raw", "err", _Th3),
    _Th5 = xa_rt_data_cstr("m4b_cstr_xa_cli_main", "xa-cli-main", _Th4),
    _Th6 = xa_rt_data_cstr("m4b_fl_dashdash", "--", _Th5),
    _Th7 = xa_rt_data_cstr("m4b_fl_gcsize", "--gc-size", _Th6),
    _Th8 = xa_rt_data_cstr("m4b_fl_gcthresh", "--gc-thresh", _Th7),
    _Th9 = xa_rt_data_cstr("m4b_fl_gcs", "-s", _Th8),
    _Th10 = xa_rt_data_cstr("m4b_fl_sbworker", "--sandbox-worker", _Th9),
    _Th11 = xa_rt_data_cstr("m4b_fl_call", "--call", _Th10),
    _Th12 = xa_rt_data_cstr("m4b_fl_arg", "--arg", _Th11),
    _Th13 = xa_rt_data_cstr("m4b_fl_intarg", "--int-arg", _Th12),
    _Th14 = xa_rt_data_cstr("m4b_fl_args", "--args", _Th13),
    _Th15 = xa_rt_data_cstr("m4b_fl_filearg", "--file-arg", _Th14),
    _Th16 = xa_rt_data_cstr("m4b_fl_filearg2", "--file-arg2", _Th15),
    _Th17 = xa_rt_data_cstr("m4b_fl_alnfilearg", "--aln-file-arg", _Th16),
    _Th18 = xa_rt_data_cstr("m4b_fl_alnmanifest", "--aln-manifest", _Th17),
    _Th19 = xa_rt_data_cstr("m4b_fl_out", "--out", _Th18),
    _Th20 = xa_rt_data_cstr("m4b_fl_outelf", "--out-elf", _Th19),
    _Th21 = xa_rt_data_cstr("m4b_fl_outelfhex", "--out-elf-hex", _Th20),
    _Th22 = xa_rt_data_cstr("m4b_fl_jitaln", "--jit-aln", _Th21),
    _Th23 = xa_rt_data_cstr("m4b_fl_bench", "--bench", _Th22),
    _Th24 = xa_rt_data_cstr("m4b_fl_gcstats", "--gc-stats", _Th23),
    _Th25 = xa_rt_data_cstr("m4b_fl_raw", "--raw", _Th24),
    _Th26 = xa_rt_data_cstr("m4b_fl_fmtprog", "--format-program", _Th25),
    _Th27 = xa_rt_data_cstr("m4b_fl_profile", "--profile", _Th26),
    _Th28 = xa_rt_data_cstr("m4b_fl_profjson", "--profile-json", _Th27),
    _Th29 = xa_rt_data_cstr("m4b_fl_compd", "--compile-daemon", _Th28),
    _Th30 = xa_rt_data_cstr("m4b_fl_rinit", "--repl-init", _Th29),
    _Th31 = xa_rt_data_cstr("m4b_fl_rstep", "--repl-step", _Th30),
    _Th32 = xa_rt_data_cstr("m4b_fl_rreply", "--repl-reply", _Th31),
    _Th33 = xa_rt_data_cstr("m4b_fl_tsep", "--turn-sep", _Th32),
    _Th34 = xa_rt_data_cstr("m4b_fl_sfile", "--script-file", _Th33),
    _Th35 = xa_rt_data_cstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", _Th34),
    _Th36 = xa_air_m4b_data_tstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", _Th35),
    _Th37 = xa_air_m4b_data_tstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", _Th36),
    _Th38 = xa_air_m4b_data_tstr("m4b_msg_bad_ret", "return-val outside catch-return\n", _Th37),
    _Th39 = xa_air_m4b_data_tstr("m4b_msg_bad_call", "Unknown exported function\n", _Th38),
    _Th40 = xa_air_m4b_data_tstr("m4b_msg_bad_cli", "Invalid CLI option\n", _Th39),
    _Th41 = xa_air_m4b_data_tstr("m4b_msg_nl", "\n", _Th40),
    _Th42 = xa_air_m4b_data_tstr("m4b_msg_dot", ".", _Th41),
    _Th43 = xa_air_m4b_data_tstr("m4b_msg_bench_pfx", "BENCH_MS=", _Th42),
    _Th44 = xa_air_m4b_data_tstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", _Th43),
    _Th45 = xa_air_m4b_data_tstr("m4b_msg_gc_peak", " PEAK_LIVE=", _Th44),
    _Th46 = xa_air_m4b_data_tstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", _Th45),
    _Th47 = xa_air_m4b_data_tstr("m4b_msg_gc_minor", " MINOR=", _Th46),
    _Th48 = xa_air_m4b_data_tstr("m4b_msg_gc_major", " MAJOR=", _Th47),
    xa_air_m4b_data_tstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", _Th48).

%% Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
xa_air_m4b_rt_jsym_strs(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false ->
            xa_air_m4b_rt_jsym_strs(
                al_cdr(Syms),
                (Idx + 1),
                xa_rt_data_cstr(("rt_js_" ++ al_str(Idx)), al_car(Syms), Acc)
            )
    end.

%% Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
xa_air_m4b_rt_jsym_ents(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> xa_asm(Acc, quad_data(0), quad_data(0));
        false ->
            Lbl = ("rt_js_" ++ al_str(Idx)),
            xa_asm(
                Acc,
                quad_label(Lbl),
                quad_label(al_car(Syms)),
                xa_air_m4b_rt_jsym_ents(al_cdr(Syms), (Idx + 1))
            )
    end.

%% Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
%% AIR x86-64 JIT, never the legacy codegen) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
xa_air_m4b_rt_symtab_onto(JitSyms, Acc) ->
    case (JitSyms =:= nil orelse JitSyms =:= []) of
        true -> xa_asm(Acc, label("rt_jit_symtab"), quad_data(0), quad_data(0));
        false ->
            Acc1 = xa_asm(Acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zero_bytes(1), align8()),
            _Th1 = Acc1,
            _Th2 = xa_air_m4b_rt_jsym_strs(JitSyms, 0, _Th1),
            _Th3 = xa_asm_lbl("rt_jit_symtab", _Th2),
            _Th4 = xa_op1("quad-label", "rt_js_arch", _Th3),
            _Th5 = xa_op1("quad-data", 1, _Th4),
            xa_air_m4b_rt_jsym_ents(JitSyms, 0, _Th5)
    end.

%% Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
xa_asm_lbl(Nm, Acc) ->
    al_cons([0, Nm], Acc).

%% Record all string-named label definitions from an IR data list into an assembler label table.
xa_air_m4b_collect_data_lbls(Xs, Tbl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Tbl;
        false ->
            F = al_car(Xs),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= 0) andalso is_list(al_nth(1, F))) of
                true -> xa_air_m4b_collect_data_lbls(al_cdr(Xs), xa_lbl_put(al_nth(1, F), true, Tbl));
                false -> xa_air_m4b_collect_data_lbls(al_cdr(Xs), Tbl)
            end
    end.

%% Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
xa_air_m4b_rt_data_opts(BcloRefs, JitSyms) ->
    _Th1 = xa_asm(
        nil,
        align8(),
        label("rt_static_roots_start"),
        label("rt_val_t"),
        quad_data(7),
        label("rt_val_empty_str"),
        quad_data(7),
        label("rt_user_cli_list"),
        quad_data(7),
        label("rt_cli_call_args"),
        quad_data(7),
        label("rt_static_roots_end"),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("m4b_bench_ts0"),
        zero_bytes(16),
        label("m4b_bench_ts1"),
        zero_bytes(16),
        label("rt_sym_buckets"),
        zero_bytes(8),
        label("rt_actor_buckets"),
        zero_bytes(8192),
        label("rt_pool_l0_inline_job"),
        zero_bytes(2112),
        label("rt_pool_l1_inline_job"),
        zero_bytes(320),
        label("rt_peer_buckets"),
        zero_bytes(2048),
        label("rt_conn_pend"),
        zero_bytes(2048),
        label("rt_hs_slots"),
        zero_bytes(256),
        label("rt_unix_fd_tab"),
        zero_bytes(32768),
        label("rt_proc_tab"),
        zero_bytes(2048),
        align8(),
        label("m4b_shani_shuf"),
        xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]),
        label("m4b_shani_k32"),
        xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
        align8()
    ),
    _Th2 = xa_air_m4b_rt_data_scalars(_Th1),
    _Th3 = xa_air_m4b_rt_data_cstrs(_Th2),
    _Th4 = xa_air_m4b_data_bclos(BcloRefs, xa_air_rt_bclo_table(), _Th3),
    _Th5 = xa_air_m4b_rt_symtab_onto(JitSyms, _Th4),
    lists:reverse(_Th5).

%% Assemble M4b runtime `.data` without a JIT symbol table.
xa_air_m4b_rt_data(BcloRefs) ->
    xa_air_m4b_rt_data_opts(BcloRefs, nil).

%% Emit the M4b `_start` entry: pre-scan GC/worker flags, mmap TC+nursery, detect CPU features, run init, dispatch `xa-cli-main` or `--call`.
xa_air_m4b_tramp_start_ir(Acc) ->
    xa_asm(
        Acc,
        label("_start"),
        mov_rm(7, 4, 0),
        lea_rm(6, 4, 8),
        mov_ripr("rt_cli_argc", 7),
        mov_ripr("rt_cli_argv", 6),
        mov_rr(2, 7),
        add_ri(2, 1),
        shl_ri(2, 3),
        add_rr(2, 6),
        mov_ripr("rt_cli_envp", 2),
        and_ri(4, -16),
        mov_ri(15, 1),
        label(".Lm4b_pre_lp"),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_sbworker"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_gc"),
        mov_ri(0, 1),
        mov_ripr("rt_opt_sbworker", 0),
        jmp(".Lm4b_pre_nx"),
        label(".Lm4b_pre_gc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_nx"),
        label(".Lm4b_pre_gcsz"),
        add_ri(15, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_num_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_num_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_pre_nx"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_pre_nx"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        cmp_ri(0, 1073741824),
        jcc("le", ".Lm4b_num_nx"),
        mov_ri(0, 1073741824),
        label(".Lm4b_num_nx"),
        add_ri(1, 1),
        jmp(".Lm4b_num_lp"),
        label(".Lm4b_num_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_pre_nx"),
        cmp_ri(0, 65536),
        jcc("ae", ".Lm4b_num_ok"),
        mov_ri(0, 65536),
        label(".Lm4b_num_ok"),
        add_ri(0, 4095),
        and_ri(0, -4096),
        mov_ripr("rt_semi_size", 0),
        label(".Lm4b_pre_nx"),
        add_ri(15, 1),
        jmp(".Lm4b_pre_lp"),
        label(".Lm4b_pre_dn"),
        mov_ri(7, 0),
        mov_ri(6, 131072),
        mov_ri(2, 3),
        mov_ri(10, 34),
        mov_ri(8, -1),
        mov_ri(9, 0),
        mov_ri(0, 9),
        syscall(),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(14, 0),
        mov_ri(7, 4097),
        mov_rr(6, 14),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_oom"),
        mov_gsr(0, 14),
        mov_ri(11, 7),
        mov_gsr(65480, 11),
        mov_rrip(3, "rt_semi_size"),
        mov_rr(7, 3),
        call("rt_w1s_init_heap"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(2, 0),
        add_rr(2, 3),
        mov_gsr(16, 0),
        mov_gsr(24, 2),
        mov_gsr(32, 3),
        mov_rr(12, 0),
        mov_rr(13, 2),
        mov_rr(0, 4),
        sub_ri(0, 6291456),
        mov_gsr(504, 0),
        lea_rip(0, "rt_str_empty"),
        add_ri(0, 2),
        mov_ripr("rt_val_empty_str", 0),
        mov_ri(5, 0),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call("rt_sigaction_ign_pipe"),
        call("rt_init_main_stk"),
        call("m4b_detect_cpu_features"),
        call("rt_cli_env_telemetry"),
        test_ri(0, 1),
        jcc("e", ".Lm4b_env_nogc"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_gcstats", 1),
        label(".Lm4b_env_nogc"),
        test_ri(0, 2),
        jcc("e", ".Lm4b_env_noprof"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_profile", 1),
        mov_ripr("m4b_opt_profjson", 1),
        label(".Lm4b_env_noprof"),
        lea_rip(7, "m4b_str_t_raw"),
        mov_ri(6, 1),
        call("rt_intern_buf"),
        mov_ripr("rt_val_t", 0),
        call("m4b_parse_cli_dashdash"),
        call("xa_init_program"),
        call("rt_freeze_const_globals"),
        mov_rrip(0, "rt_opt_sbworker"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_chk_climain"),
        jmp("rt_sandbox_worker_main"),
        label(".Lm4b_chk_climain"),
        lea_rip(7, "xa_exports_table"),
        lea_rip(6, "m4b_cstr_xa_cli_main"),
        call("rt_find_export"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_nocli"),
        mov_rr(7, 0),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_rr(14, 0),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_climain_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_exit"),
        call("m4b_print_gc_stats"),
        label(".Lm4b_climain_exit"),
        mov_ri(7, 0),
        test_ri(14, 7),
        jcc("ne", ".Lm4b_do_exit"),
        mov_rr(7, 14),
        sar_ri(7, 3),
        jmp(".Lm4b_do_exit"),
        label(".Lm4b_nocli"),
        call("rt_cli_validate_flags"),
        call("m4b_run_cli_call"),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_nocli_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_nocli_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_exit0"),
        call("m4b_print_gc_stats"),
        label(".Lm4b_exit0"),
        mov_ri(7, 0),
        label(".Lm4b_do_exit"),
        mov_ri(0, 231),
        syscall(),
        label(".Lm4b_oom"),
        mov_ri(7, 1),
        mov_ri(0, 231),
        syscall()
    ).

%% Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
xa_air_m4b_tramp_cli_helpers_ir(Acc) ->
    xa_asm(
        Acc,
        label("m4b_detect_cpu_features"),
        push(3),
        mov_ri(0, 0),
        mov_ripr("rt_has_avx2_fma", 0),
        mov_ripr("rt_has_sha_ni", 0),
        cpuid(),
        mov_rr(8, 0),
        cmp_ri(8, 7),
        jcc("b", ".Lm4b_cpu_done"),
        mov_ri(0, 1),
        cpuid(),
        mov_rr(9, 1),
        mov_rr(10, 9),
        and_ri(10, 402657280),
        cmp_ri(10, 402657280),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        xor_rr(1, 1),
        xgetbv(),
        and_ri(0, 6),
        cmp_ri(0, 6),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 32),
        jcc("e", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_avx2_fma", 0),
        label(".Lm4b_cpu_chk_shani"),
        mov_rr(10, 9),
        and_ri(10, 524800),
        cmp_ri(10, 524800),
        jcc("ne", ".Lm4b_cpu_done"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 536870912),
        jcc("e", ".Lm4b_cpu_done"),
        mov_rrip(8, "rt_cli_envp"),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        label(".Lm4b_shani_env_lp"),
        mov_rm(9, 8, 0),
        cmp_ri(9, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        add_ri(8, 8),
        lea_rip(10, "m4b_env_no_shani"),
        mov_ri(11, 16),
        label(".Lm4b_shani_env_cmp"),
        cmp_ri(11, 0),
        jcc("e", ".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        movzx_rm8(2, 10, 0),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_shani_env_lp"),
        add_ri(9, 1),
        add_ri(10, 1),
        sub_ri(11, 1),
        jmp(".Lm4b_shani_env_cmp"),
        label(".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        cmp_ri(0, 49),
        jcc("ne", ".Lm4b_cpu_set_shani"),
        movzx_rm8(0, 9, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cpu_done"),
        label(".Lm4b_cpu_set_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_sha_ni", 0),
        label(".Lm4b_cpu_done"),
        pop(3),
        ret(),
        label("m4b_cstr_eq"),
        mov_ri(2, 0),
        label(".Lm4b_ce_lp"),
        movzx_rx8(0, 7, 2),
        movzx_rx8(1, 6, 2),
        cmp_rr(0, 1),
        jcc("ne", ".Lm4b_ce_no"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ce_yes"),
        add_ri(2, 1),
        jmp(".Lm4b_ce_lp"),
        label(".Lm4b_ce_yes"),
        mov_ri(0, 1),
        ret(),
        label(".Lm4b_ce_no"),
        mov_ri(0, 0),
        ret(),
        label("m4b_cstr_len"),
        mov_ri(0, 0),
        label(".Lm4b_cl_lp"),
        movzx_rx8(1, 7, 0),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cl_dn"),
        add_ri(0, 1),
        jmp(".Lm4b_cl_lp"),
        label(".Lm4b_cl_dn"),
        ret(),
        label("m4b_write_u64"),
        push(5),
        mov_rr(5, 4),
        sub_ri(4, 32),
        mov_mr(5, -32, 7),
        mov_rr(0, 6),
        mov_rr(8, 5),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_wu_lp"),
        sub_ri(8, 1),
        mov_ri(2, 48),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_wr"),
        label(".Lm4b_wu_lp"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_wu_wr"),
        mov_ri(2, 0),
        mov_ri(1, 10),
        div_r(1),
        add_ri(2, 48),
        sub_ri(8, 1),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_lp"),
        label(".Lm4b_wu_wr"),
        mov_rm(7, 5, -32),
        mov_rr(6, 8),
        mov_rr(2, 5),
        sub_rr(2, 8),
        call("rt_write_all"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label("m4b_print_gc_stats"),
        push(5),
        mov_rr(5, 4),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        mov_rgs(0, 152),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_peak"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 168),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_alloc"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 160),
        mov_rr(0, 12),
        mov_rgs(1, 16),
        sub_rr(0, 1),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_minor"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_major"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 152),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_wswept"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rrip(6, "rt_weak_swept"),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        pop(5),
        ret(),
        label("m4b_parse_cli_dashdash"),
        push(5),
        mov_rr(5, 4),
        push_i(1),
        push_i(7),
        sub_ri(4, 16),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_ri(10, 1),
        label(".Lm4b_dd_find"),
        cmp_rr(10, 8),
        jcc("ge", ".Lm4b_dd_dn"),
        mov_mr(5, -24, 10),
        mov_rx64(7, 9, 10),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        mov_rm(10, 5, -24),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_dd_build"),
        add_ri(10, 1),
        jmp(".Lm4b_dd_find"),
        label(".Lm4b_dd_build"),
        add_ri(10, 1),
        mov_mr(5, -24, 10),
        sub_ri(8, 1),
        mov_mr(5, -32, 8),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        label(".Lm4b_dd_lp"),
        mov_rm(1, 5, -32),
        mov_rm(2, 5, -24),
        cmp_rr(1, 2),
        jcc("l", ".Lm4b_dd_st"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        mov_rm(1, 5, -32),
        sub_ri(1, 1),
        mov_mr(5, -32, 1),
        jmp(".Lm4b_dd_lp"),
        label(".Lm4b_dd_st"),
        mov_rm(0, 5, -16),
        mov_ripr("rt_user_cli_list", 0),
        label(".Lm4b_dd_dn"),
        mov_rr(4, 5),
        pop(5),
        ret()
    ).

%% Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
xa_air_m4b_tramp_cli_call_ir(Acc) ->
    xa_asm(
        Acc,
        label("m4b_run_cli_call"),
        push(5),
        mov_rr(5, 4),
        push_i(3),
        push_i(7),
        push_i(7),
        push_i(7),
        sub_ri(4, 48),
        mov_ri(0, 1),
        mov_mr(5, -40, 0),
        label(".Lm4b_cf_lp"),
        mov_rm(1, 5, -40),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_dn"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_call"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_call_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_arg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_intarg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_mr(5, -48, 7),
        call("m4b_cstr_len"),
        mov_rm(7, 5, -48),
        mov_rr(6, 0),
        call("rt_cstr_to_num"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_args"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        call("rt_b_parse_lisp"),
        mov_rr(7, 0),
        call("rt_cli_args_list"),
        mov_mr(5, -24, 0),
        label(".Lm4b_cfa_lp"),
        mov_rm(0, 5, -24),
        mov_rr(1, 0),
        and_ri(1, 7),
        cmp_ri(1, 1),
        jcc("ne", ".Lm4b_cf_nx"),
        mov_rm(7, 0, 7),
        mov_rm(2, 0, 15),
        mov_mr(5, -24, 2),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cfa_lp"),
        label(".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_bench"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_bn_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_bn_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_cf_bad"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_cf_bad"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        add_ri(1, 1),
        cmp_ri(1, 18),
        jcc("g", ".Lm4b_cf_bad"),
        jmp(".Lm4b_bn_lp"),
        label(".Lm4b_bn_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cf_bad"),
        mov_ripr("m4b_opt_bench", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcstats"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_raw"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_gcstats", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_raw"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_raw"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skipgc"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_raw", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skipgc"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg2"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnfilearg"),
        label(".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnfilearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnfilearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnmanifest"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_manifest"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_out"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_out_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelf"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelf_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelfhex"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelfhex_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_jitaln"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_jit_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_profj"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_profj"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profjson"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_fmtp"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        mov_ripr("m4b_opt_profjson", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_fmtp"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_fmtprog"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_compd"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_fmtprog", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_compd"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_compd"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rinit"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_compd", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rinit"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rinit"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rinit", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rstep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rstep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rreply"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rreply", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_tsep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_tsep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_sfile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_sfile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_nx"),
        label(".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        label(".Lm4b_cf_nx"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_mr(5, -40, 1),
        jmp(".Lm4b_cf_lp"),
        label(".Lm4b_cf_dn"),
        mov_rm(7, 5, -16),
        call("rt_b_reverse"),
        mov_ripr("rt_cli_call_args", 0),
        mov_rrip(0, "m4b_opt_compd"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_rc_chkrepl"),
        call("rt_cli_run_comp_daemon"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkrepl"),
        mov_rrip(7, "m4b_opt_rinit"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_chkjit"),
        mov_rrip(6, "m4b_opt_rstep"),
        mov_rrip(2, "m4b_opt_rreply"),
        mov_rrip(1, "m4b_opt_tsep"),
        mov_rrip(8, "m4b_opt_sfile"),
        mov_rrip(9, "m4b_opt_raw"),
        call("rt_cli_run_repl"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkjit"),
        mov_rrip(7, "m4b_opt_jit_cstr"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_nojit"),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        mov_rrip(2, "rt_cli_call_args"),
        call("rt_w2s_jit_cli_exec"),
        mov_mr(5, -32, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        jmp(".Lm4b_rc_out"),
        label(".Lm4b_rc_nojit"),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        lea_rip(7, "xa_exports_table"),
        call("rt_find_export"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_rc_found"),
        lea_rip(7, "m4b_msg_bad_call"),
        add_ri(7, 2),
        call("rt_fatal_str"),
        label(".Lm4b_rc_found"),
        mov_mr(5, -64, 0),
        mov_rrip(1, "m4b_opt_bench"),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_hi"),
        mov_ri(1, 1),
        label(".Lm4b_rc_hi"),
        mov_mr(5, -48, 1),
        mov_mr(5, -56, 1),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_blp"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts0"),
        syscall(),
        label(".Lm4b_rc_blp"),
        mov_rm(7, 5, -64),
        mov_rrip(6, "rt_cli_call_args"),
        call("rt_apply_list"),
        mov_mr(5, -32, 0),
        mov_rm(1, 5, -56),
        sub_ri(1, 1),
        mov_mr(5, -56, 1),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_blp"),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_out"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts1"),
        syscall(),
        mov_rrip(0, "m4b_bench_ts1"),
        mov_rrip(1, "m4b_bench_ts0"),
        sub_rr(0, 1),
        mov_ri(2, 1000000000),
        imul_rr(0, 2),
        lea_rip(8, "m4b_bench_ts1"),
        mov_rm(1, 8, 8),
        add_rr(0, 1),
        lea_rip(8, "m4b_bench_ts0"),
        mov_rm(1, 8, 8),
        sub_rr(0, 1),
        mov_rm(1, 5, -48),
        mov_ri(2, 1000),
        imul_rr(1, 2),
        mov_ri(2, 0),
        div_r(1),
        mov_ri(1, 1000),
        mov_ri(2, 0),
        div_r(1),
        mov_mr(5, -72, 0),
        mov_mr(5, -80, 2),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bench_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -72),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_dot"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -80),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        label(".Lm4b_rc_out"),
        mov_rm(7, 5, -32),
        mov_rrip(6, "m4b_opt_fmtprog"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_raw"),
        mov_ri(6, 2),
        jmp(".Lm4b_rc_emit"),
        label(".Lm4b_rc_raw"),
        mov_rrip(6, "m4b_opt_raw"),
        label(".Lm4b_rc_emit"),
        mov_rrip(2, "m4b_opt_out_cstr"),
        mov_rrip(1, "m4b_opt_outelf_cstr"),
        mov_rrip(8, "m4b_opt_outelfhex_cstr"),
        call("rt_cli_emit_result"),
        call("rt_w2s_jit_cli_cleanup"),
        label(".Lm4b_rc_ret"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_cf_bad"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bad_cli"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_ri(0, 231),
        syscall()
    ).

%% Emit M4b assembly trampolines `rt_gc_entry`, `rt_call_clo` (with 6+ arg unpacker), and `rt_call_clo_vec`.
xa_air_m4b_tramp_clo_ir(Acc) ->
    xa_asm(
        Acc,
        label("rt_gc_entry"),
        push(5),
        mov_rr(5, 4),
        push_i(3),
        push(3),
        push(14),
        push(15),
        call("rt_gc_run"),
        pop(15),
        pop(14),
        pop(3),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label("rt_call_clo"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        cmp_ri(0, -1),
        jcc("ne", ".Lm4b_cclo_chk"),
        mov_rr(7, 6),
        mov_rr(6, 2),
        jmp_r(11),
        label(".Lm4b_cclo_chk"),
        cmp_rr(0, 6),
        jcc("ne", "rt_err_arity_clo"),
        label(".Lm4b_cclo_unpack"),
        cmp_ri(6, 6),
        jcc("le", ".Lm4b_cclo_regs"),
        mov_rgs(8, 0),
        add_ri(8, 512),
        mov_rr(1, 6),
        sub_ri(1, 6),
        cmp_ri(1, 1024),
        jcc("a", "rt_err_arity"),
        mov_gsr(200, 1),
        mov_ri(9, 0),
        label(".Lm4b_cclo_xlp"),
        cmp_rr(9, 1),
        jcc("ae", ".Lm4b_cclo_regs"),
        mov_rr(0, 9),
        add_ri(0, 6),
        mov_rx64(7, 2, 0),
        mov_xr64(8, 9, 7),
        add_ri(9, 1),
        jmp(".Lm4b_cclo_xlp"),
        label(".Lm4b_cclo_regs"),
        mov_rr(0, 2),
        cmp_ri(6, 1),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(7, 0, 0),
        cmp_ri(6, 2),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rr(1, 6),
        mov_rm(6, 0, 8),
        cmp_ri(1, 3),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(2, 0, 16),
        cmp_ri(1, 4),
        jcc("l", ".Lm4b_cclo_go"),
        cmp_ri(1, 5),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(8, 0, 32),
        cmp_ri(1, 6),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(9, 0, 40),
        label(".Lm4b_cclo_4"),
        mov_rm(1, 0, 24),
        label(".Lm4b_cclo_go"),
        jmp_r(11),
        'xa-air-rt-emit-tail-guard-x64-onto',
        label("rt_call_clo_vec"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(0, 6),
        and_ri(0, 7),
        cmp_ri(0, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(0, 6, -5),
        and_ri(0, 248),
        cmp_ri(0, 104),
        jcc("ne", "rt_err_type"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        mov_rm(2, 6, 3),
        lea_rm(6, 6, 11),
        cmp_ri(0, -1),
        jcc("e", ".Lm4b_ccv_var"),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_ccv_arerr"),
        mov_rr(0, 6),
        mov_rr(6, 2),
        mov_rr(2, 0),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_ccv_arerr"),
        mov_rr(6, 2),
        jmp("rt_err_arity_clo"),
        label(".Lm4b_ccv_var"),
        cmp_ri(2, 1030),
        jcc("a", "rt_prim_oob"),
        mov_rr(0, 2),
        shl_ri(0, 3),
        add_ri(0, 32),
        mov_rgs(8, 504),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_ccv_stk"),
        add_rr(8, 0),
        cmp_rr(4, 8),
        jcc("be", "rt_sb_stack_err"),
        label(".Lm4b_ccv_stk"),
        push(5),
        mov_rr(5, 4),
        mov_rr(1, 2),
        or_ri(1, 1),
        push(1),
        mov_rr(0, 1),
        shl_ri(0, 3),
        sub_rr(4, 0),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        mov_ri(8, 0),
        label(".Lm4b_ccv_cp"),
        cmp_rr(8, 2),
        jcc("ae", ".Lm4b_ccv_call"),
        mov_rx64(0, 6, 8),
        mov_xr64(4, 8, 0),
        add_ri(8, 1),
        jmp(".Lm4b_ccv_cp"),
        label(".Lm4b_ccv_call"),
        mov_rr(7, 2),
        mov_rr(6, 4),
        call_r(11),
        mov_rgs(11, 224),
        cmp_rr(11, 4),
        jcc("ne", ".Lm4b_ccv_nomv"),
        lea_rm(11, 5, 16),
        mov_gsr(224, 11),
        label(".Lm4b_ccv_nomv"),
        mov_rr(4, 5),
        pop(5),
        ret()
    ).

%% Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
xa_air_m4b_tramp_try_unwind_ir(Acc) ->
    xa_asm(
        Acc,
        label("rt_catch_barrier"),
        push(0),
        push(1),
        push(2),
        mov_rgs(1, 208),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cb_zero"),
        lea_rm(2, 1, 32),
        mov_rgs(0, 0),
        add_ri(0, 63392),
        cmp_rr(2, 0),
        jcc("ne", ".Lm4b_cb_nj"),
        mov_rgs(2, 0),
        add_ri(2, 66624),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_nj"),
        cmp_rr(2, 0),
        jcc("b", ".Lm4b_cb_push"),
        mov_rgs(0, 0),
        add_ri(0, 69632),
        cmp_rr(2, 0),
        jcc("ae", "rt_err_catch_depth"),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_zero"),
        mov_rgs(2, 0),
        add_ri(2, 8704),
        label(".Lm4b_cb_push"),
        mov_mr(2, 0, 1),
        mov_mr(2, 8, 5),
        lea_rm(0, 4, 32),
        mov_mr(2, 16, 0),
        lea_rip(0, "rt_bad_ret"),
        mov_mr(2, 24, 0),
        mov_gsr(208, 2),
        pop(2),
        pop(1),
        pop(0),
        ret(),
        label("rt_bad_ret"),
        lea_rip(7, "m4b_msg_bad_ret"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label("rt_unwind_return"),
        mov_rgs(9, 208),
        cmp_ri(9, 0),
        jcc("e", "rt_bad_ret"),
        mov_rgs(0, 65496),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ur_noar"),
        push(7),
        push(9),
        mov_rr(10, 4),
        and_ri(4, -16),
        push(10),
        sub_ri(4, 8),
        mov_rm(7, 9, 8),
        mov_rr(6, 9),
        call("rt_arena_unwind_to"),
        add_ri(4, 8),
        pop(10),
        mov_rr(4, 10),
        pop(9),
        pop(7),
        label(".Lm4b_ur_noar"),
        mov_rm(10, 9, 0),
        mov_gsr(208, 10),
        mov_rm(5, 9, 8),
        mov_rm(4, 9, 16),
        mov_ri(11, 0),
        mov_gsr(224, 11),
        mov_rm(11, 9, 24),
        mov_rr(0, 7),
        jmp_r(11),
        label("rt_b_xa_try"),
        mov_rgs(0, 320),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_try_mok"),
        cmp_ri(0, 3),
        jcc("ne", ".Lm4b_try_nested"),
        label(".Lm4b_try_mok"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", ".Lm4b_try_notfn"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push(7),
        push_i(7),
        sub_ri(4, 176),
        mov_rgs(8, 320),
        mov_mr(5, -56, 8),
        mov_rgs(8, 344),
        mov_mr(5, -64, 8),
        mov_rgs(8, 352),
        mov_mr(5, -72, 8),
        mov_rgs(8, 360),
        mov_mr(5, -80, 8),
        mov_rgs(8, 376),
        mov_mr(5, -88, 8),
        mov_rgs(8, 384),
        mov_mr(5, -96, 8),
        mov_rgs(8, 392),
        mov_mr(5, -104, 8),
        mov_rgs(8, 208),
        mov_mr(5, -112, 8),
        mov_rgs(8, 224),
        mov_mr(5, -120, 8),
        mov_rgs(8, 504),
        mov_mr(5, -128, 8),
        mov_rgs(8, 65496),
        mov_mr(5, -136, 8),
        mov_rgs(8, 496),
        mov_mr(5, -144, 8),
        mov_rgs(8, 63400),
        mov_mr(5, -152, 8),
        mov_rgs(8, 65528),
        mov_mr(5, -160, 8),
        mov_rgs(8, 69696),
        mov_mr(5, -168, 8),
        mov_rgs(8, 63408),
        mov_mr(5, -176, 8),
        mov_rgs(8, 69656),
        mov_mr(5, -184, 8),
        mov_rgs(8, 69664),
        mov_mr(5, -192, 8),
        mov_rgs(8, 69672),
        mov_mr(5, -200, 8),
        mov_rgs(8, 69680),
        mov_mr(5, -208, 8),
        mov_rgs(8, 69688),
        mov_mr(5, -216, 8),
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_try_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_ri(0, 0),
        mov_gsr(69656, 0),
        mov_gsr(69664, 0),
        mov_gsr(69672, 0),
        mov_gsr(69680, 0),
        mov_gsr(69688, 0),
        mov_gsr(69696, 0),
        mov_rgs(0, 400),
        mov_gsr(63408, 0),
        mov_rr(0, 4),
        sub_ri(0, 1048576),
        cmp_rr(0, 4),
        jcc("b", ".Lm4b_try_nw"),
        mov_ri(0, 0),
        label(".Lm4b_try_nw"),
        mov_rgs(1, 504),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_try_fok"),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_try_fok"),
        mov_rr(0, 1),
        label(".Lm4b_try_fok"),
        mov_gsr(504, 0),
        mov_ri(0, 3),
        mov_gsr(320, 0),
        mov_rm(7, 5, -40),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_try_mkvec"),
        label("rt_try_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -136),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_try_noar"),
        mov_rr(7, 5),
        mov_ri(6, 0),
        call("rt_arena_unwind_to"),
        label(".Lm4b_try_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_try_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_try_notfn"),
        lea_rip(7, "m4b_msg_bad_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label(".Lm4b_try_nested"),
        lea_rip(7, "m4b_msg_sb_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str")
    ).

%% Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
xa_air_m4b_tramp_par_sb_ir(Acc) ->
    xa_asm(
        Acc,
        label("rt_clone_thread"),
        and_ri(2, -16),
        sub_ri(2, 32),
        mov_mr(2, 0, 7),
        mov_mr(2, 8, 6),
        mov_mr(2, 16, 1),
        mov_ri(0, 0),
        mov_mr(2, 24, 0),
        mov_ri(7, 331520),
        mov_rr(6, 2),
        mov_ri(2, 0),
        mov_ri(10, 0),
        mov_ri(8, 0),
        mov_ri(0, 56),
        syscall(),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_parent"),
        mov_rm(14, 4, 0),
        mov_rm(15, 4, 8),
        mov_rm(3, 4, 16),
        add_ri(4, 32),
        mov_ri(7, 4097),
        mov_rr(6, 3),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_ct_fail"),
        mov_gsr(0, 3),
        mov_ri(5, 0),
        mov_rgs(12, 16),
        mov_rgs(13, 24),
        mov_rgs(0, 504),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_slok"),
        mov_rr(0, 4),
        sub_ri(0, 262144),
        mov_gsr(504, 0),
        label(".Lm4b_ct_slok"),
        mov_rr(0, 14),
        mov_rr(7, 15),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call_r(0),
        xor_rr(7, 7),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_fail"),
        mov_ri(7, 1),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_parent"),
        ret(),
        label("rt_sb_longjmp"),
        mov_rr(0, 7),
        mov_rgs(5, 344),
        mov_rgs(4, 352),
        mov_rgs(3, 376),
        mov_rgs(14, 384),
        mov_rgs(15, 392),
        mov_rgs(11, 360),
        jmp_r(11),
        label("rt_jit_invoke_tramp"),
        mov_rgs(10, 512),
        mov_ri(0, 0),
        mov_gsr(200, 0),
        cmp_ri(1, 0),
        jcc("ne", ".Lm4b_jit_sb"),
        mov_rr(11, 7),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_jit_sb"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push_i(7),
        push_i(7),
        sub_ri(4, 192),
        mov_mr(5, -56, 7),
        mov_mr(5, -64, 6),
        mov_mr(5, -72, 2),
        mov_mr(5, -80, 1),
        mov_mr(5, -88, 8),
        mov_mr(5, -96, 9),
        mov_mr(5, -104, 10),
        mov_rgs(11, 320),
        mov_mr(5, -112, 11),
        mov_rgs(11, 344),
        mov_mr(5, -120, 11),
        mov_rgs(11, 352),
        mov_mr(5, -128, 11),
        mov_rgs(11, 360),
        mov_mr(5, -136, 11),
        mov_rgs(11, 376),
        mov_mr(5, -144, 11),
        mov_rgs(11, 384),
        mov_mr(5, -152, 11),
        mov_rgs(11, 392),
        mov_mr(5, -160, 11),
        mov_rgs(11, 208),
        mov_mr(5, -168, 11),
        mov_rgs(11, 224),
        mov_mr(5, -176, 11),
        mov_rgs(11, 496),
        mov_mr(5, -184, 11),
        mov_rgs(11, 504),
        mov_mr(5, -192, 11),
        mov_rgs(11, 65496),
        mov_mr(5, -200, 11),
        mov_rgs(11, 408),
        mov_mr(5, -208, 11),
        mov_rgs(11, 416),
        mov_mr(5, -216, 11),
        mov_rgs(11, 424),
        mov_mr(5, -224, 11),
        mov_rgs(11, 368),
        mov_mr(5, -232, 11),
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_sb_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_rm(0, 5, -88),
        mov_gsr(328, 0),
        mov_rm(0, 5, -96),
        mov_gsr(336, 0),
        mov_rm(0, 5, -104),
        mov_gsr(496, 0),
        mov_rm(0, 5, -80),
        mov_gsr(320, 0),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_stk"),
        mov_gsr(408, 12),
        mov_gsr(368, 13),
        mov_ri(0, 0),
        mov_gsr(416, 0),
        mov_gsr(424, 0),
        mov_rr(0, 12),
        mov_rm(1, 5, -96),
        add_rr(0, 1),
        jcc("b", ".Lm4b_jit_stk"),
        cmp_rr(0, 13),
        jcc("ae", ".Lm4b_jit_stk"),
        mov_rr(13, 0),
        label(".Lm4b_jit_stk"),
        mov_rgs(0, 65472),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_hstk"),
        mov_gsr(504, 0),
        add_ri(0, 16646128),
        mov_rr(4, 0),
        jmp(".Lm4b_jit_invoke"),
        label(".Lm4b_jit_hstk"),
        mov_rr(0, 4),
        mov_ri(1, 1048576),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_jit_sub"),
        mov_ri(0, 0),
        jmp(".Lm4b_jit_max"),
        label(".Lm4b_jit_sub"),
        sub_rr(0, 1),
        label(".Lm4b_jit_max"),
        mov_rgs(1, 504),
        cmp_rr(1, 0),
        jcc("ae", ".Lm4b_jit_invoke"),
        mov_gsr(504, 0),
        label(".Lm4b_jit_invoke"),
        mov_rm(11, 5, -56),
        mov_rm(6, 5, -64),
        mov_rm(2, 5, -72),
        call(".Lm4b_cclo_unpack"),
        mov_rgs(4, 352),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jit_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jit_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jit_noar"),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_jit_mkvec"),
        label("rt_sb_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jcat_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jcat_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jcat_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jcat_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jcat_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_jit_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret()
    ).

%% Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
%% Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
xa_air_m4b_tramp_shani_ir(Acc) ->
    xa_asm(
        Acc,
        label("rt_sha256_blocks_shani"),
        cmp_ri(2, 0),
        jcc("le", ".Lm4b_shani_ret"),
        movdqu_xm(4, 7, 0),
        movdqu_xm(5, 7, 16),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqa_xx(1, 5),
        punpckhqdq_xx(1, 4),
        movdqa_xx(2, 5),
        punpcklqdq_xx(2, 4),
        lea_rip(8, "m4b_shani_shuf"),
        movdqu_xm(8, 8, 0),
        lea_rip(8, "m4b_shani_k32"),
        label(".Lm4b_shani_blk_lp"),
        'xa-rt-act-emit-shani-64rounds-onto',
        add_ri(6, 64),
        sub_ri(2, 1),
        jcc("ne", ".Lm4b_shani_blk_lp"),
        movdqa_xx(4, 2),
        punpckhqdq_xx(4, 1),
        movdqa_xx(5, 2),
        punpcklqdq_xx(5, 1),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqu_mx(7, 0, 4),
        movdqu_mx(7, 16, 5),
        label(".Lm4b_shani_ret"),
        ret()
    ).

%% Concatenate all seven M4b x86-64 assembly trampoline blocks into a single forward IR list.
xa_air_m4b_trampoline_ir() ->
    lists:reverse(begin
    _Th1 = nil,
    _Th2 = xa_air_m4b_tramp_start_ir(_Th1),
    _Th3 = xa_air_m4b_tramp_cli_helpers_ir(_Th2),
    _Th4 = xa_air_m4b_tramp_cli_call_ir(_Th3),
    _Th5 = xa_air_m4b_tramp_clo_ir(_Th4),
    _Th6 = xa_air_m4b_tramp_try_unwind_ir(_Th5),
    _Th7 = xa_air_m4b_tramp_par_sb_ir(_Th6),
    xa_air_m4b_tramp_shani_ir(_Th7)
end).

%% Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
xa_air_m4b_compile_init_program(Cmod, TopFn, Sst) ->
    Initregs = [3, 14, 15],
    Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, Initregs, 0, nil),
    Qmod0 = xa_cmod_upd(Cmod, ':code', nil, ':cold', nil),
    Rquos = lists:reverse(xa_cmod_xcmquos(Qmod0)),
    case (xa_list_len(Rquos) >= 16) of
        true ->
            Pi = xa_init_preintern_quotes(Rquos, 0, 0, 0, nil, Qmod0),
            Maxs = al_nth(0, Pi),
            Totw = al_nth(1, Pi),
            Wquos = al_nth(2, Pi),
            Smod2 = al_nth(3, Pi),
            Nslots0 = (3 + Maxs),
            Nslots = case ((Nslots0 band 1) =:= 0) of
                true -> al_wrap((Nslots0 + 1));
                false -> Nslots0
            end,
            Objpfx = xa_cmod_xcmobjpfx(Smod2),
            Pbuf0 = xa_asm(nil, label("xa_init_program")),
            Pbuf1 = xa_rt_pro_with(Nslots, 0, Pbuf0),
            Pbuf2 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2)), Objpfx, Pbuf1),
            Pbuf3 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2)), Objpfx, Pbuf2),
            Sst1 = xa_stream_add_ir(xa_peephole_for_mod(lists:reverse(Pbuf3), Smod2), 4194304, Sst),
            Sst2 = xa_init_stream_par_quotes(Wquos, Totw, 0, xa_cmod_o2_p(Smod2), Smod2, 4194304, Sst1),
            Fbuf = xa_asm(nil, call("rt_freeze_const_globals")),
            Topcode = case al_null(xa_cmod_xcmtops(Smod2)) of
                true -> nil;
                false -> xa_asm(nil, call(("xfn_" ++ TopFn)))
            end,
            Tpr = xa_emit_init_topcode(Topcode, true, Smod2, Fbuf),
            Smod2b = al_cdr(Tpr),
            Tbuf = xa_rt_epi_onto(al_car(Tpr)),
            Sst3 = xa_stream_add_ir(xa_peephole_for_mod(lists:reverse(Tbuf), Smod2b), 4194304, Sst2),
            Smod3 = xa_cmod_upd(Smod2b, ':code', nil),
            al_cons(Smod3, Sst3);
        false ->
            Rq = xa_init_quotes_loop(Rquos, Ctx0, Qmod0),
            Ctx2 = al_car(Rq),
            Qmod1 = al_cdr(Rq),
            Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
            Smod2_1 = xa_cmod_upd(Qmod1, ':code', nil),
            Objpfx_1 = xa_cmod_xcmobjpfx(Smod2_1),
            Nslots0_1 = (3 + xa_fnctx_xfcmaxslot(Ctx2)),
            Nslots_1 = case ((Nslots0_1 band 1) =:= 0) of
                true -> al_wrap((Nslots0_1 + 1));
                false -> Nslots0_1
            end,
            Buf = xa_asm(nil, label("xa_init_program")),
            Buf_1 = xa_rt_pro_with(Nslots_1, 0, Buf),
            Buf_2 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2_1)), Objpfx_1, Buf_1),
            Buf_3 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2_1)), Objpfx_1, Buf_2),
            Buf_4 = xa_rev_prepend(Quocode, Buf_3),
            Buf_5 = xa_asm(Buf_4, call("rt_freeze_const_globals")),
            Topcode_1 = case al_null(xa_cmod_xcmtops(Smod2_1)) of
                true -> nil;
                false -> xa_asm(nil, call(("xfn_" ++ TopFn)))
            end,
            Tpr_1 = xa_emit_init_topcode(Topcode_1, true, Smod2_1, Buf_5),
            Smod2b_1 = al_cdr(Tpr_1),
            Buf_6 = xa_rt_epi_onto(al_car(Tpr_1)),
            Opt = xa_peephole_for_mod(lists:reverse(Buf_6), Smod2b_1),
            Sst2_1 = xa_stream_add_ir(Opt, 4194304, Sst),
            Smod3_1 = xa_cmod_upd(Smod2b_1, ':code', nil),
            al_cons(Smod3_1, Sst2_1)
    end.

%% Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
xa_air_m4b_bclo_target_fns(Refs, Tbl, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Acc;
        false ->
            Hit = xa_sb_get(al_car(Refs), Tbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_air_m4b_bclo_target_fns(al_cdr(Refs), Tbl, Acc);
                false -> xa_air_m4b_bclo_target_fns(al_cdr(Refs), Tbl, al_cons(al_nth(0, al_cdr(Hit)), Acc))
            end
    end.

%% Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
xa_air_m4b_merge_bclos_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case al_null(xa_sb_get(X, Seen)) of
                true -> xa_air_m4b_merge_bclos_loop(al_cdr(Xs), xa_sb_put(X, true, Seen), al_cons(X, Acc));
                false -> xa_air_m4b_merge_bclos_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Merge two builtin-closure reference lists without duplicates.
xa_air_m4b_merge_bclos(A, B) ->
    xa_air_m4b_merge_bclos_loop(xa_append_fast(A, B), #{}, nil).

%% Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
xa_air_m4b_extra_roots_opts(Cmod, BcloRefs, BcloTbl, UsesJitP) ->
    R0a = [
        "rt_gc_run",
        "rt_intern_buf",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_fatal_str",
        "rt_b_vec",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_freeze_const_globals",
        "rt_find_export",
        "rt_b_format_sexp",
        "rt_write_cstr",
        "rt_write_all",
        "rt_b_string_to_number",
        "rt_b_number_to_string",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_b_parse_lisp",
        "rt_cli_args_list",
        "rt_b_car",
        "rt_apply_list",
        "rt_cstr_to_num",
        "rt_w2s_cstr_len",
        "rt_prim_oob",
        "rt_sb_stack_err",
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_cli_file_arg",
        "rt_cli_aln_file_arg",
        "rt_cli_aln_manifest",
        "rt_cli_env_telemetry",
        "rt_cli_validate_flags",
        "rt_cli_run_repl",
        "rt_cli_run_comp_daemon",
        "rt_cli_emit_result",
        "rt_print_profile"
    ],
    R0 = case al_truthy(UsesJitP) of
        true -> ["rt_sandbox_worker_main" | ["rt_w2s_jit_cli_exec" | al_cons("rt_w2s_jit_cli_cleanup", R0a)]];
        false -> R0a
    end,
    R1 = case al_null(xa_cmod_xcmbigord(Cmod)) of
        true -> R0;
        false -> al_cons("rt_cstr_to_num", R0)
    end,
    R2 = case al_null(xa_cmod_xcmquos(Cmod)) of
        true -> R1;
        false -> ["rt_b_cons" | ["rt_b_map_from_pairs" | ["rt_b_f64" | al_cons("rt_cstr_to_num", R1)]]]
    end,
    xa_air_m4b_bclo_target_fns(BcloRefs, BcloTbl, R2).

%% Wrapper returning M4b non-JIT runtime tree-shaking roots.
xa_air_m4b_extra_roots(Cmod, BcloRefs, BcloTbl) ->
    xa_air_m4b_extra_roots_opts(Cmod, BcloRefs, BcloTbl, nil).

%% Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
%% `rt-names` is the name -> t membership map of the kept runtime routines.
xa_air_m4b_nonjit_stubs_ir(RtNames) ->
    A0 = nil,
    A1 = case al_null(xa_sb_has_p("rt_sandbox_worker_main", RtNames)) of
        true -> xa_asm(A0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall());
        false -> A0
    end,
    A2 = case al_null(xa_sb_has_p("rt_w2s_jit_cli_exec", RtNames)) of
        true -> xa_asm(A1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall());
        false -> A1
    end,
    A3 = case al_null(xa_sb_has_p("rt_w2s_jit_cli_cleanup", RtNames)) of
        true -> xa_asm(A2, label("rt_w2s_jit_cli_cleanup"), ret());
        false -> A2
    end,
    lists:reverse(A3).

%% Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
xa_air_m4b_jit_err_i64_stubs(I, Acc) ->
    case (I > 15) of
        true -> Acc;
        false ->
            xa_air_m4b_jit_err_i64_stubs(
                (I + 1),
                xa_asm(Acc, label(("rt_err_i64_r" ++ al_str(I))), jmp("rt_err_not_num"))
            )
    end.

%% Emit legacy-JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b.
xa_air_m4b_jit_compat_ir() ->
    lists:reverse(xa_air_m4b_jit_err_i64_stubs(
    0,
    xa_asm(
        nil,
        label("rt_bytes_notstr"),
        jmp("rt_err_not_str"),
        label("rt_f64_xmm0_to_int"),
        movq_rx(1, 0),
        shr_ri(1, 52),
        and_ri(1, 2047),
        cmp_ri(1, 2047),
        jcc("e", "rt_err_type"),
        cvttsd2si_rx(7, 0),
        mov_ri(1, 1),
        shl_ri(1, 63),
        cmp_rr(7, 1),
        jcc("ne", "rt_i64_to_val"),
        movq_rx(1, 0),
        mov_ri(2, 50144),
        shl_ri(2, 48),
        cmp_rr(1, 2),
        jcc("ne", "rt_err_type"),
        jmp("rt_i64_to_val")
    )
)).

%% Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
xa_air_m4b_dedup_refs_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            X = al_car(Xs),
            case (is_list(X) andalso al_null(xa_sb_get(X, Seen))) of
                true -> xa_air_m4b_dedup_refs_loop(al_cdr(Xs), xa_sb_put(X, true, Seen), al_cons(X, Acc));
                false -> xa_air_m4b_dedup_refs_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
%% -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
xa_air_m4b_par_fused_chunk_loop(Hfuncs, DataKinds, FnLblMap, DataMap, BcloTbl, Mod, Sst, Sdefs, Target, JitP, BcloSeen, BcloAcc, RtSeen, RtAcc, Pctx) ->
    case (Hfuncs =:= nil orelse Hfuncs =:= []) of
        true -> [Mod, Sst, Sdefs, JitP, BcloSeen, BcloAcc, RtAcc];
        false ->
            Afn1 = xa_air_opt_h_fn(al_car(Hfuncs)),
            Afn2 = xa_air_h2l_fn_with_data(Afn1, DataKinds),
            Afn3 = xa_air_opt_l_fn(Afn2),
            Afn4 = case (Pctx =:= nil orelse Pctx =:= []) of
                true -> Afn3;
                false -> xa_air_attach_prof_fid_one(Afn3, al_car(Pctx), al_cdr(Pctx))
            end,
            Blks = xa_air_fn_blocks(Afn3),
            Nb = xa_air_v_nblks(Blks),
            FnRefs = case al_truthy(JitP) of
                true -> nil;
                false -> xa_air_rt_shake_scan_blks(Blks, 0, Nb, nil)
            end,
            Br = case al_truthy(JitP) of
                true -> al_cons(BcloSeen, BcloAcc);
                false -> xa_air_rt_collect_blks_bclos(Blks, 0, Nb, BcloTbl, BcloSeen, BcloAcc)
            end,
            NbSeen = al_car(Br),
            NbAcc = al_cdr(Br),
            Jit1 = case JitP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_jit_fn_name_p(xa_air_fn_name(Afn3)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_rt_any_jit_ref_p(FnRefs) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xa_air_rt_any_jit_ref_p(NbAcc)
                            end
                    end
            end,
            Rr = case al_truthy(Jit1) of
                true -> al_cons(RtSeen, RtAcc);
                false -> xa_air_m4b_dedup_refs_loop(FnRefs, RtSeen, RtAcc)
            end,
            Res = xa_be_x64_compile_fn_with_tgt(Afn4, FnLblMap, DataMap, Mod, nil, nil, Target),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Opt = xa_peephole_o2(IrList),
                    Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
                    Nsst = al_car(Streamed),
                    Nsdefs = al_cdr(Streamed),
                    xa_air_m4b_par_fused_chunk_loop(
                        al_cdr(Hfuncs),
                        DataKinds,
                        FnLblMap,
                        DataMap,
                        BcloTbl,
                        xa_par_reset_code(NewMod),
                        Nsst,
                        Nsdefs,
                        Target,
                        Jit1,
                        NbSeen,
                        NbAcc,
                        al_car(Rr),
                        al_cdr(Rr),
                        Pctx
                    )
            end
    end.

%% Whether source-level instrumentation requires preserving M4b calls as written.
xa_air_m4b_no_inline_p(Cmod, Prof) ->
    case Prof of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_cmod_trace_fn(Cmod) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_cmod_contracts_p(Cmod)
            end
    end.

%% Find private inlinees using the legacy 95-node AST screen, without admitting a self-recursive peel.
xa_air_m4b_inline_candidates(Names, Funs, Counts, Utbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Name = al_car(Names),
            Count = xa_o2_cc_get(Name, Counts),
            Rec = xa_sb_get_val(Name, Funs),
            Body = al_nth(3, Rec),
            Uniq = al_cdr(xa_uq_utbl_get(Name, Utbl)),
            Cost = case ((Count > 0) andalso
                (Count =< 3) andalso
                (al_nth(1, Rec) =< 6) andalso
                (is_list(Body) andalso Body =/= []) andalso
                al_null(al_cdr(Body)) andalso
                (Uniq =:= nil orelse Uniq =:= [])) of
                true -> xa_o2_inline_ast_loop(Body, Name, Funs, 0, 0, 0);
                false -> nil
            end,
            xa_air_m4b_inline_candidates(
                al_cdr(Names),
                Funs,
                Counts,
                Utbl,
                case (al_truthy(Cost) andalso
                    (al_nth(1, Cost) =:= 0) andalso
                    ((Count =:= 1) orelse (al_car(Cost) =< 35))) of
                    true -> al_put(Acc, Name, Count);
                    false -> Acc
                end
            )
    end.

%% Reuse the legacy call-site cost estimate. Dead-definition removal separately proves there are no references.
xa_air_m4b_inline_plan(Cmod) ->
    Locals = xa_cmod_xcmlocals(Cmod),
    Names = xa_cmod_xcmfunord(Cmod),
    Exports = xa_build_name_set(xa_cmod_xcmexports(Cmod), nil),
    Private = xa_air_m4b_inline_private(Names, Locals, Exports, nil),
    case (Private =:= nil orelse Private =:= []) of
        true -> #{};
        false ->
            Funs = xa_cmod_xcmfuns(Cmod),
            Counts = xa_o2_cc_defuns(Names, Funs, xa_o2_cc_scan(xa_cmod_xcmtops(Cmod), "", Funs, #{})),
            xa_air_m4b_inline_candidates(Private, Funs, Counts, xa_cmod_utbl(Cmod), #{})
    end.

%% Collect only private definitions which are not named in an explicit export list.
xa_air_m4b_inline_private(Names, Locals, Exports, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Name = al_car(Names),
            xa_air_m4b_inline_private(
                al_cdr(Names),
                Locals,
                Exports,
                case (al_truthy(xa_sb_get_val(Name, Locals)) andalso (not al_truthy(xa_sb_has_p(Name, Exports)))) of
                    true -> al_cons(Name, Acc);
                    false -> Acc
                end
            )
    end.

%% Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
xa_air_m4b_inline_safe_insts(Insts, I, N, Vt, Kinds) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case (not ((Op =:= "h.catch.enter") orelse
                (Op =:= "h.catch.exit") orelse
                (Op =:= "h.arena.enter") orelse
                (Op =:= "h.arena.exit") orelse
                (Op =:= "h.clo.new") orelse
                (Op =:= "h.case") orelse
                (Op =:= "call.clo") orelse
                (Op =:= "h.mv.call") orelse
                ((Op =:= "call.rt") andalso
                    al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(Ins))))))) of
                true ->
                    case (not al_truthy(xa_air_v_is_consuming_p(Ins))) of
                        true ->
                            case (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "unique"))) of
                                true ->
                                    case (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(Ins), Vt))) of
                                        true ->
                                            case al_truthy(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(Ins), Kinds)) of
                                                true ->
                                                    xa_air_m4b_inline_safe_insts(Insts, al_wrap((I + 1)), N, Vt, Kinds);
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
    end.

%% Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
xa_air_m4b_inline_returning_block(Blk, Sigs, Nrets, Rets, Used, Next) ->
    Term = xa_air_blk_term(Blk),
    Args = xa_air_term_args(Term),
    Op = xa_air_term_op(Term),
    Sig = case (Op =:= "tailcall") of
        true -> xa_sb_get_val(xa_air_v_callee_name(Args), Sigs);
        false -> nil
    end,
    Tret = case (al_truthy(Sig) andalso (xa_list_len(Sig) > 5) andalso al_pairp(al_nth(5, Sig))) of
        true -> al_cdr(al_nth(5, Sig));
        false -> "val"
    end,
    case (not al_truthy(xa_air_v_tailcall_op_p(Op))) of
        true -> al_cons(Blk, Next);
        false -> case (al_truthy(Sig) andalso
            al_null(xa_air_term_attrs(Term)) andalso
            (al_nth(1, Sig) =:= Nrets) andalso
            (((Nrets =:= 1) andalso (Tret =:= al_car(Rets))) orelse
                ((Nrets > 1) andalso al_truthy(al_nth(4, Sig))))) of
            true -> Fr = xa_air_m4b_inline_results(Rets, Used, Next, nil),
            Dsts = al_car(Fr),
            C = xa_air_mk_inst(
                Dsts,
                "call",
                Args,
                nil,
                xa_air_term_src(Term),
                case (Nrets > 1) of
                    true -> [["mv-exact", true]];
                    false -> nil
                end
            ),
            Insts = xa_air_blk_insts(Blk),
            Ni = xa_air_list_to_vec(lists:reverse(al_cons(C, xa_air_opt_vec_to_rev_list(Insts, 0, al_len(Insts), nil)))),
            Ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(Dsts, nil), xa_air_term_src(Term), nil),
            al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ni,
    Ret,
    xa_air_blk_attrs(Blk)
), al_cdr(Fr));
            false -> nil
        end
    end.

%% Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
xa_air_m4b_inline_results(Rets, Used, Next, Acc) ->
    case (Rets =:= nil orelse Rets =:= []) of
        true -> al_cons(lists:reverse(Acc), Next);
        false ->
            Fr = xa_air_opt_fresh_var("inlret", Next, Used),
            xa_air_m4b_inline_results(al_cdr(Rets), Used, al_cdr(Fr), al_cons([al_car(Fr), al_car(Rets)], Acc))
    end.

%% Project SSA variables from a fixed-width result list.
xa_air_m4b_inline_result_ops(Dsts, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_m4b_inline_result_ops(al_cdr(Dsts), al_cons([var, al_car(al_car(Dsts))], Acc))
    end.

%% Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
xa_air_m4b_inline_callee_blocks(Blocks, I, N, Vt, Kinds, Sigs, Nrets, Rets, Next, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, I),
            Ins = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Op = xa_air_term_op(Term),
            case ((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"))) andalso
                al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(Blk), Vt)) andalso
                al_truthy(xa_air_m4b_inline_safe_insts(Ins, 0, al_len(Ins), Vt, Kinds)) andalso
                al_truthy(case (Op =:= "ret") of
                    true -> (al_null(xa_air_term_attrs(Term)) andalso (xa_list_len(xa_air_term_args(Term)) =:= Nrets));
                    false ->
                        case (Op =:= "jump") of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (Op =:= "br") of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        case (Op =:= "switch") of
                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                            _ ->
                                                case (Op =:= "trap") of
                                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                    _ ->
                                                        xa_air_v_tailcall_op_p(Op)
                                                end
                                        end
                                end
                        end
                end)) of
                true ->
                    R = xa_air_m4b_inline_returning_block(Blk, Sigs, Nrets, Rets, Vt, Next),
                    case al_truthy(R) of
                        true ->
                            xa_air_m4b_inline_callee_blocks(
                                Blocks,
                                al_wrap((I + 1)),
                                N,
                                Vt,
                                Kinds,
                                Sigs,
                                Nrets,
                                Rets,
                                al_cdr(R),
                                al_cons(al_car(R), Acc)
                            );
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks.
xa_air_m4b_inline_air_candidates(Fns, Plan, Sigs, Kinds, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Fns),
            Name = xa_air_fn_name(Fn),
            Sig = case maps:is_key(Name, Plan) of
                true -> xa_sb_get_val(Name, Sigs);
                false -> nil
            end,
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Rets = xa_air_fn_rets(Fn),
            Nrets = case al_truthy(Sig) of
                true -> al_nth(1, Sig);
                false -> 0
            end,
            New = case (al_truthy(Sig) andalso
                (Nrets > 0) andalso
                (xa_list_len(Rets) =:= Nrets) andalso
                ((Nrets =:= 1) orelse al_truthy(al_nth(4, Sig))) andalso
                (Nb =< 16) andalso
                (xa_air_fn_caps(Fn) =:= 0) andalso
                (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(Fn))) andalso
                al_truthy(xa_air_opt_h_inline_acyclic_p(Blocks, xa_air_fn_blkidx(Fn)))) of
                true ->
                    xa_air_m4b_inline_callee_blocks(
                        Blocks,
                        0,
                        Nb,
                        xa_air_fn_valtbl(Fn),
                        Kinds,
                        Sigs,
                        Nrets,
                        Rets,
                        0,
                        nil
                    );
                false -> nil
            end,
            xa_air_m4b_inline_air_candidates(
                al_cdr(Fns),
                Plan,
                Sigs,
                Kinds,
                case al_truthy(New) of
                    true -> al_put(Acc, Name, xa_air_opt_rebuild_fn(Fn, xa_air_list_to_vec(New)));
                    false -> Acc
                end
            )
    end.

%% Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
xa_air_m4b_inline_call_candidate(Ins, Caller, Candidates) ->
    Args = xa_air_inst_args(Ins),
    Name = case (xa_air_inst_op(Ins) =:= "call") of
        true -> xa_air_v_callee_name(Args);
        false -> nil
    end,
    Cand = case (al_truthy(Name) andalso (not (Name =:= xa_air_fn_name(Caller)))) of
        true -> maps:get(Name, Candidates, nil);
        false -> nil
    end,
    Attrs = xa_air_inst_attrs(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    Vt = xa_air_fn_valtbl(Caller),
    case (al_truthy(Cand) andalso
        ((Attrs =:= nil orelse Attrs =:= []) orelse (Attrs =:= [["mv-exact", true]])) andalso
        (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "unique"))) andalso
        (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(Dsts, Vt))) andalso
        al_truthy(xa_air_opt_h_inline_dsts_match_p(Dsts, xa_air_fn_rets(Cand))) andalso
        al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), xa_air_fn_params(Cand), Vt))) of
        true -> Cand;
        false -> nil
    end.

%% Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
xa_air_m4b_inline_block(Ins, I, N, CurName, Params, Attrs, Term, Caller, Candidates, Acc, Ctx) ->
    case (I >= N) of
        true ->
            [
                al_cons(xa_air_mk_blk(0, CurName, Params, xa_air_list_to_vec(lists:reverse(Acc)), Term, Attrs), al_nth(4, Ctx)),
                al_nth(0, Ctx),
                al_nth(1, Ctx),
                al_nth(2, Ctx),
                al_nth(3, Ctx),
                al_nth(5, Ctx)
            ];
        false ->
            Site = al_at(Ins, I),
            Cand = case (al_nth(5, Ctx) < 3) of
                true -> xa_air_m4b_inline_call_candidate(Site, Caller, Candidates);
                false -> nil
            end,
            case (Cand =:= nil orelse Cand =:= []) of
                true ->
                    xa_air_m4b_inline_block(
                        Ins,
                        al_wrap((I + 1)),
                        N,
                        CurName,
                        Params,
                        Attrs,
                        Term,
                        Caller,
                        Candidates,
                        al_cons(Site, Acc),
                        Ctx
                    );
                false ->
                    Blocks = xa_air_fn_blocks(Cand),
                    Src = xa_air_inst_src(Site),
                    Abn = xa_air_opt_h_inline_alloc_bnames(Blocks, 0, al_len(Blocks), al_nth(2, Ctx), al_nth(3, Ctx), #{}),
                    Bmap = al_nth(2, Abn),
                    Post = xa_air_opt_fresh_var("inljoin", al_nth(1, Abn), al_nth(0, Abn)),
                    Entry = maps:get(xa_air_blk_name(al_at(Blocks, 0)), Bmap, nil),
                    Args = al_cdr(xa_air_inst_args(Site)),
                    Bp = xa_air_opt_h_inline_bind_params(
                        xa_air_fn_params(Cand),
                        Args,
                        Src,
                        al_nth(0, Ctx),
                        xa_air_fn_valtbl(Caller),
                        al_nth(1, Ctx),
                        #{},
                        Acc,
                        0
                    ),
                    Jmp = xa_air_mk_term("jump", [['blk-ref', Entry, nil]], Src, nil),
                    Pre = xa_air_mk_blk(0, CurName, Params, xa_air_list_to_vec(lists:reverse(al_nth(4, Bp))), Jmp, Attrs),
                    Crpo = al_car(xa_air_opt_blks_rpo(Blocks, xa_air_fn_blkidx(Cand))),
                    Cl = xa_air_opt_h_inline_clone_blks_rpo(
                        Crpo,
                        Blocks,
                        Bmap,
                        al_car(Post),
                        Src,
                        al_nth(0, Bp),
                        al_nth(1, Bp),
                        al_nth(2, Bp),
                        al_nth(3, Bp),
                        0,
                        #{}
                    ),
                    Out = xa_air_m4b_inline_clones(al_nth(5, Cl), 0, al_nth(4, Cl), al_cons(Pre, al_nth(4, Ctx))),
                    PostParams = xa_air_m4b_inline_post_params(xa_air_inst_dsts(Site), xa_air_inst_facts(Site), nil),
                    Next = [
                        al_nth(0, Cl),
                        al_nth(2, Cl),
                        al_put(al_nth(0, Abn), al_car(Post), true),
                        al_cdr(Post),
                        Out,
                        al_wrap((al_nth(5, Ctx) + 1))
                    ],
                    xa_air_m4b_inline_block(
                        Ins,
                        al_wrap((I + 1)),
                        N,
                        al_car(Post),
                        PostParams,
                        nil,
                        Term,
                        Caller,
                        Candidates,
                        nil,
                        Next
                    )
            end
    end.

%% Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
xa_air_m4b_inline_clones(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_air_m4b_inline_clones(Blks, al_wrap((I + 1)), N, al_cons(maps:get(I, Blks, nil), Acc))
    end.

%% Bind the original call result names, including all MV slots, on the continuation block.
xa_air_m4b_inline_post_params(Dsts, Facts, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Dsts),
            xa_air_m4b_inline_post_params(
                al_cdr(Dsts),
                Facts,
                al_cons([xa_air_v_dst_name(D), xa_air_v_dst_type(D), Facts], Acc)
            )
    end.

%% Walk only original blocks and preserve the original function when no call was changed.
xa_air_m4b_inline_blocks(Blocks, I, N, Caller, Candidates, Ctx) ->
    case (I >= N) of
        true ->
            case (al_nth(5, Ctx) =:= 0) of
                true -> Caller;
                false -> xa_air_opt_rebuild_fn(Caller, xa_air_list_to_vec(lists:reverse(al_nth(4, Ctx))))
            end;
        false ->
            Blk = al_at(Blocks, I),
            Ins = xa_air_blk_insts(Blk),
            R = xa_air_m4b_inline_block(
                Ins,
                0,
                al_len(Ins),
                xa_air_blk_name(Blk),
                xa_air_blk_params(Blk),
                xa_air_blk_attrs(Blk),
                xa_air_blk_term(Blk),
                Caller,
                Candidates,
                nil,
                Ctx
            ),
            xa_air_m4b_inline_blocks(
                Blocks,
                al_wrap((I + 1)),
                N,
                Caller,
                Candidates,
                [al_nth(1, R), al_nth(2, R), al_nth(3, R), al_nth(4, R), al_nth(0, R), al_nth(5, R)]
            )
    end.

%% Rewrite callers with a small per-function expansion budget, retaining original exported definitions.
xa_air_m4b_inline_air_fns(Fns, Candidates, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Nf = xa_air_m4b_inline_blocks(
                Blocks,
                0,
                Nb,
                Fn,
                Candidates,
                [xa_air_fn_valtbl(Fn), 0, xa_air_opt_h_inline_seed_bnames(Blocks, 0, Nb, #{}), 0, nil, 0]
            ),
            xa_air_m4b_inline_air_fns(al_cdr(Fns), Candidates, al_cons(Nf, Acc))
    end.

%% Lower the whole module once to make cross-worker call replacement and dead-definition removal agree.
xa_air_m4b_inline_module(Cmod, TopFn, Plan) ->
    Sr = xa_air_l_scan_cmod(Cmod, TopFn, nil),
    Sigs = case al_truthy(xa_air_err_p(Sr)) of
        true -> error(al_cdr(Sr));
        false -> al_nth(0, al_cdr(Sr))
    end,
    Defs = al_nth(1, al_cdr(Sr)),
    N = xa_list_len(Defs),
    PureClo = xa_air_l_cmod_pure_clo_p(Cmod, true),
    Hd = case (N >= 64) of
        true ->
            xa_air_merge_lower_chunks(
                pmap_vec(
                    fun xa_air_par_lower_chunk/1,
                    xa_air_split_chunks_loop(
                        Defs,
                        0,
                        8,
                        al_wrap(al_div(N, 8)),
                        al_mod(N, 8),
                        0,
                        1000000,
                        Sigs,
                        TopFn,
                        PureClo,
                        nil,
                        nil,
                        nil
                    )
                ),
                0,
                nil,
                nil
            );
        false ->
            R = xa_air_par_lower_chunk([0, Defs, Sigs, TopFn, PureClo]),
            case al_truthy(xa_air_err_p(R)) of
                true -> error(al_cdr(R));
                false -> al_cdr(R)
            end
    end,
    Fns = al_car(Hd),
    Data = al_cdr(Hd),
    Kinds = xa_air_opt_h_inline_build_data_kinds(Data, #{}),
    Cands = xa_air_m4b_inline_air_candidates(Fns, Plan, Sigs, Kinds, #{}),
    case (al_len(Cands) =:= 0) of
        true -> nil;
        false ->
            Rw = xa_air_m4b_inline_air_fns(Fns, Cands, nil),
            Live = xa_air_m4b_inline_live_fns(Rw, Cands, #{}),
            Shaken = xa_air_m4b_inline_shake_fns(Rw, Cands, Live, #{}, nil),
            al_cons(xa_air_mk_mod("module", Data, al_car(Shaken), ["target-independent"]), al_cdr(Shaken))
    end.

%% Prove a private definition has no remaining direct call, tail call, or closure reference.
xa_air_m4b_inline_live_name(Op, Args, Candidates, Live) ->
    case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "h.clo.new")) of
        true ->
            Name = xa_air_v_callee_name(Args),
            case maps:is_key(Name, Candidates) of
                true -> al_put(Live, Name, true);
                false -> Live
            end;
        false -> Live
    end.

%% Accumulate candidate references in one lowered instruction vector.
xa_air_m4b_inline_live_insts(Ins, I, N, Candidates, Live) ->
    case (I >= N) of
        true -> Live;
        false ->
            In = al_at(Ins, I),
            xa_air_m4b_inline_live_insts(
                Ins,
                al_wrap((I + 1)),
                N,
                Candidates,
                xa_air_m4b_inline_live_name(xa_air_inst_op(In), xa_air_inst_args(In), Candidates, Live)
            )
    end.

%% Include terminators so a surviving tail call keeps its target and closure metadata.
xa_air_m4b_inline_live_blocks(Blocks, I, N, Candidates, Live) ->
    case (I >= N) of
        true -> Live;
        false ->
            B = al_at(Blocks, I),
            Ins = xa_air_blk_insts(B),
            Term = xa_air_blk_term(B),
            Next = xa_air_m4b_inline_live_name(xa_air_term_op(Term), xa_air_term_args(Term), Candidates, Live),
            xa_air_m4b_inline_live_blocks(
                Blocks,
                al_wrap((I + 1)),
                N,
                Candidates,
                xa_air_m4b_inline_live_insts(Ins, 0, al_len(Ins), Candidates, Next)
            )
    end.

%% Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
xa_air_m4b_inline_live_fns(Fns, Candidates, Live) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Live;
        false ->
            Blocks = xa_air_fn_blocks(al_car(Fns)),
            xa_air_m4b_inline_live_fns(
                al_cdr(Fns),
                Candidates,
                xa_air_m4b_inline_live_blocks(Blocks, 0, al_len(Blocks), Candidates, Live)
            )
    end.

%% Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
xa_air_m4b_inline_shake_fns(Fns, Candidates, Live, Dead, Kept) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(lists:reverse(Kept), Dead);
        false ->
            Fn = al_car(Fns),
            Name = xa_air_fn_name(Fn),
            case (maps:is_key(Name, Candidates) andalso
                (not maps:is_key(Name, Live)) andalso
                (not al_truthy(xa_fp_std_hook_p(Name))) andalso
                (not al_truthy(xa_air_rt_jit_fn_name_p(Name)))) of
                true -> xa_air_m4b_inline_shake_fns(al_cdr(Fns), Candidates, Live, al_put(Dead, Name, true), Kept);
                false -> xa_air_m4b_inline_shake_fns(al_cdr(Fns), Candidates, Live, Dead, al_cons(Fn, Kept))
            end
    end.

%% Drop closure and backtrace data for the private definitions removed from codegen.
xa_air_m4b_inline_keep_ord(Names, Dead, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_m4b_inline_keep_ord(
                al_cdr(Names),
                Dead,
                case maps:is_key(al_car(Names), Dead) of
                    true -> Acc;
                    false -> al_cons(al_car(Names), Acc)
                end
            )
    end.

%% Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
xa_air_m4b_worker_cmod(Mod, Prof) ->
    make_xa_cmod(
        nil,
        nil,
        xa_cmod_xcmid(Mod),
        case al_truthy(Prof) of
            true -> xa_cmod_xcmfuns(Mod);
            false -> nil
        end,
        nil,
        nil,
        nil,
        nil,
        nil,
        xa_cmod_xcmsyms(Mod),
        nil,
        xa_cmod_xcmstrs(Mod),
        nil,
        xa_cmod_xcmbigs(Mod),
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        xa_cmod_xcmprof(Mod),
        xa_cmod_xcmobjpfx(Mod),
        xa_cmod_xcmpure(Mod),
        xa_cmod_o2_p(Mod)
    ).

%% Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
%% registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
xa_air_m4b_par_fused_chunk(Task) ->
    K = al_nth(0, Task),
    BaseId = al_nth(1, Task),
    BaseDid = al_nth(2, Task),
    ChunkDefs = al_nth(3, Task),
    Cmodp = al_nth(4, Task),
    FnSigs = al_nth(5, Task),
    FnLblMap0 = al_nth(6, Task),
    TopFn = al_nth(7, Task),
    Wopts = al_nth(8, Task),
    InitJitP = al_nth(0, Wopts),
    Prof = al_nth(1, Wopts),
    InlineP = al_nth(2, Wopts),
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, true, nil, nil, TopFn),
    Lr = xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false ->
            Hfuncs = al_car(al_cdr(Lr)),
            ChunkData = al_cdr(al_cdr(Lr)),
            DataMap = xa_air_build_data_map_loop(ChunkData, #{}),
            DataKinds = xa_air_h2l_build_data_kinds(ChunkData, #{}),
            Hfuncs1 = case al_truthy(InlineP) of
                true -> xa_air_opt_h_known_clo_local(Hfuncs);
                false -> Hfuncs
            end,
            Objpfx = xa_cat3("_c", al_str(K), "_"),
            FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs1, FnLblMap0, Objpfx, 0),
            M0a = xa_cmod_upd(
                Cmodp,
                ':code',
                nil,
                ':cold',
                nil,
                ':id',
                BaseId,
                ':lams',
                nil,
                ':symord',
                nil,
                ':strord',
                nil,
                ':bigord',
                nil,
                ':quos',
                nil,
                ':data',
                nil
            ),
            M0 = xa_cmod_upd(
                M0a,
                ':data',
                xa_air_emit_lam_clos_loop(Hfuncs1, FnLblMap, TopFn, FnLblMap0, xa_cmod_xcmdata(M0a))
            ),
            BcloTbl = case al_truthy(InitJitP) of
                true -> #{};
                false -> xa_air_rt_bclo_table()
            end,
            Target = xa_air_ra_target_x64(),
            Pctx = case (Prof =:= nil orelse Prof =:= []) of
                true -> nil;
                false -> al_cons(xa_cmod_xcmfuns(M0), TopFn)
            end,
            Res = xa_air_m4b_par_fused_chunk_loop(
                Hfuncs1,
                DataKinds,
                FnLblMap,
                DataMap,
                BcloTbl,
                M0,
                xa_stream_new(0, nil),
                nil,
                Target,
                InitJitP,
                #{},
                nil,
                #{},
                nil,
                Pctx
            ),
            Mf = al_nth(0, Res),
            Csst = al_nth(1, Res),
            Sdefs = al_nth(2, Res),
            Jit0 = al_nth(3, Res),
            Bseen0 = al_nth(4, Res),
            Bacc0 = al_nth(5, Res),
            RtRefs = al_nth(6, Res),
            B1 = case al_truthy(Jit0) of
                true -> al_cons(Bseen0, Bacc0);
                false -> xa_air_rt_scan_sexp_bclos(ChunkData, BcloTbl, Bseen0, Bacc0)
            end,
            B2 = case al_truthy(Jit0) of
                true -> B1;
                false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(Mf), BcloTbl, al_car(B1), al_cdr(B1))
            end,
            B3 = case al_truthy(Jit0) of
                true -> B2;
                false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(Mf), BcloTbl, al_car(B2), al_cdr(B2))
            end,
            Bclos = case al_truthy(Jit0) of
                true -> nil;
                false -> lists:reverse(al_cdr(B3))
            end,
            JitF = case Jit0 of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_rt_any_jit_ref_p(Bclos)
            end,
            Cpos0 = al_car(Csst),
            Cpad = xa_align16_pad(Cpos0),
            Cpos = al_wrap((Cpos0 + Cpad)),
            Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
            Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
            Pchunk = [
                Cpos,
                al_nth(0, Packed),
                al_nth(1, Packed),
                al_nth(2, Packed),
                Sdefs,
                xa_cmod_xcmcold(Mf),
                xa_cmod_xcmsymord(Mf),
                xa_cmod_xcmstrord(Mf),
                xa_cmod_xcmbigord(Mf),
                xa_cmod_xcmquos(Mf),
                xa_cmod_xcmdata(Mf)
            ],
            [
                Pchunk,
                JitF,
                Bclos,
                case al_truthy(JitF) of
                    true -> nil;
                    false -> RtRefs
                end
            ]
    end.

%% Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs.
xa_air_m4b_unpack_fused_loop(RawVec, Idx, N, ChunksRev, JitP, Bseen, Bacc, Rseen, Racc, HasQuosP) ->
    case (Idx >= N) of
        true -> [xa_air_list_to_vec(lists:reverse(ChunksRev)), JitP, lists:reverse(Bacc), Racc, HasQuosP];
        false ->
            It = al_at(RawVec, Idx),
            Pch = al_nth(0, It),
            Cjit = al_nth(1, It),
            Cbclos = al_nth(2, It),
            Crefs = al_nth(3, It),
            Njit = case JitP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Cjit end,
            Nhq = case HasQuosP of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    (not al_null(al_nth(9, Pch)))
            end,
            Br = case al_truthy(Njit) of
                true -> al_cons(Bseen, Bacc);
                false -> xa_air_m4b_dedup_refs_loop(Cbclos, Bseen, Bacc)
            end,
            Rr = case al_truthy(Njit) of
                true -> al_cons(Rseen, Racc);
                false -> xa_air_m4b_dedup_refs_loop(Crefs, Rseen, Racc)
            end,
            xa_air_m4b_unpack_fused_loop(
                RawVec,
                al_wrap((Idx + 1)),
                N,
                al_cons(Pch, ChunksRev),
                Njit,
                al_car(Br),
                al_cdr(Br),
                al_car(Rr),
                al_cdr(Rr),
                Nhq
            )
    end.

%% Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
%% runtime when the program can JIT, else the routines its references reach plus element 4, the kept-name set.
xa_air_m4b_select_rt_raw(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, BcloTbl) ->
    case al_truthy(UsesJitP) of
        true -> xa_air_rt_full_raw_and_lbl_map();
        false ->
            Er0 = xa_air_m4b_extra_roots_opts(Cmod0b, BcloRefs0, BcloTbl, nil),
            ExtraRoots = case al_truthy(HasQuosP) of
                true -> ["rt_b_cons" | ["rt_b_map_from_pairs" | ["rt_b_f64" | al_cons("rt_cstr_to_num", Er0)]]];
                false -> Er0
            end,
            R1 = xa_air_rt_shaken_raw_from_refs("x86-64", URefs, ExtraRoots),
            Nm1 = xa_air_rt_rform_names_map(al_nth(1, R1), #{}),
            case (al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", Nm1)) andalso
                (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", Nm1)))) of
                true ->
                    R2 = xa_air_rt_shaken_raw_from_refs("x86-64", URefs, al_cons("rt_sandbox_worker_main", ExtraRoots)),
                    xa_append_fast(R2, [xa_air_rt_rform_names_map(al_nth(1, R2), #{})]);
                false -> xa_append_fast(R1, [Nm1])
            end
    end.

%% M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
%% stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
%% collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
xa_air_m4b_stage2_rt_from_refs(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, JitNoteP) ->
    BcloTbl = xa_air_rt_bclo_table(),
    Raw = xa_air_m4b_select_rt_raw(URefs, Cmod0b, UsesJitP, BcloRefs0, HasQuosP, BcloTbl),
    RtData = al_nth(0, Raw),
    RtRforms = al_nth(1, Raw),
    RtFnLblMap = al_nth(3, Raw),
    Sst0 = xa_stream_new(
        case al_truthy(JitNoteP) of
            true -> xa_elf_air_jit_code_off();
            false -> 176
        end,
        nil
    ),
    Sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, Sst0),
    Sst1 = case al_truthy(UsesJitP) of
        true -> xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, Sst1a);
        false ->
            Stubs = xa_air_m4b_nonjit_stubs_ir(al_nth(4, Raw)),
            case (Stubs =:= nil orelse Stubs =:= []) of
                true -> Sst1a;
                false -> xa_stream_add_ir(Stubs, 4194304, Sst1a)
            end
    end,
    RtDm = xa_be_x64_build_data_map_loop(RtData, #{}),
    Rpr = xa_air_par_lower_compile_rt(
        RtRforms,
        "x86-64",
        al_nth(2, Raw),
        case al_truthy(UsesJitP) of
            true -> nil;
            false -> BcloTbl
        end,
        RtData,
        RtFnLblMap,
        RtDm,
        Cmod0b,
        Sst1
    ),
    Cmod0d = al_nth(0, Rpr),
    Sst2 = al_nth(1, Rpr),
    BcloRefs = case al_truthy(UsesJitP) of
        true -> maps:keys(BcloTbl);
        false ->
            xa_air_m4b_merge_bclos(
                BcloRefs0,
                xa_air_rt_bclo_refs_from_fn_lists(al_nth(2, Rpr), RtData, Cmod0b, BcloTbl)
            )
    end,
    JitSyms = case al_truthy(UsesJitP) of
        true ->
            RtData0 = xa_air_m4b_rt_data_opts(BcloRefs, nil),
            DefLbls = xa_air_m4b_collect_data_lbls(RtData0, xa_lbl_put("xa_bss_base", true, al_nth(1, Sst2))),
            xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(RtFnLblMap), DefLbls, nil);
        false -> nil
    end,
    [Cmod0d, Sst2, BcloRefs, JitSyms].

%% Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
xa_air_m4b_par_vhl_chunk(Task) ->
    BaseDid = al_nth(0, Task),
    ChunkDefs = al_nth(1, Task),
    FnSigs = al_nth(2, Task),
    TopFn = al_nth(3, Task),
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, true, nil, nil, TopFn),
    Lr = xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> Lr;
        false ->
            Hfuncs = al_car(al_cdr(Lr)),
            ChunkData = al_cdr(al_cdr(Lr)),
            DataKinds = xa_air_h2l_build_data_kinds(ChunkData, #{}),
            Lfuncs = xa_air_par_vhl_list(Hfuncs, DataKinds, nil, nil),
            xa_air_ok(al_cons(Lfuncs, ChunkData))
    end.

%% M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
% !caps: (!jit !io !try)
xa_air_m4b_stage1_user(Forms, CapsStr, Shk, Pure, O2) ->
    Cmod0 = xa_air_prep_cmod_opts(Forms, CapsStr, Shk, nil, Pure, O2, nil, nil, true),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod0)) + xa_list_len(xa_cmod_xcmtops(Cmod0)))),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Sb = xa_cmod_sandbox_p(Cmod0),
    VerifyP = case Sb of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_null(xa_cmod_caps(Cmod0)))
    end,
    ParP = ((Sb =:= nil orelse Sb =:= []) andalso
        (VerifyP =:= nil orelse VerifyP =:= []) andalso
        (NF0 >= 160)),
    ResPr = case al_truthy(ParP) of
        true ->
            Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
            case al_truthy(xa_air_err_p(Sr)) of
                true -> error(al_cdr(Sr));
                false ->
                    FnSigs = al_nth(0, al_cdr(Sr)),
                    Defs = al_nth(1, al_cdr(Sr)),
                    NDefs = xa_list_len(Defs),
                    Nworkers = 8,
                    Qd = al_div(NDefs, Nworkers),
                    Rd = al_mod(NDefs, Nworkers),
                    Tasks = xa_air_split_chunks_loop(Defs, 0, Nworkers, Qd, Rd, 0, 1000000, FnSigs, TopFn, nil, nil, nil, nil),
                    ResVec = pmap_vec(fun xa_air_m4b_par_vhl_chunk/1, Tasks),
                    Mpr = xa_air_merge_lower_chunks(ResVec, 0, nil, nil),
                    Lfuncs = al_car(Mpr),
                    ModData = al_cdr(Mpr),
                    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs, FnLblMap0, 0),
                    Cmod0b = xa_air_emit_lam_clos(Lfuncs, FnLblMap, TopFn, Cmod0),
                    DataMap = xa_air_build_data_map_loop(ModData, #{}),
                    Lmod = xa_air_mk_mod("module", ModData, Lfuncs, ["target-independent"]),
                    [FnLblMap, Cmod0b, DataMap, Lmod]
            end;
        false ->
            Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            Hfuncs0 = xa_air_mod_funcs(Hmod),
            ModData_1 = xa_air_mod_data(Hmod),
            FnLblMap_1 = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
            Cmod0b_1 = xa_air_emit_lam_clos(Hfuncs0, FnLblMap_1, TopFn, Cmod0),
            DataMap_1 = xa_air_build_data_map_loop(ModData_1, #{}),
            Lmod_1 = xa_air_opt_compile_hmod(nil, Hmod),
            [FnLblMap_1, Cmod0b_1, DataMap_1, Lmod_1]
    end,
    FnLblMap_2 = al_nth(0, ResPr),
    Cmod0b_2 = al_nth(1, ResPr),
    DataMap_2 = al_nth(2, ResPr),
    Lmod_2 = al_nth(3, ResPr),
    UsesJitP = xa_air_rt_mod_uses_jit_p(Lmod_2),
    BcloRefs0 = xa_air_rt_collect_bclo_refs(Lmod_2, Cmod0b_2),
    [TopFn, FnLblMap_2, Cmod0b_2, DataMap_2, Lmod_2, UsesJitP, BcloRefs0].

%% M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
%% compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
xa_air_m4b_stage2_rt_opts(Lmod, Cmod0b, UsesJitP, BcloRefs0, JitNoteP) ->
    URefs = case (al_truthy(UsesJitP) orelse (Lmod =:= nil orelse Lmod =:= [])) of
        true -> nil;
        false -> xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(Lmod), nil)
    end,
    xa_air_m4b_stage2_rt_from_refs(URefs, Cmod0b, UsesJitP, BcloRefs0, nil, JitNoteP).

%% M4b Stage 2: select full or shaken AIR runtime, emit trampolines + compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
xa_air_m4b_stage2_rt(Lmod, Cmod0b, UsesJitP, BcloRefs0) ->
    xa_air_m4b_stage2_rt_opts(Lmod, Cmod0b, UsesJitP, BcloRefs0, nil).

%% True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
%% so it carries the `M4B_X64_JIT_V01` ELF note that `alien --backend air-m4b --jit-aln` requires.
%% Get the named export's membership without rebuilding the full ordered exports list.
xa_air_m4b_jit_note_p(UsesJitP, Cmod) ->
    case al_truthy(UsesJitP) of
        true ->
            case al_truthy(xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(Cmod))) of
                true ->
                    case al_truthy(xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(Cmod))) of
                        true ->
                            begin
                                Exports = xa_cmod_xcmexports(Cmod),
                                case (Exports =:= nil orelse Exports =:= []) of
                                    true -> al_null(xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(Cmod)));
                                    false -> xa_str_in_list_p("xa-jit-compile", Exports)
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
xa_air_m4b_stage3_compile(Lfuncs, FnLblMap, DataMap, Cmod0d, TopFn, Sst2) ->
    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0d), nil, nil),
    Fpr = xa_air_par_compile_fns(al_car(FSp), nil, FnLblMap, DataMap, Cmod0d, nil, Sst2),
    Cmod1 = xa_cmod_upd(al_car(Fpr), ':code', nil),
    Sst3 = al_cdr(Fpr),
    Tpr = xa_air_compile_top_irs(al_cdr(FSp), FnLblMap, DataMap, Cmod1, nil, nil),
    Ipr = xa_air_m4b_compile_init_program(al_car(Tpr), TopFn, Sst3),
    Modf = al_car(Ipr),
    Sstf = xa_air_stream_irs(al_cdr(Tpr), al_cdr(Ipr)),
    al_cons(Modf, Sstf).

%% Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
%% `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    xa_compile_air_m4b_cmod_elf(
        xa_air_prep_cmod_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, true),
        Prof
    ).

%% Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
%% it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
%% Select the compiled image only when the inlining delta stays below 1% of the original ELF size.
% !caps: (!jit !try)
xa_compile_air_m4b_cmod_elf(Cmod, Prof) ->
    VerifyP = case xa_cmod_sandbox_p(Cmod) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_null(xa_cmod_caps(Cmod)))
    end,
    Enabled = case al_truthy(xa_cmod_o2_p(Cmod)) of
        true ->
            ((not al_truthy(VerifyP)) andalso (not al_truthy(xa_air_m4b_no_inline_p(Cmod, Prof))));
        false -> nil
    end,
    Plan = case al_truthy(Enabled) of
        true -> xa_air_m4b_inline_plan(Cmod);
        false -> #{}
    end,
    Baseline = xa_compile_air_m4b_cmod_elf_plan(Cmod, Prof),
    Alt = case (al_len(Plan) =:= 0) of
        true -> nil;
        false -> xa_air_m4b_inline_elf(Cmod, Plan)
    end,
    case (al_truthy(Alt) andalso ((al_car(Alt) * 100) =< (al_car(Baseline) * 101))) of
        true -> Alt;
        false -> Baseline
    end.

%% Compile the rewritten module with the normal M4b runtime and codegen stages.
xa_air_m4b_inline_elf(Cmod, Plan) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod), 0),
    Rw = xa_air_m4b_inline_module(Cmod, TopFn, Plan),
    case (Rw =:= nil orelse Rw =:= []) of
        true -> nil;
        false ->
            Ord = xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(Cmod), al_cdr(Rw), nil),
            Next = xa_cmod_upd(Cmod, ':funord', Ord),
            xa_air_m4b_finish_hmod(Next, TopFn, nil, true, true, al_car(Rw))
    end.

%% Emit the unchanged M4b pipeline for normal builds and as the size-guard reference.
% !caps: (!jit !try)
xa_compile_air_m4b_cmod_elf_plan(Cmod0, Prof) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod0)) + xa_list_len(xa_cmod_xcmtops(Cmod0)))),
    Sb = xa_cmod_sandbox_p(Cmod0),
    VerifyP = case Sb of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_null(xa_cmod_caps(Cmod0)))
    end,
    NoInl = xa_air_m4b_no_inline_p(Cmod0, Prof),
    InlineP = case al_truthy(xa_cmod_o2_p(Cmod0)) of
        true ->
            ((NoInl =:= nil orelse NoInl =:= []) andalso (VerifyP =:= nil orelse VerifyP =:= []));
        false -> nil
    end,
    ParFusedP = ((Sb =:= nil orelse Sb =:= []) andalso
        (VerifyP =:= nil orelse VerifyP =:= []) andalso
        (NF0 >= 64)),
    case al_truthy(ParFusedP) of
        true ->
            FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
            Sr = xa_air_l_scan_cmod(Cmod0, TopFn, nil),
            case al_truthy(xa_air_err_p(Sr)) of
                true -> error(al_cdr(Sr));
                false ->
                    FnSigs = al_nth(0, al_cdr(Sr)),
                    DSp = xa_air_split_top_defs(al_nth(1, al_cdr(Sr)), TopFn, nil, nil),
                    Defs = al_car(DSp),
                    TopDefs = al_cdr(DSp),
                    Funs0 = xa_cmod_xcmfuns(Cmod0),
                    PreJitP = ((not al_null(xa_sb_get("xa-jit-compile", Funs0))) orelse
                        (not al_null(xa_sb_get("xa-jit-compile-sandbox", Funs0))) orelse
                        (not al_null(xa_sb_get("xa_jit_compile", Funs0))) orelse
                        (not al_null(xa_sb_get("xa_jit_compile_sandbox", Funs0)))),
                    Nworkers = case (NF0 >= 160) of
                        true -> 8;
                        false -> 4
                    end,
                    Cmodp = xa_par_preintern_loop(
                        xa_cmod_xcmtops(Cmod0),
                        xa_par_preintern_defuns(xa_cmod_xcmfunord(Cmod0), Cmod0)
                    ),
                    Cmodw = xa_air_m4b_worker_cmod(Cmodp, Prof),
                    Id0 = xa_cmod_xcmid(Cmodp),
                    Wopts = [PreJitP, Prof, InlineP],
                    Tasks = xa_air_split_fused_chunks_loop(
                        Defs,
                        0,
                        Nworkers,
                        0,
                        0,
                        Id0,
                        Cmodw,
                        FnSigs,
                        FnLblMap0,
                        TopFn,
                        Wopts,
                        nil
                    ),
                    RawVec = pmap_vec(fun xa_air_m4b_par_fused_chunk/1, Tasks),
                    TopRaw = case (TopDefs =:= nil orelse TopDefs =:= []) of
                        true -> nil;
                        false ->
                            xa_air_m4b_par_fused_chunk(
                                [
                                    Nworkers,
                                    (Id0 + ((Nworkers + 1) * 10000000)),
                                    ((Nworkers + 1) * 1000000),
                                    TopDefs,
                                    Cmodw,
                                    FnSigs,
                                    FnLblMap0,
                                    TopFn,
                                    Wopts
                                ]
                            )
                    end,
                    Unp0 = xa_air_m4b_unpack_fused_loop(RawVec, 0, al_len(RawVec), nil, PreJitP, #{}, nil, #{}, nil, nil),
                    Unp = case (TopRaw =:= nil orelse TopRaw =:= []) of
                        true -> Unp0;
                        false ->
                            TUnp = xa_air_m4b_unpack_fused_loop(
                                al_vec([TopRaw]),
                                0,
                                1,
                                nil,
                                al_nth(1, Unp0),
                                #{},
                                nil,
                                #{},
                                nil,
                                al_nth(4, Unp0)
                            ),
                            Tj = al_nth(1, TUnp),
                            Tb = case al_truthy(Tj) of
                                true -> nil;
                                false -> xa_air_m4b_merge_bclos(al_nth(2, TUnp), al_nth(2, Unp0))
                            end,
                            Tr = case al_truthy(Tj) of
                                true -> nil;
                                false -> xa_append_fast(al_nth(3, TUnp), al_nth(3, Unp0))
                            end,
                            [al_nth(0, Unp0), Tj, Tb, Tr, al_nth(4, TUnp)]
                    end,
                    UserResVec = al_nth(0, Unp),
                    TopCres = case (TopRaw =:= nil orelse TopRaw =:= []) of
                        true -> nil;
                        false -> al_nth(0, TopRaw)
                    end,
                    JitChunks = al_nth(1, Unp),
                    ChunkBclos = al_nth(2, Unp),
                    URefs = al_nth(3, Unp),
                    HasQuosP = al_nth(4, Unp),
                    CmodBclos = case al_truthy(JitChunks) of
                        true -> nil;
                        false -> xa_air_rt_collect_bclo_refs(nil, Cmodp)
                    end,
                    BcloRefs0 = case al_truthy(JitChunks) of
                        true -> nil;
                        false -> xa_air_m4b_merge_bclos(ChunkBclos, CmodBclos)
                    end,
                    UsesJitP = case JitChunks of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_air_rt_any_jit_ref_p(BcloRefs0)
                    end,
                    JitNoteP = xa_air_m4b_jit_note_p(UsesJitP, Cmodp),
                    CmodRt0 = xa_cmod_upd(Cmodp, ':id', (Id0 + 100000000)),
                    S2 = xa_air_m4b_stage2_rt_from_refs(URefs, CmodRt0, UsesJitP, BcloRefs0, HasQuosP, JitNoteP),
                    Cmod0d = al_nth(0, S2),
                    Sst2 = al_nth(1, S2),
                    BcloRefs = al_nth(2, S2),
                    JitSyms = al_nth(3, S2),
                    Pos0 = al_car(Sst2),
                    Pad0 = xa_align16_pad(Pos0),
                    Pos0a = al_wrap((Pos0 + Pad0)),
                    Acc0a = xa_push_nops(Pad0, al_nth(2, Sst2)),
                    Fpr = xa_par_merge_chunks_opts(
                        UserResVec,
                        0,
                        Cmod0d,
                        4194304,
                        Pos0a,
                        al_nth(1, Sst2),
                        Acc0a,
                        xa_cmod_xcmcold(Cmod0d),
                        xa_cmod_xcmsyms(Cmod0d),
                        xa_cmod_xcmsymord(Cmod0d),
                        xa_cmod_xcmstrs(Cmod0d),
                        xa_cmod_xcmstrord(Cmod0d),
                        xa_cmod_xcmbigs(Cmod0d),
                        xa_cmod_xcmbigord(Cmod0d),
                        xa_cmod_xcmquos(Cmod0d),
                        xa_cmod_xcmdata(Cmod0d),
                        true
                    ),
                    Cmod1a = xa_cmod_upd(al_car(Fpr), ':code', nil),
                    Cmod1 = case (TopCres =:= nil orelse TopCres =:= []) of
                        true -> Cmod1a;
                        false -> xa_air_merge_chunk_cmod(TopCres, Cmod1a)
                    end,
                    Sst3 = al_cdr(Fpr),
                    Ipr = xa_air_m4b_compile_init_program(Cmod1, TopFn, Sst3),
                    Modf = al_car(Ipr),
                    Sstf0 = al_cdr(Ipr),
                    Sstf = case (TopCres =:= nil orelse TopCres =:= []) of
                        true -> Sstf0;
                        false -> xa_air_append_chunk_code(TopCres, 4194304, Sstf0)
                    end,
                    BcloRefsF = case al_truthy(UsesJitP) of
                        true -> BcloRefs;
                        false -> xa_air_m4b_merge_bclos(BcloRefs, xa_air_rt_collect_bclo_refs(nil, Modf))
                    end,
                    Rtdata = xa_air_m4b_rt_data_opts(BcloRefsF, JitSyms),
                    Udata = xa_build_user_data(Modf),
                    xa_stream_finish_elf_opts(
                        Sstf,
                        Rtdata,
                        Udata,
                        0,
                        case al_truthy(JitNoteP) of
                            true -> ("M4B_X64_" ++ "JIT_V01");
                            false -> nil
                        end
                    )
            end;
        false ->
            Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            xa_air_m4b_finish_hmod(Cmod0, TopFn, Prof, InlineP, NoInl, Hmod)
    end.

%% Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
xa_air_m4b_finish_hmod(Cmod0, TopFn, Prof, InlineP, NoInl, Hmod) ->
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    ModData = xa_air_mod_data(Hmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(Hfuncs0, FnLblMap, TopFn, Cmod0),
    DataMap = xa_air_build_data_map_loop(ModData, #{}),
    Hfuncs1 = case al_truthy(InlineP) of
        true -> xa_air_opt_h_inline_m4b_fns(Hfuncs0, xa_air_opt_h_inline_build_data_kinds(ModData, #{}));
        false -> Hfuncs0
    end,
    Hmod1 = case al_truthy(InlineP) of
        true -> xa_air_mk_mod(xa_air_mod_name(Hmod), ModData, Hfuncs1, xa_air_mod_attrs(Hmod));
        false -> Hmod
    end,
    Lmod0 = xa_air_opt_compile_hmod_opts(
        nil,
        Hmod1,
        case InlineP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> NoInl end
    ),
    Lmod = case (Prof =:= nil orelse Prof =:= []) of
        true -> Lmod0;
        false ->
            xa_air_mk_mod(
                xa_air_mod_name(Lmod0),
                xa_air_mod_data(Lmod0),
                xa_air_attach_prof_fids_loop(xa_air_mod_funcs(Lmod0), xa_cmod_xcmfuns(Cmod0b), TopFn, nil),
                xa_air_mod_attrs(Lmod0)
            )
    end,
    UsesJitP = xa_air_rt_mod_uses_jit_p(Lmod),
    JitNoteP = xa_air_m4b_jit_note_p(UsesJitP, Cmod0b),
    BcloRefs0 = xa_air_rt_collect_bclo_refs(Lmod, Cmod0b),
    S2 = xa_air_m4b_stage2_rt_opts(Lmod, Cmod0b, UsesJitP, BcloRefs0, JitNoteP),
    Cmod0d = al_nth(0, S2),
    Sst2 = al_nth(1, S2),
    BcloRefs = al_nth(2, S2),
    JitSyms = al_nth(3, S2),
    Ipr = xa_air_m4b_stage3_compile(xa_air_mod_funcs(Lmod), FnLblMap, DataMap, Cmod0d, TopFn, Sst2),
    Modf = al_car(Ipr),
    Sstf = al_cdr(Ipr),
    BcloRefsF = case al_truthy(UsesJitP) of
        true -> BcloRefs;
        false -> xa_air_m4b_merge_bclos(BcloRefs, xa_air_rt_collect_bclo_refs(nil, Modf))
    end,
    Rtdata = xa_air_m4b_rt_data_opts(BcloRefsF, JitSyms),
    Udata = xa_build_user_data(Modf),
    xa_stream_finish_elf_opts(
        Sstf,
        Rtdata,
        Udata,
        0,
        case al_truthy(JitNoteP) of
            true -> ("M4B_X64_" ++ "JIT_V01");
            false -> nil
        end
    ).

%% Default-option M4b build (no profiling, contracts, or tracing).
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_full(Forms, CapsStr, Shk, Pure, O2) ->
    xa_compile_air_m4b_elf_full_prof(Forms, CapsStr, Shk, nil, Pure, O2, nil, nil).

%% Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf_packed(Forms) ->
    xa_compile_air_m4b_elf_full(Forms, "all", true, true, nil).

%% Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_m4b_elf(Forms) ->
    Packed = xa_compile_air_m4b_elf_packed(Forms),
    xa_chunks_to_hex_loop(al_cdr(Packed), nil).

%% Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
%% no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
xa_daemon_prefix() ->
    nil.

%% Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
%% prefix is unused), so a portable-runtime compiler's daemon never reaches the legacy x86-64 pipeline.
% !caps: (!jit !io !try)
xa_daemon_compile(Forms, _Pfx) ->
    xa_compile_air_m4b_elf_packed(Forms).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

