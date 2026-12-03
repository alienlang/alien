% [Alien pure view (erlang) | 493 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xa_be_a64_fixnum_fits/1, xa_be_a64_i32_fits/1, xa_be_a64_align_up/2, xa_be_a64_max2/2, xa_be_a64_in_list_p/2, xa_be_a64_join_errs_loop/2, xa_be_a64_join_errs/1, xa_be_a64_hex_digit/1, xa_be_a64_parse_hex_loop/4, xa_be_a64_u64_to_i64/1, xa_be_a64_parse_hex_i64/1, xa_be_a64_float_special_bits/1, xa_be_a64_norm_qval_push_vec/4, xa_be_a64_norm_qval_map_alist/3, xa_be_a64_norm_qval_loop/2, xa_be_a64_norm_qval_take/4, xa_be_a64_norm_qval/1, xa_be_a64_fn_lbl/2, xa_be_a64_clo_lbl/2, xa_be_a64_fn_arity/2, xa_be_a64_vec_to_list_loop/4, xa_be_a64_vec_to_list/1, xa_be_a64_cc_code/1, xa_be_a64_invert_cc/1, xa_be_a64_chk_reg31/2, xa_be_a64_chk_u/3, xa_be_a64_chk_s/4, xa_be_a64_u32/1, xa_be_a64_movw_word/4, xa_be_a64_dproc2_word/4, xa_be_a64_dproc3_word/5, xa_be_a64_imm12_word/4, xa_be_a64_bitm_word/6, xa_be_a64_ldst_unscaled_word/4, xa_be_a64_ldst_reg_word/5, xa_be_a64_ldst_scaled_word/5, xa_be_a64_pair_word/5, xa_be_a64_lookup_lbl/3, xa_be_a64_adrp_words_addr/3, xa_be_a64_adrp_words/4, xa_be_a64_branch_delta_word/3, xa_be_a64_branch_word/4, xa_be_a64_bcond_word/4, xa_be_a64_bcond_far_words/4, xa_be_a64_cbz_word/5, xa_be_a64_cbz_far_words/5, xa_be_a64_tbz_word/6, xa_be_a64_tbz_far_words/6, xa_be_a64_inst_word/3, xa_be_a64_u64_chunks/1, xa_be_a64_count_eq/3, xa_be_a64_emit_imm64_movk_loop/6, xa_be_a64_emit_imm64_onto/3, xa_be_a64_bitmask_match_loop/2, xa_be_a64_count_ones_u64/2, xa_be_a64_encode_bitmask_sub_one/4, xa_be_a64_encode_bitmask_sub/2, xa_be_a64_encode_bitmask/1, xa_be_a64_bm0_op/1, xa_be_a64_emit_bitm_op_onto/7, xa_be_a64_emit_add_off_onto/5, xa_be_a64_ld_unscaled_op/1, xa_be_a64_st_unscaled_op/1, xa_be_a64_ld_scaled_op/1, xa_be_a64_st_scaled_op/1, xa_be_a64_wk_scale/1, xa_be_a64_off_direct_p/2, xa_be_a64_emit_load_off_onto/6, xa_be_a64_emit_store_off_onto/6, xa_be_a64_align_pad/2, xa_be_a64_data_form_p/1, xa_be_a64_bind_pending/4, xa_be_a64_form_size/2, xa_be_a64_layout_loop/5, xa_be_a64_widen_bcond_loop/6, xa_be_a64_has_oob_tbz_p/4, xa_be_a64_layout_code_fixpoint/3, xa_be_a64_encode_loop/5, xa_be_a64_push_ehdr/3, xa_be_a64_push_phdr/7, xa_be_a64_emit_elf/3, xa_be_a64_peep_nop_p/1, xa_be_a64_peep_emit/2, xa_be_a64_peep_loop/2, xa_be_a64_peephole/1, xa_be_a64_stream_new/2, xa_be_a64_push_nop_words/2, xa_be_a64_fn_collect_str_lbls/2, xa_be_a64_fn_widen_ext_br/3, xa_be_a64_fn_bind_pending/6, xa_be_a64_fn_layout_loop/7, xa_be_a64_fn_has_oob_tbz_p/5, xa_be_a64_fn_widen_bcond_loop/7, xa_be_a64_fn_layout_fixpoint/5, xa_be_a64_fn_enc_rel_br/8, xa_be_a64_fn_encode_loop/8, xa_be_a64_stream_add_fn_ir/3, xa_be_a64_stream_finish_chunk/1, xa_be_a64_shift_sdefs/3, xa_be_a64_shift_chunks_loop/5, xa_be_a64_resolve_rels_loop/4, xa_be_a64_push_resolved_chunks/3, xa_be_a64_par_merge_packed/3, xa_be_a64_norm_raw_form/1, xa_be_a64_norm_raw_forms/2, xa_be_a64_emit_raw_elf/1, xa_be_a64_c_clobbers/0, xa_be_a64_rt_variadic_p/1, xa_be_a64_rt_nogc_p/1, xa_be_a64_rt_fixed_arity_1/1, xa_be_a64_rt_fixed_arity_2/1, xa_be_a64_rt_abi/1, xa_be_a64_gpr_id/1, xa_be_a64_fpr_id/1, xa_be_a64_fr_counted_p/1, xa_be_a64_fr_frameless_p/1, xa_be_a64_fr_n_gc_ra/1, xa_be_a64_fr_max_stage/1, xa_be_a64_fr_n_tot/1, xa_be_a64_fr_stage_start/1, xa_be_a64_fr_saved_roots/1, xa_be_a64_fr_saved_raw_offs/1, xa_be_a64_fr_saved_rawsave/1, xa_be_a64_fr_saved_fpsave/1, xa_be_a64_fr_raw_map/1, xa_be_a64_fr_tmp0/1, xa_be_a64_fr_tmp1/1, xa_be_a64_fr_tmp2/1, xa_be_a64_fr_tmp3/1, xa_be_a64_fr_tot_below/1, xa_be_a64_fr_vrep_m/1, xa_be_a64_fr_has_simd/1, xa_be_a64_fr_live_m/1, xa_be_a64_fr_prof_fid/1, xa_be_a64_fr_prof_off/1, xa_be_a64_fr_alloca_base/1, xa_be_a64_fr_alloca_map/1, xa_be_a64_attr_flag_p/2, xa_be_a64_switch_jtbl_scan/4, xa_be_a64_switch_jtbl_info/2, xa_be_a64_scan_raw_slots/6, xa_be_a64_vregs_has_simd_p/3, xa_be_a64_split_raw_slots/5, xa_be_a64_map_16b_slots/3, xa_be_a64_map_8b_slots/3, xa_be_a64_extract_root_regs/2, xa_be_a64_map_saved_regs/3, xa_be_a64_count_params_kinds/3, xa_be_a64_count_args_kinds/4, xa_be_a64_fn_has_any_call_p/3, xa_be_a64_insts_have_call_p/3, xa_be_a64_inst_stage_need/1, xa_be_a64_term_stage_need/1, xa_be_a64_blk_max_stage/4, xa_be_a64_fn_max_stage/4, xa_be_a64_movs_need_tmp_p/1, xa_be_a64_parcopies_need_tmp_p/1, xa_be_a64_term_may_use_tmp_p/2, xa_be_a64_fn_uses_tmp_p/4, xa_be_a64_live_vids_map/2, xa_be_a64_build_frame_opts/5, xa_be_a64_build_frame/4, xa_be_a64_resolve_loc_typed/3, xa_be_a64_resolve_loc/2, xa_be_a64_gc_slot_off/1, xa_be_a64_stage_slot_off/2, xa_be_a64_stage_argv_off/2, xa_be_a64_emit/2, xa_be_a64_emit_cold/2, xa_be_a64_new_lbl/2, xa_be_a64_new_data_lbl/2, xa_be_a64_emit_imm64/3, xa_be_a64_emit_add_off/5, xa_be_a64_emit_load_off/6, xa_be_a64_emit_store_off/6, xa_be_a64_emit_bitm/7, xa_be_a64_op_gpr_id/1, xa_be_a64_op_fpr_id/1, xa_be_a64_pick_temp_loop/2, xa_be_a64_pick_gpr_temp/1, xa_be_a64_pick_fpr_temp/1, xa_be_a64_load_gpr/3, xa_be_a64_store_gpr/3, xa_be_a64_load_fpr/4, xa_be_a64_fpr_save_st/5, xa_be_a64_fpr_rest_st/5, xa_be_a64_store_fpr/4, xa_be_a64_mov_xloc/4, xa_be_a64_emit_parcopy_movs/3, xa_be_a64_emit_static_f64_box/3, xa_be_a64_emit_byte_list_data/2, xa_be_a64_emit_i64_list_data/2, xa_be_a64_emit_i32_list_data/2, xa_be_a64_load_const_reg/5, xa_be_a64_vreg_loc/4, xa_be_a64_load_op_gpr/8, xa_be_a64_load_op_fpr_with_tmp/8, xa_be_a64_load_op_fpr/7, xa_be_a64_store_const_xloc/5, xa_be_a64_move_op_to_xloc/8, xa_be_a64_mir_mk_use_cfg/4, xa_be_a64_mir_add_uses_raw/9, xa_be_a64_mir_build_defs/10, xa_be_a64_mir_inst/5, xa_be_a64_collect_clo_self_insts/5, xa_be_a64_collect_clo_self_blks/5, xa_be_a64_mir_insts_loop/8, xa_be_a64_mir_blocks_loop/14, xa_be_a64_any_handler_blk_p/3, xa_be_a64_build_mir/2, xa_be_a64_save_regs_onto_gc/3, xa_be_a64_init_nil_slots_loop/3, xa_be_a64_save_raw_pairs/3, xa_be_a64_restore_roots_counted/3, xa_be_a64_restore_raw_pairs/3, xa_be_a64_emit_prof_entry/2, xa_be_a64_emit_prof_exit/2, xa_be_a64_collect_entry_names/2, xa_be_a64_fn_entry_aliases/2, xa_be_a64_emit_entry_aliases/2, xa_be_a64_sub_sp/2, xa_be_a64_emit_sb_fuel/1, xa_be_a64_emit_prologue_opts/5, xa_be_a64_emit_epilogue/2, xa_be_a64_extra_arg_slot_ok_p/2, xa_be_a64_entry_param_split/10, xa_be_a64_load_extra_params_loop/3, xa_be_a64_load_extra_params/4, xa_be_a64_clo_self_pairs/4, xa_be_a64_emit_entry_params/8, xa_be_a64_wrap_reg_width/4, xa_be_a64_emit_alu_gpr/11, xa_be_a64_emit_alu_ovf_core/11, xa_be_a64_emit_cmp_flags/8, xa_be_a64_emit_cmp_b1/9, xa_be_a64_emit_shift/10, xa_be_a64_emit_divrem/10, xa_be_a64_emit_addr_add/8, xa_be_a64_load_from_mem/6, xa_be_a64_emit_load/9, xa_be_a64_load_op_fpr_typed_with_tmp/9, xa_be_a64_load_op_fpr_typed/8, xa_be_a64_store_to_mem/10, xa_be_a64_emit_store/7, xa_be_a64_emit_idx_addr/10, xa_be_a64_zero_disp_p/1, xa_be_a64_disp_imm/1, xa_be_a64_imm_scale/1, xa_be_a64_reg_off_regs_ok_p/2, xa_be_a64_mty_access_size/1, xa_be_a64_emit_loadx/8, xa_be_a64_emit_storex/7, xa_be_a64_emit_store_wb/6, xa_be_a64_emit_alloc_const_fast/6, xa_be_a64_emit_alloc/10, xa_be_a64_emit_fill_clo_env/4, xa_be_a64_stage_args_loop/8, xa_be_a64_stage_argv_loop/8, xa_be_a64_scrub_stage_slots_loop/4, xa_be_a64_scrub_stage_slots/3, xa_be_a64_emit_clo_new/8, xa_be_a64_split_call_args/10, xa_be_a64_store_extra_call_args_loop/8, xa_be_a64_store_extra_call_args/7, xa_be_a64_load_imm_call_args/6, xa_be_a64_emit_fixed_args_setup/8, xa_be_a64_mv_reg_for_idx/1, xa_be_a64_emit_recv_fill_nil_xlocs/3, xa_be_a64_mv_build_parcopy_1to7/4, xa_be_a64_clamp_mv_regs_loop/4, xa_be_a64_mv_off_ok_p/1, xa_be_a64_fp_ret_count_ok_p/1, xa_be_a64_emit_recv_mv_extra_8plus/5, xa_be_a64_drop_first_n/2, xa_be_a64_emit_mv_gpr_recv_core/6, xa_be_a64_vname_live_p/3, xa_be_a64_split_recv_dsts/9, xa_be_a64_emit_recv_results/5, xa_be_a64_emit_argv_ptr/4, xa_be_a64_args_all_gpr_p/2, xa_be_a64_emit_call_clo/8, xa_be_a64_emit_call_rt/8, xa_be_a64_emit_scrub_list/3, xa_be_a64_find_scrub_locs/2, xa_be_a64_move_stage_to_dsts/7, xa_be_a64_emit_arena_exit/9, xa_be_a64_emit_catch_enter/4, xa_be_a64_emit_fpr_binop/11, xa_be_a64_emit_fma/10, xa_be_a64_emit_fcmp_flags/7, xa_be_a64_fcmp_single_cc/1, xa_be_a64_emit_fcmp/8, xa_be_a64_emit_atomic/9, xa_be_a64_vec_info/1, xa_be_a64_emit_v_load/8, xa_be_a64_emit_v_store/7, xa_be_a64_emit_v_broadcast_loop/7, xa_be_a64_emit_v_broadcast/8, xa_be_a64_simd_lane_step/10, xa_be_a64_simd_lane_loop/12, xa_be_a64_emit_v_lane_op/11, xa_be_a64_pack_movemask_loop/6, xa_be_a64_emit_v_movemask/8, xa_be_a64_simd_red_float_step/5, xa_be_a64_simd_red_float_loop/8, xa_be_a64_simd_red_int_loop/8, xa_be_a64_emit_v_reduce/8, xa_be_a64_sys_num/1, xa_be_a64_cmp_op_p/1, xa_be_a64_cmp_op_cc/1, xa_be_a64_sel_arm_kind/4, xa_be_a64_emit_memcpy_unroll/3, xa_be_a64_lower_inst/5, xa_be_a64_bref_var_pairs/6, xa_be_a64_bref_edge_movs/3, xa_be_a64_const_edge_args/7, xa_be_a64_edge_has_const_p/1, xa_be_a64_emit_edge_copies_movs/5, xa_be_a64_emit_edge_copies/5, xa_be_a64_emit_jump_to_bref/6, xa_be_a64_load_imm_typed_args/6, xa_be_a64_partition_ret_args/5, xa_be_a64_typed_reg_pairs/7, xa_be_a64_store_mv_extra_typed/7, xa_be_a64_emit_ret/4, xa_be_a64_store_mv_extra/8, xa_be_a64_mv_reg_pairs_typed/7, xa_be_a64_emit_mv_fwd_epilogue/2, xa_be_a64_emit_tailcall_clo/4, xa_be_a64_emit_switch_arms/9, xa_be_a64_jtbl_prep_arms/6, xa_be_a64_emit_jtbl_data/5, xa_be_a64_emit_jtbl_tramps/5, xa_be_a64_emit_switch_jtbl/6, xa_be_a64_mk_cond_br/3, xa_be_a64_emit_cond_br_core/9, xa_be_a64_emit_cc_br/8, xa_be_a64_emit_z_br/9, xa_be_a64_emit_fcmp2_br/8, xa_be_a64_count_ops_wl/2, xa_be_a64_count_insts_uses/4, xa_be_a64_count_fn_uses_blks/4, xa_be_a64_pow2_bit_loop/2, xa_be_a64_pow2_bit/1, xa_be_a64_type_bit_width/1, xa_be_a64_match_tbz_br/4, xa_be_a64_lower_tbz_br/9, xa_be_a64_match_tst_br/5, xa_be_a64_lower_tst_br/7, xa_be_a64_fusible_br_p/4, xa_be_a64_cmp_zero_arg/2, xa_be_a64_lower_fused_br/7, xa_be_a64_emit_trap_call/3, xa_be_a64_emit_trap_call_cold/3, xa_be_a64_trap_label/1, xa_be_a64_lower_term/6, xa_be_a64_collect_handler_params/7, xa_be_a64_emit_handler_entry/3, xa_be_a64_lower_blk_insts/7, xa_be_a64_lower_blks_loop/4, xa_be_a64_partition_cold_order/4, xa_be_a64_alloc_blk_lbls/4, xa_be_a64_chk_fx_p/1, xa_be_a64_chk_reg31_p/1, xa_be_a64_chk_gpr30_p/1, xa_be_a64_chk_cc_p/1, xa_be_a64_chk_one_inst/3, xa_be_a64_chk_neg_fp_p/1, xa_be_a64_ir_uses_neg_fp_p/1, xa_be_a64_chk_update_x16/2, xa_be_a64_chk_scan_loop/11, xa_be_a64_chk_local_refs/3, xa_be_a64_check_ir_opts/4, xa_be_a64_check_ir/3, xa_be_a64_emit_fn_body/14, xa_be_a64_compile_fn_opts/6, xa_be_a64_compile_fn/5, xa_be_a64_build_data_map_loop/2, xa_be_a64_compile_mod_loop_opts/7, xa_be_a64_compile_mod_loop/6, xa_be_a64_cmod_chunk_init/2, xa_be_a64_cmod_merge_final/10, xa_be_a64_par_take_drop/3, xa_be_a64_par_merge_intern/2, xa_be_a64_par_split_tasks/13, xa_be_a64_par_compile_chunk/1, xa_be_a64_par_merge_res/14, xa_be_a64_compile_mod_par/6, xa_be_a64_compile_fns_packed_loop/7, xa_be_a64_par_compile_packed_chunk/1, xa_be_a64_par_merge_packed_res/14, xa_be_a64_compile_mod_packed_par/6, xa_be_a64_split_fused_chunks_loop/11, xa_be_a64_par_fused_chunk_loop/7, xa_be_a64_par_fused_chunk/1, xa_be_a64_par_merge_fused_res/17, xa_be_a64_compile_mod_par_opts/7, xa_be_a64_compile_mod_full_opts/7, xa_be_a64_compile_mod_opts/5, xa_be_a64_compile_mod/4, xa_be_a64_cmod_set_data/2, xa_be_a64_cmod_reset_code/1, xa_be_a64_x86data_to_a64_loop/2, xa_be_a64_flatten_irs/2, xa_be_a64_rt_str_data/2, xa_be_a64_rt_cstr_data/2, xa_be_a64_rt_bclo_data_loop/4, xa_be_a64_rt_data_strs/0, xa_be_a64_rt_data_globals_base/0, xa_be_a64_rt_data_globals/0, xa_be_a64_rt_jsym_strs_loop/3, xa_be_a64_rt_jsym_ents_loop/3, xa_be_a64_rt_jit_symtab_data/1, xa_be_a64_rt_data_for_opts/2, xa_be_a64_rt_data_for/1, xa_be_a64_rt_data/0, xa_be_a64_tramp_start_ir/0, xa_be_a64_tramp_core_ir/0, xa_be_a64_tramp_try_ir/0, xa_be_a64_tramp_sb_ir/0, xa_be_a64_trampoline_ir/0, xa_be_a64_init_syms_loop/3, xa_be_a64_init_bigs_loop/3, xa_be_a64_q_list_split/2, xa_be_a64_f64_two64/0, xa_be_a64_f64_ldexp/2, xa_be_a64_f64_scale_step/4, xa_be_a64_f64_to_bits/1, xa_be_a64_q_init_vec_loop/6, xa_be_a64_q_init_list_loop/6, xa_be_a64_init_qmap/5, xa_be_a64_init_qlist/5, xa_be_a64_init_qval/5, xa_be_a64_init_quotes_loop/4, xa_be_a64_init_program_ir_as/5, xa_be_a64_init_program_ir/3, xa_be_a64_shake_add_clo_ref/2, xa_be_a64_shake_fn_refs_inst/2, xa_be_a64_shake_fn_refs_term/2, xa_be_a64_shake_scan_insts/4, xa_be_a64_shake_scan_blks/4, xa_be_a64_shake_scan_mod_fns/2, xa_be_a64_shake_reg_aliases/3, xa_be_a64_shake_build_rt_maps/4, xa_be_a64_shake_worklist/4, xa_be_a64_shake_filter_fns/3, xa_be_a64_shake_rt_fns/3, xa_be_a64_collect_bclo_flbls/3, xa_be_a64_merge_bclos_loop/3, xa_be_a64_merge_bclos/2, xa_be_a64_collect_lbls_into/2, xa_be_a64_extra_roots/3, xa_be_a64_unused_jit_cli_stubs/1, xa_be_a64_collect_sdefs_into/2, xa_be_a64_collect_chunks_lbls/2, xa_be_a64_finish_elf_from_user_opts/8, xa_be_a64_finish_elf_from_user/7, xa_be_a64_merge_top_fused/3, xa_be_a64_shake_rt_for/3, xa_be_a64_build_elf_from_air/5, xa_be_a64_compile_elf_packed/1, xa_be_a64_compile_to_elf_file/2, xa_be_a64_jit_ext_tbl/2, xa_be_a64_jit_lookup_ext/2, xa_be_a64_jit_emit_mov64_onto/3, xa_be_a64_jit_add_veneer/5, xa_be_a64_jit_rewrite_code/7, xa_be_a64_jit_rewrite_data/4, xa_be_a64_emit_jit/4, xa_be_a64_compile_jit_from_cmod/3, xa_be_a64_compile_jit/3, xa_be_a64_compile_jit_sandbox/4, xa_be_a64_xao_widen_ext_bcond/3, xa_be_a64_enc_text_xao_bcond_far/6, xa_be_a64_enc_text_xao_cbz_far/7, xa_be_a64_enc_text_xao_tbz_far/8, xa_be_a64_enc_text_xao_loop/6, xa_be_a64_enc_text_xao_chs/1, xa_be_a64_enc_text_xao/1, xa_be_a64_enc_text_xao_bin/1, xa_be_a64_enc_data_xao_loop/5, xa_be_a64_enc_data_xao/1, xa_be_a64_enc_data_xao_bin/1, xa_be_a64_ir_has_op_p/2, xa_be_a64_ir_has_exact_op_p/2, xa_be_a64_ir_count_op_loop/3, xa_be_a64_ir_has_lbl_def_p/2, xa_be_a64_ir_has_lbl_ref_p/2, xa_be_a64_selftest_src/0, xa_be_a64_selftest_priv_src/0, xa_be_a64_far_unconditional_selftest/0, xa_be_a64_packed_far_unconditional_selftest/0, xa_be_a64_selftest/0]).

%% Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
%% ([-2^60, 2^60 - 1]) so immediate constants avoid heap bigint boxing.
xa_be_a64_fixnum_fits(N) ->
    ((N >= -1152921504606846976) andalso (N =< 1152921504606846975)).

%% Check whether a signed integer fits in signed 32-bit range ([-2^31, 2^31 - 1]).
xa_be_a64_i32_fits(N) ->
    ((N >= -2147483648) andalso (N =< 2147483647)).

%% Round a non-negative integer up to the next multiple of `align` (used for
%% 16B stack frames, 64KiB ELF segments, and static data object alignment).
xa_be_a64_align_up(N, Align) ->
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
                false -> (N + (Align - Rem))
            end
    end.

%% Return the larger of two fixnums; used to compute peak frame staging slots.
xa_be_a64_max2(A, B) ->
    case (A >= B) of
        true -> A;
        false -> B
    end.

%% Structural list membership predicate used for forbidden-register filtering and selftests.
xa_be_a64_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_be_a64_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Tail-recursive helper concatenating diagnostic entries with "; " separators.
xa_be_a64_join_errs_loop(Errs, Acc) ->
    case (Errs =:= nil orelse Errs =:= []) of
        true -> Acc;
        false -> case (is_list(Errs) andalso Errs =/= []) of
            true -> S = case is_list(al_car(Errs)) of
                true -> al_car(Errs);
                false -> format_sexp(al_car(Errs))
            end,
            xa_be_a64_join_errs_loop(al_cdr(Errs), case (Acc =:= "") of
    true -> S;
    false -> xa_cat3(Acc, "; ", S)
end);
            false -> case is_list(Errs) of
                true -> Errs;
                false -> format_sexp(Errs)
            end
        end
    end.

%% Format a list of verifier or IR-checker error values into a single message string.
xa_be_a64_join_errs(Errs) ->
    xa_be_a64_join_errs_loop(Errs, "").

%% Decode an ASCII hex character ('0'-'9', 'a'-'f', 'A'-'F') to 0..15, or -1.
xa_be_a64_hex_digit(Cc) ->
    case ((Cc >= 48) andalso (Cc =< 57)) of
        true -> al_wrap((Cc - 48));
        false -> case ((Cc >= 97) andalso (Cc =< 102)) of
            true -> al_wrap((10 + al_wrap((Cc - 97))));
            false -> case ((Cc >= 65) andalso (Cc =< 70)) of
                true -> al_wrap((10 + al_wrap((Cc - 65))));
                false -> -1
            end
        end
    end.

%% Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
xa_be_a64_parse_hex_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            D = xa_be_a64_hex_digit(al_at(S, I)),
            case (D < 0) of
                true -> Acc;
                false -> xa_be_a64_parse_hex_loop(S, al_wrap((I + 1)), N, ((Acc * 16) + D))
            end
    end.

%% Reinterpret an unsigned 64-bit value above INT64_MAX as a signed two's-complement i64.
xa_be_a64_u64_to_i64(U) ->
    case (U > 9223372036854775807) of
        true -> (U - 18446744073709551616);
        false -> U
    end.

%% Parse a "0x..." float bit-pattern literal into a signed 64-bit integer.
xa_be_a64_parse_hex_i64(S) ->
    xa_be_a64_u64_to_i64(xa_be_a64_parse_hex_loop(S, 2, al_len(S), 0)).

%% Map symbolic IEEE-754 special literals (+inf, -inf, nan) to their signed 64-bit encodings.
xa_be_a64_float_special_bits(S) ->
    Low = string:lowercase(S),
    case ((Low =:= "inf") orelse (Low =:= "+inf")) of
        true -> 9218868437227405312;
        false -> case (Low =:= "-inf") of
            true -> -4503599627370496;
            false -> case (Low =:= "nan") of
                true -> 9221120237041090560;
                false -> nil
            end
        end
    end.

%% Push vector elements in reverse index order onto the quote-normalizer work stack.
xa_be_a64_norm_qval_push_vec(V, I, N, Stk) ->
    case (I < 0) of
        true -> Stk;
        false -> xa_be_a64_norm_qval_push_vec(V, al_wrap((I - 1)), N, [[eval, al_at(V, I)] | Stk])
    end.

%% Convert a compile-time map literal into an association list for quote initialization.
xa_be_a64_norm_qval_map_alist(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xa_be_a64_norm_qval_map_alist(al_cdr(Ks), M, [[K | maps:get(K, M, nil)] | Acc])
    end.

%% Iterative stack machine rewriting nested vectors and maps in quoted AIR data
%% into tagged __xa_vec_lit / __xa_map_lit lists for module quote interning.
xa_be_a64_norm_qval_loop(Stk, Valstk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true ->
            case (is_list(Valstk) andalso Valstk =/= []) of
                true -> al_car(Valstk);
                false -> nil
            end;
        false ->
            Cmd = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Cmd),
            case (Tag =:= eval) of
                true -> X = al_nth(1, Cmd),
                case is_map(X) of
                    true -> Alist = xa_be_a64_norm_qval_map_alist(maps:keys(X), X, nil),
                    xa_be_a64_norm_qval_loop([[eval, Alist] | [[mkmap] | Rem]], Valstk);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> N = al_len(X),
                        xa_be_a64_norm_qval_loop(xa_be_a64_norm_qval_push_vec(X, al_wrap((N - 1)), N, [[mkvec, N] | Rem]), Valstk);
                        false -> case (is_list(X) andalso X =/= []) of
                            true -> xa_be_a64_norm_qval_loop([[eval, al_car(X)] | [[eval, al_cdr(X)] | [[mkcons] | Rem]]], Valstk);
                            false -> xa_be_a64_norm_qval_loop(Rem, [X | Valstk])
                        end
                    end
                end;
                false -> case (Tag =:= mkcons) of
                    true -> D = al_car(Valstk),
                    A = al_car(al_cdr(Valstk)),
                    xa_be_a64_norm_qval_loop(Rem, [[A | D] | al_cdr(al_cdr(Valstk))]);
                    false -> case (Tag =:= mkmap) of
                        true -> xa_be_a64_norm_qval_loop(Rem, [['__xa_map_lit' | al_car(Valstk)] | al_cdr(Valstk)]);
                        false -> case (Tag =:= mkvec) of
                            true -> xa_be_a64_norm_qval_take(al_nth(1, Cmd), Rem, Valstk, nil);
                            false -> xa_be_a64_norm_qval_loop(Rem, Valstk)
                        end
                    end
                end
            end
    end.

%% Pop k normalized elements from the value stack and wrap them in a __xa_vec_lit list.
xa_be_a64_norm_qval_take(K, Rem, Valstk, Acc) ->
    case (K =< 0) of
        true -> xa_be_a64_norm_qval_loop(Rem, [['__xa_vec_lit' | Acc] | Valstk]);
        false -> xa_be_a64_norm_qval_take(al_wrap((K - 1)), Rem, al_cdr(Valstk), [al_car(Valstk) | Acc])
    end.

%% Normalize a quoted constant datum so xa-cmod-add-quote and init-qval can serialize it.
xa_be_a64_norm_qval(X) ->
    xa_be_a64_norm_qval_loop([[eval, X]], nil).

%% Resolve an AIR function name to its AArch64 code label, defaulting to "xfn_<name>".
xa_be_a64_fn_lbl(Fname, FnLblMap) ->
    H = xa_sb_get_val(Fname, FnLblMap),
    case (H =:= nil orelse H =:= []) of
        true -> ("xfn_" ++ Fname);
        false -> al_nth(0, H)
    end.

%% Resolve a function or __xa_b_ builtin name to its static closure label, keeping
%% builtin closures protected from user function-map overrides.
xa_be_a64_clo_lbl(Fname, FnLblMap) ->
    case ((al_len(Fname) >= 7) andalso (al_sub(Fname, 0, 7) =:= "__xa_b_")) of
        true ->
            Bi = xa_builtin_info(al_sub(Fname, 7, al_len(Fname))),
            case (not (Bi =:= nil orelse Bi =:= [])) of
                true -> al_nth(2, Bi);
                false -> nil
            end;
        false ->
            H = xa_sb_get_val(Fname, FnLblMap),
            case (not (H =:= nil orelse H =:= [])) of
                true -> al_nth(1, H);
                false ->
                    Bi_1 = xa_builtin_info(Fname),
                    case (not (Bi_1 =:= nil orelse Bi_1 =:= [])) of
                        true -> al_nth(2, Bi_1);
                        false -> ("xclo_" ++ Fname)
                    end
            end
    end.

%% Look up a compiled function's declared fixed arity in the label map, or -1.
xa_be_a64_fn_arity(Fname, FnLblMap) ->
    H = xa_sb_get_val(Fname, FnLblMap),
    case (H =:= nil orelse H =:= []) of
        true -> -1;
        false -> al_nth(2, H)
    end.

%% Tail-recursively copy elements of a vector into a list.
xa_be_a64_vec_to_list_loop(V, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_be_a64_vec_to_list_loop(V, al_wrap((I + 1)), N, [al_at(V, I) | Acc])
    end.

%% Convert a vector datum into a list (passing lists through unchanged) for data emission.
xa_be_a64_vec_to_list(V) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> xa_be_a64_vec_to_list_loop(V, 0, al_len(V), nil);
        false -> V
    end.

%% Map AArch64 (and x86-alias) condition code strings or 4-bit integers to ARMv8 cond nibble 0..15.
xa_be_a64_cc_code(Cc) ->
    case ((Cc =:= "eq") orelse (Cc =:= "e")) of
        true -> 0;
        false -> case (Cc =:= "ne") of
            true -> 1;
            false -> case ((Cc =:= "cs") orelse (Cc =:= "hs") orelse (Cc =:= "ae")) of
                true -> 2;
                false -> case ((Cc =:= "cc") orelse (Cc =:= "lo") orelse (Cc =:= "b")) of
                    true -> 3;
                    false -> case ((Cc =:= "mi") orelse (Cc =:= "s")) of
                        true -> 4;
                        false -> case ((Cc =:= "pl") orelse (Cc =:= "ns")) of
                            true -> 5;
                            false -> case ((Cc =:= "vs") orelse (Cc =:= "o")) of
                                true -> 6;
                                false -> case ((Cc =:= "vc") orelse (Cc =:= "no")) of
                                    true -> 7;
                                    false -> case ((Cc =:= "hi") orelse (Cc =:= "a")) of
                                        true -> 8;
                                        false -> case ((Cc =:= "ls") orelse (Cc =:= "be")) of
                                            true -> 9;
                                            false -> case (Cc =:= "ge") of
                                                true -> 10;
                                                false -> case ((Cc =:= "lt") orelse (Cc =:= "l")) of
                                                    true -> 11;
                                                    false -> case ((Cc =:= "gt") orelse (Cc =:= "g")) of
                                                        true -> 12;
                                                        false -> case (Cc =:= "le") of
                                                            true -> 13;
                                                            false -> case (Cc =:= "al") of
                                                                true -> 14;
                                                                false -> case (Cc =:= "nv") of
                                                                    true -> 15;
                                                                    false -> case is_number(Cc) of
                                                                        true -> (Cc band 15);
                                                                        false -> error(("Unknown AArch64 cond: " ++ al_str(Cc)))
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Return the inverted ARMv8 condition mnemonic (used for fallthrough branches and far-branch widening).
xa_be_a64_invert_cc(Cc) ->
    case xa_be_a64_cc_code(Cc) of
        0 -> "ne";
        1 -> "eq";
        2 -> "cc";
        3 -> "cs";
        4 -> "pl";
        5 -> "mi";
        6 -> "vc";
        7 -> "vs";
        8 -> "ls";
        9 -> "hi";
        10 -> "lt";
        11 -> "ge";
        12 -> "le";
        13 -> "gt";
        14 -> "nv";
        15 -> "al";
        _ -> "ne"
    end.

%% Validate that a hardware register index is an integer in 0..31 before bit-packing.
xa_be_a64_chk_reg31(R, What) ->
    case (is_number(R) andalso (not is_float(R)) andalso al_truthy(xa_be_a64_fixnum_fits(R)) andalso (R >= 0) andalso (R =< 31)) of
        true -> R;
        false -> error(("Invalid AArch64 register for " ++ (What ++ (": " ++ al_str(R)))))
    end.

%% Bounds-check an unsigned immediate field against [0, max] during instruction encoding.
xa_be_a64_chk_u(V, Max, What) ->
    case (is_number(V) andalso (V >= 0) andalso (V =< Max)) of
        true -> V;
        false -> error(("Invalid AArch64 " ++ (What ++ (": " ++ al_str(V)))))
    end.

%% Bounds-check a signed immediate field against [lo, hi] during instruction encoding.
xa_be_a64_chk_s(V, Lo, Hi, What) ->
    case (is_number(V) andalso (V >= Lo) andalso (V =< Hi)) of
        true -> V;
        false -> error(("Invalid AArch64 " ++ (What ++ (": " ++ al_str(V)))))
    end.

%% Mask an encoded AArch64 instruction word to 32 unsigned bits.
xa_be_a64_u32(W) ->
    (W band 4294967295).

%% Encode a 64-bit move-wide instruction (MOVZ/MOVK/MOVN) with imm16 and 16-bit lane shift hw (0..3).
xa_be_a64_movw_word(Base, Rd, Imm16, Hw) ->
    xa_be_a64_u32((Base bor (al_wrap((xa_be_a64_chk_u(Hw, 3, "movw hw") bsl 21)) bor (al_wrap((xa_be_a64_chk_u(Imm16, 65535, "movw imm16") bsl 5)) bor xa_be_a64_chk_reg31(Rd, "movw rd"))))).

%% Encode a standard 3-register ARMv8 data-processing/FP instruction word (rd, rn, rm).
xa_be_a64_dproc2_word(Base, Rd, Rn, Rm) ->
    xa_be_a64_u32((Base bor (al_wrap((xa_be_a64_chk_reg31(Rm, "rm") bsl 16)) bor (al_wrap((xa_be_a64_chk_reg31(Rn, "rn") bsl 5)) bor xa_be_a64_chk_reg31(Rd, "rd"))))).

%% Encode a 4-register ARMv8 multiply-accumulate instruction word (MADD/MSUB/FMADD: rd, rn, rm, ra).
xa_be_a64_dproc3_word(Base, Rd, Rn, Rm, Ra) ->
    xa_be_a64_u32((Base bor (al_wrap((xa_be_a64_chk_reg31(Rm, "rm") bsl 16)) bor (al_wrap((xa_be_a64_chk_reg31(Ra, "ra") bsl 10)) bor (al_wrap((xa_be_a64_chk_reg31(Rn, "rn") bsl 5)) bor xa_be_a64_chk_reg31(Rd, "rd")))))).

%% Encode an ARMv8 12-bit unsigned immediate ALU/load-store word (rd, rn, imm12).
xa_be_a64_imm12_word(Base, Rd, Rn, Imm12) ->
    xa_be_a64_u32((Base bor (al_wrap((xa_be_a64_chk_u(Imm12, 4095, "imm12") bsl 10)) bor (al_wrap((xa_be_a64_chk_reg31(Rn, "rn") bsl 5)) bor xa_be_a64_chk_reg31(Rd, "rd"))))).

%% Encode an ARMv8 logical-immediate or bitfield instruction word (N, immr, imms, rn, rd).
xa_be_a64_bitm_word(Base, Rd, Rn, N, Immr, Imms) ->
    xa_be_a64_u32((Base bor (al_wrap(((N band 1) bsl 22)) bor (al_wrap((xa_be_a64_chk_u(Immr, 63, "immr") bsl 16)) bor (al_wrap((xa_be_a64_chk_u(Imms, 63, "imms") bsl 10)) bor (al_wrap((xa_be_a64_chk_reg31(Rn, "rn") bsl 5)) bor xa_be_a64_chk_reg31(Rd, "rd"))))))).

%% Encode an ARMv8 unscaled load/store (LDUR*/STUR*) with 9-bit signed byte offset [-256, 255].
xa_be_a64_ldst_unscaled_word(Base, Rt, Rn, Simm9) ->
    S = xa_be_a64_chk_s(Simm9, -256, 255, "simm9"),
    xa_be_a64_u32((Base bor (al_wrap(((S band 511) bsl 12)) bor (al_wrap((xa_be_a64_chk_reg31(Rn, "rn") bsl 5)) bor xa_be_a64_chk_reg31(Rt, "rt"))))).

%% Encode an ARMv8 register-offset load/store `[Xn, Xm, LSL #scale]` with S-bit scaling toggle.
xa_be_a64_ldst_reg_word(Base, Rt, Rn, Rm, Sbit) ->
    xa_be_a64_u32((Base bor (al_wrap((xa_be_a64_chk_reg31(Rm, "rm") bsl 16)) bor (al_wrap(((Sbit band 1) bsl 12)) bor (al_wrap((xa_be_a64_chk_reg31(Rn, "rn") bsl 5)) bor xa_be_a64_chk_reg31(Rt, "rt")))))).

%% Encode an ARMv8 unsigned scaled-offset load/store (LDR*/STR*), verifying alignment and imm12 range.
xa_be_a64_ldst_scaled_word(Base, Rt, Rn, Off, Scale) ->
    U = xa_be_a64_chk_u(Off, (4095 * Scale), "scaled offset"),
    Rem = al_mod(U, Scale),
    case (not (Rem =:= 0)) of
        true -> error(("Unaligned scaled offset: " ++ al_str(Off)));
        false -> xa_be_a64_imm12_word(Base, Rt, Rn, al_div(U, Scale))
    end.

%% Encode an ARMv8 64-bit register-pair load/store (STP/LDP pre, post, or signed offset) with simm7.
xa_be_a64_pair_word(Base, Rt1, Rt2, Rn, Simm7) ->
    S = xa_be_a64_chk_s(Simm7, -64, 63, "pair simm7"),
    xa_be_a64_u32((Base bor (al_wrap(((S band 127) bsl 15)) bor (al_wrap((xa_be_a64_chk_reg31(Rt2, "rt2") bsl 10)) bor (al_wrap((xa_be_a64_chk_reg31(Rn, "rn") bsl 5)) bor xa_be_a64_chk_reg31(Rt1, "rt1")))))).

%% Look up a label's resolved virtual address in the assembler symbol table, enforcing code-label checks.
xa_be_a64_lookup_lbl(Name, Lbls, CodeP) ->
    Info = xa_sb_get_val(Name, Lbls),
    case (Info =:= nil orelse Info =:= []) of
        true -> error(("Unknown AArch64 label: " ++ al_str(Name)));
        false -> case (is_list(Info) andalso Info =/= []) of
            true -> case (al_truthy(CodeP) andalso al_null(al_cdr(Info))) of
                true -> error(("AArch64 code label required: " ++ al_str(Name)));
                false -> al_car(Info)
            end;
            false -> Info
        end
    end.

%% Encode a 2-instruction `ADRP rd, page; ADD rd, rd, #pageoff` PC-relative address sequence (±4 GiB).
xa_be_a64_adrp_words_addr(Rd, TgtVaddr, PcVaddr) ->
    PcPage = (PcVaddr bsr 12),
    TgtPage = (TgtVaddr bsr 12),
    Imm21 = (TgtPage - PcPage),
    _Chk = xa_be_a64_chk_s(Imm21, -1048576, 1048575, "adrp imm21"),
    Immlo = (Imm21 band 3),
    Immhi = ((Imm21 bsr 2) band 524287),
    W0 = xa_be_a64_u32((2415919104 bor (al_wrap((Immlo bsl 29)) bor (al_wrap((Immhi bsl 5)) bor xa_be_a64_chk_reg31(Rd, "adrp rd"))))),
    _Th1 = (TgtVaddr band 4095),
    _Th2 = xa_be_a64_imm12_word(2432696320, Rd, Rd, _Th1),
    [W0 | _Th2].

%% Resolve a label address and encode its 2-word ADRP+ADD sequence relative to pc-vaddr.
xa_be_a64_adrp_words(Rd, Lbl, PcVaddr, Lbls) ->
    xa_be_a64_adrp_words_addr(Rd, xa_be_a64_lookup_lbl(Lbl, Lbls, nil), PcVaddr).

%% Encode an unconditional PC-relative branch (`B`/`BL`) from a 4-byte-aligned ±128 MiB byte delta.
xa_be_a64_branch_delta_word(Base, Delta, Lbl) ->
    case ((Delta >= -134217728) andalso (Delta < 134217728) andalso ((Delta band 3) =:= 0)) of
        true -> xa_be_a64_u32((Base bor ((Delta bsr 2) band 67108863)));
        false -> error(("AArch64 branch target out of ±128MiB range: " ++ al_str(Lbl)))
    end.

%% Resolve a code label and encode a PC-relative `B` or `BL` instruction word.
xa_be_a64_branch_word(Base, Lbl, PcVaddr, Lbls) ->
    Tgt = xa_be_a64_lookup_lbl(Lbl, Lbls, true),
    xa_be_a64_branch_delta_word(Base, (Tgt - PcVaddr), Lbl).

%% Encode `B.<cond> label` within ARMv8's ±1 MiB signed imm19 branch range.
xa_be_a64_bcond_word(Cc, Lbl, PcVaddr, Lbls) ->
    Tgt = xa_be_a64_lookup_lbl(Lbl, Lbls, true),
    Delta = (Tgt - PcVaddr),
    Code = xa_be_a64_cc_code(Cc),
    case ((Delta >= -1048576) andalso (Delta < 1048576) andalso ((Delta band 3) =:= 0)) of
        true -> xa_be_a64_u32((1409286144 bor (al_wrap((((Delta bsr 2) band 524287) bsl 5)) bor Code)));
        false -> error(("AArch64 b.cond target out of ±1MiB range: " ++ al_str(Lbl)))
    end.

%% Encode a widened 8-byte conditional branch (`B.!cond +8; B label`, or `B label; NOP` for AL/NV)
%% to reach targets beyond ±1 MiB up to ±128 MiB.
xa_be_a64_bcond_far_words(Cc, Lbl, PcVaddr, Lbls) ->
    C = xa_be_a64_cc_code(Cc),
    case (C >= 14) of
        true -> [xa_be_a64_branch_word(335544320, Lbl, PcVaddr, Lbls) | 3573751839];
        false -> Inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(Cc)),
        W0 = xa_be_a64_u32((1409286144 bor (al_wrap((2 bsl 5)) bor Inv))),
        W1 = xa_be_a64_branch_word(335544320, Lbl, (PcVaddr + 4), Lbls),
        [W0 | W1]
    end.

%% Encode `CBZ`/`CBNZ Xt, label` within ARMv8's ±1 MiB signed imm19 range.
xa_be_a64_cbz_word(IsNz, Rt, Lbl, PcVaddr, Lbls) ->
    Tgt = xa_be_a64_lookup_lbl(Lbl, Lbls, true),
    Delta = (Tgt - PcVaddr),
    Base = case al_truthy(IsNz) of
        true -> 3036676096;
        false -> 3019898880
    end,
    R = xa_be_a64_chk_reg31(Rt, "cbz rt"),
    case ((Delta >= -1048576) andalso (Delta < 1048576) andalso ((Delta band 3) =:= 0)) of
        true -> xa_be_a64_u32((Base bor (al_wrap((((Delta bsr 2) band 524287) bsl 5)) bor R)));
        false -> error(("AArch64 cbz/cbnz target out of ±1MiB range: " ++ al_str(Lbl)))
    end.

%% Encode a widened 8-byte `CB(N)Z Xt, +8; B label` branch for targets beyond ±1 MiB.
xa_be_a64_cbz_far_words(IsNz, Rt, Lbl, PcVaddr, Lbls) ->
    InvBase = case al_truthy(IsNz) of
        true -> 3019898880;
        false -> 3036676096
    end,
    R = xa_be_a64_chk_reg31(Rt, "cbz rt"),
    W0 = xa_be_a64_u32((InvBase bor (al_wrap((2 bsl 5)) bor R))),
    W1 = xa_be_a64_branch_word(335544320, Lbl, (PcVaddr + 4), Lbls),
    [W0 | W1].

%% Encode `TBZ`/`TBNZ Xt, #bit, label` within ARMv8's ±32 KiB signed imm14 range.
xa_be_a64_tbz_word(IsNz, Rt, Bit, Lbl, PcVaddr, Lbls) ->
    Tgt = xa_be_a64_lookup_lbl(Lbl, Lbls, true),
    Delta = (Tgt - PcVaddr),
    Base = case al_truthy(IsNz) of
        true -> 922746880;
        false -> 905969664
    end,
    B = xa_be_a64_chk_u(Bit, 63, "tbz bit"),
    B5 = (B bsr 5),
    B40 = (B band 31),
    R = xa_be_a64_chk_reg31(Rt, "tbz rt"),
    case ((Delta >= -32768) andalso (Delta < 32768) andalso ((Delta band 3) =:= 0)) of
        true -> xa_be_a64_u32((Base bor (al_wrap((B5 bsl 31)) bor (al_wrap((B40 bsl 19)) bor (al_wrap((((Delta bsr 2) band 16383) bsl 5)) bor R)))));
        false -> error(("AArch64 tbz/tbnz target out of ±32KiB range: " ++ al_str(Lbl)))
    end.

%% Encode a widened 8-byte `TB(N)Z Xt, #bit, +8; B label` branch for targets beyond ±32 KiB.
xa_be_a64_tbz_far_words(IsNz, Rt, Bit, Lbl, PcVaddr, Lbls) ->
    InvBase = case al_truthy(IsNz) of
        true -> 905969664;
        false -> 922746880
    end,
    B = xa_be_a64_chk_u(Bit, 63, "tbz bit"),
    B5 = (B bsr 5),
    B40 = (B band 31),
    R = xa_be_a64_chk_reg31(Rt, "tbz rt"),
    W0 = xa_be_a64_u32((InvBase bor (al_wrap((B5 bsl 31)) bor (al_wrap((B40 bsl 19)) bor (al_wrap((2 bsl 5)) bor R))))),
    W1 = xa_be_a64_branch_word(335544320, Lbl, (PcVaddr + 4), Lbls),
    [W0 | W1].

%% Assemble one symbolic AArch64 IR instruction into its 32-bit little-endian ARMv8-A machine word.
xa_be_a64_inst_word(Ins, PcVaddr, Lbls) ->
    Op = al_car(Ins),
    Args = al_cdr(Ins),
    A1 = case (is_list(Args) andalso Args =/= []) of
        true -> al_car(Args);
        false -> nil
    end,
    R1 = case (is_list(Args) andalso Args =/= []) of
        true -> al_cdr(Args);
        false -> nil
    end,
    A2 = case (is_list(R1) andalso R1 =/= []) of
        true -> al_car(R1);
        false -> nil
    end,
    R2 = case (is_list(R1) andalso R1 =/= []) of
        true -> al_cdr(R1);
        false -> nil
    end,
    A3 = case (is_list(R2) andalso R2 =/= []) of
        true -> al_car(R2);
        false -> nil
    end,
    R3 = case (is_list(R2) andalso R2 =/= []) of
        true -> al_cdr(R2);
        false -> nil
    end,
    A4 = case (is_list(R3) andalso R3 =/= []) of
        true -> al_car(R3);
        false -> nil
    end,
    case Op of
        movz -> xa_be_a64_movw_word(3531603968, A1, A2, A3);
        movk -> xa_be_a64_movw_word(4068474880, A1, A2, A3);
        movn -> xa_be_a64_movw_word(2457862144, A1, A2, A3);
        'mov-rr' -> case ((A1 =:= 31) orelse (A2 =:= 31)) of
            true -> xa_be_a64_imm12_word(2432696320, A1, A2, 0);
            false -> xa_be_a64_dproc2_word(2852126720, A1, 31, A2)
        end;
        'add-r' -> xa_be_a64_dproc2_word(2332033024, A1, A2, A3);
        'adds-r' -> xa_be_a64_dproc2_word(2868903936, A1, A2, A3);
        'sub-r' -> xa_be_a64_dproc2_word(3405774848, A1, A2, A3);
        'subs-r' -> xa_be_a64_dproc2_word(3942645760, A1, A2, A3);
        'add-r-lsl' -> xa_be_a64_u32((xa_be_a64_dproc2_word(2332033024, A1, A2, A3) bor al_wrap((xa_be_a64_chk_u(A4, 63, "lsl") bsl 10))));
        'sub-r-lsl' -> xa_be_a64_u32((xa_be_a64_dproc2_word(3405774848, A1, A2, A3) bor al_wrap((xa_be_a64_chk_u(A4, 63, "lsl") bsl 10))));
        'add-ext' -> xa_be_a64_dproc2_word(2334154752, A1, A2, A3);
        'sub-ext' -> xa_be_a64_dproc2_word(3407896576, A1, A2, A3);
        'cmp-sp' -> xa_be_a64_dproc2_word(3944767488, 31, A1, A2);
        'add-i' -> xa_be_a64_imm12_word(2432696320, A1, A2, A3);
        'add-i12' -> xa_be_a64_imm12_word(2436890624, A1, A2, A3);
        'sub-i' -> xa_be_a64_imm12_word(3506438144, A1, A2, A3);
        'sub-i12' -> xa_be_a64_imm12_word(3510632448, A1, A2, A3);
        'adds-i' -> xa_be_a64_imm12_word(2969567232, A1, A2, A3);
        'subs-i' -> xa_be_a64_imm12_word(4043309056, A1, A2, A3);
        'cmp-r' -> xa_be_a64_dproc2_word(3942645760, 31, A1, A2);
        'cmp-i' -> xa_be_a64_imm12_word(4043309056, 31, A1, A2);
        'cmn-i' -> xa_be_a64_imm12_word(2969567232, 31, A1, A2);
        'cmp-r-asr63' -> xa_be_a64_dproc2_word(3951098880, 31, A1, A2);
        'and-r' -> xa_be_a64_dproc2_word(2315255808, A1, A2, A3);
        'orr-r' -> xa_be_a64_dproc2_word(2852126720, A1, A2, A3);
        'eor-r' -> xa_be_a64_dproc2_word(3388997632, A1, A2, A3);
        'orn-r' -> xa_be_a64_dproc2_word(2854223872, A1, A2, A3);
        'mvn-r' -> xa_be_a64_dproc2_word(2854223872, A1, 31, A2);
        'tst-r' -> xa_be_a64_dproc2_word(3925868544, 31, A1, A2);
        'neg-r' -> xa_be_a64_dproc2_word(3405774848, A1, 31, A2);
        'and-bm' -> xa_be_a64_bitm_word(2449473536, A1, A2, 1, A3, A4);
        'orr-bm' -> xa_be_a64_bitm_word(2986344448, A1, A2, 1, A3, A4);
        'eor-bm' -> xa_be_a64_bitm_word(3523215360, A1, A2, 1, A3, A4);
        'tst-bm' -> xa_be_a64_bitm_word(4060086272, 31, A1, 1, A2, A3);
        'and-bm0' -> xa_be_a64_bitm_word(2449473536, A1, A2, 0, A3, A4);
        'orr-bm0' -> xa_be_a64_bitm_word(2986344448, A1, A2, 0, A3, A4);
        'eor-bm0' -> xa_be_a64_bitm_word(3523215360, A1, A2, 0, A3, A4);
        'tst-bm0' -> xa_be_a64_bitm_word(4060086272, 31, A1, 0, A2, A3);
        mul -> xa_be_a64_dproc2_word(2600500224, A1, A2, A3);
        madd -> xa_be_a64_dproc3_word(2600468480, A1, A2, A3, A4);
        msub -> xa_be_a64_dproc3_word(2600501248, A1, A2, A3, A4);
        smulh -> xa_be_a64_dproc2_word(2604694528, A1, A2, A3);
        umulh -> xa_be_a64_dproc2_word(2613083136, A1, A2, A3);
        sdiv -> xa_be_a64_dproc2_word(2596277248, A1, A2, A3);
        udiv -> xa_be_a64_dproc2_word(2596276224, A1, A2, A3);
        lslv -> xa_be_a64_dproc2_word(2596282368, A1, A2, A3);
        lsrv -> xa_be_a64_dproc2_word(2596283392, A1, A2, A3);
        asrv -> xa_be_a64_dproc2_word(2596284416, A1, A2, A3);
        rorv -> xa_be_a64_dproc2_word(2596285440, A1, A2, A3);
        rorv32 -> xa_be_a64_dproc2_word(448801792, A1, A2, A3);
        'ror-i32' -> Sh = xa_be_a64_chk_u(A3, 31, "ror-i32"),
        xa_be_a64_u32((327155712 bor (al_wrap((xa_be_a64_chk_reg31(A2, "rn") bsl 16)) bor (al_wrap((Sh bsl 10)) bor (al_wrap((A2 bsl 5)) bor xa_be_a64_chk_reg31(A1, "rd"))))));
        ubfm -> xa_be_a64_bitm_word(3544186880, A1, A2, 1, A3, A4);
        sbfm -> xa_be_a64_bitm_word(2470445056, A1, A2, 1, A3, A4);
        clz -> xa_be_a64_dproc2_word(3670020096, A1, A2, 0);
        rbit -> xa_be_a64_dproc2_word(3670016000, A1, A2, 0);
        rev -> xa_be_a64_dproc2_word(3670019072, A1, A2, 0);
        rev32 -> xa_be_a64_dproc2_word(1522534400, A1, A2, 0);
        csel -> xa_be_a64_u32((xa_be_a64_dproc2_word(2592079872, A1, A2, A3) bor al_wrap((xa_be_a64_cc_code(A4) bsl 12))));
        cset -> Inv = (xa_be_a64_cc_code(A2) bxor 1),
        xa_be_a64_u32((xa_be_a64_dproc2_word(2592080896, A1, 31, 31) bor al_wrap((Inv bsl 12))));
        'ldur-x' -> xa_be_a64_ldst_unscaled_word(4164943872, A1, A2, A3);
        'stur-x' -> xa_be_a64_ldst_unscaled_word(4160749568, A1, A2, A3);
        'ldur-w' -> xa_be_a64_ldst_unscaled_word(3091202048, A1, A2, A3);
        'stur-w' -> xa_be_a64_ldst_unscaled_word(3087007744, A1, A2, A3);
        'ldursw-x' -> xa_be_a64_ldst_unscaled_word(3095396352, A1, A2, A3);
        'ldur-h' -> xa_be_a64_ldst_unscaled_word(2017460224, A1, A2, A3);
        'stur-h' -> xa_be_a64_ldst_unscaled_word(2013265920, A1, A2, A3);
        'ldursh-x' -> xa_be_a64_ldst_unscaled_word(2021654528, A1, A2, A3);
        'ldur-b' -> xa_be_a64_ldst_unscaled_word(943718400, A1, A2, A3);
        'stur-b' -> xa_be_a64_ldst_unscaled_word(939524096, A1, A2, A3);
        'ldursb-x' -> xa_be_a64_ldst_unscaled_word(947912704, A1, A2, A3);
        'ldur-d' -> xa_be_a64_ldst_unscaled_word(4232052736, A1, A2, A3);
        'stur-d' -> xa_be_a64_ldst_unscaled_word(4227858432, A1, A2, A3);
        'ldur-s' -> xa_be_a64_ldst_unscaled_word(3158310912, A1, A2, A3);
        'stur-s' -> xa_be_a64_ldst_unscaled_word(3154116608, A1, A2, A3);
        'ldur-q' -> xa_be_a64_ldst_unscaled_word(1019215872, A1, A2, A3);
        'stur-q' -> xa_be_a64_ldst_unscaled_word(1015021568, A1, A2, A3);
        'ldr-x' -> xa_be_a64_ldst_scaled_word(4181721088, A1, A2, A3, 8);
        'str-x' -> xa_be_a64_ldst_scaled_word(4177526784, A1, A2, A3, 8);
        'ldr-w' -> xa_be_a64_ldst_scaled_word(3107979264, A1, A2, A3, 4);
        'str-w' -> xa_be_a64_ldst_scaled_word(3103784960, A1, A2, A3, 4);
        'ldrsw-x' -> xa_be_a64_ldst_scaled_word(3112173568, A1, A2, A3, 4);
        'ldr-h' -> xa_be_a64_ldst_scaled_word(2034237440, A1, A2, A3, 2);
        'str-h' -> xa_be_a64_ldst_scaled_word(2030043136, A1, A2, A3, 2);
        'ldrsh-x' -> xa_be_a64_ldst_scaled_word(2038431744, A1, A2, A3, 2);
        'ldr-b' -> xa_be_a64_ldst_scaled_word(960495616, A1, A2, A3, 1);
        'str-b' -> xa_be_a64_ldst_scaled_word(956301312, A1, A2, A3, 1);
        'ldrsb-x' -> xa_be_a64_ldst_scaled_word(964689920, A1, A2, A3, 1);
        'ldr-d' -> xa_be_a64_ldst_scaled_word(4248829952, A1, A2, A3, 8);
        'str-d' -> xa_be_a64_ldst_scaled_word(4244635648, A1, A2, A3, 8);
        'ldr-s' -> xa_be_a64_ldst_scaled_word(3175088128, A1, A2, A3, 4);
        'str-s' -> xa_be_a64_ldst_scaled_word(3170893824, A1, A2, A3, 4);
        'ldr-q' -> xa_be_a64_ldst_scaled_word(1035993088, A1, A2, A3, 16);
        'str-q' -> xa_be_a64_ldst_scaled_word(1031798784, A1, A2, A3, 16);
        'ldr-rx' -> xa_be_a64_ldst_reg_word(4167067648, A1, A2, A3, A4);
        'str-rx' -> xa_be_a64_ldst_reg_word(4162873344, A1, A2, A3, A4);
        'ldr-rw' -> xa_be_a64_ldst_reg_word(3093325824, A1, A2, A3, A4);
        'str-rw' -> xa_be_a64_ldst_reg_word(3089131520, A1, A2, A3, A4);
        'ldrsw-rx' -> xa_be_a64_ldst_reg_word(3097520128, A1, A2, A3, A4);
        'ldr-rh' -> xa_be_a64_ldst_reg_word(2019584000, A1, A2, A3, A4);
        'str-rh' -> xa_be_a64_ldst_reg_word(2015389696, A1, A2, A3, A4);
        'ldrsh-rx' -> xa_be_a64_ldst_reg_word(2023778304, A1, A2, A3, A4);
        'ldr-rb' -> xa_be_a64_ldst_reg_word(945842176, A1, A2, A3, A4);
        'str-rb' -> xa_be_a64_ldst_reg_word(941647872, A1, A2, A3, A4);
        'ldrsb-rx' -> xa_be_a64_ldst_reg_word(950036480, A1, A2, A3, A4);
        'ldr-rd' -> xa_be_a64_ldst_reg_word(4234176512, A1, A2, A3, A4);
        'str-rd' -> xa_be_a64_ldst_reg_word(4229982208, A1, A2, A3, A4);
        'ldr-rs' -> xa_be_a64_ldst_reg_word(3160434688, A1, A2, A3, A4);
        'str-rs' -> xa_be_a64_ldst_reg_word(3156240384, A1, A2, A3, A4);
        'stp-pre' -> xa_be_a64_pair_word(2843738112, A1, A2, A3, A4);
        'ldp-post' -> xa_be_a64_pair_word(2831155200, A1, A2, A3, A4);
        'stp-off' -> xa_be_a64_pair_word(2835349504, A1, A2, A3, A4);
        'ldp-off' -> xa_be_a64_pair_word(2839543808, A1, A2, A3, A4);
        'ldar-x' -> xa_be_a64_dproc2_word(3370122240, A1, A2, 0);
        'stlr-x' -> xa_be_a64_dproc2_word(3365927936, A1, A2, 0);
        'ldaxr-x' -> xa_be_a64_dproc2_word(3361733632, A1, A2, 0);
        'stlxr-x' -> xa_be_a64_dproc2_word(3355507712, A2, A3, A1);
        'ldar-w' -> xa_be_a64_dproc2_word(2296380416, A1, A2, 0);
        'stlr-w' -> xa_be_a64_dproc2_word(2292186112, A1, A2, 0);
        'ldaxr-w' -> xa_be_a64_dproc2_word(2287991808, A1, A2, 0);
        'stlxr-w' -> xa_be_a64_dproc2_word(2281765888, A2, A3, A1);
        'ldar-h' -> xa_be_a64_dproc2_word(1222638592, A1, A2, 0);
        'stlr-h' -> xa_be_a64_dproc2_word(1218444288, A1, A2, 0);
        'ldaxr-h' -> xa_be_a64_dproc2_word(1214249984, A1, A2, 0);
        'stlxr-h' -> xa_be_a64_dproc2_word(1208024064, A2, A3, A1);
        'ldar-b' -> xa_be_a64_dproc2_word(148896768, A1, A2, 0);
        'stlr-b' -> xa_be_a64_dproc2_word(144702464, A1, A2, 0);
        'ldaxr-b' -> xa_be_a64_dproc2_word(140508160, A1, A2, 0);
        'stlxr-b' -> xa_be_a64_dproc2_word(134282240, A2, A3, A1);
        'dmb-ish' -> 3573758911;
        'dsb-ish' -> 3573758879;
        isb -> 3573759967;
        yield -> 3573751871;
        clrex -> 3573759839;
        b -> xa_be_a64_branch_word(335544320, A1, PcVaddr, Lbls);
        bl -> xa_be_a64_branch_word(2483027968, A1, PcVaddr, Lbls);
        bcond -> xa_be_a64_bcond_word(A1, A2, PcVaddr, Lbls);
        cbz -> xa_be_a64_cbz_word(nil, A1, A2, PcVaddr, Lbls);
        cbnz -> xa_be_a64_cbz_word(true, A1, A2, PcVaddr, Lbls);
        tbz -> xa_be_a64_tbz_word(nil, A1, A2, A3, PcVaddr, Lbls);
        tbnz -> xa_be_a64_tbz_word(true, A1, A2, A3, PcVaddr, Lbls);
        br -> xa_be_a64_dproc2_word(3592355840, 0, A1, 0);
        blr -> xa_be_a64_dproc2_word(3594452992, 0, A1, 0);
        ret -> 3596551104;
        svc -> xa_be_a64_u32((3556769793 bor al_wrap((xa_be_a64_chk_u(A1, 65535, "svc") bsl 5))));
        brk -> xa_be_a64_u32((3558866944 bor al_wrap((xa_be_a64_chk_u(A1, 65535, "brk") bsl 5))));
        nop -> 3573751839;
        'dc-cvau' -> xa_be_a64_u32((3574299424 bor xa_be_a64_chk_reg31(A1, "dc-cvau")));
        'ic-ivau' -> xa_be_a64_u32((3574297888 bor xa_be_a64_chk_reg31(A1, "ic-ivau")));
        'mrs-ctr-el0' -> xa_be_a64_u32((3577413664 bor xa_be_a64_chk_reg31(A1, "mrs-ctr-el0")));
        'msr-tpidr' -> xa_be_a64_u32((3575369792 bor xa_be_a64_chk_reg31(A1, "msr")));
        'mrs-tpidr' -> xa_be_a64_u32((3577466944 bor xa_be_a64_chk_reg31(A1, "mrs")));
        'mrs-cntvct' -> xa_be_a64_u32((3577471040 bor xa_be_a64_chk_reg31(A1, "cntvct")));
        'fadd-d' -> xa_be_a64_dproc2_word(509618176, A1, A2, A3);
        'fsub-d' -> xa_be_a64_dproc2_word(509622272, A1, A2, A3);
        'fmul-d' -> xa_be_a64_dproc2_word(509609984, A1, A2, A3);
        'fdiv-d' -> xa_be_a64_dproc2_word(509614080, A1, A2, A3);
        'fsqrt-d' -> xa_be_a64_dproc2_word(509722624, A1, A2, 0);
        'fmadd-d' -> xa_be_a64_dproc3_word(524288000, A1, A2, A3, A4);
        'fcmp-d' -> xa_be_a64_dproc2_word(509616128, 0, A1, A2);
        'fmov-dd' -> xa_be_a64_dproc2_word(509624320, A1, A2, 0);
        'fmov-dx' -> xa_be_a64_dproc2_word(2657550336, A1, A2, 0);
        'fmov-xd' -> xa_be_a64_dproc2_word(2657484800, A1, A2, 0);
        'scvtf-dx' -> xa_be_a64_dproc2_word(2657222656, A1, A2, 0);
        'fcvtzs-xd' -> xa_be_a64_dproc2_word(2658664448, A1, A2, 0);
        'fadd-s' -> xa_be_a64_dproc2_word(505423872, A1, A2, A3);
        'fsub-s' -> xa_be_a64_dproc2_word(505427968, A1, A2, A3);
        'fmul-s' -> xa_be_a64_dproc2_word(505415680, A1, A2, A3);
        'fdiv-s' -> xa_be_a64_dproc2_word(505419776, A1, A2, A3);
        'fsqrt-s' -> xa_be_a64_dproc2_word(505528320, A1, A2, 0);
        'fmadd-s' -> xa_be_a64_dproc3_word(520093696, A1, A2, A3, A4);
        'fcmp-s' -> xa_be_a64_dproc2_word(505421824, 0, A1, A2);
        'fmov-ss' -> xa_be_a64_dproc2_word(505430016, A1, A2, 0);
        'fmov-sx' -> xa_be_a64_dproc2_word(505872384, A1, A2, 0);
        'fmov-xs' -> xa_be_a64_dproc2_word(505806848, A1, A2, 0);
        'fcvt-ds' -> xa_be_a64_dproc2_word(505593856, A1, A2, 0);
        'fcvt-sd' -> xa_be_a64_dproc2_word(509755392, A1, A2, 0);
        'cnt-8b' -> xa_be_a64_dproc2_word(237000704, A1, A2, 0);
        'addv-8b' -> xa_be_a64_dproc2_word(238139392, A1, A2, 0);
        _ -> error(("Unknown AArch64 opcode: " ++ al_str(Op)))
    end.

%% Split a 64-bit integer into its four 16-bit unsigned halfwords (hw0..hw3) for MOVZ/MOVN/MOVK synthesis.
xa_be_a64_u64_chunks(N) ->
    W0 = al_mod(N, 65536),
    Q0 = al_div((N - W0), 65536),
    W1 = al_mod(Q0, 65536),
    Q1 = al_div((Q0 - W1), 65536),
    W2 = al_mod(Q1, 65536),
    Q2 = al_div((Q1 - W2), 65536),
    W3 = al_mod(Q2, 65536),
    [W0, W1, W2, W3].

%% Count how many 16-bit chunks equal 0 or 0xffff to choose the shorter MOVZ vs MOVN immediate sequence.
xa_be_a64_count_eq(Xs, V, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            xa_be_a64_count_eq(al_cdr(Xs), V, case (al_car(Xs) =:= V) of
    true -> al_wrap((Acc + 1));
    false -> Acc
end)
    end.

%% Emit minimal MOVZ/MOVN + MOVK instructions skipping all-zero (or all-one) 16-bit halfwords.
xa_be_a64_emit_imm64_movk_loop(Rd, Chunks, Hw, Started, InvP, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> Acc;
        false ->
            W = al_car(Chunks),
            Skip = case al_truthy(InvP) of
                true -> (W =:= 65535);
                false -> (W =:= 0)
            end,
            case al_truthy(Skip) of
                true -> xa_be_a64_emit_imm64_movk_loop(Rd, al_cdr(Chunks), al_wrap((Hw + 1)), Started, InvP, Acc);
                false ->
                    Ins = case al_truthy(Started) of
                        true -> [movk, Rd, W, Hw];
                        false -> case al_truthy(InvP) of
                            true -> [movn, Rd, (W bxor 65535), Hw];
                            false -> [movz, Rd, W, Hw]
                        end
                    end,
                    xa_be_a64_emit_imm64_movk_loop(Rd, al_cdr(Chunks), al_wrap((Hw + 1)), true, InvP, [Ins | Acc])
            end
    end.

%% Materialize any 64-bit constant into `rd` using 1-word logical-immediate ORR when encodable,
%% else the shortest MOVZ/MOVN + MOVK sequence.
xa_be_a64_emit_imm64_onto(Rd, Val, Acc) ->
    Cs = xa_be_a64_u64_chunks(Val),
    N0 = xa_be_a64_count_eq(Cs, 0, 0),
    Nf = xa_be_a64_count_eq(Cs, 65535, 0),
    case (N0 =:= 4) of
        true -> [[movz, Rd, 0, 0] | Acc];
        false -> case (Nf =:= 4) of
            true -> [[movn, Rd, 0, 0] | Acc];
            false -> case ((Rd < 31) andalso (N0 < 3) andalso (Nf < 3)) of
                true -> Bm = xa_be_a64_encode_bitmask(Val),
                case (not (Bm =:= nil orelse Bm =:= [])) of
                    true -> [[case (al_nth(0, Bm) =:= 1) of
    true -> 'orr-bm';
    false -> 'orr-bm0'
end, Rd, 31, al_nth(1, Bm), al_nth(2, Bm)] | Acc];
                    false -> case (Nf > N0) of
                        true -> xa_be_a64_emit_imm64_movk_loop(Rd, Cs, 0, nil, true, Acc);
                        false -> xa_be_a64_emit_imm64_movk_loop(Rd, Cs, 0, nil, nil, Acc)
                    end
                end;
                false -> case (Nf > N0) of
                    true -> xa_be_a64_emit_imm64_movk_loop(Rd, Cs, 0, nil, true, Acc);
                    false -> xa_be_a64_emit_imm64_movk_loop(Rd, Cs, 0, nil, nil, Acc)
                end
            end
        end
    end.

%% Bitmask encoder: returns (list n immr imms) for N=1 (64b) and N=0 (32/16/8/4/2b) or nil
%% Find the lowest set bit position `r` and shifted remainder of a candidate bitmask pattern.
xa_be_a64_bitmask_match_loop(W, R) ->
    case (R >= 64) of
        true -> nil;
        false ->
            Lsb = al_mod(W, 2),
            Next = al_div((W - Lsb), 2),
            case (Lsb =:= 1) of
                true -> [R | W];
                false -> xa_be_a64_bitmask_match_loop(Next, al_wrap((R + 1)))
            end
    end.

%% Verify that a shifted value consists solely of a contiguous run of 1-bits and return its length, or nil.
xa_be_a64_count_ones_u64(W, Acc) ->
    case (W =:= 0) of
        true -> Acc;
        false ->
            B = al_mod(W, 2),
            case (B =:= 0) of
                true -> nil;
                false -> xa_be_a64_count_ones_u64(al_div((W - 1), 2), al_wrap((Acc + 1)))
            end
    end.

%% Attempt ARMv8 N=0 repeating sub-element bitmask encoding (element width 2/4/8/16/32 bits).
xa_be_a64_encode_bitmask_sub_one(U, Esize, Mode, Mult) ->
    Pat = al_mod(U, Mode),
    case ((Pat =:= 0) orelse (Pat =:= al_wrap((Mode - 1))) orelse (not (U =:= (Pat * Mult)))) of
        true -> nil;
        false ->
            Emask = al_wrap((Mode - 1)),
            case ((Pat band 1) =:= 0) of
                true ->
                    M = xa_be_a64_bitmask_match_loop(Pat, 0),
                    R = al_car(M),
                    K = xa_be_a64_count_ones_u64(al_cdr(M), 0),
                    case ((not (K =:= nil orelse K =:= [])) andalso (K >= 1) andalso (K < Esize)) of
                        true -> [0, (al_wrap((Esize - R)) band al_wrap((Esize - 1))), al_wrap((al_wrap((64 - al_wrap((2 * Esize)))) + al_wrap((K - 1))))];
                        false -> nil
                    end;
                false ->
                    InvP = al_wrap((Emask - Pat)),
                    M_1 = xa_be_a64_bitmask_match_loop(InvP, 0),
                    R0 = al_car(M_1),
                    K0 = xa_be_a64_count_ones_u64(al_cdr(M_1), 0),
                    case ((not (K0 =:= nil orelse K0 =:= [])) andalso (K0 >= 1) andalso (K0 < Esize)) of
                        true ->
                            K_1 = al_wrap((Esize - K0)),
                            R_1 = (al_wrap((R0 + K0)) band al_wrap((Esize - 1))),
                            [0, (al_wrap((Esize - R_1)) band al_wrap((Esize - 1))), al_wrap((al_wrap((64 - al_wrap((2 * Esize)))) + al_wrap((K_1 - 1))))];
                        false -> nil
                    end
            end
    end.

%% Search ARMv8 sub-64-bit repeating element widths (32..2) for a valid N=0 logical immediate encoding.
xa_be_a64_encode_bitmask_sub(U, Esizes) ->
    case (Esizes =:= nil orelse Esizes =:= []) of
        true -> nil;
        false ->
            E = al_car(Esizes),
            Mode = case E of
                32 -> 4294967296;
                16 -> 65536;
                8 -> 256;
                4 -> 16;
                _ -> 4
            end,
            Mult = case E of
                32 -> 4294967297;
                16 -> 281479271743489;
                8 -> 72340172838076673;
                4 -> 1229782938247303441;
                _ -> 6148914691236517205
            end,
            Hit = xa_be_a64_encode_bitmask_sub_one(U, E, Mode, Mult),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> Hit;
                false -> xa_be_a64_encode_bitmask_sub(U, al_cdr(Esizes))
            end
    end.

%% Encode a 64-bit integer as an ARMv8 logical bitmask immediate `(N immr imms)` for AND/ORR/EOR/TST, or nil.
xa_be_a64_encode_bitmask(Val) ->
    U = al_mod(Val, 18446744073709551616),
    case ((U =:= 0) orelse (U =:= 18446744073709551615)) of
        true -> nil;
        false ->
            InvU = (18446744073709551615 - U),
            Lo1 = al_mod(U, 2),
            N1 = case (Lo1 =:= 0) of
                true ->
                    M = xa_be_a64_bitmask_match_loop(U, 0),
                    R = al_car(M),
                    K = xa_be_a64_count_ones_u64(al_cdr(M), 0),
                    case ((not (K =:= nil orelse K =:= [])) andalso (K >= 1) andalso (K =< 63)) of
                        true -> [1, (al_wrap((64 - R)) band 63), al_wrap((K - 1))];
                        false -> nil
                    end;
                false ->
                    M_1 = xa_be_a64_bitmask_match_loop(InvU, 0),
                    R0 = al_car(M_1),
                    K0 = xa_be_a64_count_ones_u64(al_cdr(M_1), 0),
                    case ((not (K0 =:= nil orelse K0 =:= [])) andalso (K0 >= 1) andalso (K0 =< 63)) of
                        true ->
                            K_1 = al_wrap((64 - K0)),
                            R_1 = al_mod(al_wrap((R0 + K0)), 64),
                            [1, (al_wrap((64 - R_1)) band 63), al_wrap((K_1 - 1))];
                        false -> nil
                    end
            end,
            case (not (N1 =:= nil orelse N1 =:= [])) of
                true -> N1;
                false -> xa_be_a64_encode_bitmask_sub(U, [32, 16, 8, 4, 2])
            end
    end.

%% Convert an N=1 bitmask opcode (`and-bm`/`orr-bm`/`eor-bm`/`tst-bm`) to its N=0 (`*-bm0`) variant.
xa_be_a64_bm0_op(BmOp) ->
    case BmOp of
        'and-bm' -> 'and-bm0';
        'orr-bm' -> 'orr-bm0';
        'eor-bm' -> 'eor-bm0';
        'tst-bm' -> 'tst-bm0';
        _ -> BmOp
    end.

%% Emit a single-instruction logical immediate when the mask encodes cleanly, else materialize via `tmp`.
xa_be_a64_emit_bitm_op_onto(BmOp, RrOp, Rd, Rn, Val, Tmp, Acc) ->
    Bm = xa_be_a64_encode_bitmask(Val),
    case (not (Bm =:= nil orelse Bm =:= [])) of
        true ->
            Op = case (al_nth(0, Bm) =:= 1) of
                true -> BmOp;
                false -> xa_be_a64_bm0_op(BmOp)
            end,
            [[Op, Rd, Rn, al_nth(1, Bm), al_nth(2, Bm)] | Acc];
        false ->
            _Th1 = Acc,
            _Th2 = xa_be_a64_emit_imm64_onto(Tmp, Val, _Th1),
            [[RrOp, Rd, Rn, Tmp] | _Th2]
    end.

%% Emit `rd = rn + off` using ADD/SUB imm12, shifted imm12 (<<12), 2-step 24-bit imm, or imm64 + ADD/ADD-EXT.
xa_be_a64_emit_add_off_onto(Rd, Rn, Off, Tmp, Acc) ->
    case (Off =:= 0) of
        true -> case (Rd =:= Rn) of
            true -> Acc;
            false -> [['mov-rr', Rd, Rn] | Acc]
        end;
        false -> case ((Off > 0) andalso (Off =< 4095)) of
            true -> [['add-i', Rd, Rn, Off] | Acc];
            false -> case ((Off < 0) andalso (Off >= -4095)) of
                true -> [['sub-i', Rd, Rn, (0 - Off)] | Acc];
                false -> case ((Off > 0) andalso (Off =< 16773120) andalso (al_mod(Off, 4096) =:= 0)) of
                    true -> [['add-i12', Rd, Rn, al_div(Off, 4096)] | Acc];
                    false -> case ((Off < 0) andalso (Off >= -16773120) andalso (al_mod((0 - Off), 4096) =:= 0)) of
                        true -> [['sub-i12', Rd, Rn, al_div((0 - Off), 4096)] | Acc];
                        false -> case ((Off > 0) andalso (Off =< 16777215)) of
                            true -> Hi = al_div(Off, 4096),
                            Lo = (Off band 4095),
                            _Th1 = Acc,
                            _Th2 = [['add-i12', Rd, Rn, Hi] | _Th1],
                            [['add-i', Rd, Rd, Lo] | _Th2];
                            false -> case ((Off < 0) andalso (Off >= -16777215)) of
                                true -> A = (0 - Off),
                                Hi_1 = al_div(A, 4096),
                                Lo_1 = (A band 4095),
                                _Th1_1 = Acc,
                                _Th2_1 = [['sub-i12', Rd, Rn, Hi_1] | _Th1_1],
                                [['sub-i', Rd, Rd, Lo_1] | _Th2_1];
                                false -> Treg = case ((Rd =:= Rn) orelse (Rd =:= 31)) of
                                    true -> Tmp;
                                    false -> Rd
                                end,
                                _Th1_2 = Acc,
                                _Th2_2 = xa_be_a64_emit_imm64_onto(Treg, Off, _Th1_2),
                                [[case ((Rd =:= 31) orelse (Rn =:= 31)) of
    true -> 'add-ext';
    false -> 'add-r'
end, Rd, Rn, Treg] | _Th2_2]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Smart load/store with arbitrary offset:
%% `width-kind`: 'x 'w 'sw 'h 'sh 'b 'sb 'd 's 'q
%% Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its unscaled LDUR* mnemonic.
xa_be_a64_ld_unscaled_op(Wk) ->
    case Wk of
        x -> 'ldur-x';
        w -> 'ldur-w';
        sw -> 'ldursw-x';
        h -> 'ldur-h';
        sh -> 'ldursh-x';
        b -> 'ldur-b';
        sb -> 'ldursb-x';
        d -> 'ldur-d';
        s -> 'ldur-s';
        q -> 'ldur-q';
        _ -> 'ldur-x'
    end.

%% Map a width-kind symbol (`x/w/h/b/d/s/q`) to its unscaled STUR* mnemonic.
xa_be_a64_st_unscaled_op(Wk) ->
    case Wk of
        x -> 'stur-x';
        w -> 'stur-w';
        h -> 'stur-h';
        b -> 'stur-b';
        d -> 'stur-d';
        s -> 'stur-s';
        q -> 'stur-q';
        _ -> 'stur-x'
    end.

%% Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its scaled unsigned-offset LDR* mnemonic.
xa_be_a64_ld_scaled_op(Wk) ->
    case Wk of
        x -> 'ldr-x';
        w -> 'ldr-w';
        sw -> 'ldrsw-x';
        h -> 'ldr-h';
        sh -> 'ldrsh-x';
        b -> 'ldr-b';
        sb -> 'ldrsb-x';
        d -> 'ldr-d';
        s -> 'ldr-s';
        q -> 'ldr-q';
        _ -> 'ldr-x'
    end.

%% Map a width-kind symbol (`x/w/h/b/d/s/q`) to its scaled unsigned-offset STR* mnemonic.
xa_be_a64_st_scaled_op(Wk) ->
    case Wk of
        x -> 'str-x';
        w -> 'str-w';
        h -> 'str-h';
        b -> 'str-b';
        d -> 'str-d';
        s -> 'str-s';
        q -> 'str-q';
        _ -> 'str-x'
    end.

%% Return the natural byte alignment/scale (1, 2, 4, 8, or 16) for a load/store width-kind.
xa_be_a64_wk_scale(Wk) ->
    case Wk of
        AlCase_1 when AlCase_1 =:= x; AlCase_1 =:= d -> 8;
        AlCase_2 when AlCase_2 =:= w; AlCase_2 =:= sw; AlCase_2 =:= s -> 4;
        AlCase_3 when AlCase_3 =:= h; AlCase_3 =:= sh -> 2;
        AlCase_4 when AlCase_4 =:= b; AlCase_4 =:= sb -> 1;
        q -> 16;
        _ -> 8
    end.

%% Test whether an offset fits directly in either LDUR/STUR simm9 [-256, 255] or scaled imm12.
xa_be_a64_off_direct_p(Off, Scale) ->
    (((Off >= -256) andalso (Off =< 255)) orelse ((Off >= 0) andalso (Off =< (4095 * Scale)) andalso (al_mod(Off, Scale) =:= 0))).

%% Emit a load from `[rn + off]` using LDUR/LDR when in range, else materialize the effective address first.
xa_be_a64_emit_load_off_onto(Wk, Rt, Rn, Off, TmpHint, Acc) ->
    Scale = xa_be_a64_wk_scale(Wk),
    case ((Off >= -256) andalso (Off =< 255)) of
        true -> [[xa_be_a64_ld_unscaled_op(Wk), Rt, Rn, Off] | Acc];
        false -> case ((Off >= 0) andalso (Off =< (4095 * Scale)) andalso (al_mod(Off, Scale) =:= 0)) of
            true -> [[xa_be_a64_ld_scaled_op(Wk), Rt, Rn, Off] | Acc];
            false -> IsFp = ((Wk =:= d) orelse (Wk =:= s) orelse (Wk =:= q)),
            Areg = case (not al_truthy(IsFp)) of
                true -> case ((Rt >= 0) andalso (Rt =< 30) andalso (not (Rt =:= Rn))) of
                    true -> Rt;
                    false -> TmpHint
                end;
                false -> TmpHint
            end,
            Acc1 = xa_be_a64_emit_add_off_onto(Areg, Rn, Off, case (Areg =:= 17) of
    true -> 16;
    false -> 17
end, Acc),
            [[xa_be_a64_ld_scaled_op(Wk), Rt, Areg, 0] | Acc1]
        end
    end.

%% Emit a store to `[rn + off]` using STUR/STR when in range, else compute the address cleanly
%% (preserving live `rt`/`rn` and adjusting `off` by +16 if an emergency stack push is needed when `rn == sp`).
xa_be_a64_emit_store_off_onto(Wk, Rt, Rn, Off, TmpHint, Acc) ->
    Scale = xa_be_a64_wk_scale(Wk),
    case ((Off >= -256) andalso (Off =< 255)) of
        true -> [[xa_be_a64_st_unscaled_op(Wk), Rt, Rn, Off] | Acc];
        false -> case ((Off >= 0) andalso (Off =< (4095 * Scale)) andalso (al_mod(Off, Scale) =:= 0)) of
            true -> [[xa_be_a64_st_scaled_op(Wk), Rt, Rn, Off] | Acc];
            false -> IsFp = ((Wk =:= d) orelse (Wk =:= s) orelse (Wk =:= q)),
            Cand = case ((not al_truthy(IsFp)) andalso (TmpHint =:= Rt)) of
                true ->
                    case (TmpHint =:= 17) of
                        true -> 16;
                        false -> 17
                    end;
                false -> TmpHint
            end,
            Areg = case (Cand =:= Rn) of
                true ->
                    case (Cand =:= 17) of
                        true -> 16;
                        false -> 17
                    end;
                false -> Cand
            end,
            case (((not al_truthy(IsFp)) andalso (Areg =:= Rt)) orelse (Areg =:= Rn)) of
                true ->
                    Sreg = case ((not (Rt =:= 15)) andalso (not (Rn =:= 15))) of
                        true -> 15;
                        false -> case ((not (Rt =:= 14)) andalso (not (Rn =:= 14))) of
                            true -> 14;
                            false -> 13
                        end
                    end,
                    _Th1 = Acc,
                    _Th2 = [['sub-i', 31, 31, 16] | _Th1],
                    _Th3 = [['str-x', Sreg, 31, 0] | _Th2],
                    _Th4 = xa_be_a64_emit_add_off_onto(Sreg, Rn, case (Rn =:= 31) of
    true -> al_wrap((Off + 16));
    false -> Off
end, Sreg, _Th3),
                    _Th5 = [[xa_be_a64_st_scaled_op(Wk), Rt, Sreg, 0] | _Th4],
                    _Th6 = [['ldr-x', Sreg, 31, 0] | _Th5],
                    [['add-i', 31, 31, 16] | _Th6];
                false ->
                    Acc1 = xa_be_a64_emit_add_off_onto(Areg, Rn, Off, case (Areg =:= 17) of
    true -> 16;
    false -> 17
end, Acc),
                    [[xa_be_a64_st_scaled_op(Wk), Rt, Areg, 0] | Acc1]
            end
        end
    end.

%% Compute the byte padding needed to advance `pos` to the next multiple of `align`.
xa_be_a64_align_pad(Pos, Align) ->
    Rem = al_mod(Pos, Align),
    case (Rem =:= 0) of
        true -> 0;
        false -> (Align - Rem)
    end.

%% Test whether an assembler form is a data/directive item rather than an executable instruction.
xa_be_a64_data_form_p(Op) ->
    ((Op =:= lbl) orelse (Op =:= align8) orelse (Op =:= align16) orelse (Op =:= u64) orelse (Op =:= 'u64-lbl') orelse (Op =:= addr) orelse (Op =:= bytes) orelse (Op =:= zeros)).

%% Bind queued label names to a virtual address and code/data flag, rejecting duplicate definitions.
xa_be_a64_bind_pending(Pending, Vaddr, CodeP, Lbls) ->
    case (Pending =:= nil orelse Pending =:= []) of
        true -> Lbls;
        false ->
            Nm = al_car(Pending),
            case al_truthy(xa_sb_has_p(Nm, Lbls)) of
                true -> error(("Duplicate AArch64 label: " ++ al_str(Nm)));
                false -> xa_be_a64_bind_pending(al_cdr(Pending), Vaddr, CodeP, xa_sb_put(Nm, [Vaddr | CodeP], Lbls))
            end
    end.

%% Return the encoded byte length of one AArch64 instruction, far-branch pair (8B), or data directive.
xa_be_a64_form_size(Form, Pos) ->
    Op = al_car(Form),
    case Op of
        lbl -> 0;
        align8 -> xa_be_a64_align_pad(Pos, 8);
        align16 -> xa_be_a64_align_pad(Pos, 16);
        AlCase_1 when AlCase_1 =:= u64; AlCase_1 =:= 'u64-lbl'; AlCase_1 =:= addr -> 8;
        bytes -> al_len(al_nth(1, Form));
        zeros -> Cnt = al_nth(1, Form),
        case (Cnt > 0) of
            true -> Cnt;
            false -> 0
        end;
        AlCase_2 when AlCase_2 =:= 'adr-lbl'; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= 'cbnz-far'; AlCase_2 =:= 'tbz-far'; AlCase_2 =:= 'tbnz-far' -> 8;
        _ -> 4
    end.

%% Pass-1 layout walk assigning virtual addresses to all labels and checking 4-byte instruction alignment.
xa_be_a64_layout_loop(Forms, Pos, Vbase, Pending, Lbls) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Pos | xa_be_a64_bind_pending(Pending, (Vbase + Pos), nil, Lbls)];
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            case (Op =:= lbl) of
                true -> xa_be_a64_layout_loop(al_cdr(Forms), Pos, Vbase, [al_nth(1, Form) | Pending], Lbls);
                false -> case ((Op =:= align8) orelse (Op =:= align16)) of
                    true -> Pad = xa_be_a64_align_pad(Pos, case (Op =:= align16) of
    true -> 16;
    false -> 8
end),
                    xa_be_a64_layout_loop(al_cdr(Forms), (Pos + Pad), Vbase, Pending, Lbls);
                    false -> case ((Op =:= u64) orelse (Op =:= 'u64-lbl') orelse (Op =:= addr) orelse (Op =:= bytes) orelse (Op =:= zeros)) of
                        true -> Sz = xa_be_a64_form_size(Form, Pos),
                        xa_be_a64_layout_loop(al_cdr(Forms), (Pos + Sz), Vbase, nil, xa_be_a64_bind_pending(Pending, (Vbase + Pos), nil, Lbls));
                        false -> case (not ((Pos band 3) =:= 0)) of
                            true -> error(("Unaligned AArch64 instruction at " ++ al_str(Pos)));
                            false ->
                                Sz_1 = case ((Op =:= 'adr-lbl') orelse (Op =:= 'bcond-far') orelse (Op =:= 'cbz-far') orelse (Op =:= 'cbnz-far') orelse (Op =:= 'tbz-far') orelse (Op =:= 'tbnz-far')) of
                                    true -> 8;
                                    false -> 4
                                end,
                                xa_be_a64_layout_loop(al_cdr(Forms), (Pos + Sz_1), Vbase, nil, xa_be_a64_bind_pending(Pending, (Vbase + Pos), true, Lbls))
                        end
                    end
                end
            end
    end.

%% Rewrite out-of-range conditional branches (`bcond`/`cbz`/`cbnz` > ±1 MiB, `tbz`/`tbnz` > ±32 KiB) to `*-far`.
xa_be_a64_widen_bcond_loop(Forms, Pos, Vbase, Lbls, Changed, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Changed | lists:reverse(Acc)];
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            Sz = xa_be_a64_form_size(Form, Pos),
            case ((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) of
                true -> Tgt = xa_be_a64_lookup_lbl(al_nth(2, Form), Lbls, true),
                Delta = (Tgt - (Vbase + Pos)),
                case ((Delta < -1048576) orelse (Delta >= 1048576)) of
                    true ->
                        FarOp = case Op of
                            bcond -> 'bcond-far';
                            cbz -> 'cbz-far';
                            _ -> 'cbnz-far'
                        end,
                        xa_be_a64_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Lbls, true, [[FarOp, al_nth(1, Form), al_nth(2, Form)] | Acc]);
                    false -> xa_be_a64_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Lbls, Changed, [Form | Acc])
                end;
                false -> case ((Op =:= tbz) orelse (Op =:= tbnz)) of
                    true -> Tgt_1 = xa_be_a64_lookup_lbl(al_nth(3, Form), Lbls, true),
                    Delta_1 = (Tgt_1 - (Vbase + Pos)),
                    case ((Delta_1 < -32768) orelse (Delta_1 >= 32768)) of
                        true ->
                            FarOp_1 = case (Op =:= tbz) of
                                true -> 'tbz-far';
                                false -> 'tbnz-far'
                            end,
                            xa_be_a64_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Lbls, true, [[FarOp_1, al_nth(1, Form), al_nth(2, Form), al_nth(3, Form)] | Acc]);
                        false -> xa_be_a64_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Lbls, Changed, [Form | Acc])
                    end;
                    false -> xa_be_a64_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Lbls, Changed, [Form | Acc])
                end
            end
    end.

%% Fast check for any `tbz`/`tbnz` exceeding ±32 KiB when total code span is between 32 KiB and 1 MiB.
xa_be_a64_has_oob_tbz_p(Forms, Pos, Vbase, Lbls) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            Sz = xa_be_a64_form_size(Form, Pos),
            case (((Op =:= tbz) orelse (Op =:= tbnz)) andalso al_truthy(begin
    Delta = (xa_be_a64_lookup_lbl(al_nth(3, Form), Lbls, true) - (Vbase + Pos)),
    ((Delta < -32768) orelse (Delta >= 32768))
end)) of
                true -> true;
                false -> xa_be_a64_has_oob_tbz_p(al_cdr(Forms), (Pos + Sz), Vbase, Lbls)
            end
    end.

%% Iterate layout and conditional-branch widening until all branch displacements fit their instruction ranges.
xa_be_a64_layout_code_fixpoint(Forms, StartPos, Vbase) ->
    Lay = xa_be_a64_layout_loop(Forms, StartPos, Vbase, nil, #{}),
    Span = (al_car(Lay) - StartPos),
    case (Span < 32768) of
        true -> [al_car(Lay), al_cdr(Lay), Forms];
        false -> case ((Span < 1048576) andalso (not al_truthy(xa_be_a64_has_oob_tbz_p(Forms, StartPos, Vbase, al_cdr(Lay))))) of
            true -> [al_car(Lay), al_cdr(Lay), Forms];
            false -> Wr = xa_be_a64_widen_bcond_loop(Forms, StartPos, Vbase, al_cdr(Lay), nil, nil),
            case al_truthy(al_car(Wr)) of
                true -> xa_be_a64_layout_code_fixpoint(al_cdr(Wr), StartPos, Vbase);
                false -> [al_car(Lay), al_cdr(Lay), Forms]
            end
        end
    end.

%% Pass-2 encoder converting laid-out code or data forms into packed little-endian byte chunks.
xa_be_a64_encode_loop(Forms, Pos, Vbase, Lbls, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            case Op of
                lbl -> xa_be_a64_encode_loop(al_cdr(Forms), Pos, Vbase, Lbls, Acc);
                AlCase_1 when AlCase_1 =:= align8; AlCase_1 =:= align16 -> Pad = xa_be_a64_align_pad(Pos, case (Op =:= align16) of
    true -> 16;
    false -> 8
end),
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + Pad), Vbase, Lbls, xa_push_zeros_raw(Pad, Acc));
                zeros -> Cnt = al_nth(1, Form),
                case (Cnt > 0) of
                    true -> xa_be_a64_encode_loop(al_cdr(Forms), (Pos + Cnt), Vbase, Lbls, xa_push_zeros_raw(Cnt, Acc));
                    false -> xa_be_a64_encode_loop(al_cdr(Forms), Pos, Vbase, Lbls, Acc)
                end;
                bytes -> S = al_nth(1, Form),
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + al_len(S)), Vbase, Lbls, xa_push_ascii_raw(S, Acc));
                u64 -> xa_be_a64_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Lbls, xa_push_u64_raw(al_nth(1, Form), Acc));
                AlCase_2 when AlCase_2 =:= 'u64-lbl'; AlCase_2 =:= addr -> Tgt = xa_be_a64_lookup_lbl(al_nth(1, Form), Lbls, nil),
                Addend = case (xa_list_len(Form) >= 3) of
                    true -> al_nth(2, Form);
                    false -> 0
                end,
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Lbls, xa_push_u64_raw((Tgt + Addend), Acc));
                'adr-lbl' -> Ws = xa_be_a64_adrp_words(al_nth(1, Form), al_nth(2, Form), (Vbase + Pos), Lbls),
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Lbls, [xa_pk_u32(al_cdr(Ws)) | [xa_pk_u32(al_car(Ws)) | Acc]]);
                'bcond-far' -> Ws_1 = xa_be_a64_bcond_far_words(al_nth(1, Form), al_nth(2, Form), (Vbase + Pos), Lbls),
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Lbls, [xa_pk_u32(al_cdr(Ws_1)) | [xa_pk_u32(al_car(Ws_1)) | Acc]]);
                AlCase_3 when AlCase_3 =:= 'cbz-far'; AlCase_3 =:= 'cbnz-far' -> Ws_2 = xa_be_a64_cbz_far_words((Op =:= 'cbnz-far'), al_nth(1, Form), al_nth(2, Form), (Vbase + Pos), Lbls),
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Lbls, [xa_pk_u32(al_cdr(Ws_2)) | [xa_pk_u32(al_car(Ws_2)) | Acc]]);
                AlCase_4 when AlCase_4 =:= 'tbz-far'; AlCase_4 =:= 'tbnz-far' -> Ws_3 = xa_be_a64_tbz_far_words((Op =:= 'tbnz-far'), al_nth(1, Form), al_nth(2, Form), al_nth(3, Form), (Vbase + Pos), Lbls),
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Lbls, [xa_pk_u32(al_cdr(Ws_3)) | [xa_pk_u32(al_car(Ws_3)) | Acc]]);
                _ -> W = xa_be_a64_inst_word(Form, (Vbase + Pos), Lbls),
                xa_be_a64_encode_loop(al_cdr(Forms), (Pos + 4), Vbase, Lbls, [xa_pk_u32(W) | Acc])
            end
    end.

%% Emit the 64-byte ELF64 executable header for Linux AArch64 (`e_machine = EM_AARCH64 = 183`).
xa_be_a64_push_ehdr(Entry, Phnum, Acc) ->
    _Th1 = Acc,
    _Th2 = [xa_pk4(127, 69, 76, 70) | _Th1],
    _Th3 = [xa_pk4(2, 1, 1, 0) | _Th2],
    _Th4 = [-8 | _Th3],
    _Th5 = [xa_pk4(2, 0, 183, 0) | _Th4],
    _Th6 = [xa_pk4(1, 0, 0, 0) | _Th5],
    _Th7 = xa_push_u64_raw(Entry, _Th6),
    _Th8 = xa_push_u64_raw(64, _Th7),
    _Th9 = [-12 | _Th8],
    _Th10 = [xa_pk4(64, 0, 56, 0) | _Th9],
    _Th11 = [xa_pk_u32(Phnum) | _Th10],
    [-4 | _Th11].

%% Emit one 56-byte `PT_LOAD` ELF64 program header describing an RX code or RW data+bss segment.
xa_be_a64_push_phdr(Flags, Off, Vaddr, Filesz, Memsz, Align, Acc) ->
    _Th1 = Acc,
    _Th2 = [xa_pk_u32(1) | _Th1],
    _Th3 = [xa_pk_u32(Flags) | _Th2],
    _Th4 = xa_push_u64_raw(Off, _Th3),
    _Th5 = xa_push_u64_raw(Vaddr, _Th4),
    _Th6 = xa_push_u64_raw(Vaddr, _Th5),
    _Th7 = xa_push_u64_raw(Filesz, _Th6),
    _Th8 = xa_push_u64_raw(Memsz, _Th7),
    xa_push_u64_raw(Align, _Th8).

%% Two-segment static Linux AArch64 ELF64 writer:
%% Segment 0 (RX): ELF header + 2 Phdrs (176B) + code-forms
%% Segment 1 (RW): 64KiB-aligned data-forms + bss
xa_be_a64_emit_elf(CodeForms, DataForms, BssSize) ->
    Vbase = 4194304,
    CodeOff = 176,
    Cinfo = xa_be_a64_layout_code_fixpoint(CodeForms, CodeOff, Vbase),
    CodeEnd = al_nth(0, Cinfo),
    Tbl1 = al_nth(1, Cinfo),
    Wcode = al_nth(2, Cinfo),
    DataOff = xa_be_a64_align_up(CodeEnd, 65536),
    DataVaddr = (Vbase + DataOff),
    Dlay = xa_be_a64_layout_loop(DataForms, 0, DataVaddr, nil, Tbl1),
    DataSz = al_car(Dlay),
    Tbl2 = al_cdr(Dlay),
    BssPad = xa_be_a64_align_pad(DataSz, 8),
    BssVaddr = ((DataVaddr + DataSz) + BssPad),
    Tbl3 = xa_sb_put("xa_bss_base", [BssVaddr], Tbl2),
    Entry = xa_be_a64_lookup_lbl("_start", Tbl3, true),
    Dmemsz = ((DataSz + BssPad) + BssSize),
    R0 = xa_be_a64_push_ehdr(Entry, 2, nil),
    R1 = xa_be_a64_push_phdr(5, 0, Vbase, CodeEnd, CodeEnd, 65536, R0),
    R2 = xa_be_a64_push_phdr(6, DataOff, DataVaddr, DataSz, Dmemsz, 65536, R1),
    R3 = xa_be_a64_encode_loop(Wcode, CodeOff, Vbase, Tbl3, R2),
    Gap = (DataOff - CodeEnd),
    R4 = xa_push_zeros_raw(Gap, R3),
    R5 = xa_be_a64_encode_loop(DataForms, 0, DataVaddr, Tbl3, R4),
    TotBytes = (DataOff + DataSz),
    [TotBytes | lists:reverse(R5)].

%% Peephole pass on lowered AArch64 IR list (tail-recursive, O(n)):
%% Prunes redundant mov-rr/add-i/sub-i/b->lbl, forwards fp-slot store->load, cancels inverse mov-rr.
%% Identify algebraic no-op AArch64 IR instructions (`mov-rr r r`, `add-i/sub-i r r 0`) for pruning.
xa_be_a64_peep_nop_p(Ins) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> nil;
        false ->
            Op = al_car(Ins),
            case (Op =:= 'mov-rr') of
                true -> (al_nth(1, Ins) =:= al_nth(2, Ins));
                false -> case ((Op =:= 'add-i') orelse (Op =:= 'sub-i')) of
                    true -> ((al_nth(1, Ins) =:= al_nth(2, Ins)) andalso (al_nth(3, Ins) =:= 0));
                    false -> nil
                end
            end
    end.

%% Local 2-instruction peephole combiner: elides jump-to-next-label, forwards `[x29+off]` store->load
%% (excluding XZR=31), and drops redundant/inverse `mov-rr` pairs.
xa_be_a64_peep_emit(Ins, Acc) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> [Ins | Acc];
        false ->
            Prev = al_car(Acc),
            Op1 = al_car(Prev),
            Op2 = al_car(Ins),
            case ((Op1 =:= b) andalso (Op2 =:= lbl) andalso (al_nth(1, Prev) =:= al_nth(1, Ins))) of
                true -> [Ins | al_cdr(Acc)];
                false -> case ((Op1 =:= 'stur-x') andalso (Op2 =:= 'ldur-x') andalso (al_nth(2, Prev) =:= 29) andalso (al_nth(2, Ins) =:= 29) andalso (al_nth(3, Prev) =:= al_nth(3, Ins)) andalso is_number(al_nth(1, Prev)) andalso (not is_float(al_nth(1, Prev))) andalso (al_nth(1, Prev) < 31) andalso is_number(al_nth(1, Ins)) andalso (not is_float(al_nth(1, Ins))) andalso (al_nth(1, Ins) < 31)) of
                    true -> case (al_nth(1, Prev) =:= al_nth(1, Ins)) of
                        true -> Acc;
                        false -> xa_be_a64_peep_emit(['mov-rr', al_nth(1, Ins), al_nth(1, Prev)], Acc)
                    end;
                    false -> case ((Op1 =:= 'mov-rr') andalso (Op2 =:= 'mov-rr') andalso (((al_nth(1, Prev) =:= al_nth(2, Ins)) andalso (al_nth(2, Prev) =:= al_nth(1, Ins))) orelse ((al_nth(1, Prev) =:= al_nth(1, Ins)) andalso (al_nth(2, Prev) =:= al_nth(2, Ins))))) of
                        true -> Acc;
                        false -> [Ins | Acc]
                    end
                end
            end
    end.

%% Tail-recursive linear pass running `peep-nop-p` and `peep-emit` over an AArch64 IR list.
xa_be_a64_peep_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case al_truthy(xa_be_a64_peep_nop_p(Ins)) of
                true -> xa_be_a64_peep_loop(al_cdr(Xs), Acc);
                false -> xa_be_a64_peep_loop(al_cdr(Xs), xa_be_a64_peep_emit(Ins, Acc))
            end
    end.

%% Run the O(n) local AArch64 IR peephole optimizer before assembly.
xa_be_a64_peephole(IrList) ->
    xa_be_a64_peep_loop(IrList, nil).

%% Streaming & packed AArch64 assembler (fn-local ltbl, *-far external widening, NOP=0xd503201f)
%% Initialize a streaming per-function packed AArch64 assembler state `(pos gtbl acc rels widx sdefs)`.
xa_be_a64_stream_new(StartPos, SeedGtbl) ->
    [StartPos, SeedGtbl, nil, nil, 0, nil].

%% Append `n` AArch64 `NOP` words (`0xd503201f`) for executable alignment padding in packed chunks.
xa_be_a64_push_nop_words(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_be_a64_push_nop_words(al_wrap((N - 1)), [xa_pk_u32(3573751839) | Acc])
    end.

%% Collect string labels defined inside a single function so inter-function branches can be identified.
xa_be_a64_fn_collect_str_lbls(Forms, Tbl) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Tbl;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= lbl) andalso is_list(al_nth(1, F))) of
                true -> xa_be_a64_fn_collect_str_lbls(al_cdr(Forms), xa_sb_put(al_nth(1, F), true, Tbl));
                false -> xa_be_a64_fn_collect_str_lbls(al_cdr(Forms), Tbl)
            end
    end.

%% Pre-widen conditional branches targeting external string labels to `*-far` so chunk linking only needs 26-bit relocs.
xa_be_a64_fn_widen_ext_br(Forms, FnStrLbls, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            Op = al_car(F),
            Nf = case (((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) andalso is_list(al_nth(2, F)) andalso (not al_truthy(xa_sb_has_p(al_nth(2, F), FnStrLbls)))) of
                true -> [case Op of
    bcond -> 'bcond-far';
    cbz -> 'cbz-far';
    _ -> 'cbnz-far'
end, al_nth(1, F), al_nth(2, F)];
                false -> case (((Op =:= tbz) orelse (Op =:= tbnz)) andalso is_list(al_nth(3, F)) andalso (not al_truthy(xa_sb_has_p(al_nth(3, F), FnStrLbls)))) of
                    true -> [case (Op =:= tbz) of
    true -> 'tbz-far';
    false -> 'tbnz-far'
end, al_nth(1, F), al_nth(2, F), al_nth(3, F)];
                    false -> F
                end
            end,
            xa_be_a64_fn_widen_ext_br(al_cdr(Forms), FnStrLbls, [Nf | Acc])
    end.

%% Bind numeric labels into function-local `ltbl` and string labels into chunk `fn-gtbl` + export `sdefs`.
xa_be_a64_fn_bind_pending(Pending, Pos, Vbase, Ltbl, FnGtbl, Sdefs) ->
    case (Pending =:= nil orelse Pending =:= []) of
        true -> [Ltbl, FnGtbl, Sdefs];
        false ->
            Nm = al_car(Pending),
            Vaddr = (Vbase + Pos),
            case is_number(Nm) of
                true -> case al_truthy(xa_sb_has_p(Nm, Ltbl)) of
                    true -> error(("Duplicate AArch64 local label: " ++ al_str(Nm)));
                    false -> xa_be_a64_fn_bind_pending(al_cdr(Pending), Pos, Vbase, xa_sb_put(Nm, [Vaddr | true], Ltbl), FnGtbl, Sdefs)
                end;
                false -> case al_truthy(xa_sb_has_p(Nm, FnGtbl)) of
                    true -> error(("Duplicate AArch64 label: " ++ al_str(Nm)));
                    false -> xa_be_a64_fn_bind_pending(al_cdr(Pending), Pos, Vbase, Ltbl, xa_sb_put(Nm, [Vaddr | true], FnGtbl), [[Nm | Pos] | Sdefs])
                end
            end
    end.

%% Compute per-function instruction offsets and bind local/string labels in streaming packed assembly.
xa_be_a64_fn_layout_loop(Forms, Pos, Vbase, Pending, Ltbl, FnGtbl, Sdefs) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            Bs = xa_be_a64_fn_bind_pending(Pending, Pos, Vbase, Ltbl, FnGtbl, Sdefs),
            [Pos, al_nth(0, Bs), al_nth(1, Bs), al_nth(2, Bs)];
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            case (Op =:= lbl) of
                true -> xa_be_a64_fn_layout_loop(al_cdr(Forms), Pos, Vbase, [al_nth(1, Form) | Pending], Ltbl, FnGtbl, Sdefs);
                false -> case ((Op =:= align8) orelse (Op =:= align16)) of
                    true -> Pad = xa_be_a64_align_pad(Pos, case (Op =:= align16) of
    true -> 16;
    false -> 8
end),
                    xa_be_a64_fn_layout_loop(al_cdr(Forms), (Pos + Pad), Vbase, Pending, Ltbl, FnGtbl, Sdefs);
                    false -> case (Op =:= zeros) of
                        true -> Cnt = al_nth(1, Form),
                        Sz = case (Cnt > 0) of
                            true -> xa_be_a64_align_up(Cnt, 4);
                            false -> 0
                        end,
                        xa_be_a64_fn_layout_loop(al_cdr(Forms), (Pos + Sz), Vbase, Pending, Ltbl, FnGtbl, Sdefs);
                        false -> case (not ((Pos band 3) =:= 0)) of
                            true -> error(("Unaligned AArch64 instruction at " ++ al_str(Pos)));
                            false ->
                                Sz_1 = case ((Op =:= 'adr-lbl') orelse (Op =:= 'bcond-far') orelse (Op =:= 'cbz-far') orelse (Op =:= 'cbnz-far') orelse (Op =:= 'tbz-far') orelse (Op =:= 'tbnz-far')) of
                                    true -> 8;
                                    false -> 4
                                end,
                                Bs_1 = xa_be_a64_fn_bind_pending(Pending, Pos, Vbase, Ltbl, FnGtbl, Sdefs),
                                xa_be_a64_fn_layout_loop(al_cdr(Forms), (Pos + Sz_1), Vbase, nil, al_nth(0, Bs_1), al_nth(1, Bs_1), al_nth(2, Bs_1))
                        end
                    end
                end
            end
    end.

%% Check whether any function-local `tbz`/`tbnz` exceeds ±32 KiB during streaming function layout.
xa_be_a64_fn_has_oob_tbz_p(Forms, Pos, Vbase, Ltbl, FnGtbl) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            Sz = case (Op =:= zeros) of
                true -> case (al_nth(1, Form) > 0) of
                    true -> xa_be_a64_align_up(al_nth(1, Form), 4);
                    false -> 0
                end;
                false -> xa_be_a64_form_size(Form, Pos)
            end,
            case (((Op =:= tbz) orelse (Op =:= tbnz)) andalso al_truthy(begin
    Lbl = al_nth(3, Form),
    Tbl = case is_number(Lbl) of
        true -> Ltbl;
        false -> FnGtbl
    end,
    Delta = (xa_be_a64_lookup_lbl(Lbl, Tbl, true) - (Vbase + Pos)),
    ((Delta < -32768) orelse (Delta >= 32768))
end)) of
                true -> true;
                false -> xa_be_a64_fn_has_oob_tbz_p(al_cdr(Forms), (Pos + Sz), Vbase, Ltbl, FnGtbl)
            end
    end.

%% Widen out-of-range function-local `bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` to `*-far` in streaming assembly.
xa_be_a64_fn_widen_bcond_loop(Forms, Pos, Vbase, Ltbl, FnGtbl, Changed, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Changed | lists:reverse(Acc)];
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            Sz = case (Op =:= zeros) of
                true -> case (al_nth(1, Form) > 0) of
                    true -> xa_be_a64_align_up(al_nth(1, Form), 4);
                    false -> 0
                end;
                false -> xa_be_a64_form_size(Form, Pos)
            end,
            case ((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) of
                true -> Lbl = al_nth(2, Form),
                Tbl = case is_number(Lbl) of
                    true -> Ltbl;
                    false -> FnGtbl
                end,
                Tgt = xa_be_a64_lookup_lbl(Lbl, Tbl, true),
                Delta = (Tgt - (Vbase + Pos)),
                case ((Delta < -1048576) orelse (Delta >= 1048576)) of
                    true ->
                        FarOp = case Op of
                            bcond -> 'bcond-far';
                            cbz -> 'cbz-far';
                            _ -> 'cbnz-far'
                        end,
                        xa_be_a64_fn_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Ltbl, FnGtbl, true, [[FarOp, al_nth(1, Form), Lbl] | Acc]);
                    false -> xa_be_a64_fn_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Ltbl, FnGtbl, Changed, [Form | Acc])
                end;
                false -> case ((Op =:= tbz) orelse (Op =:= tbnz)) of
                    true -> Lbl_1 = al_nth(3, Form),
                    Tbl_1 = case is_number(Lbl_1) of
                        true -> Ltbl;
                        false -> FnGtbl
                    end,
                    Tgt_1 = xa_be_a64_lookup_lbl(Lbl_1, Tbl_1, true),
                    Delta_1 = (Tgt_1 - (Vbase + Pos)),
                    case ((Delta_1 < -32768) orelse (Delta_1 >= 32768)) of
                        true ->
                            FarOp_1 = case (Op =:= tbz) of
                                true -> 'tbz-far';
                                false -> 'tbnz-far'
                            end,
                            xa_be_a64_fn_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Ltbl, FnGtbl, true, [[FarOp_1, al_nth(1, Form), al_nth(2, Form), Lbl_1] | Acc]);
                        false -> xa_be_a64_fn_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Ltbl, FnGtbl, Changed, [Form | Acc])
                    end;
                    false -> xa_be_a64_fn_widen_bcond_loop(al_cdr(Forms), (Pos + Sz), Vbase, Ltbl, FnGtbl, Changed, [Form | Acc])
                end
            end
    end.

%% Run per-function layout + branch-widening fixpoint using split local/global label tables.
xa_be_a64_fn_layout_fixpoint(Forms, StartPos, Vbase, Gtbl, Sdefs) ->
    Lay = xa_be_a64_fn_layout_loop(Forms, StartPos, Vbase, nil, #{}, Gtbl, Sdefs),
    EndPos = al_nth(0, Lay),
    Ltbl = al_nth(1, Lay),
    FnGtbl = al_nth(2, Lay),
    Sdefs1 = al_nth(3, Lay),
    Span = (EndPos - StartPos),
    case (Span < 32768) of
        true -> [EndPos, Ltbl, FnGtbl, Sdefs1, Forms];
        false -> case ((Span < 1048576) andalso (not al_truthy(xa_be_a64_fn_has_oob_tbz_p(Forms, StartPos, Vbase, Ltbl, FnGtbl)))) of
            true -> [EndPos, Ltbl, FnGtbl, Sdefs1, Forms];
            false -> Wr = xa_be_a64_fn_widen_bcond_loop(Forms, StartPos, Vbase, Ltbl, FnGtbl, nil, nil),
            case al_truthy(al_car(Wr)) of
                true -> xa_be_a64_fn_layout_fixpoint(al_cdr(Wr), StartPos, Vbase, Gtbl, Sdefs);
                false -> [EndPos, Ltbl, FnGtbl, Sdefs1, Forms]
            end
        end
    end.

%% Encode a `B`/`BL` immediately when its target is already known, else emit a placeholder + `'b26` relocation.
xa_be_a64_fn_enc_rel_br(Base, Lbl, PcVaddr, Ltbl, Gtbl, Widx, Acc, Rels) ->
    IsNum = is_number(Lbl),
    Tbl = case al_truthy(IsNum) of
        true -> Ltbl;
        false -> Gtbl
    end,
    case (al_truthy(IsNum) orelse al_truthy(xa_sb_has_p(Lbl, Tbl))) of
        true ->
            W = xa_be_a64_branch_word(Base, Lbl, PcVaddr, Tbl),
            [[xa_pk_u32(W) | Acc] | Rels];
        false -> [[xa_pk_u32(0) | Acc] | [[b26, Widx, Lbl, Base] | Rels]]
    end.

%% Encode one laid-out function into packed 32-bit instruction words plus deferred `'b26`/`'adrp2` relocations.
xa_be_a64_fn_encode_loop(Forms, Pos, Vbase, Ltbl, Gtbl, Acc, Rels, Widx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Acc, Rels, Widx];
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            case Op of
                lbl -> xa_be_a64_fn_encode_loop(al_cdr(Forms), Pos, Vbase, Ltbl, Gtbl, Acc, Rels, Widx);
                AlCase_1 when AlCase_1 =:= align8; AlCase_1 =:= align16 -> Pad = xa_be_a64_align_pad(Pos, case (Op =:= align16) of
    true -> 16;
    false -> 8
end),
                Nw = al_div(Pad, 4),
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + Pad), Vbase, Ltbl, Gtbl, xa_be_a64_push_nop_words(Nw, Acc), Rels, al_wrap((Widx + Nw)));
                zeros -> Cnt = al_nth(1, Form),
                Nw_1 = case (Cnt > 0) of
                    true -> al_div(xa_be_a64_align_up(Cnt, 4), 4);
                    false -> 0
                end,
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + al_wrap((Nw_1 * 4))), Vbase, Ltbl, Gtbl, xa_be_a64_push_nop_words(Nw_1, Acc), Rels, al_wrap((Widx + Nw_1)));
                'adr-lbl' -> Albl = al_nth(2, Form),
                Arel = case is_number(Albl) of
                    true -> ['adrp2-off', Widx, (xa_be_a64_lookup_lbl(Albl, Ltbl, nil) - Vbase), al_nth(1, Form)];
                    false -> [adrp2, Widx, Albl, al_nth(1, Form)]
                end,
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Ltbl, Gtbl, [xa_pk_u32(0) | [xa_pk_u32(0) | Acc]], [Arel | Rels], al_wrap((Widx + 2)));
                'bcond-far' -> Cc = al_nth(1, Form),
                Lbl = al_nth(2, Form),
                C = xa_be_a64_cc_code(Cc),
                case (C >= 14) of
                    true -> Pr = xa_be_a64_fn_enc_rel_br(335544320, Lbl, (Vbase + Pos), Ltbl, Gtbl, Widx, Acc, Rels),
                    xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Ltbl, Gtbl, [xa_pk_u32(3573751839) | al_car(Pr)], al_cdr(Pr), al_wrap((Widx + 2)));
                    false -> Inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(Cc)),
                    W0 = xa_be_a64_u32((1409286144 bor (al_wrap((2 bsl 5)) bor Inv))),
                    Pr_1 = xa_be_a64_fn_enc_rel_br(335544320, Lbl, ((Vbase + Pos) + 4), Ltbl, Gtbl, al_wrap((Widx + 1)), [xa_pk_u32(W0) | Acc], Rels),
                    xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Ltbl, Gtbl, al_car(Pr_1), al_cdr(Pr_1), al_wrap((Widx + 2)))
                end;
                AlCase_2 when AlCase_2 =:= 'cbz-far'; AlCase_2 =:= 'cbnz-far' -> InvBase = case (Op =:= 'cbnz-far') of
                    true -> 3019898880;
                    false -> 3036676096
                end,
                R = xa_be_a64_chk_reg31(al_nth(1, Form), "cbz rt"),
                W0_1 = xa_be_a64_u32((InvBase bor (al_wrap((2 bsl 5)) bor R))),
                Pr_2 = xa_be_a64_fn_enc_rel_br(335544320, al_nth(2, Form), ((Vbase + Pos) + 4), Ltbl, Gtbl, al_wrap((Widx + 1)), [xa_pk_u32(W0_1) | Acc], Rels),
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Ltbl, Gtbl, al_car(Pr_2), al_cdr(Pr_2), al_wrap((Widx + 2)));
                AlCase_3 when AlCase_3 =:= 'tbz-far'; AlCase_3 =:= 'tbnz-far' -> InvBase_1 = case (Op =:= 'tbnz-far') of
                    true -> 905969664;
                    false -> 922746880
                end,
                B = xa_be_a64_chk_u(al_nth(2, Form), 63, "tbz bit"),
                B5 = (B bsr 5),
                B40 = (B band 31),
                R_1 = xa_be_a64_chk_reg31(al_nth(1, Form), "tbz rt"),
                W0_2 = xa_be_a64_u32((InvBase_1 bor (al_wrap((B5 bsl 31)) bor (al_wrap((B40 bsl 19)) bor (al_wrap((2 bsl 5)) bor R_1))))),
                Pr_3 = xa_be_a64_fn_enc_rel_br(335544320, al_nth(3, Form), ((Vbase + Pos) + 4), Ltbl, Gtbl, al_wrap((Widx + 1)), [xa_pk_u32(W0_2) | Acc], Rels),
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 8), Vbase, Ltbl, Gtbl, al_car(Pr_3), al_cdr(Pr_3), al_wrap((Widx + 2)));
                AlCase_4 when AlCase_4 =:= b; AlCase_4 =:= bl -> Base = case (Op =:= b) of
                    true -> 335544320;
                    false -> 2483027968
                end,
                Pr_4 = xa_be_a64_fn_enc_rel_br(Base, al_nth(1, Form), (Vbase + Pos), Ltbl, Gtbl, Widx, Acc, Rels),
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 4), Vbase, Ltbl, Gtbl, al_car(Pr_4), al_cdr(Pr_4), al_wrap((Widx + 1)));
                AlCase_5 when AlCase_5 =:= bcond; AlCase_5 =:= cbz; AlCase_5 =:= cbnz -> Lbl_1 = al_nth(2, Form),
                Tbl = case is_number(Lbl_1) of
                    true -> Ltbl;
                    false -> Gtbl
                end,
                W = xa_be_a64_inst_word(Form, (Vbase + Pos), Tbl),
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 4), Vbase, Ltbl, Gtbl, [xa_pk_u32(W) | Acc], Rels, al_wrap((Widx + 1)));
                AlCase_6 when AlCase_6 =:= tbz; AlCase_6 =:= tbnz -> Lbl_2 = al_nth(3, Form),
                Tbl_1 = case is_number(Lbl_2) of
                    true -> Ltbl;
                    false -> Gtbl
                end,
                W_1 = xa_be_a64_inst_word(Form, (Vbase + Pos), Tbl_1),
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 4), Vbase, Ltbl, Gtbl, [xa_pk_u32(W_1) | Acc], Rels, al_wrap((Widx + 1)));
                _ -> W_2 = xa_be_a64_inst_word(Form, (Vbase + Pos), nil),
                xa_be_a64_fn_encode_loop(al_cdr(Forms), (Pos + 4), Vbase, Ltbl, Gtbl, [xa_pk_u32(W_2) | Acc], Rels, al_wrap((Widx + 1)))
            end
    end.

%% Assemble one function's IR into a streaming chunk (external branch widening, fixpoint layout, and encoding).
xa_be_a64_stream_add_fn_ir(Forms, Vbase, Sst) ->
    Pos = al_nth(0, Sst),
    Gtbl = al_nth(1, Sst),
    Acc = al_nth(2, Sst),
    Rels = al_nth(3, Sst),
    Widx = al_nth(4, Sst),
    Sdefs = al_nth(5, Sst),
    FnStrLbls = xa_be_a64_fn_collect_str_lbls(Forms, #{}),
    Pforms = xa_be_a64_fn_widen_ext_br(Forms, FnStrLbls, nil),
    Lay = xa_be_a64_fn_layout_fixpoint(Pforms, Pos, Vbase, Gtbl, Sdefs),
    EndPos = al_nth(0, Lay),
    Ltbl = al_nth(1, Lay),
    Gtbl1 = al_nth(2, Lay),
    Sdefs1 = al_nth(3, Lay),
    Wforms = al_nth(4, Lay),
    Enc = xa_be_a64_fn_encode_loop(Wforms, Pos, Vbase, Ltbl, Gtbl1, Acc, Rels, Widx),
    [EndPos, Gtbl1, al_nth(0, Enc), al_nth(1, Enc), al_nth(2, Enc), Sdefs1].

%% Pad a streaming code chunk to 16-byte alignment with NOPs and pack its words into an `i64-vec`.
xa_be_a64_stream_finish_chunk(Sst) ->
    Cpos0 = al_nth(0, Sst),
    Acc0 = al_nth(2, Sst),
    Cpad = xa_be_a64_align_pad(Cpos0, 16),
    Nw = al_div(Cpad, 4),
    Cpos = (Cpos0 + Cpad),
    Acc1 = xa_be_a64_push_nop_words(Nw, Acc0),
    Pvec = al_vec(lists:reverse(Acc1)),
    Rels = lists:reverse(al_nth(3, Sst)),
    Sdefs = lists:reverse(al_nth(5, Sst)),
    [Cpos, Pvec, Rels, Sdefs].

%% Shift a chunk's relative string label offsets by its final virtual base address into the global symbol table.
xa_be_a64_shift_sdefs(Sdefs, Cvbase, Gtbl) ->
    case (Sdefs =:= nil orelse Sdefs =:= []) of
        true -> Gtbl;
        false ->
            Ent = al_car(Sdefs),
            Nm = al_car(Ent),
            Vaddr = (Cvbase + al_cdr(Ent)),
            case al_truthy(xa_sb_has_p(Nm, Gtbl)) of
                true -> error(("Duplicate AArch64 label: " ++ al_str(Nm)));
                false -> xa_be_a64_shift_sdefs(al_cdr(Sdefs), Cvbase, xa_sb_put(Nm, [Vaddr | true], Gtbl))
            end
    end.

%% Place all parallel-compiled packed code chunks contiguously starting at `code-off` and build the global symbol table.
xa_be_a64_shift_chunks_loop(Chunks, Pos, Vbase, Gtbl, RevPlaced) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> [Pos, Gtbl, lists:reverse(RevPlaced)];
        false ->
            Ch = al_car(Chunks),
            Cpos = al_nth(0, Ch),
            Pvec = al_nth(1, Ch),
            Rels = al_nth(2, Ch),
            Sdefs = al_nth(3, Ch),
            Cvbase = (Vbase + Pos),
            Gtbl1 = xa_be_a64_shift_sdefs(Sdefs, Cvbase, Gtbl),
            xa_be_a64_shift_chunks_loop(al_cdr(Chunks), (Pos + Cpos), Vbase, Gtbl1, [[Pvec, Rels, Cvbase] | RevPlaced])
    end.

%% Resolve a chunk's `'b26`, `'adrp2`, and `'adrp2-off` relocations into `(word-idx, patched-u32)` pairs.
xa_be_a64_resolve_rels_loop(Rels, Cvbase, Tbl3, Racc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> al_vec(lists:reverse(Racc));
        false ->
            Rel = al_car(Rels),
            Kind = al_nth(0, Rel),
            Widx = al_nth(1, Rel),
            Lbl = al_nth(2, Rel),
            Extra = al_nth(3, Rel),
            Pc = (Cvbase + al_wrap((Widx * 4))),
            case (Kind =:= b26) of
                true -> Tgt = xa_be_a64_lookup_lbl(Lbl, Tbl3, true),
                W = xa_be_a64_branch_delta_word(Extra, (Tgt - Pc), Lbl),
                xa_be_a64_resolve_rels_loop(al_cdr(Rels), Cvbase, Tbl3, [xa_pk_u32(W) | [Widx | Racc]]);
                false -> case (Kind =:= 'adrp2-off') of
                    true -> Ws = xa_be_a64_adrp_words_addr(Extra, (Cvbase + Lbl), Pc),
                    xa_be_a64_resolve_rels_loop(al_cdr(Rels), Cvbase, Tbl3, [xa_pk_u32(al_cdr(Ws)) | [al_wrap((Widx + 1)) | [xa_pk_u32(al_car(Ws)) | [Widx | Racc]]]]);
                    false -> Ws_1 = xa_be_a64_adrp_words(Extra, Lbl, Pc, Tbl3),
                    xa_be_a64_resolve_rels_loop(al_cdr(Rels), Cvbase, Tbl3, [xa_pk_u32(al_cdr(Ws_1)) | [al_wrap((Widx + 1)) | [xa_pk_u32(al_car(Ws_1)) | [Widx | Racc]]]])
                end
            end
    end.

%% Attach each placed code chunk's resolved relocation patch vector for streaming ELF emission.
xa_be_a64_push_resolved_chunks(Placed, Tbl3, Acc) ->
    case (Placed =:= nil orelse Placed =:= []) of
        true -> Acc;
        false ->
            Pl = al_car(Placed),
            Pvec = al_nth(0, Pl),
            Rels = al_nth(1, Pl),
            Cvbase = al_nth(2, Pl),
            Acc1 = case (al_len(Pvec) =:= 0) of
                true -> Acc;
                false -> [al_vec([Pvec, xa_be_a64_resolve_rels_loop(Rels, Cvbase, Tbl3, nil)]) | Acc]
            end,
            xa_be_a64_push_resolved_chunks(al_cdr(Placed), Tbl3, Acc1)
    end.

%% Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a 2-segment static ELF64 image.
xa_be_a64_par_merge_packed(CodeChunks, DataForms, BssSize) ->
    Vbase = 4194304,
    CodeOff = 176,
    Sh = xa_be_a64_shift_chunks_loop(CodeChunks, CodeOff, Vbase, #{}, nil),
    CodeEnd = al_nth(0, Sh),
    Tbl1 = al_nth(1, Sh),
    Placed = al_nth(2, Sh),
    DataOff = xa_be_a64_align_up(CodeEnd, 65536),
    DataVaddr = (Vbase + DataOff),
    Dlay = xa_be_a64_layout_loop(DataForms, 0, DataVaddr, nil, Tbl1),
    DataSz = al_car(Dlay),
    Tbl2 = al_cdr(Dlay),
    BssPad = xa_be_a64_align_pad(DataSz, 8),
    BssVaddr = ((DataVaddr + DataSz) + BssPad),
    Tbl3 = xa_sb_put("xa_bss_base", [BssVaddr], Tbl2),
    Entry = xa_be_a64_lookup_lbl("_start", Tbl3, true),
    Dmemsz = ((DataSz + BssPad) + BssSize),
    R0 = xa_be_a64_push_ehdr(Entry, 2, nil),
    R1 = xa_be_a64_push_phdr(5, 0, Vbase, CodeEnd, CodeEnd, 65536, R0),
    R2 = xa_be_a64_push_phdr(6, DataOff, DataVaddr, DataSz, Dmemsz, 65536, R1),
    R3 = xa_be_a64_push_resolved_chunks(Placed, Tbl3, R2),
    Gap = (DataOff - CodeEnd),
    R4 = xa_push_zeros_raw(Gap, R3),
    R5 = xa_be_a64_encode_loop(DataForms, 0, DataVaddr, Tbl3, R4),
    TotBytes = (DataOff + DataSz),
    [TotBytes | lists:reverse(R5)].

%% Single-segment compatibility wrapper (for origin/arm64-style form lists)
%% Translate legacy/origin-style AArch64 mnemonic aliases (`label`, `adr`, `ldr`, `add`, etc.) to internal IR forms.
xa_be_a64_norm_raw_form(F) ->
    Op = al_car(F),
    case Op of
        label -> [lbl, al_nth(1, F)];
        adr -> ['adr-lbl', al_nth(1, F), al_nth(2, F)];
        'adr-far' -> ['adr-lbl', al_nth(1, F), al_nth(2, F)];
        'u64-address' -> ['u64-lbl', al_nth(1, F), al_nth(2, F)];
        cmp -> ['cmp-r', al_nth(1, F), al_nth(2, F)];
        add -> ['add-r', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        adds -> ['adds-r', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        sub -> ['sub-r', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        'and' -> ['and-r', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        orr -> ['orr-r', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        eor -> ['eor-r', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        ldr -> ['ldr-x', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        str -> ['str-x', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        ldrb -> ['ldr-b', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        strb -> ['str-b', al_nth(1, F), al_nth(2, F), al_nth(3, F)];
        movz -> [movz, al_nth(1, F), al_nth(2, F), 0];
        movk -> [movk, al_nth(1, F), al_nth(2, F), al_div(al_nth(3, F), 16)];
        _ -> F
    end.

%% Normalize a list of legacy raw AArch64 assembly forms.
xa_be_a64_norm_raw_forms(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_a64_norm_raw_forms(al_cdr(Fs), [xa_be_a64_norm_raw_form(al_car(Fs)) | Acc])
    end.

%% Emit a minimal single-segment (RX) Linux AArch64 ELF64 binary from raw assembly forms (compatibility/tests).
xa_be_a64_emit_raw_elf(Forms) ->
    Vbase = 4194304,
    CodeOff = 120,
    Nfs = xa_be_a64_norm_raw_forms(Forms, nil),
    Cinfo = xa_be_a64_layout_code_fixpoint(Nfs, CodeOff, Vbase),
    Sz = al_nth(0, Cinfo),
    Lbls = al_nth(1, Cinfo),
    Wforms = al_nth(2, Cinfo),
    Entry = xa_be_a64_lookup_lbl("_start", Lbls, true),
    _Th1 = nil,
    _Th2 = xa_be_a64_push_ehdr(Entry, 1, _Th1),
    _Th3 = xa_be_a64_push_phdr(5, 0, Vbase, Sz, Sz, 65536, _Th2),
    _Th4 = xa_be_a64_encode_loop(Wforms, CodeOff, Vbase, Lbls, _Th3),
    _Th5 = lists:reverse(_Th4),
    [Sz | _Th5].

%% Return the 38 caller-saved AArch64 registers (x0..x15, d0..d7, d16..d29) clobbered across calls.
xa_be_a64_c_clobbers() ->
    ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "d16", "d17", "d18", "d19", "d20", "d21", "d22", "d23", "d24", "d25", "d26", "d27", "d28", "d29"].

%% Identify runtime functions using the variadic `(x0=argc, x1=argv_ptr)` ABI rather than fixed arg regs.
xa_be_a64_rt_variadic_p(RtName) ->
    ((RtName =:= "rt_b_vec") orelse (RtName =:= "rt_b_list") orelse (RtName =:= "rt_b_append") orelse (RtName =:= "rt_b_string_append") orelse (RtName =:= "rt_b_print") orelse (RtName =:= "rt_b_print_err") orelse (RtName =:= "rt_b_funcall") orelse (RtName =:= "rt_b_apply") orelse (RtName =:= "rt_b_error") orelse (RtName =:= "rt_b_add") orelse (RtName =:= "rt_b_sub") orelse (RtName =:= "rt_b_mul") orelse (RtName =:= "rt_b_fx_sub_v") orelse (RtName =:= "rt_b_xa_jit_sandbox") orelse (RtName =:= "rt_b_xa_jit_sandbox_stats") orelse (RtName =:= "rt_b_xa_jit_sandbox_isolated")).

%% Whitelist runtime helpers proven not to allocate or trigger GC so call.rt sites need no safepoint.
xa_be_a64_rt_nogc_p(RtName) ->
    ((RtName =:= "rt_b_fx_add") orelse (RtName =:= "rt_b_fx_sub") orelse (RtName =:= "rt_b_fx_mul") orelse (RtName =:= "rt_b_fx_div") orelse (RtName =:= "rt_b_fx_mod") orelse (RtName =:= "rt_b_fx_lt") orelse (RtName =:= "rt_b_fx_gt") orelse (RtName =:= "rt_b_fx_le") orelse (RtName =:= "rt_b_fx_ge") orelse (RtName =:= "rt_b_fx_eq") orelse (RtName =:= "rt_b_fxand") orelse (RtName =:= "rt_b_fxor") orelse (RtName =:= "rt_b_fxxor") orelse (RtName =:= "rt_b_fxshl") orelse (RtName =:= "rt_b_fxshr") orelse (RtName =:= "rt_b_fx_sub_v") orelse (RtName =:= "rt_b_null") orelse (RtName =:= "rt_b_not") orelse (RtName =:= "rt_b_pairp") orelse (RtName =:= "rt_b_symbolp") orelse (RtName =:= "rt_b_stringp") orelse (RtName =:= "rt_b_numberp") orelse (RtName =:= "rt_b_functionp") orelse (RtName =:= "rt_b_vecp") orelse (RtName =:= "rt_b_mapp") orelse (RtName =:= "rt_b_pidp") orelse (RtName =:= "rt_b_slicep") orelse (RtName =:= "rt_b_futurep") orelse (RtName =:= "rt_b_f64p") orelse (RtName =:= "rt_b_f64_vecp") orelse (RtName =:= "rt_b_i64_vecp") orelse (RtName =:= "rt_b_f32_vecp") orelse (RtName =:= "rt_b_i32_vecp") orelse (RtName =:= "rt_b_u8_vecp") orelse (RtName =:= "rt_b_eq") orelse (RtName =:= "rt_b_equal") orelse (RtName =:= "rt_equal_bool") orelse (RtName =:= "rt_cmp") orelse (RtName =:= "rt_cmp_i") orelse (RtName =:= "rt_b_len") orelse (RtName =:= "rt_b_length") orelse (RtName =:= "rt_b_vec_len") orelse (RtName =:= "rt_b_string_length") orelse (RtName =:= "rt_b_slice_len") orelse (RtName =:= "rt_b_map_len") orelse (RtName =:= "rt_b_f64_vec_len") orelse (RtName =:= "rt_b_i64_vec_len") orelse (RtName =:= "rt_b_f32_vec_len") orelse (RtName =:= "rt_b_i32_vec_len") orelse (RtName =:= "rt_b_u8_vec_len") orelse (RtName =:= "rt_b_char_code") orelse (RtName =:= "rt_b_char_code_at") orelse (RtName =:= "rt_b_string_eq_at") orelse (RtName =:= "rt_b_string_find") orelse (RtName =:= "rt_b_f64_lt") orelse (RtName =:= "rt_b_f64_gt") orelse (RtName =:= "rt_b_f64_eq") orelse (RtName =:= "rt_b_i32_vec_ref") orelse (RtName =:= "rt_b_u8_vec_ref") orelse (RtName =:= "rt_b_u8_vec_find") orelse (RtName =:= "rt_b_u8_vec_sum") orelse (RtName =:= "rt_b_slice_ref") orelse (RtName =:= "rt_b_slice_eq") orelse (RtName =:= "rt_slice_chk") orelse (RtName =:= "rt_map_get_str_range") orelse (RtName =:= "rt_str_range_eq") orelse (RtName =:= "rt_b_map_has") orelse (RtName =:= "rt_b_map_get") orelse (RtName =:= "rt_b_map_get_raw") orelse (RtName =:= "rt_b_map_has_raw") orelse (RtName =:= "rt_b_map_get_sym_raw") orelse (RtName =:= "rt_b_map_has_sym_raw") orelse (RtName =:= "rt_b_bytes_byte") orelse (RtName =:= "rt_b_bytes_u32_at") orelse (RtName =:= "rt_b_bytes_find_byte") orelse (RtName =:= "rt_b_bytes_skip_ws") orelse (RtName =:= "rt_b_unix_close") orelse (RtName =:= "rt_rem_slot") orelse (RtName =:= "rt_arena_enter") orelse (RtName =:= "rt_arena_exit_mv") orelse (RtName =:= "rt_arena_unwind_to") orelse (RtName =:= "rt_arena_unwind_to_depth") orelse (RtName =:= "rt_f64_unbox") orelse (RtName =:= "rt_val_to_i64") orelse (RtName =:= "rt_b_recv_stash_take") orelse (RtName =:= "rt_b_recv_stash_put") orelse (RtName =:= "rt_b_recv_deadline") orelse (RtName =:= "rt_b_lt") orelse (RtName =:= "rt_b_gt") orelse (RtName =:= "rt_b_le") orelse (RtName =:= "rt_b_ge") orelse (RtName =:= "rt_b_num_eq") orelse (RtName =:= "rt_b_nth") orelse (RtName =:= "rt_f64_both") orelse (RtName =:= "rt_big_cmp_abs") orelse (RtName =:= "rt_el_core") orelse (RtName =:= "rt_ryu_ent_mv") orelse (RtName =:= "rt_ryu_format")).

%% Lookup table for 0- and 1-argument fixed-arity AArch64 runtime helpers (delegates >=2 to -2).
xa_be_a64_rt_fixed_arity_1(RtName) ->
    case ((RtName =:= "rt_b_make_map") orelse (RtName =:= "rt_b_read_line") orelse (RtName =:= "rt_b_cli_args") orelse (RtName =:= "rt_b_sys_argv") orelse (RtName =:= "rt_b_sys_time_ns") orelse (RtName =:= "rt_b_sys_getcwd") orelse (RtName =:= "rt_b_self") orelse (RtName =:= "rt_b_recv") orelse (RtName =:= "rt_b_recv_stash_take") orelse (RtName =:= "rt_arena_enter") orelse (RtName =:= "rt_arena_exit_mv")) of
        true -> 0;
        false -> case ((RtName =:= "rt_b_car") orelse (RtName =:= "rt_b_cdr") orelse (RtName =:= "rt_b_cadr") orelse (RtName =:= "rt_b_cddr") orelse (RtName =:= "rt_b_caar") orelse (RtName =:= "rt_b_cdar") orelse (RtName =:= "rt_b_null") orelse (RtName =:= "rt_b_not") orelse (RtName =:= "rt_b_pairp") orelse (RtName =:= "rt_b_symbolp") orelse (RtName =:= "rt_b_stringp") orelse (RtName =:= "rt_b_numberp") orelse (RtName =:= "rt_b_functionp") orelse (RtName =:= "rt_b_vecp") orelse (RtName =:= "rt_b_mapp") orelse (RtName =:= "rt_b_pidp") orelse (RtName =:= "rt_b_slicep") orelse (RtName =:= "rt_b_futurep") orelse (RtName =:= "rt_b_f64p") orelse (RtName =:= "rt_b_f64_vecp") orelse (RtName =:= "rt_b_i64_vecp") orelse (RtName =:= "rt_b_f32_vecp") orelse (RtName =:= "rt_b_i32_vecp") orelse (RtName =:= "rt_b_u8_vecp") orelse (RtName =:= "rt_b_len") orelse (RtName =:= "rt_b_length") orelse (RtName =:= "rt_b_vec_len") orelse (RtName =:= "rt_b_string_length") orelse (RtName =:= "rt_b_slice_len") orelse (RtName =:= "rt_b_map_len") orelse (RtName =:= "rt_b_map_keys") orelse (RtName =:= "rt_b_map_from_pairs") orelse (RtName =:= "rt_b_reverse") orelse (RtName =:= "rt_b_str") orelse (RtName =:= "rt_b_sym") orelse (RtName =:= "rt_b_int") orelse (RtName =:= "rt_b_char_code") orelse (RtName =:= "rt_b_string_downcase") orelse (RtName =:= "rt_b_string_to_symbol") orelse (RtName =:= "rt_b_symbol_to_string") orelse (RtName =:= "rt_b_string_to_number") orelse (RtName =:= "rt_b_number_to_string") orelse (RtName =:= "rt_b_f64") orelse (RtName =:= "rt_b_f64_to_int") orelse (RtName =:= "rt_b_f64_to_str") orelse (RtName =:= "rt_f64_to_str_raw") orelse (RtName =:= "rt_b_f64_sqrt") orelse (RtName =:= "rt_b_format_sexp") orelse (RtName =:= "rt_b_format_program") orelse (RtName =:= "rt_b_parse_lisp") orelse (RtName =:= "rt_b_sha256") orelse (RtName =:= "rt_b_read_file") orelse (RtName =:= "rt_b_mmap_file") orelse (RtName =:= "rt_b_sys_stat") orelse (RtName =:= "rt_b_sys_lstat") orelse (RtName =:= "rt_b_sys_readlink") orelse (RtName =:= "rt_b_sys_mkdir") orelse (RtName =:= "rt_b_sys_unlink") orelse (RtName =:= "rt_b_sys_readdir") orelse (RtName =:= "rt_b_xa_try") orelse (RtName =:= "rt_b_force") orelse (RtName =:= "rt_b_future") orelse (RtName =:= "rt_b_par_run") orelse (RtName =:= "rt_b_monitor") orelse (RtName =:= "rt_b_recv_timeout") orelse (RtName =:= "rt_b_recv_deadline") orelse (RtName =:= "rt_b_recv_mbox_raw") orelse (RtName =:= "rt_b_recv_stash_put") orelse (RtName =:= "rt_b_unix_listen") orelse (RtName =:= "rt_b_unix_accept") orelse (RtName =:= "rt_b_unix_connect") orelse (RtName =:= "rt_b_unix_read_line") orelse (RtName =:= "rt_b_unix_close") orelse (RtName =:= "rt_b_bytes_byte") orelse (RtName =:= "rt_b_bytes_u32") orelse (RtName =:= "rt_b_bytes_u64") orelse (RtName =:= "rt_b_bytes_concat") orelse (RtName =:= "rt_b_slice_to_string") orelse (RtName =:= "rt_b_slice_to_symbol") orelse (RtName =:= "rt_b_f64_vec_from_list") orelse (RtName =:= "rt_b_f64_vec_len") orelse (RtName =:= "rt_b_f64_vec_sum") orelse (RtName =:= "rt_b_i64_vec_from_list") orelse (RtName =:= "rt_b_i64_vec_len") orelse (RtName =:= "rt_b_i64_vec_sum") orelse (RtName =:= "rt_b_f32_vec_from_list") orelse (RtName =:= "rt_b_f32_vec_len") orelse (RtName =:= "rt_b_f32_vec_sum") orelse (RtName =:= "rt_b_i32_vec_from_list") orelse (RtName =:= "rt_b_i32_vec_len") orelse (RtName =:= "rt_b_i32_vec_sum") orelse (RtName =:= "rt_b_u8_vec_from_list") orelse (RtName =:= "rt_b_u8_vec_len") orelse (RtName =:= "rt_b_u8_vec_sum") orelse (RtName =:= "rt_alloc") orelse (RtName =:= "rt_neg") orelse (RtName =:= "rt_arena_exit") orelse (RtName =:= "rt_f64_unbox") orelse (RtName =:= "rt_f64_box") orelse (RtName =:= "rt_f64_box_slow") orelse (RtName =:= "rt_val_to_i64") orelse (RtName =:= "rt_i64_to_val") orelse (RtName =:= "rt_u64_to_val") orelse (RtName =:= "rt_fbip_reverse") orelse (RtName =:= "rt_sb_longjmp") orelse (RtName =:= "rt_unwind_return")) of
            true -> 1;
            false -> xa_be_a64_rt_fixed_arity_2(RtName)
        end
    end.

%% Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity AArch64 runtime helpers, or -1 if unknown.
xa_be_a64_rt_fixed_arity_2(RtName) ->
    case ((RtName =:= "rt_b_cons") orelse (RtName =:= "rt_b_eq") orelse (RtName =:= "rt_b_equal") orelse (RtName =:= "rt_b_at") orelse (RtName =:= "rt_b_nth") orelse (RtName =:= "rt_b_elt") orelse (RtName =:= "rt_b_assoc") orelse (RtName =:= "rt_b_member") orelse (RtName =:= "rt_b_vec_ref") orelse (RtName =:= "rt_b_map_get") orelse (RtName =:= "rt_b_map_has") orelse (RtName =:= "rt_b_map_del") orelse (RtName =:= "rt_b_map_get_raw") orelse (RtName =:= "rt_b_map_has_raw") orelse (RtName =:= "rt_b_map_get_sym_raw") orelse (RtName =:= "rt_b_map_has_sym_raw") orelse (RtName =:= "rt_b_map_merge") orelse (RtName =:= "rt_b_char_code_at") orelse (RtName =:= "rt_b_string_ref") orelse (RtName =:= "rt_b_string_join") orelse (RtName =:= "rt_b_write_file") orelse (RtName =:= "rt_b_append_file") orelse (RtName =:= "rt_b_write_elf_raw") orelse (RtName =:= "rt_b_make_pid") orelse (RtName =:= "rt_b_spawn") orelse (RtName =:= "rt_b_send") orelse (RtName =:= "rt_b_node_listen") orelse (RtName =:= "rt_b_pmap") orelse (RtName =:= "rt_b_pmap_vec") orelse (RtName =:= "rt_b_sys_rename") orelse (RtName =:= "rt_b_sys_exec") orelse (RtName =:= "rt_b_unix_write") orelse (RtName =:= "rt_b_slice_ref") orelse (RtName =:= "rt_b_slice_eq") orelse (RtName =:= "rt_b_hmac_sha256") orelse (RtName =:= "rt_b_bytes_u32_at") orelse (RtName =:= "rt_b_bytes_u64_at") orelse (RtName =:= "rt_b_bytes_i64_at") orelse (RtName =:= "rt_b_bytes_skip_ws") orelse (RtName =:= "rt_b_bytes_scan_atom") orelse (RtName =:= "rt_b_fx_add") orelse (RtName =:= "rt_b_fx_sub") orelse (RtName =:= "rt_b_fx_mul") orelse (RtName =:= "rt_b_fx_div") orelse (RtName =:= "rt_b_fx_mod") orelse (RtName =:= "rt_b_fx_lt") orelse (RtName =:= "rt_b_fx_gt") orelse (RtName =:= "rt_b_fx_le") orelse (RtName =:= "rt_b_fx_ge") orelse (RtName =:= "rt_b_fx_eq") orelse (RtName =:= "rt_b_fxand") orelse (RtName =:= "rt_b_fxor") orelse (RtName =:= "rt_b_fxxor") orelse (RtName =:= "rt_b_fxshl") orelse (RtName =:= "rt_b_fxshr") orelse (RtName =:= "rt_b_lt") orelse (RtName =:= "rt_b_gt") orelse (RtName =:= "rt_b_le") orelse (RtName =:= "rt_b_ge") orelse (RtName =:= "rt_b_num_eq") orelse (RtName =:= "rt_b_f64_add") orelse (RtName =:= "rt_b_f64_sub") orelse (RtName =:= "rt_b_f64_mul") orelse (RtName =:= "rt_b_f64_div") orelse (RtName =:= "rt_b_f64_lt") orelse (RtName =:= "rt_b_f64_gt") orelse (RtName =:= "rt_b_f64_eq") orelse (RtName =:= "rt_b_f64_vec_ref") orelse (RtName =:= "rt_b_f64_vec_dot") orelse (RtName =:= "rt_b_f64_vec_add") orelse (RtName =:= "rt_b_f64_vec_mul") orelse (RtName =:= "rt_b_f64_vec_scale") orelse (RtName =:= "rt_b_i64_vec_make") orelse (RtName =:= "rt_b_i64_vec_ref") orelse (RtName =:= "rt_b_f32_vec_make") orelse (RtName =:= "rt_b_f32_vec_ref") orelse (RtName =:= "rt_b_f32_vec_dot") orelse (RtName =:= "rt_b_f32_vec_add") orelse (RtName =:= "rt_b_f32_vec_scale") orelse (RtName =:= "rt_b_i32_vec_make") orelse (RtName =:= "rt_b_i32_vec_ref") orelse (RtName =:= "rt_b_i32_vec_add") orelse (RtName =:= "rt_b_i32_vec_dot") orelse (RtName =:= "rt_b_u8_vec_make") orelse (RtName =:= "rt_b_u8_vec_ref") orelse (RtName =:= "rt_vref_f64s") orelse (RtName =:= "rt_vref_i64s") orelse (RtName =:= "rt_cstr_to_num") orelse (RtName =:= "rt_call_clo_vec") orelse (RtName =:= "rt_add2") orelse (RtName =:= "rt_sub2") orelse (RtName =:= "rt_mul2") orelse (RtName =:= "rt_div2") orelse (RtName =:= "rt_mod2") orelse (RtName =:= "rt_cmp") orelse (RtName =:= "rt_cmp_i") orelse (RtName =:= "rt_equal_bool") orelse (RtName =:= "rt_str_append2") orelse (RtName =:= "rt_rem_slot") orelse (RtName =:= "rt_arena_unwind_to") orelse (RtName =:= "rt_arena_unwind_to_depth")) of
        true -> 2;
        false -> case ((RtName =:= "rt_b_vec_set") orelse (RtName =:= "rt_b_map_put") orelse (RtName =:= "rt_b_put") orelse (RtName =:= "rt_b_substring") orelse (RtName =:= "rt_b_string_eq_at") orelse (RtName =:= "rt_b_string_find") orelse (RtName =:= "rt_b_slice") orelse (RtName =:= "rt_b_node_connect") orelse (RtName =:= "rt_b_xa_jit_call") orelse (RtName =:= "rt_b_bytes_patch_u32") orelse (RtName =:= "rt_b_bytes_write_file") orelse (RtName =:= "rt_b_bytes_find_byte") orelse (RtName =:= "rt_b_unix_read_line_bounded") orelse (RtName =:= "rt_b_unix_write_bounded") orelse (RtName =:= "rt_b_f64_vec_axpy") orelse (RtName =:= "rt_b_f64_vec_set") orelse (RtName =:= "rt_b_i64_vec_set") orelse (RtName =:= "rt_b_f32_vec_set") orelse (RtName =:= "rt_b_i32_vec_set") orelse (RtName =:= "rt_b_u8_vec_set") orelse (RtName =:= "rt_b_u8_vec_find") orelse (RtName =:= "rt_call_clo") orelse (RtName =:= "rt_fbip_vec_set") orelse (RtName =:= "rt_fbip_map_put") orelse (RtName =:= "rt_slice_chk") orelse (RtName =:= "rt_str_range_to_str") orelse (RtName =:= "rt_str_range_to_sym") orelse (RtName =:= "rt_ryu_format")) of
            true -> 3;
            false -> case ((RtName =:= "rt_b_pfold") orelse (RtName =:= "rt_alloc_clo") orelse (RtName =:= "rt_map_get_str_range") orelse (RtName =:= "rt_str_range_eq") orelse (RtName =:= "rt_clone_thread")) of
                true -> 4;
                false -> case (RtName =:= "rt_jit_invoke_tramp") of
                    true -> 7;
                    false -> -1
                end
            end
        end
    end.

%% Build the AArch64 runtime ABI descriptor `(name arity variadic-p gc-p clobbers kind)`.
xa_be_a64_rt_abi(RtName) ->
    VarP = xa_be_a64_rt_variadic_p(RtName),
    Arity = case al_truthy(VarP) of
        true -> -1;
        false -> xa_be_a64_rt_fixed_arity_1(RtName)
    end,
    GcP = (not al_truthy(xa_be_a64_rt_nogc_p(RtName))),
    Clobs = xa_be_a64_c_clobbers(),
    Kind = case al_truthy(VarP) of
        true -> variadic;
        false -> fixed
    end,
    [RtName, Arity, VarP, GcP, Clobs, Kind].

%% Map an AArch64 GPR name (`"x0"`..`"x30"`, `"sp"`) to register number 0..31, or -1.
xa_be_a64_gpr_id(Rname) ->
    case (Rname =:= "x0") of
        true -> 0;
        false -> case (Rname =:= "x1") of
            true -> 1;
            false -> case (Rname =:= "x2") of
                true -> 2;
                false -> case (Rname =:= "x3") of
                    true -> 3;
                    false -> case (Rname =:= "x4") of
                        true -> 4;
                        false -> case (Rname =:= "x5") of
                            true -> 5;
                            false -> case (Rname =:= "x6") of
                                true -> 6;
                                false -> case (Rname =:= "x7") of
                                    true -> 7;
                                    false -> case (Rname =:= "x8") of
                                        true -> 8;
                                        false -> case (Rname =:= "x9") of
                                            true -> 9;
                                            false -> case (Rname =:= "x10") of
                                                true -> 10;
                                                false -> case (Rname =:= "x11") of
                                                    true -> 11;
                                                    false -> case (Rname =:= "x12") of
                                                        true -> 12;
                                                        false -> case (Rname =:= "x13") of
                                                            true -> 13;
                                                            false -> case (Rname =:= "x14") of
                                                                true -> 14;
                                                                false -> case (Rname =:= "x15") of
                                                                    true -> 15;
                                                                    false -> case (Rname =:= "x16") of
                                                                        true -> 16;
                                                                        false -> case (Rname =:= "x17") of
                                                                            true -> 17;
                                                                            false -> case (Rname =:= "x18") of
                                                                                true -> 18;
                                                                                false -> case (Rname =:= "x19") of
                                                                                    true -> 19;
                                                                                    false -> case (Rname =:= "x20") of
                                                                                        true -> 20;
                                                                                        false -> case (Rname =:= "x21") of
                                                                                            true -> 21;
                                                                                            false -> case (Rname =:= "x22") of
                                                                                                true -> 22;
                                                                                                false -> case (Rname =:= "x23") of
                                                                                                    true -> 23;
                                                                                                    false -> case (Rname =:= "x24") of
                                                                                                        true -> 24;
                                                                                                        false -> case (Rname =:= "x25") of
                                                                                                            true -> 25;
                                                                                                            false -> case (Rname =:= "x26") of
                                                                                                                true -> 26;
                                                                                                                false -> case (Rname =:= "x27") of
                                                                                                                    true -> 27;
                                                                                                                    false -> case (Rname =:= "x28") of
                                                                                                                        true -> 28;
                                                                                                                        false -> case (Rname =:= "x29") of
                                                                                                                            true -> 29;
                                                                                                                            false -> case (Rname =:= "x30") of
                                                                                                                                true -> 30;
                                                                                                                                false -> case (Rname =:= "sp") of
                                                                                                                                    true -> 31;
                                                                                                                                    false -> -1
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Map an AArch64 FP/SIMD register name (`"d0"`..`"d31"`) to register number 0..31, or -1.
xa_be_a64_fpr_id(Rname) ->
    case (Rname =:= "d0") of
        true -> 0;
        false -> case (Rname =:= "d1") of
            true -> 1;
            false -> case (Rname =:= "d2") of
                true -> 2;
                false -> case (Rname =:= "d3") of
                    true -> 3;
                    false -> case (Rname =:= "d4") of
                        true -> 4;
                        false -> case (Rname =:= "d5") of
                            true -> 5;
                            false -> case (Rname =:= "d6") of
                                true -> 6;
                                false -> case (Rname =:= "d7") of
                                    true -> 7;
                                    false -> case (Rname =:= "d8") of
                                        true -> 8;
                                        false -> case (Rname =:= "d9") of
                                            true -> 9;
                                            false -> case (Rname =:= "d10") of
                                                true -> 10;
                                                false -> case (Rname =:= "d11") of
                                                    true -> 11;
                                                    false -> case (Rname =:= "d12") of
                                                        true -> 12;
                                                        false -> case (Rname =:= "d13") of
                                                            true -> 13;
                                                            false -> case (Rname =:= "d14") of
                                                                true -> 14;
                                                                false -> case (Rname =:= "d15") of
                                                                    true -> 15;
                                                                    false -> case (Rname =:= "d16") of
                                                                        true -> 16;
                                                                        false -> case (Rname =:= "d17") of
                                                                            true -> 17;
                                                                            false -> case (Rname =:= "d18") of
                                                                                true -> 18;
                                                                                false -> case (Rname =:= "d19") of
                                                                                    true -> 19;
                                                                                    false -> case (Rname =:= "d20") of
                                                                                        true -> 20;
                                                                                        false -> case (Rname =:= "d21") of
                                                                                            true -> 21;
                                                                                            false -> case (Rname =:= "d22") of
                                                                                                true -> 22;
                                                                                                false -> case (Rname =:= "d23") of
                                                                                                    true -> 23;
                                                                                                    false -> case (Rname =:= "d24") of
                                                                                                        true -> 24;
                                                                                                        false -> case (Rname =:= "d25") of
                                                                                                            true -> 25;
                                                                                                            false -> case (Rname =:= "d26") of
                                                                                                                true -> 26;
                                                                                                                false -> case (Rname =:= "d27") of
                                                                                                                    true -> 27;
                                                                                                                    false -> case (Rname =:= "d28") of
                                                                                                                        true -> 28;
                                                                                                                        false -> case (Rname =:= "d29") of
                                                                                                                            true -> 29;
                                                                                                                            false -> case (Rname =:= "d30") of
                                                                                                                                true -> 30;
                                                                                                                                false -> case (Rname =:= "d31") of
                                                                                                                                    true -> 31;
                                                                                                                                    false -> -1
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Frame descriptor:
%% (list 'a64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
%%       stage-start saved-roots saved-raw-offs saved-rawsave-offs saved-fpsave-offs
%%       raw-off-map tmp0-off tmp1-off tmp2-off tmp3-off total-below vrep-m has-simd live-m
%%       prof-fid prof-off alloca-base alloca-map)
%% Frame accessor: whether the prologue writes a GC-scanned slot count at `[x29 - 8]`.
xa_be_a64_fr_counted_p(Fr) ->
    al_nth(1, Fr).

%% Frame accessor: whether the leaf function omits `stp x29, x30` and stack frame allocation.
xa_be_a64_fr_frameless_p(Fr) ->
    al_nth(2, Fr).

%% Frame accessor: number of RA-allocated GC spill slots plus saved callee-root slots.
xa_be_a64_fr_n_gc_ra(Fr) ->
    al_nth(3, Fr).

%% Frame accessor: peak GC-rooted staging slots needed for variadic/closure calls, closures, or arena exits.
xa_be_a64_fr_max_stage(Fr) ->
    al_nth(4, Fr).

%% Frame accessor: total GC-scanned slots below `[x29 - 8]`, padded so `(1 + n-tot)` is even for 16B alignment.
xa_be_a64_fr_n_tot(Fr) ->
    al_nth(5, Fr).

%% Frame accessor: starting GC-slot index of the reusable call/closure staging area.
xa_be_a64_fr_stage_start(Fr) ->
    al_nth(6, Fr).

%% Frame accessor: callee-saved GC-root GPR names (`x19..x22`) preserved by this function.
xa_be_a64_fr_saved_roots(Fr) ->
    al_nth(7, Fr).

%% Frame accessor: `(reg . fp-off)` save offsets for callee-saved root GPRs in uncounted frames.
xa_be_a64_fr_saved_raw_offs(Fr) ->
    al_nth(8, Fr).

%% Frame accessor: `(reg . fp-off)` save offsets for raw callee-saved GPRs (`x23..x25`).
xa_be_a64_fr_saved_rawsave(Fr) ->
    al_nth(9, Fr).

%% Frame accessor: `(reg . fp-off)` save offsets for callee-saved FP registers (`d8..d15`).
xa_be_a64_fr_saved_fpsave(Fr) ->
    al_nth(10, Fr).

%% Frame accessor: map from RA raw/SIMD spill slot index to negative `x29` byte offset.
xa_be_a64_fr_raw_map(Fr) ->
    al_nth(11, Fr).

%% Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp0.
xa_be_a64_fr_tmp0(Fr) ->
    al_nth(12, Fr).

%% Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp1.
xa_be_a64_fr_tmp1(Fr) ->
    al_nth(13, Fr).

%% Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp2.
xa_be_a64_fr_tmp2(Fr) ->
    al_nth(14, Fr).

%% Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp3.
xa_be_a64_fr_tmp3(Fr) ->
    al_nth(15, Fr).

%% Frame accessor: total 16B-aligned bytes subtracted from `sp` below saved `(x29, x30)`.
xa_be_a64_fr_tot_below(Fr) ->
    al_nth(16, Fr).

%% Frame accessor: map from vreg id to normalized representation (`"val"`, `"f64"`, `"simd"`, etc.).
xa_be_a64_fr_vrep_m(Fr) ->
    al_nth(17, Fr).

%% Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte Q-register saves/moves.
xa_be_a64_fr_has_simd(Fr) ->
    al_nth(18, Fr).

%% Frame accessor: lookup set of live vreg ids used to elide stores to dead parameters/destinations.
xa_be_a64_fr_live_m(Fr) ->
    al_nth(19, Fr).

%% Frame accessor: profiler function id from `(prof-fid N)`, or nil when unprofiled.
xa_be_a64_fr_prof_fid(Fr) ->
    al_nth(20, Fr).

%% Frame accessor: negative `x29` offset of the 8-byte `CNTVCT_EL0` entry timestamp slot.
xa_be_a64_fr_prof_off(Fr) ->
    al_nth(21, Fr).

%% Frame accessor: lowest negative `x29` offset anchoring `l.alloca` raw stack buffers.
xa_be_a64_fr_alloca_base(Fr) ->
    al_nth(22, Fr).

%% Frame accessor: map from `l.alloca` destination vreg name to offset relative to `alloca-base`.
xa_be_a64_fr_alloca_map(Fr) ->
    al_nth(23, Fr).

%% Test whether an AIR attribute list has a truthy flag (bare attribute or `(key val)`).
xa_be_a64_attr_flag_p(Attrs, Key) ->
    H = xa_air_v_get_attr(Attrs, Key),
    case (H =:= nil orelse H =:= []) of
        true -> xa_air_v_has_attr_p(Attrs, Key);
        false -> (not al_null(al_cdr(H)))
    end.

%% Validate that all switch arms have fixnum-sized integer keys and compute their `[min, max]` range.
xa_be_a64_switch_jtbl_scan(Arms, Mn, Mx, N) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> [N, Mn, Mx];
        false ->
            Key = xa_air_v_op_arg1(al_car(Arms)),
            case ((not is_number(Key)) orelse is_float(Key) orelse (not al_truthy(xa_be_a64_fixnum_fits(Key)))) of
                true -> nil;
                false ->
                    Nmn = case ((Mn =:= nil orelse Mn =:= []) orelse (Key < Mn)) of
                        true -> Key;
                        false -> Mn
                    end,
                    Nmx = case ((Mx =:= nil orelse Mx =:= []) orelse (Key > Mx)) of
                        true -> Key;
                        false -> Mx
                    end,
                    xa_be_a64_switch_jtbl_scan(al_cdr(Arms), Nmn, Nmx, al_wrap((N + 1)))
            end
    end.

%% Check if a switch qualifies for dense jump-table dispatch (>=4 integer arms, span <= 256, dense)
%% and return its jump-table metadata.
xa_be_a64_switch_jtbl_info(Args, Valtbl) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false ->
            OpScrut = al_car(Args),
            Sty = xa_air_v_op_type(OpScrut, Valtbl),
            ScrutValP = xa_air_v_type_is_p(Sty, "val"),
            RevRest = lists:reverse(al_cdr(Args)),
            DefBref = al_car(RevRest),
            Arms = lists:reverse(al_cdr(RevRest)),
            Sc = xa_be_a64_switch_jtbl_scan(Arms, nil, nil, 0),
            case (Sc =:= nil orelse Sc =:= []) of
                true -> nil;
                false ->
                    N = al_nth(0, Sc),
                    Mn = al_nth(1, Sc),
                    Mx = al_nth(2, Sc),
                    Span = ((Mx - Mn) + 1),
                    case ((N >= 4) andalso (Span > 0) andalso (Span =< 256) andalso (Span =< (al_wrap((2 * N)) + 8))) of
                        true -> [OpScrut, ScrutValP, Mn, Span, Arms, DefBref];
                        false -> nil
                    end
            end
    end.

%% Find the maximum raw spill slot index across allocated vregs and mark which indices are 16B SIMD slots.
xa_be_a64_scan_raw_slots(Vregs, I, N, LocMap, SimdM, MaxIdx) ->
    case (I >= N) of
        true -> [SimdM | MaxIdx];
        false ->
            Vr = al_at(Vregs, I),
            Vid = xa_air_ra_vreg_id(Vr),
            Rep = xa_air_ra_vreg_rep(Vr),
            Loc = xa_sb_get_val(Vid, LocMap),
            case ((not (Loc =:= nil orelse Loc =:= [])) andalso al_truthy(xa_air_ra_raw_slot_p(Loc))) of
                true ->
                    Sidx = al_nth(1, Loc),
                    Nmax = case (Sidx > MaxIdx) of
                        true -> Sidx;
                        false -> MaxIdx
                    end,
                    Nsm = case (Rep =:= "simd") of
                        true -> xa_sb_put(Sidx, true, SimdM);
                        false -> SimdM
                    end,
                    xa_be_a64_scan_raw_slots(Vregs, al_wrap((I + 1)), N, LocMap, Nsm, Nmax);
                false -> xa_be_a64_scan_raw_slots(Vregs, al_wrap((I + 1)), N, LocMap, SimdM, MaxIdx)
            end
    end.

%% Detect whether any MIR vreg has `"simd"` representation so FPR moves preserve all 128 bits.
xa_be_a64_vregs_has_simd_p(Vregs, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (xa_air_ra_vreg_rep(al_at(Vregs, I)) =:= "simd") of
            true -> true;
            false -> xa_be_a64_vregs_has_simd_p(Vregs, al_wrap((I + 1)), N)
        end
    end.

%% Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
xa_be_a64_split_raw_slots(I, MaxIdx, SimdM, S16Acc, S8Acc) ->
    case (I > MaxIdx) of
        true -> [lists:reverse(S16Acc) | lists:reverse(S8Acc)];
        false -> case al_truthy(xa_sb_has_p(I, SimdM)) of
            true -> xa_be_a64_split_raw_slots(al_wrap((I + 1)), MaxIdx, SimdM, [I | S16Acc], S8Acc);
            false -> xa_be_a64_split_raw_slots(al_wrap((I + 1)), MaxIdx, SimdM, S16Acc, [I | S8Acc])
        end
    end.

%% Assign 16-byte-aligned negative `x29` offsets to SIMD spill slots.
xa_be_a64_map_16b_slots(Slots, BasePos, M) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> M;
        false ->
            Npos = al_wrap((BasePos + 16)),
            xa_be_a64_map_16b_slots(al_cdr(Slots), Npos, xa_sb_put(al_car(Slots), al_wrap((0 - Npos)), M))
    end.

%% Assign 8-byte negative `x29` offsets to scalar raw spill slots.
xa_be_a64_map_8b_slots(Slots, BasePos, M) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> M;
        false ->
            Npos = al_wrap((BasePos + 8)),
            xa_be_a64_map_8b_slots(al_cdr(Slots), Npos, xa_sb_put(al_car(Slots), al_wrap((0 - Npos)), M))
    end.

%% Extract callee-saved GC-root register names from RA's `saved-roots` descriptor list.
xa_be_a64_extract_root_regs(SavedRoots, Acc) ->
    case (SavedRoots =:= nil orelse SavedRoots =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(SavedRoots),
            R = case (is_list(It) andalso It =/= []) of
                true -> al_cdr(It);
                false -> It
            end,
            xa_be_a64_extract_root_regs(al_cdr(SavedRoots), [R | Acc])
    end.

%% Assign 8-byte negative `x29` save offsets to a list of callee-saved register names.
xa_be_a64_map_saved_regs(Regs, BasePos, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Npos = al_wrap((BasePos + 8)),
            xa_be_a64_map_saved_regs(al_cdr(Regs), Npos, [[al_car(Regs) | al_wrap((0 - Npos))] | Acc])
    end.

%% Count GPR versus FP/SIMD function parameters.
xa_be_a64_count_params_kinds(Params, Gcnt, Fcnt) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Gcnt | Fcnt];
        false ->
            Pty = xa_air_v_param_type(al_car(Params)),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Pty =:= nil orelse Pty =:= []) of
    true -> "val";
    false -> Pty
end)),
            case ((Rk =:= fp) orelse (Rk =:= simd)) of
                true -> xa_be_a64_count_params_kinds(al_cdr(Params), Gcnt, al_wrap((Fcnt + 1)));
                false -> xa_be_a64_count_params_kinds(al_cdr(Params), al_wrap((Gcnt + 1)), Fcnt)
            end
    end.

%% Count GPR versus FP/SIMD arguments to detect register-ABI overflow (>8 GPR or >8 FPR).
xa_be_a64_count_args_kinds(Args, Gcnt, Fcnt, Valtbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Gcnt | Fcnt];
        false ->
            Oty = xa_air_v_op_type(al_car(Args), Valtbl),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Oty =:= nil orelse Oty =:= []) of
    true -> "val";
    false -> Oty
end)),
            case ((Rk =:= fp) orelse (Rk =:= simd)) of
                true -> xa_be_a64_count_args_kinds(al_cdr(Args), Gcnt, al_wrap((Fcnt + 1)), Valtbl);
                false -> xa_be_a64_count_args_kinds(al_cdr(Args), al_wrap((Gcnt + 1)), Fcnt, Valtbl)
            end
    end.

%% Scan all blocks and terminators to determine if the function makes any call (disqualifying frameless leaves).
xa_be_a64_fn_has_any_call_p(Blks, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            Ni = xa_air_v_ninsts(Insts),
            Term = xa_air_blk_term(Blk),
            TmOp = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            case (al_truthy(xa_be_a64_insts_have_call_p(Insts, 0, Ni)) orelse (TmOp =:= "tailcall.clo") orelse (TmOp =:= "tailcall.rt") orelse (TmOp =:= "h.catch-ret") orelse ((TmOp =:= "trap") andalso al_pairp(xa_air_term_args(Term)) andalso (al_str(xa_air_v_op_arg1(al_car(xa_air_term_args(Term)))) =:= "user"))) of
                true -> true;
                false -> xa_be_a64_fn_has_any_call_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% Check whether a block contains any call, allocation, write barrier, arena, catch, or memset op.
xa_be_a64_insts_have_call_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.clo") orelse (Op =:= "call.rt") orelse (Op =:= "h.mv.call") orelse (Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill") orelse (Op =:= "l.store.wb") orelse (Op =:= "h.arena.enter") orelse (Op =:= "h.arena.exit") orelse (Op =:= "h.catch.enter") orelse (Op =:= "l.memset") orelse ((Op =:= "h.clo.new") andalso (xa_list_len(Args) > 1))) of
                true -> true;
                false -> xa_be_a64_insts_have_call_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Compute peak GC-rooted staging slots required by one instruction across a safepoint.
xa_be_a64_inst_stage_need(Ins) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
        true -> xa_be_a64_max2(0, al_wrap((xa_list_len(Args) - 1)));
        false -> case (Op =:= "call.rt") of
            true -> RtName = xa_air_v_callee_name(Args),
            case (is_list(RtName) andalso al_truthy(xa_be_a64_rt_variadic_p(RtName))) of
                true -> xa_be_a64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                false -> 0
            end;
            false -> case (Op =:= "h.arena.exit") of
                true -> case (xa_list_len(Dsts) > 1) of
                    true -> xa_list_len(Args);
                    false -> 0
                end;
                false -> case ((Op =:= "h.clo.new") andalso (xa_list_len(Args) > 1)) of
                    true -> xa_list_len(Args);
                    false -> case (Op =:= "l.alloc.fill") of
                        true -> 1;
                        false -> 0
                    end
                end
            end
        end
    end.

%% Compute GC-rooted staging slots required by `tailcall.clo`, variadic `tailcall.rt`, or user `trap`.
xa_be_a64_term_stage_need(Term) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> 0;
        false ->
            Op = al_str(xa_air_term_op(Term)),
            Args = xa_air_term_args(Term),
            case (Op =:= "tailcall.clo") of
                true -> xa_be_a64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                false -> case (Op =:= "tailcall.rt") of
                    true -> RtName = xa_air_v_callee_name(Args),
                    case (is_list(RtName) andalso al_truthy(xa_be_a64_rt_variadic_p(RtName))) of
                        true -> xa_be_a64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                        false -> 0
                    end;
                    false -> case (Op =:= "trap") of
                        true -> case ((is_list(Args) andalso Args =/= []) andalso (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "user")) of
                            true -> xa_be_a64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                            false -> 0
                        end;
                        false -> 0
                    end
                end
            end
    end.

%% Compute the maximum staging slot requirement across a block's instructions.
xa_be_a64_blk_max_stage(Insts, I, N, Mx) ->
    case (I >= N) of
        true -> Mx;
        false ->
            Need = xa_be_a64_inst_stage_need(xa_air_v_inst_at(Insts, I)),
            xa_be_a64_blk_max_stage(Insts, al_wrap((I + 1)), N, xa_be_a64_max2(Mx, Need))
    end.

%% Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
xa_be_a64_fn_max_stage(Blks, I, N, Mx) ->
    case (I >= N) of
        true -> Mx;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_be_a64_blk_max_stage(Insts, 0, xa_air_v_ninsts(Insts), Mx),
            M2 = xa_be_a64_term_stage_need(xa_air_blk_term(Blk)),
            xa_be_a64_fn_max_stage(Blks, al_wrap((I + 1)), N, xa_be_a64_max2(M1, M2))
    end.

%% Check whether a resolved parallel-copy move list references frame-relative scratch slots.
xa_be_a64_movs_need_tmp_p(Movs) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
    D = al_nth(1, al_car(Movs)),
    S = al_nth(2, al_car(Movs)),
    (((is_list(D) andalso D =/= []) andalso ((al_car(D) =:= 'scratch-slot') orelse (al_car(D) =:= 'fp-tmp') orelse (al_car(D) =:= 'fp-tmp2') orelse (al_car(D) =:= 'simd-tmp') orelse (al_car(D) =:= 'simd-tmp2'))) orelse ((is_list(S) andalso S =/= []) andalso ((al_car(S) =:= 'scratch-slot') orelse (al_car(S) =:= 'fp-tmp') orelse (al_car(S) =:= 'fp-tmp2') orelse (al_car(S) =:= 'simd-tmp') orelse (al_car(S) =:= 'simd-tmp2'))))
end) of
            true -> true;
            false -> xa_be_a64_movs_need_tmp_p(al_cdr(Movs))
        end
    end.

%% Check whether any RA parallel copy in the function requires frame scratch slots.
xa_be_a64_parcopies_need_tmp_p(Pcs) ->
    case (Pcs =:= nil orelse Pcs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_a64_movs_need_tmp_p(al_nth(2, al_car(Pcs)))) of
            true -> true;
            false -> xa_be_a64_parcopies_need_tmp_p(al_cdr(Pcs))
        end
    end.

%% Detect terminators (>8 GPR / >=2 FP tailcalls, jump-table switches, MV ret) that may need `x29` scratch slots.
xa_be_a64_term_may_use_tmp_p(Tm, Valtbl) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt")) of true -> case (is_list(Args) andalso Args =/= []) of true -> begin
                Kc = xa_be_a64_count_args_kinds(al_cdr(Args), 0, 0, Valtbl),
                ((al_car(Kc) > 8) orelse (al_cdr(Kc) >= 2))
            end; false -> nil end; false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (((Op =:= "switch") andalso (is_list(Args) andalso Args =/= []) andalso ((not (xa_air_v_op_tag(al_car(Args)) =:= var)) orelse (not al_null(xa_be_a64_switch_jtbl_info(Args, Valtbl))))) orelse ((Op =:= "ret") andalso (xa_list_len(Args) > 1))) end
    end.

%% Check whether any block terminator in a function may require frame scratch slots.
xa_be_a64_fn_uses_tmp_p(Blks, I, N, Valtbl) ->
    case (I >= N) of
        true -> nil;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            case al_truthy(xa_be_a64_term_may_use_tmp_p(xa_air_blk_term(Blk), Valtbl)) of
                true -> true;
                false -> xa_be_a64_fn_uses_tmp_p(Blks, al_wrap((I + 1)), N, Valtbl)
            end
    end.

%% Build a lookup set of vreg ids with valid live-interval starts (filtering unused params/defs).
xa_be_a64_live_vids_map(Ivs, M) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> M;
        false ->
            Iv = al_car(Ivs),
            S = xa_air_ra_iv_start(Iv),
            xa_be_a64_live_vids_map(al_cdr(Ivs), case (S >= 0) of
    true -> xa_sb_put(xa_air_ra_iv_vid(Iv), true, M);
    false -> M
end)
    end.

%% Compute the complete 16B-aligned AArch64 stack frame layout: counted GC area, callee-saved
%% roots/raw/FP regs, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area.
xa_be_a64_build_frame_opts(AirFn, Mfn, RaRes, VrepM, ForceFrameP) ->
    Blks = xa_air_fn_blocks(AirFn),
    Nb = xa_air_v_nblks(Blks),
    Vregs = xa_air_ra_mfn_vregs(Mfn),
    Nv = al_len(Vregs),
    LocMap = xa_air_ra_res_loc_map(RaRes),
    RaCounted = xa_air_ra_res_counted_p(RaRes),
    RaNgc = xa_air_ra_res_n_gc_slots(RaRes),
    MaxStage = xa_be_a64_fn_max_stage(Blks, 0, Nb, 0),
    HasCall = xa_be_a64_fn_has_any_call_p(Blks, 0, Nb),
    HasSimd = xa_be_a64_vregs_has_simd_p(Vregs, 0, Nv),
    LiveM = xa_be_a64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(RaRes)), #{}),
    UsesTmp = case ForceFrameP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case HasSimd of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xa_be_a64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(RaRes)) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> xa_be_a64_fn_uses_tmp_p(Blks, 0, Nb, xa_air_fn_valtbl(AirFn)) end end end,
    SavedRoots = xa_be_a64_extract_root_regs(xa_air_ra_res_saved_roots(RaRes), nil),
    SavedRawsave = xa_air_ra_res_saved_rawsave(RaRes),
    SavedFpsave = xa_air_ra_res_saved_fpsave(RaRes),
    KRoots = xa_list_len(SavedRoots),
    EffCounted = case RaCounted of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> (MaxStage > 0) end,
    EffNgcRa = case al_truthy(EffCounted) of
        true ->
            case al_truthy(RaCounted) of
                true -> RaNgc;
                false -> KRoots
            end;
        false -> 0
    end,
    NTot0 = case al_truthy(EffCounted) of
        true -> al_wrap((EffNgcRa + MaxStage));
        false -> 0
    end,
    NTot = case (al_truthy(EffCounted) andalso (al_mod(al_wrap((1 + NTot0)), 2) =:= 1)) of
        true -> al_wrap((NTot0 + 1));
        false -> NTot0
    end,
    StageStart = EffNgcRa,
    Rscan = xa_be_a64_scan_raw_slots(Vregs, 0, Nv, LocMap, #{}, -1),
    SimdM = al_car(Rscan),
    MaxRawIdx = al_cdr(Rscan),
    HasRaw = (MaxRawIdx >= 0),
    ProfH = xa_air_v_get_attr(xa_air_fn_attrs(AirFn), "prof-fid"),
    ProfFid = case ((not (ProfH =:= nil orelse ProfH =:= [])) andalso is_number(al_cdr(ProfH))) of
        true -> al_cdr(ProfH);
        false -> nil
    end,
    AllocaScan = xa_air_ra_scan_allocas(AirFn),
    TotalAllocaBytes = al_car(AllocaScan),
    AllocaOffsMap = al_cdr(AllocaScan),
    HasAlloca = (TotalAllocaBytes > 0),
    FramelessP = ((not al_truthy(EffCounted)) andalso (not al_truthy(HasCall)) andalso (not al_truthy(UsesTmp)) andalso (SavedRoots =:= nil orelse SavedRoots =:= []) andalso (SavedRawsave =:= nil orelse SavedRawsave =:= []) andalso (SavedFpsave =:= nil orelse SavedFpsave =:= []) andalso (not al_truthy(HasRaw)) andalso (ProfFid =:= nil orelse ProfFid =:= []) andalso (not al_truthy(HasAlloca))),
    Rsplit = case al_truthy(HasRaw) of
        true -> xa_be_a64_split_raw_slots(0, MaxRawIdx, SimdM, nil, nil);
        false -> [nil]
    end,
    S16 = al_car(Rsplit),
    S8 = al_cdr(Rsplit),
    N16 = xa_list_len(S16),
    N8 = xa_list_len(S8),
    TopUsed = al_wrap((8 * al_wrap((1 + NTot)))),
    PosAfter16 = case (N16 > 0) of
        true ->
            First16 = xa_be_a64_align_up(TopUsed, 16),
            al_wrap((First16 + al_wrap((16 * N16))));
        false -> TopUsed
    end,
    Rmap0 = case (N16 > 0) of
        true -> xa_be_a64_map_16b_slots(S16, xa_be_a64_align_up(TopUsed, 16), #{});
        false -> #{}
    end,
    SavedRawRegs = case al_truthy(EffCounted) of
        true -> nil;
        false -> SavedRoots
    end,
    SavedRawOffs = xa_be_a64_map_saved_regs(SavedRawRegs, PosAfter16, nil),
    PosAfterRr = al_wrap((PosAfter16 + al_wrap((8 * xa_list_len(SavedRawRegs))))),
    SavedRawsaveOffs = xa_be_a64_map_saved_regs(SavedRawsave, PosAfterRr, nil),
    PosAfterRs = al_wrap((PosAfterRr + al_wrap((8 * xa_list_len(SavedRawsave))))),
    SavedFpsaveOffs = xa_be_a64_map_saved_regs(SavedFpsave, PosAfterRs, nil),
    PosAfterFs = al_wrap((PosAfterRs + al_wrap((8 * xa_list_len(SavedFpsave))))),
    Rmap1 = xa_be_a64_map_8b_slots(S8, PosAfterFs, Rmap0),
    PosAfter8 = al_wrap((PosAfterFs + al_wrap((8 * N8)))),
    ProfOff = case (ProfFid =:= nil orelse ProfFid =:= []) of
        true -> 0;
        false -> al_wrap((0 - al_wrap((PosAfter8 + 8))))
    end,
    PosAfterProf = case (ProfFid =:= nil orelse ProfFid =:= []) of
        true -> PosAfter8;
        false -> al_wrap((PosAfter8 + 8))
    end,
    TmpBase = xa_be_a64_align_up(PosAfterProf, 16),
    Tmp0Off = al_wrap((0 - al_wrap((TmpBase + 16)))),
    Tmp1Off = al_wrap((0 - al_wrap((TmpBase + 32)))),
    Tmp2Off = al_wrap((0 - al_wrap((TmpBase + 48)))),
    Tmp3Off = al_wrap((0 - al_wrap((TmpBase + 64)))),
    AllocaStartPos = xa_be_a64_align_up(al_wrap((TmpBase + 64)), 16),
    AllocaEndPos = xa_be_a64_align_up(al_wrap((AllocaStartPos + TotalAllocaBytes)), 16),
    AllocaBaseFpOff = case al_truthy(HasAlloca) of
        true -> al_wrap((0 - AllocaEndPos));
        false -> 0
    end,
    TotalBelow = case al_truthy(FramelessP) of
        true -> 0;
        false -> case al_truthy(HasAlloca) of
            true -> AllocaEndPos;
            false -> xa_be_a64_align_up(al_wrap((TmpBase + 64)), 16)
        end
    end,
    ['a64-frame', EffCounted, FramelessP, EffNgcRa, MaxStage, NTot, StageStart, SavedRoots, SavedRawOffs, SavedRawsaveOffs, SavedFpsaveOffs, Rmap1, Tmp0Off, Tmp1Off, Tmp2Off, Tmp3Off, TotalBelow, VrepM, HasSimd, LiveM, ProfFid, ProfOff, AllocaBaseFpOff, AllocaOffsMap].

%% Build an AArch64 frame descriptor allowing optimistic frameless leaf emission.
xa_be_a64_build_frame(AirFn, Mfn, RaRes, VrepM) ->
    xa_be_a64_build_frame_opts(AirFn, Mfn, RaRes, VrepM, nil).

%% Convert an RA location (reg name, gc-slot, raw/simd-slot, scratch/tmp) into a concrete AArch64 operand.
xa_be_a64_resolve_loc_typed(Loc, SimdP, Fr) ->
    case is_list(Loc) of
        true -> Gid = xa_be_a64_gpr_id(Loc),
        case (Gid >= 0) of
            true -> [gpr | Gid];
            false ->
                Fid = xa_be_a64_fpr_id(Loc),
                case (Fid >= 0) of
                    true -> [fpr | Fid];
                    false -> error(("Unknown A64 register: " ++ Loc))
                end
        end;
        false -> case (is_list(Loc) andalso Loc =/= []) of
            true -> Tag = al_car(Loc),
            case (Tag =:= 'gc-slot') of
                true -> [mem | al_wrap((-16 - al_wrap((8 * al_nth(1, Loc)))))];
                false -> case (Tag =:= 'raw-slot') of
                    true -> Off = xa_sb_get_val(al_nth(1, Loc), xa_be_a64_fr_raw_map(Fr)),
                    case (Off =:= nil orelse Off =:= []) of
                        true -> error(("Missing raw-slot offset: " ++ al_str(al_nth(1, Loc))));
                        false ->
                            [case al_truthy(SimdP) of
    true -> 'mem-simd';
    false -> mem
end | Off]
                    end;
                    false -> case (Tag =:= 'simd-slot') of
                        true -> Off_1 = xa_sb_get_val(al_nth(1, Loc), xa_be_a64_fr_raw_map(Fr)),
                        case (Off_1 =:= nil orelse Off_1 =:= []) of
                            true -> error(("Missing simd-slot offset: " ++ al_str(al_nth(1, Loc))));
                            false -> ['mem-simd' | Off_1]
                        end;
                        false -> case (Tag =:= 'scratch-slot') of
                            true -> [mem | xa_be_a64_fr_tmp0(Fr)];
                            false -> case (Tag =:= 'fp-tmp') of
                                true -> ['mem-16tmp' | xa_be_a64_fr_tmp0(Fr)];
                                false -> case (Tag =:= 'fp-tmp2') of
                                    true -> ['mem-16tmp' | xa_be_a64_fr_tmp1(Fr)];
                                    false -> case (Tag =:= 'simd-tmp') of
                                        true -> ['mem-simd' | xa_be_a64_fr_tmp0(Fr)];
                                        false -> case (Tag =:= 'simd-tmp2') of
                                            true -> ['mem-simd' | xa_be_a64_fr_tmp1(Fr)];
                                            false -> error(("Unsupported A64 loc: " ++ format_sexp(Loc)))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> error(("Invalid A64 loc: " ++ format_sexp(Loc)))
        end
    end.

%% Resolve an RA location to a non-SIMD concrete AArch64 operand.
xa_be_a64_resolve_loc(Loc, Fr) ->
    xa_be_a64_resolve_loc_typed(Loc, nil, Fr).

%% Compute the `x29` byte offset for counted GC slot `s`: `-16 - 8*s` (below `[x29 - 8]` slot count).
xa_be_a64_gc_slot_off(S) ->
    al_wrap((-16 - al_wrap((8 * S)))).

%% Compute the `x29` byte offset for reusable GC staging slot `idx`.
xa_be_a64_stage_slot_off(Fr, Idx) ->
    xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(Fr) + Idx))).

%% Return the lowest `x29` offset of a reverse-staged argv array so `[argv + 8*j]` increases with `j`.
xa_be_a64_stage_argv_off(Fr, Argc) ->
    xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(Fr) + al_wrap((Argc - 1))))).

%% State threaded through codegen: (list acc cold-acc cmod)
%% Prepend one AArch64 IR instruction onto the hot code accumulator.
xa_be_a64_emit(Ins, St) ->
    [[Ins | al_nth(0, St)], al_nth(1, St), al_nth(2, St)].

%% Prepend one AArch64 IR instruction onto the out-of-line cold code accumulator.
xa_be_a64_emit_cold(Ins, St) ->
    [al_nth(0, St), [Ins | al_nth(1, St)], al_nth(2, St)].

%% Allocate a fresh numeric/local code label from `cmod` while preserving codegen accumulators.
xa_be_a64_new_lbl(Pfx, St) ->
    Lp = xa_cmod_label(Pfx, al_nth(2, St)),
    [al_car(Lp) | [al_nth(0, St), al_nth(1, St), al_cdr(Lp)]].

%% Allocate a unique parallel-safe static data label carrying the module's object prefix.
xa_be_a64_new_data_lbl(Pfx, St) ->
    Lp = xa_cmod_next_id(al_nth(2, St)),
    Cm1 = al_cdr(Lp),
    [xa_obj_sym(Pfx, al_car(Lp), Cm1) | [al_nth(0, St), al_nth(1, St), Cm1]].

%% Emit a 64-bit immediate load into `reg` directly onto codegen state.
xa_be_a64_emit_imm64(Reg, Val, St) ->
    [xa_be_a64_emit_imm64_onto(Reg, Val, al_nth(0, St)), al_nth(1, St), al_nth(2, St)].

%% Emit `rd = rn + off` directly onto codegen state.
xa_be_a64_emit_add_off(Rd, Rn, Off, Tmp, St) ->
    [xa_be_a64_emit_add_off_onto(Rd, Rn, Off, Tmp, al_nth(0, St)), al_nth(1, St), al_nth(2, St)].

%% Emit a typed load from `[rn + off]` directly onto codegen state.
xa_be_a64_emit_load_off(Wk, Rt, Rn, Off, TmpHint, St) ->
    [xa_be_a64_emit_load_off_onto(Wk, Rt, Rn, Off, TmpHint, al_nth(0, St)), al_nth(1, St), al_nth(2, St)].

%% Emit a typed store to `[rn + off]` directly onto codegen state.
xa_be_a64_emit_store_off(Wk, Rt, Rn, Off, TmpHint, St) ->
    [xa_be_a64_emit_store_off_onto(Wk, Rt, Rn, Off, TmpHint, al_nth(0, St)), al_nth(1, St), al_nth(2, St)].

%% Emit a logical bitmask operation (immediate or materialized via `tmp`) onto codegen state.
xa_be_a64_emit_bitm(BmOp, RrOp, Rd, Rn, Val, Tmp, St) ->
    [xa_be_a64_emit_bitm_op_onto(BmOp, RrOp, Rd, Rn, Val, Tmp, al_nth(0, St)), al_nth(1, St), al_nth(2, St)].

%% Extract the GPR number (0..30) from a resolved operand, or -1 if memory/FPR.
xa_be_a64_op_gpr_id(Xloc) ->
    case ((is_list(Xloc) andalso Xloc =/= []) andalso (al_car(Xloc) =:= gpr)) of
        true -> al_cdr(Xloc);
        false -> -1
    end.

%% Extract the FPR/SIMD register number (0..31) from a resolved operand, or -1 if memory/GPR.
xa_be_a64_op_fpr_id(Xloc) ->
    case ((is_list(Xloc) andalso Xloc =/= []) andalso (al_car(Xloc) =:= fpr)) of
        true -> al_cdr(Xloc);
        false -> -1
    end.

%% Return the first candidate register id not in the forbidden list (defaulting to x8).
xa_be_a64_pick_temp_loop(Cands, Forbid) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> 8;
        false -> case al_truthy(xa_be_a64_in_list_p(al_car(Cands), Forbid)) of
            true -> xa_be_a64_pick_temp_loop(al_cdr(Cands), Forbid);
            false -> al_car(Cands)
        end
    end.

%% Scratch temps from caller-saved x8..x15, x0..x7 (never x16/x17/x18/x26..x31)
xa_be_a64_pick_gpr_temp(Forbid) ->
    xa_be_a64_pick_temp_loop([11, 12, 13, 14, 15, 8, 9, 10, 0, 1, 2, 3, 4, 5, 6, 7], Forbid).

%% Pick a temporary caller-saved FPR outside the forbidden list (preferring d29..d22, never d30/d31).
xa_be_a64_pick_fpr_temp(Forbid) ->
    xa_be_a64_pick_temp_loop([29, 28, 27, 26, 25, 24, 23, 22, 0, 1, 2, 3, 4, 5], Forbid).

%% Load a resolved GPR, `x29`-relative stack slot, or FPR operand into GPR `reg`.
xa_be_a64_load_gpr(Xloc, Reg, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= gpr) of
        true -> case (Val =:= Reg) of
            true -> St;
            false -> xa_be_a64_emit(['mov-rr', Reg, Val], St)
        end;
        false -> case (Tag =:= mem) of
            true -> xa_be_a64_emit_load_off(x, Reg, 29, Val, case (Reg =:= 17) of
    true -> 16;
    false -> 17
end, St);
            false -> case (Tag =:= fpr) of
                true -> xa_be_a64_emit(['fmov-xd', Reg, Val], St);
                false -> St
            end
        end
    end.

%% Store GPR `reg` into a resolved GPR, `x29`-relative stack slot, or FPR, preserving `x16`
%% via a temporary stack push if storing `x17` to a deep frame offset.
xa_be_a64_store_gpr(Xloc, Reg, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= gpr) of
        true -> case (Val =:= Reg) of
            true -> St;
            false -> xa_be_a64_emit(['mov-rr', Val, Reg], St)
        end;
        false -> case (Tag =:= mem) of
            true -> case ((Reg =:= 17) andalso (not al_truthy(xa_be_a64_off_direct_p(Val, 8)))) of
                true ->
                    _Th1 = St,
                    _Th2 = xa_be_a64_emit(['sub-i', 31, 31, 16], _Th1),
                    _Th3 = xa_be_a64_emit(['str-x', 16, 31, 0], _Th2),
                    _Th4 = xa_be_a64_emit_add_off(16, 29, Val, 16, _Th3),
                    _Th5 = xa_be_a64_emit(['str-x', 17, 16, 0], _Th4),
                    _Th6 = xa_be_a64_emit(['ldr-x', 16, 31, 0], _Th5),
                    xa_be_a64_emit(['add-i', 31, 31, 16], _Th6);
                false ->
                    xa_be_a64_emit_store_off(x, Reg, 29, Val, case (Reg =:= 17) of
    true -> 16;
    false -> 17
end, St)
            end;
            false -> case (Tag =:= fpr) of
                true -> xa_be_a64_emit(['fmov-dx', Val, Reg], St);
                false -> St
            end
        end
    end.

%% Load a resolved operand into FPR `freg`, routing FPR->FPR copies through 16B `tmp3` when SIMD is active.
xa_be_a64_load_fpr(Xloc, Freg, Fr, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= fpr) of
        true -> case (Val =:= Freg) of
            true -> St;
            false -> case al_truthy(xa_be_a64_fr_has_simd(Fr)) of
                true -> Tmp3 = xa_be_a64_fr_tmp3(Fr),
                _Th1 = St,
                _Th2 = xa_be_a64_emit_store_off(q, Val, 29, Tmp3, 17, _Th1),
                xa_be_a64_emit_load_off(q, Freg, 29, Tmp3, 17, _Th2);
                false -> xa_be_a64_emit(['fmov-dd', Freg, Val], St)
            end
        end;
        false -> case (Tag =:= mem) of
            true -> xa_be_a64_emit_load_off(d, Freg, 29, Val, 17, St);
            false -> case ((Tag =:= 'mem-simd') orelse (Tag =:= 'mem-16tmp')) of
                true -> xa_be_a64_emit_load_off(q, Freg, 29, Val, 17, St);
                false -> case (Tag =:= gpr) of
                    true -> xa_be_a64_emit(['fmov-dx', Freg, Val], St);
                    false -> St
                end
            end
        end
    end.

%% Save an FPR to `[base + off]` using 16B `str-q`/`stur-q` when SIMD is active, else 8B `str-d`/`stur-d`.
xa_be_a64_fpr_save_st(Fr, Base, Off, Freg, St) ->
    xa_be_a64_emit_store_off(case al_truthy(xa_be_a64_fr_has_simd(Fr)) of
    true -> q;
    false -> d
end, Freg, Base, Off, 17, St).

%% Restore an FPR from `[base + off]` using 16B `ldr-q`/`ldur-q` when SIMD is active, else 8B `ldr-d`/`ldur-d`.
xa_be_a64_fpr_rest_st(Fr, Freg, Base, Off, St) ->
    xa_be_a64_emit_load_off(case al_truthy(xa_be_a64_fr_has_simd(Fr)) of
    true -> q;
    false -> d
end, Freg, Base, Off, 17, St).

%% Store FPR `freg` into a resolved destination, preserving full 128-bit lanes when SIMD is active.
xa_be_a64_store_fpr(Xloc, Freg, Fr, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= fpr) of
        true -> case (Val =:= Freg) of
            true -> St;
            false -> case al_truthy(xa_be_a64_fr_has_simd(Fr)) of
                true -> Tmp3 = xa_be_a64_fr_tmp3(Fr),
                _Th1 = St,
                _Th2 = xa_be_a64_emit_store_off(q, Freg, 29, Tmp3, 17, _Th1),
                xa_be_a64_emit_load_off(q, Val, 29, Tmp3, 17, _Th2);
                false -> xa_be_a64_emit(['fmov-dd', Val, Freg], St)
            end
        end;
        false -> case (Tag =:= mem) of
            true -> xa_be_a64_emit_store_off(d, Freg, 29, Val, 17, St);
            false -> case ((Tag =:= 'mem-simd') orelse (Tag =:= 'mem-16tmp')) of
                true -> xa_be_a64_emit_store_off(q, Freg, 29, Val, 17, St);
                false -> case (Tag =:= gpr) of
                    true -> xa_be_a64_emit(['fmov-xd', Val, Freg], St);
                    false -> St
                end
            end
        end
    end.

%% Never clobbers x16 (parcopy cycle temp)!
%% Emit a move between any two resolved AArch64 locations (routing mem-to-mem via x17 or q30)
%% while strictly preserving parcopy cycle temporary `x16`.
xa_be_a64_mov_xloc(DstXloc, SrcXloc, Fr, St) ->
    case (DstXloc =:= SrcXloc) of
        true -> St;
        false ->
            Dt = al_car(DstXloc),
            Dv = al_cdr(DstXloc),
            ST = al_car(SrcXloc),
            Sv = al_cdr(SrcXloc),
            case (Dt =:= gpr) of
                true -> xa_be_a64_load_gpr(SrcXloc, Dv, St);
                false -> case (ST =:= gpr) of
                    true -> xa_be_a64_store_gpr(DstXloc, Sv, St);
                    false -> case (Dt =:= fpr) of
                        true -> xa_be_a64_load_fpr(SrcXloc, Dv, Fr, St);
                        false -> case (ST =:= fpr) of
                            true -> xa_be_a64_store_fpr(DstXloc, Sv, Fr, St);
                            false -> case (((Dt =:= 'mem-simd') orelse (Dt =:= 'mem-16tmp')) andalso ((ST =:= 'mem-simd') orelse (ST =:= 'mem-16tmp'))) of
                                true -> case (al_truthy(xa_be_a64_off_direct_p(Sv, 16)) andalso al_truthy(xa_be_a64_off_direct_p(Dv, 16))) of
                                    true ->
                                        _Th1 = St,
                                        _Th2 = xa_be_a64_emit_load_off(q, 30, 29, Sv, 17, _Th1),
                                        xa_be_a64_emit_store_off(q, 30, 29, Dv, 17, _Th2);
                                    false ->
                                        _Th1_1 = St,
                                        _Th2_1 = xa_be_a64_emit(['sub-i', 31, 31, 16], _Th1_1),
                                        _Th3 = xa_be_a64_emit(['str-x', 16, 31, 0], _Th2_1),
                                        _Th4 = xa_be_a64_emit_load_off(q, 30, 29, Sv, 17, _Th3),
                                        _Th5 = xa_be_a64_emit_store_off(q, 30, 29, Dv, 17, _Th4),
                                        _Th6 = xa_be_a64_emit(['ldr-x', 16, 31, 0], _Th5),
                                        xa_be_a64_emit(['add-i', 31, 31, 16], _Th6)
                                end;
                                false -> St1 = xa_be_a64_emit_load_off(x, 17, 29, Sv, 17, St),
                                case al_truthy(xa_be_a64_off_direct_p(Dv, 8)) of
                                    true -> xa_be_a64_emit_store_off(x, 17, 29, Dv, 17, St1);
                                    false ->
                                        _Th1_2 = St1,
                                        _Th2_2 = xa_be_a64_emit(['sub-i', 31, 31, 16], _Th1_2),
                                        _Th3_1 = xa_be_a64_emit(['str-x', 16, 31, 0], _Th2_2),
                                        _Th4_1 = xa_be_a64_emit_add_off(16, 29, Dv, 16, _Th3_1),
                                        _Th5_1 = xa_be_a64_emit(['str-x', 17, 16, 0], _Th4_1),
                                        _Th6_1 = xa_be_a64_emit(['ldr-x', 16, 31, 0], _Th5_1),
                                        xa_be_a64_emit(['add-i', 31, 31, 16], _Th6_1)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Lower a cycle-free RA parallel-copy move list into AArch64 instructions.
xa_be_a64_emit_parcopy_movs(Movs, Fr, St) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> St;
        false ->
            M = al_car(Movs),
            Dloc = xa_be_a64_resolve_loc(al_nth(1, M), Fr),
            Sloc = xa_be_a64_resolve_loc(al_nth(2, M), Fr),
            xa_be_a64_emit_parcopy_movs(al_cdr(Movs), Fr, xa_be_a64_mov_xloc(Dloc, Sloc, Fr, St))
    end.

%% Emit an 8B-aligned immutable f64 heap box (header 4312 + bits) in `.data` and load its tag-5 pointer.
xa_be_a64_emit_static_f64_box(Bits, Reg, St) ->
    Lp = xa_be_a64_new_data_lbl("xba_df64_", St),
    Lbl = al_car(Lp),
    St1 = al_cdr(Lp),
    _Th1_1 = begin
        _Th1 = al_nth(2, St1),
        _Th2 = xa_cmod_emit_data([50], _Th1),
        _Th3 = xa_cmod_emit_data([0, Lbl], _Th2),
        _Th4 = xa_cmod_emit_data([46, 4312], _Th3),
        xa_cmod_emit_data([46, Bits], _Th4)
    end,
    _Th2_1 = [al_nth(0, St1), al_nth(1, St1), _Th1_1],
    _Th3_1 = xa_be_a64_emit(['adr-lbl', Reg, Lbl], _Th2_1),
    xa_be_a64_emit(['add-i', Reg, Reg, 5], _Th3_1).

%% Pack a list of bytes little-endian into 64-bit data words in the module data section.
xa_be_a64_emit_byte_list_data(Xs, Cm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cm;
        false ->
            B0 = (al_car(Xs) band 255),
            R1 = al_cdr(Xs),
            B1 = case (is_list(R1) andalso R1 =/= []) of
                true -> (al_car(R1) band 255);
                false -> 0
            end,
            R2 = case (is_list(R1) andalso R1 =/= []) of
                true -> al_cdr(R1);
                false -> nil
            end,
            B2 = case (is_list(R2) andalso R2 =/= []) of
                true -> (al_car(R2) band 255);
                false -> 0
            end,
            R3 = case (is_list(R2) andalso R2 =/= []) of
                true -> al_cdr(R2);
                false -> nil
            end,
            B3 = case (is_list(R3) andalso R3 =/= []) of
                true -> (al_car(R3) band 255);
                false -> 0
            end,
            R4 = case (is_list(R3) andalso R3 =/= []) of
                true -> al_cdr(R3);
                false -> nil
            end,
            B4 = case (is_list(R4) andalso R4 =/= []) of
                true -> (al_car(R4) band 255);
                false -> 0
            end,
            R5 = case (is_list(R4) andalso R4 =/= []) of
                true -> al_cdr(R4);
                false -> nil
            end,
            B5 = case (is_list(R5) andalso R5 =/= []) of
                true -> (al_car(R5) band 255);
                false -> 0
            end,
            R6 = case (is_list(R5) andalso R5 =/= []) of
                true -> al_cdr(R5);
                false -> nil
            end,
            B6 = case (is_list(R6) andalso R6 =/= []) of
                true -> (al_car(R6) band 255);
                false -> 0
            end,
            R7 = case (is_list(R6) andalso R6 =/= []) of
                true -> al_cdr(R6);
                false -> nil
            end,
            B7 = case (is_list(R7) andalso R7 =/= []) of
                true -> (al_car(R7) band 255);
                false -> 0
            end,
            Rest = case (is_list(R7) andalso R7 =/= []) of
                true -> al_cdr(R7);
                false -> nil
            end,
            Lo32 = (B0 + ((B1 * 256) + ((B2 * 65536) + (B3 * 16777216)))),
            Hi32 = (B4 + ((B5 * 256) + ((B6 * 65536) + (B7 * 16777216)))),
            Qw = xa_be_a64_u64_to_i64((Lo32 + (Hi32 * 4294967296))),
            xa_be_a64_emit_byte_list_data(Rest, xa_cmod_emit_data([46, Qw], Cm))
    end.

%% Emit a sequence of 64-bit integer words into the module data section.
xa_be_a64_emit_i64_list_data(Xs, Cm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cm;
        false -> xa_be_a64_emit_i64_list_data(al_cdr(Xs), xa_cmod_emit_data([46, al_car(Xs)], Cm))
    end.

%% Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
xa_be_a64_emit_i32_list_data(Xs, Cm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cm;
        false ->
            W0 = al_mod((al_car(Xs) + 4294967296), 4294967296),
            W1 = case al_pairp(al_cdr(Xs)) of
                true -> al_mod((al_car(al_cdr(Xs)) + 4294967296), 4294967296);
                false -> 0
            end,
            Rest = case al_pairp(al_cdr(Xs)) of
                true -> al_cdr(al_cdr(Xs));
                false -> nil
            end,
            Qw = xa_be_a64_u64_to_i64((W0 + (W1 * 4294967296))),
            xa_be_a64_emit_i32_list_data(Rest, xa_cmod_emit_data([46, Qw], Cm))
    end.

%% Load constant operand into GPR `reg` (reg != x17 if cmod load/adr needed)
xa_be_a64_load_const_reg(Op, Reg, BoxIntP, DataMap, St) ->
    Tag = xa_air_v_op_tag(Op),
    A1 = xa_air_v_op_arg1(Op),
    case (Tag =:= 'imm-nil') of
        true -> xa_be_a64_emit([movz, Reg, 7, 0], St);
        false -> case (Tag =:= 'imm-t') of
            true -> _Th1 = St,
            _Th2 = xa_be_a64_emit(['adr-lbl', Reg, "rt_val_t"], _Th1),
            xa_be_a64_emit(['ldr-x', Reg, Reg, 0], _Th2);
            false -> case (Tag =:= 'imm-i') of
                true -> case al_truthy(BoxIntP) of
                    true ->
                        case al_truthy(xa_be_a64_fixnum_fits(A1)) of
                            true -> xa_be_a64_emit_imm64(Reg, (A1 * 8), St);
                            false ->
                                Pair = xa_cmod_intern_big(number_to_string(A1), al_nth(2, St)),
                                Lbl = xa_obj_sym("xbig_", al_car(Pair), al_cdr(Pair)),
                                St1 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair)],
                                _Th1_1 = St1,
                                _Th2_1 = xa_be_a64_emit(['adr-lbl', Reg, Lbl], _Th1_1),
                                xa_be_a64_emit(['ldr-x', Reg, Reg, 0], _Th2_1)
                        end;
                    false -> xa_be_a64_emit_imm64(Reg, A1, St)
                end;
                false -> case (Tag =:= 'imm-sym') of
                    true -> Low = string:lowercase(A1),
                    case (Low =:= "t") of
                        true ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_a64_emit(['adr-lbl', Reg, "rt_val_t"], _Th1_2),
                            xa_be_a64_emit(['ldr-x', Reg, Reg, 0], _Th2_2);
                        false ->
                            Pair_1 = xa_cmod_intern_sym(Low, al_nth(2, St)),
                            Lbl_1 = xa_obj_sym("xsym_", al_car(Pair_1), al_cdr(Pair_1)),
                            St1_1 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_1)],
                            _Th1_3 = St1_1,
                            _Th2_3 = xa_be_a64_emit(['adr-lbl', Reg, Lbl_1], _Th1_3),
                            xa_be_a64_emit(['ldr-x', Reg, Reg, 0], _Th2_3)
                    end;
                    false -> case (Tag =:= 'imm-str') of
                        true -> case (al_len(A1) =:= 0) of
                            true ->
                                _Th1_4 = St,
                                _Th2_4 = xa_be_a64_emit(['adr-lbl', Reg, "rt_val_empty_str"], _Th1_4),
                                xa_be_a64_emit(['ldr-x', Reg, Reg, 0], _Th2_4);
                            false ->
                                Pair_2 = xa_cmod_intern_str(A1, al_nth(2, St)),
                                Lbl_2 = xa_obj_sym("xstr_", al_car(Pair_2), al_cdr(Pair_2)),
                                St1_2 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_2)],
                                _Th1_5 = St1_2,
                                _Th2_5 = xa_be_a64_emit(['adr-lbl', Reg, Lbl_2], _Th1_5),
                                xa_be_a64_emit(['add-i', Reg, Reg, 2], _Th2_5)
                        end;
                        false -> case (Tag =:= 'imm-f') of
                            true -> Spbits = xa_be_a64_float_special_bits(A1),
                            case (not (Spbits =:= nil orelse Spbits =:= [])) of
                                true -> case al_truthy(BoxIntP) of
                                    true -> xa_be_a64_emit_static_f64_box(Spbits, Reg, St);
                                    false -> xa_be_a64_emit_imm64(Reg, Spbits, St)
                                end;
                                false -> case al_truthy(xa_air_hex_imm_p(A1)) of
                                    true -> Hbits = xa_be_a64_parse_hex_i64(A1),
                                    case al_truthy(BoxIntP) of
                                        true -> xa_be_a64_emit_static_f64_box(Hbits, Reg, St);
                                        false -> xa_be_a64_emit_imm64(Reg, Hbits, St)
                                    end;
                                    false -> Bits = xa_be_a64_f64_to_bits(al_f64(A1)),
                                    case al_truthy(BoxIntP) of
                                        true -> xa_be_a64_emit_static_f64_box(Bits, Reg, St);
                                        false -> xa_be_a64_emit_imm64(Reg, Bits, St)
                                    end
                                end
                            end;
                            false -> case (Tag =:= 'imm-data') of
                                true -> Entry = xa_sb_get_val(A1, DataMap),
                                case (Entry =:= nil orelse Entry =:= []) of
                                    true -> xa_be_a64_emit([movz, Reg, 7, 0], St);
                                    false ->
                                        Kind = al_nth(0, Entry),
                                        Payload = al_nth(1, Entry),
                                        case (Kind =:= "string") of
                                            true -> xa_be_a64_load_const_reg(['imm-str', Payload], Reg, BoxIntP, DataMap, St);
                                            false -> case (Kind =:= "bytes") of
                                                true -> case is_list(Payload) of
                                                    true -> xa_be_a64_load_const_reg(['imm-str', Payload], Reg, BoxIntP, DataMap, St);
                                                    false ->
                                                        Lp = xa_be_a64_new_data_lbl("xba_db_", St),
                                                        Lbl_3 = al_car(Lp),
                                                        St1_3 = al_cdr(Lp),
                                                        Bs = xa_be_a64_vec_to_list(Payload),
                                                        N = xa_list_len(Bs),
                                                        Aligned = xa_be_a64_align_up((17 + N), 8),
                                                        Hdr = (16 + (Aligned * 256)),
                                                        Cm0 = begin
                                                            _Th1_6 = al_nth(2, St1_3),
                                                            _Th2_6 = xa_cmod_emit_data([50], _Th1_6),
                                                            _Th3 = xa_cmod_emit_data([0, Lbl_3], _Th2_6),
                                                            _Th4 = xa_cmod_emit_data([46, Hdr], _Th3),
                                                            _Th5 = xa_cmod_emit_data([46, N], _Th4),
                                                            xa_be_a64_emit_byte_list_data(Bs, _Th5)
                                                        end,
                                                        Cm1 = case (al_mod(N, 8) =:= 0) of
                                                            true -> xa_cmod_emit_data([46, 0], Cm0);
                                                            false -> Cm0
                                                        end,
                                                        _Th1_7 = [al_nth(0, St1_3), al_nth(1, St1_3), Cm1],
                                                        _Th2_7 = xa_be_a64_emit(['adr-lbl', Reg, Lbl_3], _Th1_7),
                                                        xa_be_a64_emit(['add-i', Reg, Reg, 2], _Th2_7)
                                                end;
                                                false -> case (Kind =:= "raw") of
                                                    true -> case is_number(Payload) of
                                                        true -> xa_be_a64_emit_imm64(Reg, Payload, St);
                                                        false -> case is_list(Payload) of
                                                            true -> Lp_1 = xa_be_a64_new_data_lbl("xba_dr_", St),
                                                            Lbl_4 = al_car(Lp_1),
                                                            St1_4 = al_cdr(Lp_1),
                                                            Pad = al_wrap((xa_be_a64_align_up(al_len(Payload), 8) - al_len(Payload))),
                                                            Cm1_1 = begin
                                                                _Th1_8 = al_nth(2, St1_4),
                                                                _Th2_8 = xa_cmod_emit_data([50], _Th1_8),
                                                                _Th3_1 = xa_cmod_emit_data([0, Lbl_4], _Th2_8),
                                                                _Th4_1 = xa_cmod_emit_data([48, Payload], _Th3_1),
                                                                xa_cmod_emit_data([49, case (Pad > 0) of
    true -> Pad;
    false -> 1
end], _Th4_1)
                                                            end,
                                                            xa_be_a64_emit(['adr-lbl', Reg, Lbl_4], [al_nth(0, St1_4), al_nth(1, St1_4), Cm1_1]);
                                                            false -> case ((is_list(Payload) andalso Payload =/= []) orelse (is_tuple(Payload) andalso element(1, Payload) =:= al_vec)) of
                                                                true -> Lp_2 = xa_be_a64_new_data_lbl("xba_dr_", St),
                                                                Lbl_5 = al_car(Lp_2),
                                                                St1_5 = al_cdr(Lp_2),
                                                                Bs_1 = xa_be_a64_vec_to_list(Payload),
                                                                Cm1_2 = xa_be_a64_emit_byte_list_data(Bs_1, xa_cmod_emit_data([0, Lbl_5], xa_cmod_emit_data([50], al_nth(2, St1_5)))),
                                                                xa_be_a64_emit(['adr-lbl', Reg, Lbl_5], [al_nth(0, St1_5), al_nth(1, St1_5), Cm1_2]);
                                                                false -> xa_be_a64_emit([movz, Reg, 0, 0], St)
                                                            end
                                                        end
                                                    end;
                                                    false -> case (Kind =:= "symbol") of
                                                        true -> xa_be_a64_load_const_reg(['imm-sym', al_str(Payload)], Reg, BoxIntP, DataMap, St);
                                                        false -> case (Kind =:= "bigint") of
                                                            true -> Dec = case is_list(Payload) of
                                                                true -> Payload;
                                                                false -> number_to_string(Payload)
                                                            end,
                                                            Pair_3 = xa_cmod_intern_big(Dec, al_nth(2, St)),
                                                            Lbl_6 = xa_obj_sym("xbig_", al_car(Pair_3), al_cdr(Pair_3)),
                                                            St1_6 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_3)],
                                                            _Th1_9 = St1_6,
                                                            _Th2_9 = xa_be_a64_emit(['adr-lbl', Reg, Lbl_6], _Th1_9),
                                                            xa_be_a64_emit(['ldr-x', Reg, Reg, 0], _Th2_9);
                                                            false -> case (Kind =:= "f64") of
                                                                true -> S = case is_float(Payload) of
                                                                    true -> f64_to_str(Payload);
                                                                    false -> al_str(Payload)
                                                                end,
                                                                xa_be_a64_load_const_reg(['imm-f', S], Reg, BoxIntP, DataMap, St);
                                                                false -> case ((Kind =:= "u8-vec") orelse (Kind =:= "i32-vec") orelse (Kind =:= "i64-vec")) of
                                                                    true -> Lp_3 = xa_be_a64_new_data_lbl("xba_dtv_", St),
                                                                    Lbl_7 = al_car(Lp_3),
                                                                    St1_7 = al_cdr(Lp_3),
                                                                    Xs = case (Payload =:= nil orelse Payload =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_be_a64_vec_to_list(Payload)
                                                                    end,
                                                                    N_1 = xa_list_len(Xs),
                                                                    Knum = case (Kind =:= "u8-vec") of
                                                                        true -> 248;
                                                                        false -> case (Kind =:= "i32-vec") of
                                                                            true -> 184;
                                                                            false -> 136
                                                                        end
                                                                    end,
                                                                    Eb = case (Kind =:= "u8-vec") of
                                                                        true -> 1;
                                                                        false -> case (Kind =:= "i32-vec") of
                                                                            true -> 4;
                                                                            false -> 8
                                                                        end
                                                                    end,
                                                                    Aligned_1 = xa_be_a64_align_up((16 + (N_1 * Eb)), 8),
                                                                    Hdr_1 = (Knum + (Aligned_1 * 256)),
                                                                    Cm1_3 = begin
                                                                        _Th1_10 = al_nth(2, St1_7),
                                                                        _Th2_10 = xa_cmod_emit_data([50], _Th1_10),
                                                                        _Th3_2 = xa_cmod_emit_data([0, Lbl_7], _Th2_10),
                                                                        _Th4_2 = xa_cmod_emit_data([46, Hdr_1], _Th3_2),
                                                                        xa_cmod_emit_data([46, N_1], _Th4_2)
                                                                    end,
                                                                    _Th1_11 = case (Kind =:= "u8-vec") of
                                                                        true -> xa_be_a64_emit_byte_list_data(Xs, Cm1_3);
                                                                        false -> case (Kind =:= "i32-vec") of
                                                                            true -> xa_be_a64_emit_i32_list_data(Xs, Cm1_3);
                                                                            false -> xa_be_a64_emit_i64_list_data(Xs, Cm1_3)
                                                                        end
                                                                    end,
                                                                    _Th2_11 = [al_nth(0, St1_7), al_nth(1, St1_7), _Th1_11],
                                                                    _Th3_3 = xa_be_a64_emit(['adr-lbl', Reg, Lbl_7], _Th2_11),
                                                                    xa_be_a64_emit(['add-i', Reg, Reg, 5], _Th3_3);
                                                                    false -> case ((Kind =:= "pair") orelse (Kind =:= "vec") orelse (Kind =:= "map")) of
                                                                        true -> Qv = xa_be_a64_norm_qval(Payload),
                                                                        Pair_4 = xa_cmod_add_quote(Qv, al_nth(2, St)),
                                                                        Lbl_8 = xa_obj_sym("xq_", al_car(Pair_4), al_cdr(Pair_4)),
                                                                        St1_8 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_4)],
                                                                        _Th1_12 = St1_8,
                                                                        _Th2_12 = xa_be_a64_emit(['adr-lbl', Reg, Lbl_8], _Th1_12),
                                                                        xa_be_a64_emit(['ldr-x', Reg, Reg, 0], _Th2_12);
                                                                        false -> xa_be_a64_emit([movz, Reg, 7, 0], St)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                end;
                                false -> xa_be_a64_emit([movz, Reg, 7, 0], St)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Look up an AIR vreg's RA location and resolve it to a concrete AArch64 operand.
xa_be_a64_vreg_loc(Vname, LocMap, Vmap, Fr) ->
    Vid = xa_sb_get_val(Vname, Vmap),
    case (Vid =:= nil orelse Vid =:= []) of
        true -> error(("Unknown AIR vreg: " ++ Vname));
        false ->
            Loc = xa_sb_get_val(Vid, LocMap),
            case (Loc =:= nil orelse Loc =:= []) of
                true -> error(("Unallocated AIR vreg: " ++ Vname));
                false ->
                    Rep = xa_sb_get_val(Vid, xa_be_a64_fr_vrep_m(Fr)),
                    SimdP = ((not (Rep =:= nil orelse Rep =:= [])) andalso (Rep =:= "simd")),
                    xa_be_a64_resolve_loc_typed(Loc, SimdP, Fr)
            end
    end.

%% Load either a vreg or a constant AIR operand into target GPR `reg`.
xa_be_a64_load_op_gpr(Op, Reg, LocMap, Vmap, Fr, BoxIntP, DataMap, St) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_a64_load_gpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr), Reg, St);
        false -> xa_be_a64_load_const_reg(Op, Reg, BoxIntP, DataMap, St)
    end.

%% Load a vreg or constant AIR operand into FPR `freg`, using `tmp-gpr` to stage constant bit patterns.
xa_be_a64_load_op_fpr_with_tmp(Op, Freg, TmpGpr, LocMap, Vmap, Fr, DataMap, St) ->
    Tag = xa_air_v_op_tag(Op),
    case (Tag =:= var) of
        true -> xa_be_a64_load_fpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr), Freg, Fr, St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_a64_load_const_reg(Op, TmpGpr, nil, DataMap, _Th1),
            xa_be_a64_emit(['fmov-dx', Freg, TmpGpr], _Th2)
    end.

%% Load a vreg or constant AIR operand into FPR `freg` using default scratch `x16`.
xa_be_a64_load_op_fpr(Op, Freg, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_a64_load_op_fpr_with_tmp(Op, Freg, 16, LocMap, Vmap, Fr, DataMap, St).

%% Materialize a constant AIR operand into a GPR or memory destination (routing mem stores through `x16`).
xa_be_a64_store_const_xloc(DstXloc, Op, BoxIntP, DataMap, St) ->
    case (al_car(DstXloc) =:= gpr) of
        true -> xa_be_a64_load_const_reg(Op, al_cdr(DstXloc), BoxIntP, DataMap, St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_a64_load_const_reg(Op, 16, BoxIntP, DataMap, _Th1),
            xa_be_a64_store_gpr(DstXloc, 16, _Th2)
    end.

%% Move any AIR operand (vreg or constant) into any resolved AArch64 destination.
xa_be_a64_move_op_to_xloc(DstXloc, Op, LocMap, Vmap, Fr, BoxIntP, DataMap, St) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> Sloc = xa_be_a64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr),
        xa_be_a64_mov_xloc(DstXloc, Sloc, Fr, St);
        false -> case (al_car(DstXloc) =:= fpr) of
            true -> xa_be_a64_load_op_fpr(Op, al_cdr(DstXloc), LocMap, Vmap, Fr, DataMap, St);
            false -> xa_be_a64_store_const_xloc(DstXloc, Op, BoxIntP, DataMap, St)
        end
    end.

%% Bundle per-instruction AArch64 RA use-constraint parameters (op name, arg/ret regs, FP regs, call flag).
xa_be_a64_mir_mk_use_cfg(Opstr, Target, FixedCallP, RetP) ->
    ArgRegs = case al_truthy(RetP) of
        true -> xa_air_ra_tgt_rets(Target);
        false -> xa_air_ra_tgt_args(Target)
    end,
    [Opstr, ArgRegs, xa_air_ra_tgt_fp(Target), FixedCallP].

%% Translate AIR operand uses into AArch64 RA constraints (x0..x7 / d0..d7 for calls/rets,
%% x0..x2 for memcpy/memset, x8+x0..x5 for Linux AArch64 syscalls), relaxing duplicate fixed vreg uses.
xa_be_a64_mir_add_uses_raw(RawArgs, RawIdx, Vmap, VrepM, Ucfg, Gidx, Fidx, FixedSeen, Acc) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(RawArgs),
            case (not (xa_air_v_op_tag(A) =:= var)) of
                true -> xa_be_a64_mir_add_uses_raw(al_cdr(RawArgs), al_wrap((RawIdx + 1)), Vmap, VrepM, Ucfg, Gidx, Fidx, FixedSeen, Acc);
                false ->
                    Vid = xa_sb_get_val(xa_air_v_op_arg1(A), Vmap),
                    case (Vid =:= nil orelse Vid =:= []) of
                        true -> xa_be_a64_mir_add_uses_raw(al_cdr(RawArgs), al_wrap((RawIdx + 1)), Vmap, VrepM, Ucfg, Gidx, Fidx, FixedSeen, Acc);
                        false ->
                            Rh = xa_sb_get_val(Vid, VrepM),
                            Rep = case (Rh =:= nil orelse Rh =:= []) of
                                true -> "val";
                                false -> Rh
                            end,
                            Rk = xa_air_ra_rep_kind(Rep),
                            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
                            Opstr = al_nth(0, Ucfg),
                            Targs = al_nth(1, Ucfg),
                            Tfp = al_nth(2, Ucfg),
                            FixedCallP = al_nth(3, Ucfg),
                            MemcpyP = ((Opstr =:= "l.memcpy") orelse (Opstr =:= "l.memset")),
                            SysP = (Opstr =:= "l.sys"),
                            ConRaw = case al_truthy(FixedCallP) of
                                true -> case al_truthy(FpOrSimd) of
                                    true -> case (Fidx < 8) of
                                        true -> [fixed, al_nth(Fidx, Tfp)];
                                        false -> fp
                                    end;
                                    false -> case (Gidx < xa_list_len(Targs)) of
                                        true -> [fixed, al_nth(Gidx, Targs)];
                                        false -> any
                                    end
                                end;
                                false -> case (al_truthy(MemcpyP) andalso (RawIdx < 3)) of
                                    true -> [fixed, al_nth(RawIdx, ["x0", "x1", "x2"])];
                                    false -> case (al_truthy(SysP) andalso (RawIdx < 7)) of
                                        true -> [fixed, al_nth(RawIdx, ["x8", "x0", "x1", "x2", "x3", "x4", "x5"])];
                                        false -> case al_truthy(FpOrSimd) of
                                            true -> fp;
                                            false -> any
                                        end
                                    end
                                end
                            end,
                            IsFixed = ((is_list(ConRaw) andalso ConRaw =/= []) andalso (al_car(ConRaw) =:= fixed)),
                            DupFixed = case al_truthy(IsFixed) of true -> xa_sb_has_p(Vid, FixedSeen); false -> nil end,
                            Con = case al_truthy(DupFixed) of
                                true ->
                                    case al_truthy(FpOrSimd) of
                                        true -> fp;
                                        false -> any
                                    end;
                                false -> ConRaw
                            end,
                            Fseen1 = case (al_truthy(IsFixed) andalso (not al_truthy(DupFixed))) of
                                true -> xa_sb_put(Vid, true, FixedSeen);
                                false -> FixedSeen
                            end,
                            Gidx1 = case (al_truthy(FixedCallP) andalso (not al_truthy(FpOrSimd))) of
                                true -> al_wrap((Gidx + 1));
                                false -> Gidx
                            end,
                            Fidx1 = case (al_truthy(FixedCallP) andalso al_truthy(FpOrSimd)) of
                                true -> al_wrap((Fidx + 1));
                                false -> Fidx
                            end,
                            xa_be_a64_mir_add_uses_raw(al_cdr(RawArgs), al_wrap((RawIdx + 1)), Vmap, VrepM, Ucfg, Gidx1, Fidx1, Fseen1, [xa_air_ra_mk_use(Vid, Con) | Acc])
                    end
            end
    end.

%% Attach AArch64 RA definition constraints (x0 for `l.sys`, x0..x7 / d0..d7 for calls/rets) to instruction defs.
xa_be_a64_mir_build_defs(Dvids, Idx, VrepM, Opstr, Target, CallP, RetP, Gidx, Fidx, Acc) ->
    case (Dvids =:= nil orelse Dvids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Dvids),
            Rh = xa_sb_get_val(Vid, VrepM),
            Rep = case (Rh =:= nil orelse Rh =:= []) of
                true -> "val";
                false -> Rh
            end,
            Rk = xa_air_ra_rep_kind(Rep),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            Trets = xa_air_ra_tgt_rets(Target),
            Tfp = xa_air_ra_tgt_fp(Target),
            SysP = (Opstr =:= "l.sys"),
            Con = case ((Idx =:= 0) andalso al_truthy(SysP)) of
                true -> [fixed, "x0"];
                false -> case (al_truthy(CallP) orelse al_truthy(RetP)) of
                    true -> case al_truthy(FpOrSimd) of
                        true -> case (Fidx < 8) of
                            true -> [fixed, al_nth(Fidx, Tfp)];
                            false -> fp
                        end;
                        false -> case (Gidx < xa_list_len(Trets)) of
                            true -> [fixed, al_nth(Gidx, Trets)];
                            false -> any
                        end
                    end;
                    false -> case al_truthy(FpOrSimd) of
                        true -> fp;
                        false -> any
                    end
                end
            end,
            Gidx1 = case ((al_truthy(CallP) orelse al_truthy(RetP)) andalso (not al_truthy(FpOrSimd))) of
                true -> al_wrap((Gidx + 1));
                false -> Gidx
            end,
            Fidx1 = case ((al_truthy(CallP) orelse al_truthy(RetP)) andalso al_truthy(FpOrSimd)) of
                true -> al_wrap((Fidx + 1));
                false -> Fidx
            end,
            xa_be_a64_mir_build_defs(al_cdr(Dvids), al_wrap((Idx + 1)), VrepM, Opstr, Target, CallP, RetP, Gidx1, Fidx1, [xa_air_ra_mk_def(Vid, Con) | Acc])
    end.

%% Lower one AIR instruction into an RA MIR instruction with safepoint/call/arena/catch flags and clobbers.
xa_be_a64_mir_inst(Ins, Vmap, VrepM, Target, AllCallerClobs) ->
    Opstr = al_str(xa_air_inst_op(Ins)),
    RawArgs = xa_air_inst_args(Ins),
    DefVids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(Ins), Vmap, nil),
    Attrs = xa_air_inst_attrs(Ins),
    CallP = xa_air_v_any_call_op_p(Opstr),
    CloCallP = ((Opstr =:= "call.clo") orelse (Opstr =:= "h.mv.call")),
    RtCallP = (Opstr =:= "call.rt"),
    RtAbi = case al_truthy(RtCallP) of
        true -> xa_be_a64_rt_abi(xa_air_v_callee_name(RawArgs));
        false -> nil
    end,
    RtGcP = case (RtAbi =:= nil orelse RtAbi =:= []) of
        true -> true;
        false -> al_nth(3, RtAbi)
    end,
    NgAttr = xa_air_v_get_attr(Attrs, "nogc"),
    Aeres = xa_air_v_attr_eff_mask(Attrs, 0, nil),
    NogcCallP = case al_truthy(RtCallP) of true -> (((not al_truthy(RtGcP)) orelse ((not (NgAttr =:= nil orelse NgAttr =:= [])) andalso (not al_null(al_cdr(NgAttr))) andalso ((al_cdr(Aeres) band 28) =:= 0))) andalso al_null(xa_air_v_has_attr_p(Attrs, "safepoint"))); false -> nil end,
    ArenaEnterP = (Opstr =:= "h.arena.enter"),
    ArenaExitP = (Opstr =:= "h.arena.exit"),
    CatchEnterP = (Opstr =:= "h.catch.enter"),
    CatchExitP = (Opstr =:= "h.catch.exit"),
    AllocP = ((Opstr =:= "l.alloc") orelse (Opstr =:= "l.alloc.fill")),
    CloNewSpP = ((Opstr =:= "h.clo.new") andalso (xa_list_len(RawArgs) > 1)),
    SafepointP = case case al_truthy(CallP) of true -> (not al_truthy(NogcCallP)); false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case ArenaExitP of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case CatchEnterP of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case AllocP of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case CloNewSpP of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> xa_air_ra_bridge_is_h_gc_op_p(Opstr) end end end end end,
    F0 = case al_truthy(SafepointP) of
        true -> 1;
        false -> 0
    end,
    F1 = case al_truthy(CallP) of
        true -> (F0 bor 2);
        false -> F0
    end,
    F4 = case al_truthy(ArenaEnterP) of
        true -> (F1 bor 16);
        false -> F1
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
    WbP = (Opstr =:= "l.store.wb"),
    MemsetP = (Opstr =:= "l.memset"),
    MemcpyP = (Opstr =:= "l.memcpy"),
    Clobbers = case (al_truthy(CallP) orelse al_truthy(ArenaExitP) orelse al_truthy(SafepointP) orelse al_truthy(ArenaEnterP) orelse al_truthy(WbP) orelse al_truthy(MemsetP)) of
        true -> AllCallerClobs;
        false -> case (Opstr =:= "l.sys") of
            true -> ["x0", "x1", "x2", "x3", "x4", "x5", "x8"];
            false -> case al_truthy(MemcpyP) of
                true -> ["x0", "x1", "x2", "x3"];
                false -> nil
            end
        end
    end,
    VarRtP = case al_truthy(RtCallP) of true -> case (is_list(RawArgs) andalso RawArgs =/= []) of true -> xa_be_a64_rt_variadic_p(xa_air_v_callee_name(RawArgs)); false -> nil end; false -> nil end,
    FixedCallP = case al_truthy(CallP) of true -> ((not al_truthy(CloCallP)) andalso (not al_truthy(VarRtP))); false -> nil end,
    Ucfg = xa_be_a64_mir_mk_use_cfg(Opstr, Target, FixedCallP, nil),
    Uses = xa_be_a64_mir_add_uses_raw(RawArgs, 0, Vmap, VrepM, Ucfg, 0, 0, #{}, nil),
    Defs = case (Opstr =:= "l.clo.self") of
        true -> nil;
        false -> xa_be_a64_mir_build_defs(DefVids, 0, VrepM, Opstr, Target, CallP, nil, 0, 0, nil)
    end,
    xa_air_ra_mk_minst(Opstr, Uses, Defs, Clobbers, Flags).

%% Collect `l.clo.self` destination vreg ids in one block so closure-self is captured from `x9` at entry.
xa_be_a64_collect_clo_self_insts(Insts, I, N, Vmap, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            case (al_str(xa_air_inst_op(Ins)) =:= "l.clo.self") of
                true ->
                    Dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(Ins), Vmap, nil),
                    xa_be_a64_collect_clo_self_insts(Insts, al_wrap((I + 1)), N, Vmap, xa_rev_prepend(Dvids, Acc));
                false -> xa_be_a64_collect_clo_self_insts(Insts, al_wrap((I + 1)), N, Vmap, Acc)
            end
    end.

%% Scan all blocks for `l.clo.self` destinations to attach them to the entry block's live parameters.
xa_be_a64_collect_clo_self_blks(Blocks, I, N, Vmap, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Insts = xa_air_blk_insts(Blk),
            Acc1 = xa_be_a64_collect_clo_self_insts(Insts, 0, xa_air_v_ninsts(Insts), Vmap, Acc),
            xa_be_a64_collect_clo_self_blks(Blocks, al_wrap((I + 1)), N, Vmap, Acc1)
    end.

%% Lower a block's AIR instructions into a list of RA MIR instructions.
xa_be_a64_mir_insts_loop(Insts, I, N, Vmap, VrepM, Target, AllCallerClobs, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_be_a64_mir_insts_loop(Insts, al_wrap((I + 1)), N, Vmap, VrepM, Target, AllCallerClobs, [xa_be_a64_mir_inst(xa_air_v_inst_at(Insts, I), Vmap, VrepM, Target, AllCallerClobs) | Acc])
    end.

%% Lower all AIR blocks and terminators into RA MIR blocks, marking frame-retaining tailcalls
%% (`tailcall.clo`, variadic `tailcall.rt`) as safepoints and attaching abnormal catch edges.
xa_be_a64_mir_blocks_loop(Blocks, I, N, Bmap, Bpvids, Vmap, VrepM, AbnEdgesM, Target, AllCallerClobs, CloSelfVids, BlkAcc, SpP, CatchP) ->
    case (I >= N) of
        true -> [xa_air_list_to_vec(lists:reverse(BlkAcc)), SpP, CatchP];
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Bname = xa_air_blk_name(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            ColdP = xa_air_v_has_attr_p(Battrs, "cold"),
            HandlerP = xa_air_v_has_attr_p(Battrs, "handler"),
            Params0 = al_at(Bpvids, I),
            Params = case ((I =:= 0) andalso (is_list(CloSelfVids) andalso CloSelfVids =/= [])) of
                true -> xa_append_fast(Params0, CloSelfVids);
                false -> Params0
            end,
            Insts = xa_air_blk_insts(Blk),
            MinstsBody = xa_be_a64_mir_insts_loop(Insts, 0, xa_air_v_ninsts(Insts), Vmap, VrepM, Target, AllCallerClobs, nil),
            Tm = xa_air_blk_term(Blk),
            TmOp = al_str(xa_air_term_op(Tm)),
            TmArgs = xa_air_term_args(Tm),
            TcallP = xa_air_v_tailcall_op_p(TmOp),
            CloTcallP = (TmOp =:= "tailcall.clo"),
            RetP = (TmOp =:= "ret"),
            CretP = (TmOp =:= "h.catch-ret"),
            UserTrapP = ((TmOp =:= "trap") andalso (is_list(TmArgs) andalso TmArgs =/= []) andalso (al_str(xa_air_v_op_arg1(al_car(TmArgs))) =:= "user")),
            VarTrtP = case (TmOp =:= "tailcall.rt") of true -> case (is_list(TmArgs) andalso TmArgs =/= []) of true -> xa_be_a64_rt_variadic_p(xa_air_v_callee_name(TmArgs)); false -> nil end; false -> nil end,
            TmFixedCallP = case (al_truthy(RetP) orelse al_truthy(TcallP)) of true -> ((not al_truthy(CloTcallP)) andalso (not al_truthy(VarTrtP))); false -> nil end,
            TmUcfg = xa_be_a64_mir_mk_use_cfg(TmOp, Target, TmFixedCallP, RetP),
            TmUses = xa_be_a64_mir_add_uses_raw(TmArgs, 0, Vmap, VrepM, TmUcfg, 0, 0, #{}, nil),
            TmFlags = (case al_truthy(TcallP) of
    true -> 2;
    false -> 0
end bor case (al_truthy(CloTcallP) orelse al_truthy(VarTrtP) orelse al_truthy(CretP) orelse al_truthy(UserTrapP)) of
    true -> 1;
    false -> 0
end),
            TmMinst = xa_air_ra_mk_minst(TmOp, TmUses, nil, nil, TmFlags),
            Minsts = xa_append_fast(MinstsBody, [TmMinst]),
            HcaseRefs = xa_air_ra_bridge_hcase_refs_insts(Insts, 0, xa_air_v_ninsts(Insts), Bmap, Bpvids, Vmap, nil, nil),
            Trefs = xa_air_ra_bridge_blk_refs_loop(TmArgs, Bmap, Bpvids, Vmap, nil, nil),
            AbnSuccs = xa_sb_get_val(I, AbnEdgesM),
            Succs = xa_air_ra_iset_from_list(xa_append_fast(AbnSuccs, xa_append_fast(al_car(HcaseRefs), al_car(Trefs)))),
            Ecs = xa_append_fast(al_cdr(HcaseRefs), al_cdr(Trefs)),
            BlkCatch = case HandlerP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xa_air_ra_bridge_any_flag_p(Minsts, 64) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case xa_air_ra_bridge_any_flag_p(Minsts, 128) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> CretP end end end,
            BlkSp = case BlkCatch of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xa_air_ra_bridge_any_flag_p(Minsts, 1) end,
            Mblk = xa_air_ra_mk_mblk_h(I, Bname, ColdP, HandlerP, Params, Minsts, Succs, Ecs),
            xa_be_a64_mir_blocks_loop(Blocks, al_wrap((I + 1)), N, Bmap, Bpvids, Vmap, VrepM, AbnEdgesM, Target, AllCallerClobs, CloSelfVids, [Mblk | BlkAcc], case SpP of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> BlkSp end, case CatchP of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> BlkCatch end)
    end.

%% Fast pre-check for any `handler` block so catch-reachability worklist is skipped in non-catching functions.
xa_be_a64_any_handler_blk_p(Blocks, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(xa_air_v_blk_at(Blocks, I)), "handler")) of
            true -> true;
            false -> xa_be_a64_any_handler_blk_p(Blocks, al_wrap((I + 1)), N)
        end
    end.

%% Build the AArch64 MIR function, vreg/block maps, representation map, and closure-self vregs for RA.
xa_be_a64_build_mir(AirFn, Target) ->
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
    CloSelfVids = xa_be_a64_collect_clo_self_blks(Blocks, 0, Nblks, Vmap, nil),
    AbnEdgesM = case ((Nblks =:= 0) orelse (not al_truthy(xa_be_a64_any_handler_blk_p(Blocks, 0, Nblks)))) of
        true -> #{};
        false -> xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, [nil]), xa_sb_put(0, true, #{}), Blocks, Bmap, xa_sb_put(0, nil, #{}), #{})
    end,
    AllCallerClobs = xa_append_fast(xa_air_ra_tgt_scratch(Target), xa_air_ra_tgt_fp(Target)),
    Bres = xa_be_a64_mir_blocks_loop(Blocks, 0, Nblks, Bmap, Bpvids, Vmap, VrepM, AbnEdgesM, Target, AllCallerClobs, CloSelfVids, nil, nil, nil),
    [xa_air_ra_mk_mfn(xa_air_fn_name(AirFn), Vregs, al_nth(0, Bres), al_nth(1, Bres), al_nth(2, Bres), xa_air_fn_attrs(AirFn)), Vmap, VrepM, Bmap, CloSelfVids].

%% Save callee-saved root GPRs into counted GC slots, pairing adjacent slots into `stp-off` when in simm7 range.
xa_be_a64_save_regs_onto_gc(Regs, Idx, St) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> St;
        false ->
            Rid0 = xa_be_a64_gpr_id(al_car(Regs)),
            Off0 = xa_be_a64_gc_slot_off(Idx),
            case al_pairp(al_cdr(Regs)) of
                true ->
                    Rid1 = xa_be_a64_gpr_id(al_car(al_cdr(Regs))),
                    Off1 = xa_be_a64_gc_slot_off(al_wrap((Idx + 1))),
                    case ((Off1 >= -512) andalso (Off1 =< 504) andalso ((Off1 band 7) =:= 0)) of
                        true -> xa_be_a64_save_regs_onto_gc(al_cdr(al_cdr(Regs)), al_wrap((Idx + 2)), xa_be_a64_emit(['stp-off', Rid1, Rid0, 29, al_div(Off1, 8)], St));
                        false -> xa_be_a64_save_regs_onto_gc(al_cdr(Regs), al_wrap((Idx + 1)), xa_be_a64_emit_store_off(x, Rid0, 29, Off0, 17, St))
                    end;
                false -> xa_be_a64_save_regs_onto_gc(al_cdr(Regs), al_wrap((Idx + 1)), xa_be_a64_emit_store_off(x, Rid0, 29, Off0, 17, St))
            end
    end.

%% Zero-initialize remaining counted GC slots with tagged nil (`x16 = 7`), pairing adjacent stores via `stp-off`.
xa_be_a64_init_nil_slots_loop(Idx, Lim, St) ->
    case (Idx >= Lim) of
        true -> St;
        false -> case (al_wrap((Idx + 1)) < Lim) of
            true -> Off1 = xa_be_a64_gc_slot_off(al_wrap((Idx + 1))),
            case ((Off1 >= -512) andalso (Off1 =< 504) andalso ((Off1 band 7) =:= 0)) of
                true -> xa_be_a64_init_nil_slots_loop(al_wrap((Idx + 2)), Lim, xa_be_a64_emit(['stp-off', 16, 16, 29, al_div(Off1, 8)], St));
                false -> xa_be_a64_init_nil_slots_loop(al_wrap((Idx + 1)), Lim, xa_be_a64_emit_store_off(x, 16, 29, xa_be_a64_gc_slot_off(Idx), 17, St))
            end;
            false -> xa_be_a64_init_nil_slots_loop(al_wrap((Idx + 1)), Lim, xa_be_a64_emit_store_off(x, 16, 29, xa_be_a64_gc_slot_off(Idx), 17, St))
        end
    end.

%% Save raw callee-saved GPRs or FPRs to their frame slots, pairing adjacent GPRs into `stp-off` when in range.
xa_be_a64_save_raw_pairs(Wk, Pairs, St) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> St;
        false ->
            P0 = al_car(Pairs),
            R0 = case (Wk =:= d) of
                true -> xa_be_a64_fpr_id(al_car(P0));
                false -> xa_be_a64_gpr_id(al_car(P0))
            end,
            Off0 = al_cdr(P0),
            case ((Wk =:= x) andalso al_pairp(al_cdr(Pairs))) of
                true ->
                    P1 = al_car(al_cdr(Pairs)),
                    R1 = xa_be_a64_gpr_id(al_car(P1)),
                    Off1 = al_cdr(P1),
                    case ((Off1 =:= al_wrap((Off0 - 8))) andalso (Off1 >= -512) andalso (Off1 =< 504) andalso ((Off1 band 7) =:= 0)) of
                        true -> xa_be_a64_save_raw_pairs(Wk, al_cdr(al_cdr(Pairs)), xa_be_a64_emit(['stp-off', R1, R0, 29, al_div(Off1, 8)], St));
                        false -> xa_be_a64_save_raw_pairs(Wk, al_cdr(Pairs), xa_be_a64_emit_store_off(Wk, R0, 29, Off0, 17, St))
                    end;
                false -> xa_be_a64_save_raw_pairs(Wk, al_cdr(Pairs), xa_be_a64_emit_store_off(Wk, R0, 29, Off0, 17, St))
            end
    end.

%% Restore callee-saved root GPRs from counted GC slots, pairing adjacent loads into `ldp-off` when safe.
xa_be_a64_restore_roots_counted(Regs, Idx, St) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> St;
        false ->
            Rid0 = xa_be_a64_gpr_id(al_car(Regs)),
            Off0 = xa_be_a64_gc_slot_off(Idx),
            case al_pairp(al_cdr(Regs)) of
                true ->
                    Rid1 = xa_be_a64_gpr_id(al_car(al_cdr(Regs))),
                    Off1 = xa_be_a64_gc_slot_off(al_wrap((Idx + 1))),
                    case ((not (Rid0 =:= Rid1)) andalso (Off1 >= -512) andalso (Off1 =< 504) andalso ((Off1 band 7) =:= 0)) of
                        true -> xa_be_a64_restore_roots_counted(al_cdr(al_cdr(Regs)), al_wrap((Idx + 2)), xa_be_a64_emit(['ldp-off', Rid1, Rid0, 29, al_div(Off1, 8)], St));
                        false -> xa_be_a64_restore_roots_counted(al_cdr(Regs), al_wrap((Idx + 1)), xa_be_a64_emit_load_off(x, Rid0, 29, Off0, 17, St))
                    end;
                false -> xa_be_a64_restore_roots_counted(al_cdr(Regs), al_wrap((Idx + 1)), xa_be_a64_emit_load_off(x, Rid0, 29, Off0, 17, St))
            end
    end.

%% Restore raw callee-saved GPRs or FPRs from their frame slots, pairing adjacent GPR loads via `ldp-off`.
xa_be_a64_restore_raw_pairs(Wk, Pairs, St) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> St;
        false ->
            P0 = al_car(Pairs),
            R0 = case (Wk =:= d) of
                true -> xa_be_a64_fpr_id(al_car(P0));
                false -> xa_be_a64_gpr_id(al_car(P0))
            end,
            Off0 = al_cdr(P0),
            case ((Wk =:= x) andalso al_pairp(al_cdr(Pairs))) of
                true ->
                    P1 = al_car(al_cdr(Pairs)),
                    R1 = xa_be_a64_gpr_id(al_car(P1)),
                    Off1 = al_cdr(P1),
                    case ((not (R0 =:= R1)) andalso (Off1 =:= al_wrap((Off0 - 8))) andalso (Off1 >= -512) andalso (Off1 =< 504) andalso ((Off1 band 7) =:= 0)) of
                        true -> xa_be_a64_restore_raw_pairs(Wk, al_cdr(al_cdr(Pairs)), xa_be_a64_emit(['ldp-off', R1, R0, 29, al_div(Off1, 8)], St));
                        false -> xa_be_a64_restore_raw_pairs(Wk, al_cdr(Pairs), xa_be_a64_emit_load_off(Wk, R0, 29, Off0, 17, St))
                    end;
                false -> xa_be_a64_restore_raw_pairs(Wk, al_cdr(Pairs), xa_be_a64_emit_load_off(Wk, R0, 29, Off0, 17, St))
            end
    end.

%% When `(prof-fid N)` is set, increment `xpc_N_c` and record entry `CNTVCT_EL0` counter in the frame.
xa_be_a64_emit_prof_entry(Fr, St) ->
    Fid = xa_be_a64_fr_prof_fid(Fr),
    case (Fid =:= nil orelse Fid =:= []) of
        true -> St;
        false ->
            Clbl = ("xpc_" ++ al_str(Fid) ++ "_c"),
            Poff = xa_be_a64_fr_prof_off(Fr),
            _Th1 = St,
            _Th2 = xa_be_a64_emit(['adr-lbl', 16, Clbl], _Th1),
            _Th3 = xa_be_a64_emit(['ldr-x', 17, 16, 0], _Th2),
            _Th4 = xa_be_a64_emit(['add-i', 17, 17, 1], _Th3),
            _Th5 = xa_be_a64_emit(['str-x', 17, 16, 0], _Th4),
            _Th6 = xa_be_a64_emit(['mrs-cntvct', 16], _Th5),
            xa_be_a64_emit_store_off(x, 16, 29, Poff, 17, _Th6)
    end.

%% When `(prof-fid N)` is set, add elapsed `CNTVCT_EL0` ticks since entry into `xpc_N_t`.
xa_be_a64_emit_prof_exit(Fr, St) ->
    Fid = xa_be_a64_fr_prof_fid(Fr),
    case (Fid =:= nil orelse Fid =:= []) of
        true -> St;
        false ->
            Tlbl = ("xpc_" ++ al_str(Fid) ++ "_t"),
            Poff = xa_be_a64_fr_prof_off(Fr),
            T0 = xa_be_a64_pick_gpr_temp(nil),
            _Th1 = St,
            _Th2 = xa_be_a64_emit(['sub-i', 31, 31, 16], _Th1),
            _Th3 = xa_be_a64_emit(['str-x', T0, 31, 0], _Th2),
            _Th4 = xa_be_a64_emit(['mrs-cntvct', 16], _Th3),
            _Th5 = xa_be_a64_emit_load_off(x, T0, 29, Poff, 17, _Th4),
            _Th6 = xa_be_a64_emit(['sub-r', 16, 16, T0], _Th5),
            _Th7 = xa_be_a64_emit(['adr-lbl', T0, Tlbl], _Th6),
            _Th8 = xa_be_a64_emit(['ldr-x', 17, T0, 0], _Th7),
            _Th9 = xa_be_a64_emit(['add-r', 16, 16, 17], _Th8),
            _Th10 = xa_be_a64_emit(['str-x', 16, T0, 0], _Th9),
            _Th11 = xa_be_a64_emit(['ldr-x', T0, 31, 0], _Th10),
            xa_be_a64_emit(['add-i', 31, 31, 16], _Th11)
    end.

%% Flatten string/symbol/list entry alias specs into assembly label names.
xa_be_a64_collect_entry_names(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            case is_list(X) of
                true -> xa_be_a64_collect_entry_names(al_cdr(Xs), [X | Acc]);
                false -> case is_atom(X) of
                    true -> xa_be_a64_collect_entry_names(al_cdr(Xs), [symbol_to_string(X) | Acc]);
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> case al_truthy(xa_air_proper_list_p(X)) of
                            true -> xa_be_a64_collect_entry_names(xa_append_fast(X, al_cdr(Xs)), Acc);
                            false -> xa_be_a64_collect_entry_names(al_cdr(Xs), Acc)
                        end;
                        false -> xa_be_a64_collect_entry_names(al_cdr(Xs), Acc)
                    end
                end
            end
    end.

%% Extract additional public entry labels declared via `(entry ...)` function attributes.
xa_be_a64_fn_entry_aliases(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Attrs),
            case ((is_list(It) andalso It =/= []) andalso (al_str(al_car(It)) =:= "entry") andalso al_pairp(al_cdr(It))) of
                true -> xa_be_a64_fn_entry_aliases(al_cdr(Attrs), xa_be_a64_collect_entry_names(al_cdr(It), Acc));
                false -> xa_be_a64_fn_entry_aliases(al_cdr(Attrs), Acc)
            end
    end.

%% Emit label definitions for all extra function entry aliases.
xa_be_a64_emit_entry_aliases(Aliases, St) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> St;
        false -> xa_be_a64_emit_entry_aliases(al_cdr(Aliases), xa_be_a64_emit([lbl, al_car(Aliases)], St))
    end.

%% Emit `sp -= nbytes` using imm12, shifted imm12 (`sub-i12`), or `imm64 + sub-ext` for large frames.
xa_be_a64_sub_sp(Nbytes, St) ->
    case (Nbytes =< 0) of
        true -> St;
        false -> case (Nbytes =< 4095) of
            true -> xa_be_a64_emit(['sub-i', 31, 31, Nbytes], St);
            false -> case ((Nbytes =< 16773120) andalso (al_mod(Nbytes, 4096) =:= 0)) of
                true -> xa_be_a64_emit(['sub-i12', 31, 31, al_div(Nbytes, 4096)], St);
                false -> _Th1 = St,
                _Th2 = xa_be_a64_emit_imm64(16, Nbytes, _Th1),
                xa_be_a64_emit(['sub-ext', 31, 31, 16], _Th2)
            end
        end
    end.

%% Emit a sandbox fuel decrement on `[x28 + 328]`, trapping to `rt_sandbox_fuel_err` when negative.
xa_be_a64_emit_sb_fuel(St) ->
    _Th1 = St,
    _Th2 = xa_be_a64_emit(['ldr-x', 16, 28, 328], _Th1),
    _Th3 = xa_be_a64_emit(['subs-i', 16, 16, 1], _Th2),
    _Th4 = xa_be_a64_emit(['str-x', 16, 28, 328], _Th3),
    xa_be_a64_emit([bcond, "lt", "rt_sandbox_fuel_err"], _Th4).

%% Emit AArch64 function prologue: entry label(s), `[x28 + 504]` stack guard, optional sandbox fuel check,
%% counted/uncounted/frameless `stp x29, x30` setup, `[x29 - 8]` GC header, callee saves, and profiler hook.
xa_be_a64_emit_prologue_opts(FnLbl, Aliases, NoguardP, Fr, St) ->
    CountedP = xa_be_a64_fr_counted_p(Fr),
    FramelessP = xa_be_a64_fr_frameless_p(Fr),
    NTot = xa_be_a64_fr_n_tot(Fr),
    SavedRoots = xa_be_a64_fr_saved_roots(Fr),
    KRoots = xa_list_len(SavedRoots),
    TotBelow = xa_be_a64_fr_tot_below(Fr),
    SbP = case (not al_truthy(NoguardP)) of true -> xa_cmod_sandbox_p(al_nth(2, St)); false -> nil end,
    _SbFchk = case (al_truthy(SbP) andalso (TotBelow > 32768)) of
        true -> error("Sandbox frame size limit exceeded");
        false -> true
    end,
    St0 = xa_be_a64_emit_entry_aliases(Aliases, xa_be_a64_emit([lbl, FnLbl], St)),
    St1a = case al_truthy(NoguardP) of
        true -> St0;
        false ->
            _Th1 = St0,
            _Th2 = xa_be_a64_emit(['ldr-x', 16, 28, 504], _Th1),
            _Th3 = xa_be_a64_emit(['cmp-sp', 31, 16], _Th2),
            xa_be_a64_emit([bcond, "ls", "rt_sb_stack_err"], _Th3)
    end,
    St1 = case al_truthy(SbP) of
        true -> xa_be_a64_emit_sb_fuel(St1a);
        false -> St1a
    end,
    case al_truthy(FramelessP) of
        true -> St1;
        false ->
            St2 = begin
                _Th1_1 = St1,
                _Th2_1 = xa_be_a64_emit(['stp-pre', 29, 30, 31, -2], _Th1_1),
                _Th3_1 = xa_be_a64_emit(['mov-rr', 29, 31], _Th2_1),
                _Th4 = xa_be_a64_sub_sp(TotBelow, _Th3_1),
                _Th5 = xa_be_a64_emit_imm64(16, case al_truthy(CountedP) of
    true -> NTot;
    false -> 0
end, _Th4),
                xa_be_a64_emit(['stur-x', 16, 29, -8], _Th5)
            end,
            St3 = case al_truthy(CountedP) of
                true ->
                    S3a = xa_be_a64_save_regs_onto_gc(SavedRoots, 0, St2),
                    case (NTot > KRoots) of
                        true ->
                            _Th1_2 = S3a,
                            _Th2_2 = xa_be_a64_emit([movz, 16, 7, 0], _Th1_2),
                            xa_be_a64_init_nil_slots_loop(KRoots, NTot, _Th2_2);
                        false -> S3a
                    end;
                false -> xa_be_a64_save_raw_pairs(x, xa_be_a64_fr_saved_raw_offs(Fr), St2)
            end,
            _Th1_3 = St3,
            _Th2_3 = xa_be_a64_save_raw_pairs(x, xa_be_a64_fr_saved_rawsave(Fr), _Th1_3),
            _Th3_2 = xa_be_a64_save_raw_pairs(d, xa_be_a64_fr_saved_fpsave(Fr), _Th2_3),
            xa_be_a64_emit_prof_entry(Fr, _Th3_2)
    end.

%% Restore callee-saved GC/raw/FP registers and tear down the AArch64 frame (`mov sp, x29; ldp x29, x30`).
xa_be_a64_emit_epilogue(Fr, St) ->
    case al_truthy(xa_be_a64_fr_frameless_p(Fr)) of
        true -> St;
        false ->
            St1 = case al_truthy(xa_be_a64_fr_counted_p(Fr)) of
                true -> xa_be_a64_restore_roots_counted(xa_be_a64_fr_saved_roots(Fr), 0, St);
                false -> xa_be_a64_restore_raw_pairs(x, xa_be_a64_fr_saved_raw_offs(Fr), St)
            end,
            _Th1 = St1,
            _Th2 = xa_be_a64_restore_raw_pairs(x, xa_be_a64_fr_saved_rawsave(Fr), _Th1),
            _Th3 = xa_be_a64_restore_raw_pairs(d, xa_be_a64_fr_saved_fpsave(Fr), _Th2),
            _Th4 = xa_be_a64_emit(['mov-rr', 31, 29], _Th3),
            xa_be_a64_emit(['ldp-post', 29, 30, 31, 2], _Th4)
    end.

%% Bounds-check an overflow parameter/argument slot against the 1024-qword `[x28 + 512..]` buffer.
xa_be_a64_extra_arg_slot_ok_p(Eidx, Rk) ->
    Nq = case (Rk =:= simd) of
        true -> 2;
        false -> 1
    end,
    (al_wrap((Eidx + Nq)) =< 1024).

%% Split incoming parameters into AAPCS64 register parcopy pairs (8 GPR, 8 FPR) and `[x28 + 512..]` overflow loads.
xa_be_a64_entry_param_split(Params, Gidx, Fidx, Eidx, LocMap, Vmap, LiveM, Target, RegPairs, Extras) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case (Eidx > 1024) of
                true -> error(("A64 entry extra-args overflow: max 1024 qwords, got " ++ al_str(Eidx)));
                false -> [lists:reverse(RegPairs), lists:reverse(Extras), (Eidx > 0)]
            end;
        false ->
            P = al_car(Params),
            Pname = xa_air_v_param_name(P),
            Pty = xa_air_v_param_type(P),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(Pty)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            SimdP = (Rk =:= simd),
            Vh = xa_sb_get_val(Pname, Vmap),
            Vid = case (Vh =:= nil orelse Vh =:= []) of
                true -> -1;
                false -> Vh
            end,
            LiveP = case (Vid >= 0) of true -> xa_sb_has_p(Vid, LiveM); false -> nil end,
            LocRaw = case (not al_truthy(LiveP)) of
                true -> nil;
                false -> xa_sb_get_val(Vid, LocMap)
            end,
            Loc = case ((not (LocRaw =:= nil orelse LocRaw =:= [])) andalso al_truthy(SimdP) andalso al_truthy(xa_air_ra_raw_slot_p(LocRaw))) of
                true -> ['simd-slot', al_nth(1, LocRaw)];
                false -> LocRaw
            end,
            Targs = xa_air_ra_tgt_args(Target),
            Tfp = xa_air_ra_tgt_fp(Target),
            case al_truthy(FpOrSimd) of
                true -> case (Fidx < 8) of
                    true -> xa_be_a64_entry_param_split(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), Eidx, LocMap, Vmap, LiveM, Target, case (Loc =:= nil orelse Loc =:= []) of
    true -> RegPairs;
    false -> [[Loc | al_nth(Fidx, Tfp)] | RegPairs]
end, Extras);
                    false -> NextEidx = al_wrap((Eidx + case al_truthy(SimdP) of
    true -> 2;
    false -> 1
end)),
                    case (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(Eidx, Rk))) of
                        true -> error(("A64 entry extra-args overflow at slot " ++ al_str(Eidx)));
                        false ->
                            xa_be_a64_entry_param_split(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), NextEidx, LocMap, Vmap, LiveM, Target, RegPairs, case (Loc =:= nil orelse Loc =:= []) of
    true -> Extras;
    false -> [[Eidx, Rk, Loc] | Extras]
end)
                    end
                end;
                false -> case (Gidx < 8) of
                    true -> xa_be_a64_entry_param_split(al_cdr(Params), al_wrap((Gidx + 1)), Fidx, Eidx, LocMap, Vmap, LiveM, Target, case (Loc =:= nil orelse Loc =:= []) of
    true -> RegPairs;
    false -> [[Loc | al_nth(Gidx, Targs)] | RegPairs]
end, Extras);
                    false -> case (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(Eidx, gpr))) of
                        true -> error(("A64 entry extra-args overflow at slot " ++ al_str(Eidx)));
                        false ->
                            xa_be_a64_entry_param_split(al_cdr(Params), al_wrap((Gidx + 1)), Fidx, al_wrap((Eidx + 1)), LocMap, Vmap, LiveM, Target, RegPairs, case (Loc =:= nil orelse Loc =:= []) of
    true -> Extras;
    false -> [[Eidx, Rk, Loc] | Extras]
end)
                    end
                end
            end
    end.

%% Load each overflow parameter from `[x28 + 512 + 8*eidx]` into its allocated GPR, FPR, or stack slot.
xa_be_a64_load_extra_params_loop(Extras, Fr, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            It = al_car(Extras),
            Eidx = al_nth(0, It),
            Rk = al_nth(1, It),
            _Chk = case al_truthy(xa_be_a64_extra_arg_slot_ok_p(Eidx, Rk)) of
                true -> nil;
                false -> error(("A64 callee extra-args overflow at slot " ++ al_str(Eidx)))
            end,
            Xloc = xa_be_a64_resolve_loc_typed(al_nth(2, It), (Rk =:= simd), Fr),
            Off = al_wrap((512 + al_wrap((8 * Eidx)))),
            St1 = case (Rk =:= simd) of
                true -> case (al_car(Xloc) =:= fpr) of
                    true -> xa_be_a64_emit_load_off(q, al_cdr(Xloc), 28, Off, 17, St);
                    false ->
                        _Th1 = St,
                        _Th2 = xa_be_a64_emit_load_off(q, 30, 28, Off, 17, _Th1),
                        xa_be_a64_store_fpr(Xloc, 30, Fr, _Th2)
                end;
                false -> case (Rk =:= fp) of
                    true -> case (al_car(Xloc) =:= fpr) of
                        true -> xa_be_a64_emit_load_off(d, al_cdr(Xloc), 28, Off, 17, St);
                        false ->
                            _Th1_1 = St,
                            _Th2_1 = xa_be_a64_emit_load_off(x, 16, 28, Off, 17, _Th1_1),
                            xa_be_a64_store_gpr(Xloc, 16, _Th2_1)
                    end;
                    false -> case (al_car(Xloc) =:= gpr) of
                        true -> xa_be_a64_emit_load_off(x, al_cdr(Xloc), 28, Off, 17, St);
                        false -> _Th1_2 = St,
                        _Th2_2 = xa_be_a64_emit_load_off(x, 16, 28, Off, 17, _Th1_2),
                        xa_be_a64_store_gpr(Xloc, 16, _Th2_2)
                    end
                end
            end,
            xa_be_a64_load_extra_params_loop(al_cdr(Extras), Fr, St1)
    end.

%% Load overflow parameters (>8 GPR / >8 FPR) and clear `[x28 + 200]` (`extra-argc`) via XZR store.
xa_be_a64_load_extra_params(HasExtraP, Extras, Fr, St) ->
    case (not al_truthy(HasExtraP)) of
        true -> St;
        false ->
            _Th1 = St,
            _Th2 = xa_be_a64_load_extra_params_loop(Extras, Fr, _Th1),
            xa_be_a64_emit(['str-x', 31, 28, 200], _Th2)
    end.

%% Build entry parcopy pairs capturing closure-self from `x9` for live `l.clo.self` vregs.
xa_be_a64_clo_self_pairs(Vids, LocMap, LiveM, Acc) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Vids),
            LiveP = xa_sb_has_p(Vid, LiveM),
            Lh = case al_truthy(LiveP) of
                true -> xa_sb_get_val(Vid, LocMap);
                false -> nil
            end,
            xa_be_a64_clo_self_pairs(al_cdr(Vids), LocMap, LiveM, case (Lh =:= nil orelse Lh =:= []) of
    true -> Acc;
    false -> [[Lh | "x9"] | Acc]
end)
    end.

%% Resolve and emit cycle-free entry parameter and `x9` closure-self copies plus overflow parameter loads.
xa_be_a64_emit_entry_params(AirFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St) ->
    Params = xa_air_fn_params(AirFn),
    Ivs = xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(RaRes)),
    LiveM = xa_be_a64_live_vids_map(Ivs, #{}),
    Sp = xa_be_a64_entry_param_split(Params, 0, 0, 0, LocMap, Vmap, LiveM, Target, nil, nil),
    CloPairs = xa_be_a64_clo_self_pairs(CloSelfVids, LocMap, LiveM, nil),
    RegPairs = xa_append_fast(al_nth(0, Sp), CloPairs),
    Extras = al_nth(1, Sp),
    HasExtraP = al_nth(2, Sp),
    Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(RegPairs, "x16")
    end,
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> error(("A64 entry parcopy error: " ++ al_nth(1, Movs)));
        false ->
            St1 = xa_be_a64_emit_parcopy_movs(Movs, Fr, St),
            xa_be_a64_load_extra_params(HasExtraP, Extras, Fr, St1)
    end.

%% Width wrapping on GPR
%% Narrow and sign- or zero-extend a GPR via `sbfm`/`ubfm`/`and-bm` for i8, i16, i32, and b1 widths.
xa_be_a64_wrap_reg_width(Reg, Wty, SignedP, St) ->
    case (Wty =:= "i8") of
        true -> xa_be_a64_emit([case al_truthy(SignedP) of
    true -> sbfm;
    false -> ubfm
end, Reg, Reg, 0, 7], St);
        false -> case (Wty =:= "i16") of
            true -> xa_be_a64_emit([case al_truthy(SignedP) of
    true -> sbfm;
    false -> ubfm
end, Reg, Reg, 0, 15], St);
            false -> case (Wty =:= "i32") of
                true -> xa_be_a64_emit([case al_truthy(SignedP) of
    true -> sbfm;
    false -> ubfm
end, Reg, Reg, 0, 31], St);
                false -> case (Wty =:= "b1") of
                    true -> xa_be_a64_emit(['and-bm', Reg, Reg, 0, 0], St);
                    false -> St
                end
            end
        end
    end.

%% Helper for 3-address GPR ALU
%% Lower 3-address GPR ALU ops (`l.add/sub/mul/and/or/xor`), exploiting commuted immediates,
%% 12-bit/shifted ADD/SUB immediates, and ARMv8 logical bitmask encodings before falling back to register ops.
xa_be_a64_emit_alu_gpr(RrOp, Kind, DstXloc, OpA, OpB, Dty, LocMap, Vmap, Fr, DataMap, St) ->
    SwapP = ((xa_air_v_op_tag(OpA) =:= 'imm-i') andalso (not (xa_air_v_op_tag(OpB) =:= 'imm-i')) andalso ((Kind =:= add) orelse (Kind =:= 'and') orelse (Kind =:= 'or') orelse (Kind =:= 'xor'))),
    Lhs = case al_truthy(SwapP) of
        true -> OpB;
        false -> OpA
    end,
    Rhs = case al_truthy(SwapP) of
        true -> OpA;
        false -> OpB
    end,
    LVarP = (xa_air_v_op_tag(Lhs) =:= var),
    RVarP = (xa_air_v_op_tag(Rhs) =:= var),
    LXloc = case al_truthy(LVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(Lhs), LocMap, Vmap, Fr);
        false -> nil
    end,
    RXloc = case al_truthy(RVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(Rhs), LocMap, Vmap, Fr);
        false -> nil
    end,
    Dg = xa_be_a64_op_gpr_id(DstXloc),
    Lg = case al_truthy(LVarP) of
        true -> xa_be_a64_op_gpr_id(LXloc);
        false -> -1
    end,
    Rg = case al_truthy(RVarP) of
        true -> xa_be_a64_op_gpr_id(RXloc);
        false -> -1
    end,
    RImmP = (xa_air_v_op_tag(Rhs) =:= 'imm-i'),
    RImm = case al_truthy(RImmP) of
        true -> xa_air_v_op_arg1(Rhs);
        false -> 0
    end,
    IsAddsub = ((Kind =:= add) orelse (Kind =:= sub)),
    AsImm = case (not (al_truthy(RImmP) andalso al_truthy(IsAddsub))) of
        true -> nil;
        false -> case ((RImm >= 0) andalso (RImm =< 4095)) of
            true -> [case (Kind =:= add) of
    true -> 'add-i';
    false -> 'sub-i'
end | RImm];
            false -> case ((RImm < 0) andalso (RImm >= -4095)) of
                true -> [case (Kind =:= add) of
    true -> 'sub-i';
    false -> 'add-i'
end | (0 - RImm)];
                false -> case ((RImm > 0) andalso (RImm =< 16773120) andalso (al_mod(RImm, 4096) =:= 0)) of
                    true -> [case (Kind =:= add) of
    true -> 'add-i12';
    false -> 'sub-i12'
end | al_div(RImm, 4096)];
                    false -> case ((RImm < 0) andalso (RImm >= -16773120) andalso (al_mod((0 - RImm), 4096) =:= 0)) of
                        true -> [case (Kind =:= add) of
    true -> 'sub-i12';
    false -> 'add-i12'
end | al_div((0 - RImm), 4096)];
                        false -> nil
                    end
                end
            end
        end
    end,
    Bm = case (al_truthy(RImmP) andalso ((Kind =:= 'and') orelse (Kind =:= 'or') orelse (Kind =:= 'xor'))) of
        true -> xa_be_a64_encode_bitmask(RImm);
        false -> nil
    end,
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> 16
    end,
    case (not (AsImm =:= nil orelse AsImm =:= [])) of
        true -> Ra = case (Lg >= 0) of
            true -> Lg;
            false -> 16
        end,
        _Th1 = case (Lg >= 0) of
            true -> St;
            false -> xa_be_a64_load_op_gpr(Lhs, Ra, LocMap, Vmap, Fr, nil, DataMap, St)
        end,
        _Th2 = xa_be_a64_emit([al_car(AsImm), RD, Ra, al_cdr(AsImm)], _Th1),
        _Th3 = xa_be_a64_wrap_reg_width(RD, Dty, true, _Th2),
        xa_be_a64_store_gpr(DstXloc, RD, _Th3);
        false -> case (not (Bm =:= nil orelse Bm =:= [])) of
            true -> Ra_1 = case (Lg >= 0) of
                true -> Lg;
                false -> 16
            end,
            BaseBm = case Kind of
                'and' -> 'and-bm';
                'or' -> 'orr-bm';
                _ -> 'eor-bm'
            end,
            BmOp = case (al_nth(0, Bm) =:= 1) of
                true -> BaseBm;
                false -> xa_be_a64_bm0_op(BaseBm)
            end,
            _Th1_1 = case (Lg >= 0) of
                true -> St;
                false -> xa_be_a64_load_op_gpr(Lhs, Ra_1, LocMap, Vmap, Fr, nil, DataMap, St)
            end,
            _Th2_1 = xa_be_a64_emit([BmOp, RD, Ra_1, al_nth(1, Bm), al_nth(2, Bm)], _Th1_1),
            _Th3_1 = xa_be_a64_wrap_reg_width(RD, Dty, true, _Th2_1),
            xa_be_a64_store_gpr(DstXloc, RD, _Th3_1);
            false -> case ((Lg >= 0) andalso (Rg >= 0)) of
                true -> _Th1_2 = St,
                _Th2_2 = xa_be_a64_emit([RrOp, RD, Lg, Rg], _Th1_2),
                _Th3_2 = xa_be_a64_wrap_reg_width(RD, Dty, true, _Th2_2),
                xa_be_a64_store_gpr(DstXloc, RD, _Th3_2);
                false -> case (Lg >= 0) of
                    true -> _Th1_3 = St,
                    _Th2_3 = xa_be_a64_load_op_gpr(Rhs, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                    _Th3_3 = xa_be_a64_emit([RrOp, RD, Lg, 16], _Th2_3),
                    _Th4 = xa_be_a64_wrap_reg_width(RD, Dty, true, _Th3_3),
                    xa_be_a64_store_gpr(DstXloc, RD, _Th4);
                    false -> case (Rg >= 0) of
                        true -> _Th1_4 = St,
                        _Th2_4 = xa_be_a64_load_op_gpr(Lhs, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                        _Th3_4 = xa_be_a64_emit([RrOp, RD, 16, Rg], _Th2_4),
                        _Th4_1 = xa_be_a64_wrap_reg_width(RD, Dty, true, _Th3_4),
                        xa_be_a64_store_gpr(DstXloc, RD, _Th4_1);
                        false -> T0 = xa_be_a64_pick_gpr_temp(case (Dg >= 0) of
    true -> [Dg];
    false -> nil
end),
                        Tmp0 = xa_be_a64_fr_tmp0(Fr),
                        _Th1_5 = St,
                        _Th2_5 = xa_be_a64_emit_store_off(x, T0, 29, Tmp0, 17, _Th1_5),
                        _Th3_5 = xa_be_a64_load_op_gpr(Lhs, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_5),
                        _Th4_2 = xa_be_a64_load_op_gpr(Rhs, 16, LocMap, Vmap, Fr, nil, DataMap, _Th3_5),
                        _Th5 = xa_be_a64_emit([RrOp, RD, T0, 16], _Th4_2),
                        _Th6 = xa_be_a64_wrap_reg_width(RD, Dty, true, _Th5),
                        _Th7 = xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th6),
                        xa_be_a64_store_gpr(DstXloc, RD, _Th7)
                    end
                end
            end
        end
    end.

%% Overflow & Carry arithmetic: sets res_dst and NZCV; optionally materializes flag_dst
xa_be_a64_emit_alu_ovf_core(OpKind, DRes, DFlag, MatFlagP, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_a64_op_gpr_id(DRes),
    Fg = case al_truthy(MatFlagP) of
        true -> xa_be_a64_op_gpr_id(DFlag);
        false -> 0
    end,
    IsMul = (OpKind =:= 'mul-ovf'),
    CommP = (((OpKind =:= 'add-ovf') orelse (OpKind =:= 'add-c')) andalso (xa_air_v_op_tag(OpA) =:= 'imm-i') andalso (not (xa_air_v_op_tag(OpB) =:= 'imm-i'))),
    Lhs = case al_truthy(CommP) of
        true -> OpB;
        false -> OpA
    end,
    Rhs = case al_truthy(CommP) of
        true -> OpA;
        false -> OpB
    end,
    AVarP = (xa_air_v_op_tag(Lhs) =:= var),
    BVarP = (xa_air_v_op_tag(Rhs) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(Lhs), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(Rhs), LocMap, Vmap, Fr);
        false -> nil
    end,
    Ag = case al_truthy(AVarP) of
        true -> xa_be_a64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_a64_op_gpr_id(BXloc);
        false -> -1
    end,
    Cc = case OpKind of
        AlCase_1 when AlCase_1 =:= 'add-ovf'; AlCase_1 =:= 'sub-ovf' -> "vs";
        'add-c' -> "cs";
        'sub-c' -> "cc";
        _ -> "ne"
    end,
    case (not al_truthy(IsMul)) of
        true ->
            IsAdd = ((OpKind =:= 'add-ovf') orelse (OpKind =:= 'add-c')),
            IsOvf = ((OpKind =:= 'add-ovf') orelse (OpKind =:= 'sub-ovf')),
            BImmP = (xa_air_v_op_tag(Rhs) =:= 'imm-i'),
            BImm = case al_truthy(BImmP) of
                true -> xa_air_v_op_arg1(Rhs);
                false -> 0
            end,
            ImmPair = case (not al_truthy(BImmP)) of
                true -> nil;
                false -> case ((BImm >= 0) andalso (BImm =< 4095)) of
                    true -> [case al_truthy(IsAdd) of
    true -> 'adds-i';
    false -> 'subs-i'
end | BImm];
                    false -> case (al_truthy(IsOvf) andalso (BImm < 0) andalso (BImm >= -4095)) of
                        true -> [case (OpKind =:= 'add-ovf') of
    true -> 'subs-i';
    false -> 'adds-i'
end | (0 - BImm)];
                        false -> nil
                    end
                end
            end,
            RrOp = case al_truthy(IsAdd) of
                true -> 'adds-r';
                false -> 'subs-r'
            end,
            RRes = case (Dg >= 0) of
                true -> Dg;
                false -> 16
            end,
            St1 = case (not (ImmPair =:= nil orelse ImmPair =:= [])) of
                true -> Ra = case (Ag >= 0) of
                    true -> Ag;
                    false -> 16
                end,
                _Th1 = case (Ag >= 0) of
                    true -> St;
                    false -> xa_be_a64_load_op_gpr(Lhs, Ra, LocMap, Vmap, Fr, nil, DataMap, St)
                end,
                xa_be_a64_emit([al_car(ImmPair), RRes, Ra, al_cdr(ImmPair)], _Th1);
                false -> case ((Ag >= 0) andalso (Bg >= 0)) of
                    true -> xa_be_a64_emit([RrOp, RRes, Ag, Bg], St);
                    false -> case (Ag >= 0) of
                        true -> _Th1_1 = St,
                        _Th2 = xa_be_a64_load_op_gpr(Rhs, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                        xa_be_a64_emit([RrOp, RRes, Ag, 16], _Th2);
                        false -> case (Bg >= 0) of
                            true -> _Th1_2 = St,
                            _Th2_1 = xa_be_a64_load_op_gpr(Lhs, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                            xa_be_a64_emit([RrOp, RRes, 16, Bg], _Th2_1);
                            false -> T0 = xa_be_a64_pick_gpr_temp(case (Dg >= 0) of
    true -> [Dg];
    false -> nil
end),
                            Tmp0 = xa_be_a64_fr_tmp0(Fr),
                            _Th1_3 = St,
                            _Th2_2 = xa_be_a64_emit_store_off(x, T0, 29, Tmp0, 17, _Th1_3),
                            _Th3 = xa_be_a64_load_op_gpr(Lhs, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_2),
                            _Th4 = xa_be_a64_load_op_gpr(Rhs, 16, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                            _Th5 = xa_be_a64_emit([RrOp, RRes, T0, 16], _Th4),
                            xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th5)
                        end
                    end
                end
            end,
            St2 = case (Dg < 0) of
                true -> xa_be_a64_store_gpr(DRes, RRes, St1);
                false -> St1
            end,
            St3 = case (not al_truthy(MatFlagP)) of
                true -> St2;
                false ->
                    RFlg = case (Fg >= 0) of
                        true -> Fg;
                        false -> 16
                    end,
                    _Th1_4 = St2,
                    _Th2_3 = xa_be_a64_emit([cset, RFlg, Cc], _Th1_4),
                    xa_be_a64_store_gpr(DFlag, RFlg, _Th2_3)
            end,
            [Cc | St3];
        false ->
            Tmp0_1 = xa_be_a64_fr_tmp0(Fr),
            Tmp1 = xa_be_a64_fr_tmp1(Fr),
            Forb0 = begin
                F0 = case (Bg >= 0) of
                    true -> [Bg];
                    false -> nil
                end,
                case (Dg >= 0) of
                    true -> [Dg | F0];
                    false -> F0
                end
            end,
            T0_1 = case (Ag >= 0) of
                true -> Ag;
                false -> xa_be_a64_pick_gpr_temp(Forb0)
            end,
            Forb1 = case (Dg >= 0) of
                true -> [T0_1, Dg];
                false -> [T0_1]
            end,
            T1 = case (Bg >= 0) of
                true -> Bg;
                false -> xa_be_a64_pick_gpr_temp(Forb1)
            end,
            SaveT0 = (Ag < 0),
            SaveT1 = ((Bg < 0) andalso (not (T1 =:= T0_1))),
            RRes_1 = case (Dg >= 0) of
                true -> Dg;
                false -> 17
            end,
            S0 = case al_truthy(SaveT0) of
                true -> xa_be_a64_emit_store_off(x, T0_1, 29, Tmp0_1, 17, St);
                false -> St
            end,
            S1 = case al_truthy(SaveT1) of
                true -> xa_be_a64_emit_store_off(x, T1, 29, Tmp1, 17, S0);
                false -> S0
            end,
            S2 = case al_truthy(SaveT0) of
                true -> xa_be_a64_load_op_gpr(OpA, T0_1, LocMap, Vmap, Fr, nil, DataMap, S1);
                false -> S1
            end,
            S3 = case (Bg < 0) of
                true -> xa_be_a64_load_op_gpr(OpB, T1, LocMap, Vmap, Fr, nil, DataMap, S2);
                false -> S2
            end,
            S4 = begin
                _Th1_5 = S3,
                _Th2_4 = xa_be_a64_emit([smulh, 16, T0_1, T1], _Th1_5),
                _Th3_1 = xa_be_a64_emit([mul, RRes_1, T0_1, T1], _Th2_4),
                xa_be_a64_emit(['cmp-r-asr63', 16, RRes_1], _Th3_1)
            end,
            S5 = case al_truthy(SaveT1) of
                true -> xa_be_a64_emit_load_off(x, T1, 29, Tmp1, 17, S4);
                false -> S4
            end,
            S6 = case al_truthy(SaveT0) of
                true -> xa_be_a64_emit_load_off(x, T0_1, 29, Tmp0_1, 17, S5);
                false -> S5
            end,
            S7 = case (Dg < 0) of
                true -> xa_be_a64_store_gpr(DRes, RRes_1, S6);
                false -> S6
            end,
            S8 = case (not al_truthy(MatFlagP)) of
                true -> S7;
                false ->
                    RFlg_1 = case (Fg >= 0) of
                        true -> Fg;
                        false -> 16
                    end,
                    _Th1_6 = S7,
                    _Th2_5 = xa_be_a64_emit([cset, RFlg_1, "ne"], _Th1_6),
                    xa_be_a64_store_gpr(DFlag, RFlg_1, _Th2_5)
            end,
            ["ne" | S8]
    end.

%% Emit an integer comparison (`cmp-i`, `cmn-i`, or `cmp-r`) into NZCV flags without clobbering live vregs.
xa_be_a64_emit_cmp_flags(Forbid, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Ag = case al_truthy(AVarP) of
        true -> xa_be_a64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_a64_op_gpr_id(BXloc);
        false -> -1
    end,
    BImmP = (xa_air_v_op_tag(OpB) =:= 'imm-i'),
    BImm = case al_truthy(BImmP) of
        true -> xa_air_v_op_arg1(OpB);
        false -> 0
    end,
    case ((Ag >= 0) andalso al_truthy(BImmP) andalso (BImm >= 0) andalso (BImm =< 4095)) of
        true -> xa_be_a64_emit(['cmp-i', Ag, BImm], St);
        false -> case ((Ag >= 0) andalso al_truthy(BImmP) andalso (BImm < 0) andalso (BImm >= -4095)) of
            true -> xa_be_a64_emit(['cmn-i', Ag, (0 - BImm)], St);
            false -> case ((Ag >= 0) andalso (Bg >= 0)) of
                true -> xa_be_a64_emit(['cmp-r', Ag, Bg], St);
                false -> case (Ag >= 0) of
                    true -> _Th1 = St,
                    _Th2 = xa_be_a64_load_op_gpr(OpB, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    xa_be_a64_emit(['cmp-r', Ag, 16], _Th2);
                    false -> case (al_truthy(BImmP) andalso (BImm >= 0) andalso (BImm =< 4095)) of
                        true -> _Th1_1 = St,
                        _Th2_1 = xa_be_a64_load_op_gpr(OpA, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                        xa_be_a64_emit(['cmp-i', 16, BImm], _Th2_1);
                        false -> case (Bg >= 0) of
                            true -> _Th1_2 = St,
                            _Th2_2 = xa_be_a64_load_op_gpr(OpA, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                            xa_be_a64_emit(['cmp-r', 16, Bg], _Th2_2);
                            false -> T0 = xa_be_a64_pick_gpr_temp(Forbid),
                            Tmp0 = xa_be_a64_fr_tmp0(Fr),
                            _Th1_3 = St,
                            _Th2_3 = xa_be_a64_emit_store_off(x, T0, 29, Tmp0, 17, _Th1_3),
                            _Th3 = xa_be_a64_load_op_gpr(OpA, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_3),
                            _Th4 = xa_be_a64_load_op_gpr(OpB, 16, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                            _Th5 = xa_be_a64_emit(['cmp-r', T0, 16], _Th4),
                            xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th5)
                        end
                    end
                end
            end
        end
    end.

%% Emit an integer comparison and materialize a 0/1 boolean via `cset`.
xa_be_a64_emit_cmp_b1(Cc, DXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_a64_op_gpr_id(DXloc),
    St1 = xa_be_a64_emit_cmp_flags(case (Dg >= 0) of
    true -> [Dg];
    false -> nil
end, OpA, OpB, LocMap, Vmap, Fr, DataMap, St),
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> 16
    end,
    _Th1 = St1,
    _Th2 = xa_be_a64_emit([cset, RD, Cc], _Th1),
    xa_be_a64_store_gpr(DXloc, RD, _Th2).

%% Shifts (l.shl, l.shr, l.sar)
xa_be_a64_emit_shift(Skind, Dty, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_a64_op_gpr_id(DstXloc),
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> 16
    end,
    IsShr = (Skind =:= "shr"),
    IsSar = (Skind =:= "sar"),
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    Ag = case al_truthy(AVarP) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr));
        false -> -1
    end,
    case (xa_air_v_op_tag(OpB) =:= 'imm-i') of
        true ->
            Cnt = al_mod(xa_air_v_op_arg1(OpB), 64),
            S0 = xa_be_a64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, St),
            S1 = case al_truthy(IsShr) of
                true -> xa_be_a64_wrap_reg_width(RD, Dty, nil, S0);
                false -> case al_truthy(IsSar) of
                    true -> xa_be_a64_wrap_reg_width(RD, Dty, true, S0);
                    false -> S0
                end
            end,
            S2 = case (Cnt =:= 0) of
                true -> S1;
                false -> case (Skind =:= "shl") of
                    true -> xa_be_a64_emit([ubfm, RD, RD, al_wrap((64 - Cnt)), al_wrap((63 - Cnt))], S1);
                    false -> case al_truthy(IsShr) of
                        true -> xa_be_a64_emit([ubfm, RD, RD, Cnt, 63], S1);
                        false -> xa_be_a64_emit([sbfm, RD, RD, Cnt, 63], S1)
                    end
                end
            end,
            _Th1 = S2,
            _Th2 = xa_be_a64_wrap_reg_width(RD, Dty, true, _Th1),
            xa_be_a64_store_gpr(DstXloc, RD, _Th2);
        false ->
            Vop = case (Skind =:= "shl") of
                true -> lslv;
                false -> case al_truthy(IsShr) of
                    true -> lsrv;
                    false -> asrv
                end
            end,
            Sub64Shift = case (al_truthy(IsShr) orelse al_truthy(IsSar)) of true -> ((Dty =:= "i8") orelse (Dty =:= "i16") orelse (Dty =:= "i32")); false -> nil end,
            Rb = case (Bg >= 0) of
                true -> Bg;
                false -> 17
            end,
            S0_1 = case (Bg < 0) of
                true -> xa_be_a64_load_op_gpr(OpB, 17, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> St
            end,
            Ra = case al_truthy(Sub64Shift) of
                true -> 16;
                false -> case (Ag >= 0) of
                    true -> Ag;
                    false -> 16
                end
            end,
            S1_1 = case al_truthy(Sub64Shift) of
                true -> _Th1_1 = S0_1,
                _Th2_1 = xa_be_a64_load_op_gpr(OpA, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                xa_be_a64_wrap_reg_width(16, Dty, IsSar, _Th2_1);
                false -> case (Ag < 0) of
                    true -> xa_be_a64_load_op_gpr(OpA, 16, LocMap, Vmap, Fr, nil, DataMap, S0_1);
                    false -> S0_1
                end
            end,
            S2_1 = begin
                _Th1_2 = S1_1,
                _Th2_2 = xa_be_a64_emit([Vop, RD, Ra, Rb], _Th1_2),
                xa_be_a64_wrap_reg_width(RD, Dty, true, _Th2_2)
            end,
            xa_be_a64_store_gpr(DstXloc, RD, S2_1)
    end.

%% Signed/unsigned div/rem (AArch64 sdiv handles INT64_MIN/-1 -> INT64_MIN directly; must guard div0!)
xa_be_a64_emit_divrem(Opstr, D0Ty, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    SignedP = ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.srem")),
    RemP = ((Opstr =:= "l.srem") orelse (Opstr =:= "l.urem")),
    Wty = al_str(D0Ty),
    Dg = xa_be_a64_op_gpr_id(DstXloc),
    Ag = case (xa_air_v_op_tag(OpA) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
        false -> -1
    end,
    Bg = case (xa_air_v_op_tag(OpB) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr));
        false -> -1
    end,
    NeedT0 = case RemP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((Ag < 0) orelse (Bg < 0)) end,
    Forb = begin
        F0 = case (Dg >= 0) of
            true -> [Dg];
            false -> nil
        end,
        F1 = case (Ag >= 0) of
            true -> [Ag | F0];
            false -> F0
        end,
        case (Bg >= 0) of
            true -> [Bg | F1];
            false -> F1
        end
    end,
    T0 = xa_be_a64_pick_gpr_temp(Forb),
    T1 = xa_be_a64_pick_gpr_temp([T0 | Forb]),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    Tmp1 = xa_be_a64_fr_tmp1(Fr),
    Ra = case ((Ag >= 0) andalso (not ((Wty =:= "i8") orelse (Wty =:= "i16") orelse (Wty =:= "i32")))) of
        true -> Ag;
        false -> T0
    end,
    Rb = case ((Bg >= 0) andalso (not ((Wty =:= "i8") orelse (Wty =:= "i16") orelse (Wty =:= "i32")))) of
        true -> Bg;
        false -> T1
    end,
    SaveT0 = (not (Ra =:= Ag)),
    SaveT1 = (not (Rb =:= Bg)),
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> 16
    end,
    S0 = case al_truthy(SaveT0) of
        true -> xa_be_a64_emit_store_off(x, Ra, 29, Tmp0, 17, St);
        false -> St
    end,
    S1 = case al_truthy(SaveT1) of
        true -> xa_be_a64_emit_store_off(x, Rb, 29, Tmp1, 17, S0);
        false -> S0
    end,
    S2 = case al_truthy(SaveT0) of
        true ->
            _Th1 = S1,
            _Th2 = xa_be_a64_load_op_gpr(OpA, Ra, LocMap, Vmap, Fr, nil, DataMap, _Th1),
            xa_be_a64_wrap_reg_width(Ra, Wty, SignedP, _Th2);
        false -> S1
    end,
    S3 = case al_truthy(SaveT1) of
        true ->
            _Th1_1 = S2,
            _Th2_1 = xa_be_a64_load_op_gpr(OpB, Rb, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
            xa_be_a64_wrap_reg_width(Rb, Wty, SignedP, _Th2_1);
        false -> S2
    end,
    DivOp = case al_truthy(SignedP) of
        true -> sdiv;
        false -> udiv
    end,
    LzR = xa_be_a64_new_lbl(".La_divz_", S3),
    Ldivz = al_car(LzR),
    S4 = begin
        _Th1_2 = al_cdr(LzR),
        _Th2_2 = xa_be_a64_emit(['cmp-i', Rb, 0], _Th1_2),
        _Th3 = xa_be_a64_emit([bcond, "eq", Ldivz], _Th2_2),
        _Th4 = xa_be_a64_emit_cold([lbl, Ldivz], _Th3),
        xa_be_a64_emit_trap_call_cold("rt_div_zero", Fr, _Th4)
    end,
    S5 = case al_truthy(RemP) of
        true ->
            _Th1_3 = S4,
            _Th2_3 = xa_be_a64_emit([DivOp, 16, Ra, Rb], _Th1_3),
            xa_be_a64_emit([msub, RD, 16, Rb, Ra], _Th2_3);
        false -> xa_be_a64_emit([DivOp, RD, Ra, Rb], S4)
    end,
    S6 = xa_be_a64_wrap_reg_width(RD, Wty, SignedP, S5),
    S7 = case (al_truthy(SaveT1) andalso (not (Rb =:= RD))) of
        true -> xa_be_a64_emit_load_off(x, Rb, 29, Tmp1, 17, S6);
        false -> S6
    end,
    S8 = case (al_truthy(SaveT0) andalso (not (Ra =:= RD))) of
        true -> xa_be_a64_emit_load_off(x, Ra, 29, Tmp0, 17, S7);
        false -> S7
    end,
    xa_be_a64_store_gpr(DstXloc, RD, S8).

%% Compute effective address (base + off) into `addr-reg` (never clobbers addr-reg before reading base/off)
xa_be_a64_emit_addr_add(AddrReg, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St) ->
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_a64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = (xa_air_v_op_tag(OpOff) =:= 'imm-i'),
    ImmOff = case al_truthy(OffImmP) of
        true -> xa_air_v_op_arg1(OpOff);
        false -> 0
    end,
    case ((Bg >= 0) andalso al_truthy(OffImmP)) of
        true -> xa_be_a64_emit_add_off(AddrReg, Bg, ImmOff, case (AddrReg =:= 17) of
    true -> 16;
    false -> 17
end, St);
        false -> case al_truthy(OffImmP) of
            true -> _Th1 = St,
            _Th2 = xa_be_a64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th1),
            xa_be_a64_emit_add_off(AddrReg, AddrReg, ImmOff, case (AddrReg =:= 17) of
    true -> 16;
    false -> 17
end, _Th2);
            false -> OVarP = (xa_air_v_op_tag(OpOff) =:= var),
            Og = case al_truthy(OVarP) of
                true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr));
                false -> -1
            end,
            case (al_truthy(OVarP) andalso (Og >= 0) andalso (not (Og =:= AddrReg))) of
                true ->
                    _Th1_1 = St,
                    _Th2_1 = xa_be_a64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_a64_emit(['add-r', AddrReg, AddrReg, Og], _Th2_1);
                false ->
                    T0 = xa_be_a64_pick_gpr_temp(case (Bg >= 0) of
    true -> [AddrReg, Bg];
    false -> [AddrReg]
end),
                    Tmp2 = xa_be_a64_fr_tmp2(Fr),
                    _Th1_2 = St,
                    _Th2_2 = xa_be_a64_emit_store_off(x, T0, 29, Tmp2, 17, _Th1_2),
                    _Th3 = xa_be_a64_load_op_gpr(OpOff, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_2),
                    _Th4 = xa_be_a64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                    _Th5 = xa_be_a64_emit(['add-r', AddrReg, AddrReg, T0], _Th4),
                    xa_be_a64_emit_load_off(x, T0, 29, Tmp2, 17, _Th5)
            end
        end
    end.

%% Load a typed value (f64/f32/b1/i8/i16/i32/i64/val) from `[base + disp]` with sign extension or b1 normalization.
xa_be_a64_load_from_mem(DstXloc, Ty, BaseReg, Disp, Fr, St) ->
    case (Ty =:= "f64") of
        true -> Dx = xa_be_a64_op_fpr_id(DstXloc),
        case (Dx >= 0) of
            true -> xa_be_a64_emit_load_off(d, Dx, BaseReg, Disp, 17, St);
            false ->
                _Th1 = St,
                _Th2 = xa_be_a64_emit_load_off(x, 16, BaseReg, Disp, 17, _Th1),
                xa_be_a64_store_gpr(DstXloc, 16, _Th2)
        end;
        false -> case (Ty =:= "f32") of
            true -> Dx_1 = xa_be_a64_op_fpr_id(DstXloc),
            case (Dx_1 >= 0) of
                true -> xa_be_a64_emit_load_off(s, Dx_1, BaseReg, Disp, 17, St);
                false ->
                    _Th1_1 = St,
                    _Th2_1 = xa_be_a64_emit_load_off(w, 16, BaseReg, Disp, 17, _Th1_1),
                    xa_be_a64_store_gpr(DstXloc, 16, _Th2_1)
            end;
            false -> case (Ty =:= "b1") of
                true -> Dg = xa_be_a64_op_gpr_id(DstXloc),
                Rd = case (Dg >= 0) of
                    true -> Dg;
                    false -> 16
                end,
                _Th1_2 = St,
                _Th2_2 = xa_be_a64_emit_load_off(b, Rd, BaseReg, Disp, 17, _Th1_2),
                _Th3 = xa_be_a64_emit(['cmp-i', Rd, 0], _Th2_2),
                _Th4 = xa_be_a64_emit([cset, Rd, "ne"], _Th3),
                xa_be_a64_store_gpr(DstXloc, Rd, _Th4);
                false -> case ((Ty =:= "i8") orelse (Ty =:= "i16") orelse (Ty =:= "i32")) of
                    true -> Dg_1 = xa_be_a64_op_gpr_id(DstXloc),
                    Rd_1 = case (Dg_1 >= 0) of
                        true -> Dg_1;
                        false -> 16
                    end,
                    Wk = case (Ty =:= "i8") of
                        true -> sb;
                        false -> case (Ty =:= "i16") of
                            true -> sh;
                            false -> sw
                        end
                    end,
                    _Th1_3 = St,
                    _Th2_3 = xa_be_a64_emit_load_off(Wk, Rd_1, BaseReg, Disp, 17, _Th1_3),
                    xa_be_a64_store_gpr(DstXloc, Rd_1, _Th2_3);
                    false -> Dg_2 = xa_be_a64_op_gpr_id(DstXloc),
                    Rd_2 = case (Dg_2 >= 0) of
                        true -> Dg_2;
                        false -> 16
                    end,
                    _Th1_4 = St,
                    _Th2_4 = xa_be_a64_emit_load_off(x, Rd_2, BaseReg, Disp, 17, _Th1_4),
                    xa_be_a64_store_gpr(DstXloc, Rd_2, _Th2_4)
                end
            end
        end
    end.

%% Lower `l.load*`: emits zero-offset `ldar-*` for acquire/SC atomics, direct `[base + disp]`, or computed address.
xa_be_a64_emit_load(DstXloc, Args, Dty, AtomP, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> Dty
end),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpOff = al_nth(1, Rem),
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_a64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = (xa_air_v_op_tag(OpOff) =:= 'imm-i'),
    case al_truthy(AtomP) of
        true -> Dg = xa_be_a64_op_gpr_id(DstXloc),
        Rd = case (Dg >= 0) of
            true -> Dg;
            false -> 16
        end,
        LdarOp = case ((Mty =:= "b1") orelse (Mty =:= "i8")) of
            true -> 'ldar-b';
            false -> case (Mty =:= "i16") of
                true -> 'ldar-h';
                false -> case ((Mty =:= "i32") orelse (Mty =:= "f32")) of
                    true -> 'ldar-w';
                    false -> 'ldar-x'
                end
            end
        end,
        S1 = begin
            _Th1 = St,
            _Th2 = xa_be_a64_emit_addr_add(16, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1),
            xa_be_a64_emit([LdarOp, Rd, 16], _Th2)
        end,
        S2 = case (Mty =:= "b1") of
            true -> _Th1_1 = S1,
            _Th2_1 = xa_be_a64_emit(['cmp-i', Rd, 0], _Th1_1),
            xa_be_a64_emit([cset, Rd, "ne"], _Th2_1);
            false -> case ((Mty =:= "i8") orelse (Mty =:= "i16") orelse (Mty =:= "i32")) of
                true -> xa_be_a64_wrap_reg_width(Rd, Mty, true, S1);
                false -> S1
            end
        end,
        xa_be_a64_store_gpr(DstXloc, Rd, S2);
        false -> case ((Bg >= 0) andalso al_truthy(OffImmP)) of
            true -> xa_be_a64_load_from_mem(DstXloc, Mty, Bg, xa_air_v_op_arg1(OpOff), Fr, St);
            false -> _Th1_2 = St,
            _Th2_2 = xa_be_a64_emit_addr_add(16, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_2),
            xa_be_a64_load_from_mem(DstXloc, Mty, 16, 0, Fr, _Th2_2)
        end
    end.

%% Load an operand into an FPR using `tmp-gpr` for constants, narrowing f64 immediates via `fcvt-sd` for f32.
xa_be_a64_load_op_fpr_typed_with_tmp(Op, Ety, Freg, TmpGpr, LocMap, Vmap, Fr, DataMap, St) ->
    St1 = xa_be_a64_load_op_fpr_with_tmp(Op, Freg, TmpGpr, LocMap, Vmap, Fr, DataMap, St),
    case ((Ety =:= "f32") andalso (not (xa_air_v_op_tag(Op) =:= var))) of
        true -> xa_be_a64_emit(['fcvt-sd', Freg, Freg], St1);
        false -> St1
    end.

%% Load an operand into an FPR with f32 immediate narrowing, using default scratch `x16`.
xa_be_a64_load_op_fpr_typed(Op, Ety, Freg, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_a64_load_op_fpr_typed_with_tmp(Op, Ety, Freg, 16, LocMap, Vmap, Fr, DataMap, St).

%% Store a typed value to `[base + disp]`, emitting `stlr-*` for release/SC atomics without clobbering `base`.
xa_be_a64_store_to_mem(Ty, BaseReg, Disp, OpVal, AtomP, LocMap, Vmap, Fr, DataMap, St) ->
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    VXloc = case al_truthy(VVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_a64_op_gpr_id(VXloc);
        false -> -1
    end,
    Vx = case al_truthy(VVarP) of
        true -> xa_be_a64_op_fpr_id(VXloc);
        false -> -1
    end,
    Ctmp = case (BaseReg =:= 16) of
        true -> 17;
        false -> 16
    end,
    case al_truthy(AtomP) of
        true -> Areg = case (BaseReg =:= 17) of
            true -> 16;
            false -> 17
        end,
        StlrOp = case ((Ty =:= "b1") orelse (Ty =:= "i8")) of
            true -> 'stlr-b';
            false -> case (Ty =:= "i16") of
                true -> 'stlr-h';
                false -> case ((Ty =:= "i32") orelse (Ty =:= "f32")) of
                    true -> 'stlr-w';
                    false -> 'stlr-x'
                end
            end
        end,
        T0 = xa_be_a64_pick_gpr_temp([BaseReg]),
        Tmp1 = xa_be_a64_fr_tmp1(Fr),
        S0 = xa_be_a64_emit_store_off(x, T0, 29, Tmp1, 17, St),
        S1 = case (Ty =:= "f32") of
            true -> _Th1 = S0,
            _Th2 = xa_be_a64_load_op_fpr_typed_with_tmp(OpVal, "f32", 30, Ctmp, LocMap, Vmap, Fr, DataMap, _Th1),
            xa_be_a64_emit(['fmov-xs', T0, 30], _Th2);
            false -> case (Ty =:= "f64") of
                true -> _Th1_1 = S0,
                _Th2_1 = xa_be_a64_load_op_fpr_with_tmp(OpVal, 30, Ctmp, LocMap, Vmap, Fr, DataMap, _Th1_1),
                xa_be_a64_emit(['fmov-xd', T0, 30], _Th2_1);
                false -> xa_be_a64_load_op_gpr(OpVal, T0, LocMap, Vmap, Fr, nil, DataMap, S0)
            end
        end,
        S2 = case (Ty =:= "b1") of
            true ->
                _Th1_2 = S1,
                _Th2_2 = xa_be_a64_emit(['cmp-i', T0, 0], _Th1_2),
                xa_be_a64_emit([cset, T0, "ne"], _Th2_2);
            false -> S1
        end,
        _Th1_3 = S2,
        _Th2_3 = xa_be_a64_emit_add_off(Areg, BaseReg, Disp, case (Areg =:= 17) of
    true -> 16;
    false -> 17
end, _Th1_3),
        _Th3 = xa_be_a64_emit([StlrOp, T0, Areg], _Th2_3),
        xa_be_a64_emit_load_off(x, T0, 29, Tmp1, 17, _Th3);
        false -> case (Ty =:= "f64") of
            true -> case (Vx >= 0) of
                true ->
                    xa_be_a64_emit_store_off(d, Vx, BaseReg, Disp, case (BaseReg =:= 17) of
    true -> 16;
    false -> 17
end, St);
                false ->
                    _Th1_4 = St,
                    _Th2_4 = xa_be_a64_load_op_fpr_with_tmp(OpVal, 30, Ctmp, LocMap, Vmap, Fr, DataMap, _Th1_4),
                    xa_be_a64_emit_store_off(d, 30, BaseReg, Disp, case (BaseReg =:= 17) of
    true -> 16;
    false -> 17
end, _Th2_4)
            end;
            false -> case (Ty =:= "f32") of
                true -> case (Vx >= 0) of
                    true ->
                        xa_be_a64_emit_store_off(s, Vx, BaseReg, Disp, case (BaseReg =:= 17) of
    true -> 16;
    false -> 17
end, St);
                    false ->
                        _Th1_5 = St,
                        _Th2_5 = xa_be_a64_load_op_fpr_typed_with_tmp(OpVal, "f32", 30, Ctmp, LocMap, Vmap, Fr, DataMap, _Th1_5),
                        xa_be_a64_emit_store_off(s, 30, BaseReg, Disp, case (BaseReg =:= 17) of
    true -> 16;
    false -> 17
end, _Th2_5)
                end;
                false -> case (Ty =:= "b1") of
                    true -> T0_1 = xa_be_a64_pick_gpr_temp([BaseReg]),
                    Tmp1_1 = xa_be_a64_fr_tmp1(Fr),
                    Th = case (BaseReg =:= 17) of
                        true -> 16;
                        false -> 17
                    end,
                    _Th1_6 = St,
                    _Th2_6 = xa_be_a64_emit_store_off(x, T0_1, 29, Tmp1_1, 17, _Th1_6),
                    _Th3_1 = xa_be_a64_load_op_gpr(OpVal, T0_1, LocMap, Vmap, Fr, nil, DataMap, _Th2_6),
                    _Th4 = xa_be_a64_emit(['cmp-i', T0_1, 0], _Th3_1),
                    _Th5 = xa_be_a64_emit([cset, T0_1, "ne"], _Th4),
                    _Th6 = xa_be_a64_emit_store_off(b, T0_1, BaseReg, Disp, Th, _Th5),
                    xa_be_a64_emit_load_off(x, T0_1, 29, Tmp1_1, 17, _Th6);
                    false -> Wk = case (Ty =:= "i8") of
                        true -> b;
                        false -> case (Ty =:= "i16") of
                            true -> h;
                            false -> case (Ty =:= "i32") of
                                true -> w;
                                false -> x
                            end
                        end
                    end,
                    Th_1 = case (BaseReg =:= 17) of
                        true -> 16;
                        false -> 17
                    end,
                    case (Vg >= 0) of
                        true -> xa_be_a64_emit_store_off(Wk, Vg, BaseReg, Disp, Th_1, St);
                        false ->
                            T0_2 = xa_be_a64_pick_gpr_temp([BaseReg]),
                            Tmp1_2 = xa_be_a64_fr_tmp1(Fr),
                            _Th1_7 = St,
                            _Th2_7 = xa_be_a64_emit_store_off(x, T0_2, 29, Tmp1_2, 17, _Th1_7),
                            _Th3_2 = xa_be_a64_load_op_gpr(OpVal, T0_2, LocMap, Vmap, Fr, nil, DataMap, _Th2_7),
                            _Th4_1 = xa_be_a64_emit_store_off(Wk, T0_2, BaseReg, Disp, Th_1, _Th3_2),
                            xa_be_a64_emit_load_off(x, T0_2, 29, Tmp1_2, 17, _Th4_1)
                    end
                end
            end
        end
    end.

%% Lower `l.store` / `l.store.rel` / `l.store.sc` via direct `[base + disp]` or computed address in `x16`.
xa_be_a64_emit_store(Args, AtomP, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpOff = al_nth(1, Rem),
    OpVal = al_nth(2, Rem),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> case (xa_air_v_op_tag(OpVal) =:= var) of
        true -> case al_truthy(xa_sb_has_p(xa_air_v_op_arg1(OpVal), Vmap)) of
            true -> "val";
            false -> "i64"
        end;
        false -> "i64"
    end
end),
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_a64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = (xa_air_v_op_tag(OpOff) =:= 'imm-i'),
    case ((Bg >= 0) andalso al_truthy(OffImmP) andalso (not al_truthy(AtomP))) of
        true -> xa_be_a64_store_to_mem(Mty, Bg, xa_air_v_op_arg1(OpOff), OpVal, nil, LocMap, Vmap, Fr, DataMap, St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_a64_emit_addr_add(16, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1),
            xa_be_a64_store_to_mem(Mty, 16, 0, OpVal, AtomP, LocMap, Vmap, Fr, DataMap, _Th2)
    end.

%% Compute indexed byte address `base + idx * scale + disp` into `areg` without clobbering live vregs.
xa_be_a64_emit_idx_addr(Areg, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, St) ->
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    Bg = case al_truthy(BVarP) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVarP = ((not (OpSc =:= nil orelse OpSc =:= [])) andalso (xa_air_v_op_tag(OpSc) =:= var)),
    Sg = case al_truthy(ScVarP) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpSc), LocMap, Vmap, Fr));
        false -> -1
    end,
    DispVarP = ((not (OpDisp =:= nil orelse OpDisp =:= [])) andalso (xa_air_v_op_tag(OpDisp) =:= var)),
    Dg = case al_truthy(DispVarP) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpDisp), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScImmP = ((not (OpSc =:= nil orelse OpSc =:= [])) andalso (xa_air_v_op_tag(OpSc) =:= 'imm-i')),
    ScVal = case (OpSc =:= nil orelse OpSc =:= []) of
        true -> 8;
        false -> case al_truthy(ScImmP) of
            true -> xa_air_v_op_arg1(OpSc);
            false -> -1
        end
    end,
    DispImmP = ((OpDisp =:= nil orelse OpDisp =:= []) orelse (xa_air_v_op_tag(OpDisp) =:= 'imm-i')),
    DispVal = case ((not (OpDisp =:= nil orelse OpDisp =:= [])) andalso al_truthy(DispImmP)) of
        true -> xa_air_v_op_arg1(OpDisp);
        false -> 0
    end,
    Forb0 = case (Bg >= 0) of
        true -> [Areg, Bg];
        false -> [Areg]
    end,
    Forb1 = case (Sg >= 0) of
        true -> [Sg | Forb0];
        false -> Forb0
    end,
    Forb = case (Dg >= 0) of
        true -> [Dg | Forb1];
        false -> Forb1
    end,
    T0 = xa_be_a64_pick_gpr_temp(Forb),
    Tmp1 = xa_be_a64_fr_tmp1(Fr),
    S0 = xa_be_a64_emit_store_off(x, T0, 29, Tmp1, 17, St),
    S1 = xa_be_a64_load_op_gpr(OpIdx, T0, LocMap, Vmap, Fr, nil, DataMap, S0),
    S2 = case (ScVal =:= 1) of
        true -> S1;
        false -> case (ScVal =:= 2) of
            true -> xa_be_a64_emit([ubfm, T0, T0, 63, 62], S1);
            false -> case (ScVal =:= 4) of
                true -> xa_be_a64_emit([ubfm, T0, T0, 62, 61], S1);
                false -> case (ScVal =:= 8) of
                    true -> xa_be_a64_emit([ubfm, T0, T0, 61, 60], S1);
                    false -> case (ScVal >= 0) of
                        true -> _Th1 = S1,
                        _Th2 = xa_be_a64_emit_imm64(17, ScVal, _Th1),
                        xa_be_a64_emit([mul, T0, T0, 17], _Th2);
                        false -> _Th1_1 = S1,
                        _Th2_1 = xa_be_a64_load_op_gpr(OpSc, 17, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                        xa_be_a64_emit([mul, T0, T0, 17], _Th2_1)
                    end
                end
            end
        end
    end,
    S3 = case ((not (OpDisp =:= nil orelse OpDisp =:= [])) andalso (not al_truthy(DispImmP))) of
        true ->
            _Th1_2 = S2,
            _Th2_2 = xa_be_a64_load_op_gpr(OpDisp, 17, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
            xa_be_a64_emit(['add-r', T0, T0, 17], _Th2_2);
        false -> S2
    end,
    S4 = begin
        _Th1_3 = S3,
        _Th2_3 = xa_be_a64_load_op_gpr(OpBase, Areg, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
        xa_be_a64_emit(['add-r', Areg, Areg, T0], _Th2_3)
    end,
    S5 = case (al_truthy(DispImmP) andalso (not (DispVal =:= 0))) of
        true -> xa_be_a64_emit_add_off(Areg, Areg, DispVal, 17, S4);
        false -> S4
    end,
    xa_be_a64_emit_load_off(x, T0, 29, Tmp1, 17, S5).

%% Test whether an optional indexed-memory displacement operand is absent or immediate zero.
xa_be_a64_zero_disp_p(OpDisp) ->
    ((OpDisp =:= nil orelse OpDisp =:= []) orelse ((xa_air_v_op_tag(OpDisp) =:= 'imm-i') andalso (xa_air_v_op_arg1(OpDisp) =:= 0))).

%% Extract an i32-bounded immediate displacement for indexed addressing, or nil if dynamic.
xa_be_a64_disp_imm(OpDisp) ->
    case (OpDisp =:= nil orelse OpDisp =:= []) of
        true -> 0;
        false -> case ((xa_air_v_op_tag(OpDisp) =:= 'imm-i') andalso al_truthy(xa_be_a64_i32_fits(xa_air_v_op_arg1(OpDisp)))) of
            true -> xa_air_v_op_arg1(OpDisp);
            false -> nil
        end
    end.

%% Extract an immediate index scale factor (defaulting to 8 when omitted), or -1 if dynamic.
xa_be_a64_imm_scale(OpSc) ->
    case (OpSc =:= nil orelse OpSc =:= []) of
        true -> 8;
        false -> case (xa_air_v_op_tag(OpSc) =:= 'imm-i') of
            true -> xa_air_v_op_arg1(OpSc);
            false -> -1
        end
    end.

%% Verify base and index GPRs are valid non-scratch registers (0..30 excluding x16/x17) for register-offset loads/stores.
xa_be_a64_reg_off_regs_ok_p(Bg, Ig) ->
    ((Bg >= 0) andalso (Bg =< 30) andalso (not (Bg =:= 16)) andalso (not (Bg =:= 17)) andalso (Ig >= 0) andalso (Ig =< 30) andalso (not (Ig =:= 16)) andalso (not (Ig =:= 17))).

%% Return the natural byte width (1, 2, 4, or 8) of an AIR scalar memory type.
xa_be_a64_mty_access_size(Mty) ->
    case ((Mty =:= "f64") orelse (Mty =:= "i64") orelse (Mty =:= "val") orelse (Mty =:= "ptr")) of
        true -> 8;
        false -> case ((Mty =:= "f32") orelse (Mty =:= "i32")) of
            true -> 4;
            false -> case (Mty =:= "i16") of
                true -> 2;
                false -> case ((Mty =:= "i8") orelse (Mty =:= "b1")) of
                    true -> 1;
                    false -> 8
                end
            end
        end
    end.

%% Lower `l.loadx` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset loads when scale is 1 or access-size.
xa_be_a64_emit_loadx(DstXloc, Args, Dty, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> Dty
end),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpIdx = al_nth(1, Rem),
    Nrem = xa_list_len(Rem),
    OpSc = case (Nrem >= 3) of
        true -> al_nth(2, Rem);
        false -> nil
    end,
    OpDisp = case (Nrem >= 4) of
        true -> al_nth(3, Rem);
        false -> nil
    end,
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    Ig = case (xa_air_v_op_tag(OpIdx) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpIdx), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVal = xa_be_a64_imm_scale(OpSc),
    Asz = xa_be_a64_mty_access_size(Mty),
    DispVal = xa_be_a64_disp_imm(OpDisp),
    RegoffOk = case al_truthy(xa_be_a64_reg_off_regs_ok_p(Bg, Ig)) of true -> ((not (DispVal =:= nil orelse DispVal =:= [])) andalso ((ScVal =:= 1) orelse (ScVal =:= Asz))); false -> nil end,
    Sbit = case (ScVal =:= 1) of
        true -> 0;
        false -> 1
    end,
    case al_truthy(RegoffOk) of
        true ->
            HasDisp = (not (DispVal =:= 0)),
            Base = case al_truthy(HasDisp) of
                true -> 16;
                false -> Bg
            end,
            St0 = case al_truthy(HasDisp) of
                true -> xa_be_a64_emit_add_off(16, Bg, DispVal, 17, St);
                false -> St
            end,
            case ((Mty =:= "f64") orelse (Mty =:= "f32")) of
                true -> Dx = xa_be_a64_op_fpr_id(DstXloc),
                Fop = case (Mty =:= "f64") of
                    true -> 'ldr-rd';
                    false -> 'ldr-rs'
                end,
                Gop = case (Mty =:= "f64") of
                    true -> 'ldr-rx';
                    false -> 'ldr-rw'
                end,
                case (Dx >= 0) of
                    true -> xa_be_a64_emit([Fop, Dx, Base, Ig, Sbit], St0);
                    false ->
                        _Th1 = St0,
                        _Th2 = xa_be_a64_emit([Gop, 16, Base, Ig, Sbit], _Th1),
                        xa_be_a64_store_gpr(DstXloc, 16, _Th2)
                end;
                false -> case (Mty =:= "b1") of
                    true -> Dg = xa_be_a64_op_gpr_id(DstXloc),
                    Rd = case (Dg >= 0) of
                        true -> Dg;
                        false -> 16
                    end,
                    _Th1_1 = St0,
                    _Th2_1 = xa_be_a64_emit(['ldr-rb', Rd, Base, Ig, 0], _Th1_1),
                    _Th3 = xa_be_a64_emit(['cmp-i', Rd, 0], _Th2_1),
                    _Th4 = xa_be_a64_emit([cset, Rd, "ne"], _Th3),
                    xa_be_a64_store_gpr(DstXloc, Rd, _Th4);
                    false -> Dg_1 = xa_be_a64_op_gpr_id(DstXloc),
                    Rd_1 = case (Dg_1 >= 0) of
                        true -> Dg_1;
                        false -> 16
                    end,
                    Lop = case (Mty =:= "i8") of
                        true -> 'ldrsb-rx';
                        false -> case (Mty =:= "i16") of
                            true -> 'ldrsh-rx';
                            false -> case (Mty =:= "i32") of
                                true -> 'ldrsw-rx';
                                false -> 'ldr-rx'
                            end
                        end
                    end,
                    _Th1_2 = St0,
                    _Th2_2 = xa_be_a64_emit([Lop, Rd_1, Base, Ig, Sbit], _Th1_2),
                    xa_be_a64_store_gpr(DstXloc, Rd_1, _Th2_2)
                end
            end;
        false ->
            _Th1_3 = St,
            _Th2_3 = xa_be_a64_emit_idx_addr(16, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, _Th1_3),
            xa_be_a64_load_from_mem(DstXloc, Mty, 16, 0, Fr, _Th2_3)
    end.

%% Lower `l.storex` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset stores when scale is 1 or access-size.
xa_be_a64_emit_storex(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpIdx = al_nth(1, Rem),
    Nrem = xa_list_len(Rem),
    OpVal = al_car(lists:reverse(Rem)),
    Vty = xa_air_v_op_type(OpVal, Valtbl),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> case (not (Vty =:= nil orelse Vty =:= [])) of
        true -> Vty;
        false -> "i64"
    end
end),
    OpSc = case (Nrem >= 4) of
        true -> al_nth(2, Rem);
        false -> nil
    end,
    OpDisp = case (Nrem >= 5) of
        true -> al_nth(3, Rem);
        false -> nil
    end,
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    Ig = case (xa_air_v_op_tag(OpIdx) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpIdx), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVal = xa_be_a64_imm_scale(OpSc),
    Asz = xa_be_a64_mty_access_size(Mty),
    DispVal = xa_be_a64_disp_imm(OpDisp),
    RegoffOk = case al_truthy(xa_be_a64_reg_off_regs_ok_p(Bg, Ig)) of true -> ((not (DispVal =:= nil orelse DispVal =:= [])) andalso ((ScVal =:= 1) orelse (ScVal =:= Asz))); false -> nil end,
    Sbit = case (ScVal =:= 1) of
        true -> 0;
        false -> 1
    end,
    case al_truthy(RegoffOk) of
        true ->
            HasDisp = (not (DispVal =:= 0)),
            Base = case al_truthy(HasDisp) of
                true -> 16;
                false -> Bg
            end,
            VVarP = (xa_air_v_op_tag(OpVal) =:= var),
            VXloc = case al_truthy(VVarP) of
                true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
                false -> nil
            end,
            Vg = case al_truthy(VVarP) of
                true -> xa_be_a64_op_gpr_id(VXloc);
                false -> -1
            end,
            Vx = case al_truthy(VVarP) of
                true -> xa_be_a64_op_fpr_id(VXloc);
                false -> -1
            end,
            Vtmp = case al_truthy(HasDisp) of
                true -> 17;
                false -> 16
            end,
            case ((Mty =:= "f64") orelse (Mty =:= "f32")) of
                true -> Fop = case (Mty =:= "f64") of
                    true -> 'str-rd';
                    false -> 'str-rs'
                end,
                case (Vx >= 0) of
                    true ->
                        St0 = case al_truthy(HasDisp) of
                            true -> xa_be_a64_emit_add_off(16, Bg, DispVal, 17, St);
                            false -> St
                        end,
                        xa_be_a64_emit([Fop, Vx, Base, Ig, Sbit], St0);
                    false ->
                        St0_1 = xa_be_a64_load_op_fpr_typed_with_tmp(OpVal, Mty, 30, 16, LocMap, Vmap, Fr, DataMap, St),
                        _Th1 = case al_truthy(HasDisp) of
                            true -> xa_be_a64_emit_add_off(16, Bg, DispVal, 17, St0_1);
                            false -> St0_1
                        end,
                        xa_be_a64_emit([Fop, 30, Base, Ig, Sbit], _Th1)
                end;
                false -> case (Mty =:= "b1") of
                    true -> St0_2 = begin
                        _Th1_1 = St,
                        _Th2 = xa_be_a64_load_op_gpr(OpVal, Vtmp, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                        _Th3 = xa_be_a64_emit(['cmp-i', Vtmp, 0], _Th2),
                        xa_be_a64_emit([cset, Vtmp, "ne"], _Th3)
                    end,
                    _Th1_2 = case al_truthy(HasDisp) of
                        true -> xa_be_a64_emit_add_off(16, Bg, DispVal, 17, St0_2);
                        false -> St0_2
                    end,
                    xa_be_a64_emit(['str-rb', Vtmp, Base, Ig, 0], _Th1_2);
                    false -> Sop = case (Mty =:= "i8") of
                        true -> 'str-rb';
                        false -> case (Mty =:= "i16") of
                            true -> 'str-rh';
                            false -> case (Mty =:= "i32") of
                                true -> 'str-rw';
                                false -> 'str-rx'
                            end
                        end
                    end,
                    case (Vg >= 0) of
                        true ->
                            St0_3 = case al_truthy(HasDisp) of
                                true -> xa_be_a64_emit_add_off(16, Bg, DispVal, 17, St);
                                false -> St
                            end,
                            xa_be_a64_emit([Sop, Vg, Base, Ig, Sbit], St0_3);
                        false ->
                            St0_4 = xa_be_a64_load_op_gpr(OpVal, Vtmp, LocMap, Vmap, Fr, nil, DataMap, St),
                            _Th1_3 = case al_truthy(HasDisp) of
                                true -> xa_be_a64_emit_add_off(16, Bg, DispVal, 17, St0_4);
                                false -> St0_4
                            end,
                            xa_be_a64_emit([Sop, Vtmp, Base, Ig, Sbit], _Th1_3)
                    end
                end
            end;
        false ->
            _Th1_4 = St,
            _Th2_1 = xa_be_a64_emit_idx_addr(16, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, _Th1_4),
            xa_be_a64_store_to_mem(Mty, 16, 0, OpVal, nil, LocMap, Vmap, Fr, DataMap, _Th2_1)
    end.

%% Lower `l.store.wb`: write slot, fast-skip fixnums/nil and nursery-only writes when no arena is active,
%% and call `rt_rem_slot` only for old-gen or arena-active pointer writes.
xa_be_a64_emit_store_wb(Args, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpOff = al_nth(1, Rem),
    OpVal = al_nth(2, Rem),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    LskipR = xa_be_a64_new_lbl(".Lwbs_", St),
    Lskip = al_car(LskipR),
    LcallR = xa_be_a64_new_lbl(".Lwbc_", al_cdr(LskipR)),
    Lcall = al_car(LcallR),
    St1 = begin
        _Th1 = al_cdr(LcallR),
        _Th2 = xa_be_a64_load_op_gpr(OpVal, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1),
        _Th3 = xa_be_a64_emit_store_off(x, 16, 29, Tmp0, 17, _Th2),
        _Th4 = xa_be_a64_emit_addr_add(0, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th3),
        xa_be_a64_emit_load_off(x, 1, 29, Tmp0, 17, _Th4)
    end,
    _Th1_1 = St1,
    _Th2_1 = xa_be_a64_emit(['str-x', 1, 0, 0], _Th1_1),
    _Th3_1 = xa_be_a64_emit(['tst-bm', 1, 0, 2], _Th2_1),
    _Th4_1 = xa_be_a64_emit([bcond, "eq", Lskip], _Th3_1),
    _Th5 = xa_be_a64_emit(['cmp-i', 1, 7], _Th4_1),
    _Th6 = xa_be_a64_emit([bcond, "eq", Lskip], _Th5),
    _Th7 = xa_be_a64_emit(['ldr-x', 16, 28, 16], _Th6),
    _Th8 = xa_be_a64_emit(['sub-r', 16, 0, 16], _Th7),
    _Th9 = xa_be_a64_emit(['ldr-x', 17, 28, 32], _Th8),
    _Th10 = xa_be_a64_emit(['cmp-r', 16, 17], _Th9),
    _Th11 = xa_be_a64_emit([bcond, "cs", Lcall], _Th10),
    _Th12 = xa_be_a64_emit_load_off(x, 16, 28, 65496, 17, _Th11),
    _Th13 = xa_be_a64_emit(['cmp-i', 16, 0], _Th12),
    _Th14 = xa_be_a64_emit([bcond, "ne", Lcall], _Th13),
    _Th15 = xa_be_a64_emit([b, Lskip], _Th14),
    _Th16 = xa_be_a64_emit([lbl, Lcall], _Th15),
    _Th17 = xa_be_a64_emit([bl, "rt_rem_slot"], _Th16),
    xa_be_a64_emit([lbl, Lskip], _Th17).

%% Emit fast bump-pointer allocation (`x27`/`x26`) for constant 8B-aligned sizes, supporting batched
%% nursery checks (`alloc-batch-total` / `alloc-batch-member`) and cold `rt_alloc` fallback.
xa_be_a64_emit_alloc_const_fast(DstXloc, N, Ntot, Hdr, BatchMemberP, St) ->
    Dg = xa_be_a64_op_gpr_id(DstXloc),
    RDst = case (Dg >= 0) of
        true -> Dg;
        false -> 0
    end,
    case al_truthy(BatchMemberP) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_a64_emit(['mov-rr', RDst, 27], _Th1),
            _Th3 = xa_be_a64_emit_add_off(27, 27, N, 16, _Th2),
            _Th4 = xa_be_a64_emit_imm64(16, Hdr, _Th3),
            _Th5 = xa_be_a64_emit(['str-x', 16, RDst, 0], _Th4),
            xa_be_a64_store_gpr(DstXloc, RDst, _Th5);
        false ->
            LslowR = xa_be_a64_new_lbl(".Lalslow_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_a64_new_lbl(".Laldon_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St1a = begin
                _Th1_1 = al_cdr(LdoneR),
                _Th2_1 = xa_be_a64_emit_add_off(16, 27, Ntot, 17, _Th1_1),
                _Th3_1 = xa_be_a64_emit(['cmp-r', 16, 26], _Th2_1),
                _Th4_1 = xa_be_a64_emit([bcond, "hi", Lslow], _Th3_1),
                xa_be_a64_emit(['mov-rr', RDst, 27], _Th4_1)
            end,
            St1 = case (Ntot =:= N) of
                true -> xa_be_a64_emit(['mov-rr', 27, 16], St1a);
                false -> xa_be_a64_emit_add_off(27, 27, N, 17, St1a)
            end,
            St2 = begin
                _Th1_2 = St1,
                _Th2_2 = xa_be_a64_emit_cold([lbl, Lslow], _Th1_2),
                xa_be_a64_emit_cold(['mov-rr', 0, 27], _Th2_2)
            end,
            St2b = [al_nth(0, St2), xa_be_a64_emit_imm64_onto(0, Ntot, al_nth(1, St2)), al_nth(2, St2)],
            St2c = xa_be_a64_emit_cold([bl, "rt_alloc"], St2b),
            St3 = case (Ntot > N) of
                true ->
                    C3 = xa_be_a64_emit_add_off_onto(27, 0, N, 17, al_nth(1, St2c)),
                    [al_nth(0, St2c), C3, al_nth(2, St2c)];
                false -> St2c
            end,
            St4 = case (RDst =:= 0) of
                true -> St3;
                false -> xa_be_a64_emit_cold(['mov-rr', RDst, 0], St3)
            end,
            St5 = begin
                _Th1_3 = St4,
                _Th2_3 = xa_be_a64_emit_cold([b, Ldone], _Th1_3),
                _Th3_2 = xa_be_a64_emit([lbl, Ldone], _Th2_3),
                _Th4_2 = xa_be_a64_emit_imm64(16, Hdr, _Th3_2),
                xa_be_a64_emit(['str-x', 16, RDst, 0], _Th4_2)
            end,
            xa_be_a64_store_gpr(DstXloc, RDst, St5)
    end.

%% Lower `l.alloc` and `l.alloc.fill`: const bump fast path or dynamic bounds/alignment check,
%% cold `rt_alloc` slow path, fill loop, and conditional old-gen/arena write-barrier recording.
xa_be_a64_emit_alloc(DstXloc, Args, Attrs, FillP, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    OpSz = al_nth(0, Args),
    OpHdr = al_nth(1, Args),
    SzImmP = case (xa_air_v_op_tag(OpSz) =:= 'imm-i') of true -> xa_be_a64_i32_fits(xa_air_v_op_arg1(OpSz)); false -> nil end,
    ImmRawSz = case al_truthy(SzImmP) of
        true -> xa_air_v_op_arg1(OpSz);
        false -> 0
    end,
    ImmOob = case al_truthy(SzImmP) of true -> ((ImmRawSz < 0) orelse (ImmRawSz > 536870912)); false -> nil end,
    ImmEffSz = case (al_truthy(SzImmP) andalso (not al_truthy(ImmOob))) of
        true ->
            A = xa_be_a64_align_up(ImmRawSz, 8),
            case (A < 8) of
                true -> 8;
                false -> A
            end;
        false -> 0
    end,
    ConstFastP = case (not al_truthy(FillP)) of true -> case al_truthy(SzImmP) of true -> ((not al_truthy(ImmOob)) andalso (ImmRawSz > 0) andalso (al_mod(ImmRawSz, 8) =:= 0) andalso (xa_air_v_op_tag(OpHdr) =:= 'imm-i')); false -> nil end; false -> nil end,
    case al_truthy(ConstFastP) of
        true ->
            BatchMemberP = xa_be_a64_attr_flag_p(Attrs, "alloc-batch-member"),
            BtH = xa_air_v_get_attr(Attrs, "alloc-batch-total"),
            Ntot = case ((not (BtH =:= nil orelse BtH =:= [])) andalso is_number(al_cdr(BtH)) andalso (al_cdr(BtH) >= ImmEffSz) andalso (al_cdr(BtH) =< 32768)) of
                true -> al_cdr(BtH);
                false -> ImmEffSz
            end,
            xa_be_a64_emit_alloc_const_fast(DstXloc, ImmEffSz, Ntot, xa_air_v_op_arg1(OpHdr), BatchMemberP, St);
        false ->
            OpFill = case al_truthy(FillP) of
                true -> al_nth(2, Args);
                false -> nil
            end,
            ValFillP = case al_truthy(FillP) of true -> begin
                Ft = xa_air_v_op_tag(OpFill),
                case (Ft =:= var) of
                    true ->
                        Fty = xa_air_v_op_type(OpFill, Valtbl),
                        ((Fty =:= nil orelse Fty =:= []) orelse (al_str(Fty) =:= "val"));
                    false -> ((Ft =:= 'imm-nil') orelse (Ft =:= 'imm-t') orelse (Ft =:= 'imm-sym') orelse (Ft =:= 'imm-str') orelse (Ft =:= 'imm-data') orelse (Ft =:= 'imm-quote'))
                end
            end; false -> nil end,
            LslowR = xa_be_a64_new_lbl(".Lalslow_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_a64_new_lbl(".Laldon_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            Tmp0 = xa_be_a64_fr_tmp0(Fr),
            Tmp1 = xa_be_a64_fr_tmp1(Fr),
            Tmp2 = xa_be_a64_fr_tmp2(Fr),
            Tmp3 = xa_be_a64_fr_tmp3(Fr),
            FillStageOff = xa_be_a64_stage_slot_off(Fr, 0),
            FillSlot = case al_truthy(ValFillP) of
                true -> FillStageOff;
                false -> Tmp2
            end,
            St1 = begin
                _Th1 = al_cdr(LdoneR),
                _Th2 = xa_be_a64_load_op_gpr(OpSz, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                _Th3 = xa_be_a64_emit_store_off(x, 16, 29, Tmp0, 17, _Th2),
                _Th4 = xa_be_a64_load_op_gpr(OpHdr, 16, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                xa_be_a64_emit_store_off(x, 16, 29, Tmp1, 17, _Th4)
            end,
            St2a = case al_truthy(FillP) of
                true ->
                    _Th1_1 = St1,
                    _Th2_1 = xa_be_a64_load_op_gpr(OpFill, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_a64_emit_store_off(x, 16, 29, FillSlot, 17, _Th2_1);
                false -> St1
            end,
            St2 = begin
                _Th1_2 = St2a,
                _Th2_2 = xa_be_a64_emit_load_off(x, 0, 29, Tmp0, 17, _Th1_2),
                xa_be_a64_emit_load_off(x, 1, 29, Tmp1, 17, _Th2_2)
            end,
            St3 = case al_truthy(ImmOob) of
                true -> xa_be_a64_emit([b, Lslow], St2);
                false -> case al_truthy(SzImmP) of
                    true -> _Th1_3 = St2,
                    _Th2_3 = xa_be_a64_emit_imm64(16, ImmEffSz, _Th1_3),
                    _Th3_1 = xa_be_a64_emit_store_off(x, 16, 29, Tmp0, 17, _Th2_3),
                    xa_be_a64_emit_add_off(16, 27, ImmEffSz, 17, _Th3_1);
                    false -> LnzR = xa_be_a64_new_lbl(".Laln0_", St2),
                    Lnz = al_car(LnzR),
                    _Th1_4 = al_cdr(LnzR),
                    _Th2_4 = xa_be_a64_emit_imm64(16, 536870912, _Th1_4),
                    _Th3_2 = xa_be_a64_emit(['cmp-r', 0, 16], _Th2_4),
                    _Th4_1 = xa_be_a64_emit([bcond, "hi", Lslow], _Th3_2),
                    _Th5 = xa_be_a64_emit(['cmp-i', 0, 0], _Th4_1),
                    _Th6 = xa_be_a64_emit([bcond, "gt", Lnz], _Th5),
                    _Th7 = xa_be_a64_emit([movz, 0, 8, 0], _Th6),
                    _Th8 = xa_be_a64_emit([lbl, Lnz], _Th7),
                    _Th9 = xa_be_a64_emit(['add-i', 0, 0, 7], _Th8),
                    _Th10 = xa_be_a64_emit_bitm('and-bm', 'and-r', 0, 0, -8, 16, _Th9),
                    _Th11 = xa_be_a64_emit_store_off(x, 0, 29, Tmp0, 17, _Th10),
                    xa_be_a64_emit(['add-r', 16, 27, 0], _Th11)
                end
            end,
            St4 = case al_truthy(ImmOob) of
                true -> St3;
                false ->
                    _Th1_5 = St3,
                    _Th2_5 = xa_be_a64_emit(['cmp-r', 16, 26], _Th1_5),
                    _Th3_3 = xa_be_a64_emit([bcond, "hi", Lslow], _Th2_5),
                    _Th4_2 = xa_be_a64_emit(['mov-rr', 0, 27], _Th3_3),
                    _Th5_1 = xa_be_a64_emit(['mov-rr', 27, 16], _Th4_2),
                    xa_be_a64_emit(['str-x', 1, 0, 0], _Th5_1)
            end,
            CBody = begin
                TA = xa_be_a64_emit_load_off_onto(x, 0, 29, Tmp0, 17, [[lbl, Lslow] | al_nth(1, St4)]),
                TA
            end,
            St5a = [al_nth(0, St4), CBody, al_nth(2, St4)],
            St5b = begin
                _Th1_6 = St5a,
                xa_be_a64_emit_cold([bl, "rt_alloc"], _Th1_6)
            end,
            CBody2 = begin
                L1 = xa_be_a64_emit_load_off_onto(x, 1, 29, Tmp1, 17, al_nth(1, St5b)),
                L2 = [['str-x', 1, 0, 0] | L1],
                L3 = [[b, Ldone] | L2],
                L3
            end,
            St5 = [al_nth(0, St5b), CBody2, al_nth(2, St5b)],
            St6 = xa_be_a64_emit([lbl, Ldone], St5),
            case (not al_truthy(FillP)) of
                true -> xa_be_a64_store_gpr(DstXloc, 0, St6);
                false ->
                    LloopR = xa_be_a64_new_lbl(".Lalfill_", St6),
                    Lloop = al_car(LloopR),
                    LfendR = xa_be_a64_new_lbl(".Lalfdn_", al_cdr(LloopR)),
                    Lfend = al_car(LfendR),
                    St7 = begin
                        _Th1_7 = al_cdr(LfendR),
                        _Th2_6 = xa_be_a64_emit_load_off(x, 1, 29, Tmp0, 17, _Th1_7),
                        _Th3_4 = xa_be_a64_emit_load_off(x, 2, 29, FillSlot, 17, _Th2_6),
                        _Th4_3 = xa_be_a64_emit(['add-i', 3, 0, 8], _Th3_4),
                        _Th5_2 = xa_be_a64_emit(['add-r', 4, 0, 1], _Th4_3),
                        _Th6_1 = xa_be_a64_emit([lbl, Lloop], _Th5_2),
                        _Th7_1 = xa_be_a64_emit(['cmp-r', 3, 4], _Th6_1),
                        _Th8_1 = xa_be_a64_emit([bcond, "cs", Lfend], _Th7_1),
                        _Th9_1 = xa_be_a64_emit(['str-x', 2, 3, 0], _Th8_1),
                        _Th10_1 = xa_be_a64_emit(['add-i', 3, 3, 8], _Th9_1),
                        _Th11_1 = xa_be_a64_emit([b, Lloop], _Th10_1),
                        xa_be_a64_emit([lbl, Lfend], _Th11_1)
                    end,
                    case (not al_truthy(ValFillP)) of
                        true -> xa_be_a64_store_gpr(DstXloc, 0, St7);
                        false ->
                            LwbR = xa_be_a64_new_lbl(".Lalwb_", St7),
                            Lwb = al_car(LwbR),
                            LwbnR = xa_be_a64_new_lbl(".Lalwbn_", al_cdr(LwbR)),
                            Lwbn = al_car(LwbnR),
                            LwbdnR = xa_be_a64_new_lbl(".Lalwbdn_", al_cdr(LwbnR)),
                            Lwbdn = al_car(LwbdnR),
                            LskipR = xa_be_a64_new_lbl(".Lalwbsk_", al_cdr(LwbdnR)),
                            Lskip = al_car(LskipR),
                            St8 = begin
                                _Th1_8 = al_cdr(LskipR),
                                _Th2_7 = xa_be_a64_emit(['tst-bm', 2, 0, 2], _Th1_8),
                                _Th3_5 = xa_be_a64_emit([bcond, "eq", Lskip], _Th2_7),
                                _Th4_4 = xa_be_a64_emit(['cmp-i', 2, 7], _Th3_5),
                                _Th5_3 = xa_be_a64_emit([bcond, "eq", Lskip], _Th4_4),
                                _Th6_2 = xa_be_a64_emit(['ldr-x', 5, 28, 16], _Th5_3),
                                _Th7_2 = xa_be_a64_emit(['sub-r', 16, 0, 5], _Th6_2),
                                _Th8_2 = xa_be_a64_emit(['ldr-x', 5, 28, 32], _Th7_2),
                                _Th9_2 = xa_be_a64_emit(['cmp-r', 16, 5], _Th8_2),
                                _Th10_2 = xa_be_a64_emit([bcond, "cs", Lwb], _Th9_2),
                                _Th11_2 = xa_be_a64_emit_load_off(x, 16, 28, 65496, 17, _Th10_2),
                                _Th12 = xa_be_a64_emit(['cmp-i', 16, 0], _Th11_2),
                                _Th13 = xa_be_a64_emit([bcond, "ne", Lwb], _Th12),
                                _Th14 = xa_be_a64_emit([b, Lskip], _Th13),
                                _Th15 = xa_be_a64_emit([lbl, Lwb], _Th14),
                                _Th16 = xa_be_a64_emit_store_off(x, 0, 29, Tmp1, 17, _Th15),
                                _Th17 = xa_be_a64_emit(['add-i', 3, 0, 8], _Th16),
                                _Th18 = xa_be_a64_emit_store_off(x, 3, 29, Tmp2, 17, _Th17),
                                _Th19 = xa_be_a64_emit_store_off(x, 4, 29, Tmp3, 17, _Th18),
                                _Th20 = xa_be_a64_emit([lbl, Lwbn], _Th19),
                                _Th21 = xa_be_a64_emit_load_off(x, 3, 29, Tmp2, 17, _Th20),
                                _Th22 = xa_be_a64_emit_load_off(x, 4, 29, Tmp3, 17, _Th21),
                                _Th23 = xa_be_a64_emit(['cmp-r', 3, 4], _Th22),
                                _Th24 = xa_be_a64_emit([bcond, "cs", Lwbdn], _Th23),
                                _Th25 = xa_be_a64_emit(['mov-rr', 0, 3], _Th24),
                                _Th26 = xa_be_a64_emit_load_off(x, 1, 29, FillStageOff, 17, _Th25),
                                _Th27 = xa_be_a64_emit([bl, "rt_rem_slot"], _Th26),
                                _Th28 = xa_be_a64_emit_load_off(x, 3, 29, Tmp2, 17, _Th27),
                                _Th29 = xa_be_a64_emit(['add-i', 3, 3, 8], _Th28),
                                _Th30 = xa_be_a64_emit_store_off(x, 3, 29, Tmp2, 17, _Th29),
                                _Th31 = xa_be_a64_emit([b, Lwbn], _Th30),
                                _Th32 = xa_be_a64_emit([lbl, Lwbdn], _Th31),
                                _Th33 = xa_be_a64_emit_load_off(x, 0, 29, Tmp1, 17, _Th32),
                                _Th34 = xa_be_a64_emit([lbl, Lskip], _Th33),
                                _Th35 = xa_be_a64_emit([movz, 16, 7, 0], _Th34),
                                xa_be_a64_emit_store_off(x, 16, 29, FillStageOff, 17, _Th35)
                            end,
                            xa_be_a64_store_gpr(DstXloc, 0, St8)
                    end
            end
    end.

%% Initialize captured environment slots of a newly allocated closure via `rt_rem_slot` write barriers.
xa_be_a64_emit_fill_clo_env(Envs, Idx, Fr, St) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> St;
        false ->
            CloOff = xa_be_a64_stage_slot_off(Fr, 0),
            EnvOff = xa_be_a64_stage_slot_off(Fr, al_wrap((Idx + 1))),
            SlotOff = al_wrap((36 + al_wrap((8 * Idx)))),
            xa_be_a64_emit_fill_clo_env(al_cdr(Envs), al_wrap((Idx + 1)), Fr, begin
    _Th1 = St,
    _Th2 = xa_be_a64_emit_load_off(x, 0, 29, CloOff, 17, _Th1),
    _Th3 = xa_be_a64_emit_add_off(0, 0, SlotOff, 17, _Th2),
    _Th4 = xa_be_a64_emit_load_off(x, 1, 29, EnvOff, 17, _Th3),
    xa_be_a64_emit([bl, "rt_rem_slot"], _Th4)
end)
    end.

%% Store operands sequentially into GC-rooted staging slots across a safepoint.
xa_be_a64_stage_args_loop(Args, Idx, BaseSlot, LocMap, Vmap, Fr, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false ->
            Off = xa_be_a64_gc_slot_off(al_wrap((BaseSlot + Idx))),
            xa_be_a64_stage_args_loop(al_cdr(Args), al_wrap((Idx + 1)), BaseSlot, LocMap, Vmap, Fr, DataMap, begin
    _Th1 = St,
    _Th2 = xa_be_a64_load_op_gpr(al_car(Args), 16, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    xa_be_a64_emit_store_off(x, 16, 29, Off, 17, _Th2)
end)
    end.

%% Stage variadic/closure arguments in reverse GC-slot order so `[argv_ptr + 8*j]` ascends with `j`.
xa_be_a64_stage_argv_loop(Args, J, Argc, Fr, LocMap, Vmap, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false ->
            Off = xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(Fr) + al_wrap((al_wrap((Argc - 1)) - J))))),
            xa_be_a64_stage_argv_loop(al_cdr(Args), al_wrap((J + 1)), Argc, Fr, LocMap, Vmap, DataMap, begin
    _Th1 = St,
    _Th2 = xa_be_a64_load_op_gpr(al_car(Args), 16, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    xa_be_a64_emit_store_off(x, 16, 29, Off, 17, _Th2)
end)
    end.

%% Tail-recursively overwrite staged GC slots with tagged nil (`x16 = 7`).
xa_be_a64_scrub_stage_slots_loop(Idx, Cnt, Fr, St) ->
    case (Idx >= Cnt) of
        true -> St;
        false ->
            Off = xa_be_a64_stage_slot_off(Fr, Idx),
            xa_be_a64_scrub_stage_slots_loop(al_wrap((Idx + 1)), Cnt, Fr, xa_be_a64_emit_store_off(x, 16, 29, Off, 17, St))
    end.

%% Scrub used GC staging slots back to tagged nil after a call so dead pointers are not retained.
xa_be_a64_scrub_stage_slots(Cnt, Fr, St) ->
    case (Cnt =< 0) of
        true -> St;
        false ->
            St1 = xa_be_a64_emit([movz, 16, 7, 0], St),
            xa_be_a64_scrub_stage_slots_loop(0, Cnt, Fr, St1)
    end.

%% Lower `h.clo.new`: load static tag-4 closure pointer when 0 captures, else stage captures,
%% call `rt_alloc_clo`, populate env slots with write barriers, and scrub staging slots.
xa_be_a64_emit_clo_new(DstXloc, Args, FnLblMap, LocMap, Vmap, Fr, DataMap, St) ->
    Fname = xa_air_v_callee_name(Args),
    Envs = al_cdr(Args),
    Nenv = xa_list_len(Envs),
    case (Nenv =:= 0) of
        true ->
            Clbl = xa_be_a64_clo_lbl(Fname, FnLblMap),
            case (Clbl =:= nil orelse Clbl =:= []) of
                true -> error(("Unknown builtin closure: " ++ Fname));
                false ->
                    RD = case (xa_be_a64_op_gpr_id(DstXloc) >= 0) of
                        true -> xa_be_a64_op_gpr_id(DstXloc);
                        false -> 16
                    end,
                    _Th1 = St,
                    _Th2 = xa_be_a64_emit(['adr-lbl', RD, Clbl], _Th1),
                    _Th3 = xa_be_a64_emit(['add-i', RD, RD, 4], _Th2),
                    xa_be_a64_store_gpr(DstXloc, RD, _Th3)
            end;
        false ->
            Flbl = xa_be_a64_fn_lbl(Fname, FnLblMap),
            Fh = xa_sb_get_val(Fname, FnLblMap),
            Arity = case (Fh =:= nil orelse Fh =:= []) of
                true -> 0;
                false -> al_nth(2, Fh)
            end,
            CloOff = xa_be_a64_stage_slot_off(Fr, 0),
            St1 = xa_be_a64_stage_args_loop(Envs, 1, xa_be_a64_fr_stage_start(Fr), LocMap, Vmap, Fr, DataMap, St),
            _Th1_2 = begin
                _Th1_1 = St1,
                _Th2_1 = xa_be_a64_emit(['adr-lbl', 0, Flbl], _Th1_1),
                _Th3_1 = xa_be_a64_emit_imm64(1, Arity, _Th2_1),
                _Th4 = xa_be_a64_emit_imm64(2, Nenv, _Th3_1),
                _Th5 = xa_be_a64_emit([movz, 3, 7, 0], _Th4),
                _Th6 = xa_be_a64_emit([bl, "rt_alloc_clo"], _Th5),
                xa_be_a64_emit_store_off(x, 0, 29, CloOff, 17, _Th6)
            end,
            _Th2_2 = xa_be_a64_emit_fill_clo_env(Envs, 0, Fr, _Th1_2),
            _Th3_2 = xa_be_a64_load_gpr([mem | CloOff], 0, _Th2_2),
            _Th4_1 = xa_be_a64_scrub_stage_slots(al_wrap((1 + Nenv)), Fr, _Th3_2),
            xa_be_a64_store_gpr(DstXloc, 0, _Th4_1)
    end.

%% Direct fixed-arg call setup (a0..a7 -> x0..x7, d0..d7, overflow -> [x28 + 512..])
xa_be_a64_split_call_args(Args, Gidx, Fidx, Eidx, Vmap, Valtbl, LocMap, RegPairs, ImmRegs, Extras) ->
    case (Args =:= nil orelse Args =:= []) of
        true ->
            case (Eidx > 1024) of
                true -> error(("A64 call extra-args overflow: max 1024 qwords, got " ++ al_str(Eidx)));
                false -> [lists:reverse(RegPairs), lists:reverse(ImmRegs), lists:reverse(Extras), Eidx]
            end;
        false ->
            Op = al_car(Args),
            Tag = xa_air_v_op_tag(Op),
            Oty = xa_air_v_op_type(Op, Valtbl),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Oty =:= nil orelse Oty =:= []) of
    true -> "val";
    false -> Oty
end)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            SimdP = (Rk =:= simd),
            Targs = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"],
            Tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"],
            case al_truthy(FpOrSimd) of
                true -> case (Fidx < 8) of
                    true -> DstReg = al_nth(Fidx, Tfp),
                    case (Tag =:= var) of
                        true ->
                            Loc0 = xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(Op), Vmap), LocMap),
                            Loc = case (al_truthy(SimdP) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                                true -> ['simd-slot', al_nth(1, Loc0)];
                                false -> Loc0
                            end,
                            xa_be_a64_split_call_args(al_cdr(Args), Gidx, al_wrap((Fidx + 1)), Eidx, Vmap, Valtbl, LocMap, [[DstReg | Loc] | RegPairs], ImmRegs, Extras);
                        false -> xa_be_a64_split_call_args(al_cdr(Args), Gidx, al_wrap((Fidx + 1)), Eidx, Vmap, Valtbl, LocMap, RegPairs, [[DstReg | Op] | ImmRegs], Extras)
                    end;
                    false -> case (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(Eidx, Rk))) of
                        true -> error(("A64 call extra-args overflow at slot " ++ al_str(Eidx)));
                        false -> xa_be_a64_split_call_args(al_cdr(Args), Gidx, al_wrap((Fidx + 1)), al_wrap((Eidx + case al_truthy(SimdP) of
    true -> 2;
    false -> 1
end)), Vmap, Valtbl, LocMap, RegPairs, ImmRegs, [[Eidx, Rk, Op] | Extras])
                    end
                end;
                false -> case (Gidx < 8) of
                    true -> DstReg_1 = al_nth(Gidx, Targs),
                    case (Tag =:= var) of
                        true ->
                            Loc_1 = xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(Op), Vmap), LocMap),
                            xa_be_a64_split_call_args(al_cdr(Args), al_wrap((Gidx + 1)), Fidx, Eidx, Vmap, Valtbl, LocMap, [[DstReg_1 | Loc_1] | RegPairs], ImmRegs, Extras);
                        false -> xa_be_a64_split_call_args(al_cdr(Args), al_wrap((Gidx + 1)), Fidx, Eidx, Vmap, Valtbl, LocMap, RegPairs, [[DstReg_1 | Op] | ImmRegs], Extras)
                    end;
                    false -> case (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(Eidx, gpr))) of
                        true -> error(("A64 call extra-args overflow at slot " ++ al_str(Eidx)));
                        false -> xa_be_a64_split_call_args(al_cdr(Args), al_wrap((Gidx + 1)), Fidx, al_wrap((Eidx + 1)), Vmap, Valtbl, LocMap, RegPairs, ImmRegs, [[Eidx, gpr, Op] | Extras])
                    end
                end
            end
    end.

%% Store each overflow call argument (>8 GPR / >8 FPR) into `[x28 + 512 + 8*eidx]`, preserving saved `t0`.
xa_be_a64_store_extra_call_args_loop(Extras, T0, Tmp0, LocMap, Vmap, Fr, DataMap, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            It = al_car(Extras),
            Eidx = al_nth(0, It),
            Rk = al_nth(1, It),
            _Chk = case al_truthy(xa_be_a64_extra_arg_slot_ok_p(Eidx, Rk)) of
                true -> nil;
                false -> error(("A64 call extra-args overflow at slot " ++ al_str(Eidx)))
            end,
            Op = al_nth(2, It),
            Off = al_wrap((512 + al_wrap((8 * Eidx)))),
            St1 = case (Rk =:= simd) of
                true -> _Th1 = St,
                _Th2 = xa_be_a64_load_op_fpr(Op, 30, LocMap, Vmap, Fr, DataMap, _Th1),
                xa_be_a64_emit_store_off(q, 30, 28, Off, 17, _Th2);
                false -> case (Rk =:= fp) of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_a64_load_op_fpr(Op, 30, LocMap, Vmap, Fr, DataMap, _Th1_1),
                    xa_be_a64_emit_store_off(d, 30, 28, Off, 17, _Th2_1);
                    false -> InT0P = ((xa_air_v_op_tag(Op) =:= var) andalso (xa_be_a64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr) =:= [gpr | T0])),
                    St0 = case al_truthy(InT0P) of
                        true -> xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, St);
                        false -> xa_be_a64_load_op_gpr(Op, T0, LocMap, Vmap, Fr, nil, DataMap, St)
                    end,
                    xa_be_a64_emit_store_off(x, T0, 28, Off, 17, St0)
                end
            end,
            xa_be_a64_store_extra_call_args_loop(al_cdr(Extras), T0, Tmp0, LocMap, Vmap, Fr, DataMap, St1)
    end.

%% Spill overflow call arguments into `[x28 + 512..]` and store the qword count in `[x28 + 200]`.
xa_be_a64_store_extra_call_args(Extras, NQwords, LocMap, Vmap, Fr, DataMap, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            T0 = xa_be_a64_pick_gpr_temp(nil),
            Tmp0 = xa_be_a64_fr_tmp0(Fr),
            _Th1 = St,
            _Th2 = xa_be_a64_emit_store_off(x, T0, 29, Tmp0, 17, _Th1),
            _Th3 = xa_be_a64_store_extra_call_args_loop(Extras, T0, Tmp0, LocMap, Vmap, Fr, DataMap, _Th2),
            _Th4 = xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th3),
            _Th5 = xa_be_a64_emit_imm64(16, NQwords, _Th4),
            xa_be_a64_emit(['str-x', 16, 28, 200], _Th5)
    end.

%% Load immediate GPR and FPR call arguments after register-to-register parcopies finish.
xa_be_a64_load_imm_call_args(ImmRegs, LocMap, Vmap, Fr, DataMap, St) ->
    case (ImmRegs =:= nil orelse ImmRegs =:= []) of
        true -> St;
        false ->
            It = al_car(ImmRegs),
            Rname = al_car(It),
            Op = al_cdr(It),
            Gid = xa_be_a64_gpr_id(Rname),
            case (Gid >= 0) of
                true -> xa_be_a64_load_imm_call_args(al_cdr(ImmRegs), LocMap, Vmap, Fr, DataMap, xa_be_a64_load_const_reg(Op, Gid, nil, DataMap, St));
                false ->
                    Fid = xa_be_a64_fpr_id(Rname),
                    xa_be_a64_load_imm_call_args(al_cdr(ImmRegs), LocMap, Vmap, Fr, DataMap, xa_be_a64_load_op_fpr(Op, Fid, LocMap, Vmap, Fr, DataMap, St))
            end
    end.

%% Prepare arguments for a fixed-arity direct call: overflow args to `[x28 + 512..]`,
%% cycle-free parcopy into `x0..x7` / `d0..d7`, then immediate loads.
xa_be_a64_emit_fixed_args_setup(Args, ExtraPairs, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Sp = xa_be_a64_split_call_args(Args, 0, 0, 0, Vmap, Valtbl, LocMap, nil, nil, nil),
    RegPairs = xa_append_fast(al_nth(0, Sp), ExtraPairs),
    ImmRegs = al_nth(1, Sp),
    Extras = al_nth(2, Sp),
    NQwords = al_nth(3, Sp),
    St1 = xa_be_a64_store_extra_call_args(Extras, NQwords, LocMap, Vmap, Fr, DataMap, St),
    Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(RegPairs, "x16")
    end,
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> error(("A64 call parcopy error: " ++ al_nth(1, Movs)));
        false ->
            _Th1 = St1,
            _Th2 = xa_be_a64_emit_parcopy_movs(Movs, Fr, _Th1),
            xa_be_a64_load_imm_call_args(ImmRegs, LocMap, Vmap, Fr, DataMap, _Th2)
    end.

%% MV Return / Receive (MV_REG_COUNT = 8 -> x0..x7; overflow 8+ in [x28 + 232..])
%% Map multi-value return index 0..7 to its AAPCS64 return GPR (`"x0"`..`"x7"`).
xa_be_a64_mv_reg_for_idx(I) ->
    case I of
        0 -> "x0";
        1 -> "x1";
        2 -> "x2";
        3 -> "x3";
        4 -> "x4";
        5 -> "x5";
        6 -> "x6";
        7 -> "x7";
        _ -> nil
    end.

%% Fill live secondary multi-value destinations with tagged nil when the callee returned a single value.
xa_be_a64_emit_recv_fill_nil_xlocs(Xlocs, Lives, St) ->
    case ((Xlocs =:= nil orelse Xlocs =:= []) orelse (Lives =:= nil orelse Lives =:= [])) of
        true -> St;
        false ->
            xa_be_a64_emit_recv_fill_nil_xlocs(al_cdr(Xlocs), al_cdr(Lives), case al_truthy(al_car(Lives)) of
    true -> xa_be_a64_store_const_xloc(al_car(Xlocs), ['imm-nil'], nil, nil, St);
    false -> St
end)
    end.

%% Build parcopy pairs moving secondary return values (`x1..x7`) into live destination locations.
xa_be_a64_mv_build_parcopy_1to7(RawLocs, Lives, Idx, Acc) ->
    case ((RawLocs =:= nil orelse RawLocs =:= []) orelse (Lives =:= nil orelse Lives =:= []) orelse (Idx >= 8)) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(al_car(Lives)) of
            true -> xa_be_a64_mv_build_parcopy_1to7(al_cdr(RawLocs), al_cdr(Lives), al_wrap((Idx + 1)), [[al_car(RawLocs) | xa_be_a64_mv_reg_for_idx(Idx)] | Acc]);
            false -> xa_be_a64_mv_build_parcopy_1to7(al_cdr(RawLocs), al_cdr(Lives), al_wrap((Idx + 1)), Acc)
        end
    end.

%% Clamp unused secondary return registers (`x1..x7`) to tagged nil (`x16 = 7`) using `csel` against `mv-count`.
xa_be_a64_clamp_mv_regs_loop(Idx, N, MaxN, St) ->
    case (Idx > MaxN) of
        true -> St;
        false ->
            xa_be_a64_clamp_mv_regs_loop(al_wrap((Idx + 1)), N, MaxN, begin
    _Th1 = St,
    _Th2 = xa_be_a64_emit(['cmp-i', 17, Idx], _Th1),
    xa_be_a64_emit([csel, Idx, Idx, 16, "gt"], _Th2)
end)
    end.

%% Bounds-check multi-value return index >=8 against the 4-qword thread-context mv-roots area (TC 232..263).
xa_be_a64_mv_off_ok_p(Idx) ->
    (al_wrap((232 + al_wrap((8 * al_wrap((Idx - 8)))))) < 264).

%% Verify FP/SIMD return count fits within `d0..d7` (max 8 registers).
xa_be_a64_fp_ret_count_ok_p(N) ->
    (N =< 8).

%% Receive multi-value return slots 8..11 from `[x28 + 232..256]`, clamping missing values to nil via `mv-count`.
xa_be_a64_emit_recv_mv_extra_8plus(Xlocs, Lives, Idx, Fr, St) ->
    case ((Xlocs =:= nil orelse Xlocs =:= []) orelse (Lives =:= nil orelse Lives =:= [])) of
        true -> St;
        false -> case (not al_truthy(xa_be_a64_mv_off_ok_p(Idx))) of
            true -> error(("A64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
            false -> case (not al_truthy(al_car(Lives))) of
                true -> xa_be_a64_emit_recv_mv_extra_8plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), Fr, St);
                false -> Xloc = al_car(Xlocs),
                Tmp1 = xa_be_a64_fr_tmp1(Fr),
                TcOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 8)))))),
                LnilR = xa_be_a64_new_lbl(".Lmv8n_", St),
                Lnil = al_car(LnilR),
                LdoneR = xa_be_a64_new_lbl(".Lmv8d_", al_cdr(LnilR)),
                Ldone = al_car(LdoneR),
                St1 = begin
                    _Th1 = al_cdr(LdoneR),
                    _Th2 = xa_be_a64_emit_load_off(x, 16, 29, Tmp1, 17, _Th1),
                    _Th3 = xa_be_a64_emit(['cmp-i', 16, Idx], _Th2),
                    xa_be_a64_emit([bcond, "le", Lnil], _Th3)
                end,
                St2 = case (al_car(Xloc) =:= gpr) of
                    true -> xa_be_a64_emit_load_off(x, al_cdr(Xloc), 28, TcOff, 17, St1);
                    false ->
                        _Th1_1 = St1,
                        _Th2_1 = xa_be_a64_emit_load_off(x, 16, 28, TcOff, 17, _Th1_1),
                        xa_be_a64_store_gpr(Xloc, 16, _Th2_1)
                end,
                St3 = begin
                    _Th1_2 = St2,
                    _Th2_2 = xa_be_a64_emit([b, Ldone], _Th1_2),
                    _Th3_1 = xa_be_a64_emit([lbl, Lnil], _Th2_2),
                    _Th4 = xa_be_a64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, _Th3_1),
                    xa_be_a64_emit([lbl, Ldone], _Th4)
                end,
                xa_be_a64_emit_recv_mv_extra_8plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), Fr, St3)
            end
        end
    end.

%% Skip the first `n` elements of a list (used to slice return destinations 8+).
xa_be_a64_drop_first_n(Xs, N) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> Xs;
        false -> xa_be_a64_drop_first_n(al_cdr(Xs), al_wrap((N - 1)))
    end.

%% Cycle-free multi-value GPR receiver shared by calls and catch handlers: checks `[x28+224] == x29`,
%% nil-clamps `x1..x7`, runs parcopy, loads overflow slots 8..11, and clears the MV marker.
xa_be_a64_emit_mv_gpr_recv_core(RaLocs, Xlocs, LiveFlags, Fr, SkipClearMarkerP, St) ->
    N = xa_list_len(Xlocs),
    LsngR = xa_be_a64_new_lbl(".Lmvsng_", St),
    Lsng = al_car(LsngR),
    LdoneR = xa_be_a64_new_lbl(".Lmvdon_", al_cdr(LsngR)),
    Ldone = al_car(LdoneR),
    Xloc0 = al_car(Xlocs),
    Live0 = al_car(LiveFlags),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    Tmp1 = xa_be_a64_fr_tmp1(Fr),
    Pairs17 = xa_be_a64_mv_build_parcopy_1to7(al_cdr(RaLocs), al_cdr(LiveFlags), 1, nil),
    Movs17 = case (Pairs17 =:= nil orelse Pairs17 =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(Pairs17, "x16")
    end,
    MaxReg = case (N > 8) of
        true -> 7;
        false -> al_wrap((N - 1))
    end,
    St1 = begin
        _Th1 = al_cdr(LdoneR),
        _Th2 = xa_be_a64_emit(['ldr-x', 16, 28, 224], _Th1),
        _Th3 = xa_be_a64_emit(['cmp-r', 16, 29], _Th2),
        _Th4 = xa_be_a64_emit([bcond, "ne", Lsng], _Th3),
        _Th5 = xa_be_a64_emit_store_off(x, 0, 29, Tmp0, 17, _Th4),
        _Th6 = xa_be_a64_emit(['ldr-x', 17, 28, 216], _Th5),
        _Th7 = xa_be_a64_emit_store_off(x, 17, 29, Tmp1, 17, _Th6),
        _Th8 = xa_be_a64_emit([movz, 16, 7, 0], _Th7),
        xa_be_a64_clamp_mv_regs_loop(1, MaxReg, 7, _Th8)
    end,
    St2 = case ((is_list(Movs17) andalso Movs17 =/= []) andalso (al_car(Movs17) =:= err)) of
        true -> error(("A64 MV recv parcopy error: " ++ al_nth(1, Movs17)));
        false -> xa_be_a64_emit_parcopy_movs(Movs17, Fr, St1)
    end,
    Rest8 = xa_be_a64_drop_first_n(Xlocs, 8),
    Rest8L = xa_be_a64_drop_first_n(LiveFlags, 8),
    St3 = xa_be_a64_emit_recv_mv_extra_8plus(Rest8, Rest8L, 8, Fr, St2),
    St4 = case al_truthy(Live0) of
        true ->
            _Th1_1 = St3,
            _Th2_1 = xa_be_a64_emit_load_off(x, 16, 29, Tmp0, 17, _Th1_1),
            xa_be_a64_store_gpr(Xloc0, 16, _Th2_1);
        false -> St3
    end,
    St5 = begin
        _Th1_2 = St4,
        _Th2_2 = xa_be_a64_emit([b, Ldone], _Th1_2),
        xa_be_a64_emit([lbl, Lsng], _Th2_2)
    end,
    St6 = case al_truthy(Live0) of
        true -> xa_be_a64_store_gpr(Xloc0, 0, St5);
        false -> St5
    end,
    St7 = begin
        _Th1_3 = St6,
        _Th2_3 = xa_be_a64_emit_recv_fill_nil_xlocs(al_cdr(Xlocs), al_cdr(LiveFlags), _Th1_3),
        xa_be_a64_emit([lbl, Ldone], _Th2_3)
    end,
    case al_truthy(SkipClearMarkerP) of
        true -> St7;
        false -> xa_be_a64_emit(['str-x', 31, 28, 224], St7)
    end.

%% Check whether a named vreg is live according to RA intervals.
xa_be_a64_vname_live_p(Vname, Vmap, LiveM) ->
    Vid = xa_sb_get_val(Vname, Vmap),
    case (not (Vid =:= nil orelse Vid =:= [])) of true -> xa_sb_has_p(Vid, LiveM); false -> nil end.

%% Partition call return destinations into GPR return lanes and `d0..d7` FP/SIMD parcopy pairs.
xa_be_a64_split_recv_dsts(Dsts, LocMap, Vmap, Fr, Fidx, GprRa, GprXl, GprLive, FpPairs) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [lists:reverse(GprRa), lists:reverse(GprXl), lists:reverse(GprLive), lists:reverse(FpPairs)];
        false ->
            D = al_car(Dsts),
            Dname = xa_air_v_dst_name(D),
            Dty = xa_air_v_dst_type(D),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(Dty)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            Vid = xa_sb_get_val(Dname, Vmap),
            LiveP = xa_sb_has_p(Vid, xa_be_a64_fr_live_m(Fr)),
            Loc0 = xa_sb_get_val(Vid, LocMap),
            Loc = case ((Rk =:= simd) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                true -> ['simd-slot', al_nth(1, Loc0)];
                false -> Loc0
            end,
            Tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"],
            case al_truthy(FpOrSimd) of
                true ->
                    case (not al_truthy(xa_be_a64_fp_ret_count_ok_p(al_wrap((Fidx + 1))))) of
                        true -> error(("A64 recv FP overflow: max 8 FP/SIMD return regs, got idx " ++ al_str(Fidx)));
                        false ->
                            Np = case al_truthy(LiveP) of
                                true -> [[Loc | al_nth(Fidx, Tfp)] | FpPairs];
                                false -> FpPairs
                            end,
                            xa_be_a64_split_recv_dsts(al_cdr(Dsts), LocMap, Vmap, Fr, al_wrap((Fidx + 1)), GprRa, GprXl, GprLive, Np)
                    end;
                false -> xa_be_a64_split_recv_dsts(al_cdr(Dsts), LocMap, Vmap, Fr, Fidx, [Loc | GprRa], [xa_be_a64_resolve_loc(Loc, Fr) | GprXl], [LiveP | GprLive], FpPairs)
            end
    end.

%% Lower single- or multi-value call return reception across both FPR and GPR/TC return lanes.
xa_be_a64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> St;
        false ->
            Sp = xa_be_a64_split_recv_dsts(Dsts, LocMap, Vmap, Fr, 0, nil, nil, nil, nil),
            GprRa = al_nth(0, Sp),
            GprXl = al_nth(1, Sp),
            GprLive = al_nth(2, Sp),
            FpPairs = al_nth(3, Sp),
            FpMovs = case (FpPairs =:= nil orelse FpPairs =:= []) of
                true -> nil;
                false -> xa_air_ra_resolve_parcopy(FpPairs, "x16")
            end,
            St1 = case ((is_list(FpMovs) andalso FpMovs =/= []) andalso (al_car(FpMovs) =:= err)) of
                true -> error(("A64 recv FP parcopy error: " ++ al_nth(1, FpMovs)));
                false -> xa_be_a64_emit_parcopy_movs(FpMovs, Fr, St)
            end,
            Ng = xa_list_len(GprXl),
            case (Ng =:= 0) of
                true -> St1;
                false -> case (Ng =:= 1) of
                    true -> case al_truthy(al_car(GprLive)) of
                        true -> xa_be_a64_store_gpr(al_car(GprXl), 0, St1);
                        false -> St1
                    end;
                    false -> xa_be_a64_emit_mv_gpr_recv_core(GprRa, GprXl, GprLive, Fr, nil, St1)
                end
            end
    end.

%% Compute the base pointer to GC-staged argv slots (or 0 when `argc == 0`) into `reg`.
xa_be_a64_emit_argv_ptr(Reg, Argc, Fr, St) ->
    case (Argc =:= 0) of
        true -> xa_be_a64_emit([movz, Reg, 0, 0], St);
        false -> xa_be_a64_emit_add_off(Reg, 29, xa_be_a64_stage_argv_off(Fr, Argc), 17, St)
    end.

%% Check whether all closure-call arguments are GPR/val (eligible for the inline direct `blr` fast path).
xa_be_a64_args_all_gpr_p(Args, Valtbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false ->
            Oty = xa_air_v_op_type(al_car(Args), Valtbl),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Oty =:= nil orelse Oty =:= []) of
    true -> "val";
    false -> Oty
end)),
            case ((Rk =:= fp) orelse (Rk =:= simd)) of
                true -> nil;
                false -> xa_be_a64_args_all_gpr_p(al_cdr(Args), Valtbl)
            end
    end.

%% Lower `call.clo` / `h.mv.call`: inline tag-4 + arity check with direct `blr` for <=8 GPR args,
%% falling back to GC-staged argv + `rt_call_clo` for variadic, mismatched, or multi-value calls.
xa_be_a64_emit_call_clo(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    OpClo = al_car(Args),
    Cargs = al_cdr(Args),
    Argc = xa_list_len(Cargs),
    case ((Argc =< 8) andalso (xa_list_len(Dsts) =< 1) andalso al_truthy(xa_be_a64_args_all_gpr_p(Cargs, Valtbl))) of
        true ->
            LslowR = xa_be_a64_new_lbl(".Lccslw_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_a64_new_lbl(".Lccdn_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St0 = al_cdr(LdoneR),
            St1a = begin
                _Th1 = St0,
                _Th2 = xa_be_a64_load_op_gpr(OpClo, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                _Th3 = xa_be_a64_emit(['and-bm', 17, 16, 0, 2], _Th2),
                _Th4 = xa_be_a64_emit(['cmp-i', 17, 4], _Th3),
                _Th5 = xa_be_a64_emit([bcond, "ne", Lslow], _Th4),
                xa_be_a64_emit(['ldur-x', 17, 16, 12], _Th5)
            end,
            St1 = case (Argc =:= 0) of
                true -> xa_be_a64_emit([cbnz, 17, Lslow], St1a);
                false ->
                    _Th1_1 = St1a,
                    _Th2_1 = xa_be_a64_emit(['cmp-i', 17, Argc], _Th1_1),
                    xa_be_a64_emit([bcond, "ne", Lslow], _Th2_1)
            end,
            CloPair = case (xa_air_v_op_tag(OpClo) =:= var) of
                true -> [["x9" | xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(OpClo), Vmap), LocMap)]];
                false -> nil
            end,
            St2 = xa_be_a64_emit_fixed_args_setup(Cargs, CloPair, Valtbl, LocMap, Vmap, Fr, DataMap, St1),
            St3 = case (xa_air_v_op_tag(OpClo) =:= var) of
                true -> St2;
                false -> xa_be_a64_load_op_gpr(OpClo, 9, LocMap, Vmap, Fr, nil, DataMap, St2)
            end,
            St4 = begin
                _Th1_2 = St3,
                _Th2_2 = xa_be_a64_emit(['ldur-x', 16, 9, 4], _Th1_2),
                _Th3_1 = xa_be_a64_emit([blr, 16], _Th2_2),
                xa_be_a64_emit([b, Ldone], _Th3_1)
            end,
            St5 = begin
                _Th1_3 = St4,
                _Th2_3 = xa_be_a64_emit([lbl, Lslow], _Th1_3),
                _Th3_2 = xa_be_a64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, _Th2_3),
                _Th4_1 = xa_be_a64_load_op_gpr(OpClo, 0, LocMap, Vmap, Fr, nil, DataMap, _Th3_2),
                _Th5_1 = xa_be_a64_emit_imm64(1, Argc, _Th4_1),
                _Th6 = xa_be_a64_emit_argv_ptr(2, Argc, Fr, _Th5_1),
                _Th7 = xa_be_a64_emit([bl, "rt_call_clo"], _Th6),
                _Th8 = xa_be_a64_scrub_stage_slots(Argc, Fr, _Th7),
                xa_be_a64_emit([lbl, Ldone], _Th8)
            end,
            xa_be_a64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St5);
        false ->
            St0_1 = case (xa_list_len(Dsts) > 1) of
                true -> xa_be_a64_emit(['str-x', 31, 28, 224], St);
                false -> St
            end,
            St1_1 = xa_be_a64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, St0_1),
            St2_1 = xa_be_a64_load_op_gpr(OpClo, 0, LocMap, Vmap, Fr, nil, DataMap, St1_1),
            _Th1_5 = begin
                _Th1_4 = St2_1,
                _Th2_4 = xa_be_a64_emit_imm64(1, Argc, _Th1_4),
                _Th3_3 = xa_be_a64_emit_argv_ptr(2, Argc, Fr, _Th2_4),
                xa_be_a64_emit([bl, "rt_call_clo"], _Th3_3)
            end,
            _Th2_5 = xa_be_a64_scrub_stage_slots(Argc, Fr, _Th1_5),
            xa_be_a64_emit_recv_results(Dsts, LocMap, Vmap, Fr, _Th2_5)
    end.

%% Lower `call.rt` via GC-staged `(argc, argv)` for variadic runtime entries or fixed AAPCS64 register setup.
xa_be_a64_emit_call_rt(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    RtName = xa_air_v_callee_name(Args),
    Cargs = al_cdr(Args),
    Abi = xa_be_a64_rt_abi(RtName),
    VarP = al_nth(2, Abi),
    St0 = case (xa_list_len(Dsts) > 1) of
        true -> xa_be_a64_emit(['str-x', 31, 28, 224], St);
        false -> St
    end,
    case al_truthy(VarP) of
        true ->
            Argc = xa_list_len(Cargs),
            St1 = xa_be_a64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, St0),
            _Th1_1 = begin
                _Th1 = St1,
                _Th2 = xa_be_a64_emit_imm64(0, Argc, _Th1),
                _Th3 = xa_be_a64_emit_argv_ptr(1, Argc, Fr, _Th2),
                xa_be_a64_emit([bl, RtName], _Th3)
            end,
            _Th2_1 = xa_be_a64_scrub_stage_slots(Argc, Fr, _Th1_1),
            xa_be_a64_emit_recv_results(Dsts, LocMap, Vmap, Fr, _Th2_1);
        false ->
            St1_1 = begin
                _Th1_2 = St0,
                _Th2_2 = xa_be_a64_emit_fixed_args_setup(Cargs, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_2),
                xa_be_a64_emit([bl, RtName], _Th2_2)
            end,
            xa_be_a64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St1_1)
    end.

%% Write tagged nil into RA-scheduled dead GC slots before arena exit to avoid evacuating dead arena objects.
xa_be_a64_emit_scrub_list(Locs, Fr, St) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> St;
        false ->
            Xloc = xa_be_a64_resolve_loc(al_car(Locs), Fr),
            xa_be_a64_emit_scrub_list(al_cdr(Locs), Fr, xa_be_a64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, St))
    end.

%% Look up the GC locations scheduled for scrubbing at an arena-exit instruction position.
xa_be_a64_find_scrub_locs(AePos, Plan) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Plan)) =:= AePos) of
            true -> al_nth(1, al_car(Plan));
            false -> xa_be_a64_find_scrub_locs(AePos, al_cdr(Plan))
        end
    end.

%% Copy evacuated multi-value results from GC staging slots into `h.arena.exit` destinations.
xa_be_a64_move_stage_to_dsts(Dsts, Idx, Argc, Fr, LocMap, Vmap, St) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> St;
        false ->
            D = al_car(Dsts),
            Xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(D), LocMap, Vmap, Fr),
            St1 = case (Idx < Argc) of
                true -> xa_be_a64_mov_xloc(Xloc, [mem | xa_be_a64_stage_slot_off(Fr, Idx)], Fr, St);
                false -> xa_be_a64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, St)
            end,
            xa_be_a64_move_stage_to_dsts(al_cdr(Dsts), al_wrap((Idx + 1)), Argc, Fr, LocMap, Vmap, St1)
    end.

%% Lower `h.arena.exit`: scrub dead arena slots and call `rt_arena_exit` (single) or stage + `rt_arena_exit_mv` (multi).
xa_be_a64_emit_arena_exit(Dsts, Args, Ipos, RaRes, LocMap, Vmap, Fr, DataMap, St) ->
    Nd = xa_list_len(Dsts),
    Slocs = xa_be_a64_find_scrub_locs(Ipos, xa_air_ra_res_scrub_plan(RaRes)),
    case (Nd =< 1) of
        true ->
            St1 = case (is_list(Args) andalso Args =/= []) of
                true -> xa_be_a64_load_op_gpr(al_car(Args), 0, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> xa_be_a64_emit([movz, 0, 7, 0], St)
            end,
            St2 = xa_be_a64_emit_scrub_list(Slocs, Fr, St1),
            St3 = xa_be_a64_emit([bl, "rt_arena_exit"], St2),
            case (Nd =:= 1) of
                true -> xa_be_a64_store_gpr(xa_be_a64_vreg_loc(xa_air_v_dst_name(al_car(Dsts)), LocMap, Vmap, Fr), 0, St3);
                false -> St3
            end;
        false ->
            Argc = xa_list_len(Args),
            _Th1 = St,
            _Th2 = xa_be_a64_stage_args_loop(Args, 0, xa_be_a64_fr_stage_start(Fr), LocMap, Vmap, Fr, DataMap, _Th1),
            _Th3 = xa_be_a64_emit_scrub_list(Slocs, Fr, _Th2),
            _Th4 = xa_be_a64_emit([bl, "rt_arena_exit_mv"], _Th3),
            _Th5 = xa_be_a64_move_stage_to_dsts(Dsts, 0, Argc, Fr, LocMap, Vmap, _Th4),
            xa_be_a64_scrub_stage_slots(Argc, Fr, _Th5)
    end.

%% Lower `h.catch.enter`: push a 32-byte catch frame (prev, x29, sp, handler-pc) onto the
%% thread-context catch stack (`[x28 + 208]`) with overflow trap to `rt_err_catch_depth`.
xa_be_a64_emit_catch_enter(Args, BlkLblMap, Bmap, St) ->
    Bref = al_car(Args),
    Hbid = xa_sb_get_val(xa_air_v_op_arg1(Bref), Bmap),
    Hlbl = xa_sb_get_val(Hbid, BlkLblMap),
    LzR = xa_be_a64_new_lbl(".Lctz_", St),
    Lzer = al_car(LzR),
    LpR = xa_be_a64_new_lbl(".Lctp_", al_cdr(LzR)),
    Lpush = al_car(LpR),
    LeR = xa_be_a64_new_lbl(".Lcte_", al_cdr(LpR)),
    Lerr = al_car(LeR),
    _Th1 = al_cdr(LeR),
    _Th2 = xa_be_a64_emit(['ldr-x', 1, 28, 208], _Th1),
    _Th3 = xa_be_a64_emit(['cmp-i', 1, 0], _Th2),
    _Th4 = xa_be_a64_emit([bcond, "eq", Lzer], _Th3),
    _Th5 = xa_be_a64_emit(['add-i', 2, 1, 32], _Th4),
    _Th6 = xa_be_a64_emit_add_off(0, 28, 63392, 17, _Th5),
    _Th7 = xa_be_a64_emit(['cmp-r', 2, 0], _Th6),
    _Th8 = xa_be_a64_emit([bcond, "cs", Lerr], _Th7),
    _Th9 = xa_be_a64_emit_cold([lbl, Lerr], _Th8),
    _Th10 = xa_be_a64_emit_cold([bl, "rt_err_catch_depth"], _Th9),
    _Th11 = xa_be_a64_emit_cold([brk, 0], _Th10),
    _Th12 = xa_be_a64_emit([b, Lpush], _Th11),
    _Th13 = xa_be_a64_emit([lbl, Lzer], _Th12),
    _Th14 = xa_be_a64_emit_add_off(2, 28, 8704, 17, _Th13),
    _Th15 = xa_be_a64_emit([lbl, Lpush], _Th14),
    _Th16 = xa_be_a64_emit(['str-x', 1, 2, 0], _Th15),
    _Th17 = xa_be_a64_emit(['str-x', 29, 2, 8], _Th16),
    _Th18 = xa_be_a64_emit(['mov-rr', 0, 31], _Th17),
    _Th19 = xa_be_a64_emit(['str-x', 0, 2, 16], _Th18),
    _Th20 = xa_be_a64_emit(['adr-lbl', 0, Hlbl], _Th19),
    _Th21 = xa_be_a64_emit(['str-x', 0, 2, 24], _Th20),
    xa_be_a64_emit(['str-x', 2, 28, 208], _Th21).

%% Scalar FP & Conversions
%% Lower 3-address scalar FP binary ops (`l.fadd/fsub/fmul/fdiv`), promoting f32 through f64 to match x64 semantics.
xa_be_a64_emit_fpr_binop(FfOp, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St, Ety, F32P) ->
    Dx = xa_be_a64_op_fpr_id(DstXloc),
    AXloc = case (xa_air_v_op_tag(OpA) =:= var) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case (xa_air_v_op_tag(OpB) =:= var) of
        true -> xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Ax = case (AXloc =:= nil orelse AXloc =:= []) of
        true -> -1;
        false -> xa_be_a64_op_fpr_id(AXloc)
    end,
    Bx = case (BXloc =:= nil orelse BXloc =:= []) of
        true -> -1;
        false -> xa_be_a64_op_fpr_id(BXloc)
    end,
    RD = case (Dx >= 0) of
        true -> Dx;
        false -> 30
    end,
    SameAb = ((Ax >= 0) andalso (Bx >= 0) andalso (Ax =:= Bx) andalso (xa_air_v_op_tag(OpA) =:= var)),
    Ra = case ((Ax >= 0) andalso (not al_truthy(F32P))) of
        true -> Ax;
        false -> case (RD =:= 30) of
            true -> 31;
            false -> 30
        end
    end,
    S0 = case ((Ax >= 0) andalso (not al_truthy(F32P))) of
        true -> St;
        false -> xa_be_a64_load_op_fpr_typed(OpA, Ety, Ra, LocMap, Vmap, Fr, DataMap, St)
    end,
    Rb = case al_truthy(SameAb) of
        true -> Ra;
        false -> case ((Bx >= 0) andalso (not al_truthy(F32P))) of
            true -> Bx;
            false -> case (Ra =:= 31) of
                true -> 30;
                false -> 31
            end
        end
    end,
    S1 = case (al_truthy(SameAb) orelse ((Bx >= 0) andalso (not al_truthy(F32P)))) of
        true -> S0;
        false -> xa_be_a64_load_op_fpr_typed(OpB, Ety, Rb, LocMap, Vmap, Fr, DataMap, S0)
    end,
    S2 = case al_truthy(F32P) of
        true ->
            S1a = xa_be_a64_emit(['fcvt-ds', Ra, Ra], S1),
            S1b = case al_truthy(SameAb) of
                true -> S1a;
                false -> xa_be_a64_emit(['fcvt-ds', Rb, Rb], S1a)
            end,
            _Th1 = S1b,
            _Th2 = xa_be_a64_emit([FfOp, RD, Ra, Rb], _Th1),
            xa_be_a64_emit(['fcvt-sd', RD, RD], _Th2);
        false -> xa_be_a64_emit([FfOp, RD, Ra, Rb], S1)
    end,
    xa_be_a64_store_fpr(DstXloc, RD, Fr, S2).

%% Lower `l.fma` directly to single-rounding ARMv8 `fmadd-s` / `fmadd-d` without clobbering live FPRs.
xa_be_a64_emit_fma(DstXloc, D0Ty, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    F32P = (al_str(D0Ty) =:= "f32"),
    Ety = case al_truthy(F32P) of
        true -> "f32";
        false -> "f64"
    end,
    Dx = xa_be_a64_op_fpr_id(DstXloc),
    Ax = case (xa_air_v_op_tag(OpA) =:= var) of
        true -> xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
        false -> -1
    end,
    Bx = case (xa_air_v_op_tag(OpB) =:= var) of
        true -> xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr));
        false -> -1
    end,
    Cx = case (xa_air_v_op_tag(OpC) =:= var) of
        true -> xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpC), LocMap, Vmap, Fr));
        false -> -1
    end,
    RD = case (Dx >= 0) of
        true -> Dx;
        false -> 30
    end,
    FmaOp = case al_truthy(F32P) of
        true -> 'fmadd-s';
        false -> 'fmadd-d'
    end,
    S1 = case ((Ax >= 0) andalso (not (Ax =:= 30)) andalso (not (Ax =:= 31))) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_a64_load_op_fpr_typed(OpB, Ety, 30, LocMap, Vmap, Fr, DataMap, _Th1),
            _Th3 = xa_be_a64_load_op_fpr_typed(OpC, Ety, 31, LocMap, Vmap, Fr, DataMap, _Th2),
            xa_be_a64_emit([FmaOp, RD, Ax, 30, 31], _Th3);
        false ->
            F0 = case (Bx >= 0) of
                true -> [Bx, RD];
                false -> [RD]
            end,
            Forb = case (Cx >= 0) of
                true -> [Cx | F0];
                false -> F0
            end,
            T1 = xa_be_a64_pick_fpr_temp(Forb),
            Tmp1 = xa_be_a64_fr_tmp1(Fr),
            S0 = xa_be_a64_fpr_save_st(Fr, 29, Tmp1, T1, St),
            _Th1_1 = S0,
            _Th2_1 = xa_be_a64_load_op_fpr_typed(OpA, Ety, T1, LocMap, Vmap, Fr, DataMap, _Th1_1),
            _Th3_1 = xa_be_a64_load_op_fpr_typed(OpB, Ety, 30, LocMap, Vmap, Fr, DataMap, _Th2_1),
            _Th4 = xa_be_a64_load_op_fpr_typed(OpC, Ety, 31, LocMap, Vmap, Fr, DataMap, _Th3_1),
            _Th5 = xa_be_a64_emit([FmaOp, RD, T1, 30, 31], _Th4),
            xa_be_a64_fpr_rest_st(Fr, T1, 29, Tmp1, _Th5)
    end,
    xa_be_a64_store_fpr(DstXloc, RD, Fr, S1).

%% Emit `fcmp-d` (promoting f32 operands via `fcvt-ds`) into NZCV flags and return the normalized predicate.
xa_be_a64_emit_fcmp_flags(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    HasPred = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')),
    Pred0 = case al_truthy(HasPred) of
        true -> string:lowercase(xa_air_v_op_arg1(al_car(Args)));
        false -> "eq"
    end,
    Pred = case (Pred0 =:= "==") of
        true -> "eq";
        false -> case (Pred0 =:= "!=") of
            true -> "une";
            false -> case (Pred0 =:= "<") of
                true -> "olt";
                false -> case (Pred0 =:= "<=") of
                    true -> "ole";
                    false -> case (Pred0 =:= ">") of
                        true -> "ogt";
                        false -> case (Pred0 =:= ">=") of
                            true -> "oge";
                            false -> Pred0
                        end
                    end
                end
            end
        end
    end,
    Rem = case al_truthy(HasPred) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpA = al_nth(0, Rem),
    OpB = al_nth(1, Rem),
    F32P = case xa_air_v_type_is_p(xa_air_v_op_type(OpA, Valtbl), "f32") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_air_v_type_is_p(xa_air_v_op_type(OpB, Valtbl), "f32") end,
    Ax = case (xa_air_v_op_tag(OpA) =:= var) of
        true -> xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
        false -> -1
    end,
    Bx = case (xa_air_v_op_tag(OpB) =:= var) of
        true -> xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr));
        false -> -1
    end,
    La = case ((Ax >= 0) andalso (not al_truthy(F32P))) of
        true -> Ax;
        false -> 30
    end,
    Rb = case ((Bx >= 0) andalso (not al_truthy(F32P))) of
        true -> Bx;
        false -> 31
    end,
    S0 = case (La =:= 30) of
        true ->
            xa_be_a64_load_op_fpr_typed(OpA, case al_truthy(F32P) of
    true -> "f32";
    false -> "f64"
end, 30, LocMap, Vmap, Fr, DataMap, St);
        false -> St
    end,
    S0b = case al_truthy(F32P) of
        true -> xa_be_a64_emit(['fcvt-ds', 30, 30], S0);
        false -> S0
    end,
    S1 = case (Rb =:= 31) of
        true ->
            xa_be_a64_load_op_fpr_typed(OpB, case al_truthy(F32P) of
    true -> "f32";
    false -> "f64"
end, 31, LocMap, Vmap, Fr, DataMap, S0b);
        false -> S0b
    end,
    _Th1 = case al_truthy(F32P) of
        true -> xa_be_a64_emit(['fcvt-ds', 31, 31], S1);
        false -> S1
    end,
    _Th2 = xa_be_a64_emit(['fcmp-d', La, Rb], _Th1),
    [Pred | _Th2].

%% Map IEEE-754 float predicates representable by a single ARMv8 condition code after `fcmp-d` (all except `ueq`/`one`).
xa_be_a64_fcmp_single_cc(Pred) ->
    case ((Pred =:= "oeq") orelse (Pred =:= "eq")) of
        true -> "eq";
        false -> case ((Pred =:= "une") orelse (Pred =:= "ne")) of
            true -> "ne";
            false -> case ((Pred =:= "olt") orelse (Pred =:= "lt")) of
                true -> "mi";
                false -> case ((Pred =:= "ole") orelse (Pred =:= "le")) of
                    true -> "ls";
                    false -> case ((Pred =:= "ogt") orelse (Pred =:= "gt")) of
                        true -> "gt";
                        false -> case ((Pred =:= "oge") orelse (Pred =:= "ge")) of
                            true -> "ge";
                            false -> case (Pred =:= "ult") of
                                true -> "lt";
                                false -> case (Pred =:= "ule") of
                                    true -> "le";
                                    false -> case (Pred =:= "ugt") of
                                        true -> "hi";
                                        false -> case (Pred =:= "uge") of
                                            true -> "pl";
                                            false -> case (Pred =:= "ord") of
                                                true -> "vc";
                                                false -> case (Pred =:= "uno") of
                                                    true -> "vs";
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

%% Materialize an IEEE-754 floating-point comparison to 0/1 via `cset` (combining two `cset`s for `ueq`/`one`).
xa_be_a64_emit_fcmp(DstXloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Res = xa_be_a64_emit_fcmp_flags(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St),
    Pred = al_car(Res),
    S0 = al_cdr(Res),
    Dg = xa_be_a64_op_gpr_id(DstXloc),
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> 16
    end,
    Cc1 = xa_be_a64_fcmp_single_cc(Pred),
    S1 = case (not (Cc1 =:= nil orelse Cc1 =:= [])) of
        true -> xa_be_a64_emit([cset, RD, Cc1], S0);
        false -> case (Pred =:= "ueq") of
            true -> _Th1 = S0,
            _Th2 = xa_be_a64_emit([cset, 17, "eq"], _Th1),
            _Th3 = xa_be_a64_emit([cset, RD, "vs"], _Th2),
            xa_be_a64_emit(['orr-r', RD, RD, 17], _Th3);
            false -> _Th1_1 = S0,
            _Th2_1 = xa_be_a64_emit([cset, 17, "mi"], _Th1_1),
            _Th3_1 = xa_be_a64_emit([cset, RD, "gt"], _Th2_1),
            xa_be_a64_emit(['orr-r', RD, RD, 17], _Th3_1)
        end
    end,
    xa_be_a64_store_gpr(DstXloc, RD, S1).

%% Atomic ops (<64b or 64b via ldaxr/stlxr)
xa_be_a64_emit_atomic(Kind, Mty, Dsts, Args, LocMap, Vmap, Fr, DataMap, St) ->
    OpBase = al_nth(0, Args),
    OpOff = al_nth(1, Args),
    IsCas = (Kind =:= "cas"),
    IsXadd = (Kind =:= "xadd"),
    OpOld = case al_truthy(IsCas) of
        true -> al_nth(2, Args);
        false -> nil
    end,
    OpVal = case al_truthy(IsCas) of
        true -> al_nth(3, Args);
        false -> al_nth(2, Args)
    end,
    D0Xloc = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> xa_be_a64_vreg_loc(xa_air_v_dst_name(al_nth(0, Dsts)), LocMap, Vmap, Fr);
        false -> nil
    end,
    D1Xloc = case (al_truthy(IsCas) andalso (xa_list_len(Dsts) >= 2)) of
        true -> xa_be_a64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    Og = case (xa_air_v_op_tag(OpOff) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr));
        false -> -1
    end,
    Oldg = case (al_truthy(IsCas) andalso (xa_air_v_op_tag(OpOld) =:= var)) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpOld), LocMap, Vmap, Fr));
        false -> -1
    end,
    Vg = case (xa_air_v_op_tag(OpVal) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr));
        false -> -1
    end,
    F0 = case (Bg >= 0) of
        true -> [Bg];
        false -> nil
    end,
    F1 = case (Og >= 0) of
        true -> [Og | F0];
        false -> F0
    end,
    F2 = case (Oldg >= 0) of
        true -> [Oldg | F1];
        false -> F1
    end,
    ForbIn = case (Vg >= 0) of
        true -> [Vg | F2];
        false -> F2
    end,
    T0 = xa_be_a64_pick_gpr_temp(ForbIn),
    T1 = xa_be_a64_pick_gpr_temp([T0 | ForbIn]),
    T2 = xa_be_a64_pick_gpr_temp([T1 | [T0 | ForbIn]]),
    T3 = xa_be_a64_pick_gpr_temp([T2 | [T1 | [T0 | ForbIn]]]),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    Tmp1 = xa_be_a64_fr_tmp1(Fr),
    Tmp2 = xa_be_a64_fr_tmp2(Fr),
    Tmp3 = xa_be_a64_fr_tmp3(Fr),
    LdaxrOp = case ((Mty =:= "b1") orelse (Mty =:= "i8")) of
        true -> 'ldaxr-b';
        false -> case (Mty =:= "i16") of
            true -> 'ldaxr-h';
            false -> case ((Mty =:= "i32") orelse (Mty =:= "f32")) of
                true -> 'ldaxr-w';
                false -> 'ldaxr-x'
            end
        end
    end,
    StlxrOp = case ((Mty =:= "b1") orelse (Mty =:= "i8")) of
        true -> 'stlxr-b';
        false -> case (Mty =:= "i16") of
            true -> 'stlxr-h';
            false -> case ((Mty =:= "i32") orelse (Mty =:= "f32")) of
                true -> 'stlxr-w';
                false -> 'stlxr-x'
            end
        end
    end,
    LloopR = xa_be_a64_new_lbl(".Latlp_", St),
    Lloop = al_car(LloopR),
    LfailR = xa_be_a64_new_lbl(".Latfl_", al_cdr(LloopR)),
    Lfail = al_car(LfailR),
    LdoneR = xa_be_a64_new_lbl(".Latdn_", al_cdr(LfailR)),
    Ldone = al_car(LdoneR),
    S0 = begin
        _Th1 = al_cdr(LdoneR),
        _Th2 = xa_be_a64_emit(['stp-pre', T2, T3, 31, -2], _Th1),
        _Th3 = xa_be_a64_emit_store_off(x, T0, 29, Tmp0, 17, _Th2),
        xa_be_a64_emit_store_off(x, T1, 29, Tmp1, 17, _Th3)
    end,
    S1 = case (Mty =:= "f32") of
        true -> _Th1_1 = S0,
        _Th2_1 = xa_be_a64_load_op_fpr_typed(OpVal, "f32", 30, LocMap, Vmap, Fr, DataMap, _Th1_1),
        xa_be_a64_emit(['fmov-xs', T0, 30], _Th2_1);
        false -> case (Mty =:= "f64") of
            true -> _Th1_2 = S0,
            _Th2_2 = xa_be_a64_load_op_fpr(OpVal, 30, LocMap, Vmap, Fr, DataMap, _Th1_2),
            xa_be_a64_emit(['fmov-xd', T0, 30], _Th2_2);
            false -> xa_be_a64_load_op_gpr(OpVal, T0, LocMap, Vmap, Fr, nil, DataMap, S0)
        end
    end,
    S1b = case (Mty =:= "b1") of
        true ->
            _Th1_3 = S1,
            _Th2_3 = xa_be_a64_emit(['cmp-i', T0, 0], _Th1_3),
            xa_be_a64_emit([cset, T0, "ne"], _Th2_3);
        false -> S1
    end,
    S2 = case al_truthy(IsCas) of
        true ->
            StO = case (Mty =:= "f32") of
                true -> _Th1_4 = S1b,
                _Th2_4 = xa_be_a64_load_op_fpr_typed(OpOld, "f32", 30, LocMap, Vmap, Fr, DataMap, _Th1_4),
                xa_be_a64_emit(['fmov-xs', T1, 30], _Th2_4);
                false -> case (Mty =:= "f64") of
                    true -> _Th1_5 = S1b,
                    _Th2_5 = xa_be_a64_load_op_fpr(OpOld, 30, LocMap, Vmap, Fr, DataMap, _Th1_5),
                    xa_be_a64_emit(['fmov-xd', T1, 30], _Th2_5);
                    false -> xa_be_a64_load_op_gpr(OpOld, T1, LocMap, Vmap, Fr, nil, DataMap, S1b)
                end
            end,
            case (Mty =:= "b1") of
                true -> _Th1_6 = StO,
                _Th2_6 = xa_be_a64_emit(['cmp-i', T1, 0], _Th1_6),
                xa_be_a64_emit([cset, T1, "ne"], _Th2_6);
                false -> case (Mty =:= "i8") of
                    true -> xa_be_a64_emit(['and-bm', T1, T1, 0, 7], StO);
                    false -> case (Mty =:= "i16") of
                        true -> xa_be_a64_emit(['and-bm', T1, T1, 0, 15], StO);
                        false -> case ((Mty =:= "i32") orelse (Mty =:= "f32")) of
                            true -> xa_be_a64_emit(['and-bm', T1, T1, 0, 31], StO);
                            false -> StO
                        end
                    end
                end
            end;
        false -> S1b
    end,
    S3 = begin
        _Th1_7 = S2,
        _Th2_7 = xa_be_a64_emit_addr_add(T2, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_7),
        _Th3_1 = xa_be_a64_emit([lbl, Lloop], _Th2_7),
        xa_be_a64_emit([LdaxrOp, 16, T2], _Th3_1)
    end,
    S4 = case al_truthy(IsCas) of
        true -> _Th1_8 = S3,
        _Th2_8 = xa_be_a64_emit(['cmp-r', 16, T1], _Th1_8),
        _Th3_2 = xa_be_a64_emit([bcond, "ne", Lfail], _Th2_8),
        xa_be_a64_emit(['mov-rr', 17, T0], _Th3_2);
        false -> case al_truthy(IsXadd) of
            true -> xa_be_a64_emit(['add-r', 17, 16, T0], S3);
            false -> xa_be_a64_emit(['mov-rr', 17, T0], S3)
        end
    end,
    S5 = begin
        _Th1_9 = S4,
        _Th2_9 = xa_be_a64_emit([StlxrOp, T3, 17, T2], _Th1_9),
        _Th3_3 = xa_be_a64_emit(['cmp-i', T3, 0], _Th2_9),
        _Th4 = xa_be_a64_emit([bcond, "ne", Lloop], _Th3_3),
        _Th5 = xa_be_a64_emit([movz, 17, 1, 0], _Th4),
        _Th6 = xa_be_a64_emit([b, Ldone], _Th5),
        _Th7 = xa_be_a64_emit([lbl, Lfail], _Th6),
        _Th8 = xa_be_a64_emit([clrex], _Th7),
        _Th9 = xa_be_a64_emit([movz, 17, 0, 0], _Th8),
        _Th10 = xa_be_a64_emit([lbl, Ldone], _Th9),
        _Th11 = xa_be_a64_emit(['dmb-ish'], _Th10),
        _Th12 = xa_be_a64_emit(['ldp-post', T2, T3, 31, 2], _Th11),
        _Th13 = xa_be_a64_emit(['mov-rr', T0, 16], _Th12),
        _Th14 = xa_be_a64_emit(['mov-rr', T1, 17], _Th13),
        _Th15 = xa_be_a64_emit_store_off(x, T0, 29, Tmp3, 17, _Th14),
        _Th16 = xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th15),
        _Th17 = xa_be_a64_emit_store_off(x, T1, 29, Tmp0, 17, _Th16),
        xa_be_a64_emit_load_off(x, T1, 29, Tmp1, 17, _Th17)
    end,
    S6 = case (D0Xloc =:= nil orelse D0Xloc =:= []) of
        true -> S5;
        false ->
            Sr = begin
                _Th1_10 = S5,
                xa_be_a64_emit_load_off(x, 16, 29, Tmp3, 17, _Th1_10)
            end,
            case (Mty =:= "f32") of
                true -> _Th1_11 = Sr,
                _Th2_10 = xa_be_a64_emit(['fmov-sx', 30, 16], _Th1_11),
                xa_be_a64_store_fpr(D0Xloc, 30, Fr, _Th2_10);
                false -> case (Mty =:= "f64") of
                    true -> _Th1_12 = Sr,
                    _Th2_11 = xa_be_a64_emit(['fmov-dx', 30, 16], _Th1_12),
                    xa_be_a64_store_fpr(D0Xloc, 30, Fr, _Th2_11);
                    false -> _Th1_13 = Sr,
                    _Th2_12 = xa_be_a64_wrap_reg_width(16, Mty, (not (Mty =:= "b1")), _Th1_13),
                    xa_be_a64_store_gpr(D0Xloc, 16, _Th2_12)
                end
            end
    end,
    case (D1Xloc =:= nil orelse D1Xloc =:= []) of
        true -> S6;
        false ->
            _Th1_14 = S6,
            _Th2_13 = xa_be_a64_emit_load_off(x, 16, 29, Tmp0, 17, _Th1_14),
            xa_be_a64_store_gpr(D1Xloc, 16, _Th2_13)
    end.

%% SIMD (128-bit vector lowering via clean stacked lane ops on [x29+tmp0..tmp2] using d30/d31 & x16/x17/t0)
%% Decode an AIR `(vec elem lanes)` type into `(elem-type lanes elem-bytes total-bytes)`.
xa_be_a64_vec_info(Vty) ->
    case ((is_list(Vty) andalso Vty =/= []) andalso (al_car(Vty) =:= vec)) of
        true ->
            Ety = al_str(al_nth(1, Vty)),
            Lanes = al_nth(2, Vty),
            Eb = xa_air_scalar_type_bytes(Ety),
            [Ety, Lanes, Eb, al_wrap((Lanes * Eb))];
        false -> ["f64", 2, 8, 16]
    end.

%% Lower 4B/8B/16B vector memory loads into an FPR/Q register or SIMD spill slot.
xa_be_a64_emit_v_load(D0Xloc, D0Ty, Rem, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_a64_vec_info(D0Ty),
    Tb = al_nth(3, Vi),
    Dx = xa_be_a64_op_fpr_id(D0Xloc),
    Tx = case (Dx >= 0) of
        true -> Dx;
        false -> 30
    end,
    Wk = case (Tb =< 4) of
        true -> s;
        false -> case (Tb =< 8) of
            true -> d;
            false -> q
        end
    end,
    _Th1 = St,
    _Th2 = xa_be_a64_emit_addr_add(16, al_nth(0, Rem), al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, _Th1),
    _Th3 = xa_be_a64_emit_load_off(Wk, Tx, 16, 0, 17, _Th2),
    xa_be_a64_store_fpr(D0Xloc, Tx, Fr, _Th3).

%% Lower 4B/8B/16B vector memory stores from an FPR/Q operand (staging via `tmp0` across address calculation).
xa_be_a64_emit_v_store(Vty, Rem, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_a64_vec_info(Vty),
    Tb = al_nth(3, Vi),
    Wk = case (Tb =< 4) of
        true -> s;
        false -> case (Tb =< 8) of
            true -> d;
            false -> q
        end
    end,
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    OpVal = al_nth(2, Rem),
    _Th1 = St,
    _Th2 = xa_be_a64_load_op_fpr(OpVal, 30, LocMap, Vmap, Fr, DataMap, _Th1),
    _Th3 = xa_be_a64_emit_store_off(q, 30, 29, Tmp0, 17, _Th2),
    _Th4 = xa_be_a64_emit_addr_add(16, al_nth(0, Rem), al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, _Th3),
    _Th5 = xa_be_a64_emit_load_off(q, 30, 29, Tmp0, 17, _Th4),
    xa_be_a64_emit_store_off(Wk, 30, 16, 0, 17, _Th5).

%% Unroll scalar stores into consecutive lanes of `[x29 + tmp0]` for `v.broadcast`.
xa_be_a64_emit_v_broadcast_loop(Idx, Lanes, Eb, Wk, Rsrc, Off, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false -> xa_be_a64_emit_v_broadcast_loop(al_wrap((Idx + 1)), Lanes, Eb, Wk, Rsrc, al_wrap((Off + Eb)), xa_be_a64_emit_store_off(Wk, Rsrc, 29, Off, 17, St))
    end.

%% Lower `v.broadcast` by replicating a scalar across lanes in `tmp0` and loading the 128-bit vector.
xa_be_a64_emit_v_broadcast(D0Xloc, D0Ty, SrcOp, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_a64_vec_info(D0Ty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    IsFl = ((Ety =:= "f64") orelse (Ety =:= "f32")),
    Wk = case (Ety =:= "f64") of
        true -> d;
        false -> case (Ety =:= "f32") of
            true -> s;
            false -> case (Ety =:= "i8") of
                true -> b;
                false -> case (Ety =:= "i16") of
                    true -> h;
                    false -> case (Ety =:= "i32") of
                        true -> w;
                        false -> x
                    end
                end
            end
        end
    end,
    S0 = case al_truthy(IsFl) of
        true -> xa_be_a64_load_op_fpr_typed(SrcOp, Ety, 30, LocMap, Vmap, Fr, DataMap, St);
        false -> xa_be_a64_load_op_gpr(SrcOp, 16, LocMap, Vmap, Fr, nil, DataMap, St)
    end,
    S1 = xa_be_a64_emit_v_broadcast_loop(0, Lanes, Eb, Wk, case al_truthy(IsFl) of
    true -> 30;
    false -> 16
end, Tmp0, S0),
    Dx = xa_be_a64_op_fpr_id(D0Xloc),
    case (Dx >= 0) of
        true -> xa_be_a64_emit_load_off(q, Dx, 29, Tmp0, 17, S1);
        false -> xa_be_a64_mov_xloc(D0Xloc, ['mem-simd' | Tmp0], Fr, S1)
    end.

%% Emit scalar emulation for one SIMD lane (`v.add`, `v.mul`, `v.fma`, `v.cmpeq`) operating in `tmp0..tmp2`.
xa_be_a64_simd_lane_step(Opstr, Ety, Off, Tmp0, Tmp1, Tmp2, Tmp3, T0, Tf, St) ->
    DA = al_wrap((Tmp0 + Off)),
    DB = al_wrap((Tmp1 + Off)),
    DC = al_wrap((Tmp2 + Off)),
    case ((Ety =:= "f64") orelse (Ety =:= "f32")) of
        true -> F32P = (Ety =:= "f32"),
        Wk = case al_truthy(F32P) of
            true -> s;
            false -> d
        end,
        S0 = begin
            _Th1 = St,
            _Th2 = xa_be_a64_emit_load_off(Wk, 30, 29, DA, 17, _Th1),
            xa_be_a64_emit_load_off(Wk, 31, 29, DB, 17, _Th2)
        end,
        case (Opstr =:= "v.cmpeq") of
            true -> S1 = case al_truthy(F32P) of
                true ->
                    _Th1_1 = S0,
                    _Th2_1 = xa_be_a64_emit(['fcvt-ds', 30, 30], _Th1_1),
                    xa_be_a64_emit(['fcvt-ds', 31, 31], _Th2_1);
                false -> S0
            end,
            _Th1_2 = S1,
            _Th2_2 = xa_be_a64_emit(['fcmp-d', 30, 31], _Th1_2),
            _Th3 = xa_be_a64_emit(['mvn-r', T0, 31], _Th2_2),
            _Th4 = xa_be_a64_emit([csel, 16, T0, 31, "eq"], _Th3),
            xa_be_a64_emit_store_off(case al_truthy(F32P) of
    true -> w;
    false -> x
end, 16, 29, DA, 17, _Th4);
            false -> case (Opstr =:= "v.fma") of
                true -> _Th1_3 = S0,
                _Th2_3 = xa_be_a64_emit_load_off(Wk, Tf, 29, DC, 17, _Th1_3),
                _Th3_1 = xa_be_a64_emit([case al_truthy(F32P) of
    true -> 'fmadd-s';
    false -> 'fmadd-d'
end, 30, 30, 31, Tf], _Th2_3),
                xa_be_a64_emit_store_off(Wk, 30, 29, DA, 17, _Th3_1);
                false -> Fop = case (Opstr =:= "v.add") of
                    true -> 'fadd-d';
                    false -> 'fmul-d'
                end,
                S1_1 = case al_truthy(F32P) of
                    true ->
                        _Th1_4 = S0,
                        _Th2_4 = xa_be_a64_emit(['fcvt-ds', 30, 30], _Th1_4),
                        xa_be_a64_emit(['fcvt-ds', 31, 31], _Th2_4);
                    false -> S0
                end,
                S2 = xa_be_a64_emit([Fop, 30, 30, 31], S1_1),
                S3 = case al_truthy(F32P) of
                    true -> xa_be_a64_emit(['fcvt-sd', 30, 30], S2);
                    false -> S2
                end,
                xa_be_a64_emit_store_off(Wk, 30, 29, DA, 17, S3)
            end
        end;
        false -> Wk_1 = case (Ety =:= "i8") of
            true -> b;
            false -> case (Ety =:= "i16") of
                true -> h;
                false -> case (Ety =:= "i32") of
                    true -> w;
                    false -> x
                end
            end
        end,
        S1_2 = begin
            _Th1_5 = St,
            _Th2_5 = xa_be_a64_emit_load_off(Wk_1, 16, 29, DA, 17, _Th1_5),
            xa_be_a64_emit_load_off(Wk_1, T0, 29, DB, 17, _Th2_5)
        end,
        S2_1 = case (Opstr =:= "v.add") of
            true -> xa_be_a64_emit(['add-r', 16, 16, T0], S1_2);
            false -> case (Opstr =:= "v.mul") of
                true -> xa_be_a64_emit([mul, 16, 16, T0], S1_2);
                false -> case (Opstr =:= "v.fma") of
                    true -> _Th1_6 = S1_2,
                    _Th2_6 = xa_be_a64_emit([mul, 16, 16, T0], _Th1_6),
                    _Th3_2 = xa_be_a64_emit_load_off(Wk_1, T0, 29, DC, 17, _Th2_6),
                    xa_be_a64_emit(['add-r', 16, 16, T0], _Th3_2);
                    false -> _Th1_7 = S1_2,
                    _Th2_7 = xa_be_a64_emit(['cmp-r', 16, T0], _Th1_7),
                    _Th3_3 = xa_be_a64_emit(['mvn-r', T0, 31], _Th2_7),
                    xa_be_a64_emit([csel, 16, T0, 31, "eq"], _Th3_3)
                end
            end
        end,
        xa_be_a64_emit_store_off(Wk_1, 16, 29, DA, 17, S2_1)
    end.

%% Unroll per-lane SIMD emulation across lanes `0..lanes-1`.
xa_be_a64_simd_lane_loop(Opstr, Ety, Idx, Lanes, Eb, Tmp0, Tmp1, Tmp2, Tmp3, T0, Tf, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false -> xa_be_a64_simd_lane_loop(Opstr, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, Tmp1, Tmp2, Tmp3, T0, Tf, xa_be_a64_simd_lane_step(Opstr, Ety, al_wrap((Idx * Eb)), Tmp0, Tmp1, Tmp2, Tmp3, T0, Tf, St))
    end.

%% Spill vector operands to `tmp0..tmp2`, execute per-lane SIMD ops, and reload the 128-bit result.
xa_be_a64_emit_v_lane_op(Opstr, D0Xloc, Vty, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_a64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    Tmp1 = xa_be_a64_fr_tmp1(Fr),
    Tmp2 = xa_be_a64_fr_tmp2(Fr),
    Tmp3 = xa_be_a64_fr_tmp3(Fr),
    T0 = xa_be_a64_pick_gpr_temp(nil),
    Tf = xa_be_a64_pick_fpr_temp(nil),
    NeedTf = ((Opstr =:= "v.fma") andalso ((Ety =:= "f64") orelse (Ety =:= "f32"))),
    S0 = begin
        _Th1 = St,
        _Th2 = xa_be_a64_load_op_fpr(OpA, 30, LocMap, Vmap, Fr, DataMap, _Th1),
        _Th3 = xa_be_a64_emit_store_off(q, 30, 29, Tmp0, 17, _Th2),
        _Th4 = xa_be_a64_load_op_fpr(OpB, 30, LocMap, Vmap, Fr, DataMap, _Th3),
        xa_be_a64_emit_store_off(q, 30, 29, Tmp1, 17, _Th4)
    end,
    S1 = case (OpC =:= nil orelse OpC =:= []) of
        true -> S0;
        false ->
            _Th1_1 = S0,
            _Th2_1 = xa_be_a64_load_op_fpr(OpC, 30, LocMap, Vmap, Fr, DataMap, _Th1_1),
            xa_be_a64_emit_store_off(q, 30, 29, Tmp2, 17, _Th2_1)
    end,
    S2 = xa_be_a64_emit_store_off(x, T0, 29, Tmp3, 17, S1),
    S3 = case al_truthy(NeedTf) of
        true ->
            _Th1_2 = S2,
            _Th2_2 = xa_be_a64_emit(['sub-i', 31, 31, 16], _Th1_2),
            xa_be_a64_emit(['str-q', Tf, 31, 0], _Th2_2);
        false -> S2
    end,
    S4 = xa_be_a64_simd_lane_loop(Opstr, Ety, 0, Lanes, Eb, Tmp0, Tmp1, Tmp2, Tmp3, T0, Tf, S3),
    S5 = case al_truthy(NeedTf) of
        true ->
            _Th1_3 = S4,
            _Th2_3 = xa_be_a64_emit(['ldr-q', Tf, 31, 0], _Th1_3),
            xa_be_a64_emit(['add-i', 31, 31, 16], _Th2_3);
        false -> S4
    end,
    S6 = xa_be_a64_emit_load_off(x, T0, 29, Tmp3, 17, S5),
    Dx = xa_be_a64_op_fpr_id(D0Xloc),
    case (Dx >= 0) of
        true -> xa_be_a64_emit_load_off(q, Dx, 29, Tmp0, 17, S6);
        false -> xa_be_a64_mov_xloc(D0Xloc, ['mem-simd' | Tmp0], Fr, S6)
    end.

%% Extract the MSB of each lane's highest byte from `tmp0` and pack them into consecutive low bits of `rd`.
xa_be_a64_pack_movemask_loop(Idx, Lanes, Eb, Rd, Tmp0, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            ByteOff = al_wrap((al_wrap((Idx * Eb)) + al_wrap((Eb - 1)))),
            St1 = begin
                _Th1 = St,
                _Th2 = xa_be_a64_emit_load_off(b, 16, 29, al_wrap((Tmp0 + ByteOff)), 17, _Th1),
                xa_be_a64_emit([ubfm, 16, 16, 7, 7], _Th2)
            end,
            xa_be_a64_pack_movemask_loop(al_wrap((Idx + 1)), Lanes, Eb, Rd, Tmp0, case (Idx =:= 0) of
    true -> xa_be_a64_emit(['mov-rr', Rd, 16], St1);
    false ->
        _Th1_1 = St1,
        _Th2_1 = xa_be_a64_emit([ubfm, 16, 16, al_wrap((64 - Idx)), al_wrap((63 - Idx))], _Th1_1),
        xa_be_a64_emit(['orr-r', Rd, Rd, 16], _Th2_1)
end)
    end.

%% Lower `v.movemask` by spilling the vector to `tmp0` and packing per-lane sign bits into a GPR.
xa_be_a64_emit_v_movemask(D0Xloc, SrcOp, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Vty = xa_air_v_op_type(SrcOp, Valtbl),
    Vi = xa_be_a64_vec_info(Vty),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    Dg = xa_be_a64_op_gpr_id(D0Xloc),
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> xa_be_a64_pick_gpr_temp(nil)
    end,
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    Tmp1 = xa_be_a64_fr_tmp1(Fr),
    S0 = case (Dg < 0) of
        true -> xa_be_a64_emit_store_off(x, RD, 29, Tmp1, 17, St);
        false -> St
    end,
    S1 = begin
        _Th1 = S0,
        _Th2 = xa_be_a64_load_op_fpr(SrcOp, 30, LocMap, Vmap, Fr, DataMap, _Th1),
        _Th3 = xa_be_a64_emit_store_off(q, 30, 29, Tmp0, 17, _Th2),
        _Th4 = xa_be_a64_emit([movz, RD, 0, 0], _Th3),
        _Th5 = xa_be_a64_pack_movemask_loop(0, Lanes, Eb, RD, Tmp0, _Th4),
        xa_be_a64_store_gpr(D0Xloc, RD, _Th5)
    end,
    case (Dg < 0) of
        true -> xa_be_a64_emit_load_off(x, RD, 29, Tmp1, 17, S1);
        false -> S1
    end.

%% Emit one horizontal float reduction step (add, mul, or NaN-propagating min/max) on FPR accumulators.
xa_be_a64_simd_red_float_step(Rop, Ety, DX, Tf, St) ->
    F32P = (Ety =:= "f32"),
    S0 = case al_truthy(F32P) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_a64_emit_load_off(s, 31, 29, DX, 17, _Th1),
            xa_be_a64_emit(['fcvt-ds', 31, 31], _Th2);
        false -> xa_be_a64_emit_load_off(d, 31, 29, DX, 17, St)
    end,
    case (Rop =:= "mul") of
        true -> xa_be_a64_emit(['fmul-d', Tf, Tf, 31], S0);
        false -> case ((Rop =:= "min") orelse (Rop =:= "max")) of
            true -> LskR = xa_be_a64_new_lbl(".Lvrfs_", S0),
            Lsk = al_car(LskR),
            LcpR = xa_be_a64_new_lbl(".Lvrfc_", al_cdr(LskR)),
            Lcp = al_car(LcpR),
            Cc = case (Rop =:= "min") of
                true -> "le";
                false -> "ge"
            end,
            _Th1_1 = al_cdr(LcpR),
            _Th2_1 = xa_be_a64_emit(['fcmp-d', Tf, Tf], _Th1_1),
            _Th3 = xa_be_a64_emit([bcond, "vs", Lsk], _Th2_1),
            _Th4 = xa_be_a64_emit(['fcmp-d', 31, 31], _Th3),
            _Th5 = xa_be_a64_emit([bcond, "vs", Lcp], _Th4),
            _Th6 = xa_be_a64_emit(['fcmp-d', Tf, 31], _Th5),
            _Th7 = xa_be_a64_emit([bcond, Cc, Lsk], _Th6),
            _Th8 = xa_be_a64_emit([lbl, Lcp], _Th7),
            _Th9 = xa_be_a64_emit(['fmov-dd', Tf, 31], _Th8),
            xa_be_a64_emit([lbl, Lsk], _Th9);
            false -> xa_be_a64_emit(['fadd-d', Tf, Tf, 31], S0)
        end
    end.

%% Unroll horizontal floating-point vector reduction across lanes `1..lanes-1`.
xa_be_a64_simd_red_float_loop(Rop, Ety, Idx, Lanes, Eb, Tmp0, Tf, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false -> xa_be_a64_simd_red_float_loop(Rop, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, Tf, xa_be_a64_simd_red_float_step(Rop, Ety, al_wrap((Tmp0 + al_wrap((Idx * Eb)))), Tf, St))
    end.

%% Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes `1..lanes-1`.
xa_be_a64_simd_red_int_loop(Rop, Ety, Idx, Lanes, Eb, Tmp0, RAcc, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            DX = al_wrap((Tmp0 + al_wrap((Idx * Eb)))),
            SignedP = ((Rop =:= "min") orelse (Rop =:= "max")),
            Wk = case (Ety =:= "i8") of
                true -> case al_truthy(SignedP) of
                    true -> sb;
                    false -> b
                end;
                false -> case (Ety =:= "i16") of
                    true -> case al_truthy(SignedP) of
                        true -> sh;
                        false -> h
                    end;
                    false -> case (Ety =:= "i32") of
                        true -> case al_truthy(SignedP) of
                            true -> sw;
                            false -> w
                        end;
                        false -> x
                    end
                end
            end,
            S1 = xa_be_a64_emit_load_off(Wk, 16, 29, DX, 17, St),
            S2 = case (Rop =:= "mul") of
                true -> xa_be_a64_emit([mul, RAcc, RAcc, 16], S1);
                false -> case (Rop =:= "and") of
                    true -> xa_be_a64_emit(['and-r', RAcc, RAcc, 16], S1);
                    false -> case (Rop =:= "or") of
                        true -> xa_be_a64_emit(['orr-r', RAcc, RAcc, 16], S1);
                        false -> case (Rop =:= "xor") of
                            true -> xa_be_a64_emit(['eor-r', RAcc, RAcc, 16], S1);
                            false -> case (Rop =:= "min") of
                                true -> _Th1 = S1,
                                _Th2 = xa_be_a64_emit(['cmp-r', 16, RAcc], _Th1),
                                xa_be_a64_emit([csel, RAcc, 16, RAcc, "lt"], _Th2);
                                false -> case (Rop =:= "max") of
                                    true -> _Th1_1 = S1,
                                    _Th2_1 = xa_be_a64_emit(['cmp-r', 16, RAcc], _Th1_1),
                                    xa_be_a64_emit([csel, RAcc, 16, RAcc, "gt"], _Th2_1);
                                    false -> xa_be_a64_emit(['add-r', RAcc, RAcc, 16], S1)
                                end
                            end
                        end
                    end
                end
            end,
            xa_be_a64_simd_red_int_loop(Rop, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, RAcc, S2)
    end.

%% Lower `v.reduce` by spilling the vector to `tmp0` and folding all lanes into a scalar GPR or FPR.
xa_be_a64_emit_v_reduce(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    A0 = al_car(Args),
    HasRop = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(A0) =:= 'imm-sym')),
    Rop = case al_truthy(HasRop) of
        true -> string:lowercase(xa_air_v_op_arg1(A0));
        false -> "add"
    end,
    Rem = case al_truthy(HasRop) of
        true -> al_cdr(Args);
        false -> Args
    end,
    HasTy = ((is_list(Rem) andalso Rem =/= []) andalso (xa_air_v_op_tag(al_car(Rem)) =:= 'imm-type')),
    SrcOp = case al_truthy(HasTy) of
        true -> al_nth(1, Rem);
        false -> al_car(Rem)
    end,
    Vty = xa_air_v_op_type(SrcOp, Valtbl),
    Vi = xa_be_a64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    IsFl = ((Ety =:= "f64") orelse (Ety =:= "f32")),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    Tmp1 = xa_be_a64_fr_tmp1(Fr),
    case al_truthy(IsFl) of
        true ->
            Dx = xa_be_a64_op_fpr_id(D0Xloc),
            Tf = case (Dx >= 0) of
                true -> Dx;
                false -> 30
            end,
            S0 = begin
                _Th1 = St,
                _Th2 = xa_be_a64_load_op_fpr(SrcOp, 30, LocMap, Vmap, Fr, DataMap, _Th1),
                _Th3 = xa_be_a64_emit_store_off(q, 30, 29, Tmp0, 17, _Th2),
                xa_be_a64_emit_load_off(case (Ety =:= "f32") of
    true -> s;
    false -> d
end, Tf, 29, Tmp0, 17, _Th3)
            end,
            S1 = case (Ety =:= "f32") of
                true -> xa_be_a64_emit(['fcvt-ds', Tf, Tf], S0);
                false -> S0
            end,
            S2 = xa_be_a64_simd_red_float_loop(Rop, Ety, 1, Lanes, Eb, Tmp0, Tf, S1),
            S3 = case (Ety =:= "f32") of
                true -> xa_be_a64_emit(['fcvt-sd', Tf, Tf], S2);
                false -> S2
            end,
            xa_be_a64_store_fpr(D0Xloc, Tf, Fr, S3);
        false ->
            Dg = xa_be_a64_op_gpr_id(D0Xloc),
            RD = case (Dg >= 0) of
                true -> Dg;
                false -> xa_be_a64_pick_gpr_temp(nil)
            end,
            SignedP = ((Rop =:= "min") orelse (Rop =:= "max")),
            Wk = case (Ety =:= "i8") of
                true -> case al_truthy(SignedP) of
                    true -> sb;
                    false -> b
                end;
                false -> case (Ety =:= "i16") of
                    true -> case al_truthy(SignedP) of
                        true -> sh;
                        false -> h
                    end;
                    false -> case (Ety =:= "i32") of
                        true -> case al_truthy(SignedP) of
                            true -> sw;
                            false -> w
                        end;
                        false -> x
                    end
                end
            end,
            S0_1 = case (Dg < 0) of
                true -> xa_be_a64_emit_store_off(x, RD, 29, Tmp1, 17, St);
                false -> St
            end,
            S1_1 = begin
                _Th1_1 = S0_1,
                _Th2_1 = xa_be_a64_load_op_fpr(SrcOp, 30, LocMap, Vmap, Fr, DataMap, _Th1_1),
                _Th3_1 = xa_be_a64_emit_store_off(q, 30, 29, Tmp0, 17, _Th2_1),
                xa_be_a64_emit_load_off(Wk, RD, 29, Tmp0, 17, _Th3_1)
            end,
            S2_1 = xa_be_a64_simd_red_int_loop(Rop, Ety, 1, Lanes, Eb, Tmp0, RD, S1_1),
            S3_1 = xa_be_a64_wrap_reg_width(RD, Ety, true, S2_1),
            S4 = xa_be_a64_store_gpr(D0Xloc, RD, S3_1),
            case (Dg < 0) of
                true -> xa_be_a64_emit_load_off(x, RD, 29, Tmp1, 17, S4);
                false -> S4
            end
    end.

%% Linux AArch64 (asm-generic/unistd.h) syscall table
xa_be_a64_sys_num(Sname) ->
    case (Sname =:= "getcwd") of
        true -> 17;
        false -> case (Sname =:= "dup") of
            true -> 23;
            false -> case (Sname =:= "dup3") of
                true -> 24;
                false -> case (Sname =:= "fcntl") of
                    true -> 25;
                    false -> case (Sname =:= "ioctl") of
                        true -> 29;
                        false -> case (Sname =:= "flock") of
                            true -> 32;
                            false -> case (Sname =:= "mkdirat") of
                                true -> 34;
                                false -> case (Sname =:= "unlinkat") of
                                    true -> 35;
                                    false -> case (Sname =:= "renameat") of
                                        true -> 38;
                                        false -> case (Sname =:= "ftruncate") of
                                            true -> 46;
                                            false -> case (Sname =:= "chdir") of
                                                true -> 49;
                                                false -> case (Sname =:= "fchmod") of
                                                    true -> 52;
                                                    false -> case (Sname =:= "fchmodat") of
                                                        true -> 53;
                                                        false -> case (Sname =:= "openat") of
                                                            true -> 56;
                                                            false -> case (Sname =:= "close") of
                                                                true -> 57;
                                                                false -> case (Sname =:= "pipe2") of
                                                                    true -> 59;
                                                                    false -> case (Sname =:= "getdents64") of
                                                                        true -> 61;
                                                                        false -> case (Sname =:= "lseek") of
                                                                            true -> 62;
                                                                            false -> case (Sname =:= "read") of
                                                                                true -> 63;
                                                                                false -> case (Sname =:= "write") of
                                                                                    true -> 64;
                                                                                    false -> case (Sname =:= "readv") of
                                                                                        true -> 65;
                                                                                        false -> case (Sname =:= "writev") of
                                                                                            true -> 66;
                                                                                            false -> case (Sname =:= "pread64") of
                                                                                                true -> 67;
                                                                                                false -> case (Sname =:= "pwrite64") of
                                                                                                    true -> 68;
                                                                                                    false -> case (Sname =:= "ppoll") of
                                                                                                        true -> 73;
                                                                                                        false -> case (Sname =:= "readlinkat") of
                                                                                                            true -> 78;
                                                                                                            false -> case (Sname =:= "newfstatat") of
                                                                                                                true -> 79;
                                                                                                                false -> case (Sname =:= "fstat") of
                                                                                                                    true -> 80;
                                                                                                                    false -> case (Sname =:= "fsync") of
                                                                                                                        true -> 82;
                                                                                                                        false -> case (Sname =:= "fdatasync") of
                                                                                                                            true -> 83;
                                                                                                                            false -> case (Sname =:= "exit") of
                                                                                                                                true -> 93;
                                                                                                                                false -> case (Sname =:= "exit_group") of
                                                                                                                                    true -> 94;
                                                                                                                                    false -> case (Sname =:= "futex") of
                                                                                                                                        true -> 98;
                                                                                                                                        false -> case (Sname =:= "nanosleep") of
                                                                                                                                            true -> 101;
                                                                                                                                            false -> case (Sname =:= "clock_gettime") of
                                                                                                                                                true -> 113;
                                                                                                                                                false -> case (Sname =:= "sched_yield") of
                                                                                                                                                    true -> 124;
                                                                                                                                                    false -> case (Sname =:= "kill") of
                                                                                                                                                        true -> 129;
                                                                                                                                                        false -> case (Sname =:= "rt_sigaction") of
                                                                                                                                                            true -> 134;
                                                                                                                                                            false -> case (Sname =:= "getrlimit") of
                                                                                                                                                                true -> 163;
                                                                                                                                                                false -> case (Sname =:= "umask") of
                                                                                                                                                                    true -> 166;
                                                                                                                                                                    false -> case (Sname =:= "prctl") of
                                                                                                                                                                        true -> 167;
                                                                                                                                                                        false -> case (Sname =:= "getpid") of
                                                                                                                                                                            true -> 172;
                                                                                                                                                                            false -> case (Sname =:= "getppid") of
                                                                                                                                                                                true -> 173;
                                                                                                                                                                                false -> case (Sname =:= "getuid") of
                                                                                                                                                                                    true -> 174;
                                                                                                                                                                                    false -> case (Sname =:= "geteuid") of
                                                                                                                                                                                        true -> 175;
                                                                                                                                                                                        false -> case (Sname =:= "getgid") of
                                                                                                                                                                                            true -> 176;
                                                                                                                                                                                            false -> case (Sname =:= "getegid") of
                                                                                                                                                                                                true -> 177;
                                                                                                                                                                                                false -> case (Sname =:= "gettid") of
                                                                                                                                                                                                    true -> 178;
                                                                                                                                                                                                    false -> case (Sname =:= "socket") of
                                                                                                                                                                                                        true -> 198;
                                                                                                                                                                                                        false -> case (Sname =:= "bind") of
                                                                                                                                                                                                            true -> 200;
                                                                                                                                                                                                            false -> case (Sname =:= "listen") of
                                                                                                                                                                                                                true -> 201;
                                                                                                                                                                                                                false -> case (Sname =:= "accept") of
                                                                                                                                                                                                                    true -> 202;
                                                                                                                                                                                                                    false -> case (Sname =:= "connect") of
                                                                                                                                                                                                                        true -> 203;
                                                                                                                                                                                                                        false -> case (Sname =:= "sendto") of
                                                                                                                                                                                                                            true -> 206;
                                                                                                                                                                                                                            false -> case (Sname =:= "recvfrom") of
                                                                                                                                                                                                                                true -> 207;
                                                                                                                                                                                                                                false -> case (Sname =:= "setsockopt") of
                                                                                                                                                                                                                                    true -> 208;
                                                                                                                                                                                                                                    false -> case (Sname =:= "getsockopt") of
                                                                                                                                                                                                                                        true -> 209;
                                                                                                                                                                                                                                        false -> case (Sname =:= "shutdown") of
                                                                                                                                                                                                                                            true -> 210;
                                                                                                                                                                                                                                            false -> case (Sname =:= "brk") of
                                                                                                                                                                                                                                                true -> 214;
                                                                                                                                                                                                                                                false -> case (Sname =:= "munmap") of
                                                                                                                                                                                                                                                    true -> 215;
                                                                                                                                                                                                                                                    false -> case (Sname =:= "clone") of
                                                                                                                                                                                                                                                        true -> 220;
                                                                                                                                                                                                                                                        false -> case (Sname =:= "execve") of
                                                                                                                                                                                                                                                            true -> 221;
                                                                                                                                                                                                                                                            false -> case (Sname =:= "mmap") of
                                                                                                                                                                                                                                                                true -> 222;
                                                                                                                                                                                                                                                                false -> case (Sname =:= "mprotect") of
                                                                                                                                                                                                                                                                    true -> 226;
                                                                                                                                                                                                                                                                    false -> case (Sname =:= "accept4") of
                                                                                                                                                                                                                                                                        true -> 242;
                                                                                                                                                                                                                                                                        false -> case (Sname =:= "wait4") of
                                                                                                                                                                                                                                                                            true -> 260;
                                                                                                                                                                                                                                                                            false -> case (Sname =:= "prlimit64") of
                                                                                                                                                                                                                                                                                true -> 261;
                                                                                                                                                                                                                                                                                false -> case (Sname =:= "renameat2") of
                                                                                                                                                                                                                                                                                    true -> 276;
                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "seccomp") of
                                                                                                                                                                                                                                                                                        true -> 277;
                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "getrandom") of
                                                                                                                                                                                                                                                                                            true -> 278;
                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "statx") of
                                                                                                                                                                                                                                                                                                true -> 291;
                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "close_range") of
                                                                                                                                                                                                                                                                                                    true -> 436;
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
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Test whether an AIR opcode name is one of the 10 integer comparison ops (`l.eq`..`l.uge`).
xa_be_a64_cmp_op_p(Opstr) ->
    ((Opstr =:= "l.eq") orelse (Opstr =:= "l.ne") orelse (Opstr =:= "l.lt") orelse (Opstr =:= "l.le") orelse (Opstr =:= "l.gt") orelse (Opstr =:= "l.ge") orelse (Opstr =:= "l.ult") orelse (Opstr =:= "l.ule") orelse (Opstr =:= "l.ugt") orelse (Opstr =:= "l.uge")).

%% Map an AIR integer comparison opcode to its ARMv8 condition code (`eq/ne/lt/le/gt/ge/cc/ls/hi/cs`).
xa_be_a64_cmp_op_cc(Opstr) ->
    case (Opstr =:= "l.eq") of
        true -> "eq";
        false -> case (Opstr =:= "l.ne") of
            true -> "ne";
            false -> case (Opstr =:= "l.lt") of
                true -> "lt";
                false -> case (Opstr =:= "l.le") of
                    true -> "le";
                    false -> case (Opstr =:= "l.gt") of
                        true -> "gt";
                        false -> case (Opstr =:= "l.ge") of
                            true -> "ge";
                            false -> case (Opstr =:= "l.ult") of
                                true -> "cc";
                                false -> case (Opstr =:= "l.ule") of
                                    true -> "ls";
                                    false -> case (Opstr =:= "l.ugt") of
                                        true -> "hi";
                                        false -> "cs"
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Main per-instruction lowering dispatcher
%% Classify a `l.select` arm (`gpr`, `zero` for XZR, `dmem`, `mem`, or `imm`) to choose branchless `csel` vs branch.
xa_be_a64_sel_arm_kind(Op, LocMap, Vmap, Fr) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> Xloc = xa_be_a64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr),
        case (al_car(Xloc) =:= gpr) of
            true -> [gpr | al_cdr(Xloc)];
            false -> case ((al_car(Xloc) =:= mem) andalso al_truthy(xa_be_a64_off_direct_p(al_cdr(Xloc), 8))) of
                true -> [dmem];
                false -> [mem]
            end
        end;
        false -> case ((xa_air_v_op_tag(Op) =:= 'imm-i') andalso (xa_air_v_op_arg1(Op) =:= 0)) of
            true -> [zero | 31];
            false -> [imm]
        end
    end.

%% Emit an unrolled 16B (`ldp`/`stp`), 8B, 4B, 2B, 1B copy sequence for constant `l.memcpy` lengths <= 64 bytes.
xa_be_a64_emit_memcpy_unroll(Off, Rem, St) ->
    case (Rem =< 0) of
        true -> St;
        false -> case (Rem >= 16) of
            true -> Q = al_div(Off, 8),
            _Th1 = St,
            _Th2 = xa_be_a64_emit(['ldp-off', 16, 17, 1, Q], _Th1),
            _Th3 = xa_be_a64_emit(['stp-off', 16, 17, 0, Q], _Th2),
            xa_be_a64_emit_memcpy_unroll(al_wrap((Off + 16)), al_wrap((Rem - 16)), _Th3);
            false -> case (Rem >= 8) of
                true -> _Th1_1 = St,
                _Th2_1 = xa_be_a64_emit(['ldr-x', 16, 1, Off], _Th1_1),
                _Th3_1 = xa_be_a64_emit(['str-x', 16, 0, Off], _Th2_1),
                xa_be_a64_emit_memcpy_unroll(al_wrap((Off + 8)), al_wrap((Rem - 8)), _Th3_1);
                false -> case (Rem >= 4) of
                    true -> _Th1_2 = St,
                    _Th2_2 = xa_be_a64_emit(['ldr-w', 16, 1, Off], _Th1_2),
                    _Th3_2 = xa_be_a64_emit(['str-w', 16, 0, Off], _Th2_2),
                    xa_be_a64_emit_memcpy_unroll(al_wrap((Off + 4)), al_wrap((Rem - 4)), _Th3_2);
                    false -> case (Rem >= 2) of
                        true -> _Th1_3 = St,
                        _Th2_3 = xa_be_a64_emit(['ldr-h', 16, 1, Off], _Th1_3),
                        _Th3_3 = xa_be_a64_emit(['str-h', 16, 0, Off], _Th2_3),
                        xa_be_a64_emit_memcpy_unroll(al_wrap((Off + 2)), al_wrap((Rem - 2)), _Th3_3);
                        false -> _Th1_4 = St,
                        _Th2_4 = xa_be_a64_emit(['ldr-b', 16, 1, Off], _Th1_4),
                        _Th3_4 = xa_be_a64_emit(['str-b', 16, 0, Off], _Th2_4),
                        xa_be_a64_emit_memcpy_unroll(al_wrap((Off + 1)), al_wrap((Rem - 1)), _Th3_4)
                    end
                end
            end
        end
    end.

%% Main per-instruction AArch64 lowering dispatcher covering all AIR-L ALU, FP, SIMD, memory,
%% atomic, closure, arena, catch, syscall, icache-flush (`dc-cvau`/`ic-ivau`), and call instructions.
xa_be_a64_lower_inst(Ins, Ipos, AirFn, Ctx, St) ->
    Opstr = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    FnLblMap = al_nth(0, Ctx),
    DataMap = al_nth(1, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    Fr = al_nth(4, Ctx),
    RaRes = al_nth(5, Ctx),
    BlkLblMap = al_nth(6, Ctx),
    Bmap = al_nth(7, Ctx),
    Valtbl = xa_air_fn_valtbl(AirFn),
    HasD0 = (is_list(Dsts) andalso Dsts =/= []),
    D0 = case al_truthy(HasD0) of
        true -> al_car(Dsts);
        false -> nil
    end,
    D0Ty = case al_truthy(HasD0) of
        true -> xa_air_v_dst_type(D0);
        false -> "val"
    end,
    D0Xloc = case al_truthy(HasD0) of
        true -> xa_be_a64_vreg_loc(xa_air_v_dst_name(D0), LocMap, Vmap, Fr);
        false -> nil
    end,
    case (Opstr =:= "h.const") of
        true -> xa_be_a64_store_const_xloc(D0Xloc, al_car(Args), true, DataMap, St);
        false -> case (Opstr =:= "h.refine") of
            true -> xa_be_a64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
            false -> case (Opstr =:= "h.clo.new") of
                true -> xa_be_a64_emit_clo_new(D0Xloc, Args, FnLblMap, LocMap, Vmap, Fr, DataMap, St);
                false -> case (Opstr =:= "l.clo.self") of
                    true -> St;
                    false -> case ((Opstr =:= "l.val.bits") orelse (Opstr =:= "l.ptr.to.i64") orelse (Opstr =:= "l.i64.to.ptr") orelse (Opstr =:= "l.val.from.i64")) of
                        true -> xa_be_a64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
                        false -> case (Opstr =:= "l.ptr.add") of
                            true -> xa_be_a64_emit_alu_gpr('add-r', add, D0Xloc, al_nth(0, Args), al_nth(1, Args), "i64", LocMap, Vmap, Fr, DataMap, St);
                            false -> case (Opstr =:= "l.hp.get") of
                                true -> xa_be_a64_store_gpr(D0Xloc, 27, St);
                                false -> case (Opstr =:= "l.hp.set") of
                                    true -> xa_be_a64_load_op_gpr(al_car(Args), 27, LocMap, Vmap, Fr, nil, DataMap, St);
                                    false -> case (Opstr =:= "l.hl.get") of
                                        true -> xa_be_a64_store_gpr(D0Xloc, 26, St);
                                        false -> case (Opstr =:= "l.hl.set") of
                                            true -> xa_be_a64_load_op_gpr(al_car(Args), 26, LocMap, Vmap, Fr, nil, DataMap, St);
                                            false -> case (Opstr =:= "l.fp.get") of
                                                true -> xa_be_a64_store_gpr(D0Xloc, 29, St);
                                                false -> case (Opstr =:= "l.alloca") of
                                                    true -> Dname = al_str(xa_air_v_dst_name(D0)),
                                                    Aoff = xa_sb_get_val(Dname, xa_be_a64_fr_alloca_map(Fr)),
                                                    case (Aoff =:= nil orelse Aoff =:= []) of
                                                        true -> error(("Missing A64 alloca frame slot for: " ++ Dname));
                                                        false ->
                                                            EffOff = (xa_be_a64_fr_alloca_base(Fr) + Aoff),
                                                            Dg = xa_be_a64_op_gpr_id(D0Xloc),
                                                            RD = case (Dg >= 0) of
                                                                true -> Dg;
                                                                false -> 16
                                                            end,
                                                            St1 = xa_be_a64_emit_add_off(RD, 29, EffOff, 17, St),
                                                            xa_be_a64_store_gpr(D0Xloc, RD, St1)
                                                    end;
                                                    false -> case (Opstr =:= "l.icache.flush") of
                                                        true -> LdcR = xa_be_a64_new_lbl(".La_icdc_", St),
                                                        Ldc = al_car(LdcR),
                                                        LdcdR = xa_be_a64_new_lbl(".La_icdcd_", al_cdr(LdcR)),
                                                        Ldcd = al_car(LdcdR),
                                                        LicR = xa_be_a64_new_lbl(".La_icic_", al_cdr(LdcdR)),
                                                        Lic = al_car(LicR),
                                                        LicdR = xa_be_a64_new_lbl(".La_icicd_", al_cdr(LicR)),
                                                        Licd = al_car(LicdR),
                                                        LdnR = xa_be_a64_new_lbl(".La_icdn_", al_cdr(LicdR)),
                                                        Ldn = al_car(LdnR),
                                                        _Th1 = al_cdr(LdnR),
                                                        _Th2 = xa_be_a64_emit(['stp-pre', 9, 10, 31, -4], _Th1),
                                                        _Th3 = xa_be_a64_emit(['stp-off', 11, 12, 31, 2], _Th2),
                                                        _Th4 = xa_be_a64_load_op_gpr(al_nth(0, Args), 16, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                                                        _Th5 = xa_be_a64_load_op_gpr(al_nth(1, Args), 10, LocMap, Vmap, Fr, nil, DataMap, _Th4),
                                                        _Th6 = xa_be_a64_emit(['mov-rr', 9, 16], _Th5),
                                                        _Th7 = xa_be_a64_emit(['cmp-i', 10, 0], _Th6),
                                                        _Th8 = xa_be_a64_emit([bcond, "le", Ldn], _Th7),
                                                        _Th9 = xa_be_a64_emit(['add-r', 10, 9, 10], _Th8),
                                                        _Th10 = xa_be_a64_emit(['mrs-ctr-el0', 11], _Th9),
                                                        _Th11 = xa_be_a64_emit([ubfm, 12, 11, 16, 19], _Th10),
                                                        _Th12 = xa_be_a64_emit([movz, 16, 4, 0], _Th11),
                                                        _Th13 = xa_be_a64_emit([lslv, 12, 16, 12], _Th12),
                                                        _Th14 = xa_be_a64_emit(['sub-i', 16, 12, 1], _Th13),
                                                        _Th15 = xa_be_a64_emit(['mvn-r', 16, 16], _Th14),
                                                        _Th16 = xa_be_a64_emit(['and-r', 16, 9, 16], _Th15),
                                                        _Th17 = xa_be_a64_emit([lbl, Ldc], _Th16),
                                                        _Th18 = xa_be_a64_emit(['cmp-r', 16, 10], _Th17),
                                                        _Th19 = xa_be_a64_emit([bcond, "cs", Ldcd], _Th18),
                                                        _Th20 = xa_be_a64_emit(['dc-cvau', 16], _Th19),
                                                        _Th21 = xa_be_a64_emit(['add-r', 16, 16, 12], _Th20),
                                                        _Th22 = xa_be_a64_emit([b, Ldc], _Th21),
                                                        _Th23 = xa_be_a64_emit([lbl, Ldcd], _Th22),
                                                        _Th24 = xa_be_a64_emit(['dsb-ish'], _Th23),
                                                        _Th25 = xa_be_a64_emit(['and-bm', 12, 11, 0, 3], _Th24),
                                                        _Th26 = xa_be_a64_emit([movz, 16, 4, 0], _Th25),
                                                        _Th27 = xa_be_a64_emit([lslv, 12, 16, 12], _Th26),
                                                        _Th28 = xa_be_a64_emit(['sub-i', 16, 12, 1], _Th27),
                                                        _Th29 = xa_be_a64_emit(['mvn-r', 16, 16], _Th28),
                                                        _Th30 = xa_be_a64_emit(['and-r', 16, 9, 16], _Th29),
                                                        _Th31 = xa_be_a64_emit([lbl, Lic], _Th30),
                                                        _Th32 = xa_be_a64_emit(['cmp-r', 16, 10], _Th31),
                                                        _Th33 = xa_be_a64_emit([bcond, "cs", Licd], _Th32),
                                                        _Th34 = xa_be_a64_emit(['ic-ivau', 16], _Th33),
                                                        _Th35 = xa_be_a64_emit(['add-r', 16, 16, 12], _Th34),
                                                        _Th36 = xa_be_a64_emit([b, Lic], _Th35),
                                                        _Th37 = xa_be_a64_emit([lbl, Licd], _Th36),
                                                        _Th38 = xa_be_a64_emit(['dsb-ish'], _Th37),
                                                        _Th39 = xa_be_a64_emit([isb], _Th38),
                                                        _Th40 = xa_be_a64_emit([lbl, Ldn], _Th39),
                                                        _Th41 = xa_be_a64_emit(['ldp-off', 11, 12, 31, 2], _Th40),
                                                        xa_be_a64_emit(['ldp-post', 9, 10, 31, 4], _Th41);
                                                        false -> case (Opstr =:= "l.sym.addr") of
                                                            true -> Lbl = al_str(xa_air_v_op_arg1(al_nth(0, Args))),
                                                            Dg_1 = xa_be_a64_op_gpr_id(D0Xloc),
                                                            RD_1 = case (Dg_1 >= 0) of
                                                                true -> Dg_1;
                                                                false -> 16
                                                            end,
                                                            _Th1_1 = St,
                                                            _Th2_1 = xa_be_a64_emit(['adr-lbl', RD_1, Lbl], _Th1_1),
                                                            xa_be_a64_store_gpr(D0Xloc, RD_1, _Th2_1);
                                                            false -> case (Opstr =:= "l.fix.word") of
                                                                true -> case al_truthy(xa_be_a64_attr_flag_p(xa_air_inst_attrs(Ins), "tag0")) of
                                                                    true -> xa_be_a64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
                                                                    false ->
                                                                        RD_2 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                            true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                            false -> 16
                                                                        end,
                                                                        _Th1_2 = St,
                                                                        _Th2_2 = xa_be_a64_load_op_gpr(al_car(Args), RD_2, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                                                                        _Th3_1 = xa_be_a64_emit_bitm('and-bm', 'and-r', RD_2, RD_2, -8, 17, _Th2_2),
                                                                        xa_be_a64_store_gpr(D0Xloc, RD_2, _Th3_1)
                                                                end;
                                                                false -> case (Opstr =:= "l.bitcast") of
                                                                    true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                    SrcOp = case al_truthy(HasTy) of
                                                                        true -> al_nth(1, Args);
                                                                        false -> al_car(Args)
                                                                    end,
                                                                    Dty = al_str(D0Ty),
                                                                    case ((Dty =:= "f32") andalso (xa_air_v_op_tag(SrcOp) =:= 'imm-f')) of
                                                                        true -> Dx = xa_be_a64_op_fpr_id(D0Xloc),
                                                                        Tx = case (Dx >= 0) of
                                                                            true -> Dx;
                                                                            false -> 30
                                                                        end,
                                                                        _Th1_3 = St,
                                                                        _Th2_3 = xa_be_a64_load_op_fpr_typed(SrcOp, "f32", Tx, LocMap, Vmap, Fr, DataMap, _Th1_3),
                                                                        xa_be_a64_store_fpr(D0Xloc, Tx, Fr, _Th2_3);
                                                                        false -> case (Dty =:= "i32") of
                                                                            true -> S1 = xa_be_a64_move_op_to_xloc(D0Xloc, SrcOp, LocMap, Vmap, Fr, nil, DataMap, St),
                                                                            Dg_2 = xa_be_a64_op_gpr_id(D0Xloc),
                                                                            case (Dg_2 >= 0) of
                                                                                true -> xa_be_a64_wrap_reg_width(Dg_2, "i32", true, S1);
                                                                                false ->
                                                                                    _Th1_4 = S1,
                                                                                    _Th2_4 = xa_be_a64_load_gpr(D0Xloc, 16, _Th1_4),
                                                                                    _Th3_2 = xa_be_a64_wrap_reg_width(16, "i32", true, _Th2_4),
                                                                                    xa_be_a64_store_gpr(D0Xloc, 16, _Th3_2)
                                                                            end;
                                                                            false -> xa_be_a64_move_op_to_xloc(D0Xloc, SrcOp, LocMap, Vmap, Fr, nil, DataMap, St)
                                                                        end
                                                                    end;
                                                                    false -> case (Opstr =:= "l.zext") of
                                                                        true -> HasTy_1 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                        SrcOp_1 = case al_truthy(HasTy_1) of
                                                                            true -> al_nth(1, Args);
                                                                            false -> al_car(Args)
                                                                        end,
                                                                        Sty = al_str(xa_air_v_op_type(SrcOp_1, Valtbl)),
                                                                        RD_3 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                            true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                            false -> 16
                                                                        end,
                                                                        St1_1 = xa_be_a64_load_op_gpr(SrcOp_1, RD_3, LocMap, Vmap, Fr, nil, DataMap, St),
                                                                        _Th1_5 = case (Sty =:= "b1") of
                                                                            true -> xa_be_a64_emit(['and-bm', RD_3, RD_3, 0, 0], St1_1);
                                                                            false -> xa_be_a64_wrap_reg_width(RD_3, Sty, nil, St1_1)
                                                                        end,
                                                                        _Th2_5 = xa_be_a64_wrap_reg_width(RD_3, al_str(D0Ty), true, _Th1_5),
                                                                        xa_be_a64_store_gpr(D0Xloc, RD_3, _Th2_5);
                                                                        false -> case (Opstr =:= "l.sext") of
                                                                            true -> HasTy_2 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                            SrcOp_2 = case al_truthy(HasTy_2) of
                                                                                true -> al_nth(1, Args);
                                                                                false -> al_car(Args)
                                                                            end,
                                                                            Sty_1 = al_str(xa_air_v_op_type(SrcOp_2, Valtbl)),
                                                                            RD_4 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                false -> 16
                                                                            end,
                                                                            _Th1_6 = St,
                                                                            _Th2_6 = xa_be_a64_load_op_gpr(SrcOp_2, RD_4, LocMap, Vmap, Fr, nil, DataMap, _Th1_6),
                                                                            _Th3_3 = xa_be_a64_wrap_reg_width(RD_4, Sty_1, true, _Th2_6),
                                                                            xa_be_a64_store_gpr(D0Xloc, RD_4, _Th3_3);
                                                                            false -> case (Opstr =:= "l.trunc") of
                                                                                true -> HasTy_3 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                SrcOp_3 = case al_truthy(HasTy_3) of
                                                                                    true -> al_nth(1, Args);
                                                                                    false -> al_car(Args)
                                                                                end,
                                                                                RD_5 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                    true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                    false -> 16
                                                                                end,
                                                                                _Th1_7 = St,
                                                                                _Th2_7 = xa_be_a64_load_op_gpr(SrcOp_3, RD_5, LocMap, Vmap, Fr, nil, DataMap, _Th1_7),
                                                                                _Th3_4 = xa_be_a64_wrap_reg_width(RD_5, al_str(D0Ty), true, _Th2_7),
                                                                                xa_be_a64_store_gpr(D0Xloc, RD_5, _Th3_4);
                                                                                false -> case (Opstr =:= "l.add") of
                                                                                    true -> xa_be_a64_emit_alu_gpr('add-r', add, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                    false -> case (Opstr =:= "l.sub") of
                                                                                        true -> xa_be_a64_emit_alu_gpr('sub-r', sub, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                        false -> case (Opstr =:= "l.mul") of
                                                                                            true -> xa_be_a64_emit_alu_gpr(mul, mul, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                            false -> case (Opstr =:= "l.and") of
                                                                                                true -> xa_be_a64_emit_alu_gpr('and-r', 'and', D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                                false -> case (Opstr =:= "l.or") of
                                                                                                    true -> xa_be_a64_emit_alu_gpr('orr-r', 'or', D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                                    false -> case (Opstr =:= "l.xor") of
                                                                                                        true -> xa_be_a64_emit_alu_gpr('eor-r', 'xor', D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                                        false -> case (Opstr =:= "l.not") of
                                                                                                            true -> RD_6 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                false -> 16
                                                                                                            end,
                                                                                                            _Th1_8 = St,
                                                                                                            _Th2_8 = xa_be_a64_load_op_gpr(al_car(Args), RD_6, LocMap, Vmap, Fr, nil, DataMap, _Th1_8),
                                                                                                            _Th3_5 = xa_be_a64_emit(['mvn-r', RD_6, RD_6], _Th2_8),
                                                                                                            _Th4_1 = xa_be_a64_wrap_reg_width(RD_6, al_str(D0Ty), true, _Th3_5),
                                                                                                            xa_be_a64_store_gpr(D0Xloc, RD_6, _Th4_1);
                                                                                                            false -> case (Opstr =:= "l.neg") of
                                                                                                                true -> RD_7 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                    true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                    false -> 16
                                                                                                                end,
                                                                                                                _Th1_9 = St,
                                                                                                                _Th2_9 = xa_be_a64_load_op_gpr(al_car(Args), RD_7, LocMap, Vmap, Fr, nil, DataMap, _Th1_9),
                                                                                                                _Th3_6 = xa_be_a64_emit(['neg-r', RD_7, RD_7], _Th2_9),
                                                                                                                _Th4_2 = xa_be_a64_wrap_reg_width(RD_7, al_str(D0Ty), true, _Th3_6),
                                                                                                                xa_be_a64_store_gpr(D0Xloc, RD_7, _Th4_2);
                                                                                                                false -> case ((Opstr =:= "l.add.ovf") orelse (Opstr =:= "l.sub.ovf") orelse (Opstr =:= "l.mul.ovf") orelse (Opstr =:= "l.add.c") orelse (Opstr =:= "l.sub.c")) of
                                                                                                                    true -> D1Xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr),
                                                                                                                    Kind = case (Opstr =:= "l.add.ovf") of
                                                                                                                        true -> 'add-ovf';
                                                                                                                        false -> case (Opstr =:= "l.sub.ovf") of
                                                                                                                            true -> 'sub-ovf';
                                                                                                                            false -> case (Opstr =:= "l.add.c") of
                                                                                                                                true -> 'add-c';
                                                                                                                                false -> case (Opstr =:= "l.sub.c") of
                                                                                                                                    true -> 'sub-c';
                                                                                                                                    false -> 'mul-ovf'
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end,
                                                                                                                    al_cdr(xa_be_a64_emit_alu_ovf_core(Kind, D0Xloc, D1Xloc, true, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St));
                                                                                                                    false -> case (Opstr =:= "l.shl") of
                                                                                                                        true -> xa_be_a64_emit_shift("shl", al_str(D0Ty), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                        false -> case (Opstr =:= "l.shr") of
                                                                                                                            true -> xa_be_a64_emit_shift("shr", al_str(D0Ty), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                            false -> case (Opstr =:= "l.sar") of
                                                                                                                                true -> xa_be_a64_emit_shift("sar", al_str(D0Ty), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                false -> case ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.udiv") orelse (Opstr =:= "l.srem") orelse (Opstr =:= "l.urem")) of
                                                                                                                                    true -> xa_be_a64_emit_divrem(Opstr, D0Ty, D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                    false -> case ((Opstr =:= "l.mulh") orelse (Opstr =:= "l.umulh")) of
                                                                                                                                        true -> OpA = al_nth(0, Args),
                                                                                                                                        OpB = al_nth(1, Args),
                                                                                                                                        Dg_3 = xa_be_a64_op_gpr_id(D0Xloc),
                                                                                                                                        Ag = case (xa_air_v_op_tag(OpA) =:= var) of
                                                                                                                                            true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
                                                                                                                                            false -> -1
                                                                                                                                        end,
                                                                                                                                        Bg = case (xa_air_v_op_tag(OpB) =:= var) of
                                                                                                                                            true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr));
                                                                                                                                            false -> -1
                                                                                                                                        end,
                                                                                                                                        RD_8 = case (Dg_3 >= 0) of
                                                                                                                                            true -> Dg_3;
                                                                                                                                            false -> 16
                                                                                                                                        end,
                                                                                                                                        Ra = case (Ag >= 0) of
                                                                                                                                            true -> Ag;
                                                                                                                                            false -> 16
                                                                                                                                        end,
                                                                                                                                        Rb = case (Bg >= 0) of
                                                                                                                                            true -> Bg;
                                                                                                                                            false -> 17
                                                                                                                                        end,
                                                                                                                                        MulhOp = case (Opstr =:= "l.mulh") of
                                                                                                                                            true -> smulh;
                                                                                                                                            false -> umulh
                                                                                                                                        end,
                                                                                                                                        St1_2 = case (Ag >= 0) of
                                                                                                                                            true -> St;
                                                                                                                                            false -> xa_be_a64_load_op_gpr(OpA, 16, LocMap, Vmap, Fr, nil, DataMap, St)
                                                                                                                                        end,
                                                                                                                                        St2 = case (Bg >= 0) of
                                                                                                                                            true -> St1_2;
                                                                                                                                            false -> xa_be_a64_load_op_gpr(OpB, 17, LocMap, Vmap, Fr, nil, DataMap, St1_2)
                                                                                                                                        end,
                                                                                                                                        _Th1_10 = St2,
                                                                                                                                        _Th2_10 = xa_be_a64_emit([MulhOp, RD_8, Ra, Rb], _Th1_10),
                                                                                                                                        xa_be_a64_store_gpr(D0Xloc, RD_8, _Th2_10);
                                                                                                                                        false -> case al_truthy(xa_be_a64_cmp_op_p(Opstr)) of
                                                                                                                                            true -> xa_be_a64_emit_cmp_b1(xa_be_a64_cmp_op_cc(Opstr), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                            false -> case (Opstr =:= "l.select") of
                                                                                                                                                true -> OpC = al_nth(0, Args),
                                                                                                                                                OpT = al_nth(1, Args),
                                                                                                                                                OpF = al_nth(2, Args),
                                                                                                                                                Dg_4 = xa_be_a64_op_gpr_id(D0Xloc),
                                                                                                                                                Kt = case (Dg_4 >= 0) of
                                                                                                                                                    true -> xa_be_a64_sel_arm_kind(OpT, LocMap, Vmap, Fr);
                                                                                                                                                    false -> nil
                                                                                                                                                end,
                                                                                                                                                Kf = case (Dg_4 >= 0) of
                                                                                                                                                    true -> xa_be_a64_sel_arm_kind(OpF, LocMap, Vmap, Fr);
                                                                                                                                                    false -> nil
                                                                                                                                                end,
                                                                                                                                                case ((Dg_4 >= 0) andalso (not al_truthy(xa_air_v_float_type_p(D0Ty))) andalso (not ((al_car(Kt) =:= mem) andalso (al_car(Kf) =:= mem)))) of
                                                                                                                                                    true ->
                                                                                                                                                        Cg = case (xa_air_v_op_tag(OpC) =:= var) of
                                                                                                                                                            true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpC), LocMap, Vmap, Fr));
                                                                                                                                                            false -> -1
                                                                                                                                                        end,
                                                                                                                                                        St1_3 = case (Cg >= 0) of
                                                                                                                                                            true -> xa_be_a64_emit(['cmp-i', Cg, 0], St);
                                                                                                                                                            false ->
                                                                                                                                                                _Th1_11 = St,
                                                                                                                                                                _Th2_11 = xa_be_a64_load_op_gpr(OpC, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_11),
                                                                                                                                                                xa_be_a64_emit(['cmp-i', 16, 0], _Th2_11)
                                                                                                                                                        end,
                                                                                                                                                        Rt = case (al_car(Kt) =:= gpr) of
                                                                                                                                                            true -> al_cdr(Kt);
                                                                                                                                                            false -> case (al_car(Kt) =:= zero) of
                                                                                                                                                                true -> 31;
                                                                                                                                                                false -> 16
                                                                                                                                                            end
                                                                                                                                                        end,
                                                                                                                                                        Rf = case (al_car(Kf) =:= gpr) of
                                                                                                                                                            true -> al_cdr(Kf);
                                                                                                                                                            false -> case (al_car(Kf) =:= zero) of
                                                                                                                                                                true -> 31;
                                                                                                                                                                false -> 17
                                                                                                                                                            end
                                                                                                                                                        end,
                                                                                                                                                        St2_1 = case (al_car(Kf) =:= mem) of
                                                                                                                                                            true ->
                                                                                                                                                                SF = xa_be_a64_load_op_gpr(OpF, 17, LocMap, Vmap, Fr, nil, DataMap, St1_3),
                                                                                                                                                                case (Rt =:= 16) of
                                                                                                                                                                    true -> xa_be_a64_load_op_gpr(OpT, 16, LocMap, Vmap, Fr, nil, DataMap, SF);
                                                                                                                                                                    false -> SF
                                                                                                                                                                end;
                                                                                                                                                            false ->
                                                                                                                                                                ST = case (Rt =:= 16) of
                                                                                                                                                                    true -> xa_be_a64_load_op_gpr(OpT, 16, LocMap, Vmap, Fr, nil, DataMap, St1_3);
                                                                                                                                                                    false -> St1_3
                                                                                                                                                                end,
                                                                                                                                                                case (Rf =:= 17) of
                                                                                                                                                                    true -> xa_be_a64_load_op_gpr(OpF, 17, LocMap, Vmap, Fr, nil, DataMap, ST);
                                                                                                                                                                    false -> ST
                                                                                                                                                                end
                                                                                                                                                        end,
                                                                                                                                                        xa_be_a64_emit([csel, Dg_4, Rt, Rf, "ne"], St2_1);
                                                                                                                                                    false ->
                                                                                                                                                        LfR = xa_be_a64_new_lbl(".Lself_", St),
                                                                                                                                                        Lf = al_car(LfR),
                                                                                                                                                        LdnR_1 = xa_be_a64_new_lbl(".Lseldn_", al_cdr(LfR)),
                                                                                                                                                        Ldn_1 = al_car(LdnR_1),
                                                                                                                                                        _Th1_12 = al_cdr(LdnR_1),
                                                                                                                                                        _Th2_12 = xa_be_a64_load_op_gpr(OpC, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_12),
                                                                                                                                                        _Th3_7 = xa_be_a64_emit(['cmp-i', 16, 0], _Th2_12),
                                                                                                                                                        _Th4_3 = xa_be_a64_emit([bcond, "eq", Lf], _Th3_7),
                                                                                                                                                        _Th5_1 = xa_be_a64_move_op_to_xloc(D0Xloc, OpT, LocMap, Vmap, Fr, nil, DataMap, _Th4_3),
                                                                                                                                                        _Th6_1 = xa_be_a64_emit([b, Ldn_1], _Th5_1),
                                                                                                                                                        _Th7_1 = xa_be_a64_emit([lbl, Lf], _Th6_1),
                                                                                                                                                        _Th8_1 = xa_be_a64_move_op_to_xloc(D0Xloc, OpF, LocMap, Vmap, Fr, nil, DataMap, _Th7_1),
                                                                                                                                                        xa_be_a64_emit([lbl, Ldn_1], _Th8_1)
                                                                                                                                                end;
                                                                                                                                                false -> case (Opstr =:= "l.alloc") of
                                                                                                                                                    true -> xa_be_a64_emit_alloc(D0Xloc, Args, xa_air_inst_attrs(Ins), nil, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                    false -> case (Opstr =:= "l.alloc.fill") of
                                                                                                                                                        true -> xa_be_a64_emit_alloc(D0Xloc, Args, xa_air_inst_attrs(Ins), true, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                        false -> case (Opstr =:= "l.tag") of
                                                                                                                                                            true -> Tg = xa_air_v_op_arg1(al_nth(1, Args)),
                                                                                                                                                            RD_9 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                                                                false -> 16
                                                                                                                                                            end,
                                                                                                                                                            _Th1_13 = St,
                                                                                                                                                            _Th2_13 = xa_be_a64_load_op_gpr(al_nth(0, Args), RD_9, LocMap, Vmap, Fr, nil, DataMap, _Th1_13),
                                                                                                                                                            _Th3_8 = xa_be_a64_emit_add_off(RD_9, RD_9, Tg, 17, _Th2_13),
                                                                                                                                                            xa_be_a64_store_gpr(D0Xloc, RD_9, _Th3_8);
                                                                                                                                                            false -> case (Opstr =:= "l.addr") of
                                                                                                                                                                true -> RD_10 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                    true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                                                                    false -> 16
                                                                                                                                                                end,
                                                                                                                                                                _Th1_14 = St,
                                                                                                                                                                _Th2_14 = xa_be_a64_load_op_gpr(al_nth(0, Args), RD_10, LocMap, Vmap, Fr, nil, DataMap, _Th1_14),
                                                                                                                                                                _Th3_9 = xa_be_a64_emit_bitm('and-bm', 'and-r', RD_10, RD_10, -8, 17, _Th2_14),
                                                                                                                                                                xa_be_a64_store_gpr(D0Xloc, RD_10, _Th3_9);
                                                                                                                                                                false -> case ((Opstr =:= "l.load") orelse (Opstr =:= "l.load.imm") orelse (Opstr =:= "l.load.vol") orelse (Opstr =:= "l.load.acq") orelse (Opstr =:= "l.load.sc")) of
                                                                                                                                                                    true -> xa_be_a64_emit_load(D0Xloc, Args, D0Ty, ((Opstr =:= "l.load.acq") orelse (Opstr =:= "l.load.sc")), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                    false -> case (Opstr =:= "l.loadx") of
                                                                                                                                                                        true -> xa_be_a64_emit_loadx(D0Xloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                        false -> case ((Opstr =:= "l.store") orelse (Opstr =:= "l.store.rel") orelse (Opstr =:= "l.store.sc")) of
                                                                                                                                                                            true -> xa_be_a64_emit_store(Args, ((Opstr =:= "l.store.rel") orelse (Opstr =:= "l.store.sc")), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                            false -> case (Opstr =:= "l.storex") of
                                                                                                                                                                                true -> xa_be_a64_emit_storex(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                false -> case (Opstr =:= "l.store.wb") of
                                                                                                                                                                                    true -> xa_be_a64_emit_store_wb(Args, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                    false -> case (Opstr =:= "l.tc.load") of
                                                                                                                                                                                        true -> HasTy_4 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                        Rem = case al_truthy(HasTy_4) of
                                                                                                                                                                                            true -> al_cdr(Args);
                                                                                                                                                                                            false -> Args
                                                                                                                                                                                        end,
                                                                                                                                                                                        Sname = xa_air_v_tc_slot_name(al_car(Rem)),
                                                                                                                                                                                        Sinfo = xa_air_tc_slot_info(Sname),
                                                                                                                                                                                        Off = al_nth(0, Sinfo),
                                                                                                                                                                                        HasIdx = (xa_list_len(Rem) >= 2),
                                                                                                                                                                                        OpIdx = case al_truthy(HasIdx) of
                                                                                                                                                                                            true -> al_nth(1, Rem);
                                                                                                                                                                                            false -> nil
                                                                                                                                                                                        end,
                                                                                                                                                                                        IdxImm = case al_truthy(HasIdx) of true -> (xa_air_v_op_tag(OpIdx) =:= 'imm-i'); false -> nil end,
                                                                                                                                                                                        EffOff_1 = case al_truthy(IdxImm) of
                                                                                                                                                                                            true -> (Off + (8 * xa_air_v_op_arg1(OpIdx)));
                                                                                                                                                                                            false -> Off
                                                                                                                                                                                        end,
                                                                                                                                                                                        Mty = case al_truthy(xa_air_v_float_type_p(D0Ty)) of
                                                                                                                                                                                            true -> "f64";
                                                                                                                                                                                            false -> "i64"
                                                                                                                                                                                        end,
                                                                                                                                                                                        case ((not al_truthy(HasIdx)) orelse al_truthy(IdxImm)) of
                                                                                                                                                                                            true -> xa_be_a64_load_from_mem(D0Xloc, Mty, 28, EffOff_1, Fr, St);
                                                                                                                                                                                            false ->
                                                                                                                                                                                                _Th1_15 = St,
                                                                                                                                                                                                _Th2_15 = xa_be_a64_load_op_gpr(OpIdx, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_15),
                                                                                                                                                                                                _Th3_10 = xa_be_a64_emit(['add-r-lsl', 16, 28, 16, 3], _Th2_15),
                                                                                                                                                                                                xa_be_a64_load_from_mem(D0Xloc, Mty, 16, Off, Fr, _Th3_10)
                                                                                                                                                                                        end;
                                                                                                                                                                                        false -> case (Opstr =:= "l.tc.store") of
                                                                                                                                                                                            true -> HasTy_5 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                            Rem_1 = case al_truthy(HasTy_5) of
                                                                                                                                                                                                true -> al_cdr(Args);
                                                                                                                                                                                                false -> Args
                                                                                                                                                                                            end,
                                                                                                                                                                                            Sname_1 = xa_air_v_tc_slot_name(al_car(Rem_1)),
                                                                                                                                                                                            Sinfo_1 = xa_air_tc_slot_info(Sname_1),
                                                                                                                                                                                            Off_1 = al_nth(0, Sinfo_1),
                                                                                                                                                                                            Nrem = xa_list_len(Rem_1),
                                                                                                                                                                                            Mty_1 = case al_truthy(HasTy_5) of
                                                                                                                                                                                                true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                                                                                                                                                                                                false -> "i64"
                                                                                                                                                                                            end,
                                                                                                                                                                                            case (Nrem =:= 2) of
                                                                                                                                                                                                true -> xa_be_a64_store_to_mem(Mty_1, 28, Off_1, al_nth(1, Rem_1), nil, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                false ->
                                                                                                                                                                                                    OpIdx_1 = al_nth(1, Rem_1),
                                                                                                                                                                                                    OpV = al_nth(2, Rem_1),
                                                                                                                                                                                                    case (xa_air_v_op_tag(OpIdx_1) =:= 'imm-i') of
                                                                                                                                                                                                        true -> xa_be_a64_store_to_mem(Mty_1, 28, (Off_1 + (8 * xa_air_v_op_arg1(OpIdx_1))), OpV, nil, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                        false ->
                                                                                                                                                                                                            _Th1_16 = St,
                                                                                                                                                                                                            _Th2_16 = xa_be_a64_load_op_gpr(OpIdx_1, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_16),
                                                                                                                                                                                                            _Th3_11 = xa_be_a64_emit(['add-r-lsl', 16, 28, 16, 3], _Th2_16),
                                                                                                                                                                                                            xa_be_a64_store_to_mem(Mty_1, 16, Off_1, OpV, nil, LocMap, Vmap, Fr, DataMap, _Th3_11)
                                                                                                                                                                                                    end
                                                                                                                                                                                            end;
                                                                                                                                                                                            false -> case (Opstr =:= "l.memcpy") of
                                                                                                                                                                                                true -> OpLen = al_nth(2, Args),
                                                                                                                                                                                                ImmP = ((xa_air_v_op_tag(OpLen) =:= 'imm-i') andalso is_number(xa_air_v_op_arg1(OpLen)) andalso (not is_float(xa_air_v_op_arg1(OpLen)))),
                                                                                                                                                                                                ImmN = case al_truthy(ImmP) of
                                                                                                                                                                                                    true -> xa_air_v_op_arg1(OpLen);
                                                                                                                                                                                                    false -> -1
                                                                                                                                                                                                end,
                                                                                                                                                                                                case (al_truthy(ImmP) andalso (ImmN =< 0)) of
                                                                                                                                                                                                    true -> St;
                                                                                                                                                                                                    false -> case (al_truthy(ImmP) andalso (ImmN =< 64)) of
                                                                                                                                                                                                        true -> _Th1_17 = St,
                                                                                                                                                                                                        _Th2_17 = xa_be_a64_emit_fixed_args_setup([al_nth(0, Args), al_nth(1, Args)], nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_17),
                                                                                                                                                                                                        xa_be_a64_emit_memcpy_unroll(0, ImmN, _Th2_17);
                                                                                                                                                                                                        false -> L8R = xa_be_a64_new_lbl(".Lmcp8_", St),
                                                                                                                                                                                                        L8 = al_car(L8R),
                                                                                                                                                                                                        LtR = xa_be_a64_new_lbl(".Lmcpt_", al_cdr(L8R)),
                                                                                                                                                                                                        Lt = al_car(LtR),
                                                                                                                                                                                                        LtlR = xa_be_a64_new_lbl(".Lmcptl_", al_cdr(LtR)),
                                                                                                                                                                                                        Ltl = al_car(LtlR),
                                                                                                                                                                                                        LdnR_2 = xa_be_a64_new_lbl(".Lmcdn_", al_cdr(LtlR)),
                                                                                                                                                                                                        Ldn_2 = al_car(LdnR_2),
                                                                                                                                                                                                        _Th1_18 = al_cdr(LdnR_2),
                                                                                                                                                                                                        _Th2_18 = xa_be_a64_emit_fixed_args_setup(Args, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_18),
                                                                                                                                                                                                        _Th3_12 = xa_be_a64_emit(['cmp-i', 2, 0], _Th2_18),
                                                                                                                                                                                                        _Th4_4 = xa_be_a64_emit([bcond, "le", Ldn_2], _Th3_12),
                                                                                                                                                                                                        _Th5_2 = xa_be_a64_emit(['cmp-i', 2, 8], _Th4_4),
                                                                                                                                                                                                        _Th6_2 = xa_be_a64_emit([bcond, "lo", Lt], _Th5_2),
                                                                                                                                                                                                        _Th7_2 = xa_be_a64_emit([lbl, L8], _Th6_2),
                                                                                                                                                                                                        _Th8_2 = xa_be_a64_emit(['ldr-x', 16, 1, 0], _Th7_2),
                                                                                                                                                                                                        _Th9_1 = xa_be_a64_emit(['str-x', 16, 0, 0], _Th8_2),
                                                                                                                                                                                                        _Th10_1 = xa_be_a64_emit(['add-i', 1, 1, 8], _Th9_1),
                                                                                                                                                                                                        _Th11_1 = xa_be_a64_emit(['add-i', 0, 0, 8], _Th10_1),
                                                                                                                                                                                                        _Th12_1 = xa_be_a64_emit(['sub-i', 2, 2, 8], _Th11_1),
                                                                                                                                                                                                        _Th13_1 = xa_be_a64_emit(['cmp-i', 2, 8], _Th12_1),
                                                                                                                                                                                                        _Th14_1 = xa_be_a64_emit([bcond, "cs", L8], _Th13_1),
                                                                                                                                                                                                        _Th15_1 = xa_be_a64_emit([lbl, Lt], _Th14_1),
                                                                                                                                                                                                        _Th16_1 = xa_be_a64_emit([cbz, 2, Ldn_2], _Th15_1),
                                                                                                                                                                                                        _Th17_1 = xa_be_a64_emit([lbl, Ltl], _Th16_1),
                                                                                                                                                                                                        _Th18_1 = xa_be_a64_emit(['ldr-b', 16, 1, 0], _Th17_1),
                                                                                                                                                                                                        _Th19_1 = xa_be_a64_emit(['str-b', 16, 0, 0], _Th18_1),
                                                                                                                                                                                                        _Th20_1 = xa_be_a64_emit(['add-i', 1, 1, 1], _Th19_1),
                                                                                                                                                                                                        _Th21_1 = xa_be_a64_emit(['add-i', 0, 0, 1], _Th20_1),
                                                                                                                                                                                                        _Th22_1 = xa_be_a64_emit(['subs-i', 2, 2, 1], _Th21_1),
                                                                                                                                                                                                        _Th23_1 = xa_be_a64_emit([bcond, "ne", Ltl], _Th22_1),
                                                                                                                                                                                                        xa_be_a64_emit([lbl, Ldn_2], _Th23_1)
                                                                                                                                                                                                    end
                                                                                                                                                                                                end;
                                                                                                                                                                                                false -> case (Opstr =:= "l.memset") of
                                                                                                                                                                                                    true -> L8R_1 = xa_be_a64_new_lbl(".Lmset8_", St),
                                                                                                                                                                                                    L8_1 = al_car(L8R_1),
                                                                                                                                                                                                    LtR_1 = xa_be_a64_new_lbl(".Lmsett_", al_cdr(L8R_1)),
                                                                                                                                                                                                    Lt_1 = al_car(LtR_1),
                                                                                                                                                                                                    LtlR_1 = xa_be_a64_new_lbl(".Lmsettl_", al_cdr(LtR_1)),
                                                                                                                                                                                                    Ltl_1 = al_car(LtlR_1),
                                                                                                                                                                                                    LdnR_3 = xa_be_a64_new_lbl(".Lmsdn_", al_cdr(LtlR_1)),
                                                                                                                                                                                                    Ldn_3 = al_car(LdnR_3),
                                                                                                                                                                                                    _Th1_19 = al_cdr(LdnR_3),
                                                                                                                                                                                                    _Th2_19 = xa_be_a64_emit_fixed_args_setup(Args, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_19),
                                                                                                                                                                                                    _Th3_13 = xa_be_a64_emit(['cmp-i', 2, 0], _Th2_19),
                                                                                                                                                                                                    _Th4_5 = xa_be_a64_emit([bcond, "le", Ldn_3], _Th3_13),
                                                                                                                                                                                                    _Th5_3 = xa_be_a64_emit(['cmp-i', 2, 8], _Th4_5),
                                                                                                                                                                                                    _Th6_3 = xa_be_a64_emit([bcond, "lo", Lt_1], _Th5_3),
                                                                                                                                                                                                    _Th7_3 = xa_be_a64_emit(['and-bm', 1, 1, 0, 7], _Th6_3),
                                                                                                                                                                                                    _Th8_3 = xa_be_a64_emit_imm64(16, 72340172838076673, _Th7_3),
                                                                                                                                                                                                    _Th9_2 = xa_be_a64_emit([mul, 3, 1, 16], _Th8_3),
                                                                                                                                                                                                    _Th10_2 = xa_be_a64_emit([lbl, L8_1], _Th9_2),
                                                                                                                                                                                                    _Th11_2 = xa_be_a64_emit(['str-x', 3, 0, 0], _Th10_2),
                                                                                                                                                                                                    _Th12_2 = xa_be_a64_emit(['add-i', 0, 0, 8], _Th11_2),
                                                                                                                                                                                                    _Th13_2 = xa_be_a64_emit(['sub-i', 2, 2, 8], _Th12_2),
                                                                                                                                                                                                    _Th14_2 = xa_be_a64_emit(['cmp-i', 2, 8], _Th13_2),
                                                                                                                                                                                                    _Th15_2 = xa_be_a64_emit([bcond, "cs", L8_1], _Th14_2),
                                                                                                                                                                                                    _Th16_2 = xa_be_a64_emit([lbl, Lt_1], _Th15_2),
                                                                                                                                                                                                    _Th17_2 = xa_be_a64_emit([cbz, 2, Ldn_3], _Th16_2),
                                                                                                                                                                                                    _Th18_2 = xa_be_a64_emit([lbl, Ltl_1], _Th17_2),
                                                                                                                                                                                                    _Th19_2 = xa_be_a64_emit(['str-b', 1, 0, 0], _Th18_2),
                                                                                                                                                                                                    _Th20_2 = xa_be_a64_emit(['add-i', 0, 0, 1], _Th19_2),
                                                                                                                                                                                                    _Th21_2 = xa_be_a64_emit(['subs-i', 2, 2, 1], _Th20_2),
                                                                                                                                                                                                    _Th22_2 = xa_be_a64_emit([bcond, "ne", Ltl_1], _Th21_2),
                                                                                                                                                                                                    xa_be_a64_emit([lbl, Ldn_3], _Th22_2);
                                                                                                                                                                                                    false -> case ((Opstr =:= "l.fadd") orelse (Opstr =:= "l.fsub") orelse (Opstr =:= "l.fmul") orelse (Opstr =:= "l.fdiv")) of
                                                                                                                                                                                                        true -> F32P = (al_str(D0Ty) =:= "f32"),
                                                                                                                                                                                                        Fop = case (Opstr =:= "l.fadd") of
                                                                                                                                                                                                            true -> 'fadd-d';
                                                                                                                                                                                                            false -> case (Opstr =:= "l.fsub") of
                                                                                                                                                                                                                true -> 'fsub-d';
                                                                                                                                                                                                                false -> case (Opstr =:= "l.fmul") of
                                                                                                                                                                                                                    true -> 'fmul-d';
                                                                                                                                                                                                                    false -> 'fdiv-d'
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end,
                                                                                                                                                                                                        xa_be_a64_emit_fpr_binop(Fop, D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St, case al_truthy(F32P) of
    true -> "f32";
    false -> "f64"
end, F32P);
                                                                                                                                                                                                        false -> case (Opstr =:= "l.fsqrt") of
                                                                                                                                                                                                            true -> F32P_1 = (al_str(D0Ty) =:= "f32"),
                                                                                                                                                                                                            Ety = case al_truthy(F32P_1) of
                                                                                                                                                                                                                true -> "f32";
                                                                                                                                                                                                                false -> "f64"
                                                                                                                                                                                                            end,
                                                                                                                                                                                                            Dx_1 = xa_be_a64_op_fpr_id(D0Xloc),
                                                                                                                                                                                                            Tx_1 = case (Dx_1 >= 0) of
                                                                                                                                                                                                                true -> Dx_1;
                                                                                                                                                                                                                false -> 30
                                                                                                                                                                                                            end,
                                                                                                                                                                                                            S0 = xa_be_a64_load_op_fpr_typed(al_car(Args), Ety, Tx_1, LocMap, Vmap, Fr, DataMap, St),
                                                                                                                                                                                                            S1_1 = case al_truthy(F32P_1) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    _Th1_20 = S0,
                                                                                                                                                                                                                    _Th2_20 = xa_be_a64_emit(['fcvt-ds', Tx_1, Tx_1], _Th1_20),
                                                                                                                                                                                                                    _Th3_14 = xa_be_a64_emit(['fsqrt-d', Tx_1, Tx_1], _Th2_20),
                                                                                                                                                                                                                    xa_be_a64_emit(['fcvt-sd', Tx_1, Tx_1], _Th3_14);
                                                                                                                                                                                                                false -> xa_be_a64_emit(['fsqrt-d', Tx_1, Tx_1], S0)
                                                                                                                                                                                                            end,
                                                                                                                                                                                                            xa_be_a64_store_fpr(D0Xloc, Tx_1, Fr, S1_1);
                                                                                                                                                                                                            false -> case (Opstr =:= "l.fma") of
                                                                                                                                                                                                                true -> xa_be_a64_emit_fma(D0Xloc, D0Ty, al_nth(0, Args), al_nth(1, Args), al_nth(2, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                false -> case (Opstr =:= "l.fcmp") of
                                                                                                                                                                                                                    true -> xa_be_a64_emit_fcmp(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                    false -> case (Opstr =:= "l.cvt.i64.f64") of
                                                                                                                                                                                                                        true -> Dg_5 = xa_be_a64_op_gpr_id(D0Xloc),
                                                                                                                                                                                                                        RD_11 = case (Dg_5 >= 0) of
                                                                                                                                                                                                                            true -> Dg_5;
                                                                                                                                                                                                                            false -> 17
                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                        _Th1_21 = St,
                                                                                                                                                                                                                        _Th2_21 = xa_be_a64_load_op_fpr(al_car(Args), 30, LocMap, Vmap, Fr, DataMap, _Th1_21),
                                                                                                                                                                                                                        _Th3_15 = xa_be_a64_emit(['fcvtzs-xd', RD_11, 30], _Th2_21),
                                                                                                                                                                                                                        _Th4_6 = xa_be_a64_emit([movz, 16, 32768, 3], _Th3_15),
                                                                                                                                                                                                                        _Th5_4 = xa_be_a64_emit(['adds-i', 31, RD_11, 1], _Th4_6),
                                                                                                                                                                                                                        _Th6_4 = xa_be_a64_emit([csel, RD_11, 16, RD_11, "vs"], _Th5_4),
                                                                                                                                                                                                                        _Th7_4 = xa_be_a64_emit(['fcmp-d', 30, 30], _Th6_4),
                                                                                                                                                                                                                        _Th8_4 = xa_be_a64_emit([csel, RD_11, 16, RD_11, "vs"], _Th7_4),
                                                                                                                                                                                                                        xa_be_a64_store_gpr(D0Xloc, RD_11, _Th8_4);
                                                                                                                                                                                                                        false -> case (Opstr =:= "l.cvt.f64.i64") of
                                                                                                                                                                                                                            true -> Dx_2 = xa_be_a64_op_fpr_id(D0Xloc),
                                                                                                                                                                                                                            Tx_2 = case (Dx_2 >= 0) of
                                                                                                                                                                                                                                true -> Dx_2;
                                                                                                                                                                                                                                false -> 30
                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                            _Th1_22 = St,
                                                                                                                                                                                                                            _Th2_22 = xa_be_a64_load_op_gpr(al_car(Args), 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_22),
                                                                                                                                                                                                                            _Th3_16 = xa_be_a64_emit(['scvtf-dx', Tx_2, 16], _Th2_22),
                                                                                                                                                                                                                            xa_be_a64_store_fpr(D0Xloc, Tx_2, Fr, _Th3_16);
                                                                                                                                                                                                                            false -> case (Opstr =:= "l.cvt.f32.f64") of
                                                                                                                                                                                                                                true -> Dx_3 = xa_be_a64_op_fpr_id(D0Xloc),
                                                                                                                                                                                                                                Tx_3 = case (Dx_3 >= 0) of
                                                                                                                                                                                                                                    true -> Dx_3;
                                                                                                                                                                                                                                    false -> 30
                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                _Th1_23 = St,
                                                                                                                                                                                                                                _Th2_23 = xa_be_a64_load_op_fpr(al_car(Args), Tx_3, LocMap, Vmap, Fr, DataMap, _Th1_23),
                                                                                                                                                                                                                                _Th3_17 = xa_be_a64_emit(['fcvt-sd', Tx_3, Tx_3], _Th2_23),
                                                                                                                                                                                                                                xa_be_a64_store_fpr(D0Xloc, Tx_3, Fr, _Th3_17);
                                                                                                                                                                                                                                false -> case (Opstr =:= "l.cvt.f64.f32") of
                                                                                                                                                                                                                                    true -> Dx_4 = xa_be_a64_op_fpr_id(D0Xloc),
                                                                                                                                                                                                                                    Tx_4 = case (Dx_4 >= 0) of
                                                                                                                                                                                                                                        true -> Dx_4;
                                                                                                                                                                                                                                        false -> 30
                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                    _Th1_24 = St,
                                                                                                                                                                                                                                    _Th2_24 = xa_be_a64_load_op_fpr_typed(al_car(Args), "f32", Tx_4, LocMap, Vmap, Fr, DataMap, _Th1_24),
                                                                                                                                                                                                                                    _Th3_18 = xa_be_a64_emit(['fcvt-ds', Tx_4, Tx_4], _Th2_24),
                                                                                                                                                                                                                                    xa_be_a64_store_fpr(D0Xloc, Tx_4, Fr, _Th3_18);
                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.popcnt") of
                                                                                                                                                                                                                                        true -> RD_12 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                            true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                            false -> 16
                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                        Dty_1 = al_str(D0Ty),
                                                                                                                                                                                                                                        S0_1 = xa_be_a64_load_op_gpr(al_car(Args), 16, LocMap, Vmap, Fr, nil, DataMap, St),
                                                                                                                                                                                                                                        S1_2 = case (Dty_1 =:= "i8") of
                                                                                                                                                                                                                                            true -> xa_be_a64_emit(['and-bm', 16, 16, 0, 7], S0_1);
                                                                                                                                                                                                                                            false -> case (Dty_1 =:= "i16") of
                                                                                                                                                                                                                                                true -> xa_be_a64_emit(['and-bm', 16, 16, 0, 15], S0_1);
                                                                                                                                                                                                                                                false -> case (Dty_1 =:= "i32") of
                                                                                                                                                                                                                                                    true -> xa_be_a64_emit(['and-bm', 16, 16, 0, 31], S0_1);
                                                                                                                                                                                                                                                    false -> S0_1
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                        _Th1_25 = S1_2,
                                                                                                                                                                                                                                        _Th2_25 = xa_be_a64_emit(['fmov-dx', 31, 16], _Th1_25),
                                                                                                                                                                                                                                        _Th3_19 = xa_be_a64_emit(['cnt-8b', 31, 31], _Th2_25),
                                                                                                                                                                                                                                        _Th4_7 = xa_be_a64_emit(['addv-8b', 31, 31], _Th3_19),
                                                                                                                                                                                                                                        _Th5_5 = xa_be_a64_emit(['fmov-xd', RD_12, 31], _Th4_7),
                                                                                                                                                                                                                                        xa_be_a64_store_gpr(D0Xloc, RD_12, _Th5_5);
                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.ctz") of
                                                                                                                                                                                                                                            true -> RD_13 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                                true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                                false -> 16
                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                            _Th1_26 = St,
                                                                                                                                                                                                                                            _Th2_26 = xa_be_a64_load_op_gpr(al_car(Args), RD_13, LocMap, Vmap, Fr, nil, DataMap, _Th1_26),
                                                                                                                                                                                                                                            _Th3_20 = xa_be_a64_emit([rbit, RD_13, RD_13], _Th2_26),
                                                                                                                                                                                                                                            _Th4_8 = xa_be_a64_emit([clz, RD_13, RD_13], _Th3_20),
                                                                                                                                                                                                                                            xa_be_a64_store_gpr(D0Xloc, RD_13, _Th4_8);
                                                                                                                                                                                                                                            false -> case (Opstr =:= "l.clz") of
                                                                                                                                                                                                                                                true -> RD_14 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                                    true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                                    false -> 16
                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                _Th1_27 = St,
                                                                                                                                                                                                                                                _Th2_27 = xa_be_a64_load_op_gpr(al_car(Args), RD_14, LocMap, Vmap, Fr, nil, DataMap, _Th1_27),
                                                                                                                                                                                                                                                _Th3_21 = xa_be_a64_emit([clz, RD_14, RD_14], _Th2_27),
                                                                                                                                                                                                                                                xa_be_a64_store_gpr(D0Xloc, RD_14, _Th3_21);
                                                                                                                                                                                                                                                false -> case (Opstr =:= "l.bswap") of
                                                                                                                                                                                                                                                    true -> RD_15 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                                        true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                                        false -> 16
                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                    Dty_2 = al_str(D0Ty),
                                                                                                                                                                                                                                                    S0_2 = xa_be_a64_load_op_gpr(al_car(Args), RD_15, LocMap, Vmap, Fr, nil, DataMap, St),
                                                                                                                                                                                                                                                    S1_3 = case (Dty_2 =:= "i8") of
                                                                                                                                                                                                                                                        true -> xa_be_a64_wrap_reg_width(RD_15, "i8", true, S0_2);
                                                                                                                                                                                                                                                        false -> case (Dty_2 =:= "i16") of
                                                                                                                                                                                                                                                            true -> _Th1_28 = S0_2,
                                                                                                                                                                                                                                                            _Th2_28 = xa_be_a64_emit([rev, RD_15, RD_15], _Th1_28),
                                                                                                                                                                                                                                                            _Th3_22 = xa_be_a64_emit([ubfm, RD_15, RD_15, 48, 63], _Th2_28),
                                                                                                                                                                                                                                                            xa_be_a64_wrap_reg_width(RD_15, "i16", true, _Th3_22);
                                                                                                                                                                                                                                                            false -> case (Dty_2 =:= "i32") of
                                                                                                                                                                                                                                                                true -> _Th1_29 = S0_2,
                                                                                                                                                                                                                                                                _Th2_29 = xa_be_a64_emit([rev32, RD_15, RD_15], _Th1_29),
                                                                                                                                                                                                                                                                xa_be_a64_wrap_reg_width(RD_15, "i32", true, _Th2_29);
                                                                                                                                                                                                                                                                false -> xa_be_a64_emit([rev, RD_15, RD_15], S0_2)
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                    xa_be_a64_store_gpr(D0Xloc, RD_15, S1_3);
                                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.rotr32") of
                                                                                                                                                                                                                                                        true -> Dg_6 = xa_be_a64_op_gpr_id(D0Xloc),
                                                                                                                                                                                                                                                        RD_16 = case (Dg_6 >= 0) of
                                                                                                                                                                                                                                                            true -> Dg_6;
                                                                                                                                                                                                                                                            false -> 16
                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                        WrapTy = case (al_str(D0Ty) =:= "i32") of
                                                                                                                                                                                                                                                            true -> "i32";
                                                                                                                                                                                                                                                            false -> "i64"
                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                        case (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') of
                                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                                _Th1_30 = St,
                                                                                                                                                                                                                                                                _Th2_30 = xa_be_a64_load_op_gpr(al_nth(0, Args), RD_16, LocMap, Vmap, Fr, nil, DataMap, _Th1_30),
                                                                                                                                                                                                                                                                _Th3_23 = xa_be_a64_emit(['ror-i32', RD_16, RD_16, al_mod(xa_air_v_op_arg1(al_nth(1, Args)), 32)], _Th2_30),
                                                                                                                                                                                                                                                                _Th4_9 = xa_be_a64_wrap_reg_width(RD_16, WrapTy, true, _Th3_23),
                                                                                                                                                                                                                                                                xa_be_a64_store_gpr(D0Xloc, RD_16, _Th4_9);
                                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                                Ag_1 = case (xa_air_v_op_tag(al_nth(0, Args)) =:= var) of
                                                                                                                                                                                                                                                                    true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(al_nth(0, Args)), LocMap, Vmap, Fr));
                                                                                                                                                                                                                                                                    false -> -1
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                Bg_1 = case (xa_air_v_op_tag(al_nth(1, Args)) =:= var) of
                                                                                                                                                                                                                                                                    true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(al_nth(1, Args)), LocMap, Vmap, Fr));
                                                                                                                                                                                                                                                                    false -> -1
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                Ra_1 = case (Ag_1 >= 0) of
                                                                                                                                                                                                                                                                    true -> Ag_1;
                                                                                                                                                                                                                                                                    false -> 16
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                Rb_1 = case (Bg_1 >= 0) of
                                                                                                                                                                                                                                                                    true -> Bg_1;
                                                                                                                                                                                                                                                                    false -> 17
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                S0_3 = case (Ag_1 < 0) of
                                                                                                                                                                                                                                                                    true -> xa_be_a64_load_op_gpr(al_nth(0, Args), Ra_1, LocMap, Vmap, Fr, nil, DataMap, St);
                                                                                                                                                                                                                                                                    false -> St
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                S1_4 = case (Bg_1 < 0) of
                                                                                                                                                                                                                                                                    true -> xa_be_a64_load_op_gpr(al_nth(1, Args), Rb_1, LocMap, Vmap, Fr, nil, DataMap, S0_3);
                                                                                                                                                                                                                                                                    false -> S0_3
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                _Th1_31 = S1_4,
                                                                                                                                                                                                                                                                _Th2_31 = xa_be_a64_emit([rorv32, RD_16, Ra_1, Rb_1], _Th1_31),
                                                                                                                                                                                                                                                                _Th3_24 = xa_be_a64_wrap_reg_width(RD_16, WrapTy, true, _Th2_31),
                                                                                                                                                                                                                                                                xa_be_a64_store_gpr(D0Xloc, RD_16, _Th3_24)
                                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.cycles") of
                                                                                                                                                                                                                                                            true -> RD_17 = case (xa_be_a64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                                                true -> xa_be_a64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                                                false -> 16
                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                            _Th1_32 = St,
                                                                                                                                                                                                                                                            _Th2_32 = xa_be_a64_emit(['mrs-cntvct', RD_17], _Th1_32),
                                                                                                                                                                                                                                                            xa_be_a64_store_gpr(D0Xloc, RD_17, _Th2_32);
                                                                                                                                                                                                                                                            false -> case (Opstr =:= "l.cpu.has") of
                                                                                                                                                                                                                                                                true -> A0 = case (is_list(Args) andalso Args =/= []) of
                                                                                                                                                                                                                                                                    true -> al_car(Args);
                                                                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                Raw = case ((not (A0 =:= nil orelse A0 =:= [])) andalso is_list(xa_air_v_op_arg1(A0))) of
                                                                                                                                                                                                                                                                    true -> string:lowercase(xa_air_v_op_arg1(A0));
                                                                                                                                                                                                                                                                    false -> ""
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                V = case ((Raw =:= "asimd") orelse (Raw =:= "neon") orelse (Raw =:= "fp")) of
                                                                                                                                                                                                                                                                    true -> 1;
                                                                                                                                                                                                                                                                    false -> 0
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                xa_be_a64_store_const_xloc(D0Xloc, ['imm-i', V], nil, nil, St);
                                                                                                                                                                                                                                                                false -> case (Opstr =:= "l.sys") of
                                                                                                                                                                                                                                                                    true -> SysRegs = ["x8", "x0", "x1", "x2", "x3", "x4", "x5"],
                                                                                                                                                                                                                                                                    A0_1 = al_car(Args),
                                                                                                                                                                                                                                                                    SysArgs = case (xa_air_v_op_tag(A0_1) =:= 'imm-sym') of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            Sname_2 = string:lowercase(xa_air_v_op_arg1(A0_1)),
                                                                                                                                                                                                                                                                            Snum = xa_be_a64_sys_num(Sname_2),
                                                                                                                                                                                                                                                                            case (Snum =:= nil orelse Snum =:= []) of
                                                                                                                                                                                                                                                                                true -> error(("Unknown Linux AArch64 syscall name in l.sys: " ++ Sname_2));
                                                                                                                                                                                                                                                                                false -> [['imm-i', Snum] | al_cdr(Args)]
                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                        false -> Args
                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                    Sp = xa_be_a64_mv_reg_pairs_typed(SysArgs, SysRegs, nil, LocMap, Vmap, nil, nil),
                                                                                                                                                                                                                                                                    Movs = case al_null(al_car(Sp)) of
                                                                                                                                                                                                                                                                        true -> nil;
                                                                                                                                                                                                                                                                        false -> xa_air_ra_resolve_parcopy(al_car(Sp), "x16")
                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                    _Th1_33 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                                                                                                                                                                                                                                                                        true -> error(("A64 syscall parcopy error: " ++ al_nth(1, Movs)));
                                                                                                                                                                                                                                                                        false -> xa_be_a64_emit_parcopy_movs(Movs, Fr, St)
                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                    _Th2_33 = xa_be_a64_load_imm_typed_args(al_cdr(Sp), LocMap, Vmap, Fr, DataMap, _Th1_33),
                                                                                                                                                                                                                                                                    _Th3_25 = xa_be_a64_emit([svc, 0], _Th2_33),
                                                                                                                                                                                                                                                                    xa_be_a64_store_gpr(D0Xloc, 0, _Th3_25);
                                                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.fence") of
                                                                                                                                                                                                                                                                        true -> Ord = begin
                                                                                                                                                                                                                                                                            H = xa_air_v_get_attr(xa_air_inst_attrs(Ins), "ord"),
                                                                                                                                                                                                                                                                            case (H =:= nil orelse H =:= []) of
                                                                                                                                                                                                                                                                                true -> "sc";
                                                                                                                                                                                                                                                                                false -> al_str(al_cdr(H))
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                        case ((Ord =:= "sc") orelse (Ord =:= "acqrel")) of
                                                                                                                                                                                                                                                                            true -> xa_be_a64_emit(['dmb-ish'], St);
                                                                                                                                                                                                                                                                            false -> St
                                                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.spin-hint") of
                                                                                                                                                                                                                                                                            true -> xa_be_a64_emit([yield], St);
                                                                                                                                                                                                                                                                            false -> case ((Opstr =:= "l.xchg") orelse (Opstr =:= "l.xadd") orelse (Opstr =:= "l.cas")) of
                                                                                                                                                                                                                                                                                true -> HasTy_6 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                                                                                                Mty_2 = case al_truthy(HasTy_6) of
                                                                                                                                                                                                                                                                                    true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                                                                                                                                                                                                                                                                                    false -> al_str(D0Ty)
                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                Rem_2 = case al_truthy(HasTy_6) of
                                                                                                                                                                                                                                                                                    true -> al_cdr(Args);
                                                                                                                                                                                                                                                                                    false -> Args
                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                Kind_1 = case (Opstr =:= "l.cas") of
                                                                                                                                                                                                                                                                                    true -> "cas";
                                                                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.xadd") of
                                                                                                                                                                                                                                                                                        true -> "xadd";
                                                                                                                                                                                                                                                                                        false -> "xchg"
                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                xa_be_a64_emit_atomic(Kind_1, Mty_2, Dsts, Rem_2, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                false -> case (Opstr =:= "h.arena.enter") of
                                                                                                                                                                                                                                                                                    true -> xa_be_a64_emit([bl, "rt_arena_enter"], St);
                                                                                                                                                                                                                                                                                    false -> case (Opstr =:= "h.arena.exit") of
                                                                                                                                                                                                                                                                                        true -> xa_be_a64_emit_arena_exit(Dsts, Args, Ipos, RaRes, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                        false -> case (Opstr =:= "h.catch.enter") of
                                                                                                                                                                                                                                                                                            true -> xa_be_a64_emit_catch_enter(Args, BlkLblMap, Bmap, St);
                                                                                                                                                                                                                                                                                            false -> case (Opstr =:= "h.catch.exit") of
                                                                                                                                                                                                                                                                                                true -> _Th1_34 = St,
                                                                                                                                                                                                                                                                                                _Th2_34 = xa_be_a64_emit(['ldr-x', 16, 28, 208], _Th1_34),
                                                                                                                                                                                                                                                                                                _Th3_26 = xa_be_a64_emit(['ldr-x', 16, 16, 0], _Th2_34),
                                                                                                                                                                                                                                                                                                xa_be_a64_emit(['str-x', 16, 28, 208], _Th3_26);
                                                                                                                                                                                                                                                                                                false -> case ((Opstr =:= "call") orelse (Opstr =:= "call.u")) of
                                                                                                                                                                                                                                                                                                    true -> Cname = xa_air_v_callee_name(Args),
                                                                                                                                                                                                                                                                                                    Flbl = xa_be_a64_fn_lbl(Cname, FnLblMap),
                                                                                                                                                                                                                                                                                                    St0 = case (xa_list_len(Dsts) > 1) of
                                                                                                                                                                                                                                                                                                        true -> xa_be_a64_emit(['str-x', 31, 28, 224], St);
                                                                                                                                                                                                                                                                                                        false -> St
                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                    St1_4 = begin
                                                                                                                                                                                                                                                                                                        _Th1_35 = St0,
                                                                                                                                                                                                                                                                                                        _Th2_35 = xa_be_a64_emit_fixed_args_setup(al_cdr(Args), nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_35),
                                                                                                                                                                                                                                                                                                        xa_be_a64_emit([bl, Flbl], _Th2_35)
                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                    xa_be_a64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St1_4);
                                                                                                                                                                                                                                                                                                    false -> case ((Opstr =:= "call.clo") orelse (Opstr =:= "h.mv.call")) of
                                                                                                                                                                                                                                                                                                        true -> xa_be_a64_emit_call_clo(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
                                                                                                                                                                                                                                                                                                        false -> case (Opstr =:= "call.rt") of
                                                                                                                                                                                                                                                                                                            true -> xa_be_a64_emit_call_rt(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
                                                                                                                                                                                                                                                                                                            false -> case (Opstr =:= "v.load") of
                                                                                                                                                                                                                                                                                                                true -> HasTy_7 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                                                                                                                                Rem_3 = case al_truthy(HasTy_7) of
                                                                                                                                                                                                                                                                                                                    true -> al_cdr(Args);
                                                                                                                                                                                                                                                                                                                    false -> Args
                                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                                xa_be_a64_emit_v_load(D0Xloc, D0Ty, Rem_3, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                false -> case (Opstr =:= "v.store") of
                                                                                                                                                                                                                                                                                                                    true -> HasTy_8 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                                                                                                                                    Rem_4 = case al_truthy(HasTy_8) of
                                                                                                                                                                                                                                                                                                                        true -> al_cdr(Args);
                                                                                                                                                                                                                                                                                                                        false -> Args
                                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                                    Vty = case al_truthy(HasTy_8) of
                                                                                                                                                                                                                                                                                                                        true -> xa_air_v_op_arg1(al_car(Args));
                                                                                                                                                                                                                                                                                                                        false -> xa_air_v_op_type(al_nth(2, Rem_4), Valtbl)
                                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                                    xa_be_a64_emit_v_store(Vty, Rem_4, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                    false -> case ((Opstr =:= "v.add") orelse (Opstr =:= "v.mul") orelse (Opstr =:= "v.cmpeq")) of
                                                                                                                                                                                                                                                                                                                        true -> OpA_1 = al_nth(0, Args),
                                                                                                                                                                                                                                                                                                                        OpB_1 = al_nth(1, Args),
                                                                                                                                                                                                                                                                                                                        Vty_1 = xa_air_v_op_type(OpA_1, Valtbl),
                                                                                                                                                                                                                                                                                                                        xa_be_a64_emit_v_lane_op(Opstr, D0Xloc, Vty_1, OpA_1, OpB_1, nil, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                        false -> case (Opstr =:= "v.fma") of
                                                                                                                                                                                                                                                                                                                            true -> OpA_2 = al_nth(0, Args),
                                                                                                                                                                                                                                                                                                                            OpB_2 = al_nth(1, Args),
                                                                                                                                                                                                                                                                                                                            OpC_1 = al_nth(2, Args),
                                                                                                                                                                                                                                                                                                                            Vty_2 = xa_air_v_op_type(OpA_2, Valtbl),
                                                                                                                                                                                                                                                                                                                            xa_be_a64_emit_v_lane_op(Opstr, D0Xloc, Vty_2, OpA_2, OpB_2, OpC_1, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                            false -> case (Opstr =:= "v.movemask") of
                                                                                                                                                                                                                                                                                                                                true -> HasTy_9 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                                                                                                                                                SrcOp_4 = case al_truthy(HasTy_9) of
                                                                                                                                                                                                                                                                                                                                    true -> al_nth(1, Args);
                                                                                                                                                                                                                                                                                                                                    false -> al_car(Args)
                                                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                                                xa_be_a64_emit_v_movemask(D0Xloc, SrcOp_4, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                                false -> case (Opstr =:= "v.broadcast") of
                                                                                                                                                                                                                                                                                                                                    true -> HasTy_10 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                                                                                                                                                    SrcOp_5 = case al_truthy(HasTy_10) of
                                                                                                                                                                                                                                                                                                                                        true -> al_nth(1, Args);
                                                                                                                                                                                                                                                                                                                                        false -> al_car(Args)
                                                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                                                    xa_be_a64_emit_v_broadcast(D0Xloc, D0Ty, SrcOp_5, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                                    false -> case (Opstr =:= "v.reduce") of
                                                                                                                                                                                                                                                                                                                                        true -> xa_be_a64_emit_v_reduce(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                                        false -> error(("Unsupported AIR-L instruction in xa_be_a64: " ++ Opstr))
                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Collect `(dst-param-loc . src-arg-loc)` parallel-copy pairs for variable arguments on a CFG edge.
xa_be_a64_bref_var_pairs(Bparams, ArgOps, Vmap, LocMap, VrepM, Acc) ->
    case ((Bparams =:= nil orelse Bparams =:= []) orelse (ArgOps =:= nil orelse ArgOps =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Bparams),
            Aop = al_car(ArgOps),
            case (not (xa_air_v_op_tag(Aop) =:= var)) of
                true -> xa_be_a64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, Acc);
                false ->
                    Dvid = xa_sb_get_val(xa_air_v_param_name(P), Vmap),
                    Svid = xa_sb_get_val(xa_air_v_op_arg1(Aop), Vmap),
                    case ((Dvid =:= nil orelse Dvid =:= []) orelse (Svid =:= nil orelse Svid =:= [])) of
                        true -> xa_be_a64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, Acc);
                        false ->
                            Dl = xa_sb_get_val(Dvid, LocMap),
                            Sl = xa_sb_get_val(Svid, LocMap),
                            case ((Dl =:= nil orelse Dl =:= []) orelse (Sl =:= nil orelse Sl =:= [])) of
                                true -> xa_be_a64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, Acc);
                                false -> xa_be_a64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, [[xa_air_ra_parcopy_tag_loc(Dvid, Dl, VrepM) | xa_air_ra_parcopy_tag_loc(Svid, Sl, VrepM)] | Acc])
                            end
                    end
            end
    end.

%% Resolve variable SSA block-argument transfers on a CFG edge into cycle-free moves using `x16` as cycle temp.
xa_be_a64_bref_edge_movs(Bref, AirFn, Ctx) ->
    Bname = xa_air_v_op_arg1(Bref),
    Bargs = xa_air_v_op_arg2(Bref),
    case (Bargs =:= nil orelse Bargs =:= []) of
        true -> nil;
        false ->
            DstBid = xa_sb_get_val(Bname, al_nth(7, Ctx)),
            Dblk = xa_air_v_blk_at(xa_air_fn_blocks(AirFn), DstBid),
            LocMap = al_nth(2, Ctx),
            Vmap = al_nth(3, Ctx),
            VrepM = xa_be_a64_fr_vrep_m(al_nth(4, Ctx)),
            Pairs = xa_be_a64_bref_var_pairs(xa_air_blk_params(Dblk), Bargs, Vmap, LocMap, VrepM, nil),
            case (Pairs =:= nil orelse Pairs =:= []) of
                true -> nil;
                false ->
                    Movs = xa_air_ra_resolve_parcopy(Pairs, "x16"),
                    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                        true -> error(("A64 edge parcopy error: " ++ al_nth(1, Movs)));
                        false -> Movs
                    end
            end
    end.

%% Materialize constant block arguments into target block-parameter locations on an outgoing edge.
xa_be_a64_const_edge_args(Bparams, ArgOps, LocMap, Vmap, Fr, DataMap, St) ->
    case ((Bparams =:= nil orelse Bparams =:= []) orelse (ArgOps =:= nil orelse ArgOps =:= [])) of
        true -> St;
        false ->
            P = al_car(Bparams),
            Op = al_car(ArgOps),
            xa_be_a64_const_edge_args(al_cdr(Bparams), al_cdr(ArgOps), LocMap, Vmap, Fr, DataMap, case (xa_air_v_op_tag(Op) =:= var) of
    true -> St;
    false ->
        DXloc = xa_be_a64_vreg_loc(xa_air_v_param_name(P), LocMap, Vmap, Fr),
        BoxP = (al_str(xa_air_v_param_type(P)) =:= "val"),
        xa_be_a64_move_op_to_xloc(DXloc, Op, LocMap, Vmap, Fr, BoxP, DataMap, St)
end)
    end.

%% Return true if a block reference carries any non-variable (constant) edge argument.
xa_be_a64_edge_has_const_p(ArgOps) ->
    case (ArgOps =:= nil orelse ArgOps =:= []) of
        true -> nil;
        false -> case (not (xa_air_v_op_tag(al_car(ArgOps)) =:= var)) of
            true -> true;
            false -> xa_be_a64_edge_has_const_p(al_cdr(ArgOps))
        end
    end.

%% Emit pre-resolved variable parcopies followed by constant edge argument materializations.
xa_be_a64_emit_edge_copies_movs(Movs, Bref, AirFn, Ctx, St) ->
    Fr = al_nth(4, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    DataMap = al_nth(1, Ctx),
    Bmap = al_nth(7, Ctx),
    Bname = xa_air_v_op_arg1(Bref),
    DstBid = xa_sb_get_val(Bname, Bmap),
    Bparams = xa_air_blk_params(xa_air_v_blk_at(xa_air_fn_blocks(AirFn), DstBid)),
    _Th1 = St,
    _Th2 = xa_be_a64_emit_parcopy_movs(Movs, Fr, _Th1),
    xa_be_a64_const_edge_args(Bparams, xa_air_v_op_arg2(Bref), LocMap, Vmap, Fr, DataMap, _Th2).

%% Resolve and emit all SSA block-argument transfers for one outgoing CFG edge.
xa_be_a64_emit_edge_copies(SrcBid, Bref, AirFn, Ctx, St) ->
    xa_be_a64_emit_edge_copies_movs(xa_be_a64_bref_edge_movs(Bref, AirFn, Ctx), Bref, AirFn, Ctx, St).

%% Emit edge copies for a block reference and branch to it unless it falls through to `next-bid`.
xa_be_a64_emit_jump_to_bref(SrcBid, Bref, NextBid, AirFn, Ctx, St) ->
    Bmap = al_nth(7, Ctx),
    BlkLblMap = al_nth(6, Ctx),
    DstBid = xa_sb_get_val(xa_air_v_op_arg1(Bref), Bmap),
    DstLbl = xa_sb_get_val(DstBid, BlkLblMap),
    St1 = xa_be_a64_emit_edge_copies(SrcBid, Bref, AirFn, Ctx, St),
    case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (DstBid =:= NextBid)) of
        true -> St1;
        false -> xa_be_a64_emit([b, DstLbl], St1)
    end.

%% Materialize typed immediate operands (GPR with optional boxing, or f32/f64 FPR) into target registers.
xa_be_a64_load_imm_typed_args(Items, LocMap, Vmap, Fr, DataMap, St) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> St;
        false ->
            It = al_car(Items),
            Rname = al_nth(0, It),
            Op = al_nth(1, It),
            BoxP = al_nth(2, It),
            Rk = al_nth(3, It),
            Gid = xa_be_a64_gpr_id(Rname),
            case (Gid >= 0) of
                true -> xa_be_a64_load_imm_typed_args(al_cdr(Items), LocMap, Vmap, Fr, DataMap, xa_be_a64_load_op_gpr(Op, Gid, LocMap, Vmap, Fr, BoxP, DataMap, St));
                false ->
                    Fid = xa_be_a64_fpr_id(Rname),
                    xa_be_a64_load_imm_typed_args(al_cdr(Items), LocMap, Vmap, Fr, DataMap, xa_be_a64_load_op_fpr_typed(Op, al_str(Rk), Fid, LocMap, Vmap, Fr, DataMap, St))
            end
    end.

%% Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
xa_be_a64_partition_ret_args(Args, Rets, Valtbl, Gacc, Facc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [lists:reverse(Gacc) | lists:reverse(Facc)];
        false ->
            Op = al_car(Args),
            Rty = case (is_list(Rets) andalso Rets =/= []) of
                true -> al_car(Rets);
                false -> xa_air_v_op_type(Op, Valtbl)
            end,
            Nrets = case (is_list(Rets) andalso Rets =/= []) of
                true -> al_cdr(Rets);
                false -> nil
            end,
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Rty =:= nil orelse Rty =:= []) of
    true -> "val";
    false -> Rty
end)),
            case ((Rk =:= fp) orelse (Rk =:= simd)) of
                true -> xa_be_a64_partition_ret_args(al_cdr(Args), Nrets, Valtbl, Gacc, [[Op | Rty] | Facc]);
                false -> xa_be_a64_partition_ret_args(al_cdr(Args), Nrets, Valtbl, [[Op | Rty] | Gacc], Facc)
            end
    end.

%% Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
xa_be_a64_typed_reg_pairs(Items, Regs, RkSimdP, Vmap, LocMap, RegAcc, ImmAcc) ->
    case ((Items =:= nil orelse Items =:= []) orelse (Regs =:= nil orelse Regs =:= [])) of
        true -> [lists:reverse(RegAcc) | lists:reverse(ImmAcc)];
        false ->
            It = al_car(Items),
            Op = al_car(It),
            Ty = al_cdr(It),
            BoxP = (al_str(Ty) =:= "val"),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Ty =:= nil orelse Ty =:= []) of
    true -> "val";
    false -> Ty
end)),
            ItemSimdP = case al_truthy(RkSimdP) of true -> (Rk =:= simd); false -> nil end,
            Rname = al_car(Regs),
            case (xa_air_v_op_tag(Op) =:= var) of
                true ->
                    Loc0 = al_cdr(xa_sb_get(al_cdr(xa_sb_get(xa_air_v_op_arg1(Op), Vmap)), LocMap)),
                    Loc = case (al_truthy(ItemSimdP) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                        true -> ['simd-slot', al_nth(1, Loc0)];
                        false -> Loc0
                    end,
                    xa_be_a64_typed_reg_pairs(al_cdr(Items), al_cdr(Regs), RkSimdP, Vmap, LocMap, [[Rname | Loc] | RegAcc], ImmAcc);
                false -> xa_be_a64_typed_reg_pairs(al_cdr(Items), al_cdr(Regs), RkSimdP, Vmap, LocMap, RegAcc, [[Rname, Op, BoxP, Ty] | ImmAcc])
            end
    end.

%% Store multi-value GPR return values at indices 8..11 into thread-context mv-roots (`[x28 + 232..256]`).
xa_be_a64_store_mv_extra_typed(Items, Idx, LocMap, Vmap, Fr, DataMap, St) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> St;
        false -> case (Idx < 8) of
            true -> xa_be_a64_store_mv_extra_typed(al_cdr(Items), al_wrap((Idx + 1)), LocMap, Vmap, Fr, DataMap, St);
            false -> case (not al_truthy(xa_be_a64_mv_off_ok_p(Idx))) of
                true -> error(("A64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
                false -> It = al_car(Items),
                Op = al_car(It),
                BoxP = (al_str(al_cdr(It)) =:= "val"),
                TcOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 8)))))),
                xa_be_a64_store_mv_extra_typed(al_cdr(Items), al_wrap((Idx + 1)), LocMap, Vmap, Fr, DataMap, begin
    _Th1 = St,
    _Th2 = xa_be_a64_load_op_gpr(Op, 16, LocMap, Vmap, Fr, BoxP, DataMap, _Th1),
    xa_be_a64_emit_store_off(x, 16, 28, TcOff, 17, _Th2)
end)
            end
        end
    end.

%% Lower `ret`: populate `d0..d7` and `x0..x7` (setting `[x28+216]`/`[x28+224]` for MV returns
%% or clearing `[x28+224]` with XZR for single returns), run profiler exit + epilogue, and emit `ret`.
xa_be_a64_emit_ret(Args, AirFn, Ctx, St) ->
    Fr = al_nth(4, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    DataMap = al_nth(1, Ctx),
    Valtbl = xa_air_fn_valtbl(AirFn),
    Part = xa_be_a64_partition_ret_args(Args, xa_air_fn_rets(AirFn), Valtbl, nil, nil),
    GprItems = al_car(Part),
    FpItems = al_cdr(Part),
    _FpChk = case al_truthy(xa_be_a64_fp_ret_count_ok_p(xa_list_len(FpItems))) of
        true -> nil;
        false -> error(("A64 ret FP overflow: max 8 FP/SIMD return regs, got " ++ al_str(xa_list_len(FpItems))))
    end,
    Tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"],
    FpSp = case (FpItems =:= nil orelse FpItems =:= []) of
        true -> [nil];
        false -> xa_be_a64_typed_reg_pairs(FpItems, Tfp, true, Vmap, LocMap, nil, nil)
    end,
    FpMovs = case al_null(al_car(FpSp)) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(al_car(FpSp), "x16")
    end,
    StFp = case ((is_list(FpMovs) andalso FpMovs =/= []) andalso (al_car(FpMovs) =:= err)) of
        true -> error(("A64 ret FP parcopy error: " ++ al_nth(1, FpMovs)));
        false ->
            _Th1 = St,
            _Th2 = xa_be_a64_emit_parcopy_movs(FpMovs, Fr, _Th1),
            xa_be_a64_load_imm_typed_args(al_cdr(FpSp), LocMap, Vmap, Fr, DataMap, _Th2)
    end,
    Ng = xa_list_len(GprItems),
    case (Ng =:= 0) of
        true -> _Th1_1 = StFp,
        _Th2_1 = xa_be_a64_emit([movz, 0, 7, 0], _Th1_1),
        _Th3 = xa_be_a64_emit(['str-x', 31, 28, 224], _Th2_1),
        _Th4 = xa_be_a64_emit_prof_exit(Fr, _Th3),
        _Th5 = xa_be_a64_emit_epilogue(Fr, _Th4),
        xa_be_a64_emit([ret], _Th5);
        false -> case (Ng =:= 1) of
            true -> It0 = al_car(GprItems),
            A0 = al_car(It0),
            Box0 = (al_str(al_cdr(It0)) =:= "val"),
            _Th1_2 = StFp,
            _Th2_2 = xa_be_a64_load_op_gpr(A0, 0, LocMap, Vmap, Fr, Box0, DataMap, _Th1_2),
            _Th3_1 = xa_be_a64_emit(['str-x', 31, 28, 224], _Th2_2),
            _Th4_1 = xa_be_a64_emit_prof_exit(Fr, _Th3_1),
            _Th5_1 = xa_be_a64_emit_epilogue(Fr, _Th4_1),
            xa_be_a64_emit([ret], _Th5_1);
            false -> St1 = xa_be_a64_store_mv_extra_typed(GprItems, 0, LocMap, Vmap, Fr, DataMap, StFp),
            Tret = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"],
            MvPairs = xa_be_a64_typed_reg_pairs(GprItems, Tret, nil, Vmap, LocMap, nil, nil),
            RegPairs = al_car(MvPairs),
            ImmItems = al_cdr(MvPairs),
            Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
                true -> nil;
                false -> xa_air_ra_resolve_parcopy(RegPairs, "x16")
            end,
            St2 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                true -> error(("A64 ret MV parcopy error: " ++ al_nth(1, Movs)));
                false -> xa_be_a64_emit_parcopy_movs(Movs, Fr, St1)
            end,
            St3 = xa_be_a64_load_imm_typed_args(ImmItems, LocMap, Vmap, Fr, DataMap, St2),
            FramelessP = xa_be_a64_fr_frameless_p(Fr),
            St4 = begin
                _Th1_3 = St3,
                _Th2_3 = xa_be_a64_emit_imm64(16, Ng, _Th1_3),
                _Th3_2 = xa_be_a64_emit(['str-x', 16, 28, 216], _Th2_3),
                _Th4_2 = xa_be_a64_emit(case al_truthy(FramelessP) of
    true -> ['mov-rr', 16, 29];
    false -> ['ldr-x', 16, 29, 0]
end, _Th3_2),
                xa_be_a64_emit(['str-x', 16, 28, 224], _Th4_2)
            end,
            _Th1_4 = St4,
            _Th2_4 = xa_be_a64_emit_prof_exit(Fr, _Th1_4),
            _Th3_3 = xa_be_a64_emit_epilogue(Fr, _Th2_4),
            xa_be_a64_emit([ret], _Th3_3)
        end
    end.

%% Store extra multi-value `h.catch-ret` operands (indices 8..11) into `[x28 + 232..256]`.
xa_be_a64_store_mv_extra(Args, Idx, BoxP, LocMap, Vmap, Fr, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false -> case (Idx < 8) of
            true -> xa_be_a64_store_mv_extra(al_cdr(Args), al_wrap((Idx + 1)), BoxP, LocMap, Vmap, Fr, DataMap, St);
            false -> case (not al_truthy(xa_be_a64_mv_off_ok_p(Idx))) of
                true -> error(("A64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
                false -> TcOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 8)))))),
                xa_be_a64_store_mv_extra(al_cdr(Args), al_wrap((Idx + 1)), BoxP, LocMap, Vmap, Fr, DataMap, begin
    _Th1 = St,
    _Th2 = xa_be_a64_load_op_gpr(al_car(Args), 16, LocMap, Vmap, Fr, BoxP, DataMap, _Th1),
    xa_be_a64_emit_store_off(x, 16, 28, TcOff, 17, _Th2)
end)
            end
        end
    end.

%% Split operands for MV `h.catch-ret` or `l.sys` into fixed-register parcopy pairs and immediate items.
xa_be_a64_mv_reg_pairs_typed(Args, Regs, BoxP, LocMap, Vmap, RegAcc, ImmAcc) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Regs =:= nil orelse Regs =:= [])) of
        true -> [lists:reverse(RegAcc) | lists:reverse(ImmAcc)];
        false ->
            Op = al_car(Args),
            Rname = al_car(Regs),
            case (xa_air_v_op_tag(Op) =:= var) of
                true ->
                    Loc = xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(Op), Vmap), LocMap),
                    xa_be_a64_mv_reg_pairs_typed(al_cdr(Args), al_cdr(Regs), BoxP, LocMap, Vmap, [[Rname | Loc] | RegAcc], ImmAcc);
                false -> xa_be_a64_mv_reg_pairs_typed(al_cdr(Args), al_cdr(Regs), BoxP, LocMap, Vmap, RegAcc, [[Rname, Op, BoxP, "val"] | ImmAcc])
            end
    end.

%% Forward an active multi-value return across a frame-retaining tailcall by updating `[x28+224]`
%% from `x29` to caller's saved `fp` (`[x29]`) before running epilogue and `ret`.
xa_be_a64_emit_mv_fwd_epilogue(Fr, St) ->
    LskipR = xa_be_a64_new_lbl(".Lmvfw_", St),
    Lskip = al_car(LskipR),
    _Th1 = al_cdr(LskipR),
    _Th2 = xa_be_a64_emit(['ldr-x', 16, 28, 224], _Th1),
    _Th3 = xa_be_a64_emit(['cmp-r', 16, 29], _Th2),
    _Th4 = xa_be_a64_emit([bcond, "ne", Lskip], _Th3),
    _Th5 = xa_be_a64_emit(['ldr-x', 16, 29, 0], _Th4),
    _Th6 = xa_be_a64_emit(['str-x', 16, 28, 224], _Th5),
    _Th7 = xa_be_a64_emit([lbl, Lskip], _Th6),
    _Th8 = xa_be_a64_emit_prof_exit(Fr, _Th7),
    _Th9 = xa_be_a64_emit_epilogue(Fr, _Th8),
    xa_be_a64_emit([ret], _Th9).

%% Lower `tailcall.clo`: inline tag-4/arity check + true tail `br x16` for matching closures,
%% falling back to GC-staged `rt_call_clo` + MV-forwarding epilogue for variadic or mismatched calls.
xa_be_a64_emit_tailcall_clo(Args, AirFn, Ctx, St) ->
    OpClo = al_car(Args),
    Cargs = al_cdr(Args),
    Argc = xa_list_len(Cargs),
    Fr = al_nth(4, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    DataMap = al_nth(1, Ctx),
    Valtbl = xa_air_fn_valtbl(AirFn),
    LslowR = xa_be_a64_new_lbl(".Ltcslw_", St),
    Lslow = al_car(LslowR),
    St1 = begin
        _Th1 = al_cdr(LslowR),
        _Th2 = xa_be_a64_load_op_gpr(OpClo, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1),
        _Th3 = xa_be_a64_emit(['and-bm', 17, 16, 0, 2], _Th2),
        _Th4 = xa_be_a64_emit(['cmp-i', 17, 4], _Th3),
        _Th5 = xa_be_a64_emit([bcond, "ne", Lslow], _Th4),
        _Th6 = xa_be_a64_emit(['ldur-x', 17, 16, 12], _Th5),
        _Th7 = xa_be_a64_emit_imm64(16, Argc, _Th6),
        _Th8 = xa_be_a64_emit(['cmp-r', 17, 16], _Th7),
        xa_be_a64_emit([bcond, "ne", Lslow], _Th8)
    end,
    CloPair = case (xa_air_v_op_tag(OpClo) =:= var) of
        true -> [["x9" | xa_sb_get_val(xa_sb_get_val(xa_air_v_op_arg1(OpClo), Vmap), LocMap)]];
        false -> nil
    end,
    St2 = xa_be_a64_emit_fixed_args_setup(Cargs, CloPair, Valtbl, LocMap, Vmap, Fr, DataMap, St1),
    St3 = case (xa_air_v_op_tag(OpClo) =:= var) of
        true -> St2;
        false -> xa_be_a64_load_op_gpr(OpClo, 9, LocMap, Vmap, Fr, nil, DataMap, St2)
    end,
    St4 = begin
        _Th1_1 = St3,
        _Th2_1 = xa_be_a64_emit_prof_exit(Fr, _Th1_1),
        _Th3_1 = xa_be_a64_emit_epilogue(Fr, _Th2_1),
        _Th4_1 = xa_be_a64_emit(['ldur-x', 16, 9, 4], _Th3_1),
        xa_be_a64_emit([br, 16], _Th4_1)
    end,
    St5 = begin
        _Th1_2 = St4,
        _Th2_2 = xa_be_a64_emit([lbl, Lslow], _Th1_2),
        _Th3_2 = xa_be_a64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, _Th2_2),
        _Th4_2 = xa_be_a64_load_op_gpr(OpClo, 0, LocMap, Vmap, Fr, nil, DataMap, _Th3_2),
        _Th5_1 = xa_be_a64_emit_imm64(1, Argc, _Th4_2),
        _Th6_1 = xa_be_a64_emit_argv_ptr(2, Argc, Fr, _Th5_1),
        _Th7_1 = xa_be_a64_emit(['str-x', 31, 28, 224], _Th6_1),
        _Th8_1 = xa_be_a64_emit([bl, "rt_call_clo"], _Th7_1),
        xa_be_a64_scrub_stage_slots(Argc, Fr, _Th8_1)
    end,
    xa_be_a64_emit_mv_fwd_epilogue(Fr, St5).

%% Lower a sparse `switch` terminator as a linear chain of `cmp` + `b.eq` arm checks.
xa_be_a64_emit_switch_arms(SrcBid, OpScrut, ScrutValP, Arms, DefBref, NextBid, AirFn, Ctx, St) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> xa_be_a64_emit_jump_to_bref(SrcBid, DefBref, NextBid, AirFn, Ctx, St);
        false ->
            Arm = al_car(Arms),
            Key = xa_air_v_op_arg1(Arm),
            Bref = xa_air_v_op_arg2(Arm),
            Bname = xa_air_v_op_arg1(Bref),
            DstBid = xa_sb_get_val(Bname, al_nth(7, Ctx)),
            DstLbl = xa_sb_get_val(DstBid, al_nth(6, Ctx)),
            Fr = al_nth(4, Ctx),
            LocMap = al_nth(2, Ctx),
            Vmap = al_nth(3, Ctx),
            DataMap = al_nth(1, Ctx),
            KeyOp = case is_list(Key) of
                true -> ['imm-sym', Key];
                false -> ['imm-i', Key]
            end,
            Sg = case (xa_air_v_op_tag(OpScrut) =:= var) of
                true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpScrut), LocMap, Vmap, Fr));
                false -> -1
            end,
            Movs = xa_be_a64_bref_edge_movs(Bref, AirFn, Ctx),
            HasEc = case xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(Bref)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (is_list(Movs) andalso Movs =/= []) end,
            StCmp = case ((Sg >= 0) andalso is_number(Key) andalso al_truthy(begin
    Kval = case al_truthy(ScrutValP) of
        true ->
            case al_truthy(xa_be_a64_fixnum_fits(Key)) of
                true -> (Key * 8);
                false -> nil
            end;
        false -> Key
    end,
    ((not (Kval =:= nil orelse Kval =:= [])) andalso (Kval >= 0) andalso (Kval =< 4095))
end)) of
                true -> xa_be_a64_emit(['cmp-i', Sg, case al_truthy(ScrutValP) of
    true -> (Key * 8);
    false -> Key
end], St);
                false -> case (Sg >= 0) of
                    true -> _Th1 = St,
                    _Th2 = xa_be_a64_load_const_reg(KeyOp, 16, ScrutValP, DataMap, _Th1),
                    xa_be_a64_emit(['cmp-r', Sg, 16], _Th2);
                    false -> T0 = xa_be_a64_pick_gpr_temp(nil),
                    Tmp0 = xa_be_a64_fr_tmp0(Fr),
                    _Th1_1 = St,
                    _Th2_1 = xa_be_a64_emit_store_off(x, T0, 29, Tmp0, 17, _Th1_1),
                    _Th3 = xa_be_a64_load_op_gpr(OpScrut, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_1),
                    _Th4 = xa_be_a64_load_const_reg(KeyOp, 16, ScrutValP, DataMap, _Th3),
                    _Th5 = xa_be_a64_emit(['cmp-r', T0, 16], _Th4),
                    xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th5)
                end
            end,
            case (not al_truthy(HasEc)) of
                true -> xa_be_a64_emit_switch_arms(SrcBid, OpScrut, ScrutValP, al_cdr(Arms), DefBref, NextBid, AirFn, Ctx, xa_be_a64_emit([bcond, "eq", DstLbl], StCmp));
                false ->
                    LnxtR = xa_be_a64_new_lbl(".Lswn_", StCmp),
                    Lnxt = al_car(LnxtR),
                    St2 = begin
                        _Th1_2 = al_cdr(LnxtR),
                        _Th2_2 = xa_be_a64_emit([bcond, "ne", Lnxt], _Th1_2),
                        _Th3_1 = xa_be_a64_emit_edge_copies_movs(Movs, Bref, AirFn, Ctx, _Th2_2),
                        _Th4_1 = xa_be_a64_emit([b, DstLbl], _Th3_1),
                        xa_be_a64_emit([lbl, Lnxt], _Th4_1)
                    end,
                    xa_be_a64_emit_switch_arms(SrcBid, OpScrut, ScrutValP, al_cdr(Arms), DefBref, NextBid, AirFn, Ctx, St2)
            end
    end.

%% Assign unique trampoline labels for each distinct jump-table switch key (preserving first arm on duplicates).
xa_be_a64_jtbl_prep_arms(SrcBid, Arms, Kmap, Tramps, Ctx, St) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> [Kmap, lists:reverse(Tramps), St];
        false ->
            Arm = al_car(Arms),
            Key = xa_air_v_op_arg1(Arm),
            Bref = xa_air_v_op_arg2(Arm),
            case al_truthy(xa_sb_has_p(Key, Kmap)) of
                true -> xa_be_a64_jtbl_prep_arms(SrcBid, al_cdr(Arms), Kmap, Tramps, Ctx, St);
                false ->
                    Bname = xa_air_v_op_arg1(Bref),
                    DstBid = xa_sb_get_val(Bname, al_nth(7, Ctx)),
                    DstLbl = xa_sb_get_val(DstBid, al_nth(6, Ctx)),
                    Lp = xa_be_a64_new_data_lbl("xjta_", St),
                    Tlbl = al_car(Lp),
                    xa_be_a64_jtbl_prep_arms(SrcBid, al_cdr(Arms), xa_sb_put(Key, Tlbl, Kmap), [[Tlbl, Bref, DstLbl] | Tramps], Ctx, al_cdr(Lp))
            end
    end.

%% Emit contiguous 8-byte label address entries in `.data` for a dense switch jump table.
xa_be_a64_emit_jtbl_data(Cur, Lim, Kmap, DefTarget, Cm) ->
    case (Cur >= Lim) of
        true -> Cm;
        false ->
            Hit = xa_sb_get_val(Cur, Kmap),
            xa_be_a64_emit_jtbl_data((Cur + 1), Lim, Kmap, DefTarget, xa_cmod_emit_data([47, case (Hit =:= nil orelse Hit =:= []) of
    true -> DefTarget;
    false -> Hit
end], Cm))
    end.

%% Emit per-arm jump-table landing pads that run SSA edge copies before branching to the target block.
xa_be_a64_emit_jtbl_tramps(SrcBid, Tramps, AirFn, Ctx, St) ->
    case (Tramps =:= nil orelse Tramps =:= []) of
        true -> St;
        false ->
            Tr = al_car(Tramps),
            Tlbl = al_nth(0, Tr),
            Bref = al_nth(1, Tr),
            DstLbl = al_nth(2, Tr),
            St1 = begin
                _Th1 = St,
                _Th2 = xa_be_a64_emit([lbl, Tlbl], _Th1),
                _Th3 = xa_be_a64_emit_edge_copies(SrcBid, Bref, AirFn, Ctx, _Th2),
                xa_be_a64_emit([b, DstLbl], _Th3)
            end,
            xa_be_a64_emit_jtbl_tramps(SrcBid, al_cdr(Tramps), AirFn, Ctx, St1)
    end.

%% Lower a dense integer `switch` into an O(1) bounds-checked jump table (`adr-lbl`, `add-r-lsl`, `br x16`),
%% handling fixnum tag checks for `val` scrutinees and restoring temp `t0` on both arm and default paths.
xa_be_a64_emit_switch_jtbl(SrcBid, Info, NextBid, AirFn, Ctx, St) ->
    OpScrut = al_nth(0, Info),
    ScrutValP = al_nth(1, Info),
    Mn = al_nth(2, Info),
    Span = al_nth(3, Info),
    Arms = al_nth(4, Info),
    DefBref = al_nth(5, Info),
    Fr = al_nth(4, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    DataMap = al_nth(1, Ctx),
    DlR = xa_be_a64_new_lbl(".Lswdr_", St),
    DefEntry = al_car(DlR),
    DtR = xa_be_a64_new_data_lbl("xjtd_", al_cdr(DlR)),
    DefTarget = al_car(DtR),
    Pr = xa_be_a64_jtbl_prep_arms(SrcBid, Arms, #{}, nil, Ctx, al_cdr(DtR)),
    Kmap = al_nth(0, Pr),
    Tramps = al_nth(1, Pr),
    St1 = al_nth(2, Pr),
    Jlp = xa_be_a64_new_data_lbl("xjtbl_", St1),
    JtblLbl = al_car(Jlp),
    St2 = al_cdr(Jlp),
    Cm1 = begin
        _Th1 = al_nth(2, St2),
        _Th2 = xa_cmod_emit_data([50], _Th1),
        _Th3 = xa_cmod_emit_data([0, JtblLbl], _Th2),
        xa_be_a64_emit_jtbl_data(Mn, (Mn + Span), Kmap, DefTarget, _Th3)
    end,
    St3 = [al_nth(0, St2), al_nth(1, St2), Cm1],
    T0 = xa_be_a64_pick_gpr_temp(nil),
    Tmp0 = xa_be_a64_fr_tmp0(Fr),
    St4 = begin
        _Th1_1 = St3,
        _Th2_1 = xa_be_a64_emit_store_off(x, T0, 29, Tmp0, 17, _Th1_1),
        xa_be_a64_load_op_gpr(OpScrut, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_1)
    end,
    St5 = case al_truthy(ScrutValP) of
        true ->
            _Th1_2 = St4,
            _Th2_2 = xa_be_a64_emit(['and-bm', 16, T0, 0, 2], _Th1_2),
            _Th3_1 = xa_be_a64_emit(['cmp-i', 16, 0], _Th2_2),
            _Th4 = xa_be_a64_emit([bcond, "ne", DefEntry], _Th3_1),
            xa_be_a64_emit([sbfm, T0, T0, 3, 63], _Th4);
        false -> St4
    end,
    St6 = case (Mn =:= 0) of
        true -> St5;
        false -> xa_be_a64_emit_add_off(T0, T0, (0 - Mn), 16, St5)
    end,
    St7 = begin
        _Th1_3 = St6,
        _Th2_3 = xa_be_a64_emit_imm64(16, Span, _Th1_3),
        _Th3_2 = xa_be_a64_emit(['cmp-r', T0, 16], _Th2_3),
        _Th4_1 = xa_be_a64_emit([bcond, "cs", DefEntry], _Th3_2),
        _Th5 = xa_be_a64_emit(['adr-lbl', 16, JtblLbl], _Th4_1),
        _Th6 = xa_be_a64_emit(['add-r-lsl', 16, 16, T0, 3], _Th5),
        _Th7 = xa_be_a64_emit(['ldr-x', 16, 16, 0], _Th6),
        _Th8 = xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th7),
        _Th9 = xa_be_a64_emit([br, 16], _Th8),
        _Th10 = xa_be_a64_emit_jtbl_tramps(SrcBid, Tramps, AirFn, Ctx, _Th9),
        _Th11 = xa_be_a64_emit([lbl, DefEntry], _Th10),
        _Th12 = xa_be_a64_emit_load_off(x, T0, 29, Tmp0, 17, _Th11),
        xa_be_a64_emit([lbl, DefTarget], _Th12)
    end,
    xa_be_a64_emit_jump_to_bref(SrcBid, DefBref, NextBid, AirFn, Ctx, St7).

%% Construct a `bcond`, `cbz`/`cbnz`, or `tbz`/`tbnz` branch instruction depending on `zreg`.
xa_be_a64_mk_cond_br(Cc, Zreg, Lbl) ->
    case (Zreg =:= nil orelse Zreg =:= []) of
        true -> [bcond, Cc, Lbl];
        false -> case (is_list(Zreg) andalso Zreg =/= []) of
            true -> [case (Cc =:= "eq") of
    true -> tbz;
    false -> tbnz
end, al_car(Zreg), al_cdr(Zreg), Lbl];
            false -> [case (Cc =:= "eq") of
    true -> cbz;
    false -> cbnz
end, Zreg, Lbl]
        end
    end.

%% Emit a conditional branch (`bcond`/`cbz`/`tbz`) with fallthrough optimization and minimal edge-copy blocks.
xa_be_a64_emit_cond_br_core(Cc, Zreg, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St) ->
    BlkLblMap = al_nth(6, Ctx),
    Bmap = al_nth(7, Ctx),
    Tbid = xa_sb_get_val(xa_air_v_op_arg1(Tbref), Bmap),
    Fbid = xa_sb_get_val(xa_air_v_op_arg1(Fbref), Bmap),
    Tlbl = xa_sb_get_val(Tbid, BlkLblMap),
    Flbl = xa_sb_get_val(Fbid, BlkLblMap),
    Tmovs = xa_be_a64_bref_edge_movs(Tbref, AirFn, Ctx),
    Fmovs = xa_be_a64_bref_edge_movs(Fbref, AirFn, Ctx),
    TecP = case xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(Tbref)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (is_list(Tmovs) andalso Tmovs =/= []) end,
    FecP = case xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(Fbref)) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (is_list(Fmovs) andalso Fmovs =/= []) end,
    InvCc = xa_be_a64_invert_cc(Cc),
    case ((not al_truthy(TecP)) andalso (not al_truthy(FecP))) of
        true -> case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
            true -> xa_be_a64_emit(xa_be_a64_mk_cond_br(Cc, Zreg, Tlbl), St);
            false -> case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Tbid =:= NextBid)) of
                true -> xa_be_a64_emit(xa_be_a64_mk_cond_br(InvCc, Zreg, Flbl), St);
                false -> _Th1 = St,
                _Th2 = xa_be_a64_emit(xa_be_a64_mk_cond_br(Cc, Zreg, Tlbl), _Th1),
                xa_be_a64_emit([b, Flbl], _Th2)
            end
        end;
        false -> case (al_truthy(TecP) andalso (not al_truthy(FecP))) of
            true -> St1 = begin
                _Th1_1 = St,
                _Th2_1 = xa_be_a64_emit(xa_be_a64_mk_cond_br(InvCc, Zreg, Flbl), _Th1_1),
                xa_be_a64_emit_edge_copies_movs(Tmovs, Tbref, AirFn, Ctx, _Th2_1)
            end,
            case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Tbid =:= NextBid)) of
                true -> St1;
                false -> xa_be_a64_emit([b, Tlbl], St1)
            end;
            false -> case ((not al_truthy(TecP)) andalso al_truthy(FecP)) of
                true -> St1_1 = begin
                    _Th1_2 = St,
                    _Th2_2 = xa_be_a64_emit(xa_be_a64_mk_cond_br(Cc, Zreg, Tlbl), _Th1_2),
                    xa_be_a64_emit_edge_copies_movs(Fmovs, Fbref, AirFn, Ctx, _Th2_2)
                end,
                case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
                    true -> St1_1;
                    false -> xa_be_a64_emit([b, Flbl], St1_1)
                end;
                false -> LfR = xa_be_a64_new_lbl(".Lbrf_", St),
                Lf = al_car(LfR),
                St1_2 = begin
                    _Th1_3 = al_cdr(LfR),
                    _Th2_3 = xa_be_a64_emit(xa_be_a64_mk_cond_br(InvCc, Zreg, Lf), _Th1_3),
                    _Th3 = xa_be_a64_emit_edge_copies_movs(Tmovs, Tbref, AirFn, Ctx, _Th2_3),
                    _Th4 = xa_be_a64_emit([b, Tlbl], _Th3),
                    _Th5 = xa_be_a64_emit([lbl, Lf], _Th4),
                    xa_be_a64_emit_edge_copies_movs(Fmovs, Fbref, AirFn, Ctx, _Th5)
                end,
                case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
                    true -> St1_2;
                    false -> xa_be_a64_emit([b, Flbl], St1_2)
                end
            end
        end
    end.

%% Emit a flag-based conditional branch (`bcond`) with edge copies and fallthrough handling.
xa_be_a64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St) ->
    xa_be_a64_emit_cond_br_core(Cc, nil, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St).

%% Emit a zero-test (`cbz`/`cbnz`) or bit-test (`tbz`/`tbnz`) conditional branch with edge copies.
xa_be_a64_emit_z_br(Cc, Zreg, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St) ->
    xa_be_a64_emit_cond_br_core(Cc, Zreg, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St).

%% Emit the 2-branch NZCV sequence required for compound AArch64 float predicates (`ueq`, `one`) after `fcmp-d`.
xa_be_a64_emit_fcmp2_br(Pred, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St) ->
    BlkLblMap = al_nth(6, Ctx),
    Bmap = al_nth(7, Ctx),
    Tbid = xa_sb_get_val(xa_air_v_op_arg1(Tbref), Bmap),
    Fbid = xa_sb_get_val(xa_air_v_op_arg1(Fbref), Bmap),
    Tlbl = xa_sb_get_val(Tbid, BlkLblMap),
    Flbl = xa_sb_get_val(Fbid, BlkLblMap),
    Tmovs = xa_be_a64_bref_edge_movs(Tbref, AirFn, Ctx),
    Fmovs = xa_be_a64_bref_edge_movs(Fbref, AirFn, Ctx),
    TecP = case xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(Tbref)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (is_list(Tmovs) andalso Tmovs =/= []) end,
    FecP = case xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(Fbref)) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (is_list(Fmovs) andalso Fmovs =/= []) end,
    TrR = case al_truthy(TecP) of
        true -> xa_be_a64_new_lbl(".Lft_", St);
        false -> [Tlbl | St]
    end,
    TEdge = al_car(TrR),
    FrR = case al_truthy(FecP) of
        true -> xa_be_a64_new_lbl(".Lff_", al_cdr(TrR));
        false -> [Flbl | al_cdr(TrR)]
    end,
    FEdge = al_car(FrR),
    S0 = al_cdr(FrR),
    S1 = case (Pred =:= "ueq") of
        true ->
            _Th1 = S0,
            _Th2 = xa_be_a64_emit([bcond, "eq", TEdge], _Th1),
            _Th3 = xa_be_a64_emit([bcond, "vs", TEdge], _Th2),
            xa_be_a64_emit([b, FEdge], _Th3);
        false ->
            _Th1_1 = S0,
            _Th2_1 = xa_be_a64_emit([bcond, "mi", TEdge], _Th1_1),
            _Th3_1 = xa_be_a64_emit([bcond, "gt", TEdge], _Th2_1),
            xa_be_a64_emit([b, FEdge], _Th3_1)
    end,
    S2 = case al_truthy(TecP) of
        true ->
            St1 = begin
                _Th1_2 = S1,
                _Th2_2 = xa_be_a64_emit([lbl, TEdge], _Th1_2),
                xa_be_a64_emit_edge_copies_movs(Tmovs, Tbref, AirFn, Ctx, _Th2_2)
            end,
            case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Tbid =:= NextBid) andalso (not al_truthy(FecP))) of
                true -> St1;
                false -> xa_be_a64_emit([b, Tlbl], St1)
            end;
        false -> S1
    end,
    case al_truthy(FecP) of
        true ->
            St2 = begin
                _Th1_3 = S2,
                _Th2_3 = xa_be_a64_emit([lbl, FEdge], _Th1_3),
                xa_be_a64_emit_edge_copies_movs(Fmovs, Fbref, AirFn, Ctx, _Th2_3)
            end,
            case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
                true -> St2;
                false -> xa_be_a64_emit([b, Flbl], St2)
            end;
        false -> S2
    end.

%% Worklist traversal counting vreg uses across operands, block refs, and switch arms.
xa_be_a64_count_ops_wl(Wl, M) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> M;
        false ->
            Op = al_car(Wl),
            Rest = al_cdr(Wl),
            Tag = xa_air_v_op_tag(Op),
            case (Tag =:= var) of
                true -> Vn = xa_air_v_op_arg1(Op),
                Cnt = xa_sb_get_val(Vn, M),
                xa_be_a64_count_ops_wl(Rest, xa_sb_put(Vn, case (Cnt =:= nil orelse Cnt =:= []) of
    true -> 1;
    false -> al_wrap((Cnt + 1))
end, M));
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_be_a64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(Op), Rest), M);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> Bref = xa_air_v_op_arg2(Op),
                        xa_be_a64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(Bref), Rest), M);
                        false -> xa_be_a64_count_ops_wl(Rest, M)
                    end
                end
            end
    end.

%% Accumulate vreg use counts across all instructions in a block.
xa_be_a64_count_insts_uses(Insts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            xa_be_a64_count_insts_uses(Insts, al_wrap((I + 1)), N, xa_be_a64_count_ops_wl(xa_air_inst_args(Ins), M))
    end.

%% Compute per-vreg use counts across a function to enable `tbz`/`tst`/`cbz`/compare+branch fusion.
xa_be_a64_count_fn_uses_blks(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_be_a64_count_insts_uses(Insts, 0, xa_air_v_ninsts(Insts), M),
            Tm = xa_air_blk_term(Blk),
            M2 = case (Tm =:= nil orelse Tm =:= []) of
                true -> M1;
                false -> xa_be_a64_count_ops_wl(xa_air_term_args(Tm), M1)
            end,
            xa_be_a64_count_fn_uses_blks(Blks, al_wrap((I + 1)), N, M2)
    end.

%% Find the bit index `k` of a power-of-two unsigned integer, or nil if not a single set bit.
xa_be_a64_pow2_bit_loop(U, K) ->
    case (K >= 64) of
        true -> nil;
        false -> case (U =:= 1) of
            true -> K;
            false -> case (al_mod(U, 2) =:= 1) of
                true -> nil;
                false -> xa_be_a64_pow2_bit_loop(al_div(U, 2), al_wrap((K + 1)))
            end
        end
    end.

%% Return the bit position `0..63` if an integer constant is a single power of two (eligible for `tbz`/`tbnz`), else nil.
xa_be_a64_pow2_bit(Val) ->
    case ((not is_number(Val)) orelse is_float(Val)) of
        true -> nil;
        false ->
            U = al_mod(Val, 18446744073709551616),
            case (U =< 0) of
                true -> nil;
                false -> xa_be_a64_pow2_bit_loop(U, 0)
            end
    end.

%% Map an AIR integer type (`i8`/`i16`/`i32`/`i64`) to its bit width for masking and bit-test fusion guards.
xa_be_a64_type_bit_width(Ty) ->
    S = al_str(Ty),
    case (S =:= "i8") of
        true -> 8;
        false -> case (S =:= "i16") of
            true -> 16;
            false -> case (S =:= "i32") of
                true -> 32;
                false -> 64
            end
        end
    end.

%% Pattern-match `m = l.and x, (1<<k); c = l.eq/ne m, (0|1<<k); br c` for 3-op fusion into a single `tbz`/`tbnz`.
xa_be_a64_match_tbz_br(Insts, Ni, Term, UseCntM) ->
    case ((Ni < 2) orelse (Term =:= nil orelse Term =:= []) orelse (not (al_str(xa_air_term_op(Term)) =:= "br"))) of
        true -> nil;
        false ->
            Targs = xa_air_term_args(Term),
            case ((Targs =:= nil orelse Targs =:= []) orelse (not (xa_air_v_op_tag(al_car(Targs)) =:= var))) of
                true -> nil;
                false ->
                    Cname = xa_air_v_op_arg1(al_car(Targs)),
                    Uc = xa_sb_get_val(Cname, UseCntM),
                    LastIns = xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
                    Lop = al_str(xa_air_inst_op(LastIns)),
                    Ldsts = xa_air_inst_dsts(LastIns),
                    case ((Uc =:= nil orelse Uc =:= []) orelse (not (Uc =:= 1)) orelse (not ((Lop =:= "l.eq") orelse (Lop =:= "l.ne"))) orelse (not (is_list(Ldsts) andalso Ldsts =/= [])) orelse (not al_null(al_cdr(Ldsts))) orelse (not (xa_air_v_dst_name(al_car(Ldsts)) =:= Cname))) of
                        true -> nil;
                        false ->
                            PrevIns = xa_air_v_inst_at(Insts, al_wrap((Ni - 2))),
                            Pop = al_str(xa_air_inst_op(PrevIns)),
                            Pdsts = xa_air_inst_dsts(PrevIns),
                            case ((not (Pop =:= "l.and")) orelse (not (is_list(Pdsts) andalso Pdsts =/= [])) orelse (not al_null(al_cdr(Pdsts)))) of
                                true -> nil;
                                false ->
                                    Mname = xa_air_v_dst_name(al_car(Pdsts)),
                                    Muc = xa_sb_get_val(Mname, UseCntM),
                                    Largs = xa_air_inst_args(LastIns),
                                    La0 = al_nth(0, Largs),
                                    La1 = al_nth(1, Largs),
                                    CmpVal = case ((xa_air_v_op_tag(La0) =:= var) andalso (xa_air_v_op_arg1(La0) =:= Mname) andalso (xa_air_v_op_tag(La1) =:= 'imm-i')) of
                                        true -> xa_air_v_op_arg1(La1);
                                        false -> case ((xa_air_v_op_tag(La1) =:= var) andalso (xa_air_v_op_arg1(La1) =:= Mname) andalso (xa_air_v_op_tag(La0) =:= 'imm-i')) of
                                            true -> xa_air_v_op_arg1(La0);
                                            false -> nil
                                        end
                                    end,
                                    case ((Muc =:= nil orelse Muc =:= []) orelse (not (Muc =:= 1)) orelse (CmpVal =:= nil orelse CmpVal =:= []) orelse (not is_number(CmpVal)) orelse is_float(CmpVal)) of
                                        true -> nil;
                                        false ->
                                            Pargs = xa_air_inst_args(PrevIns),
                                            Pa0 = al_nth(0, Pargs),
                                            Pa1 = al_nth(1, Pargs),
                                            B0 = case (xa_air_v_op_tag(Pa1) =:= 'imm-i') of
                                                true -> xa_be_a64_pow2_bit(xa_air_v_op_arg1(Pa1));
                                                false -> nil
                                            end,
                                            B1 = case ((B0 =:= nil orelse B0 =:= []) andalso (xa_air_v_op_tag(Pa0) =:= 'imm-i')) of
                                                true -> xa_be_a64_pow2_bit(xa_air_v_op_arg1(Pa0));
                                                false -> nil
                                            end,
                                            Bit = case (not (B0 =:= nil orelse B0 =:= [])) of
                                                true -> B0;
                                                false -> B1
                                            end,
                                            MaskVal = case (not (B0 =:= nil orelse B0 =:= [])) of
                                                true -> xa_air_v_op_arg1(Pa1);
                                                false -> case (not (B1 =:= nil orelse B1 =:= [])) of
                                                    true -> xa_air_v_op_arg1(Pa0);
                                                    false -> nil
                                                end
                                            end,
                                            SrcOp = case (not (B0 =:= nil orelse B0 =:= [])) of
                                                true -> Pa0;
                                                false -> Pa1
                                            end,
                                            Bw = xa_be_a64_type_bit_width(xa_air_v_dst_type(al_car(Pdsts))),
                                            case ((Bit =:= nil orelse Bit =:= []) orelse (Bit >= Bw)) of
                                                true -> nil;
                                                false ->
                                                    Wmod = case Bw of
                                                        8 -> 256;
                                                        16 -> 65536;
                                                        32 -> 4294967296;
                                                        _ -> 18446744073709551616
                                                    end,
                                                    Ucmp = al_mod(CmpVal, Wmod),
                                                    Umsk = al_mod(MaskVal, Wmod),
                                                    case (Ucmp =:= 0) of
                                                        true -> [case (Lop =:= "l.eq") of
    true -> "eq";
    false -> "ne"
end, SrcOp, Bit];
                                                        false -> case (Ucmp =:= Umsk) of
                                                            true -> [case (Lop =:= "l.eq") of
    true -> "ne";
    false -> "eq"
end, SrcOp, Bit];
                                                            false -> nil
                                                        end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Lower a matched single-bit mask+compare+branch directly into `tbz`/`tbnz`.
xa_be_a64_lower_tbz_br(Cc, SrcOp, Bit, Bid, Term, NextBid, AirFn, Ctx, St) ->
    Targs = xa_air_term_args(Term),
    Tbref = al_nth(1, Targs),
    Fbref = al_nth(2, Targs),
    DataMap = al_nth(1, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    Fr = al_nth(4, Ctx),
    Sg = case (xa_air_v_op_tag(SrcOp) =:= var) of
        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(SrcOp), LocMap, Vmap, Fr));
        false -> -1
    end,
    Treg = case (Sg >= 0) of
        true -> Sg;
        false -> 16
    end,
    St1 = case (Sg >= 0) of
        true -> St;
        false -> xa_be_a64_load_op_gpr(SrcOp, 16, LocMap, Vmap, Fr, nil, DataMap, St)
    end,
    xa_be_a64_emit_z_br(Cc, [Treg | Bit], Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1).

%% Pattern-match `m = l.and x, mask; c = l.eq/ne m, 0; br c` for fusion into `tst-bm`/`tst-r` + `bcond`.
xa_be_a64_match_tst_br(Insts, Ni, Term, UseCntM, Ctx) ->
    case ((Ni < 2) orelse (Term =:= nil orelse Term =:= []) orelse (not (al_str(xa_air_term_op(Term)) =:= "br"))) of
        true -> nil;
        false ->
            Targs = xa_air_term_args(Term),
            case ((Targs =:= nil orelse Targs =:= []) orelse (not (xa_air_v_op_tag(al_car(Targs)) =:= var))) of
                true -> nil;
                false ->
                    Cname = xa_air_v_op_arg1(al_car(Targs)),
                    Uc = xa_sb_get_val(Cname, UseCntM),
                    LastIns = xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
                    Lop = al_str(xa_air_inst_op(LastIns)),
                    Ldsts = xa_air_inst_dsts(LastIns),
                    case ((Uc =:= nil orelse Uc =:= []) orelse (not (Uc =:= 1)) orelse (not ((Lop =:= "l.eq") orelse (Lop =:= "l.ne"))) orelse (not (is_list(Ldsts) andalso Ldsts =/= [])) orelse (not al_null(al_cdr(Ldsts))) orelse (not (xa_air_v_dst_name(al_car(Ldsts)) =:= Cname))) of
                        true -> nil;
                        false ->
                            PrevIns = xa_air_v_inst_at(Insts, al_wrap((Ni - 2))),
                            Pop = al_str(xa_air_inst_op(PrevIns)),
                            Pdsts = xa_air_inst_dsts(PrevIns),
                            case ((not (Pop =:= "l.and")) orelse (not (is_list(Pdsts) andalso Pdsts =/= [])) orelse (not al_null(al_cdr(Pdsts)))) of
                                true -> nil;
                                false ->
                                    Mname = xa_air_v_dst_name(al_car(Pdsts)),
                                    Muc = xa_sb_get_val(Mname, UseCntM),
                                    Largs = xa_air_inst_args(LastIns),
                                    La0 = al_nth(0, Largs),
                                    La1 = al_nth(1, Largs),
                                    ZP = (((xa_air_v_op_tag(La0) =:= var) andalso (xa_air_v_op_arg1(La0) =:= Mname) andalso (xa_air_v_op_tag(La1) =:= 'imm-i') andalso (xa_air_v_op_arg1(La1) =:= 0)) orelse ((xa_air_v_op_tag(La1) =:= var) andalso (xa_air_v_op_arg1(La1) =:= Mname) andalso (xa_air_v_op_tag(La0) =:= 'imm-i') andalso (xa_air_v_op_arg1(La0) =:= 0))),
                                    case ((Muc =:= nil orelse Muc =:= []) orelse (not (Muc =:= 1)) orelse (not al_truthy(ZP))) of
                                        true -> nil;
                                        false ->
                                            Pargs = xa_air_inst_args(PrevIns),
                                            Pa0 = al_nth(0, Pargs),
                                            Pa1 = al_nth(1, Pargs),
                                            Cc = case (Lop =:= "l.eq") of
                                                true -> "eq";
                                                false -> "ne"
                                            end,
                                            Bw = xa_be_a64_type_bit_width(xa_air_v_dst_type(al_car(Pdsts))),
                                            Wmod = case Bw of
                                                8 -> 256;
                                                16 -> 65536;
                                                32 -> 4294967296;
                                                _ -> 18446744073709551616
                                            end,
                                            I1P = ((xa_air_v_op_tag(Pa1) =:= 'imm-i') andalso is_number(xa_air_v_op_arg1(Pa1)) andalso (not is_float(xa_air_v_op_arg1(Pa1)))),
                                            I0P = ((not al_truthy(I1P)) andalso (xa_air_v_op_tag(Pa0) =:= 'imm-i') andalso is_number(xa_air_v_op_arg1(Pa0)) andalso (not is_float(xa_air_v_op_arg1(Pa0)))),
                                            SrcOp = case al_truthy(I1P) of
                                                true -> Pa0;
                                                false -> case al_truthy(I0P) of
                                                    true -> Pa1;
                                                    false -> nil
                                                end
                                            end,
                                            RawMask = case al_truthy(I1P) of
                                                true -> xa_air_v_op_arg1(Pa1);
                                                false -> case al_truthy(I0P) of
                                                    true -> xa_air_v_op_arg1(Pa0);
                                                    false -> nil
                                                end
                                            end,
                                            Umsk = case (RawMask =:= nil orelse RawMask =:= []) of
                                                true -> nil;
                                                false -> al_mod(RawMask, Wmod)
                                            end,
                                            Bm = case ((Umsk =:= nil orelse Umsk =:= []) orelse (Umsk =:= 0)) of
                                                true -> nil;
                                                false -> xa_be_a64_encode_bitmask(Umsk)
                                            end,
                                            case (not (Bm =:= nil orelse Bm =:= [])) of
                                                true -> [bm, Cc, SrcOp, Bm];
                                                false -> case (Bw =:= 64) of
                                                    true -> LocMap = al_nth(2, Ctx),
                                                    Vmap = al_nth(3, Ctx),
                                                    Fr = al_nth(4, Ctx),
                                                    G0 = case (xa_air_v_op_tag(Pa0) =:= var) of
                                                        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(Pa0), LocMap, Vmap, Fr));
                                                        false -> -1
                                                    end,
                                                    G1 = case (xa_air_v_op_tag(Pa1) =:= var) of
                                                        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(Pa1), LocMap, Vmap, Fr));
                                                        false -> -1
                                                    end,
                                                    case ((G0 >= 0) orelse (G1 >= 0) orelse al_truthy(I0P) orelse al_truthy(I1P)) of
                                                        true -> [rr, Cc, Pa0, Pa1, G0, G1];
                                                        false -> nil
                                                    end;
                                                    false -> nil
                                                end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Lower a matched bitmask-test+branch into `tst-bm`/`tst-bm0`/`tst-r` followed by conditional branch.
xa_be_a64_lower_tst_br(M, Bid, Term, NextBid, AirFn, Ctx, St) ->
    Kind = al_nth(0, M),
    Cc = al_nth(1, M),
    Targs = xa_air_term_args(Term),
    Tbref = al_nth(1, Targs),
    Fbref = al_nth(2, Targs),
    DataMap = al_nth(1, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    Fr = al_nth(4, Ctx),
    case (Kind =:= bm) of
        true ->
            SrcOp = al_nth(2, M),
            Bm = al_nth(3, M),
            Sg = case (xa_air_v_op_tag(SrcOp) =:= var) of
                true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(SrcOp), LocMap, Vmap, Fr));
                false -> -1
            end,
            R0 = case (Sg >= 0) of
                true -> Sg;
                false -> 16
            end,
            St1 = case (Sg >= 0) of
                true -> St;
                false -> xa_be_a64_load_op_gpr(SrcOp, 16, LocMap, Vmap, Fr, nil, DataMap, St)
            end,
            Top = case (al_nth(0, Bm) =:= 1) of
                true -> 'tst-bm';
                false -> 'tst-bm0'
            end,
            St2 = xa_be_a64_emit([Top, R0, al_nth(1, Bm), al_nth(2, Bm)], St1),
            xa_be_a64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St2);
        false ->
            Pa0 = al_nth(2, M),
            Pa1 = al_nth(3, M),
            G0 = al_nth(4, M),
            G1 = al_nth(5, M),
            case (G0 >= 0) of
                true -> R1 = case (G1 >= 0) of
                    true -> G1;
                    false -> 17
                end,
                _Th1 = case (G1 >= 0) of
                    true -> St;
                    false -> xa_be_a64_load_op_gpr(Pa1, 17, LocMap, Vmap, Fr, nil, DataMap, St)
                end,
                _Th2 = xa_be_a64_emit(['tst-r', G0, R1], _Th1),
                xa_be_a64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, _Th2);
                false -> case (G1 >= 0) of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_a64_load_op_gpr(Pa0, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    _Th3 = xa_be_a64_emit(['tst-r', 16, G1], _Th2_1),
                    xa_be_a64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, _Th3);
                    false -> case (xa_air_v_op_tag(Pa1) =:= 'imm-i') of
                        true -> _Th1_2 = St,
                        _Th2_2 = xa_be_a64_load_op_gpr(Pa0, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                        _Th3_1 = xa_be_a64_load_op_gpr(Pa1, 17, LocMap, Vmap, Fr, nil, DataMap, _Th2_2),
                        _Th4 = xa_be_a64_emit(['tst-r', 16, 17], _Th3_1),
                        xa_be_a64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, _Th4);
                        false -> _Th1_3 = St,
                        _Th2_3 = xa_be_a64_load_op_gpr(Pa1, 16, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                        _Th3_2 = xa_be_a64_load_op_gpr(Pa0, 17, LocMap, Vmap, Fr, nil, DataMap, _Th2_3),
                        _Th4_1 = xa_be_a64_emit(['tst-r', 16, 17], _Th3_2),
                        xa_be_a64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, _Th4_1)
                    end
                end
            end
    end.

%% Check if a block's `br` consumes a single-use flag from the immediately preceding cmp/fcmp/ovf instruction.
xa_be_a64_fusible_br_p(Insts, Ni, Term, UseCntM) ->
    case ((Ni =< 0) orelse (Term =:= nil orelse Term =:= []) orelse (not (al_str(xa_air_term_op(Term)) =:= "br"))) of
        true -> nil;
        false ->
            Targs = xa_air_term_args(Term),
            case ((Targs =:= nil orelse Targs =:= []) orelse (not (xa_air_v_op_tag(al_car(Targs)) =:= var))) of
                true -> nil;
                false ->
                    Cname = xa_air_v_op_arg1(al_car(Targs)),
                    Uc = xa_sb_get_val(Cname, UseCntM),
                    case ((Uc =:= nil orelse Uc =:= []) orelse (not (Uc =:= 1))) of
                        true -> nil;
                        false ->
                            LastIns = xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
                            Lop = al_str(xa_air_inst_op(LastIns)),
                            Ldsts = xa_air_inst_dsts(LastIns),
                            case (al_truthy(xa_be_a64_cmp_op_p(Lop)) orelse (Lop =:= "l.fcmp")) of
                                true -> ((is_list(Ldsts) andalso Ldsts =/= []) andalso al_null(al_cdr(Ldsts)) andalso (xa_air_v_dst_name(al_car(Ldsts)) =:= Cname));
                                false -> case ((Lop =:= "l.add.ovf") orelse (Lop =:= "l.sub.ovf") orelse (Lop =:= "l.mul.ovf") orelse (Lop =:= "l.add.c") orelse (Lop =:= "l.sub.c")) of
                                    true -> ((is_list(Ldsts) andalso Ldsts =/= []) andalso al_pairp(al_cdr(Ldsts)) andalso (xa_air_v_dst_name(al_nth(1, Ldsts)) =:= Cname));
                                    false -> nil
                                end
                            end
                    end
            end
    end.

%% Return the non-zero operand when a comparison tests against immediate 0 (eligible for `cbz`/`cbnz` fusion).
xa_be_a64_cmp_zero_arg(OpA, OpB) ->
    case ((xa_air_v_op_tag(OpB) =:= 'imm-i') andalso (xa_air_v_op_arg1(OpB) =:= 0)) of
        true -> OpA;
        false -> case ((xa_air_v_op_tag(OpA) =:= 'imm-i') andalso (xa_air_v_op_arg1(OpA) =:= 0)) of
            true -> OpB;
            false -> nil
        end
    end.

%% Lower a fused compare/fcmp/ovf + `br` pair using `cbz`/`cbnz` or direct NZCV `bcond` without `cset`.
xa_be_a64_lower_fused_br(Bid, LastIns, Term, NextBid, AirFn, Ctx, St) ->
    Lop = al_str(xa_air_inst_op(LastIns)),
    Largs = xa_air_inst_args(LastIns),
    Ldsts = xa_air_inst_dsts(LastIns),
    Targs = xa_air_term_args(Term),
    Tbref = al_nth(1, Targs),
    Fbref = al_nth(2, Targs),
    DataMap = al_nth(1, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    Fr = al_nth(4, Ctx),
    Valtbl = xa_air_fn_valtbl(AirFn),
    case al_truthy(xa_be_a64_cmp_op_p(Lop)) of
        true -> Zarg = case ((Lop =:= "l.eq") orelse (Lop =:= "l.ne")) of
            true -> xa_be_a64_cmp_zero_arg(al_nth(0, Largs), al_nth(1, Largs));
            false -> nil
        end,
        case (not (Zarg =:= nil orelse Zarg =:= [])) of
            true ->
                Zg = case (xa_air_v_op_tag(Zarg) =:= var) of
                    true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(Zarg), LocMap, Vmap, Fr));
                    false -> -1
                end,
                Zreg = case (Zg >= 0) of
                    true -> Zg;
                    false -> 16
                end,
                St1 = case (Zg >= 0) of
                    true -> St;
                    false -> xa_be_a64_load_op_gpr(Zarg, 16, LocMap, Vmap, Fr, nil, DataMap, St)
                end,
                xa_be_a64_emit_z_br(xa_be_a64_cmp_op_cc(Lop), Zreg, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1);
            false ->
                St1_1 = xa_be_a64_emit_cmp_flags(nil, al_nth(0, Largs), al_nth(1, Largs), LocMap, Vmap, Fr, DataMap, St),
                xa_be_a64_emit_cc_br(xa_be_a64_cmp_op_cc(Lop), Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1_1)
        end;
        false -> case (Lop =:= "l.fcmp") of
            true -> Fres = xa_be_a64_emit_fcmp_flags(Largs, Valtbl, LocMap, Vmap, Fr, DataMap, St),
            Pred = al_car(Fres),
            St1_2 = al_cdr(Fres),
            Cc1 = xa_be_a64_fcmp_single_cc(Pred),
            case (not (Cc1 =:= nil orelse Cc1 =:= [])) of
                true -> xa_be_a64_emit_cc_br(Cc1, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1_2);
                false -> xa_be_a64_emit_fcmp2_br(Pred, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1_2)
            end;
            false -> D0Xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(al_car(Ldsts)), LocMap, Vmap, Fr),
            Kind = case (Lop =:= "l.add.ovf") of
                true -> 'add-ovf';
                false -> case (Lop =:= "l.sub.ovf") of
                    true -> 'sub-ovf';
                    false -> case (Lop =:= "l.add.c") of
                        true -> 'add-c';
                        false -> case (Lop =:= "l.sub.c") of
                            true -> 'sub-c';
                            false -> 'mul-ovf'
                        end
                    end
                end
            end,
            Res = xa_be_a64_emit_alu_ovf_core(Kind, D0Xloc, nil, nil, al_nth(0, Largs), al_nth(1, Largs), LocMap, Vmap, Fr, DataMap, St),
            xa_be_a64_emit_cc_br(al_car(Res), Bid, Tbref, Fbref, NextBid, AirFn, Ctx, al_cdr(Res))
        end
    end.

%% Emit an inline trap call on AArch64, setting up an x29/x30 frame first when the enclosing function is frameless.
xa_be_a64_emit_trap_call(Lbl, Fr, St) ->
    St1 = case al_truthy(xa_be_a64_fr_frameless_p(Fr)) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_a64_emit(['stp-pre', 29, 30, 31, -2], _Th1),
            xa_be_a64_emit(['mov-rr', 29, 31], _Th2);
        false -> St
    end,
    _Th1_1 = St1,
    _Th2_1 = xa_be_a64_emit([bl, Lbl], _Th1_1),
    xa_be_a64_emit([brk, 0], _Th2_1).

%% Emit a cold-path AArch64 trap call with a minimal frame when frameless so backtraces include the trapping leaf.
xa_be_a64_emit_trap_call_cold(Lbl, Fr, St) ->
    St1 = case al_truthy(xa_be_a64_fr_frameless_p(Fr)) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_a64_emit_cold(['stp-pre', 29, 30, 31, -2], _Th1),
            xa_be_a64_emit_cold(['mov-rr', 29, 31], _Th2);
        false -> St
    end,
    _Th1_1 = St1,
    _Th2_1 = xa_be_a64_emit_cold([bl, Lbl], _Th1_1),
    xa_be_a64_emit_cold([brk, 0], _Th2_1).

%% Map an AIR trap kind (`type`, `bounds`, `div0`, `arity`, `overflow`, `cap`, `stack`, `fuel`, `oom`, etc.) to its runtime label.
xa_be_a64_trap_label(Kind) ->
    case (Kind =:= "type") of
        true -> "rt_err_type";
        false -> case (Kind =:= "pair") of
            true -> "rt_err_pair";
            false -> case (Kind =:= "int") of
                true -> "rt_err_not_num";
                false -> case (Kind =:= "i64") of
                    true -> "rt_err_i64_val";
                    false -> case (Kind =:= "bounds") of
                        true -> "rt_prim_oob";
                        false -> case (Kind =:= "div0") of
                            true -> "rt_div_zero";
                            false -> case (Kind =:= "arity") of
                                true -> "rt_err_arity";
                                false -> case (Kind =:= "overflow") of
                                    true -> "rt_err_i64raw_ovf";
                                    false -> case (Kind =:= "cap") of
                                        true -> "rt_sb_cap_err";
                                        false -> case (Kind =:= "stack") of
                                            true -> "rt_sb_stack_err";
                                            false -> case (Kind =:= "fuel") of
                                                true -> "rt_sandbox_fuel_err";
                                                false -> case (Kind =:= "oom") of
                                                    true -> "rt_gc_oom";
                                                    false -> "rt_err_type"
                                                end
                                            end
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

%% Lower all AIR block terminators (`jump`, `br` via `cbz`/`cbnz`, `switch`, `ret`, `tailcall/*`,
%% `h.catch-ret` with arena unwind, `trap`, and `unreachable`).
xa_be_a64_lower_term(Bid, Term, NextBid, AirFn, Ctx, St) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> St;
        false ->
            Opstr = al_str(xa_air_term_op(Term)),
            Args = xa_air_term_args(Term),
            FnLblMap = al_nth(0, Ctx),
            DataMap = al_nth(1, Ctx),
            LocMap = al_nth(2, Ctx),
            Vmap = al_nth(3, Ctx),
            Fr = al_nth(4, Ctx),
            Valtbl = xa_air_fn_valtbl(AirFn),
            case (Opstr =:= "jump") of
                true -> xa_be_a64_emit_jump_to_bref(Bid, al_car(Args), NextBid, AirFn, Ctx, St);
                false -> case (Opstr =:= "br") of
                    true -> OpC = al_nth(0, Args),
                    Tbref = al_nth(1, Args),
                    Fbref = al_nth(2, Args),
                    Cg = case (xa_air_v_op_tag(OpC) =:= var) of
                        true -> xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(OpC), LocMap, Vmap, Fr));
                        false -> -1
                    end,
                    Zreg = case (Cg >= 0) of
                        true -> Cg;
                        false -> 16
                    end,
                    StTst = case (Cg >= 0) of
                        true -> St;
                        false -> xa_be_a64_load_op_gpr(OpC, 16, LocMap, Vmap, Fr, nil, DataMap, St)
                    end,
                    xa_be_a64_emit_z_br("ne", Zreg, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, StTst);
                    false -> case (Opstr =:= "switch") of
                        true -> Jinfo = xa_be_a64_switch_jtbl_info(Args, Valtbl),
                        case (not (Jinfo =:= nil orelse Jinfo =:= [])) of
                            true -> xa_be_a64_emit_switch_jtbl(Bid, Jinfo, NextBid, AirFn, Ctx, St);
                            false ->
                                OpScrut = al_car(Args),
                                Sty = xa_air_v_op_type(OpScrut, Valtbl),
                                ScrutValP = xa_air_v_type_is_p(Sty, "val"),
                                RevRest = lists:reverse(al_cdr(Args)),
                                DefBref = al_car(RevRest),
                                Arms = lists:reverse(al_cdr(RevRest)),
                                xa_be_a64_emit_switch_arms(Bid, OpScrut, ScrutValP, Arms, DefBref, NextBid, AirFn, Ctx, St)
                        end;
                        false -> case (Opstr =:= "ret") of
                            true -> xa_be_a64_emit_ret(Args, AirFn, Ctx, St);
                            false -> case ((Opstr =:= "tailcall") orelse (Opstr =:= "tailcall.u")) of
                                true -> Cname = xa_air_v_callee_name(Args),
                                Flbl = xa_be_a64_fn_lbl(Cname, FnLblMap),
                                _Th1 = St,
                                _Th2 = xa_be_a64_emit_fixed_args_setup(al_cdr(Args), nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1),
                                _Th3 = xa_be_a64_emit_prof_exit(Fr, _Th2),
                                _Th4 = xa_be_a64_emit_epilogue(Fr, _Th3),
                                xa_be_a64_emit([b, Flbl], _Th4);
                                false -> case (Opstr =:= "tailcall.clo") of
                                    true -> xa_be_a64_emit_tailcall_clo(Args, AirFn, Ctx, St);
                                    false -> case (Opstr =:= "tailcall.rt") of
                                        true -> RtName = xa_air_v_callee_name(Args),
                                        Cargs = al_cdr(Args),
                                        Abi = xa_be_a64_rt_abi(RtName),
                                        VarP = al_nth(2, Abi),
                                        case al_truthy(VarP) of
                                            true ->
                                                Argc = xa_list_len(Cargs),
                                                _Th1_1 = St,
                                                _Th2_1 = xa_be_a64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, _Th1_1),
                                                _Th3_1 = xa_be_a64_emit_imm64(0, Argc, _Th2_1),
                                                _Th4_1 = xa_be_a64_emit_argv_ptr(1, Argc, Fr, _Th3_1),
                                                _Th5 = xa_be_a64_emit(['str-x', 31, 28, 224], _Th4_1),
                                                _Th6 = xa_be_a64_emit([bl, RtName], _Th5),
                                                _Th7 = xa_be_a64_scrub_stage_slots(Argc, Fr, _Th6),
                                                xa_be_a64_emit_mv_fwd_epilogue(Fr, _Th7);
                                            false ->
                                                _Th1_2 = St,
                                                _Th2_2 = xa_be_a64_emit_fixed_args_setup(Cargs, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_2),
                                                _Th3_2 = xa_be_a64_emit_prof_exit(Fr, _Th2_2),
                                                _Th4_2 = xa_be_a64_emit_epilogue(Fr, _Th3_2),
                                                xa_be_a64_emit([b, RtName], _Th4_2)
                                        end;
                                        false -> case (Opstr =:= "h.catch-ret") of
                                            true -> M = xa_list_len(Args),
                                            case (M =:= 0) of
                                                true -> _Th1_3 = St,
                                                _Th2_3 = xa_be_a64_emit(['str-x', 31, 28, 224], _Th1_3),
                                                _Th3_3 = xa_be_a64_emit([movz, 0, 7, 0], _Th2_3),
                                                xa_be_a64_emit([b, "rt_unwind_return"], _Th3_3);
                                                false -> case (M =:= 1) of
                                                    true -> _Th1_4 = St,
                                                    _Th2_4 = xa_be_a64_emit(['str-x', 31, 28, 224], _Th1_4),
                                                    _Th3_4 = xa_be_a64_load_op_gpr(al_car(Args), 0, LocMap, Vmap, Fr, true, DataMap, _Th2_4),
                                                    xa_be_a64_emit([b, "rt_unwind_return"], _Th3_4);
                                                    false -> LnoaR = xa_be_a64_new_lbl(".Lcrna_", St),
                                                    Lnoa = al_car(LnoaR),
                                                    St1 = xa_be_a64_store_mv_extra(Args, 0, true, LocMap, Vmap, Fr, DataMap, al_cdr(LnoaR)),
                                                    Tret = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"],
                                                    MvPairs = xa_be_a64_mv_reg_pairs_typed(Args, Tret, true, LocMap, Vmap, nil, nil),
                                                    Movs = case al_null(al_car(MvPairs)) of
                                                        true -> nil;
                                                        false -> xa_air_ra_resolve_parcopy(al_car(MvPairs), "x16")
                                                    end,
                                                    _Th1_5 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                                                        true -> error(("A64 catch-ret parcopy err: " ++ al_nth(1, Movs)));
                                                        false -> xa_be_a64_emit_parcopy_movs(Movs, Fr, St1)
                                                    end,
                                                    _Th2_5 = xa_be_a64_load_imm_typed_args(al_cdr(MvPairs), LocMap, Vmap, Fr, DataMap, _Th1_5),
                                                    _Th3_5 = xa_be_a64_emit(['ldr-x', 9, 28, 208], _Th2_5),
                                                    _Th4_3 = xa_be_a64_emit(['cmp-i', 9, 0], _Th3_5),
                                                    _Th5_1 = xa_be_a64_emit([bcond, "eq", "rt_unwind_return"], _Th4_3),
                                                    _Th6_1 = xa_be_a64_emit_imm64(16, M, _Th5_1),
                                                    _Th7_1 = xa_be_a64_emit(['str-x', 16, 28, 216], _Th6_1),
                                                    _Th8 = xa_be_a64_emit(['ldr-x', 16, 9, 8], _Th7_1),
                                                    _Th9 = xa_be_a64_emit(['str-x', 16, 28, 224], _Th8),
                                                    _Th10 = xa_be_a64_emit_load_off(x, 16, 28, 65496, 17, _Th9),
                                                    _Th11 = xa_be_a64_emit(['cmp-i', 16, 0], _Th10),
                                                    _Th12 = xa_be_a64_emit([bcond, "eq", Lnoa], _Th11),
                                                    _Th13 = xa_be_a64_emit(['stp-pre', 0, 1, 31, -2], _Th12),
                                                    _Th14 = xa_be_a64_emit(['stp-pre', 2, 3, 31, -2], _Th13),
                                                    _Th15 = xa_be_a64_emit(['stp-pre', 4, 5, 31, -2], _Th14),
                                                    _Th16 = xa_be_a64_emit(['stp-pre', 6, 7, 31, -2], _Th15),
                                                    _Th17 = xa_be_a64_emit(['stp-pre', 9, 30, 31, -2], _Th16),
                                                    _Th18 = xa_be_a64_emit(['ldr-x', 0, 9, 8], _Th17),
                                                    _Th19 = xa_be_a64_emit(['mov-rr', 1, 9], _Th18),
                                                    _Th20 = xa_be_a64_emit([bl, "rt_arena_unwind_to"], _Th19),
                                                    _Th21 = xa_be_a64_emit(['ldp-post', 9, 30, 31, 2], _Th20),
                                                    _Th22 = xa_be_a64_emit(['ldp-post', 6, 7, 31, 2], _Th21),
                                                    _Th23 = xa_be_a64_emit(['ldp-post', 4, 5, 31, 2], _Th22),
                                                    _Th24 = xa_be_a64_emit(['ldp-post', 2, 3, 31, 2], _Th23),
                                                    _Th25 = xa_be_a64_emit(['ldp-post', 0, 1, 31, 2], _Th24),
                                                    _Th26 = xa_be_a64_emit([lbl, Lnoa], _Th25),
                                                    _Th27 = xa_be_a64_emit(['ldr-x', 16, 9, 0], _Th26),
                                                    _Th28 = xa_be_a64_emit(['str-x', 16, 28, 208], _Th27),
                                                    _Th29 = xa_be_a64_emit(['ldr-x', 29, 9, 8], _Th28),
                                                    _Th30 = xa_be_a64_emit(['ldr-x', 16, 9, 16], _Th29),
                                                    _Th31 = xa_be_a64_emit(['mov-rr', 31, 16], _Th30),
                                                    _Th32 = xa_be_a64_emit(['ldr-x', 16, 9, 24], _Th31),
                                                    xa_be_a64_emit([br, 16], _Th32)
                                                end
                                            end;
                                            false -> case (Opstr =:= "trap") of
                                                true -> Kind = al_str(xa_air_v_op_arg1(al_car(Args))),
                                                case (Kind =:= "user") of
                                                    true -> Targs = al_cdr(Args),
                                                    Argc_1 = xa_list_len(Targs),
                                                    _Th1_6 = St,
                                                    _Th2_6 = xa_be_a64_stage_argv_loop(Targs, 0, Argc_1, Fr, LocMap, Vmap, DataMap, _Th1_6),
                                                    _Th3_6 = xa_be_a64_emit_imm64(0, Argc_1, _Th2_6),
                                                    _Th4_4 = xa_be_a64_emit_argv_ptr(1, Argc_1, Fr, _Th3_6),
                                                    _Th5_2 = xa_be_a64_emit([bl, "rt_b_error"], _Th4_4),
                                                    _Th6_2 = xa_be_a64_scrub_stage_slots(Argc_1, Fr, _Th5_2),
                                                    xa_be_a64_emit_mv_fwd_epilogue(Fr, _Th6_2);
                                                    false -> case ((Kind =:= "i64") andalso al_pairp(al_cdr(Args))) of
                                                        true -> _Th1_7 = St,
                                                        _Th2_7 = xa_be_a64_load_op_gpr(al_nth(1, Args), 0, LocMap, Vmap, Fr, nil, DataMap, _Th1_7),
                                                        xa_be_a64_emit_trap_call(xa_be_a64_trap_label(Kind), Fr, _Th2_7);
                                                        false -> xa_be_a64_emit_trap_call(xa_be_a64_trap_label(Kind), Fr, St)
                                                    end
                                                end;
                                                false -> case (Opstr =:= "unreachable") of
                                                    true -> xa_be_a64_emit_trap_call("rt_err_type", Fr, St);
                                                    false -> error(("Unknown AIR terminator in xa_be_a64: " ++ Opstr))
                                                end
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

%% Gather RA locations, resolved AArch64 operands, and liveness flags for a catch handler block's parameters.
xa_be_a64_collect_handler_params(Params, LocMap, Vmap, Fr, RaAcc, XlAcc, LiveAcc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [lists:reverse(RaAcc), lists:reverse(XlAcc), lists:reverse(LiveAcc)];
        false ->
            Pname = xa_air_v_param_name(al_car(Params)),
            Vid = xa_sb_get_val(Pname, Vmap),
            LiveP = xa_sb_has_p(Vid, xa_be_a64_fr_live_m(Fr)),
            Raloc = xa_sb_get_val(Vid, LocMap),
            Xloc = xa_be_a64_resolve_loc(Raloc, Fr),
            xa_be_a64_collect_handler_params(al_cdr(Params), LocMap, Vmap, Fr, [Raloc | RaAcc], [Xloc | XlAcc], [LiveP | LiveAcc])
    end.

%% Emit catch-handler landing-pad entry: restore all callee-saved GC/raw/FP registers and receive
%% single- or multi-value caught payloads while clearing `[x28 + 224]`.
xa_be_a64_emit_handler_entry(Blk, Ctx, St) ->
    Fr = al_nth(4, Ctx),
    LocMap = al_nth(2, Ctx),
    Vmap = al_nth(3, Ctx),
    Params = xa_air_blk_params(Blk),
    Np = xa_list_len(Params),
    S0 = case al_truthy(xa_be_a64_fr_counted_p(Fr)) of
        true -> xa_be_a64_restore_roots_counted(xa_be_a64_fr_saved_roots(Fr), 0, St);
        false -> xa_be_a64_restore_raw_pairs(x, xa_be_a64_fr_saved_raw_offs(Fr), St)
    end,
    St1 = begin
        _Th1 = S0,
        _Th2 = xa_be_a64_restore_raw_pairs(x, xa_be_a64_fr_saved_rawsave(Fr), _Th1),
        xa_be_a64_restore_raw_pairs(d, xa_be_a64_fr_saved_fpsave(Fr), _Th2)
    end,
    case (Np =:= 0) of
        true -> xa_be_a64_emit(['str-x', 31, 28, 224], St1);
        false -> case (Np =:= 1) of
            true -> P0 = al_car(Params),
            Pname = xa_air_v_param_name(P0),
            Live0 = xa_be_a64_vname_live_p(Pname, Vmap, xa_be_a64_fr_live_m(Fr)),
            St2 = case al_truthy(Live0) of
                true -> xa_be_a64_store_gpr(xa_be_a64_vreg_loc(Pname, LocMap, Vmap, Fr), 0, St1);
                false -> St1
            end,
            xa_be_a64_emit(['str-x', 31, 28, 224], St2);
            false -> Hp = xa_be_a64_collect_handler_params(Params, LocMap, Vmap, Fr, nil, nil, nil),
            xa_be_a64_emit_mv_gpr_recv_core(al_nth(0, Hp), al_nth(1, Hp), al_nth(2, Hp), Fr, nil, St1)
        end
    end.

%% Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
xa_be_a64_lower_blk_insts(Insts, I, N, Bstart, AirFn, Ctx, St) ->
    case (I >= N) of
        true -> St;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ipos = al_wrap((Bstart + al_wrap((2 * al_wrap((I + 1)))))),
            St1 = xa_be_a64_lower_inst(Ins, Ipos, AirFn, Ctx, St),
            xa_be_a64_lower_blk_insts(Insts, al_wrap((I + 1)), N, Bstart, AirFn, Ctx, St1)
    end.

%% Emit all blocks in hot-before-cold order with sandbox loop-header fuel checks, handler entries, and branch fusion.
xa_be_a64_lower_blks_loop(Ord, AirFn, Ctx, St) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> St;
        false ->
            Bid = al_car(Ord),
            NextBid = case al_pairp(al_cdr(Ord)) of
                true -> al_car(al_cdr(Ord));
                false -> nil
            end,
            Blk = xa_air_v_blk_at(xa_air_fn_blocks(AirFn), Bid),
            Blbl = xa_sb_get_val(Bid, al_nth(6, Ctx)),
            Ivinfo = xa_air_ra_res_ivinfo(al_nth(5, Ctx)),
            Bsh = xa_sb_get_val(Bid, xa_air_ra_ivinfo_blk_spans(Ivinfo)),
            Bstart = case (Bsh =:= nil orelse Bsh =:= []) of
                true -> 0;
                false -> al_car(Bsh)
            end,
            St0 = xa_be_a64_emit([lbl, Blbl], St),
            LhTickP = case al_truthy(xa_cmod_sandbox_p(al_nth(2, St0))) of true -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "loop-header")) of true -> (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirFn), "noguard"))); false -> nil end; false -> nil end,
            St0b = case al_truthy(LhTickP) of
                true -> xa_be_a64_emit_sb_fuel(St0);
                false -> St0
            end,
            HandlerP = xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"),
            St1 = case al_truthy(HandlerP) of
                true -> xa_be_a64_emit_handler_entry(Blk, Ctx, St0b);
                false -> St0b
            end,
            Insts = xa_air_blk_insts(Blk),
            Ni = xa_air_v_ninsts(Insts),
            Term = xa_air_blk_term(Blk),
            TbzM = xa_be_a64_match_tbz_br(Insts, Ni, Term, al_nth(8, Ctx)),
            TstM = case (TbzM =:= nil orelse TbzM =:= []) of
                true -> xa_be_a64_match_tst_br(Insts, Ni, Term, al_nth(8, Ctx), Ctx);
                false -> nil
            end,
            FuseP = case ((TbzM =:= nil orelse TbzM =:= []) andalso (TstM =:= nil orelse TstM =:= [])) of
                true -> xa_be_a64_fusible_br_p(Insts, Ni, Term, al_nth(8, Ctx));
                false -> nil
            end,
            EmitN = case ((not (TbzM =:= nil orelse TbzM =:= [])) orelse (not (TstM =:= nil orelse TstM =:= []))) of
                true -> al_wrap((Ni - 2));
                false -> case al_truthy(FuseP) of
                    true -> al_wrap((Ni - 1));
                    false -> Ni
                end
            end,
            St2 = xa_be_a64_lower_blk_insts(Insts, 0, EmitN, Bstart, AirFn, Ctx, St1),
            St3 = case (not (TbzM =:= nil orelse TbzM =:= [])) of
                true -> xa_be_a64_lower_tbz_br(al_nth(0, TbzM), al_nth(1, TbzM), al_nth(2, TbzM), Bid, Term, NextBid, AirFn, Ctx, St2);
                false -> case (not (TstM =:= nil orelse TstM =:= [])) of
                    true -> xa_be_a64_lower_tst_br(TstM, Bid, Term, NextBid, AirFn, Ctx, St2);
                    false -> case al_truthy(FuseP) of
                        true -> xa_be_a64_lower_fused_br(Bid, xa_air_v_inst_at(Insts, al_wrap((Ni - 1))), Term, NextBid, AirFn, Ctx, St2);
                        false -> xa_be_a64_lower_term(Bid, Term, NextBid, AirFn, Ctx, St2)
                    end
                end
            end,
            xa_be_a64_lower_blks_loop(al_cdr(Ord), AirFn, Ctx, St3)
    end.

%% Defer non-entry `cold` blocks after hot blocks to improve I-cache locality and keep branches short.
xa_be_a64_partition_cold_order(Ord, Blks, HotAcc, ColdAcc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> xa_append_fast(lists:reverse(HotAcc), lists:reverse(ColdAcc));
        false ->
            Bid = al_car(Ord),
            Blk = xa_air_v_blk_at(Blks, Bid),
            ColdP = case (not (Bid =:= 0)) of true -> xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold"); false -> nil end,
            case al_truthy(ColdP) of
                true -> xa_be_a64_partition_cold_order(al_cdr(Ord), Blks, HotAcc, [Bid | ColdAcc]);
                false -> xa_be_a64_partition_cold_order(al_cdr(Ord), Blks, [Bid | HotAcc], ColdAcc)
            end
    end.

%% Pre-allocate a unique local label for every block id in the function.
xa_be_a64_alloc_blk_lbls(I, N, LblMap, Cmod) ->
    case (I >= N) of
        true -> [LblMap | Cmod];
        false ->
            Lp = xa_cmod_label(".Lb_", Cmod),
            xa_be_a64_alloc_blk_lbls(al_wrap((I + 1)), N, xa_sb_put(I, al_car(Lp), LblMap), al_cdr(Lp))
    end.

%% Check that an IR immediate operand is an exact fixnum (rejecting floats and out-of-range BigInts).
xa_be_a64_chk_fx_p(X) ->
    case is_number(X) of true -> case (not is_float(X)) of true -> xa_be_a64_fixnum_fits(X); false -> nil end; false -> nil end.

%% Validate that an IR register operand is an integer in 0..31.
xa_be_a64_chk_reg31_p(R) ->
    case al_truthy(xa_be_a64_chk_fx_p(R)) of true -> ((R >= 0) andalso (R =< 31)); false -> nil end.

%% Validate that an IR GPR operand is in 0..30 (rejecting SP/XZR=31 where disallowed, e.g. `cbz`/`tbz`).
xa_be_a64_chk_gpr30_p(R) ->
    case al_truthy(xa_be_a64_chk_fx_p(R)) of true -> ((R >= 0) andalso (R =< 30)); false -> nil end.

%% Validate that a condition code string is a legal ARMv8 condition mnemonic.
xa_be_a64_chk_cc_p(Cc) ->
    (is_list(Cc) andalso ((Cc =:= "eq") orelse (Cc =:= "e") orelse (Cc =:= "ne") orelse (Cc =:= "cs") orelse (Cc =:= "hs") orelse (Cc =:= "ae") orelse (Cc =:= "cc") orelse (Cc =:= "lo") orelse (Cc =:= "b") orelse (Cc =:= "mi") orelse (Cc =:= "s") orelse (Cc =:= "pl") orelse (Cc =:= "ns") orelse (Cc =:= "vs") orelse (Cc =:= "o") orelse (Cc =:= "vc") orelse (Cc =:= "no") orelse (Cc =:= "hi") orelse (Cc =:= "a") orelse (Cc =:= "ls") orelse (Cc =:= "be") orelse (Cc =:= "ge") orelse (Cc =:= "lt") orelse (Cc =:= "l") orelse (Cc =:= "gt") orelse (Cc =:= "g") orelse (Cc =:= "le") orelse (Cc =:= "al"))).

%% Validate one emitted AArch64 IR instruction's mnemonic, register ranges, immediate widths,
%% scaled alignment, and ARMv8 constraints (such as `stlxr` status reg != value/base reg).
xa_be_a64_chk_one_inst(Ins, Idx, Errs) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> [("non-pair A64 IR instruction at #" ++ al_str(Idx)) | Errs];
        false ->
            Op = al_car(Ins),
            case Op of
                lbl -> case al_null(al_nth(1, Ins)) of
                    true -> [("missing label name at #" ++ al_str(Idx)) | Errs];
                    false -> Errs
                end;
                AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movk; AlCase_1 =:= movn -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(2, Ins))) andalso (al_nth(2, Ins) >= 0) andalso (al_nth(2, Ins) =< 65535) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) andalso (al_nth(3, Ins) >= 0) andalso (al_nth(3, Ins) =< 3)) of
                    true -> Errs;
                    false -> [("invalid movw operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_2 when AlCase_2 =:= 'mov-rr'; AlCase_2 =:= 'mvn-r'; AlCase_2 =:= 'neg-r'; AlCase_2 =:= clz; AlCase_2 =:= rbit; AlCase_2 =:= rev; AlCase_2 =:= rev32; AlCase_2 =:= 'fsqrt-d'; AlCase_2 =:= 'fmov-dd'; AlCase_2 =:= 'fmov-dx'; AlCase_2 =:= 'fmov-xd'; AlCase_2 =:= 'scvtf-dx'; AlCase_2 =:= 'fcvtzs-xd'; AlCase_2 =:= 'fsqrt-s'; AlCase_2 =:= 'fmov-ss'; AlCase_2 =:= 'fmov-sx'; AlCase_2 =:= 'fmov-xs'; AlCase_2 =:= 'fcvt-ds'; AlCase_2 =:= 'fcvt-sd'; AlCase_2 =:= 'cnt-8b'; AlCase_2 =:= 'addv-8b'; AlCase_2 =:= 'ldar-x'; AlCase_2 =:= 'stlr-x'; AlCase_2 =:= 'ldar-w'; AlCase_2 =:= 'stlr-w'; AlCase_2 =:= 'ldar-h'; AlCase_2 =:= 'stlr-h'; AlCase_2 =:= 'ldar-b'; AlCase_2 =:= 'stlr-b'; AlCase_2 =:= 'ldaxr-x'; AlCase_2 =:= 'ldaxr-w'; AlCase_2 =:= 'ldaxr-h'; AlCase_2 =:= 'ldaxr-b'; AlCase_2 =:= 'fcmp-d'; AlCase_2 =:= 'fcmp-s'; AlCase_2 =:= 'cmp-r'; AlCase_2 =:= 'cmp-sp'; AlCase_2 =:= 'cmp-r-asr63'; AlCase_2 =:= 'tst-r' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins)))) of
                    true -> Errs;
                    false -> [("invalid 2-reg operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_3 when AlCase_3 =:= 'stlxr-x'; AlCase_3 =:= 'stlxr-w'; AlCase_3 =:= 'stlxr-h'; AlCase_3 =:= 'stlxr-b' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(3, Ins))) andalso (not (al_nth(1, Ins) =:= al_nth(2, Ins))) andalso (not (al_nth(1, Ins) =:= al_nth(3, Ins)))) of
                    true -> Errs;
                    false -> [("invalid stlxr operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_4 when AlCase_4 =:= 'add-r'; AlCase_4 =:= 'adds-r'; AlCase_4 =:= 'sub-r'; AlCase_4 =:= 'subs-r'; AlCase_4 =:= 'add-ext'; AlCase_4 =:= 'sub-ext'; AlCase_4 =:= 'and-r'; AlCase_4 =:= 'orr-r'; AlCase_4 =:= 'eor-r'; AlCase_4 =:= 'orn-r'; AlCase_4 =:= mul; AlCase_4 =:= smulh; AlCase_4 =:= umulh; AlCase_4 =:= sdiv; AlCase_4 =:= udiv; AlCase_4 =:= lslv; AlCase_4 =:= lsrv; AlCase_4 =:= asrv; AlCase_4 =:= rorv; AlCase_4 =:= rorv32; AlCase_4 =:= 'fadd-d'; AlCase_4 =:= 'fsub-d'; AlCase_4 =:= 'fmul-d'; AlCase_4 =:= 'fdiv-d'; AlCase_4 =:= 'fadd-s'; AlCase_4 =:= 'fsub-s'; AlCase_4 =:= 'fmul-s'; AlCase_4 =:= 'fdiv-s' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(3, Ins)))) of
                    true -> Errs;
                    false -> [("invalid 3-reg operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_5 when AlCase_5 =:= 'add-r-lsl'; AlCase_5 =:= 'sub-r-lsl' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(3, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(4, Ins))) andalso (al_nth(4, Ins) >= 0) andalso (al_nth(4, Ins) =< 63)) of
                    true -> Errs;
                    false -> [("invalid shifted 3-reg operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_6 when AlCase_6 =:= msub; AlCase_6 =:= madd; AlCase_6 =:= 'fmadd-d'; AlCase_6 =:= 'fmadd-s' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(3, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(4, Ins)))) of
                    true -> Errs;
                    false -> [("invalid 4-reg operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_7 when AlCase_7 =:= 'add-i'; AlCase_7 =:= 'add-i12'; AlCase_7 =:= 'sub-i'; AlCase_7 =:= 'sub-i12'; AlCase_7 =:= 'adds-i'; AlCase_7 =:= 'subs-i' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) andalso (al_nth(3, Ins) >= 0) andalso (al_nth(3, Ins) =< 4095)) of
                    true -> Errs;
                    false -> [("invalid imm12 operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_8 when AlCase_8 =:= 'cmp-i'; AlCase_8 =:= 'cmn-i' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(2, Ins))) andalso (al_nth(2, Ins) >= 0) andalso (al_nth(2, Ins) =< 4095)) of
                    true -> Errs;
                    false -> [("invalid cmp-i operand at #" ++ al_str(Idx)) | Errs]
                end;
                'ror-i32' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) andalso (al_nth(3, Ins) >= 0) andalso (al_nth(3, Ins) =< 31)) of
                    true -> Errs;
                    false -> [("invalid ror-i32 operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_9 when AlCase_9 =:= 'and-bm'; AlCase_9 =:= 'orr-bm'; AlCase_9 =:= 'eor-bm'; AlCase_9 =:= 'and-bm0'; AlCase_9 =:= 'orr-bm0'; AlCase_9 =:= 'eor-bm0'; AlCase_9 =:= ubfm; AlCase_9 =:= sbfm -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) andalso (al_nth(3, Ins) >= 0) andalso (al_nth(3, Ins) =< 63) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(4, Ins))) andalso (al_nth(4, Ins) >= 0) andalso (al_nth(4, Ins) =< 63)) of
                    true -> Errs;
                    false -> [("invalid bitfield operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_10 when AlCase_10 =:= 'tst-bm'; AlCase_10 =:= 'tst-bm0' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(2, Ins))) andalso (al_nth(2, Ins) >= 0) andalso (al_nth(2, Ins) =< 63) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) andalso (al_nth(3, Ins) >= 0) andalso (al_nth(3, Ins) =< 63)) of
                    true -> Errs;
                    false -> [("invalid tst-bm operand at #" ++ al_str(Idx)) | Errs]
                end;
                csel -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(3, Ins))) andalso al_truthy(xa_be_a64_chk_cc_p(al_nth(4, Ins)))) of
                    true -> Errs;
                    false -> [("invalid csel operand at #" ++ al_str(Idx)) | Errs]
                end;
                cset -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_cc_p(al_nth(2, Ins)))) of
                    true -> Errs;
                    false -> [("invalid cset operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_11 when AlCase_11 =:= 'ldur-x'; AlCase_11 =:= 'stur-x'; AlCase_11 =:= 'ldur-w'; AlCase_11 =:= 'stur-w'; AlCase_11 =:= 'ldursw-x'; AlCase_11 =:= 'ldur-h'; AlCase_11 =:= 'stur-h'; AlCase_11 =:= 'ldursh-x'; AlCase_11 =:= 'ldur-b'; AlCase_11 =:= 'stur-b'; AlCase_11 =:= 'ldursb-x'; AlCase_11 =:= 'ldur-d'; AlCase_11 =:= 'stur-d'; AlCase_11 =:= 'ldur-s'; AlCase_11 =:= 'stur-s'; AlCase_11 =:= 'ldur-q'; AlCase_11 =:= 'stur-q' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) andalso (al_nth(3, Ins) >= -256) andalso (al_nth(3, Ins) =< 255)) of
                    true -> Errs;
                    false -> [("invalid unscaled mem simm9 operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_12 when AlCase_12 =:= 'ldr-x'; AlCase_12 =:= 'str-x'; AlCase_12 =:= 'ldr-w'; AlCase_12 =:= 'str-w'; AlCase_12 =:= 'ldrsw-x'; AlCase_12 =:= 'ldr-h'; AlCase_12 =:= 'str-h'; AlCase_12 =:= 'ldrsh-x'; AlCase_12 =:= 'ldr-b'; AlCase_12 =:= 'str-b'; AlCase_12 =:= 'ldrsb-x'; AlCase_12 =:= 'ldr-d'; AlCase_12 =:= 'str-d'; AlCase_12 =:= 'ldr-s'; AlCase_12 =:= 'str-s'; AlCase_12 =:= 'ldr-q'; AlCase_12 =:= 'str-q' -> Sc = case ((Op =:= 'ldr-x') orelse (Op =:= 'str-x') orelse (Op =:= 'ldr-d') orelse (Op =:= 'str-d')) of
                    true -> 8;
                    false -> case ((Op =:= 'ldr-w') orelse (Op =:= 'str-w') orelse (Op =:= 'ldrsw-x') orelse (Op =:= 'ldr-s') orelse (Op =:= 'str-s')) of
                        true -> 4;
                        false -> case ((Op =:= 'ldr-h') orelse (Op =:= 'str-h') orelse (Op =:= 'ldrsh-x')) of
                            true -> 2;
                            false -> case ((Op =:= 'ldr-q') orelse (Op =:= 'str-q')) of
                                true -> 16;
                                false -> 1
                            end
                        end
                    end
                end,
                case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) andalso (al_nth(3, Ins) >= 0) andalso (al_nth(3, Ins) =< al_wrap((4095 * Sc))) andalso (al_mod(al_nth(3, Ins), Sc) =:= 0)) of
                    true -> Errs;
                    false -> [("invalid scaled mem operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_13 when AlCase_13 =:= 'ldr-rx'; AlCase_13 =:= 'str-rx'; AlCase_13 =:= 'ldr-rw'; AlCase_13 =:= 'str-rw'; AlCase_13 =:= 'ldrsw-rx'; AlCase_13 =:= 'ldr-rh'; AlCase_13 =:= 'str-rh'; AlCase_13 =:= 'ldrsh-rx'; AlCase_13 =:= 'ldr-rb'; AlCase_13 =:= 'str-rb'; AlCase_13 =:= 'ldrsb-rx'; AlCase_13 =:= 'ldr-rd'; AlCase_13 =:= 'str-rd'; AlCase_13 =:= 'ldr-rs'; AlCase_13 =:= 'str-rs' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(3, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(4, Ins))) andalso ((al_nth(4, Ins) =:= 0) orelse (al_nth(4, Ins) =:= 1))) of
                    true -> Errs;
                    false -> [("invalid reg-offset mem operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_14 when AlCase_14 =:= 'stp-pre'; AlCase_14 =:= 'ldp-post'; AlCase_14 =:= 'stp-off'; AlCase_14 =:= 'ldp-off' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(2, Ins))) andalso al_truthy(xa_be_a64_chk_reg31_p(al_nth(3, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(4, Ins))) andalso (al_nth(4, Ins) >= -64) andalso (al_nth(4, Ins) =< 63)) of
                    true -> Errs;
                    false -> [("invalid stp/ldp pair operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_15 when AlCase_15 =:= b; AlCase_15 =:= bl -> case al_null(al_nth(1, Ins)) of
                    true -> [("missing branch target at #" ++ al_str(Idx)) | Errs];
                    false -> Errs
                end;
                bcond -> case (al_truthy(xa_be_a64_chk_cc_p(al_nth(1, Ins))) andalso (not al_null(al_nth(2, Ins)))) of
                    true -> Errs;
                    false -> [("invalid bcond operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_16 when AlCase_16 =:= cbz; AlCase_16 =:= cbnz -> case (al_truthy(xa_be_a64_chk_gpr30_p(al_nth(1, Ins))) andalso (not al_null(al_nth(2, Ins)))) of
                    true -> Errs;
                    false -> [("invalid cbz/cbnz operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_17 when AlCase_17 =:= tbz; AlCase_17 =:= tbnz -> case (al_truthy(xa_be_a64_chk_gpr30_p(al_nth(1, Ins))) andalso al_truthy(xa_be_a64_chk_fx_p(al_nth(2, Ins))) andalso (al_nth(2, Ins) >= 0) andalso (al_nth(2, Ins) =< 63) andalso (not al_null(al_nth(3, Ins)))) of
                    true -> Errs;
                    false -> [("invalid tbz/tbnz operand at #" ++ al_str(Idx)) | Errs]
                end;
                'adr-lbl' -> case (al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) andalso (not al_null(al_nth(2, Ins)))) of
                    true -> Errs;
                    false -> [("invalid adr-lbl operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_18 when AlCase_18 =:= br; AlCase_18 =:= blr; AlCase_18 =:= 'msr-tpidr'; AlCase_18 =:= 'mrs-tpidr'; AlCase_18 =:= 'mrs-cntvct'; AlCase_18 =:= 'dc-cvau'; AlCase_18 =:= 'ic-ivau'; AlCase_18 =:= 'mrs-ctr-el0' -> case al_truthy(xa_be_a64_chk_reg31_p(al_nth(1, Ins))) of
                    true -> Errs;
                    false -> [("invalid single-reg operand at #" ++ al_str(Idx)) | Errs]
                end;
                AlCase_19 when AlCase_19 =:= ret; AlCase_19 =:= nop; AlCase_19 =:= 'dmb-ish'; AlCase_19 =:= 'dsb-ish'; AlCase_19 =:= isb; AlCase_19 =:= yield; AlCase_19 =:= clrex -> Errs;
                AlCase_20 when AlCase_20 =:= svc; AlCase_20 =:= brk -> case (al_truthy(xa_be_a64_chk_fx_p(al_nth(1, Ins))) andalso (al_nth(1, Ins) >= 0) andalso (al_nth(1, Ins) =< 65535)) of
                    true -> Errs;
                    false -> [("invalid svc/brk imm at #" ++ al_str(Idx)) | Errs]
                end;
                _ -> [("unknown A64 mnemonic at #" ++ al_str(Idx) ++ ": " ++ al_str(Op)) | Errs]
            end
    end.

%% Detect negative `[x29 - k]` frame accesses or `sub x29` instructions (illegal in frameless leaves).
xa_be_a64_chk_neg_fp_p(Ins) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> nil;
        false ->
            Op = al_car(Ins),
            case case ((Op =:= 'ldur-x') orelse (Op =:= 'stur-x') orelse (Op =:= 'ldur-w') orelse (Op =:= 'stur-w') orelse (Op =:= 'ldursw-x') orelse (Op =:= 'ldur-h') orelse (Op =:= 'stur-h') orelse (Op =:= 'ldursh-x') orelse (Op =:= 'ldur-b') orelse (Op =:= 'stur-b') orelse (Op =:= 'ldursb-x') orelse (Op =:= 'ldur-d') orelse (Op =:= 'stur-d') orelse (Op =:= 'ldur-s') orelse (Op =:= 'stur-s') orelse (Op =:= 'ldur-q') orelse (Op =:= 'stur-q')) of true -> case (al_nth(2, Ins) =:= 29) of true -> case al_truthy(xa_be_a64_chk_fx_p(al_nth(3, Ins))) of true -> (al_nth(3, Ins) < 0); false -> nil end; false -> nil end; false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (((Op =:= 'sub-i') orelse (Op =:= 'sub-i12')) andalso (al_nth(2, Ins) =:= 29)) end
    end.

%% Scan an emitted AArch64 IR list for negative `x29` frame accesses to trigger 2-pass frameless retry.
xa_be_a64_ir_uses_neg_fp_p(Ir) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_a64_chk_neg_fp_p(al_car(Ir))) of
            true -> true;
            false -> xa_be_a64_ir_uses_neg_fp_p(al_cdr(Ir))
        end
    end.

%% Track constant `movz`/`movk` values loaded into `x16` so the checker can verify the `[x29 - 8]` GC slot count.
xa_be_a64_chk_update_x16(Ins, CurX16) ->
    Op = case (is_list(Ins) andalso Ins =/= []) of
        true -> al_car(Ins);
        false -> nil
    end,
    case ((Op =:= movz) andalso (al_nth(1, Ins) =:= 16) andalso is_number(al_nth(2, Ins)) andalso (not is_float(al_nth(2, Ins))) andalso is_number(al_nth(3, Ins)) andalso (not is_float(al_nth(3, Ins)))) of
        true -> (al_nth(2, Ins) * case al_nth(3, Ins) of
    0 -> 1;
    1 -> 65536;
    2 -> 4294967296;
    _ -> 281474976710656
end);
        false -> case ((Op =:= movk) andalso (al_nth(1, Ins) =:= 16) andalso is_number(CurX16) andalso (not is_float(CurX16)) andalso is_number(al_nth(2, Ins)) andalso (not is_float(al_nth(2, Ins))) andalso is_number(al_nth(3, Ins)) andalso (not is_float(al_nth(3, Ins)))) of
            true -> (CurX16 + (al_nth(2, Ins) * case al_nth(3, Ins) of
    0 -> 1;
    1 -> 65536;
    2 -> 4294967296;
    _ -> 281474976710656
end));
            false -> case ((Op =:= movn) andalso (al_nth(1, Ins) =:= 16)) of
                true -> -1;
                false -> case (((Op =:= 'mov-rr') orelse (Op =:= 'ldr-x') orelse (Op =:= 'ldur-x') orelse (Op =:= 'add-i') orelse (Op =:= 'sub-i') orelse (Op =:= 'add-r') orelse (Op =:= 'sub-r') orelse (Op =:= 'adr-lbl')) andalso (al_nth(1, Ins) =:= 16)) of
                    true -> nil;
                    false -> CurX16
                end
            end
        end
    end.

%% Single-pass IR scanner verifying instruction legality, `[x28+504]` stack guard, `stp`/`mov x29, sp` order,
%% counted `[x29-8]` header value, negative-fp accesses, and local label definitions/references.
xa_be_a64_chk_scan_loop(Xs, Idx, HasGuard, HasStp, HasMovfp, X16Val, NHdr, UsesNegFp, DefinedLbls, RefLbls, Errs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [HasGuard, HasStp, HasMovfp, NHdr, DefinedLbls, RefLbls, Errs, UsesNegFp];
        false ->
            Ins = al_car(Xs),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> nil
            end,
            E1 = xa_be_a64_chk_one_inst(Ins, Idx, Errs),
            Hg1 = case HasGuard of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (al_pairp(al_cdr(Xs)) andalso al_pairp(al_cdr(al_cdr(Xs))) andalso (Ins =:= ['ldr-x', 16, 28, 504]) andalso (al_car(al_cdr(Xs)) =:= ['cmp-sp', 31, 16]) andalso (al_car(al_cdr(al_cdr(Xs))) =:= [bcond, "ls", "rt_sb_stack_err"])) end,
            Hstp = case HasStp of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (Ins =:= ['stp-pre', 29, 30, 31, -2]) end,
            Hmfp = case HasMovfp of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case al_truthy(HasStp) of true -> (Ins =:= ['mov-rr', 29, 31]); false -> nil end end,
            Unfp = case UsesNegFp of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xa_be_a64_chk_neg_fp_p(Ins) end,
            Nx16 = xa_be_a64_chk_update_x16(Ins, X16Val),
            N1 = case ((NHdr =:= nil orelse NHdr =:= []) andalso (Ins =:= ['stur-x', 16, 29, -8]) andalso is_number(X16Val)) of
                true -> X16Val;
                false -> NHdr
            end,
            Dl1 = case (Op =:= lbl) of
                true -> xa_sb_put(al_nth(1, Ins), true, DefinedLbls);
                false -> DefinedLbls
            end,
            Rl1 = case ((Op =:= b) orelse (Op =:= bl)) of
                true -> [al_nth(1, Ins) | RefLbls];
                false -> case ((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) of
                    true -> [al_nth(2, Ins) | RefLbls];
                    false -> case ((Op =:= tbz) orelse (Op =:= tbnz)) of
                        true -> [al_nth(3, Ins) | RefLbls];
                        false -> RefLbls
                    end
                end
            end,
            xa_be_a64_chk_scan_loop(al_cdr(Xs), al_wrap((Idx + 1)), Hg1, Hstp, Hmfp, Nx16, N1, Unfp, Dl1, Rl1, E1)
    end.

%% Verify that every numeric or `.La_*` local branch target referenced in the IR is defined.
xa_be_a64_chk_local_refs(Refs, DefinedLbls, Errs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Errs;
        false ->
            Lbl = al_car(Refs),
            case ((is_number(Lbl) orelse (is_list(Lbl) andalso (al_len(Lbl) >= 4) andalso (al_sub(Lbl, 0, 4) =:= ".La_"))) andalso (not al_truthy(xa_sb_has_p(Lbl, DefinedLbls)))) of
                true -> xa_be_a64_chk_local_refs(al_cdr(Refs), DefinedLbls, [("undefined local A64 label: " ++ al_str(Lbl)) | Errs]);
                false -> xa_be_a64_chk_local_refs(al_cdr(Refs), DefinedLbls, Errs)
            end
    end.

%% Run post-emission structural verification on a compiled AArch64 IR function.
xa_be_a64_check_ir_opts(A64IrList, CountedP, NGcSlots, NoguardP) ->
    case ((A64IrList =:= nil orelse A64IrList =:= []) orelse (not al_pairp(al_car(A64IrList))) orelse (not (al_car(al_car(A64IrList)) =:= lbl))) of
        true -> [nil | ["a64-ir-list must start with (lbl fn-lbl)"]];
        false ->
            Sr = xa_be_a64_chk_scan_loop(A64IrList, 0, nil, nil, nil, nil, nil, nil, #{}, nil, nil),
            HasGuard = al_nth(0, Sr),
            HasStp = al_nth(1, Sr),
            HasMovfp = al_nth(2, Sr),
            NHdr = al_nth(3, Sr),
            DefLbls = al_nth(4, Sr),
            RefLbls = al_nth(5, Sr),
            E0 = al_nth(6, Sr),
            UsesNegFp = al_nth(7, Sr),
            E1 = case (al_truthy(NoguardP) orelse al_truthy(HasGuard)) of
                true -> E0;
                false -> ["missing entry stack guard ([x28 + 504])" | E0]
            end,
            E1b = case (al_truthy(UsesNegFp) andalso (not (al_truthy(HasStp) andalso al_truthy(HasMovfp)))) of
                true -> ["frameless function accesses negative [x29 - k] frame offset" | E1];
                false -> E1
            end,
            E2 = case al_truthy(CountedP) of
                true ->
                    case (not (al_truthy(HasStp) andalso al_truthy(HasMovfp))) of
                        true -> ["counted frame missing stp x29,x30,[sp,#-16]!; mov x29,sp" | E1b];
                        false -> case ((NHdr =:= nil orelse NHdr =:= []) orelse (NHdr < NGcSlots)) of
                            true -> ["counted frame [x29-8] header missing or smaller than n-gc-slots" | E1b];
                            false -> E1b
                        end
                    end;
                false -> E1b
            end,
            E3 = xa_be_a64_chk_local_refs(RefLbls, DefLbls, E2),
            FinalErrs = lists:reverse(E3),
            [(FinalErrs =:= nil orelse FinalErrs =:= []) | FinalErrs]
    end.

%% Run post-emission AArch64 IR verification with stack-guard checking enabled.
xa_be_a64_check_ir(A64IrList, CountedP, NGcSlots) ->
    xa_be_a64_check_ir_opts(A64IrList, CountedP, NGcSlots, nil).

%% Emit prologue, entry parameter setup, and lowered hot+cold blocks into one AArch64 IR list.
xa_be_a64_emit_fn_body(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, FnLblMap, DataMap, BlkLblMap, Bmap, UseCntM, EmitOrd, Cmod1) ->
    Fname = xa_air_fn_name(AirLFn),
    FnLbl = xa_be_a64_fn_lbl(Fname, FnLblMap),
    Fattrs = xa_air_fn_attrs(AirLFn),
    NoguardP = xa_air_v_has_attr_p(Fattrs, "noguard"),
    EntryAliases = xa_be_a64_fn_entry_aliases(Fattrs, nil),
    Ctx = [FnLblMap, DataMap, LocMap, Vmap, Fr, RaRes, BlkLblMap, Bmap, UseCntM],
    St0 = [nil, nil, Cmod1],
    St1 = xa_be_a64_emit_prologue_opts(FnLbl, EntryAliases, NoguardP, Fr, St0),
    St2 = xa_be_a64_emit_entry_params(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St1),
    St3 = xa_be_a64_lower_blks_loop(EmitOrd, AirLFn, Ctx, St2),
    IrList = xa_append_fast(lists:reverse(al_nth(0, St3)), lists:reverse(al_nth(1, St3))),
    [IrList | al_nth(2, St3)].

%% Compile one AIR-L function to peephole-optimized AArch64 IR: MIR build, full or fast RA,
%% optimistic frameless emission with automatic framed retry on negative-fp access, and IR check.
xa_be_a64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    Target = xa_air_ra_target_a64(),
    MirRes = xa_be_a64_build_mir(AirLFn, Target),
    Mfn = al_nth(0, MirRes),
    Vmap = al_nth(1, MirRes),
    Bmap = al_nth(3, MirRes),
    CloSelfVids = al_nth(4, MirRes),
    RaRes = case al_truthy(FastRaP) of
        true -> xa_air_ra_allocate_fast_opts(Mfn, Target, CheckP);
        false -> xa_air_ra_allocate_opts(Mfn, Target, CheckP)
    end,
    RaChk = case al_truthy(CheckP) of
        true -> xa_air_ra_check_result(Mfn, Target, RaRes);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, RaChk)) of
        true -> xa_air_err(("Post-RA check failed in " ++ (xa_air_fn_name(AirLFn) ++ (": " ++ xa_be_a64_join_errs(al_nth(1, RaChk))))));
        false ->
            Fname = xa_air_fn_name(AirLFn),
            NoguardP = xa_air_v_has_attr_p(xa_air_fn_attrs(AirLFn), "noguard"),
            Blks = xa_air_fn_blocks(AirLFn),
            Nblks = xa_air_v_nblks(Blks),
            BlRes = xa_be_a64_alloc_blk_lbls(0, Nblks, #{}, Cmod),
            BlkLblMap = al_car(BlRes),
            Cmod1 = al_cdr(BlRes),
            LocMap = xa_air_ra_res_loc_map(RaRes),
            UseCntM = xa_be_a64_count_fn_uses_blks(Blks, 0, Nblks, #{}),
            EmitOrd = xa_be_a64_partition_cold_order(xa_air_ra_res_order(RaRes), Blks, nil, nil),
            Fr0 = xa_be_a64_build_frame_opts(AirLFn, Mfn, RaRes, al_nth(2, MirRes), nil),
            Em0 = xa_be_a64_emit_fn_body(AirLFn, RaRes, LocMap, Vmap, Fr0, Target, CloSelfVids, FnLblMap, DataMap, BlkLblMap, Bmap, UseCntM, EmitOrd, Cmod1),
            NeedRetry = case al_truthy(xa_be_a64_fr_frameless_p(Fr0)) of true -> xa_be_a64_ir_uses_neg_fp_p(al_car(Em0)); false -> nil end,
            Fr = case al_truthy(NeedRetry) of
                true -> xa_be_a64_build_frame_opts(AirLFn, Mfn, RaRes, al_nth(2, MirRes), true);
                false -> Fr0
            end,
            Em = case al_truthy(NeedRetry) of
                true -> xa_be_a64_emit_fn_body(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, FnLblMap, DataMap, BlkLblMap, Bmap, UseCntM, EmitOrd, Cmod1);
                false -> Em0
            end,
            IrList = xa_be_a64_peephole(al_car(Em)),
            NewCmod = al_cdr(Em),
            NVregs = al_len(xa_air_ra_mfn_vregs(Mfn)),
            NGcSlots = xa_be_a64_fr_n_tot(Fr),
            TotBytes = xa_be_a64_fr_tot_below(Fr),
            Chk = case al_truthy(CheckP) of
                true -> xa_be_a64_check_ir_opts(IrList, xa_be_a64_fr_counted_p(Fr), NGcSlots, NoguardP);
                false -> [true]
            end,
            case al_null(al_car(Chk)) of
                true -> xa_air_err(("Post-emission A64 IR check failed in " ++ (Fname ++ (": " ++ xa_be_a64_join_errs(al_cdr(Chk))))));
                false -> xa_air_ok([IrList, NewCmod, [NVregs, NGcSlots, TotBytes, xa_air_ra_res_mode(RaRes)]])
            end
    end.

%% Compile one AIR-L function to AArch64 IR with post-RA and post-emission checks enabled.
xa_be_a64_compile_fn(AirLFn, FnLblMap, DataMap, Cmod, FastRaP) ->
    xa_be_a64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, true).

%% Build a lookup map from AIR module `(data name kind payload)` declarations.
xa_be_a64_build_data_map_loop(Entries, Dm) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Dm;
        false ->
            D = al_car(Entries),
            xa_be_a64_build_data_map_loop(al_cdr(Entries), xa_sb_put(al_str(al_nth(0, D)), [al_str(al_nth(1, D)), al_nth(2, D)], Dm))
    end.

%% Compile a list of AIR-L functions sequentially while threading updated `cmod` intern tables.
xa_be_a64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([lists:reverse(Acc), Cmod]);
        false ->
            Res = xa_be_a64_compile_fn_opts(al_car(Funcs), FnLblMap, DataMap, Cmod, FastRaP, CheckP),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    Cmod1 = al_nth(1, Payload),
                    xa_be_a64_compile_mod_loop_opts(al_cdr(Funcs), FnLblMap, DataMap, Cmod1, FastRaP, CheckP, [FnIr | Acc])
            end
    end.

%% Compile a module's functions sequentially with post-RA and post-emission checks enabled.
xa_be_a64_compile_mod_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Acc) ->
    xa_be_a64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, true, Acc).

%% Fork a clean per-worker `cmod` with a disjoint label-id base and empty local intern logs for parallel compilation.
xa_be_a64_cmod_chunk_init(Mod, BaseId) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    Nv = al_put(al_put(al_put(al_put(al_put(al_put(V, 5, nil), 7, nil), 9, nil), 11, nil), 12, nil), 13, nil),
    [nil | [nil | [BaseId | Nv]]].

%% Write merged symbol/string/bigint/quote/data intern tables and advanced id counter back into `cmod`.
xa_be_a64_cmod_merge_final(Mod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    V1 = al_put(al_put(al_put(al_put(V, 6, Syms), 7, Symord), 8, Strs), 9, Strord),
    V2 = al_put(al_put(al_put(al_put(V1, 10, Bigs), 11, Bigord), 12, Quos), 13, Data),
    [nil | [nil | [NewId | al_put(V2, 5, nil)]]].

%% Split the first `k` items off a work list to partition functions across parallel compiler workers.
xa_be_a64_par_take_drop(Xs, K, Acc) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> [lists:reverse(Acc) | Xs];
        false -> xa_be_a64_par_take_drop(al_cdr(Xs), (K - 1), [al_car(Xs) | Acc])
    end.

%% Merge a worker's newly interned symbol, string, or bigint entries into the master lookup map.
xa_be_a64_par_merge_intern(Ord, Tbl) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Tbl;
        false ->
            It = al_car(Ord),
            case (not al_truthy(xa_sb_has_p(al_cdr(It), Tbl))) of
                true -> xa_be_a64_par_merge_intern(al_cdr(Ord), xa_sb_put(al_cdr(It), al_car(It), Tbl));
                false -> xa_be_a64_par_merge_intern(al_cdr(Ord), Tbl)
            end
    end.

%% Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges.
xa_be_a64_par_split_tasks(Funcs, K, Nworkers, Q, R, Id0, IdStep, Cmod, FnLblMap, DataMap, FastRaP, CheckP, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ck = (Q + case (K < R) of
    true -> 1;
    false -> 0
end),
            Pr = xa_be_a64_par_take_drop(Funcs, Ck, nil),
            Task = [(Id0 + ((K + 1) * IdStep)), al_car(Pr), Cmod, FnLblMap, DataMap, FastRaP, CheckP],
            xa_be_a64_par_split_tasks(al_cdr(Pr), (K + 1), Nworkers, Q, R, Id0, IdStep, Cmod, FnLblMap, DataMap, FastRaP, CheckP, [Task | Acc])
    end.

%% Worker entry point compiling one chunk of AIR-L functions to AArch64 IR lists.
xa_be_a64_par_compile_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Cmod = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    FastRaP = al_nth(5, Task),
    CheckP = al_nth(6, Task),
    M0 = xa_be_a64_cmod_chunk_init(Cmod, BaseId),
    xa_be_a64_compile_mod_loop_opts(ChunkFuncs, FnLblMap, DataMap, M0, FastRaP, CheckP, nil).

%% Merge parallel worker IR lists and intern tables back into deterministic order.
xa_be_a64_par_merge_res(ResVec, Idx, Nchunks, Cmod, NewId, IrsRev, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true -> xa_air_ok([lists:reverse(IrsRev), xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data)]);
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
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_res(ResVec, al_wrap((Idx + 1)), Nchunks, Cmod, NewId, xa_rev_prepend(Cirs, IrsRev), xa_be_a64_par_merge_intern(Csymord, Syms), xa_append_fast(Csymord, Symord), xa_be_a64_par_merge_intern(Cstrord, Strs), xa_append_fast(Cstrord, Strord), xa_be_a64_par_merge_intern(Cbigord, Bigs), xa_append_fast(Cbigord, Bigord), xa_append_fast(Cquos, Quos), xa_append_fast(Cdata, Data))
            end
    end.

%% Compile an AIR-L function list using 8 parallel `pmap-vec` workers when `nfuncs >= 32`, else sequentially.
xa_be_a64_compile_mod_par(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    Nfuncs = xa_list_len(Funcs),
    case (Nfuncs < 32) of
        true -> xa_be_a64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, nil);
        false ->
            Nworkers = 8,
            Q = al_div(Nfuncs, Nworkers),
            R = al_mod(Nfuncs, Nworkers),
            Id0 = xa_cmod_xcmid(Cmod),
            IdStep = 10000000,
            Tasks = xa_be_a64_par_split_tasks(Funcs, 0, Nworkers, Q, R, Id0, IdStep, Cmod, FnLblMap, DataMap, FastRaP, CheckP, nil),
            ResVec = pmap_vec(fun xa_be_a64_par_compile_chunk/1, Tasks),
            NewId = (Id0 + ((Nworkers + 1) * IdStep)),
            xa_be_a64_par_merge_res(ResVec, 0, Nworkers, Cmod, NewId, nil, xa_cmod_xcmsyms(Cmod), xa_cmod_xcmsymord(Cmod), xa_cmod_xcmstrs(Cmod), xa_cmod_xcmstrord(Cmod), xa_cmod_xcmbigs(Cmod), xa_cmod_xcmbigord(Cmod), xa_cmod_xcmquos(Cmod), xa_cmod_xcmdata(Cmod))
    end.

%% Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk to bound peak memory.
xa_be_a64_compile_fns_packed_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Sst) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([xa_be_a64_stream_finish_chunk(Sst), Cmod]);
        false ->
            Res = xa_be_a64_compile_fn_opts(al_car(Funcs), FnLblMap, DataMap, Cmod, FastRaP, CheckP),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    Cmod1 = al_nth(1, Payload),
                    Sst1 = xa_be_a64_stream_add_fn_ir(FnIr, 0, Sst),
                    xa_be_a64_compile_fns_packed_loop(al_cdr(Funcs), FnLblMap, DataMap, Cmod1, FastRaP, CheckP, Sst1)
            end
    end.

%% Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
xa_be_a64_par_compile_packed_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Cmod = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    FastRaP = al_nth(5, Task),
    CheckP = al_nth(6, Task),
    M0 = xa_be_a64_cmod_chunk_init(Cmod, BaseId),
    xa_be_a64_compile_fns_packed_loop(ChunkFuncs, FnLblMap, DataMap, M0, FastRaP, CheckP, xa_be_a64_stream_new(0, nil)).

%% Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
xa_be_a64_par_merge_packed_res(ResVec, Idx, Nchunks, Cmod, NewId, ChunksRev, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true -> xa_air_ok([lists:reverse(ChunksRev), xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data)]);
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Ch = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_packed_res(ResVec, al_wrap((Idx + 1)), Nchunks, Cmod, NewId, [Ch | ChunksRev], xa_be_a64_par_merge_intern(Csymord, Syms), xa_append_fast(Csymord, Symord), xa_be_a64_par_merge_intern(Cstrord, Strs), xa_append_fast(Cstrord, Strord), xa_be_a64_par_merge_intern(Cbigord, Bigs), xa_append_fast(Cbigord, Bigord), xa_append_fast(Cquos, Quos), xa_append_fast(Cdata, Data))
            end
    end.

%% Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
xa_be_a64_compile_mod_packed_par(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    Nfuncs = xa_list_len(Funcs),
    case (Nfuncs < 32) of
        true ->
            R = xa_be_a64_compile_fns_packed_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, xa_be_a64_stream_new(0, nil)),
            case al_truthy(xa_air_err_p(R)) of
                true -> R;
                false -> xa_air_ok([[al_nth(0, al_cdr(R))], al_nth(1, al_cdr(R))])
            end;
        false ->
            Nworkers = 8,
            Q = al_div(Nfuncs, Nworkers),
            R_1 = al_mod(Nfuncs, Nworkers),
            Id0 = xa_cmod_xcmid(Cmod),
            IdStep = 10000000,
            Tasks = xa_be_a64_par_split_tasks(Funcs, 0, Nworkers, Q, R_1, Id0, IdStep, Cmod, FnLblMap, DataMap, FastRaP, CheckP, nil),
            ResVec = pmap_vec(fun xa_be_a64_par_compile_packed_chunk/1, Tasks),
            NewId = (Id0 + ((Nworkers + 1) * IdStep)),
            xa_be_a64_par_merge_packed_res(ResVec, 0, Nworkers, Cmod, NewId, nil, xa_cmod_xcmsyms(Cmod), xa_cmod_xcmsymord(Cmod), xa_cmod_xcmstrs(Cmod), xa_cmod_xcmstrord(Cmod), xa_cmod_xcmbigs(Cmod), xa_cmod_xcmbigord(Cmod), xa_cmod_xcmquos(Cmod), xa_cmod_xcmdata(Cmod))
    end.

%% Partition top-level AST definitions into 8 parallel tasks with disjoint label-id and data-id ranges
%% for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline.
xa_be_a64_split_fused_chunks_loop(Items, K, Nworkers, Q, R, Id0, Cmodp, FnSigs, FnLblMap0, TopFn, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ck = (Q + case (K < R) of
    true -> 1;
    false -> 0
end),
            Pr = xa_be_a64_par_take_drop(Items, Ck, nil),
            Task = [K, (Id0 + ((K + 1) * 10000000)), ((K + 1) * 1000000), al_car(Pr), Cmodp, FnSigs, FnLblMap0, TopFn],
            xa_be_a64_split_fused_chunks_loop(al_cdr(Pr), (K + 1), Nworkers, Q, R, Id0, Cmodp, FnSigs, FnLblMap0, TopFn, [Task | Acc])
    end.

%% Run per-function AIR-H opt, H2L lowering, AIR-L opt, AArch64 codegen, and streaming assembly in one fused pass.
xa_be_a64_par_fused_chunk_loop(Hfuncs, DataKinds, FnLblMap, DataMap, Mod, Sst, LfnsRev) ->
    case (Hfuncs =:= nil orelse Hfuncs =:= []) of
        true -> [Mod, Sst, lists:reverse(LfnsRev)];
        false ->
            Afn1 = xa_air_opt_h_fn(al_car(Hfuncs)),
            Afn2 = xa_air_h2l_fn_with_data(Afn1, DataKinds),
            Afn3 = xa_air_opt_l_fn(Afn2),
            Res = xa_be_a64_compile_fn_opts(Afn3, FnLblMap, DataMap, Mod, nil, nil),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Nsst = xa_be_a64_stream_add_fn_ir(FnIr, 0, Sst),
                    xa_be_a64_par_fused_chunk_loop(al_cdr(Hfuncs), DataKinds, FnLblMap, DataMap, xa_be_a64_cmod_reset_code(NewMod), Nsst, [Afn3 | LfnsRev])
            end
    end.

%% Worker entry point for large programs (>=160 defs): lowers AST defs through AIR to a packed AArch64 chunk
%% and collects runtime shaker references, builtin closure refs, and JIT usage flags.
xa_be_a64_par_fused_chunk(Task) ->
    K = al_nth(0, Task),
    BaseId = al_nth(1, Task),
    BaseDid = al_nth(2, Task),
    ChunkDefs = al_nth(3, Task),
    Cmodp = al_nth(4, Task),
    FnSigs = al_nth(5, Task),
    FnLblMap0 = al_nth(6, Task),
    TopFn = al_nth(7, Task),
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
            Objpfx = ("_c" ++ (al_str(K) ++ "_")),
            FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs, FnLblMap0, Objpfx, 0),
            M0a = xa_be_a64_cmod_chunk_init(Cmodp, BaseId),
            M0 = xa_be_a64_cmod_set_data(M0a, xa_air_emit_lam_clos_loop(Hfuncs, FnLblMap, TopFn, FnLblMap0, xa_cmod_xcmdata(M0a))),
            Res = xa_be_a64_par_fused_chunk_loop(Hfuncs, DataKinds, FnLblMap, DataMap, M0, xa_be_a64_stream_new(0, nil), nil),
            Mf = al_nth(0, Res),
            Csst = al_nth(1, Res),
            Lfuncs = al_nth(2, Res),
            Chunk = xa_be_a64_stream_finish_chunk(Csst),
            LmodCh = xa_air_mk_mod("chunk", ChunkData, Lfuncs, nil),
            URefs = xa_air_rt_shake_scan_mod_fns(Lfuncs, nil),
            BcloRefs = xa_air_rt_collect_bclo_refs(LmodCh, Mf),
            UsesJitP = case xa_air_rt_any_jit_fn_p(Lfuncs) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xa_air_rt_any_jit_ref_p(URefs) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xa_air_rt_any_jit_ref_p(BcloRefs) end end,
            xa_air_ok([Chunk, Mf, URefs, BcloRefs, UsesJitP])
    end.

%% Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
xa_be_a64_par_merge_fused_res(ResVec, Idx, Nchunks, Cmod, NewId, ChunksRev, UrefsRev, BcloRefs, UsesJitP, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true -> xa_air_ok([lists:reverse(ChunksRev), xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data), lists:reverse(UrefsRev), BcloRefs, UsesJitP]);
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Ch = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Curefs = al_nth(2, Pl),
                    Cbclos = al_nth(3, Pl),
                    Cjit = al_nth(4, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_fused_res(ResVec, al_wrap((Idx + 1)), Nchunks, Cmod, NewId, [Ch | ChunksRev], xa_rev_prepend(Curefs, UrefsRev), xa_be_a64_merge_bclos(BcloRefs, Cbclos), case UsesJitP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Cjit end, xa_be_a64_par_merge_intern(Csymord, Syms), xa_append_fast(Csymord, Symord), xa_be_a64_par_merge_intern(Cstrord, Strs), xa_append_fast(Cstrord, Strord), xa_be_a64_par_merge_intern(Cbigord, Bigs), xa_append_fast(Cbigord, Bigord), xa_append_fast(Cquos, Quos), xa_append_fast(Cdata, Data))
            end
    end.

%% Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
xa_be_a64_compile_mod_par_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_a64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_a64_compile_mod_par(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP)
    end.

%% Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
xa_be_a64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_a64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_a64_compile_mod_loop_opts(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP, nil)
    end.

%% Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
xa_be_a64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP) ->
    xa_be_a64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, true, true).

%% Public entry point to verify and compile a standard AIR-L module to AArch64 IR lists.
xa_be_a64_compile_mod(AirLMod, FnLblMap, Cmod, FastRaP) ->
    xa_be_a64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, nil).

%% Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd
xa_be_a64_cmod_set_data(Mod, Dacc) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    xa_cmod_with_v(Mod, al_put(V, 13, Dacc)).

%% Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data.
xa_be_a64_cmod_reset_code(Mod) ->
    [nil | [nil | al_cdr(al_cdr(Mod))]].

%% Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms
xa_be_a64_x86data_to_a64_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Xs),
            Op = case (is_list(F) andalso F =/= []) of
                true -> al_car(F);
                false -> nil
            end,
            Nf = case is_number(Op) of
                true -> case Op of
                    0 -> [lbl, al_nth(1, F)];
                    46 -> [u64, al_nth(1, F)];
                    47 -> [addr, al_nth(1, F)];
                    48 -> [bytes, al_nth(1, F)];
                    49 -> [zeros, al_nth(1, F)];
                    50 -> [align8];
                    51 -> [align16];
                    _ -> error(("Unsupported x86 data opcode for A64: " ++ al_str(Op)))
                end;
                false -> F
            end,
            xa_be_a64_x86data_to_a64_loop(al_cdr(Xs), [Nf | Acc])
    end.

%% Concatenate a list of IR instruction lists in reverse accumulator order.
xa_be_a64_flatten_irs(Irs, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Acc;
        false -> xa_be_a64_flatten_irs(al_cdr(Irs), xa_rev_prepend(al_car(Irs), Acc))
    end.

%% Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad).
xa_be_a64_rt_str_data(Lbl, S) ->
    N = al_len(S),
    Aligned = xa_be_a64_align_up((17 + N), 8),
    Hdr = (16 + (Aligned * 256)),
    Pad = (Aligned - (16 + N)),
    [[lbl, Lbl], [u64, Hdr], [u64, N], [bytes, S], [zeros, Pad]].

%% Build static AArch64 data forms for an 8B-aligned NUL-terminated C string.
xa_be_a64_rt_cstr_data(Lbl, S) ->
    N = al_len(S),
    Pad = al_wrap((xa_be_a64_align_up((N + 1), 8) - N)),
    [[lbl, Lbl], [bytes, S], [zeros, Pad]].

%% Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins.
xa_be_a64_rt_bclo_data_loop(Refs, BcloTbl, Seen, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Clbl = al_car(Refs),
            case (not al_null(xa_sb_get(Clbl, Seen))) of
                true -> xa_be_a64_rt_bclo_data_loop(al_cdr(Refs), BcloTbl, Seen, Acc);
                false ->
                    Ent = xa_sb_get(Clbl, BcloTbl),
                    case (Ent =:= nil orelse Ent =:= []) of
                        true -> xa_be_a64_rt_bclo_data_loop(al_cdr(Refs), BcloTbl, xa_sb_put(Clbl, true, Seen), Acc);
                        false ->
                            Info = al_cdr(Ent),
                            Flbl = al_nth(0, Info),
                            Arity = al_nth(1, Info),
                            Acc1 = begin
                                _Th1 = Acc,
                                _Th2 = [[align8] | _Th1],
                                _Th3 = [[lbl, Clbl] | _Th2],
                                _Th4 = [[u64, 10272] | _Th3],
                                _Th5 = [[addr, Flbl] | _Th4],
                                _Th6 = [[u64, Arity] | _Th5],
                                _Th7 = [[u64, 0] | _Th6],
                                [[u64, 7] | _Th7]
                            end,
                            xa_be_a64_rt_bclo_data_loop(al_cdr(Refs), BcloTbl, xa_sb_put(Clbl, true, Seen), Acc1)
                    end
            end
    end.

%% Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels.
xa_be_a64_rt_data_strs() ->
    lists:reverse(xa_be_a64_flatten_irs([xa_be_a64_rt_str_data("a64_d_msg_bad_try", "xa-try expects a 0-arg closure\n"), xa_be_a64_rt_str_data("a64_d_msg_sb_try", "xa-try is not available inside a sandbox or another xa-try"), xa_be_a64_rt_str_data("a64_d_msg_bad_ret", "return-val outside catch-return\n"), xa_be_a64_rt_cstr_data("a64_fl_sbworker", "--sandbox-worker"), xa_be_a64_rt_cstr_data("a64_fl_gcsize", "--gc-size"), xa_be_a64_rt_cstr_data("a64_fl_gcthresh", "--gc-thresh"), xa_be_a64_rt_cstr_data("a64_fl_call", "--call"), xa_be_a64_rt_cstr_data("a64_fl_arg", "--arg"), xa_be_a64_rt_cstr_data("a64_fl_intarg", "--int-arg"), xa_be_a64_rt_cstr_data("a64_fl_args", "--args"), xa_be_a64_rt_cstr_data("a64_fl_filearg", "--file-arg"), xa_be_a64_rt_cstr_data("a64_fl_alnfilearg", "--aln-file-arg"), xa_be_a64_rt_cstr_data("a64_fl_out", "--out"), xa_be_a64_rt_cstr_data("a64_fl_outelf", "--out-elf"), xa_be_a64_rt_cstr_data("a64_fl_outelfhex", "--out-elf-hex"), xa_be_a64_rt_cstr_data("a64_fl_jitaln", "--jit-aln"), xa_be_a64_rt_cstr_data("a64_fl_bench", "--bench"), xa_be_a64_rt_cstr_data("a64_fl_gcstats", "--gc-stats"), xa_be_a64_rt_cstr_data("a64_fl_raw", "--raw"), xa_be_a64_rt_cstr_data("a64_fl_dashdash", "--"), xa_be_a64_rt_cstr_data("a64_cstr_xa_cli_main", "xa-cli-main"), xa_be_a64_rt_cstr_data("a64_msg_bench_pfx", "BENCH_MS="), xa_be_a64_rt_cstr_data("a64_msg_gccoll_pfx", "GC_COLLECTIONS="), xa_be_a64_rt_cstr_data("a64_msg_gc_minor", " MINOR="), xa_be_a64_rt_cstr_data("a64_msg_gc_major", " MAJOR="), xa_be_a64_rt_cstr_data("a64_msg_gc_alloc", " ALLOC_BYTES="), xa_be_a64_rt_cstr_data("a64_msg_gc_live", " LIVE_BYTES="), xa_be_a64_rt_cstr_data("a64_msg_dot", "."), xa_be_a64_rt_cstr_data("a64_msg_nl", "\n"), xa_be_a64_rt_cstr_data("a64_msg_bad_call", "Unknown --call function\n"), xa_be_a64_rt_cstr_data("a64_msg_bad_cli", "Invalid CLI option\n")], nil)).

%% Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
%% symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
xa_be_a64_rt_data_globals_base() ->
    [[align8], [lbl, "a64_static_roots_start"], [lbl, "rt_static_roots_start"], [lbl, "rt_val_t"], [u64, 7], [lbl, "rt_user_cli_list"], [u64, 7], [lbl, "rt_cli_call_args"], [u64, 7], [lbl, "rt_static_roots_end"], [lbl, "rt_cli_argc"], [u64, 0], [lbl, "rt_cli_argv"], [u64, 0], [lbl, "rt_cli_envp"], [u64, 0], [lbl, "rt_main_stk_limit"], [u64, 0], [lbl, "rt_const_frozen"], [u64, 0], [lbl, "rt_perm_lock"], [u64, 0], [lbl, "rt_perm_ptr"], [u64, 0], [lbl, "rt_perm_end"], [u64, 0], [lbl, "rt_sym_lock"], [u64, 0], [lbl, "rt_sym_buckets"], [zeros, 32768], [lbl, "rt_semi_size"], [u64, 33554432], [lbl, "rt_multicore_active"], [u64, 0], [lbl, "rt_node_id"], [u64, 0], [lbl, "rt_next_local_id"], [u64, 2], [lbl, "rt_actor_lock"], [u64, 0], [lbl, "rt_actor_buckets"], [zeros, 8192], [lbl, "rt_mon_fl_lock"], [u64, 0], [lbl, "rt_mon_freelist"], [u64, 0], [lbl, "rt_msg_slab_lock"], [u64, 0], [lbl, "rt_msg_slab_head"], [u64, 0], [lbl, "rt_msg_slab_cnt"], [u64, 0], [lbl, "rt_dead_thr_lock"], [u64, 0], [lbl, "rt_dead_thr_head"], [u64, 0], [lbl, "rt_pool_lock"], [u64, 0], [lbl, "rt_pool_inited"], [u64, 0], [lbl, "rt_pool_nworkers"], [u64, 0], [lbl, "rt_pool_wake_seq"], [u64, 0], [lbl, "rt_pool_l0_lock"], [u64, 0], [lbl, "rt_pool_l0_job"], [u64, 0], [lbl, "rt_pool_l0_gen"], [u64, 0], [lbl, "rt_pool_l0_done"], [u64, 0], [lbl, "rt_pool_l0_scratch"], [u64, 0], [lbl, "rt_pool_l0_inline_job"], [zeros, 2112], [lbl, "rt_pool_l1_lock"], [u64, 0], [lbl, "rt_pool_l1_job"], [u64, 0], [lbl, "rt_pool_l1_done"], [u64, 0], [lbl, "rt_pool_l1_helpers"], [u64, 0], [lbl, "rt_pool_l1_inline_job"], [zeros, 320], [lbl, "rt_pool_fut_lock"], [u64, 0], [lbl, "rt_pool_fut_ring"], [u64, 0], [lbl, "rt_pool_fut_head"], [u64, 0], [lbl, "rt_pool_fut_tail"], [u64, 0], [lbl, "rt_peer_lock"], [u64, 0], [lbl, "rt_peer_buckets"], [zeros, 2048], [lbl, "rt_listen_fd"], [u64, -1], [lbl, "rt_listen_port"], [u64, 0], [lbl, "rt_tcp_conn_cnt"], [u64, 0], [lbl, "rt_remote_pend"], [u64, 0], [lbl, "rt_cpend_next"], [u64, 0], [lbl, "rt_conn_pend"], [zeros, 2048], [lbl, "rt_hs_next"], [u64, 0], [lbl, "rt_hs_slots"], [zeros, 256], [lbl, "rt_ux_fd_lock"], [u64, 0], [lbl, "rt_ux_fd_generation"], [u64, 0], [lbl, "rt_unix_fd_tab"], [zeros, 32768], [lbl, "rt_opt_sbworker"], [u64, 0], [lbl, "a64_opt_call_cstr"], [u64, 0], [lbl, "a64_opt_out_cstr"], [u64, 0], [lbl, "a64_opt_outelf_cstr"], [u64, 0], [lbl, "a64_opt_outelfhex_cstr"], [u64, 0], [lbl, "a64_opt_jit_cstr"], [u64, 0], [lbl, "a64_opt_bench"], [u64, 0], [lbl, "a64_opt_gcstats"], [u64, 0], [lbl, "a64_opt_raw"], [u64, 0], [lbl, "a64_bench_t0"], [zeros, 16], [lbl, "a64_bench_t1"], [zeros, 16], [lbl, "rt_has_avx2_fma"], [u64, 1]].

%% Emit core runtime globals followed by an empty `rt_jit_symtab` terminator.
xa_be_a64_rt_data_globals() ->
    xa_append_fast(xa_be_a64_rt_data_globals_base(), [[lbl, "rt_jit_symtab"], [u64, 0], [u64, 0]]).

%% Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`.
xa_be_a64_rt_jsym_strs_loop(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false ->
            Cstr = xa_be_a64_rt_cstr_data((".La_jsym_" ++ al_str(Idx)), al_car(Syms)),
            xa_be_a64_rt_jsym_strs_loop(al_cdr(Syms), al_wrap((Idx + 1)), xa_rev_prepend(Cstr, Acc))
    end.

%% Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table.
xa_be_a64_rt_jsym_ents_loop(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse([[u64, 0] | [[u64, 0] | Acc]]);
        false ->
            Clbl = (".La_jsym_" ++ al_str(Idx)),
            xa_be_a64_rt_jsym_ents_loop(al_cdr(Syms), al_wrap((Idx + 1)), [[addr, al_car(Syms)] | [[addr, Clbl] | Acc]])
    end.

%% Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel.
xa_be_a64_rt_jit_symtab_data(Syms) ->
    S0 = xa_rev_prepend(xa_be_a64_rt_cstr_data(".La_jsym_arch", "__xa_arch_a64"), nil),
    S1 = lists:reverse(xa_be_a64_rt_jsym_strs_loop(Syms, 0, S0)),
    Hdr = [[align8], [lbl, "rt_jit_symtab"], [addr, ".La_jsym_arch"], [u64, 1]],
    Ents = xa_be_a64_rt_jsym_ents_loop(Syms, 0, nil),
    xa_append_fast(S1, xa_append_fast(Hdr, Ents)).

%% Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab).
xa_be_a64_rt_data_for_opts(BcloRefs, JitSyms) ->
    BcloData = case (BcloRefs =:= nil orelse BcloRefs =:= []) of
        true -> nil;
        false -> xa_be_a64_rt_bclo_data_loop(BcloRefs, xa_air_rt_bclo_table(), #{}, nil)
    end,
    SymtabData = case (JitSyms =:= nil orelse JitSyms =:= []) of
        true -> [[lbl, "rt_jit_symtab"], [u64, 0], [u64, 0]];
        false -> xa_be_a64_rt_jit_symtab_data(JitSyms)
    end,
    xa_append_fast([[align8], [lbl, "a64_str_t_raw"], [bytes, "t"], [zeros, 7], [lbl, "a64_str_ok_raw"], [bytes, "ok"], [zeros, 6], [lbl, "a64_str_err_raw"], [bytes, "err"], [zeros, 5], [lbl, "rt_str_empty"], [u64, 6160], [u64, 0], [u64, 0], [lbl, "rt_val_empty_str"], [u64, 7]], xa_append_fast(xa_be_a64_rt_data_strs(), xa_append_fast(xa_be_a64_rt_data_globals_base(), xa_append_fast(BcloData, SymtabData)))).

%% Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols.
xa_be_a64_rt_data_for(BcloRefs) ->
    xa_be_a64_rt_data_for_opts(BcloRefs, nil).

%% Assemble minimal static runtime `.data` forms with no extra builtin closures or JIT symbols.
xa_be_a64_rt_data() ->
    xa_be_a64_rt_data_for(nil).

%% Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
%% mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
xa_be_a64_tramp_start_ir() ->
    [[lbl, "a64_cstr_eq"], [movz, 2, 0, 0], [lbl, ".La_ceq_lp"], ['add-r', 16, 0, 2], ['ldr-b', 3, 16, 0], ['add-r', 16, 1, 2], ['ldr-b', 4, 16, 0], ['cmp-r', 3, 4], [bcond, "ne", ".La_ceq_no"], ['cmp-i', 3, 0], [bcond, "eq", ".La_ceq_yes"], ['add-i', 2, 2, 1], [b, ".La_ceq_lp"], [lbl, ".La_ceq_yes"], [movz, 0, 1, 0], [ret], [lbl, ".La_ceq_no"], [movz, 0, 0, 0], [ret], [lbl, "a64_write_cstr_raw"], [movz, 2, 0, 0], [lbl, ".La_wcr_lp"], ['add-r', 16, 1, 2], ['ldr-b', 3, 16, 0], ['cmp-i', 3, 0], [bcond, "eq", ".La_wcr_go"], ['add-i', 2, 2, 1], [b, ".La_wcr_lp"], [lbl, ".La_wcr_go"], [movz, 8, 64, 0], [svc, 0], [ret], [lbl, "a64_write_u64"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-i', 31, 31, 48], ['str-x', 0, 31, 0], ['mov-rr', 3, 29], [movz, 4, 10, 0], [movz, 5, 0, 0], [lbl, ".La_wu_lp"], [udiv, 6, 1, 4], [msub, 7, 6, 4, 1], ['add-i', 7, 7, 48], ['sub-i', 3, 3, 1], ['str-b', 7, 3, 0], ['add-i', 5, 5, 1], ['mov-rr', 1, 6], ['cmp-i', 1, 0], [bcond, "ne", ".La_wu_lp"], [lbl, ".La_wu_pad"], ['cmp-r', 5, 2], [bcond, "ge", ".La_wu_wr"], [movz, 7, 48, 0], ['sub-i', 3, 3, 1], ['str-b', 7, 3, 0], ['add-i', 5, 5, 1], [b, ".La_wu_pad"], [lbl, ".La_wu_wr"], ['ldr-x', 0, 31, 0], ['mov-rr', 1, 3], ['mov-rr', 2, 5], [movz, 8, 64, 0], [svc, 0], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret], [lbl, "_start"], ['ldr-x', 19, 31, 0], ['add-i', 20, 31, 8], ['adr-lbl', 16, "rt_cli_argc"], ['str-x', 19, 16, 0], ['adr-lbl', 16, "rt_cli_argv"], ['str-x', 20, 16, 0], ['add-i', 0, 19, 1], ['add-r-lsl', 0, 20, 0, 3], ['adr-lbl', 16, "rt_cli_envp"], ['str-x', 0, 16, 0], [movz, 21, 64, 1], [movz, 23, 0, 0], [movz, 22, 1, 0], [lbl, ".La_m4a_arg_lp"], ['cmp-r', 22, 19], [bcond, "ge", ".La_m4a_arg_dn"], ['add-r-lsl', 9, 20, 22, 3], ['ldr-x', 9, 9, 0], ['cmp-i', 9, 0], [bcond, "eq", ".La_m4a_arg_dn"], ['ldr-b', 0, 9, 0], ['cmp-i', 0, 45], [bcond, "ne", ".La_m4a_arg_nx"], ['ldr-b', 0, 9, 1], ['cmp-i', 0, 45], [bcond, "eq", ".La_m4a_arg_dd"], ['cmp-i', 0, 115], [bcond, "ne", ".La_m4a_arg_nx"], ['ldr-b', 0, 9, 2], ['cmp-i', 0, 0], [bcond, "eq", ".La_m4a_arg_sz"], [b, ".La_m4a_arg_nx"], [lbl, ".La_m4a_arg_dd"], ['ldr-b', 0, 9, 2], ['cmp-i', 0, 0], [bcond, "eq", ".La_m4a_arg_dn"], ['mov-rr', 0, 9], ['adr-lbl', 1, "a64_fl_sbworker"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_m4a_chk_gcsz"], [movz, 16, 1, 0], ['adr-lbl', 17, "rt_opt_sbworker"], ['str-x', 16, 17, 0], [b, ".La_m4a_arg_nx"], [lbl, ".La_m4a_chk_gcsz"], ['mov-rr', 0, 9], ['adr-lbl', 1, "a64_fl_gcsize"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "ne", ".La_m4a_arg_sz"], ['mov-rr', 0, 9], ['adr-lbl', 1, "a64_fl_gcthresh"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "ne", ".La_m4a_arg_sz"], [b, ".La_m4a_arg_nx"], [lbl, ".La_m4a_arg_sz"], ['add-i', 22, 22, 1], ['cmp-r', 22, 19], [bcond, "ge", ".La_m4a_arg_dn"], ['add-r-lsl', 9, 20, 22, 3], ['ldr-x', 9, 9, 0], ['cmp-i', 9, 0], [bcond, "eq", ".La_m4a_arg_dn"], [movz, 0, 0, 0], [movz, 1, 0, 0], [movz, 3, 10, 0], [movz, 4, 16384, 1], [lbl, ".La_m4a_num_lp"], ['add-r', 16, 9, 1], ['ldr-b', 2, 16, 0], ['cmp-i', 2, 48], [bcond, "lt", ".La_m4a_num_dn"], ['cmp-i', 2, 57], [bcond, "gt", ".La_m4a_num_dn"], ['cmp-i', 1, 18], [bcond, "lt", ".La_m4a_num_dig"], ['mov-rr', 0, 4], [b, ".La_m4a_num_nx"], [lbl, ".La_m4a_num_dig"], ['sub-i', 2, 2, 48], [mul, 0, 0, 3], ['add-r', 0, 0, 2], ['cmp-r', 0, 4], [bcond, "le", ".La_m4a_num_nx"], ['mov-rr', 0, 4], [lbl, ".La_m4a_num_nx"], ['add-i', 1, 1, 1], [b, ".La_m4a_num_lp"], [lbl, ".La_m4a_num_dn"], ['cmp-i', 1, 0], [bcond, "eq", ".La_m4a_arg_nx"], [movz, 3, 1, 1], ['cmp-r', 0, 3], [bcond, "cs", ".La_m4a_num_ok"], ['mov-rr', 0, 3], [lbl, ".La_m4a_num_ok"], ['add-i', 0, 0, 4095], ['and-bm', 21, 0, 52, 51], [movz, 23, 1, 0], [lbl, ".La_m4a_arg_nx"], ['add-i', 22, 22, 1], [b, ".La_m4a_arg_lp"], [lbl, ".La_m4a_arg_dn"], [movz, 0, 0, 0], [movz, 1, 2, 1], [movz, 2, 3, 0], [movz, 3, 34, 0], [movn, 4, 0, 0], [movz, 5, 0, 0], [movz, 8, 222, 0], [svc, 0], ['cmp-i', 0, 0], [bcond, "le", ".La_m4a_oom"], ['mov-rr', 28, 0], ['str-x', 28, 28, 0], ['msr-tpidr', 28], ['add-i12', 16, 28, 15], [movz, 17, 7, 0], ['str-x', 17, 16, 4040], [movz, 0, 0, 0], ['mov-rr', 1, 21], [movz, 2, 3, 0], [movz, 3, 34, 0], [movn, 4, 0, 0], [movz, 5, 0, 0], [movz, 8, 222, 0], [svc, 0], ['cmp-i', 0, 0], [bcond, "le", ".La_m4a_oom"], ['add-r', 1, 0, 21], ['str-x', 0, 28, 16], ['str-x', 1, 28, 24], ['str-x', 21, 28, 32], ['mov-rr', 27, 0], ['mov-rr', 26, 1], ['cmp-i', 23, 0], [bcond, "eq", ".La_m4a_semi_ok"], ['adr-lbl', 16, "rt_semi_size"], ['str-x', 21, 16, 0], [lbl, ".La_m4a_semi_ok"], ['mov-rr', 0, 31], ['sub-i12', 0, 0, 1536], ['str-x', 0, 28, 504], ['adr-lbl', 0, "rt_str_empty"], ['add-i', 0, 0, 2], ['adr-lbl', 16, "rt_val_empty_str"], ['str-x', 0, 16, 0], [movz, 29, 0, 0], [movz, 30, 0, 0], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-i', 31, 31, 48], [movz, 16, 4, 0], ['stur-x', 16, 29, -8], [movz, 16, 7, 0], ['stur-x', 16, 29, -16], ['stur-x', 16, 29, -24], ['stur-x', 16, 29, -32], ['stur-x', 16, 29, -40], [movz, 19, 7, 0], [movz, 20, 7, 0], [movz, 21, 7, 0], [movz, 22, 7, 0], [bl, "rt_sigaction_ign_pipe"], [bl, "rt_init_main_stk"], ['adr-lbl', 0, "a64_str_t_raw"], [movz, 1, 1, 0], [bl, "rt_intern_buf"], ['adr-lbl', 16, "rt_val_t"], ['str-x', 0, 16, 0], [bl, "xa_init_program"], [bl, "rt_freeze_const_globals"], [movz, 23, 1, 0], ['adr-lbl', 16, "rt_cli_argc"], ['ldr-x', 24, 16, 0], ['adr-lbl', 16, "rt_cli_argv"], ['ldr-x', 25, 16, 0], [lbl, ".La_cli_dd_find"], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_dd_done"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_dd_done"], ['adr-lbl', 1, "a64_fl_dashdash"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "ne", ".La_cli_dd_found"], ['add-i', 23, 23, 1], [b, ".La_cli_dd_find"], [lbl, ".La_cli_dd_found"], ['add-i', 23, 23, 1], ['sub-i', 24, 24, 1], [lbl, ".La_cli_dd_build"], ['cmp-r', 24, 23], [bcond, "lt", ".La_cli_dd_done"], ['add-r-lsl', 16, 25, 24, 3], ['ldr-x', 0, 16, 0], [bl, "rt_w1s_str_from_cstr"], ['adr-lbl', 16, "rt_user_cli_list"], ['ldr-x', 1, 16, 0], [bl, "rt_b_cons"], ['adr-lbl', 16, "rt_user_cli_list"], ['str-x', 0, 16, 0], ['sub-i', 24, 24, 1], [b, ".La_cli_dd_build"], [lbl, ".La_cli_dd_done"], ['adr-lbl', 16, "rt_opt_sbworker"], ['ldr-x', 16, 16, 0], ['cmp-i', 16, 0], [bcond, "eq", ".La_cli_sbw_done"], [bl, "rt_sandbox_worker_main"], [b, ".La_cli_exit0"], [lbl, ".La_cli_sbw_done"], ['adr-lbl', 0, "xa_exports_table"], ['adr-lbl', 1, "a64_cstr_xa_cli_main"], [bl, "rt_find_export"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_nocli"], [movz, 1, 0, 0], ['mov-rr', 2, 31], [bl, "rt_call_clo"], ['and-bm', 16, 0, 0, 2], ['cmp-i', 16, 0], [bcond, "ne", ".La_cli_exit0"], [movz, 16, 3, 0], [asrv, 0, 0, 16], [movz, 8, 94, 0], [svc, 0], [lbl, ".La_cli_nocli"], [movz, 23, 1, 0], ['adr-lbl', 16, "rt_cli_argc"], ['ldr-x', 24, 16, 0], ['adr-lbl', 16, "rt_cli_argv"], ['ldr-x', 25, 16, 0], [lbl, ".La_cli_fl_lp"], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_fl_dn"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_fl_dn"], ['adr-lbl', 1, "a64_fl_dashdash"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "ne", ".La_cli_fl_dn"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_gcstats"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_gcsz"], [movz, 16, 1, 0], ['adr-lbl', 17, "a64_opt_gcstats"], ['str-x', 16, 17, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_gcsz"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 9, 16, 0], ['ldr-b', 0, 9, 0], ['cmp-i', 0, 45], [bcond, "ne", ".La_cli_chk_raw"], ['ldr-b', 0, 9, 1], ['cmp-i', 0, 115], [bcond, "ne", ".La_cli_chk_gcsz2"], ['ldr-b', 0, 9, 2], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_skip_val"], [b, ".La_cli_chk_raw"], [lbl, ".La_cli_chk_gcsz2"], ['mov-rr', 0, 9], ['adr-lbl', 1, "a64_fl_gcsize"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "ne", ".La_cli_skip_val"], ['mov-rr', 0, 9], ['adr-lbl', 1, "a64_fl_gcthresh"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_raw"], [lbl, ".La_cli_skip_val"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_raw"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_raw"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_call"], [movz, 16, 1, 0], ['adr-lbl', 17, "a64_opt_raw"], ['str-x', 16, 17, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_call"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_call"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_arg"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 16, "a64_opt_call_cstr"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_arg"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_arg"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_iarg"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], [bl, "rt_w1s_str_from_cstr"], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 1, 16, 0], [bl, "rt_b_cons"], ['adr-lbl', 16, "rt_cli_call_args"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_iarg"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_intarg"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_args"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], [bl, "rt_w1s_str_from_cstr"], [bl, "rt_b_string_to_number"], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 1, 16, 0], [bl, "rt_b_cons"], ['adr-lbl', 16, "rt_cli_call_args"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_args"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_args"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_bench"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], [bl, "rt_w1s_str_from_cstr"], [bl, "rt_b_parse_lisp"], [bl, "rt_b_car"], ['stur-x', 0, 29, -32], [lbl, ".La_cli_args_lp"], ['ldur-x', 0, 29, -32], ['and-bm', 16, 0, 0, 2], ['cmp-i', 16, 1], [bcond, "ne", ".La_cli_fl_nx"], [bl, "rt_b_car"], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 1, 16, 0], [bl, "rt_b_cons"], ['adr-lbl', 16, "rt_cli_call_args"], ['str-x', 0, 16, 0], ['ldur-x', 0, 29, -32], [bl, "rt_b_cdr"], ['stur-x', 0, 29, -32], [b, ".La_cli_args_lp"], [lbl, ".La_cli_chk_bench"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_bench"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_filearg"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 9, 16, 0], [movz, 0, 0, 0], [movz, 1, 0, 0], [movz, 3, 10, 0], [lbl, ".La_cli_bn_lp"], ['add-r', 16, 9, 1], ['ldr-b', 2, 16, 0], ['cmp-i', 2, 0], [bcond, "eq", ".La_cli_bn_dn"], ['sub-i', 2, 2, 48], ['cmp-i', 2, 9], [bcond, "hi", ".La_cli_bad"], [mul, 0, 0, 3], ['add-r', 0, 0, 2], ['add-i', 1, 1, 1], ['cmp-i', 1, 12], [bcond, "hi", ".La_cli_bad"], [b, ".La_cli_bn_lp"], [lbl, ".La_cli_bn_dn"], ['cmp-i', 1, 0], [bcond, "eq", ".La_cli_bad"], ['adr-lbl', 16, "a64_opt_bench"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_filearg"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_filearg"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_alnfilearg"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], [bl, "rt_cli_file_arg"], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 1, 16, 0], [bl, "rt_b_cons"], ['adr-lbl', 16, "rt_cli_call_args"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_alnfilearg"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_alnfilearg"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_out"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], [bl, "rt_cli_aln_file_arg"], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 1, 16, 0], [bl, "rt_b_cons"], ['adr-lbl', 16, "rt_cli_call_args"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_out"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_out"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_outelf"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 16, "a64_opt_out_cstr"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_outelf"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_outelf"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_outelfhex"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 16, "a64_opt_outelf_cstr"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_outelfhex"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_outelfhex"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_jitaln"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 16, "a64_opt_outelfhex_cstr"], ['str-x', 0, 16, 0], [b, ".La_cli_fl_nx"], [lbl, ".La_cli_chk_jitaln"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 1, "a64_fl_jitaln"], [bl, "a64_cstr_eq"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_fl_nx"], ['add-i', 23, 23, 1], ['cmp-r', 23, 24], [bcond, "ge", ".La_cli_bad"], ['add-r-lsl', 16, 25, 23, 3], ['ldr-x', 0, 16, 0], ['adr-lbl', 16, "a64_opt_jit_cstr"], ['str-x', 0, 16, 0], [lbl, ".La_cli_fl_nx"], ['add-i', 23, 23, 1], [b, ".La_cli_fl_lp"], [lbl, ".La_cli_fl_dn"], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 0, 16, 0], [bl, "rt_b_reverse"], ['adr-lbl', 16, "rt_cli_call_args"], ['str-x', 0, 16, 0], ['adr-lbl', 16, "a64_opt_jit_cstr"], ['ldr-x', 0, 16, 0], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_chk_docall"], [bl, "rt_cli_aln_file_arg"], ['adr-lbl', 16, "a64_opt_call_cstr"], ['ldr-x', 1, 16, 0], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 2, 16, 0], [bl, "rt_w2s_jit_cli_exec"], ['stur-x', 0, 29, -24], ['adr-lbl', 16, "a64_opt_call_cstr"], ['ldr-x', 1, 16, 0], ['cmp-i', 1, 0], [bcond, "eq", ".La_cli_after_call"], [b, ".La_cli_print_res"], [lbl, ".La_cli_chk_docall"], ['adr-lbl', 16, "a64_opt_call_cstr"], ['ldr-x', 1, 16, 0], ['cmp-i', 1, 0], [bcond, "eq", ".La_cli_after_call"], ['adr-lbl', 0, "xa_exports_table"], [bl, "rt_find_export"], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_bad_call"], ['stur-x', 0, 29, -16], ['adr-lbl', 16, "a64_opt_bench"], ['ldr-x', 23, 16, 0], ['cmp-i', 23, 0], [bcond, "gt", ".La_cli_have_it"], [movz, 23, 1, 0], [lbl, ".La_cli_have_it"], ['mov-rr', 24, 23], ['adr-lbl', 16, "a64_opt_bench"], ['ldr-x', 0, 16, 0], ['cmp-i', 0, 0], [bcond, "le", ".La_cli_blp"], [movz, 0, 1, 0], ['adr-lbl', 1, "a64_bench_t0"], [movz, 8, 113, 0], [svc, 0], [lbl, ".La_cli_blp"], ['ldur-x', 0, 29, -16], ['adr-lbl', 16, "rt_cli_call_args"], ['ldr-x', 1, 16, 0], [bl, "rt_apply_list"], ['stur-x', 0, 29, -24], ['sub-i', 23, 23, 1], ['cmp-i', 23, 0], [bcond, "gt", ".La_cli_blp"], ['adr-lbl', 16, "a64_opt_bench"], ['ldr-x', 0, 16, 0], ['cmp-i', 0, 0], [bcond, "le", ".La_cli_print_res"], [movz, 0, 1, 0], ['adr-lbl', 1, "a64_bench_t1"], [movz, 8, 113, 0], [svc, 0], ['adr-lbl', 16, "a64_bench_t0"], ['adr-lbl', 17, "a64_bench_t1"], ['ldr-x', 0, 17, 0], ['ldr-x', 1, 16, 0], ['sub-r', 0, 0, 1], [movz, 2, 51712, 0], [movk, 2, 15258, 1], [mul, 0, 0, 2], ['ldr-x', 1, 17, 8], ['ldr-x', 2, 16, 8], ['sub-r', 1, 1, 2], ['add-r', 0, 0, 1], [movz, 2, 1000, 0], [mul, 1, 24, 2], [udiv, 0, 0, 1], [udiv, 23, 0, 2], [msub, 24, 23, 2, 0], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_bench_pfx"], [bl, "a64_write_cstr_raw"], [movz, 0, 2, 0], ['mov-rr', 1, 23], [movz, 2, 1, 0], [bl, "a64_write_u64"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_dot"], [bl, "a64_write_cstr_raw"], [movz, 0, 2, 0], ['mov-rr', 1, 24], [movz, 2, 3, 0], [bl, "a64_write_u64"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_nl"], [bl, "a64_write_cstr_raw"], [lbl, ".La_cli_print_res"], ['ldur-x', 0, 29, -24], ['adr-lbl', 16, "a64_opt_raw"], ['ldr-x', 1, 16, 0], ['adr-lbl', 16, "a64_opt_out_cstr"], ['ldr-x', 2, 16, 0], ['adr-lbl', 16, "a64_opt_outelf_cstr"], ['ldr-x', 3, 16, 0], ['adr-lbl', 16, "a64_opt_outelfhex_cstr"], ['ldr-x', 4, 16, 0], [bl, "rt_cli_emit_result"], [bl, "rt_w2s_jit_cli_cleanup"], [lbl, ".La_cli_after_call"], ['adr-lbl', 16, "a64_opt_gcstats"], ['ldr-x', 0, 16, 0], ['cmp-i', 0, 0], [bcond, "eq", ".La_cli_exit0"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_gccoll_pfx"], [bl, "a64_write_cstr_raw"], ['ldr-x', 1, 28, 144], ['ldr-x', 2, 28, 152], ['add-r', 1, 1, 2], [movz, 0, 2, 0], [movz, 2, 1, 0], [bl, "a64_write_u64"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_gc_minor"], [bl, "a64_write_cstr_raw"], [movz, 0, 2, 0], ['ldr-x', 1, 28, 144], [movz, 2, 1, 0], [bl, "a64_write_u64"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_gc_major"], [bl, "a64_write_cstr_raw"], [movz, 0, 2, 0], ['ldr-x', 1, 28, 152], [movz, 2, 1, 0], [bl, "a64_write_u64"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_gc_alloc"], [bl, "a64_write_cstr_raw"], ['ldr-x', 1, 28, 160], ['ldr-x', 2, 28, 16], ['sub-r', 3, 27, 2], ['add-r', 1, 1, 3], [movz, 0, 2, 0], [movz, 2, 1, 0], [bl, "a64_write_u64"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_gc_live"], [bl, "a64_write_cstr_raw"], [movz, 0, 2, 0], ['ldr-x', 1, 28, 168], [movz, 2, 1, 0], [bl, "a64_write_u64"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_nl"], [bl, "a64_write_cstr_raw"], [lbl, ".La_cli_exit0"], [movz, 0, 0, 0], [movz, 8, 94, 0], [svc, 0], [lbl, ".La_cli_bad_call"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_bad_call"], [bl, "a64_write_cstr_raw"], [movz, 0, 1, 0], [movz, 8, 94, 0], [svc, 0], [lbl, ".La_cli_bad"], [movz, 0, 2, 0], ['adr-lbl', 1, "a64_msg_bad_cli"], [bl, "a64_write_cstr_raw"], [movz, 0, 2, 0], [movz, 8, 94, 0], [svc, 0], [lbl, ".La_m4a_oom"], [movz, 0, 1, 0], [movz, 8, 94, 0], [svc, 0]].

%% Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
%% `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
xa_be_a64_tramp_core_ir() ->
    [[lbl, "rt_gc_entry"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-i', 31, 31, 48], [movz, 16, 4, 0], ['stur-x', 16, 29, -8], ['stur-x', 19, 29, -16], ['stur-x', 20, 29, -24], ['stur-x', 21, 29, -32], ['stur-x', 22, 29, -40], [bl, "rt_gc_run"], ['ldur-x', 19, 29, -16], ['ldur-x', 20, 29, -24], ['ldur-x', 21, 29, -32], ['ldur-x', 22, 29, -40], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret], [lbl, "rt_call_clo"], ['and-bm', 16, 0, 0, 2], ['cmp-i', 16, 4], [bcond, "ne", "rt_err_notfn"], ['ldur-x', 10, 0, 4], ['ldur-x', 11, 0, 12], ['cmn-i', 11, 1], [bcond, "ne", ".La_cclo_fixed"], ['mov-rr', 9, 0], ['mov-rr', 0, 1], ['mov-rr', 1, 2], [br, 10], [lbl, ".La_cclo_fixed"], ['cmp-r', 1, 11], [bcond, "ne", "rt_err_arity_clo"], ['mov-rr', 9, 0], ['cmp-i', 1, 8], [bcond, "le", ".La_cclo_regs"], ['sub-i', 12, 1, 8], ['cmp-i', 12, 1024], [bcond, "hi", "rt_err_arity"], ['str-x', 12, 28, 200], ['add-i', 13, 28, 512], ['add-i', 14, 2, 64], [movz, 15, 0, 0], [lbl, ".La_cclo_xloop"], ['cmp-r', 15, 12], [bcond, "cs", ".La_cclo_regs"], ['add-r-lsl', 16, 14, 15, 3], ['ldr-x', 17, 16, 0], ['add-r-lsl', 16, 13, 15, 3], ['str-x', 17, 16, 0], ['add-i', 15, 15, 1], [b, ".La_cclo_xloop"], [lbl, ".La_cclo_regs"], ['mov-rr', 12, 2], ['mov-rr', 13, 1], ['cmp-i', 13, 1], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 0, 12, 0], ['cmp-i', 13, 2], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 1, 12, 8], ['cmp-i', 13, 3], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 2, 12, 16], ['cmp-i', 13, 4], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 3, 12, 24], ['cmp-i', 13, 5], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 4, 12, 32], ['cmp-i', 13, 6], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 5, 12, 40], ['cmp-i', 13, 7], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 6, 12, 48], ['cmp-i', 13, 8], [bcond, "lt", ".La_cclo_go"], ['ldr-x', 7, 12, 56], [lbl, ".La_cclo_go"], [br, 10], [lbl, "rt_call_clo_vec"], ['and-bm', 16, 0, 0, 2], ['cmp-i', 16, 4], [bcond, "ne", "rt_err_notfn"], ['and-bm', 16, 1, 0, 2], ['cmp-i', 16, 5], [bcond, "ne", "rt_err_not_vec"], ['ldur-x', 16, 1, -5], ['and-bm', 16, 16, 61, 4], ['cmp-i', 16, 104], [bcond, "ne", "rt_err_not_vec"], ['ldur-x', 10, 0, 4], ['ldur-x', 11, 0, 12], ['ldur-x', 12, 1, 3], ['add-i', 13, 1, 11], ['cmp-i', 12, 1032], [bcond, "hi", "rt_err_arity"], ['cmn-i', 11, 1], [bcond, "eq", ".La_ccv_var"], ['cmp-r', 12, 11], [bcond, "ne", ".La_ccv_arerr"], ['mov-rr', 9, 0], ['cmp-i', 12, 8], [bcond, "le", ".La_ccv_regs"], ['sub-i', 14, 12, 8], ['str-x', 14, 28, 200], ['add-i', 15, 28, 512], ['add-i', 16, 13, 64], [movz, 17, 0, 0], [lbl, ".La_ccv_xlp"], ['cmp-r', 17, 14], [bcond, "cs", ".La_ccv_regs"], ['add-r-lsl', 0, 16, 17, 3], ['ldr-x', 1, 0, 0], ['add-r-lsl', 0, 15, 17, 3], ['str-x', 1, 0, 0], ['add-i', 17, 17, 1], [b, ".La_ccv_xlp"], [lbl, ".La_ccv_regs"], ['cmp-i', 12, 1], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 0, 13, 0], ['cmp-i', 12, 2], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 1, 13, 8], ['cmp-i', 12, 3], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 2, 13, 16], ['cmp-i', 12, 4], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 3, 13, 24], ['cmp-i', 12, 5], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 4, 13, 32], ['cmp-i', 12, 6], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 5, 13, 40], ['cmp-i', 12, 7], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 6, 13, 48], ['cmp-i', 12, 8], [bcond, "lt", ".La_ccv_go"], ['ldr-x', 7, 13, 56], [lbl, ".La_ccv_go"], [br, 10], [lbl, ".La_ccv_arerr"], ['mov-rr', 1, 12], [b, "rt_err_arity_clo"], [lbl, ".La_ccv_var"], ['orr-bm', 14, 12, 0, 0], ['add-i', 15, 14, 1], [movz, 16, 3, 0], [lslv, 15, 15, 16], ['ldr-x', 16, 28, 504], ['cmp-i', 16, 0], [bcond, "eq", ".La_ccv_stk_ok"], ['add-i', 16, 16, 16], ['add-r', 16, 16, 15], ['cmp-sp', 31, 16], [bcond, "ls", "rt_sb_stack_err"], [lbl, ".La_ccv_stk_ok"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-ext', 31, 31, 15], ['stur-x', 14, 29, -8], [movz, 16, 7, 0], ['stur-x', 16, 29, -16], [movz, 15, 0, 0], [lbl, ".La_ccv_vlp"], ['cmp-r', 15, 12], [bcond, "cs", ".La_ccv_vcall"], ['add-r-lsl', 16, 13, 15, 3], ['ldr-x', 17, 16, 0], [movz, 16, 3, 0], [lslv, 16, 15, 16], ['add-ext', 16, 31, 16], ['str-x', 17, 16, 0], ['add-i', 15, 15, 1], [b, ".La_ccv_vlp"], [lbl, ".La_ccv_vcall"], ['mov-rr', 9, 0], ['mov-rr', 0, 12], ['mov-rr', 1, 31], [blr, 10], ['ldr-x', 16, 28, 224], ['cmp-r', 16, 29], [bcond, "ne", ".La_ccv_nomv"], ['ldr-x', 16, 29, 0], ['str-x', 16, 28, 224], [lbl, ".La_ccv_nomv"], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret], [lbl, "rt_clone_thread"], ['and-bm', 2, 2, 60, 59], ['sub-i', 9, 2, 32], ['str-x', 0, 9, 0], ['str-x', 1, 9, 8], ['str-x', 3, 9, 16], ['str-x', 31, 9, 24], [movz, 0, 3840, 0], [movk, 0, 5, 1], ['mov-rr', 1, 9], [movz, 2, 0, 0], [movz, 3, 0, 0], [movz, 4, 0, 0], [movz, 8, 220, 0], [svc, 0], ['cmp-i', 0, 0], [bcond, "eq", ".La_clone_child"], [ret], [lbl, ".La_clone_child"], ['ldr-x', 9, 31, 0], ['ldr-x', 0, 31, 8], ['ldr-x', 28, 31, 16], ['add-i', 31, 31, 32], ['msr-tpidr', 28], ['str-x', 28, 28, 0], [movz, 29, 0, 0], [movz, 19, 7, 0], [movz, 20, 7, 0], [movz, 21, 7, 0], [movz, 22, 7, 0], ['ldr-x', 27, 28, 16], ['ldr-x', 26, 28, 24], ['ldr-x', 16, 28, 504], ['cmp-i', 16, 0], [bcond, "ne", ".La_clone_sg_ok"], ['sub-i12', 16, 31, 64], ['str-x', 16, 28, 504], [lbl, ".La_clone_sg_ok"], [blr, 9], [movz, 0, 0, 0], [movz, 8, 93, 0], [svc, 0]].

%% Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
%% `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
xa_be_a64_tramp_try_ir() ->
    [[lbl, "rt_b_xa_try"], ['ldr-x', 16, 28, 320], ['cmp-i', 16, 0], [bcond, "ne", ".La_try_nested_err"], ['and-bm', 16, 0, 0, 2], ['cmp-i', 16, 4], [bcond, "ne", ".La_try_notfn"], ['ldr-x', 16, 28, 504], ['cmp-sp', 31, 16], [bcond, "ls", "rt_sb_stack_err"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-i', 31, 31, 240], [movz, 16, 6, 0], ['stur-x', 16, 29, -8], ['stur-x', 19, 29, -16], ['stur-x', 20, 29, -24], ['stur-x', 21, 29, -32], ['stur-x', 22, 29, -40], ['stur-x', 0, 29, -48], [movz, 16, 7, 0], ['stur-x', 16, 29, -56], ['stur-x', 23, 29, -64], ['stur-x', 24, 29, -72], ['stur-x', 25, 29, -80], ['stur-d', 8, 29, -88], ['stur-d', 9, 29, -96], ['stur-d', 10, 29, -104], ['stur-d', 11, 29, -112], ['stur-d', 12, 29, -120], ['stur-d', 13, 29, -128], ['stur-d', 14, 29, -136], ['stur-d', 15, 29, -144], ['ldr-x', 16, 28, 320], ['stur-x', 16, 29, -152], ['ldr-x', 16, 28, 344], ['stur-x', 16, 29, -160], ['ldr-x', 16, 28, 352], ['stur-x', 16, 29, -168], ['ldr-x', 16, 28, 360], ['stur-x', 16, 29, -176], ['ldr-x', 16, 28, 376], ['stur-x', 16, 29, -184], ['ldr-x', 16, 28, 384], ['stur-x', 16, 29, -192], ['ldr-x', 16, 28, 392], ['stur-x', 16, 29, -200], ['ldr-x', 16, 28, 208], ['stur-x', 16, 29, -208], ['ldr-x', 16, 28, 224], ['stur-x', 16, 29, -216], ['ldr-x', 16, 28, 504], ['stur-x', 16, 29, -224], ['add-i12', 16, 28, 15], ['ldr-x', 16, 16, 4056], ['stur-x', 16, 29, -232], ['ldr-x', 9, 28, 208], ['cmp-i', 9, 0], [bcond, "eq", ".La_try_cb_zero"], ['add-i', 10, 9, 32], ['add-i12', 11, 28, 15], ['add-i', 11, 11, 1952], ['cmp-r', 10, 11], [bcond, "ne", ".La_try_cb_nj"], ['add-i12', 10, 28, 16], ['add-i', 10, 10, 1088], [b, ".La_try_cb_push"], [lbl, ".La_try_cb_nj"], ['add-i12', 11, 28, 17], ['cmp-r', 10, 11], [bcond, "cs", "rt_err_catch_depth"], [b, ".La_try_cb_push"], [lbl, ".La_try_cb_zero"], ['add-i12', 10, 28, 2], ['add-i', 10, 10, 512], [lbl, ".La_try_cb_push"], ['str-x', 9, 10, 0], ['str-x', 29, 10, 8], ['mov-rr', 16, 31], ['str-x', 16, 10, 16], ['adr-lbl', 16, "rt_bad_ret"], ['str-x', 16, 10, 24], ['str-x', 10, 28, 208], ['str-x', 29, 28, 344], ['mov-rr', 16, 31], ['str-x', 16, 28, 352], ['adr-lbl', 16, "rt_try_catch"], ['str-x', 16, 28, 360], ['str-x', 23, 28, 376], ['str-x', 24, 28, 384], ['str-x', 25, 28, 392], ['sub-i12', 16, 31, 256], ['mov-rr', 17, 31], ['cmp-r', 16, 17], [bcond, "cc", ".La_try_nw"], [movz, 16, 0, 0], [lbl, ".La_try_nw"], ['ldr-x', 17, 28, 504], ['cmp-i', 17, 0], [bcond, "eq", ".La_try_fok"], ['cmp-r', 16, 17], [bcond, "cs", ".La_try_fok"], ['mov-rr', 16, 17], [lbl, ".La_try_fok"], ['str-x', 16, 28, 504], [movz, 16, 3, 0], ['str-x', 16, 28, 320], ['ldur-x', 0, 29, -48], [movz, 1, 0, 0], ['mov-rr', 2, 31], [bl, "rt_call_clo"], ['stur-x', 0, 29, -48], ['ldur-x', 16, 29, -152], ['str-x', 16, 28, 320], ['ldur-x', 16, 29, -160], ['str-x', 16, 28, 344], ['ldur-x', 16, 29, -168], ['str-x', 16, 28, 352], ['ldur-x', 16, 29, -176], ['str-x', 16, 28, 360], ['ldur-x', 16, 29, -184], ['str-x', 16, 28, 376], ['ldur-x', 16, 29, -192], ['str-x', 16, 28, 384], ['ldur-x', 16, 29, -200], ['str-x', 16, 28, 392], ['ldur-x', 16, 29, -208], ['str-x', 16, 28, 208], ['ldur-x', 16, 29, -216], ['str-x', 16, 28, 224], ['ldur-x', 16, 29, -224], ['str-x', 16, 28, 504], ['str-x', 31, 28, 200], ['adr-lbl', 0, "a64_str_ok_raw"], [movz, 1, 2, 0], [bl, "rt_intern_buf"], ['stur-x', 0, 29, -56], [b, ".La_try_mkvec"], [lbl, "rt_try_catch"], ['ldr-x', 29, 28, 344], ['ldr-x', 16, 28, 352], ['mov-rr', 31, 16], ['stur-x', 0, 29, -48], ['ldur-x', 16, 29, -152], ['str-x', 16, 28, 320], ['ldur-x', 16, 29, -160], ['str-x', 16, 28, 344], ['ldur-x', 16, 29, -168], ['str-x', 16, 28, 352], ['ldur-x', 16, 29, -176], ['str-x', 16, 28, 360], ['ldur-x', 16, 29, -184], ['str-x', 16, 28, 376], ['ldur-x', 16, 29, -192], ['str-x', 16, 28, 384], ['ldur-x', 16, 29, -200], ['str-x', 16, 28, 392], ['ldur-x', 16, 29, -208], ['str-x', 16, 28, 208], ['ldur-x', 16, 29, -216], ['str-x', 16, 28, 224], ['ldur-x', 16, 29, -224], ['str-x', 16, 28, 504], ['str-x', 31, 28, 200], ['add-i12', 16, 28, 15], ['ldr-x', 16, 16, 4056], ['ldur-x', 17, 29, -232], ['cmp-r', 16, 17], [bcond, "ls", ".La_try_noar"], ['mov-rr', 0, 29], [movz, 1, 0, 0], [bl, "rt_arena_unwind_to"], [lbl, ".La_try_noar"], ['adr-lbl', 0, "a64_str_err_raw"], [movz, 1, 3, 0], [bl, "rt_intern_buf"], ['stur-x', 0, 29, -56], [lbl, ".La_try_mkvec"], [movz, 0, 2, 0], ['sub-i', 1, 29, 56], [bl, "rt_b_vec"], ['ldur-x', 19, 29, -16], ['ldur-x', 20, 29, -24], ['ldur-x', 21, 29, -32], ['ldur-x', 22, 29, -40], ['ldur-x', 23, 29, -64], ['ldur-x', 24, 29, -72], ['ldur-x', 25, 29, -80], ['ldur-d', 8, 29, -88], ['ldur-d', 9, 29, -96], ['ldur-d', 10, 29, -104], ['ldur-d', 11, 29, -112], ['ldur-d', 12, 29, -120], ['ldur-d', 13, 29, -128], ['ldur-d', 14, 29, -136], ['ldur-d', 15, 29, -144], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret], [lbl, ".La_try_notfn"], ['adr-lbl', 0, "a64_d_msg_bad_try"], ['add-i', 0, 0, 2], [b, "rt_fatal_str"], [lbl, ".La_try_nested_err"], ['adr-lbl', 0, "a64_d_msg_sb_try"], ['add-i', 0, 0, 2], [b, "rt_fatal_str"], [lbl, "rt_bad_ret"], ['adr-lbl', 0, "a64_d_msg_bad_ret"], ['add-i', 0, 0, 2], [b, "rt_fatal_str"], [lbl, "rt_unwind_return"], ['ldr-x', 9, 28, 208], ['cmp-i', 9, 0], [bcond, "eq", "rt_bad_ret"], ['add-i12', 16, 28, 15], ['ldr-x', 16, 16, 4056], ['cmp-i', 16, 0], [bcond, "eq", ".La_ur_noarena"], ['stp-pre', 0, 9, 31, -2], ['ldr-x', 0, 9, 8], ['mov-rr', 1, 9], [bl, "rt_arena_unwind_to"], ['ldp-post', 0, 9, 31, 2], [lbl, ".La_ur_noarena"], ['ldr-x', 10, 9, 0], ['str-x', 10, 28, 208], ['ldr-x', 29, 9, 8], ['ldr-x', 16, 9, 16], ['mov-rr', 31, 16], ['str-x', 31, 28, 224], ['ldr-x', 16, 9, 24], [br, 16]].

%% Emit AArch64 JIT/sandbox invocation and unwind trampolines: `rt_jit_invoke_tramp` (raw + sandboxed modes
%% with fuel/memory/stack isolation), `rt_sb_catch_a64`, and `rt_sb_longjmp`.
xa_be_a64_tramp_sb_ir() ->
    [[lbl, "rt_jit_invoke_tramp"], ['cmp-i', 3, 0], [bcond, "ne", ".La_jit_sb"], ['mov-rr', 9, 0], ['mov-rr', 13, 1], ['mov-rr', 12, 2], ['cmp-i', 13, 8], [bcond, "le", ".La_jit0_regs"], ['sub-i', 14, 13, 8], ['cmp-i', 14, 1024], [bcond, "hi", "rt_err_arity"], ['str-x', 14, 28, 200], ['add-i', 15, 28, 512], ['add-i', 16, 12, 64], [movz, 17, 0, 0], [lbl, ".La_jit0_xlp"], ['cmp-r', 17, 14], [bcond, "cs", ".La_jit0_regs"], ['add-r-lsl', 0, 16, 17, 3], ['ldr-x', 1, 0, 0], ['add-r-lsl', 0, 15, 17, 3], ['str-x', 1, 0, 0], ['add-i', 17, 17, 1], [b, ".La_jit0_xlp"], [lbl, ".La_jit0_regs"], ['cmp-i', 13, 1], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 0, 12, 0], ['cmp-i', 13, 2], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 1, 12, 8], ['cmp-i', 13, 3], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 2, 12, 16], ['cmp-i', 13, 4], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 3, 12, 24], ['cmp-i', 13, 5], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 4, 12, 32], ['cmp-i', 13, 6], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 5, 12, 40], ['cmp-i', 13, 7], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 6, 12, 48], ['cmp-i', 13, 8], [bcond, "lt", ".La_jit0_go"], ['ldr-x', 7, 12, 56], [lbl, ".La_jit0_go"], [br, 9], [lbl, ".La_jit_sb"], ['ldr-x', 16, 28, 504], ['cmp-sp', 31, 16], [bcond, "ls", "rt_sb_stack_err"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-i', 31, 31, 336], [movz, 16, 6, 0], ['stur-x', 16, 29, -8], ['stur-x', 19, 29, -16], ['stur-x', 20, 29, -24], ['stur-x', 21, 29, -32], ['stur-x', 22, 29, -40], [movz, 16, 7, 0], ['stur-x', 16, 29, -48], ['stur-x', 16, 29, -56], ['stur-x', 23, 29, -64], ['stur-x', 24, 29, -72], ['stur-x', 25, 29, -80], ['stur-d', 8, 29, -88], ['stur-d', 9, 29, -96], ['stur-d', 10, 29, -104], ['stur-d', 11, 29, -112], ['stur-d', 12, 29, -120], ['stur-d', 13, 29, -128], ['stur-d', 14, 29, -136], ['stur-d', 15, 29, -144], ['ldr-x', 16, 28, 320], ['stur-x', 16, 29, -152], ['ldr-x', 16, 28, 344], ['stur-x', 16, 29, -160], ['ldr-x', 16, 28, 352], ['stur-x', 16, 29, -168], ['ldr-x', 16, 28, 360], ['stur-x', 16, 29, -176], ['ldr-x', 16, 28, 376], ['stur-x', 16, 29, -184], ['ldr-x', 16, 28, 384], ['stur-x', 16, 29, -192], ['ldr-x', 16, 28, 392], ['stur-x', 16, 29, -200], ['ldr-x', 16, 28, 208], ['stur-x', 16, 29, -208], ['ldr-x', 16, 28, 224], ['stur-x', 16, 29, -216], ['ldr-x', 16, 28, 496], ['stur-x', 16, 29, -224], ['ldr-x', 16, 28, 504], ['stur-x', 16, 29, -232], ['add-i12', 16, 28, 15], ['ldr-x', 16, 16, 4056], ['stur-x', 16, 29, -240], ['ldr-x', 16, 28, 368], ['stur-x', 16, 29, -248], ['str-x', 0, 31, 0], ['str-x', 1, 31, 8], ['str-x', 2, 31, 16], ['str-x', 3, 31, 24], ['ldr-x', 16, 28, 408], ['str-x', 16, 31, 32], ['ldr-x', 16, 28, 416], ['str-x', 16, 31, 40], ['ldr-x', 16, 28, 424], ['str-x', 16, 31, 48], ['str-x', 4, 31, 56], ['str-x', 5, 31, 64], ['str-x', 6, 31, 72], ['ldr-x', 9, 28, 208], ['cmp-i', 9, 0], [bcond, "eq", ".La_jit_cb_zero"], ['add-i', 10, 9, 32], ['add-i12', 11, 28, 15], ['add-i', 11, 11, 1952], ['cmp-r', 10, 11], [bcond, "cs", "rt_err_catch_depth"], [b, ".La_jit_cb_push"], [lbl, ".La_jit_cb_zero"], ['add-i12', 10, 28, 2], ['add-i', 10, 10, 512], [lbl, ".La_jit_cb_push"], ['str-x', 9, 10, 0], ['str-x', 29, 10, 8], ['mov-rr', 16, 31], ['str-x', 16, 10, 16], ['adr-lbl', 16, "rt_bad_ret"], ['str-x', 16, 10, 24], ['str-x', 10, 28, 208], ['str-x', 29, 28, 344], ['mov-rr', 16, 31], ['str-x', 16, 28, 352], ['adr-lbl', 16, "rt_sb_catch_a64"], ['str-x', 16, 28, 360], ['str-x', 23, 28, 376], ['str-x', 24, 28, 384], ['str-x', 25, 28, 392], ['ldr-x', 16, 31, 56], ['str-x', 16, 28, 328], ['ldr-x', 16, 31, 64], ['str-x', 16, 28, 336], ['ldr-x', 16, 31, 72], ['str-x', 16, 28, 496], ['ldr-x', 16, 31, 24], ['str-x', 16, 28, 320], ['cmp-i', 16, 2], [bcond, "ne", ".La_jit_no_m2"], ['str-x', 27, 28, 408], ['str-x', 26, 28, 368], ['str-x', 31, 28, 416], ['str-x', 31, 28, 424], ['ldr-x', 16, 31, 64], ['add-r', 17, 27, 16], ['cmp-r', 17, 27], [bcond, "cc", ".La_jit_no_m2"], ['cmp-r', 17, 26], [bcond, "cs", ".La_jit_no_m2"], ['mov-rr', 26, 17], [lbl, ".La_jit_no_m2"], ['ldr-x', 9, 31, 0], ['ldr-x', 13, 31, 8], ['ldr-x', 12, 31, 16], ['add-i12', 16, 28, 15], ['ldr-x', 16, 16, 4032], ['cmp-i', 16, 0], [bcond, "eq", ".La_jit_nosbstk"], ['str-x', 16, 28, 504], [movz, 17, 65520, 0], [movk, 17, 253, 1], ['add-r', 16, 16, 17], ['mov-rr', 31, 16], [b, ".La_jit_stk_ok"], [lbl, ".La_jit_nosbstk"], ['mov-rr', 16, 31], ['sub-i12', 16, 16, 256], ['cmp-sp', 31, 16], [bcond, "hi", ".La_jit_nw"], [movz, 16, 0, 0], [lbl, ".La_jit_nw"], ['ldr-x', 17, 28, 504], ['cmp-i', 17, 0], [bcond, "eq", ".La_jit_set_sg"], ['cmp-r', 16, 17], [bcond, "ls", ".La_jit_stk_ok"], [lbl, ".La_jit_set_sg"], ['str-x', 16, 28, 504], [lbl, ".La_jit_stk_ok"], ['cmp-i', 13, 8], [bcond, "le", ".La_jit_regs"], ['sub-i', 14, 13, 8], ['cmp-i', 14, 1024], [bcond, "hi", "rt_err_arity"], ['str-x', 14, 28, 200], ['add-i', 15, 28, 512], ['add-i', 16, 12, 64], [movz, 17, 0, 0], [lbl, ".La_jit_xlp"], ['cmp-r', 17, 14], [bcond, "cs", ".La_jit_regs"], ['add-r-lsl', 0, 16, 17, 3], ['ldr-x', 1, 0, 0], ['add-r-lsl', 0, 15, 17, 3], ['str-x', 1, 0, 0], ['add-i', 17, 17, 1], [b, ".La_jit_xlp"], [lbl, ".La_jit_regs"], ['cmp-i', 13, 1], [bcond, "lt", ".La_jit_go"], ['ldr-x', 0, 12, 0], ['cmp-i', 13, 2], [bcond, "lt", ".La_jit_go"], ['ldr-x', 1, 12, 8], ['cmp-i', 13, 3], [bcond, "lt", ".La_jit_go"], ['ldr-x', 2, 12, 16], ['cmp-i', 13, 4], [bcond, "lt", ".La_jit_go"], ['ldr-x', 3, 12, 24], ['cmp-i', 13, 5], [bcond, "lt", ".La_jit_go"], ['ldr-x', 4, 12, 32], ['cmp-i', 13, 6], [bcond, "lt", ".La_jit_go"], ['ldr-x', 5, 12, 40], ['cmp-i', 13, 7], [bcond, "lt", ".La_jit_go"], ['ldr-x', 6, 12, 48], ['cmp-i', 13, 8], [bcond, "lt", ".La_jit_go"], ['ldr-x', 7, 12, 56], [lbl, ".La_jit_go"], [blr, 9], ['ldr-x', 16, 28, 352], ['mov-rr', 31, 16], ['stur-x', 0, 29, -48], ['ldr-x', 16, 31, 24], ['cmp-i', 16, 2], [bcond, "ne", ".La_jit_n2"], ['ldr-x', 16, 28, 368], ['cmp-i', 16, 0], [bcond, "eq", ".La_jit_n2"], ['mov-rr', 26, 16], [lbl, ".La_jit_n2"], ['ldur-x', 16, 29, -152], ['str-x', 16, 28, 320], ['ldur-x', 16, 29, -160], ['str-x', 16, 28, 344], ['ldur-x', 16, 29, -168], ['str-x', 16, 28, 352], ['ldur-x', 16, 29, -176], ['str-x', 16, 28, 360], ['ldur-x', 16, 29, -184], ['str-x', 16, 28, 376], ['ldur-x', 16, 29, -192], ['str-x', 16, 28, 384], ['ldur-x', 16, 29, -200], ['str-x', 16, 28, 392], ['ldur-x', 16, 29, -208], ['str-x', 16, 28, 208], ['ldur-x', 16, 29, -216], ['str-x', 16, 28, 224], ['ldur-x', 16, 29, -224], ['str-x', 16, 28, 496], ['ldur-x', 16, 29, -232], ['str-x', 16, 28, 504], ['ldur-x', 16, 29, -248], ['str-x', 16, 28, 368], ['str-x', 31, 28, 200], ['add-i12', 16, 28, 15], ['ldr-x', 16, 16, 4056], ['ldur-x', 17, 29, -240], ['cmp-r', 16, 17], [bcond, "ls", ".La_jit_noar1"], ['ldur-x', 0, 29, -240], [movz, 1, 0, 0], [bl, "rt_arena_unwind_to_depth"], [lbl, ".La_jit_noar1"], ['adr-lbl', 0, "a64_str_ok_raw"], [movz, 1, 2, 0], [bl, "rt_intern_buf"], ['stur-x', 0, 29, -56], [b, ".La_jit_mkvec"], [lbl, "rt_sb_catch_a64"], ['stur-x', 0, 29, -48], ['ldr-x', 16, 31, 24], ['cmp-i', 16, 2], [bcond, "ne", ".La_jit_c2"], ['ldr-x', 16, 28, 368], ['cmp-i', 16, 0], [bcond, "eq", ".La_jit_c2"], ['mov-rr', 26, 16], [lbl, ".La_jit_c2"], ['ldur-x', 16, 29, -152], ['str-x', 16, 28, 320], ['ldur-x', 16, 29, -160], ['str-x', 16, 28, 344], ['ldur-x', 16, 29, -168], ['str-x', 16, 28, 352], ['ldur-x', 16, 29, -176], ['str-x', 16, 28, 360], ['ldur-x', 16, 29, -184], ['str-x', 16, 28, 376], ['ldur-x', 16, 29, -192], ['str-x', 16, 28, 384], ['ldur-x', 16, 29, -200], ['str-x', 16, 28, 392], ['ldur-x', 16, 29, -208], ['str-x', 16, 28, 208], ['ldur-x', 16, 29, -216], ['str-x', 16, 28, 224], ['ldur-x', 16, 29, -224], ['str-x', 16, 28, 496], ['ldur-x', 16, 29, -232], ['str-x', 16, 28, 504], ['ldur-x', 16, 29, -248], ['str-x', 16, 28, 368], ['str-x', 31, 28, 200], ['add-i12', 16, 28, 15], ['ldr-x', 16, 16, 4056], ['ldur-x', 17, 29, -240], ['cmp-r', 16, 17], [bcond, "ls", ".La_jit_noar2"], ['ldur-x', 0, 29, -240], [movz, 1, 0, 0], [bl, "rt_arena_unwind_to_depth"], [lbl, ".La_jit_noar2"], ['adr-lbl', 0, "a64_str_err_raw"], [movz, 1, 3, 0], [bl, "rt_intern_buf"], ['stur-x', 0, 29, -56], [lbl, ".La_jit_mkvec"], [movz, 0, 2, 0], ['sub-i', 1, 29, 56], [bl, "rt_b_vec"], ['ldur-x', 19, 29, -16], ['ldur-x', 20, 29, -24], ['ldur-x', 21, 29, -32], ['ldur-x', 22, 29, -40], ['ldur-x', 23, 29, -64], ['ldur-x', 24, 29, -72], ['ldur-x', 25, 29, -80], ['ldur-d', 8, 29, -88], ['ldur-d', 9, 29, -96], ['ldur-d', 10, 29, -104], ['ldur-d', 11, 29, -112], ['ldur-d', 12, 29, -120], ['ldur-d', 13, 29, -128], ['ldur-d', 14, 29, -136], ['ldur-d', 15, 29, -144], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret], [lbl, "rt_sb_longjmp"], ['ldr-x', 29, 28, 344], ['ldr-x', 16, 28, 352], ['mov-rr', 31, 16], ['ldr-x', 23, 28, 376], ['ldr-x', 24, 28, 384], ['ldr-x', 25, 28, 392], ['ldr-x', 16, 28, 360], [br, 16]].

%% Concatenate all hand-written AArch64 startup, GC, closure, thread, try/catch, and sandbox trampolines.
xa_be_a64_trampoline_ir() ->
    xa_append_fast(xa_be_a64_tramp_start_ir(), xa_append_fast(xa_be_a64_tramp_core_ir(), xa_append_fast(xa_be_a64_tramp_try_ir(), xa_be_a64_tramp_sb_ir()))).

%% Pure AArch64 initializer helpers (syms, bigs, quotes) without x86 codegen
%% Emit startup code interning every static symbol literal via `rt_intern_buf` into its `xsym_*` global.
xa_be_a64_init_syms_loop(Symord, Cmod, Acc) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Symord),
            Sid = al_car(Ent),
            Nm = al_cdr(Ent),
            Slbl = xa_obj_sym("xsym_", Sid, Cmod),
            Nlbl = xa_obj_sym("xsymn_", Sid, Cmod),
            _Th1 = Acc,
            _Th2 = [['adr-lbl', 0, Nlbl] | _Th1],
            _Th3 = xa_be_a64_emit_imm64_onto(1, al_len(Nm), _Th2),
            _Th4 = [[bl, "rt_intern_buf"] | _Th3],
            _Th5 = [['adr-lbl', 16, Slbl] | _Th4],
            _Th6 = [['str-x', 0, 16, 0] | _Th5],
            xa_be_a64_init_syms_loop(al_cdr(Symord), Cmod, _Th6)
    end.

%% Emit startup code parsing every static bigint decimal literal via `rt_cstr_to_num` into its `xbig_*` global.
xa_be_a64_init_bigs_loop(Bigord, Cmod, Acc) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Bigord),
            Bid = al_car(Ent),
            Dec = al_cdr(Ent),
            Blbl = xa_obj_sym("xbig_", Bid, Cmod),
            Nlbl = xa_obj_sym("xbign_", Bid, Cmod),
            _Th1 = Acc,
            _Th2 = [['adr-lbl', 0, Nlbl] | _Th1],
            _Th3 = xa_be_a64_emit_imm64_onto(1, al_len(Dec), _Th2),
            _Th4 = [[bl, "rt_cstr_to_num"] | _Th3],
            _Th5 = [['adr-lbl', 16, Blbl] | _Th4],
            _Th6 = [['str-x', 0, 16, 0] | _Th5],
            xa_be_a64_init_bigs_loop(al_cdr(Bigord), Cmod, _Th6)
    end.

%% Split a quoted list into reversed head elements and tail (stopping before `__xa_vec_lit`/`__xa_map_lit` markers).
xa_be_a64_q_list_split(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> [Acc | Xs];
        false -> case (is_atom(al_car(Xs)) andalso ((al_str(al_car(Xs)) =:= "__xa_vec_lit") orelse (al_str(al_car(Xs)) =:= "__xa_map_lit"))) of
            true -> [Acc | Xs];
            false -> xa_be_a64_q_list_split(al_cdr(Xs), [al_car(Xs) | Acc])
        end
    end.

%% Return `2^64` as an f64 constant for pure-Lisp IEEE-754 exponent scaling.
xa_be_a64_f64_two64() ->
    (4294967296.0 * 4294967296.0).

%% Multiply an f64 by `2^k` in 64-bit and 1-bit steps without relying on C `libm` `ldexp`.
xa_be_a64_f64_ldexp(X, K) ->
    case (K =:= 0) of
        true -> X;
        false -> case (K >= 64) of
            true -> xa_be_a64_f64_ldexp((X * xa_be_a64_f64_two64()), al_wrap((K - 64)));
            false -> case (K >= 1) of
                true -> xa_be_a64_f64_ldexp((X * 2.0), al_wrap((K - 1)));
                false -> case (K =< -64) of
                    true -> xa_be_a64_f64_ldexp((X / xa_be_a64_f64_two64()), al_wrap((K + 64)));
                    false -> xa_be_a64_f64_ldexp((X / 2.0), al_wrap((K + 1)))
                end
            end
        end
    end.

%% Normalize a positive normal f64 into `[2^52, 2^53)` while tracking its biased IEEE-754 exponent.
xa_be_a64_f64_scale_step(Ax, E, Lo, Hi) ->
    case (Ax < Lo) of
        true -> xa_be_a64_f64_scale_step((Ax * 2.0), al_wrap((E - 1)), Lo, Hi);
        false -> case (not (Ax < Hi)) of
            true -> xa_be_a64_f64_scale_step((Ax / 2.0), al_wrap((E + 1)), Lo, Hi);
            false -> [Ax | E]
        end
    end.

%% Pure-Lisp IEEE-754 binary64 serializer converting an f64 (including NaN, ±inf, -0.0, subnormals) to signed i64 bits.
xa_be_a64_f64_to_bits(X) ->
    case (not (X == X)) of
        true -> 9221120237041090560;
        false -> case (X == al_f64("inf")) of
            true -> 9218868437227405312;
            false -> case (X == al_f64("-inf")) of
                true -> -4503599627370496;
                false -> case (X == 0.0) of
                    true -> case ((1.0 / X) < 0.0) of
                        true -> xa_be_a64_u64_to_i64(9223372036854775808);
                        false -> 0
                    end;
                    false -> Sign = case (X < 0.0) of
                        true -> 1;
                        false -> 0
                    end,
                    Ax = case (Sign =:= 1) of
                        true -> (X * -1.0);
                        false -> X
                    end,
                    P52 = 4503599627370496,
                    MinNorm = xa_be_a64_f64_ldexp(1.0, -1022),
                    SignBit = case (Sign =:= 1) of
                        true -> 9223372036854775808;
                        false -> 0
                    end,
                    case (Ax < MinNorm) of
                        true -> xa_be_a64_u64_to_i64((SignBit + trunc(xa_be_a64_f64_ldexp(Ax, 1074))));
                        false ->
                            Lo = al_f64(P52),
                            Hi = al_f64((P52 * 2)),
                            Sc = xa_be_a64_f64_scale_step(Ax, 1075, Lo, Hi),
                            Mant = trunc(al_car(Sc)),
                            Exp = al_cdr(Sc),
                            Frac = (Mant - P52),
                            xa_be_a64_u64_to_i64((SignBit + ((Exp * P52) + Frac)))
                    end
                end
            end
        end
    end.

%% Emit startup code evaluating each element of a quoted vector into reverse-ordered GC slots.
xa_be_a64_q_init_vec_loop(Elems, Slot, SubSlot, MaxSlot, Cmod, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> [MaxSlot, Cmod, Acc];
        false ->
            R0 = xa_be_a64_init_qval(al_car(Elems), SubSlot, MaxSlot, Cmod, Acc),
            M1 = al_nth(0, R0),
            Cm1 = al_nth(1, R0),
            A1 = al_nth(2, R0),
            Off = xa_be_a64_gc_slot_off(Slot),
            A2 = xa_be_a64_emit_store_off_onto(x, 0, 29, Off, 17, A1),
            xa_be_a64_q_init_vec_loop(al_cdr(Elems), al_wrap((Slot - 1)), SubSlot, M1, Cm1, A2)
    end.

%% Emit startup code building a quoted cons list right-to-left via `rt_b_cons` with GC-rooted tail.
xa_be_a64_q_init_list_loop(Revs, Stail, Slot, MaxSlot, Cmod, Acc) ->
    case (Revs =:= nil orelse Revs =:= []) of
        true -> [MaxSlot, Cmod, Acc];
        false ->
            R0 = xa_be_a64_init_qval(al_car(Revs), Slot, MaxSlot, Cmod, Acc),
            M1 = al_nth(0, R0),
            Cm1 = al_nth(1, R0),
            A1 = al_nth(2, R0),
            Toff = xa_be_a64_gc_slot_off(Stail),
            A2 = xa_be_a64_emit_load_off_onto(x, 1, 29, Toff, 17, A1),
            A3 = [[bl, "rt_b_cons"] | A2],
            case al_null(al_cdr(Revs)) of
                true -> [M1, Cm1, A3];
                false ->
                    A4 = xa_be_a64_emit_store_off_onto(x, 0, 29, Toff, 17, A3),
                    xa_be_a64_q_init_list_loop(al_cdr(Revs), Stail, Slot, M1, Cm1, A4)
            end
    end.

%% Emit startup code constructing a quoted map literal from its pair alist via `rt_b_map_from_pairs`.
xa_be_a64_init_qmap(Qv, NextSlot, MaxSlot, Cmod, Acc) ->
    R0 = xa_be_a64_init_qval(al_cdr(Qv), NextSlot, MaxSlot, Cmod, Acc),
    [al_nth(0, R0), al_nth(1, R0), [[bl, "rt_b_map_from_pairs"] | al_nth(2, R0)]].

%% Emit startup code constructing a quoted proper or dotted list in GC-rooted initializer slots.
xa_be_a64_init_qlist(Qv, NextSlot, MaxSlot, Cmod, Acc) ->
    Sp = xa_be_a64_q_list_split(Qv, nil),
    Revs = al_car(Sp),
    Tail = al_cdr(Sp),
    M0 = xa_be_a64_max2(MaxSlot, al_wrap((NextSlot + 1))),
    Rt = xa_be_a64_init_qval(Tail, al_wrap((NextSlot + 1)), M0, Cmod, Acc),
    Toff = xa_be_a64_gc_slot_off(NextSlot),
    A1 = xa_be_a64_emit_store_off_onto(x, 0, 29, Toff, 17, al_nth(2, Rt)),
    xa_be_a64_q_init_list_loop(Revs, NextSlot, al_wrap((NextSlot + 1)), al_nth(0, Rt), al_nth(1, Rt), A1).

%% Emit pure AArch64 startup IR materializing any quoted datum (nil, f64, fixnum/bigint, string, sym, vec, map, pair).
xa_be_a64_init_qval(Qv, NextSlot, MaxSlot, Cmod, Acc) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> [MaxSlot, Cmod, [[movz, 0, 7, 0] | Acc]];
        false -> case is_float(Qv) of
            true -> Bits = xa_be_a64_f64_to_bits(Qv),
            Lp = xa_cmod_next_id(Cmod),
            Cm0 = al_cdr(Lp),
            Lbl = xa_obj_sym("xba_df64_", al_car(Lp), Cm0),
            Cm1 = begin
                _Th1 = Cm0,
                _Th2 = xa_cmod_emit_data([50], _Th1),
                _Th3 = xa_cmod_emit_data([0, Lbl], _Th2),
                _Th4 = xa_cmod_emit_data([46, 4312], _Th3),
                xa_cmod_emit_data([46, Bits], _Th4)
            end,
            A1 = [['add-i', 0, 0, 5] | [['adr-lbl', 0, Lbl] | Acc]],
            [MaxSlot, Cm1, A1];
            false -> case is_number(Qv) of
                true -> case al_truthy(xa_be_a64_fixnum_fits(Qv)) of
                    true -> [MaxSlot, Cmod, xa_be_a64_emit_imm64_onto(0, (Qv * 8), Acc)];
                    false ->
                        Pr = xa_cmod_intern_big(number_to_string(Qv), Cmod),
                        Cm1_1 = al_cdr(Pr),
                        Lbl_1 = xa_obj_sym("xbig_", al_car(Pr), Cm1_1),
                        A1_1 = [['ldr-x', 0, 0, 0] | [['adr-lbl', 0, Lbl_1] | Acc]],
                        [MaxSlot, Cm1_1, A1_1]
                end;
                false -> case is_list(Qv) of
                    true -> case (al_len(Qv) =:= 0) of
                        true -> [MaxSlot, Cmod, [['ldr-x', 0, 0, 0] | [['adr-lbl', 0, "rt_val_empty_str"] | Acc]]];
                        false ->
                            Pr_1 = xa_cmod_intern_str(Qv, Cmod),
                            Cm1_2 = al_cdr(Pr_1),
                            Lbl_2 = xa_obj_sym("xstr_", al_car(Pr_1), Cm1_2),
                            A1_2 = [['add-i', 0, 0, 2] | [['adr-lbl', 0, Lbl_2] | Acc]],
                            [MaxSlot, Cm1_2, A1_2]
                    end;
                    false -> case is_atom(Qv) of
                        true -> Low = string:lowercase(al_str(Qv)),
                        case (Low =:= "t") of
                            true -> [MaxSlot, Cmod, [['ldr-x', 0, 0, 0] | [['adr-lbl', 0, "rt_val_t"] | Acc]]];
                            false ->
                                Pr_2 = xa_cmod_intern_sym(Low, Cmod),
                                Cm1_3 = al_cdr(Pr_2),
                                Lbl_3 = xa_obj_sym("xsym_", al_car(Pr_2), Cm1_3),
                                A1_3 = [['ldr-x', 0, 0, 0] | [['adr-lbl', 0, Lbl_3] | Acc]],
                                [MaxSlot, Cm1_3, A1_3]
                        end;
                        false -> case (not (is_list(Qv) andalso Qv =/= [])) of
                            true -> error(("Unsupported A64 quoted literal: " ++ format_sexp(Qv)));
                            false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_vec_lit")) of
                                true -> Elems = al_cdr(Qv),
                                N = xa_list_len(Elems),
                                case (N =:= 0) of
                                    true ->
                                        [MaxSlot, Cmod, begin
    _Th1_1 = Acc,
    _Th2_1 = [[movz, 0, 0, 0] | _Th1_1],
    _Th3_1 = [[movz, 1, 0, 0] | _Th2_1],
    [[bl, "rt_b_vec"] | _Th3_1]
end];
                                    false ->
                                        SubSlot = al_wrap((NextSlot + N)),
                                        Topsl = al_wrap((SubSlot - 1)),
                                        M1 = xa_be_a64_max2(MaxSlot, SubSlot),
                                        Rv = xa_be_a64_q_init_vec_loop(Elems, Topsl, SubSlot, M1, Cmod, Acc),
                                        Toff = xa_be_a64_gc_slot_off(Topsl),
                                        _Th1_2 = Rv,
                                        _Th2_2 = al_nth(2, _Th1_2),
                                        _Th3_2 = xa_be_a64_emit_imm64_onto(0, N, _Th2_2),
                                        _Th4_1 = xa_be_a64_emit_add_off_onto(1, 29, Toff, 17, _Th3_2),
                                        _Th5 = [[bl, "rt_b_vec"] | _Th4_1],
                                        [al_nth(0, Rv), al_nth(1, Rv), _Th5]
                                end;
                                false -> case (is_atom(al_car(Qv)) andalso (al_str(al_car(Qv)) =:= "__xa_map_lit")) of
                                    true -> xa_be_a64_init_qmap(Qv, NextSlot, MaxSlot, Cmod, Acc);
                                    false -> xa_be_a64_init_qlist(Qv, NextSlot, MaxSlot, Cmod, Acc)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit startup code initializing every `xq_*` quoted constant global while tracking peak GC slot depth.
xa_be_a64_init_quotes_loop(Quos, MaxSlot, Cmod, Acc) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> [MaxSlot, Cmod, Acc];
        false ->
            Ent = al_car(Quos),
            Qid = al_car(Ent),
            Qv = al_cdr(Ent),
            R0 = xa_be_a64_init_qval(Qv, 0, MaxSlot, Cmod, Acc),
            M1 = al_nth(0, R0),
            Cm1 = al_nth(1, R0),
            Qlbl = xa_obj_sym("xq_", Qid, Cm1),
            _Th1 = [['adr-lbl', 16, Qlbl] | al_nth(2, R0)],
            _Th2 = [['str-x', 0, 16, 0] | _Th1],
            xa_be_a64_init_quotes_loop(al_cdr(Quos), M1, Cm1, _Th2)
    end.

%% Synthesize the `xa_init_program` function (counted GC frame, symbol/bigint/quote init, optional sandbox guard,
%% and invocation of `top-fn` unless skipped under `--sandbox-worker`).
xa_be_a64_init_program_ir_as(Initlbl, Allowskip, Cmod, TopFn, FnLblMap) ->
    Qr = xa_be_a64_init_quotes_loop(lists:reverse(xa_cmod_xcmquos(Cmod)), 0, Cmod, nil),
    Nq0 = al_nth(0, Qr),
    Cmod1 = al_nth(1, Qr),
    QuocodeRev = al_nth(2, Qr),
    Nslots = case (al_mod(al_wrap((1 + Nq0)), 2) =:= 1) of
        true -> al_wrap((Nq0 + 1));
        false -> Nq0
    end,
    TotBelow = al_wrap((8 * al_wrap((1 + Nslots)))),
    SbP = xa_cmod_sandbox_p(Cmod1),
    _SbFchk = case (al_truthy(SbP) andalso (TotBelow > 32768)) of
        true -> error("Sandbox frame size limit exceeded");
        false -> true
    end,
    SymbigRev = begin
        _Th1 = nil,
        _Th2 = xa_be_a64_init_syms_loop(lists:reverse(xa_cmod_xcmsymord(Cmod1)), Cmod1, _Th1),
        xa_be_a64_init_bigs_loop(lists:reverse(xa_cmod_xcmbigord(Cmod1)), Cmod1, _Th2)
    end,
    St0 = [nil, nil, Cmod1],
    St0a = xa_be_a64_emit([lbl, Initlbl], St0),
    St0b = case al_truthy(SbP) of
        true ->
            _Th1_1 = St0a,
            _Th2_1 = xa_be_a64_emit(['ldr-x', 16, 28, 504], _Th1_1),
            _Th3 = xa_be_a64_emit(['cmp-sp', 31, 16], _Th2_1),
            _Th4 = xa_be_a64_emit([bcond, "ls", "rt_sb_stack_err"], _Th3),
            xa_be_a64_emit_sb_fuel(_Th4);
        false -> St0a
    end,
    St1 = begin
        _Th1_2 = St0b,
        _Th2_2 = xa_be_a64_emit(['stp-pre', 29, 30, 31, -2], _Th1_2),
        _Th3_1 = xa_be_a64_emit(['mov-rr', 29, 31], _Th2_2),
        _Th4_1 = xa_be_a64_sub_sp(TotBelow, _Th3_1),
        _Th5 = xa_be_a64_emit_imm64(16, Nslots, _Th4_1),
        _Th6 = xa_be_a64_emit(['stur-x', 16, 29, -8], _Th5),
        _Th7 = xa_be_a64_emit([movz, 16, 7, 0], _Th6),
        xa_be_a64_init_nil_slots_loop(0, Nslots, _Th7)
    end,
    St2 = [xa_rev_prepend(lists:reverse(QuocodeRev), xa_rev_prepend(lists:reverse(SymbigRev), al_nth(0, St1))), nil, Cmod1],
    HasTop = case (not al_null(xa_cmod_xcmtops(Cmod1))) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_sb_has_p(TopFn, FnLblMap) end,
    SkipLbl = case (al_len(xa_cmod_xcmobjpfx(Cmod1)) =:= 0) of
        true -> ".La_skip_top";
        false -> (".La_skip_top_" ++ xa_cmod_xcmobjpfx(Cmod1))
    end,
    St3 = case al_truthy(HasTop) of
        true ->
            case (al_truthy(Allowskip) andalso (SbP =:= nil orelse SbP =:= [])) of
                true ->
                    _Th1_3 = St2,
                    _Th2_3 = xa_be_a64_emit(['adr-lbl', 16, "rt_opt_sbworker"], _Th1_3),
                    _Th3_2 = xa_be_a64_emit(['ldr-x', 16, 16, 0], _Th2_3),
                    _Th4_2 = xa_be_a64_emit(['cmp-i', 16, 0], _Th3_2),
                    _Th5_1 = xa_be_a64_emit([bcond, "ne", SkipLbl], _Th4_2),
                    _Th6_1 = xa_be_a64_emit([bl, xa_be_a64_fn_lbl(TopFn, FnLblMap)], _Th5_1),
                    xa_be_a64_emit([lbl, SkipLbl], _Th6_1);
                false -> xa_be_a64_emit([bl, xa_be_a64_fn_lbl(TopFn, FnLblMap)], St2)
            end;
        false -> St2
    end,
    St4 = begin
        _Th1_4 = St3,
        _Th2_4 = xa_be_a64_emit(['mov-rr', 31, 29], _Th1_4),
        _Th3_3 = xa_be_a64_emit(['ldp-post', 29, 30, 31, 2], _Th2_4),
        xa_be_a64_emit([ret], _Th3_3)
    end,
    [Cmod1 | lists:reverse(al_nth(0, St4))].

%% Synthesize the standard `xa_init_program` initializer with sandbox-worker top-level skip enabled.
xa_be_a64_init_program_ir(Cmod, TopFn, FnLblMap) ->
    xa_be_a64_init_program_ir_as("xa_init_program", true, Cmod, TopFn, FnLblMap).

%% Demand-driven runtime call-graph shaker: keeps only rt-mod functions reachable from
%% user-lmod + extra-roots + core GC/error/string/symbol runtime routines.
%% Resolve a `h.clo.new` target (including `__xa_b_*` builtins) into its runtime function and closure labels for shaking.
xa_be_a64_shake_add_clo_ref(Cname, Acc) ->
    Subnm = case ((al_len(Cname) >= 7) andalso (al_sub(Cname, 0, 7) =:= "__xa_b_")) of
        true -> al_sub(Cname, 7, al_len(Cname));
        false -> Cname
    end,
    Bi = xa_builtin_info(Subnm),
    case (Bi =:= nil orelse Bi =:= []) of
        true -> [Cname | Acc];
        false -> [al_nth(1, Bi) | [al_nth(2, Bi) | Acc]]
    end.

%% Extract all runtime symbol references implied by one AIR instruction (calls, closures, allocs, traps, ryu).
xa_be_a64_shake_fn_refs_inst(Ins, Acc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
        true -> Cn = xa_air_v_callee_name(Args),
        case (Cn =:= "rt_f64_to_str_raw") of
            true -> ["rt_ryu_format" | [Cn | Acc]];
            false -> [Cn | Acc]
        end;
        false -> case (Op =:= "l.sym.addr") of
            true -> [al_str(xa_air_v_op_arg1(al_nth(0, Args))) | Acc];
            false -> case (Op =:= "h.clo.new") of
                true -> Acc1 = case (xa_list_len(Args) > 1) of
                    true -> ["rt_alloc_clo" | Acc];
                    false -> Acc
                end,
                xa_be_a64_shake_add_clo_ref(xa_air_v_callee_name(Args), Acc1);
                false -> case (Op =:= "h.const") of
                    true -> case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                        true -> [al_str(xa_air_v_op_arg1(al_car(Args))) | Acc];
                        false -> Acc
                    end;
                    false -> case (Op =:= "h.arena.enter") of
                        true -> ["rt_arena_enter" | Acc];
                        false -> case (Op =:= "h.arena.exit") of
                            true -> ["rt_arena_exit" | ["rt_arena_exit_mv" | Acc]];
                            false -> case (Op =:= "h.catch.enter") of
                                true -> ["rt_err_catch_depth" | Acc];
                                false -> case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
                                    true -> ["rt_call_clo" | Acc];
                                    false -> case ((Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill")) of
                                        true -> ["rt_alloc" | ["rt_alloc_slow" | ["rt_rem_slot" | Acc]]];
                                        false -> case (Op =:= "l.gc.wb") of
                                            true -> ["rt_rem_slot" | Acc];
                                            false -> case ((Op =:= "l.sdiv") orelse (Op =:= "l.udiv") orelse (Op =:= "l.srem") orelse (Op =:= "l.urem")) of
                                                true -> ["rt_div_zero" | Acc];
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
    end.

%% Extract all runtime symbol references implied by one AIR terminator (tailcalls, catch-ret, traps, unreachable).
xa_be_a64_shake_fn_refs_term(Tm, Acc) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> Acc;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt")) of
                true -> Cn = xa_air_v_callee_name(Args),
                case (Cn =:= "rt_f64_to_str_raw") of
                    true -> ["rt_ryu_format" | [Cn | Acc]];
                    false -> [Cn | Acc]
                end;
                false -> case (Op =:= "tailcall.clo") of
                    true -> ["rt_call_clo" | Acc];
                    false -> case (Op =:= "h.catch-ret") of
                        true -> ["rt_arena_unwind_to" | ["rt_unwind_return" | Acc]];
                        false -> case (Op =:= "trap") of
                            true -> case (is_list(Args) andalso Args =/= []) of
                                true ->
                                    Kind = al_str(xa_air_v_op_arg1(al_car(Args))),
                                    [case (Kind =:= "user") of
    true -> "rt_b_error";
    false -> xa_be_a64_trap_label(Kind)
end | Acc];
                                false -> Acc
                            end;
                            false -> case (Op =:= "unreachable") of
                                true -> ["rt_err_type" | Acc];
                                false -> Acc
                            end
                        end
                    end
                end
            end
    end.

%% Scan all instructions in a block and accumulate referenced runtime symbols.
xa_be_a64_shake_scan_insts(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_be_a64_shake_scan_insts(Insts, al_wrap((I + 1)), N, xa_be_a64_shake_fn_refs_inst(xa_air_v_inst_at(Insts, I), Acc))
    end.

%% Scan all blocks and terminators of a function to gather outgoing runtime symbol references.
xa_be_a64_shake_scan_blks(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            _Th1 = Acc,
            _Th2 = xa_be_a64_shake_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), _Th1),
            _Th3 = xa_be_a64_shake_fn_refs_term(xa_air_blk_term(Blk), _Th2),
            xa_be_a64_shake_scan_blks(Blks, al_wrap((I + 1)), N, _Th3)
    end.

%% Collect all runtime symbol references across every function in a module.
xa_be_a64_shake_scan_mod_fns(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false -> xa_be_a64_shake_scan_mod_fns(al_cdr(Fns), xa_be_a64_shake_scan_blks(xa_air_fn_blocks(al_car(Fns)), 0, xa_air_v_nblks(xa_air_fn_blocks(al_car(Fns))), Acc))
    end.

%% Map each `(entry ...)` alias of a runtime function back to its canonical function name.
xa_be_a64_shake_reg_aliases(Aliases, Canon, AliasM) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> AliasM;
        false -> xa_be_a64_shake_reg_aliases(al_cdr(Aliases), Canon, xa_sb_put(al_car(Aliases), Canon, AliasM))
    end.

%% Index runtime functions by name and entry alias, and collect all `rt_err_*` handlers as permanent roots.
xa_be_a64_shake_build_rt_maps(Fns, FnM, AliasM, AlwaysAcc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> [FnM, AliasM, AlwaysAcc];
        false ->
            Fn = al_car(Fns),
            Nm = xa_air_fn_name(Fn),
            Aliases = xa_be_a64_fn_entry_aliases(xa_air_fn_attrs(Fn), nil),
            FnM1 = xa_sb_put(Nm, Fn, FnM),
            AliasM1 = xa_be_a64_shake_reg_aliases(Aliases, Nm, xa_sb_put(Nm, Nm, AliasM)),
            Alw1 = case ((al_len(Nm) >= 7) andalso (al_sub(Nm, 0, 7) =:= "rt_err_")) of
                true -> [Nm | AlwaysAcc];
                false -> AlwaysAcc
            end,
            xa_be_a64_shake_build_rt_maps(al_cdr(Fns), FnM1, AliasM1, Alw1)
    end.

%% BFS/worklist reachability closure over runtime functions starting from user/core/extra roots.
xa_be_a64_shake_worklist(Wl, Visited, AliasM, FnM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Visited;
        false ->
            Sym = al_car(Wl),
            Rest = al_cdr(Wl),
            Cname = case is_list(Sym) of
                true -> xa_sb_get_val(Sym, AliasM);
                false -> nil
            end,
            case (Cname =:= nil orelse Cname =:= []) of
                true -> xa_be_a64_shake_worklist(Rest, Visited, AliasM, FnM);
                false -> case al_truthy(xa_sb_has_p(Cname, Visited)) of
                    true -> xa_be_a64_shake_worklist(Rest, Visited, AliasM, FnM);
                    false -> Visited1 = xa_sb_put(Cname, true, Visited),
                    Fn = xa_sb_get_val(Cname, FnM),
                    Blks = case (Fn =:= nil orelse Fn =:= []) of
                        true -> nil;
                        false -> xa_air_fn_blocks(Fn)
                    end,
                    Refs = case (Blks =:= nil orelse Blks =:= []) of
                        true -> nil;
                        false -> xa_be_a64_shake_scan_blks(Blks, 0, xa_air_v_nblks(Blks), nil)
                    end,
                    xa_be_a64_shake_worklist(xa_rev_prepend(Refs, Rest), Visited1, AliasM, FnM)
                end
            end
    end.

%% Filter a runtime module's function list down to those marked reachable in `visited`.
xa_be_a64_shake_filter_fns(Fns, Visited, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            xa_be_a64_shake_filter_fns(al_cdr(Fns), Visited, case al_truthy(xa_sb_has_p(xa_air_fn_name(Fn), Visited)) of
    true -> [Fn | Acc];
    false -> Acc
end)
    end.

%% Tree-shake the AArch64 AIR runtime module, retaining only functions reachable from user code and core roots.
xa_be_a64_shake_rt_fns(UserLmod, RtMod, ExtraRoots) ->
    RtFns = xa_air_mod_funcs(RtMod),
    Maps = xa_be_a64_shake_build_rt_maps(RtFns, #{}, #{}, nil),
    FnM = al_nth(0, Maps),
    AliasM = al_nth(1, Maps),
    ErrRoots = al_nth(2, Maps),
    CoreRoots = ["rt_alloc_slow", "rt_gc_run", "rt_gc_copy", "rt_gc_scan_obj", "rt_gc_scan_range", "rt_gc_sweep_syms", "rt_gc_grow_for", "rt_intern_buf", "rt_b_string_to_symbol", "rt_str_alloc", "rt_sb_stack_err", "rt_div_zero", "rt_prim_oob", "rt_b_error", "rt_fatal_str", "rt_err_notfn", "rt_err_arity", "rt_err_arity_clo", "rt_err_type", "rt_err_catch_depth"],
    URefs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(UserLmod), nil),
    Wl0 = xa_rev_prepend(ErrRoots, xa_rev_prepend(CoreRoots, xa_rev_prepend(ExtraRoots, URefs))),
    Visited = xa_be_a64_shake_worklist(Wl0, #{}, AliasM, FnM),
    KeptFns = xa_be_a64_shake_filter_fns(RtFns, Visited, nil),
    xa_air_mk_mod(xa_air_mod_name(RtMod), xa_air_mod_data(RtMod), KeptFns, xa_air_mod_attrs(RtMod)).

%% Map referenced builtin closure labels to their underlying runtime implementation function labels.
xa_be_a64_collect_bclo_flbls(Refs, BcloTbl, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Acc;
        false ->
            Ent = xa_sb_get_val(al_car(Refs), BcloTbl),
            case (Ent =:= nil orelse Ent =:= []) of
                true -> xa_be_a64_collect_bclo_flbls(al_cdr(Refs), BcloTbl, Acc);
                false -> xa_be_a64_collect_bclo_flbls(al_cdr(Refs), BcloTbl, [al_nth(0, Ent) | Acc])
            end
    end.

%% Deduplicate a list of builtin closure labels while preserving first-seen order.
xa_be_a64_merge_bclos_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case (not al_truthy(xa_sb_has_p(X, Seen))) of
                true -> xa_be_a64_merge_bclos_loop(al_cdr(Xs), xa_sb_put(X, true, Seen), [X | Acc]);
                false -> xa_be_a64_merge_bclos_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Union and deduplicate two lists of referenced builtin closure labels.
xa_be_a64_merge_bclos(A, B) ->
    xa_be_a64_merge_bclos_loop(xa_append_fast(A, B), #{}, nil).

%% Insert every `'lbl` definition from an AArch64 code/data form list into a symbol set.
xa_be_a64_collect_lbls_into(Forms, Tbl) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Tbl;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= lbl) andalso (not al_null(al_nth(1, F)))) of
                true -> xa_be_a64_collect_lbls_into(al_cdr(Forms), xa_sb_put(al_nth(1, F), true, Tbl));
                false -> xa_be_a64_collect_lbls_into(al_cdr(Forms), Tbl)
            end
    end.

%% Assemble the required runtime shaker roots for `_start`/trampolines, builtin closures, quotes/bigints, and optional JIT.
xa_be_a64_extra_roots(Cmod0c, BcloFlbls, UsesJitP) ->
    BaseRoots = ["rt_gc_run", "rt_intern_buf", "rt_err_notfn", "rt_err_arity", "rt_err_arity_clo", "rt_err_catch_depth", "rt_err_not_vec", "rt_fatal_str", "rt_b_vec", "rt_arena_unwind_to", "rt_arena_unwind_to_depth", "rt_sigaction_ign_pipe", "rt_init_main_stk", "rt_freeze_const_globals", "rt_find_export", "rt_b_format_sexp", "rt_write_cstr", "rt_b_string_to_number", "rt_w1s_str_from_cstr", "rt_b_cons", "rt_b_reverse", "rt_b_parse_lisp", "rt_b_car", "rt_b_cdr", "rt_apply_list", "rt_sb_stack_err", "rt_cli_file_arg", "rt_cli_aln_file_arg", "rt_cli_emit_result"],
    JitRoots = case al_truthy(UsesJitP) of
        true -> ["rt_sandbox_worker_main" | ["rt_w2s_jit_cli_exec" | ["rt_w2s_jit_cli_cleanup" | BaseRoots]]];
        false -> BaseRoots
    end,
    R0 = xa_rev_prepend(BcloFlbls, JitRoots),
    R1 = case al_null(xa_cmod_xcmbigord(Cmod0c)) of
        true -> R0;
        false -> ["rt_cstr_to_num" | R0]
    end,
    R2 = case al_null(xa_cmod_xcmquos(Cmod0c)) of
        true -> R1;
        false -> ["rt_b_cons" | ["rt_b_map_from_pairs" | ["rt_cstr_to_num" | R1]]]
    end,
    R2.

%% Emit minimal exit/ret stubs for `rt_sandbox_worker_main` / `rt_w2s_jit_cli_*` when JIT was shaken out.
xa_be_a64_unused_jit_cli_stubs(RtMod) ->
    Fns = xa_air_mod_funcs(RtMod),
    S0 = case al_null(xa_air_rt_find_fn(Fns, "rt_sandbox_worker_main")) of
        true -> [[lbl, "rt_sandbox_worker_main"], [movz, 0, 1, 0], [movz, 8, 94, 0], [svc, 0]];
        false -> nil
    end,
    S1 = case al_null(xa_air_rt_find_fn(Fns, "rt_w2s_jit_cli_exec")) of
        true -> [[lbl, "rt_w2s_jit_cli_exec"] | [[movz, 0, 1, 0] | [[movz, 8, 94, 0] | [[svc, 0] | S0]]]];
        false -> S0
    end,
    S2 = case al_null(xa_air_rt_find_fn(Fns, "rt_w2s_jit_cli_cleanup")) of
        true -> [[lbl, "rt_w2s_jit_cli_cleanup"] | [[ret] | S1]];
        false -> S1
    end,
    S2.

%% Insert a chunk's string symbol definitions into a defined-label lookup set.
xa_be_a64_collect_sdefs_into(Sdefs, Tbl) ->
    case (Sdefs =:= nil orelse Sdefs =:= []) of
        true -> Tbl;
        false -> xa_be_a64_collect_sdefs_into(al_cdr(Sdefs), xa_sb_put(al_car(al_car(Sdefs)), true, Tbl))
    end.

%% Gather all string symbol definitions across a list of packed code chunks.
xa_be_a64_collect_chunks_lbls(Chunks, Tbl) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> Tbl;
        false -> xa_be_a64_collect_chunks_lbls(al_cdr(Chunks), xa_be_a64_collect_sdefs_into(al_nth(3, al_car(Chunks)), Tbl))
    end.

%% Compile the shaken runtime, synthesize `xa_init_program` and JIT symtab, and link user+runtime+top chunks into ELF64.
xa_be_a64_finish_elf_from_user_opts(UChunks, TopChunks, Cmod0c, UsesJitP, BcloRefs0, RtPr, TopFn, FnLblMap0) ->
    BcloTbl = xa_air_rt_bclo_table(),
    RtMod = al_car(RtPr),
    RtFnLblMap = al_cdr(RtPr),
    BcloRefs = case al_truthy(UsesJitP) of
        true -> maps:keys(BcloTbl);
        false -> xa_be_a64_merge_bclos(BcloRefs0, xa_air_rt_collect_bclo_refs(RtMod, Cmod0c))
    end,
    RtModData = xa_air_mod_data(RtMod),
    RtDm = xa_be_a64_build_data_map_loop(RtModData, #{}),
    Cmod0p = xa_air_preintern_data_loop(RtModData, Cmod0c),
    RtRes = xa_be_a64_compile_mod_packed_par(xa_air_mod_funcs(RtMod), RtFnLblMap, RtDm, Cmod0p, nil, nil),
    RtPl = case al_truthy(xa_air_err_p(RtRes)) of
        true -> error(al_cdr(RtRes));
        false -> al_cdr(RtRes)
    end,
    RtChunks = al_nth(0, RtPl),
    Cmod1 = xa_be_a64_cmod_reset_code(al_nth(1, RtPl)),
    Ipr = xa_be_a64_init_program_ir(Cmod1, TopFn, FnLblMap0),
    Modf = al_car(Ipr),
    InitIr = al_cdr(Ipr),
    BcloRefsF = case al_truthy(UsesJitP) of
        true -> BcloRefs;
        false -> xa_be_a64_merge_bclos(BcloRefs, xa_air_rt_collect_bclo_refs(nil, Modf))
    end,
    JitStubs = xa_be_a64_unused_jit_cli_stubs(RtMod),
    PfxIr = xa_append_fast(xa_be_a64_trampoline_ir(), JitStubs),
    PfxChunk = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(PfxIr, 0, xa_be_a64_stream_new(0, nil))),
    InitChunk = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(InitIr, 0, xa_be_a64_stream_new(0, nil))),
    JitSyms = case al_truthy(UsesJitP) of
        true ->
            RtData0 = xa_be_a64_rt_data_for_opts(BcloRefsF, nil),
            DefLbls = begin
                _Th1 = xa_sb_put("xa_bss_base", true, #{}),
                _Th2 = xa_be_a64_collect_sdefs_into(al_nth(3, PfxChunk), _Th1),
                _Th3 = xa_be_a64_collect_chunks_lbls(RtChunks, _Th2),
                xa_be_a64_collect_lbls_into(RtData0, _Th3)
            end,
            xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(RtFnLblMap), DefLbls, nil);
        false -> nil
    end,
    CodeChunks = [PfxChunk | xa_append_fast(RtChunks, xa_append_fast(UChunks, [InitChunk | TopChunks]))],
    Udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(Modf), nil),
    DataForms = xa_append_fast(xa_be_a64_rt_data_for_opts(BcloRefsF, JitSyms), Udata),
    xa_be_a64_par_merge_packed(CodeChunks, DataForms, 0).

%% Link compiled user chunks into an AArch64 ELF64 binary with no separate post-init top chunks.
xa_be_a64_finish_elf_from_user(UChunks, Cmod0c, UsesJitP, BcloRefs0, RtPr, TopFn, FnLblMap0) ->
    xa_be_a64_finish_elf_from_user_opts(UChunks, nil, Cmod0c, UsesJitP, BcloRefs0, RtPr, TopFn, FnLblMap0).

%% Merge the top-init fused worker result into the main AArch64 fused payload while keeping its code chunks separate.
xa_be_a64_merge_top_fused(TopRes, Mpl, NewId) ->
    case (TopRes =:= nil orelse TopRes =:= []) of
        true -> [nil, al_nth(1, Mpl), al_nth(2, Mpl), al_nth(3, Mpl), al_nth(4, Mpl)];
        false ->
            case al_truthy(xa_air_err_p(TopRes)) of
                true -> error(al_cdr(TopRes));
                false ->
                    Cmod = al_nth(1, Mpl),
                    M2 = xa_be_a64_par_merge_fused_res(al_vec([TopRes]), 0, 1, Cmod, NewId, nil, lists:reverse(al_nth(2, Mpl)), al_nth(3, Mpl), al_nth(4, Mpl), xa_cmod_xcmsyms(Cmod), xa_cmod_xcmsymord(Cmod), xa_cmod_xcmstrs(Cmod), xa_cmod_xcmstrord(Cmod), xa_cmod_xcmbigs(Cmod), xa_cmod_xcmbigord(Cmod), xa_cmod_xcmquos(Cmod), xa_cmod_xcmdata(Cmod)),
                    case al_truthy(xa_air_err_p(M2)) of
                        true -> error(al_cdr(M2));
                        false -> al_cdr(M2)
                    end
            end
    end.

%% Select the full AArch64 runtime when JIT is used, else tree-shake it (re-including sandbox worker if isolated sandbox is live).
xa_be_a64_shake_rt_for(UsesJitP, Lmod, ExtraRoots) ->
    case al_truthy(UsesJitP) of
        true -> xa_air_rt_full_mod_and_lbl_map("aarch64");
        false ->
            Pr1 = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", Lmod, ExtraRoots, nil),
            case ((not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(al_car(Pr1)), "rt_b_xa_jit_sandbox_isolated"))) andalso al_null(xa_air_rt_find_fn(xa_air_mod_funcs(al_car(Pr1)), "rt_sandbox_worker_main"))) of
                true -> xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", Lmod, ["rt_sandbox_worker_main" | ExtraRoots], nil);
                false -> Pr1
            end
    end.

%% End-to-end Linux AArch64 static ELF64 compiler from Alien AST forms (fused 8-worker pipeline for >=160 defs).
% !caps: !jit
xa_be_a64_build_elf_from_air(Forms, CapsStr, Shk, Pure, O2) ->
    Cmod0 = xa_air_m4a_prep_cmod(Forms, CapsStr, Shk, Pure, O2),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    NF0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(Cmod0)) + xa_list_len(xa_cmod_xcmtops(Cmod0)))),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Sb = xa_cmod_sandbox_p(Cmod0),
    BcloTbl = xa_air_rt_bclo_table(),
    case ((Sb =:= nil orelse Sb =:= []) andalso (NF0 >= 160)) of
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
                    Cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(Cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(Cmod0), Cmod0)),
                    Cmodw = xa_be_a64_cmod_chunk_init(Cmodp, 0),
                    Id0 = xa_cmod_xcmid(Cmodp),
                    Tasks = xa_be_a64_split_fused_chunks_loop(Defs, 0, Nworkers, Qd, Rd, Id0, Cmodw, FnSigs, FnLblMap0, TopFn, nil),
                    ResVec = pmap_vec(fun xa_be_a64_par_fused_chunk/1, Tasks),
                    TopRes = case (TopDefs =:= nil orelse TopDefs =:= []) of
                        true -> nil;
                        false -> xa_be_a64_par_fused_chunk([Nworkers, (Id0 + ((Nworkers + 1) * 10000000)), ((Nworkers + 1) * 1000000), TopDefs, Cmodw, FnSigs, FnLblMap0, TopFn])
                    end,
                    NewId = (Id0 + ((Nworkers + 2) * 10000000)),
                    Mres = xa_be_a64_par_merge_fused_res(ResVec, 0, Nworkers, Cmodp, NewId, nil, nil, nil, nil, xa_cmod_xcmsyms(Cmodp), xa_cmod_xcmsymord(Cmodp), xa_cmod_xcmstrs(Cmodp), xa_cmod_xcmstrord(Cmodp), xa_cmod_xcmbigs(Cmodp), xa_cmod_xcmbigord(Cmodp), xa_cmod_xcmquos(Cmodp), xa_cmod_xcmdata(Cmodp)),
                    Mpl0 = case al_truthy(xa_air_err_p(Mres)) of
                        true -> error(al_cdr(Mres));
                        false -> al_cdr(Mres)
                    end,
                    Mpl = xa_be_a64_merge_top_fused(TopRes, Mpl0, NewId),
                    UChunks = al_nth(0, Mpl0),
                    TopChunks = al_nth(0, Mpl),
                    Cmod0c = al_nth(1, Mpl),
                    URefs = al_nth(2, Mpl),
                    BcloRefs0 = al_nth(3, Mpl),
                    UsesJitP = al_nth(4, Mpl),
                    BcloFlbls = xa_be_a64_collect_bclo_flbls(BcloRefs0, BcloTbl, nil),
                    ExtraRoots = xa_append_fast(URefs, xa_be_a64_extra_roots(Cmod0c, BcloFlbls, UsesJitP)),
                    RtPr = xa_be_a64_shake_rt_for(UsesJitP, nil, ExtraRoots),
                    xa_be_a64_finish_elf_from_user_opts(UChunks, TopChunks, Cmod0c, UsesJitP, BcloRefs0, RtPr, TopFn, FnLblMap0)
            end;
        false ->
            Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
            Hmod = case al_truthy(xa_air_err_p(Lr)) of
                true -> error(al_cdr(Lr));
                false -> al_cdr(Lr)
            end,
            Hfuncs0 = xa_air_mod_funcs(Hmod),
            ModData = xa_air_mod_data(Hmod),
            FnLblMap = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
            LamDacc = xa_air_emit_lam_clos_loop(Hfuncs0, FnLblMap, TopFn, xa_cmod_xcmfuns(Cmod0), xa_cmod_xcmdata(Cmod0)),
            Cmod0b = xa_be_a64_cmod_set_data(Cmod0, LamDacc),
            Cmod0p = xa_air_preintern_data_loop(ModData, Cmod0b),
            DataMap = xa_be_a64_build_data_map_loop(ModData, #{}),
            Lmod = xa_air_opt_compile_hmod(nil, Hmod),
            FSp = xa_air_split_top_fn(xa_air_mod_funcs(Lmod), TopFn, xa_cmod_xcmfuns(Cmod0p), nil, nil),
            URes = xa_be_a64_compile_mod_packed_par(al_car(FSp), FnLblMap, DataMap, Cmod0p, nil, nil),
            UPl = case al_truthy(xa_air_err_p(URes)) of
                true -> error(al_cdr(URes));
                false -> al_cdr(URes)
            end,
            UChunks_1 = al_nth(0, UPl),
            Cmod0c1 = al_nth(1, UPl),
            TRes = case al_null(al_cdr(FSp)) of
                true -> xa_air_ok([nil, Cmod0c1]);
                false -> xa_be_a64_compile_mod_packed_par(al_cdr(FSp), FnLblMap, DataMap, Cmod0c1, nil, nil)
            end,
            TPl = case al_truthy(xa_air_err_p(TRes)) of
                true -> error(al_cdr(TRes));
                false -> al_cdr(TRes)
            end,
            TopChunks_1 = al_nth(0, TPl),
            Cmod0c_1 = al_nth(1, TPl),
            UsesJitP_1 = xa_air_rt_mod_uses_jit_p(Lmod),
            BcloRefs0_1 = xa_air_rt_collect_bclo_refs(Lmod, Cmod0c_1),
            BcloFlbls_1 = xa_be_a64_collect_bclo_flbls(BcloRefs0_1, BcloTbl, nil),
            ExtraRoots_1 = xa_be_a64_extra_roots(Cmod0c_1, BcloFlbls_1, UsesJitP_1),
            RtPr_1 = xa_be_a64_shake_rt_for(UsesJitP_1, Lmod, ExtraRoots_1),
            xa_be_a64_finish_elf_from_user_opts(UChunks_1, TopChunks_1, Cmod0c_1, UsesJitP_1, BcloRefs0_1, RtPr_1, TopFn, FnLblMap)
    end.

%% Compile Alien AST forms to a packed Linux AArch64 ELF64 image with default full-caps, shaken, pure settings.
% !caps: !jit
xa_be_a64_compile_elf_packed(Forms) ->
    xa_be_a64_build_elf_from_air(Forms, "all", true, true, nil).

%% Read an `.aln` source file, compile it to a standalone Linux AArch64 ELF64 binary, and write it to disk.
% !caps: (!jit !fs)
xa_be_a64_compile_to_elf_file(AlnPath, OutElfPath) ->
    Src = read_file(AlnPath),
    Forms = xa_std_parse_lisp(Src),
    Packed = xa_be_a64_build_elf_from_air(Forms, "all", true, true, nil),
    xa_write_elf_raw(OutElfPath, Packed).

%% Build a fast lookup map from host runtime symbol names to absolute 64-bit addresses for JIT linking.
xa_be_a64_jit_ext_tbl(Symalist, Tbl) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true -> Tbl;
        false ->
            Ent = al_car(Symalist),
            xa_be_a64_jit_ext_tbl(al_cdr(Symalist), xa_sb_put(al_car(Ent), al_cdr(Ent), Tbl))
    end.

%% Look up an external host runtime symbol address in `ext-tbl`, erroring if unresolved.
xa_be_a64_jit_lookup_ext(Sym, ExtTbl) ->
    Hit = xa_sb_get_val(Sym, ExtTbl),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> error(("Unknown AArch64 JIT symbol: " ++ al_str(Sym)));
        false -> Hit
    end.

%% Emit a fixed `movz`/`movk` sequence materializing a 48/64-bit absolute host address into `rd`.
xa_be_a64_jit_emit_mov64_onto(Rd, Addr, Acc) ->
    W0 = (Addr band 65535),
    W1 = ((Addr bsr 16) band 65535),
    W2 = ((Addr bsr 32) band 65535),
    W3 = ((Addr bsr 48) band 65535),
    A1 = begin
        _Th1 = Acc,
        _Th2 = [[movz, Rd, W0, 0] | _Th1],
        _Th3 = [[movk, Rd, W1, 1] | _Th2],
        [[movk, Rd, W2, 2] | _Th3]
    end,
    case (W3 =:= 0) of
        true -> A1;
        false -> [[movk, Rd, W3, 3] | A1]
    end.

%% Deduplicate and append a `movz/movk x16, #addr; br x16` trampoline veneer for out-of-range JIT calls/branches.
xa_be_a64_jit_add_veneer(Sym, ExtTbl, NextId, VenMap, VenRev) ->
    Hit = xa_sb_get_val(Sym, VenMap),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> [Hit, NextId, VenMap, VenRev];
        false ->
            Addr = xa_be_a64_jit_lookup_ext(Sym, ExtTbl),
            Vlbl = (".Ljit_ven_" ++ al_str(NextId)),
            Vforms = xa_be_a64_jit_emit_mov64_onto(16, Addr, [[lbl, Vlbl]]),
            Vforms2 = [[br, 16] | Vforms],
            [Vlbl, al_wrap((NextId + 1)), xa_sb_put(Sym, Vlbl, VenMap), xa_append_fast(Vforms2, VenRev)]
    end.

%% Rewrite external branches in JIT code to target local veneers and external `adr-lbl` to absolute 64-bit loads.
xa_be_a64_jit_rewrite_code(Forms, LocalLbls, ExtTbl, NextId, VenMap, VenRev, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> xa_append_fast(lists:reverse(Acc), lists:reverse(VenRev));
        false ->
            Ins = al_car(Forms),
            Op = al_car(Ins),
            case (((Op =:= bl) orelse (Op =:= b)) andalso (not al_truthy(xa_sb_has_p(al_nth(1, Ins), LocalLbls)))) of
                true -> Vr = xa_be_a64_jit_add_veneer(al_nth(1, Ins), ExtTbl, NextId, VenMap, VenRev),
                xa_be_a64_jit_rewrite_code(al_cdr(Forms), LocalLbls, ExtTbl, al_nth(1, Vr), al_nth(2, Vr), al_nth(3, Vr), [[Op, al_nth(0, Vr)] | Acc]);
                false -> case (((Op =:= bcond) orelse (Op =:= 'bcond-far') orelse (Op =:= cbz) orelse (Op =:= cbnz) orelse (Op =:= 'cbz-far') orelse (Op =:= 'cbnz-far')) andalso (not al_truthy(xa_sb_has_p(al_nth(2, Ins), LocalLbls)))) of
                    true -> Vr_1 = xa_be_a64_jit_add_veneer(al_nth(2, Ins), ExtTbl, NextId, VenMap, VenRev),
                    xa_be_a64_jit_rewrite_code(al_cdr(Forms), LocalLbls, ExtTbl, al_nth(1, Vr_1), al_nth(2, Vr_1), al_nth(3, Vr_1), [[Op, al_nth(1, Ins), al_nth(0, Vr_1)] | Acc]);
                    false -> case (((Op =:= tbz) orelse (Op =:= tbnz) orelse (Op =:= 'tbz-far') orelse (Op =:= 'tbnz-far')) andalso (not al_truthy(xa_sb_has_p(al_nth(3, Ins), LocalLbls)))) of
                        true -> Vr_2 = xa_be_a64_jit_add_veneer(al_nth(3, Ins), ExtTbl, NextId, VenMap, VenRev),
                        xa_be_a64_jit_rewrite_code(al_cdr(Forms), LocalLbls, ExtTbl, al_nth(1, Vr_2), al_nth(2, Vr_2), al_nth(3, Vr_2), [[Op, al_nth(1, Ins), al_nth(2, Ins), al_nth(0, Vr_2)] | Acc]);
                        false -> case ((Op =:= 'adr-lbl') andalso (not al_truthy(xa_sb_has_p(al_nth(2, Ins), LocalLbls)))) of
                            true -> Addr = xa_be_a64_jit_lookup_ext(al_nth(2, Ins), ExtTbl),
                            Acc1 = xa_be_a64_jit_emit_mov64_onto(al_nth(1, Ins), Addr, Acc),
                            xa_be_a64_jit_rewrite_code(al_cdr(Forms), LocalLbls, ExtTbl, NextId, VenMap, VenRev, Acc1);
                            false -> xa_be_a64_jit_rewrite_code(al_cdr(Forms), LocalLbls, ExtTbl, NextId, VenMap, VenRev, [Ins | Acc])
                        end
                    end
                end
            end
    end.

%% Resolve external `addr`/`u64-lbl` relocations in JIT data forms to absolute `u64` host addresses.
xa_be_a64_jit_rewrite_data(Forms, LocalLbls, ExtTbl, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            case (((Op =:= addr) orelse (Op =:= 'u64-lbl')) andalso (not al_truthy(xa_sb_has_p(al_nth(1, Form), LocalLbls)))) of
                true ->
                    Addr = xa_be_a64_jit_lookup_ext(al_nth(1, Form), ExtTbl),
                    Addend = case (xa_list_len(Form) >= 3) of
                        true -> al_nth(2, Form);
                        false -> 0
                    end,
                    xa_be_a64_jit_rewrite_data(al_cdr(Forms), LocalLbls, ExtTbl, [[u64, (Addr + Addend)] | Acc]);
                false -> xa_be_a64_jit_rewrite_data(al_cdr(Forms), LocalLbls, ExtTbl, [Form | Acc])
            end
    end.

%% Assemble and relocate AArch64 code and data into an in-process W^X JIT image at `jitvbase`
%% (64KiB-aligned RX code + RW data, returning entry/export/global addresses and packed bytes).
xa_be_a64_emit_jit(CodeForms, DataForms, ExtTbl, Jitvbase) ->
    LocalLbls = xa_be_a64_collect_lbls_into(DataForms, xa_be_a64_collect_lbls_into(CodeForms, #{})),
    CodeForms2 = xa_be_a64_jit_rewrite_code(CodeForms, LocalLbls, ExtTbl, 0, #{}, nil, nil),
    DataForms2 = xa_be_a64_jit_rewrite_data(DataForms, LocalLbls, ExtTbl, nil),
    Cinfo = xa_be_a64_layout_code_fixpoint(CodeForms2, 0, Jitvbase),
    Codeend = al_nth(0, Cinfo),
    Tbl1 = al_nth(1, Cinfo),
    Wcode = al_nth(2, Cinfo),
    Dataoff = xa_be_a64_align_up(Codeend, 65536),
    Datavaddr = (Jitvbase + Dataoff),
    Dlay = xa_be_a64_layout_loop(DataForms2, 0, Datavaddr, nil, Tbl1),
    Datasz = al_car(Dlay),
    Tbl2 = al_cdr(Dlay),
    Initaddr = xa_be_a64_lookup_lbl("xa_init_program", Tbl2, true),
    Expaddr = xa_be_a64_lookup_lbl("xa_exports_table", Tbl2, nil),
    Gsaddr = xa_be_a64_lookup_lbl("xa_user_globals_start", Tbl2, nil),
    Geaddr = xa_be_a64_lookup_lbl("xa_user_globals_end", Tbl2, nil),
    R1 = xa_be_a64_encode_loop(Wcode, 0, Jitvbase, Tbl2, nil),
    Padlen = (Dataoff - Codeend),
    R2 = xa_push_zeros_raw(Padlen, R1),
    R3 = xa_be_a64_encode_loop(DataForms2, 0, Datavaddr, Tbl2, R2),
    Chunks = lists:reverse(R3),
    Totbytes = (Dataoff + Datasz),
    [Totbytes, Dataoff, Initaddr, Expaddr, Gsaddr, Geaddr, Chunks].

%% Lower a prepared `cmod` through AIR to AArch64 IR and emit a relocated in-process W^X JIT image.
xa_be_a64_compile_jit_from_cmod(Cmod0, Symalist, Jitvbase) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["jit", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    ModData = xa_air_mod_data(Hmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
    LamDacc = xa_air_emit_lam_clos_loop(Hfuncs0, FnLblMap, TopFn, xa_cmod_xcmfuns(Cmod0), xa_cmod_xcmdata(Cmod0)),
    Cmod0b = xa_be_a64_cmod_set_data(Cmod0, LamDacc),
    DataMap = xa_be_a64_build_data_map_loop(ModData, #{}),
    Sb = xa_cmod_sandbox_p(Cmod0b),
    Lmod = case al_truthy(Sb) of
        true -> xa_air_opt_verify_hmod(true, Hmod);
        false -> xa_air_opt_compile_hmod(nil, Hmod)
    end,
    FSp = xa_air_split_top_fn(xa_air_mod_funcs(Lmod), TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
    URes = case al_truthy(Sb) of
        true -> xa_be_a64_compile_mod_loop_opts(al_car(FSp), FnLblMap, DataMap, Cmod0b, nil, true, nil);
        false -> xa_be_a64_compile_mod_par(al_car(FSp), FnLblMap, DataMap, Cmod0b, nil, nil)
    end,
    UPl = case al_truthy(xa_air_err_p(URes)) of
        true -> error(al_cdr(URes));
        false -> al_cdr(URes)
    end,
    UIrs = al_nth(0, UPl),
    Cmod0c1 = xa_be_a64_cmod_reset_code(al_nth(1, UPl)),
    TRes = case al_null(al_cdr(FSp)) of
        true -> xa_air_ok([nil, Cmod0c1]);
        false ->
            case al_truthy(Sb) of
                true -> xa_be_a64_compile_mod_loop_opts(al_cdr(FSp), FnLblMap, DataMap, Cmod0c1, nil, true, nil);
                false -> xa_be_a64_compile_mod_par(al_cdr(FSp), FnLblMap, DataMap, Cmod0c1, nil, nil)
            end
    end,
    TPl = case al_truthy(xa_air_err_p(TRes)) of
        true -> error(al_cdr(TRes));
        false -> al_cdr(TRes)
    end,
    TopIrs = al_nth(0, TPl),
    Cmod0c = xa_be_a64_cmod_reset_code(al_nth(1, TPl)),
    Ipr = xa_be_a64_init_program_ir_as("xa_init_program", nil, Cmod0c, TopFn, FnLblMap),
    Modf = al_car(Ipr),
    InitIr = al_cdr(Ipr),
    CodeForms = lists:reverse(xa_be_a64_flatten_irs(TopIrs, xa_rev_prepend(InitIr, xa_be_a64_flatten_irs(UIrs, nil)))),
    Udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(Modf), nil),
    ExtTbl = xa_be_a64_jit_ext_tbl(Symalist, #{}),
    xa_be_a64_emit_jit(CodeForms, Udata, ExtTbl, Jitvbase).

%% Compile raw Alien AST forms (with macro/std expansion and type inference) into an in-process AArch64 JIT image.
% !caps: !jit
xa_be_a64_compile_jit(Forms, Symalist, Jitvbase) ->
    Uforms = xa_expand_user_macros(Forms),
    Mforms = xa_prep_forms_with(Uforms, xa_forms_use_std_p([Uforms])),
    Mod0 = xa_cmod_new(),
    Mod1 = xa_scan_top_loop(Mforms, Mod0),
    Mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), nil)), nil),
    Mod1f = xa_infer_fixparams(Mod1s),
    Mod1ty = xa_infer_types_mod(Mod1f),
    xa_be_a64_compile_jit_from_cmod(Mod1ty, Symalist, Jitvbase).

%% Validate AST depth/purity/capabilities and compile untrusted forms into a fuel-checked AArch64 sandbox JIT image.
xa_be_a64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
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
    Mod0a = xa_cmod_new(),
    Mod0 = xa_cmod_upd(Mod0a, ':pure', true, ':o2', [nil, nil, nil, [nil, Cspec, true]]),
    Mod1 = xa_scan_top_loop(Pforms, Mod0),
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), true)),
    Mod1s = xa_shake_mod(Mod1u, nil),
    Mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(Mod1s, true)),
    Mod1f = xa_infer_fixparams(Mod1c),
    Mod1ty = xa_infer_types_mod(Mod1f),
    xa_be_a64_compile_jit_from_cmod(Mod1ty, Symalist, Jitvbase).

%% Pre-widen conditional branches targeting external symbols to `*-far` so XAO1 only emits 26-bit text relocations.
xa_be_a64_xao_widen_ext_bcond(Forms, LocalLbls, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Forms),
            Op = al_car(Ins),
            Nins = case (((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) andalso (not al_truthy(xa_sb_has_p(al_nth(2, Ins), LocalLbls)))) of
                true -> [case Op of
    bcond -> 'bcond-far';
    cbz -> 'cbz-far';
    _ -> 'cbnz-far'
end, al_nth(1, Ins), al_nth(2, Ins)];
                false -> case (((Op =:= tbz) orelse (Op =:= tbnz)) andalso (not al_truthy(xa_sb_has_p(al_nth(3, Ins), LocalLbls)))) of
                    true -> [case (Op =:= tbz) of
    true -> 'tbz-far';
    false -> 'tbnz-far'
end, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins)];
                    false -> Ins
                end
            end,
            xa_be_a64_xao_widen_ext_bcond(al_cdr(Forms), LocalLbls, [Nins | Acc])
    end.

%% Encode `bcond-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when the target is external.
xa_be_a64_enc_text_xao_bcond_far(Cc, Sym, Pos, Tbl, Chs, Rels) ->
    case al_truthy(xa_sb_has_p(Sym, Tbl)) of
        true ->
            Ws = xa_be_a64_bcond_far_words(Cc, Sym, Pos, Tbl),
            [[xa_pk_u32(al_cdr(Ws)) | [xa_pk_u32(al_car(Ws)) | Chs]], Rels];
        false ->
            C = xa_be_a64_cc_code(Cc),
            case (C >= 14) of
                true -> [[xa_pk_u32(3573751839) | [xa_pk_u32(335544320) | Chs]], [["TEXT_REL_A64_JUMP26", Pos, Sym] | Rels]];
                false -> Inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(Cc)),
                W0 = xa_be_a64_u32((1409286144 bor (al_wrap((2 bsl 5)) bor Inv))),
                [[xa_pk_u32(335544320) | [xa_pk_u32(W0) | Chs]], [["TEXT_REL_A64_JUMP26", (Pos + 4), Sym] | Rels]]
            end
    end.

%% Encode `cbz-far`/`cbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
xa_be_a64_enc_text_xao_cbz_far(IsNz, Rt, Sym, Pos, Tbl, Chs, Rels) ->
    case al_truthy(xa_sb_has_p(Sym, Tbl)) of
        true ->
            Ws = xa_be_a64_cbz_far_words(IsNz, Rt, Sym, Pos, Tbl),
            [[xa_pk_u32(al_cdr(Ws)) | [xa_pk_u32(al_car(Ws)) | Chs]], Rels];
        false ->
            InvBase = case al_truthy(IsNz) of
                true -> 3019898880;
                false -> 3036676096
            end,
            R = xa_be_a64_chk_reg31(Rt, "cbz rt"),
            W0 = xa_be_a64_u32((InvBase bor (al_wrap((2 bsl 5)) bor R))),
            [[xa_pk_u32(335544320) | [xa_pk_u32(W0) | Chs]], [["TEXT_REL_A64_JUMP26", (Pos + 4), Sym] | Rels]]
    end.

%% Encode `tbz-far`/`tbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
xa_be_a64_enc_text_xao_tbz_far(IsNz, Rt, Bit, Sym, Pos, Tbl, Chs, Rels) ->
    case al_truthy(xa_sb_has_p(Sym, Tbl)) of
        true ->
            Ws = xa_be_a64_tbz_far_words(IsNz, Rt, Bit, Sym, Pos, Tbl),
            [[xa_pk_u32(al_cdr(Ws)) | [xa_pk_u32(al_car(Ws)) | Chs]], Rels];
        false ->
            InvBase = case al_truthy(IsNz) of
                true -> 905969664;
                false -> 922746880
            end,
            B = xa_be_a64_chk_u(Bit, 63, "tbz bit"),
            B5 = (B bsr 5),
            B40 = (B band 31),
            R = xa_be_a64_chk_reg31(Rt, "tbz rt"),
            W0 = xa_be_a64_u32((InvBase bor (al_wrap((B5 bsl 31)) bor (al_wrap((B40 bsl 19)) bor (al_wrap((2 bsl 5)) bor R))))),
            [[xa_pk_u32(335544320) | [xa_pk_u32(W0) | Chs]], [["TEXT_REL_A64_JUMP26", (Pos + 4), Sym] | Rels]]
    end.

%% Encode AArch64 code forms into XAO1 `.text` chunks, collecting string symbol defs and CALL26/JUMP26/ADR21 relocs.
xa_be_a64_enc_text_xao_loop(Forms, Pos, Tbl, Chs, Defs, Rels) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Pos, lists:reverse(Chs), lists:reverse(Defs), lists:reverse(Rels)];
        false ->
            Ins = al_car(Forms),
            Op = al_car(Ins),
            Rem = al_cdr(Forms),
            case (Op =:= lbl) of
                true -> Nm = al_nth(1, Ins),
                xa_be_a64_enc_text_xao_loop(Rem, Pos, Tbl, Chs, case is_list(Nm) of
    true -> [[Nm | Pos] | Defs];
    false -> Defs
end, Rels);
                false -> case ((Op =:= bl) andalso (not al_truthy(xa_sb_has_p(al_nth(1, Ins), Tbl)))) of
                    true -> xa_be_a64_enc_text_xao_loop(Rem, (Pos + 4), Tbl, [xa_pk_u32(2483027968) | Chs], Defs, [["TEXT_REL_A64_CALL26", Pos, al_nth(1, Ins)] | Rels]);
                    false -> case ((Op =:= b) andalso (not al_truthy(xa_sb_has_p(al_nth(1, Ins), Tbl)))) of
                        true -> xa_be_a64_enc_text_xao_loop(Rem, (Pos + 4), Tbl, [xa_pk_u32(335544320) | Chs], Defs, [["TEXT_REL_A64_JUMP26", Pos, al_nth(1, Ins)] | Rels]);
                        false -> case (Op =:= 'adr-lbl') of
                            true -> Rd = al_nth(1, Ins),
                            W0 = xa_be_a64_u32((2415919104 bor xa_be_a64_chk_reg31(Rd, "adrp rd"))),
                            W1 = xa_be_a64_imm12_word(2432696320, Rd, Rd, 0),
                            xa_be_a64_enc_text_xao_loop(Rem, (Pos + 8), Tbl, [xa_pk_u32(W1) | [xa_pk_u32(W0) | Chs]], Defs, [["TEXT_REL_A64_ADR21", Pos, al_nth(2, Ins)] | Rels]);
                            false -> case (Op =:= 'bcond-far') of
                                true -> R = xa_be_a64_enc_text_xao_bcond_far(al_nth(1, Ins), al_nth(2, Ins), Pos, Tbl, Chs, Rels),
                                xa_be_a64_enc_text_xao_loop(Rem, (Pos + 8), Tbl, al_nth(0, R), Defs, al_nth(1, R));
                                false -> case ((Op =:= 'cbz-far') orelse (Op =:= 'cbnz-far')) of
                                    true -> R_1 = xa_be_a64_enc_text_xao_cbz_far((Op =:= 'cbnz-far'), al_nth(1, Ins), al_nth(2, Ins), Pos, Tbl, Chs, Rels),
                                    xa_be_a64_enc_text_xao_loop(Rem, (Pos + 8), Tbl, al_nth(0, R_1), Defs, al_nth(1, R_1));
                                    false -> case ((Op =:= 'tbz-far') orelse (Op =:= 'tbnz-far')) of
                                        true -> R_2 = xa_be_a64_enc_text_xao_tbz_far((Op =:= 'tbnz-far'), al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Pos, Tbl, Chs, Rels),
                                        xa_be_a64_enc_text_xao_loop(Rem, (Pos + 8), Tbl, al_nth(0, R_2), Defs, al_nth(1, R_2));
                                        false -> case (((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) andalso (not al_truthy(xa_sb_has_p(al_nth(2, Ins), Tbl)))) of
                                            true -> error(("AArch64 XAO1 conditional branch to external symbol: " ++ al_str(al_nth(2, Ins))));
                                            false -> case (((Op =:= tbz) orelse (Op =:= tbnz)) andalso (not al_truthy(xa_sb_has_p(al_nth(3, Ins), Tbl)))) of
                                                true -> error(("AArch64 XAO1 tbz/tbnz branch to external symbol: " ++ al_str(al_nth(3, Ins))));
                                                false -> W = xa_be_a64_inst_word(Ins, Pos, Tbl),
                                                xa_be_a64_enc_text_xao_loop(Rem, (Pos + 4), Tbl, [xa_pk_u32(W) | Chs], Defs, Rels)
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

%% Lay out and encode an AArch64 code stream into raw XAO1 `.text` chunks, symbol defs, and relocations.
xa_be_a64_enc_text_xao_chs(CodeForms) ->
    LocalLbls = xa_be_a64_collect_lbls_into(CodeForms, #{}),
    Forms0 = xa_be_a64_xao_widen_ext_bcond(CodeForms, LocalLbls, nil),
    Cinfo = xa_be_a64_layout_code_fixpoint(Forms0, 0, 0),
    Tbl = al_nth(1, Cinfo),
    Wcode = al_nth(2, Cinfo),
    xa_be_a64_enc_text_xao_loop(Wcode, 0, Tbl, nil, nil, nil).

%% Encode AArch64 code forms into a hex-string XAO1 `.text` payload for text-based object files.
xa_be_a64_enc_text_xao(CodeForms) ->
    R = xa_be_a64_enc_text_xao_chs(CodeForms),
    [al_nth(0, R), xa_chunks_to_hex_loop(al_nth(1, R), nil), al_nth(2, R), al_nth(3, R)].

%% Encode AArch64 code forms into a binary-bytes XAO1 `.text` payload.
xa_be_a64_enc_text_xao_bin(CodeForms) ->
    R = xa_be_a64_enc_text_xao_chs(CodeForms),
    [al_nth(0, R), xa_chunks_to_bytes(al_nth(1, R)), al_nth(2, R), al_nth(3, R)].

%% Encode AArch64 data forms into XAO1 `.data` chunks, emitting 64-bit `CDATA_REL64` relocations for symbol addresses.
xa_be_a64_enc_data_xao_loop(Forms, Pos, Chs, Defs, Rel64s) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [Pos, lists:reverse(Chs), lists:reverse(Defs), lists:reverse(Rel64s)];
        false ->
            Form = al_car(Forms),
            Op = al_car(Form),
            Rem = al_cdr(Forms),
            case Op of
                lbl -> Nm = al_nth(1, Form),
                xa_be_a64_enc_data_xao_loop(Rem, Pos, Chs, case is_list(Nm) of
    true -> [[Nm | Pos] | Defs];
    false -> Defs
end, Rel64s);
                AlCase_1 when AlCase_1 =:= align8; AlCase_1 =:= align16 -> Pad = xa_be_a64_align_pad(Pos, case (Op =:= align16) of
    true -> 16;
    false -> 8
end),
                xa_be_a64_enc_data_xao_loop(Rem, (Pos + Pad), xa_push_zeros_raw(Pad, Chs), Defs, Rel64s);
                zeros -> Cnt = al_nth(1, Form),
                case (Cnt > 0) of
                    true -> xa_be_a64_enc_data_xao_loop(Rem, (Pos + Cnt), xa_push_zeros_raw(Cnt, Chs), Defs, Rel64s);
                    false -> xa_be_a64_enc_data_xao_loop(Rem, Pos, Chs, Defs, Rel64s)
                end;
                bytes -> S = al_nth(1, Form),
                xa_be_a64_enc_data_xao_loop(Rem, (Pos + al_len(S)), xa_push_ascii_raw(S, Chs), Defs, Rel64s);
                u64 -> xa_be_a64_enc_data_xao_loop(Rem, (Pos + 8), xa_push_u64_raw(al_nth(1, Form), Chs), Defs, Rel64s);
                AlCase_2 when AlCase_2 =:= addr; AlCase_2 =:= 'u64-lbl' -> case ((xa_list_len(Form) >= 3) andalso (not (al_nth(2, Form) =:= 0))) of
                    true -> error(("AArch64 XAO1 CDATA_REL64 does not support non-zero addend for: " ++ al_nth(1, Form)));
                    false -> xa_be_a64_enc_data_xao_loop(Rem, (Pos + 8), xa_push_zeros_raw(8, Chs), Defs, [[Pos | al_nth(1, Form)] | Rel64s])
                end;
                _ -> error(("Unsupported AArch64 XAO1 data form: " ++ al_str(Op)))
            end
    end.

%% Encode AArch64 data forms into a hex-string XAO1 `.data` payload.
xa_be_a64_enc_data_xao(DataForms) ->
    R = xa_be_a64_enc_data_xao_loop(DataForms, 0, nil, nil, nil),
    [al_nth(0, R), xa_chunks_to_hex_loop(al_nth(1, R), nil), al_nth(2, R), al_nth(3, R)].

%% Encode AArch64 data forms into a binary-bytes XAO1 `.data` payload.
xa_be_a64_enc_data_xao_bin(DataForms) ->
    R = xa_be_a64_enc_data_xao_loop(DataForms, 0, nil, nil, nil),
    [al_nth(0, R), xa_chunks_to_bytes(al_nth(1, R)), al_nth(2, R), al_nth(3, R)].

%% Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`.
xa_be_a64_ir_has_op_p(Ir, Op) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> true;
            false -> xa_be_a64_ir_has_op_p(al_cdr(Ir), Op)
        end
    end.

%% Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
xa_be_a64_ir_has_exact_op_p(Ir, Pat) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= Pat) of
            true -> true;
            false -> xa_be_a64_ir_has_exact_op_p(al_cdr(Ir), Pat)
        end
    end.

%% Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
xa_be_a64_ir_count_op_loop(Ir, Op, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> xa_be_a64_ir_count_op_loop(al_cdr(Ir), Op, al_wrap((Acc + 1)));
            false -> xa_be_a64_ir_count_op_loop(al_cdr(Ir), Op, Acc)
        end
    end.

%% Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`.
xa_be_a64_ir_has_lbl_def_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= [lbl, Lbl]) of
            true -> true;
            false -> xa_be_a64_ir_has_lbl_def_p(al_cdr(Ir), Lbl)
        end
    end.

%% Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`.
xa_be_a64_ir_has_lbl_ref_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso al_truthy(begin
    Op = al_car(al_car(Ir)),
    ((((Op =:= b) orelse (Op =:= bl)) andalso (al_nth(1, al_car(Ir)) =:= Lbl)) orelse (((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) andalso (al_nth(2, al_car(Ir)) =:= Lbl)) orelse (((Op =:= tbz) orelse (Op =:= tbnz)) andalso (al_nth(3, al_car(Ir)) =:= Lbl)))
end)) of
            true -> true;
            false -> xa_be_a64_ir_has_lbl_ref_p(al_cdr(Ir), Lbl)
        end
    end.

%% Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc.
xa_be_a64_selftest_src() ->
    "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill n (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f 1.5))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))".

%% Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases.
xa_be_a64_selftest_priv_src() ->
    "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))".

%% Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1.
xa_be_a64_far_unconditional_selftest() ->
    Tbl = xa_sb_put("far", [1048584 | true], #{}),
    Expected = [335806466 | 3573751839],
    Local = xa_be_a64_enc_text_xao_bcond_far("nv", "far", 0, Tbl, nil, nil),
    External = xa_be_a64_enc_text_xao_bcond_far(15, "external", 0, Tbl, nil, nil),
    case ((Expected =:= xa_be_a64_bcond_far_words("al", "far", 0, Tbl)) andalso (Expected =:= xa_be_a64_bcond_far_words(15, "far", 0, Tbl)) andalso (Local =:= [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], nil]) andalso (External =:= [[xa_pk_u32(3573751839), xa_pk_u32(335544320)], [["TEXT_REL_A64_JUMP26", 0, "external"]]])) of
        true -> true;
        false -> error("AArch64 far AL/NV branch encoding failed")
    end.

%% Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly.
xa_be_a64_packed_far_unconditional_selftest() ->
    Ltbl = xa_sb_put(1, [1048584 | true], #{}),
    Local = xa_be_a64_fn_encode_loop([['bcond-far', "nv", 1]], 0, 0, Ltbl, #{}, nil, nil, 0),
    External = xa_be_a64_fn_encode_loop([['bcond-far', 15, "external"]], 0, 0, Ltbl, #{}, nil, nil, 0),
    case ((Local =:= [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], nil, 2]) andalso (External =:= [[xa_pk_u32(3573751839), xa_pk_u32(0)], [[b26, 0, "external", 335544320]], 2])) of
        true -> true;
        false -> error("AArch64 packed far NV branch encoding failed")
    end.

%% Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
%% full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
xa_be_a64_selftest() ->
    _TailFrameCheck = xa_be_x64_tail_frame_selftest(true),
    WRet = xa_be_a64_inst_word([ret], 4194480, nil),
    WSvc = xa_be_a64_inst_word([svc, 0], 4194480, nil),
    WCmpAsr63 = xa_be_a64_inst_word(['cmp-r-asr63', 16, 0], 4194480, nil),
    WCmpsp = xa_be_a64_inst_word(['cmp-sp', 31, 16], 4194480, nil),
    WCnt = xa_be_a64_inst_word(['cnt-8b', 31, 31], 4194480, nil),
    WAddext = xa_be_a64_inst_word(['add-ext', 31, 31, 16], 4194480, nil),
    WSubext = xa_be_a64_inst_word(['sub-ext', 31, 31, 16], 4194480, nil),
    WBrk = xa_be_a64_inst_word([brk, 1], 4194480, nil),
    WDccvau = xa_be_a64_inst_word(['dc-cvau', 16], 4194480, nil),
    WIcivau = xa_be_a64_inst_word(['ic-ivau', 16], 4194480, nil),
    WCtr = xa_be_a64_inst_word(['mrs-ctr-el0', 11], 4194480, nil),
    LblsT = xa_sb_put("t", [4259840], #{}),
    WAdrp = xa_be_a64_adrp_words(0, "t", 4194480, LblsT),
    EncOk = ((WRet == 3596551104) andalso (WSvc == 3556769793) andalso (WCmpAsr63 == 3951099423) andalso (WCmpsp == 3945817087) andalso (WCnt == 237001727) andalso (WAddext == 2335204351) andalso (WSubext == 3408946175) andalso (WBrk == 3558866976) andalso (WDccvau == 3574299440) andalso (WIcivau == 3574297904) andalso (WCtr == 3577413675) andalso (al_car(WAdrp) == 2415919232) andalso (al_cdr(WAdrp) == 2432696320)),
    _E1 = case al_truthy(EncOk) of
        true -> nil;
        false -> error(("enc-ok failed: cmp-asr63=" ++ al_str(WCmpAsr63)))
    end,
    RawElf = xa_be_a64_emit_raw_elf([[label, "_start"], [movz, 0, 42, 0], [movz, 8, 93, 0], [svc, 0], [ret]]),
    Seg2Elf = xa_be_a64_emit_elf([[lbl, "_start"], ['adr-lbl', 0, "msg"], [movz, 0, 0, 0], [movz, 8, 94, 0], [svc, 0]], [[lbl, "msg"], [bytes, "ok"], [zeros, 6]], 0),
    _E2 = case ((al_car(RawElf) > 120) andalso (al_car(Seg2Elf) > 65536)) of
        true -> nil;
        false -> error("elf size check failed")
    end,
    Pr = xa_air_parse_str(xa_be_a64_selftest_src()),
    Hmod = case al_truthy(al_car(Pr)) of
        true -> al_cdr(Pr);
        false -> error(("selftest parse error: " ++ al_cdr(Pr)))
    end,
    Lr = xa_air_h2l_mod(Hmod),
    Lmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Cmod0 = xa_cmod_new(),
    Fmap = xa_sb_put("helper", ["xfn_helper", "xclo_helper", 7], xa_sb_put("arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4], xa_sb_put("fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11], xa_sb_put("simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2], xa_sb_put("arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2], xa_sb_put("sys_demo", ["xfn_sys_demo", "xclo_sys_demo", 3], xa_sb_put("tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2], xa_sb_put("tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2], xa_sb_put("m3_features", ["xfn_m3_features", "xclo_m3_features", 2], xa_sb_put("reg_fixes", ["xfn_reg_fixes", "xclo_reg_fixes", 3], #{})))))))))),
    CrFull = xa_be_a64_compile_mod_opts(Lmod, Fmap, Cmod0, nil, nil),
    CrFast = xa_be_a64_compile_mod_opts(Lmod, Fmap, Cmod0, true, nil),
    _FullChk = case al_truthy(xa_air_err_p(CrFull)) of
        true -> error(al_cdr(CrFull));
        false -> nil
    end,
    _FastChk = case al_truthy(xa_air_err_p(CrFast)) of
        true -> error(al_cdr(CrFast));
        false -> nil
    end,
    PrPriv = xa_air_parse_str(xa_be_a64_selftest_priv_src()),
    PrivMod = case al_truthy(al_car(PrPriv)) of
        true -> al_cdr(PrPriv);
        false -> error(("priv parse error: " ++ al_cdr(PrPriv)))
    end,
    CrPriv = xa_be_a64_compile_mod_opts(PrivMod, Fmap, Cmod0, nil, true),
    _PrivChk = case al_truthy(xa_air_err_p(CrPriv)) of
        true -> error(al_cdr(CrPriv));
        false -> nil
    end,
    Irs = al_nth(0, al_cdr(CrFull)),
    Pirs = al_nth(0, al_cdr(CrPriv)),
    IrArith = al_nth(1, Irs),
    IrReg = al_nth(8, Irs),
    IrSys = al_nth(0, Pirs),
    IrOk = case al_truthy(xa_be_a64_ir_has_op_p(IrArith, smulh)) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrArith, 'cmp-r-asr63')) of true -> case al_truthy(xa_be_a64_ir_has_lbl_ref_p(IrArith, "rt_sb_stack_err")) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrArith, 'fadd-d')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrArith, 'fcvtzs-xd')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrSys, svc)) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(IrSys, "my_sys_alias")) of true -> case (not al_truthy(xa_be_a64_ir_has_lbl_ref_p(IrSys, "rt_sb_stack_err"))) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrReg, ['fmov-dx', 30, 17])) of true -> ((not al_truthy(xa_be_a64_ir_has_exact_op_p(IrReg, ['fmov-dx', 30, 16]))) andalso (xa_be_a64_ir_count_op_loop(IrReg, 'fcvt-ds', 0) =:= 1)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    _E3 = case al_truthy(IrOk) of
        true -> nil;
        false -> error("ir-ok check failed")
    end,
    Mfr = ['a64-frame', nil, nil, 0, 0, 0, 0, nil, nil, nil, nil, xa_sb_put(0, -32, #{}), -48, -64, -80, -96, 96, #{}, nil, #{}, nil, 0, 0, #{}],
    Mfn = xa_air_mk_fn("m", nil, nil, nil, nil, nil, #{}, nil, #{}, nil),
    CvtVm = xa_sb_put("d", 0, xa_sb_put("fx", 1, #{})),
    CvtLm = xa_sb_put(0, ['raw-slot', 0], xa_sb_put(1, "d0", #{})),
    CvtCtx = [Fmap, #{}, CvtLm, CvtVm, Mfr, nil, #{}, #{}, #{}],
    CvtIns = xa_air_mk_inst([["d", "i64"]], "l.cvt.i64.f64", [[var, "fx"]], nil, nil, nil),
    CvtIr = lists:reverse(al_nth(0, xa_be_a64_lower_inst(CvtIns, 0, Mfn, CvtCtx, [nil, nil, Cmod0]))),
    CvtOk = case al_truthy(xa_be_a64_ir_has_exact_op_p(CvtIr, ['adds-i', 31, 17, 1])) of true -> (not al_truthy(xa_be_a64_ir_has_exact_op_p(CvtIr, ['adds-i', 17, 17, 1]))); false -> nil end,
    _E4a = case al_truthy(CvtOk) of
        true -> nil;
        false -> error("l.cvt.i64.f64 spilled dst check failed")
    end,
    CasVm = xa_sb_put("d", 0, xa_sb_put("ok", 1, xa_sb_put("p", 2, xa_sb_put("o", 3, xa_sb_put("n", 4, #{}))))),
    CasLm = xa_sb_put(0, "x0", xa_sb_put(1, "x1", xa_sb_put(2, "x11", xa_sb_put(3, "x2", xa_sb_put(4, "x3", #{}))))),
    CasIr = lists:reverse(al_nth(0, xa_be_a64_emit_atomic("cas", "i64", [["d", "i64"], ["ok", "b1"]], [[var, "p"], [i, 0], [var, "o"], [var, "n"]], CasLm, CasVm, Mfr, #{}, [nil, nil, Cmod0]))),
    CasOk = ((not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 11, 29, -48]))) andalso (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 11, 29, -64]))) andalso (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 11, 29, -80]))) andalso (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['str-x', 11, 31, 0])))),
    _E4b = case al_truthy(CasOk) of
        true -> nil;
        false -> error("l.cas x11 preservation check failed")
    end,
    LepSt = xa_be_a64_load_extra_params(true, nil, Mfr, [nil, nil, Cmod0]),
    _E4c = case al_truthy(xa_be_a64_ir_has_exact_op_p(al_nth(0, LepSt), ['str-x', 31, 28, 200])) of
        true -> nil;
        false -> error("load-extra-params stale [x28+200] check failed")
    end,
    QfR = xa_be_a64_init_qval(al_f64(1.5), 0, 0, Cmod0, nil),
    QvR = xa_be_a64_init_qval(xa_be_a64_norm_qval(al_vec([10, al_vec([20, 30])])), 0, 0, Cmod0, nil),
    _E4d = case (al_truthy(xa_be_a64_ir_has_exact_op_p(al_nth(2, QfR), ['add-i', 0, 0, 5])) andalso (al_nth(0, QvR) >= 4)) of
        true -> nil;
        false -> error("init-qval f64/nested-vec check failed")
    end,
    Sg17Ir = lists:reverse(al_nth(0, xa_be_a64_store_gpr([mem | -300], 17, [nil, nil, Cmod0]))),
    _E4e = case (al_truthy(xa_be_a64_ir_has_exact_op_p(Sg17Ir, ['str-x', 16, 31, 0])) andalso al_truthy(xa_be_a64_ir_has_exact_op_p(Sg17Ir, ['ldr-x', 16, 31, 0])) andalso al_truthy(xa_be_a64_ir_has_exact_op_p(Sg17Ir, ['str-x', 17, 16, 0]))) of
        true -> nil;
        false -> error("store-gpr x17 deep-slot x16 save/restore check failed")
    end,
    _E4f = case (al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stp-pre', 14, 15, 31, -2])) andalso al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['ldp-post', 14, 15, 31, 2])) andalso (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 14, 29, -80])))) of
        true -> nil;
        false -> error("emit-atomic t2/t3 stack save check failed")
    end,
    SpOffIr = lists:reverse(xa_be_a64_emit_store_off_onto(x, 17, 31, -300, 31, nil)),
    _E4g = case al_truthy(xa_be_a64_ir_has_exact_op_p(SpOffIr, ['sub-i', 15, 31, 284])) of
        true -> nil;
        false -> error("emit-store-off-onto rn=31 offset adjust check failed")
    end,
    BadChk = xa_be_a64_check_ir_opts([[lbl, "f"], [ret]], nil, 0, nil),
    BadBig = xa_be_a64_check_ir_opts([[lbl, "f"], [movz, 0, 184467440737095516160, 0], [ret]], nil, 0, true),
    BadStl = xa_be_a64_check_ir_opts([[lbl, "f"], ['stlxr-x', 8, 8, 9], [ret]], nil, 0, true),
    BadOrd = xa_be_a64_check_ir_opts([[lbl, "f"], ['mov-rr', 29, 31], ['stp-pre', 29, 30, 31, -2], [ret]], true, 0, true),
    M4bSysOk = ((xa_be_a64_sys_num("fchmod") =:= 52) andalso (xa_be_a64_sys_num("fchmodat") =:= 53) andalso (xa_be_a64_sys_num("prctl") =:= 167) andalso (xa_be_a64_sys_num("accept4") =:= 242) andalso (xa_be_a64_sys_num("prlimit64") =:= 261) andalso (xa_be_a64_sys_num("seccomp") =:= 277) andalso (xa_be_a64_sys_num("statx") =:= 291) andalso (xa_be_a64_sys_num("close_range") =:= 436)),
    M4bSrc = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))",
    M4bPr = xa_air_parse_str(M4bSrc),
    M4bMod = case al_truthy(al_car(M4bPr)) of
        true -> al_cdr(M4bPr);
        false -> error(("m4b a64 parse: " ++ al_cdr(M4bPr)))
    end,
    M4bCr = xa_be_a64_compile_mod_opts(M4bMod, Fmap, Cmod0, nil, true),
    _M4bChk = case al_truthy(xa_air_err_p(M4bCr)) of
        true -> error(al_cdr(M4bCr));
        false -> nil
    end,
    M4bIrs = al_nth(0, al_cdr(M4bCr)),
    IrAl = al_nth(0, M4bIrs),
    IrFl = al_nth(1, M4bIrs),
    IrSy = al_nth(2, M4bIrs),
    TrIr = xa_be_a64_trampoline_ir(),
    TrStubs = [[lbl, "rt_sigaction_ign_pipe"], [ret], [lbl, "rt_init_main_stk"], [ret], [lbl, "rt_intern_buf"], [ret], [lbl, "xa_init_program"], [ret], [lbl, "rt_freeze_const_globals"], [ret], [lbl, "rt_w1s_str_from_cstr"], [ret], [lbl, "rt_b_cons"], [ret], [lbl, "rt_sandbox_worker_main"], [ret], [lbl, "rt_find_export"], [ret], [lbl, "rt_b_string_to_number"], [ret], [lbl, "rt_b_parse_lisp"], [ret], [lbl, "rt_b_car"], [ret], [lbl, "rt_b_cdr"], [ret], [lbl, "rt_b_reverse"], [ret], [lbl, "rt_apply_list"], [ret], [lbl, "rt_b_format_sexp"], [ret], [lbl, "rt_write_cstr"], [ret], [lbl, "rt_gc_run"], [ret], [lbl, "rt_err_notfn"], [ret], [lbl, "rt_err_arity"], [ret], [lbl, "rt_err_arity_clo"], [ret], [lbl, "rt_err_not_vec"], [ret], [lbl, "rt_sb_stack_err"], [ret], [lbl, "rt_err_catch_depth"], [ret], [lbl, "rt_arena_unwind_to"], [ret], [lbl, "rt_arena_unwind_to_depth"], [ret], [lbl, "rt_b_vec"], [ret], [lbl, "rt_fatal_str"], [ret], [lbl, "rt_cli_file_arg"], [ret], [lbl, "rt_cli_aln_file_arg"], [ret], [lbl, "rt_cli_emit_result"], [ret], [lbl, "rt_w2s_jit_cli_exec"], [ret], [lbl, "rt_w2s_jit_cli_cleanup"], [ret]],
    TrElf = xa_be_a64_emit_elf(xa_append_fast(TrIr, TrStubs), xa_append_fast(xa_be_a64_rt_data_for(nil), [[lbl, "xa_exports_table"], [u64, 0], [u64, 0], [u64, 0]]), 0),
    ShkUPr = xa_air_parse_str("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))"),
    ShkU = case al_truthy(al_car(ShkUPr)) of
        true -> al_cdr(ShkUPr);
        false -> error("shk_u parse")
    end,
    ShkRt = xa_be_a64_shake_rt_fns(ShkU, xa_air_rt_core_mod("aarch64"), nil),
    ShkFns = xa_air_mod_funcs(ShkRt),
    M4bOk = case al_truthy(M4bSysOk) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrAl, 'stp-pre')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrAl, 'sub-i')) of true -> case al_truthy(al_car(xa_be_a64_check_ir_opts(IrAl, nil, 0, nil))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'mrs-ctr-el0')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'dc-cvau')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'dsb-ish')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'ic-ivau')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrFl, isb)) of true -> case al_truthy(al_car(xa_be_a64_check_ir_opts(IrFl, nil, 0, nil))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrSy, svc)) of true -> case al_truthy(al_car(xa_be_a64_check_ir_opts(IrSy, nil, 0, nil))) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_call_clo")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_call_clo_vec")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_clone_thread")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_jit_invoke_tramp")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_sb_longjmp")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_b_xa_try")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_try_catch")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_unwind_return")) of true -> case (al_car(TrElf) > 65536) of true -> case al_truthy(al_nth(3, xa_be_a64_rt_abi("rt_b_i64_vec_ref"))) of true -> case (al_nth(1, xa_be_a64_rt_abi("rt_call_clo_vec")) =:= 2) of true -> case (al_nth(1, xa_be_a64_rt_abi("rt_clone_thread")) =:= 4) of true -> case (al_nth(1, xa_be_a64_rt_abi("rt_jit_invoke_tramp")) =:= 7) of true -> case (al_nth(1, xa_be_a64_rt_abi("rt_sb_longjmp")) =:= 1) of true -> case (not al_null(xa_air_rt_find_fn(ShkFns, "rt_b_cons"))) of true -> case (not al_null(xa_air_rt_find_fn(ShkFns, "rt_gc_run"))) of true -> case al_null(xa_air_rt_find_fn(ShkFns, "rt_b_reverse")) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, [movz, 17, 65520, 0])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, [movk, 17, 253, 1])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['str-x', 17, 16, 4040])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['mov-rr', 17, 31])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['cmp-r', 16, 17])) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['cmp-r', 16, 31]))) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, ".La_ccv_nomv")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, ".La_ccv_stk_ok")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, ".La_cli_chk_raw")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(xa_be_a64_rt_data_for(nil), "rt_opt_sbworker")) of true -> xa_be_a64_ir_has_exact_op_p(al_cdr(xa_be_a64_init_program_ir(Cmod0, "helper", Fmap)), [bcond, "ne", ".La_skip_top"]); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    LimOk = case al_truthy(xa_be_a64_mv_off_ok_p(11)) of true -> case (not al_truthy(xa_be_a64_mv_off_ok_p(12))) of true -> case al_truthy(xa_be_a64_fp_ret_count_ok_p(8)) of true -> case (not al_truthy(xa_be_a64_fp_ret_count_ok_p(9))) of true -> case al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, gpr)) of true -> case (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1024, gpr))) of true -> case al_truthy(xa_be_a64_extra_arg_slot_ok_p(1022, simd)) of true -> (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, simd))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    ErNojit = xa_be_a64_extra_roots(Cmod0, nil, nil),
    ErJit = xa_be_a64_extra_roots(Cmod0, nil, true),
    StubsNj = xa_be_a64_unused_jit_cli_stubs(ShkRt),
    GateOk = case (not al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", ErNojit))) of true -> case (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", ErNojit))) of true -> case (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", ErNojit))) of true -> case al_truthy(xa_be_a64_in_list_p("rt_cli_file_arg", ErNojit)) of true -> case al_truthy(xa_be_a64_in_list_p("rt_cli_aln_file_arg", ErNojit)) of true -> case al_truthy(xa_be_a64_in_list_p("rt_cli_emit_result", ErNojit)) of true -> case al_truthy(xa_be_a64_in_list_p("rt_b_format_sexp", ErNojit)) of true -> case al_truthy(xa_be_a64_in_list_p("rt_b_parse_lisp", ErNojit)) of true -> case al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", ErJit)) of true -> case al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", ErJit)) of true -> case al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", ErJit)) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(StubsNj, "rt_sandbox_worker_main")) of true -> case al_truthy(xa_be_a64_ir_has_lbl_def_p(StubsNj, "rt_w2s_jit_cli_exec")) of true -> xa_be_a64_ir_has_lbl_def_p(StubsNj, "rt_w2s_jit_cli_cleanup"); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    RxVm = xa_sb_put("b", 0, xa_sb_put("i", 1, xa_sb_put("v", 2, #{}))),
    RxLm = xa_sb_put(0, "x0", xa_sb_put(1, "x1", xa_sb_put(2, "x2", #{}))),
    RxL64 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0]], "i64", RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxL32 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx([gpr | 2], [['imm-type', "i32"], [var, "b"], [var, "i"], ['imm-i', 4], ['imm-i', 0]], "i32", RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxL1 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 1], ['imm-i', 0]], "i64", RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxLf64 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx([fpr | 0], [['imm-type', "f64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0]], "f64", RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxS64 = lists:reverse(al_nth(0, xa_be_a64_emit_storex([['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0], [var, "v"]], #{}, RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxS32 = lists:reverse(al_nth(0, xa_be_a64_emit_storex([['imm-type', "i32"], [var, "b"], [var, "i"], ['imm-i', 4], ['imm-i', 0], [var, "v"]], #{}, RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxD16 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 16]], "i64", RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxSc3 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 3], ['imm-i', 0]], "i64", RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    RxOk = case (xa_be_a64_inst_word(['ldr-rx', 0, 1, 2, 1], 0, #{}) =:= 4167202848) of true -> case (xa_be_a64_inst_word(['ldrsw-rx', 0, 1, 2, 1], 0, #{}) =:= 3097655328) of true -> case (xa_be_a64_inst_word(['str-rx', 0, 1, 2, 0], 0, #{}) =:= 4163004448) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxL64, ['ldr-rx', 2, 0, 1, 1])) of true -> case (xa_list_len(RxL64) =:= 1) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxL32, ['ldrsw-rx', 2, 0, 1, 1])) of true -> case (xa_be_a64_ir_count_op_loop(RxL32, sbfm, 0) =:= 0) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxL1, ['ldr-rx', 2, 0, 1, 0])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxLf64, ['ldr-rd', 0, 0, 1, 1])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxS64, ['str-rx', 2, 0, 1, 1])) of true -> case (xa_list_len(RxS64) =:= 1) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxS32, ['str-rw', 2, 0, 1, 1])) of true -> case (xa_list_len(RxS32) =:= 1) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxD16, ['add-i', 16, 0, 16])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(RxD16, ['ldr-rx', 2, 16, 1, 1])) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(RxSc3, 'ldr-rx'))) of true -> case al_truthy(al_car(xa_be_a64_check_ir_opts([[lbl, "f"] | xa_append_fast(RxL64, [[ret]])], nil, 0, true))) of true -> case al_truthy(al_car(xa_be_a64_check_ir_opts([[lbl, "f"] | xa_append_fast(RxL32, [[ret]])], nil, 0, true))) of true -> al_car(xa_be_a64_check_ir_opts([[lbl, "f"] | xa_append_fast(RxS64, [[ret]])], nil, 0, true)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    CbzLbls = xa_sb_put("t", [4194488 | true], #{}),
    WCbz = xa_be_a64_inst_word([cbz, 0, "t"], 4194480, CbzLbls),
    WCbnz = xa_be_a64_inst_word([cbnz, 1, "t"], 4194480, CbzLbls),
    WCbzFar = xa_be_a64_cbz_far_words(nil, 0, "t", 4194480, CbzLbls),
    BadCbz = xa_be_a64_check_ir_opts([[lbl, "f"], [cbz, 31, "f"], [ret]], nil, 0, true),
    WidenCbz = xa_be_a64_layout_code_fixpoint([[lbl, "s"], [cbz, 0, "far"], [zeros, 1048580], [lbl, "far"], [ret]], 0, 0),
    RtFullPr = xa_air_rt_full_mod_and_lbl_map("aarch64"),
    RtShkPr = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", ShkU, nil, nil),
    R3Src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= ((h i64) (ov b1)) (l.mul.ovf x (i 3)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))",
    R3Pr = xa_air_parse_str(R3Src),
    R3Mod = case al_truthy(al_car(R3Pr)) of
        true -> al_cdr(R3Pr);
        false -> error(("r3 parse: " ++ al_cdr(R3Pr)))
    end,
    R3Fmap = xa_sb_put("leaf_ok", ["xfn_leaf_ok", "xclo_leaf_ok", 3], xa_sb_put("leaf_need_frame", ["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2], xa_sb_put("leaf_mulh", ["xfn_leaf_mulh", "xclo_leaf_mulh", 2], xa_sb_put("tbz_demo", ["xfn_tbz_demo", "xclo_tbz_demo", 2], xa_sb_put("mem_ops", ["xfn_mem_ops", "xclo_mem_ops", 3], #{}))))),
    R3Cr = xa_be_a64_compile_mod_opts(R3Mod, R3Fmap, Cmod0, nil, true),
    _R3Chk = case al_truthy(xa_air_err_p(R3Cr)) of
        true -> error(al_cdr(R3Cr));
        false -> nil
    end,
    R3Irs = al_nth(0, al_cdr(R3Cr)),
    IrLeafOk = al_nth(0, R3Irs),
    IrLeafFr = al_nth(1, R3Irs),
    IrLeafMulh = al_nth(2, R3Irs),
    IrTbz = al_nth(3, R3Irs),
    IrMem = al_nth(4, R3Irs),
    LfFn = al_nth(1, xa_air_mod_funcs(R3Mod)),
    Lf2p = xa_be_a64_compile_fn_opts(LfFn, R3Fmap, #{}, Cmod0, nil, true),
    LfId2p = xa_cmod_xcmid(al_nth(1, al_cdr(Lf2p))),
    IrHelper = al_nth(0, Irs),
    SkipForms = [[lbl, "s"], [bcond, "eq", "e"], [zeros, 4096], [lbl, "e"], [ret]],
    SkipLay = xa_be_a64_layout_code_fixpoint(SkipForms, 0, 0),
    WTbz = xa_be_a64_inst_word([tbz, 0, 3, "t"], 4194480, CbzLbls),
    WTbnz = xa_be_a64_inst_word([tbnz, 1, 35, "t"], 4194480, CbzLbls),
    WTbzFar = xa_be_a64_tbz_far_words(nil, 0, 3, "t", 4194480, CbzLbls),
    BadTbz = xa_be_a64_check_ir_opts([[lbl, "f"], [tbz, 0, 64, "f"], [ret]], nil, 0, true),
    BadNumlbl = xa_be_a64_check_ir_opts([[lbl, "f"], [b, 999999], [ret]], nil, 0, true),
    WidenTbz = xa_be_a64_layout_code_fixpoint([[lbl, "s"], [tbz, 0, 3, "far"], [zeros, 32772], [lbl, "far"], [ret]], 0, 0),
    LblNewR = xa_be_a64_new_lbl(".Ltst_", [nil, nil, Cmod0]),
    BlkLblR = xa_be_a64_alloc_blk_lbls(0, 2, #{}, Cmod0),
    XaoTbzLoc = xa_be_a64_enc_text_xao([[lbl, "fn_t"], [lbl, 12345], [tbz, 0, 3, 12345], [ret]]),
    XaoTbzExt = xa_be_a64_enc_text_xao([[lbl, "fn_e"], [tbnz, 1, 33, "ext_tgt"], [ret]]),
    MhVm = xa_sb_put("d", 0, xa_sb_put("a", 1, xa_sb_put("b", 2, #{}))),
    MhLm = xa_sb_put(0, ['raw-slot', 0], xa_sb_put(1, ['raw-slot', 1], xa_sb_put(2, ['raw-slot', 2], #{}))),
    MhFr = ['a64-frame', nil, nil, 0, 0, 0, 0, nil, nil, nil, nil, xa_sb_put(0, -16, xa_sb_put(1, -24, xa_sb_put(2, -32, #{}))), -48, -64, -80, -96, 96, #{}, nil, #{}, nil, 0, 0, #{}],
    MhCtx = [Fmap, #{}, MhLm, MhVm, MhFr, nil, #{}, #{}, #{}],
    MhIns = xa_air_mk_inst([["d", "i64"]], "l.umulh", [[var, "a"], [var, "b"]], nil, nil, nil),
    MhIr = lists:reverse(al_nth(0, xa_be_a64_lower_inst(MhIns, 0, Mfn, MhCtx, [nil, nil, Cmod0]))),
    MirNoHnd = xa_be_a64_build_mir(al_nth(0, xa_air_mod_funcs(R3Mod)), xa_air_ra_target_a64()),
    MirWHnd = xa_be_a64_build_mir(al_nth(4, xa_air_mod_funcs(Lmod)), xa_air_ra_target_a64()),
    R4Ok = case (al_nth(2, SkipLay) =:= SkipForms) of true -> case is_number(al_car(LblNewR)) of true -> case is_number(xa_sb_get_val(0, al_car(BlkLblR))) of true -> case is_number(xa_sb_get_val(1, al_car(BlkLblR))) of true -> case (al_nth(2, XaoTbzLoc) =:= [["fn_t" | 0]]) of true -> case al_null(al_nth(3, XaoTbzLoc)) of true -> case (al_nth(3, XaoTbzExt) =:= [["TEXT_REL_A64_JUMP26", 4, "ext_tgt"]]) of true -> case al_null(al_car(BadTbz)) of true -> case al_null(al_car(BadNumlbl)) of true -> case (WTbz == 907542592) of true -> case (WTbnz == 3071803457) of true -> case (al_car(WTbzFar) == 924319808) of true -> case (al_cdr(WTbzFar) == 335544321) of true -> case al_truthy(xa_be_a64_ir_has_op_p(al_nth(2, WidenTbz), 'tbz-far')) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, 'stp-pre'))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, smulh)) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, umulh)) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, 'stur-x'))) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['ldur-x', 16, 29, -24])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['ldur-x', 17, 29, -32])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, [umulh, 16, 16, 17])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['stur-x', 16, 29, -16])) of true -> case (xa_list_len(MhIr) =:= 4) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['stur-x', 11, 29, -48]))) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrLeafOk, ['str-x', 31, 28, 224])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrHelper, ['str-x', 16, 28, 224])) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrHelper, 'stp-off')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrHelper, 'ldp-off')) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(IrTbz, 'and-bm'))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrTbz, tbnz)) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrTbz, tbz)) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, [movz, 21, 64, 1])) of true -> ((not al_null(al_nth(0, MirNoHnd))) andalso (not al_null(al_nth(0, MirWHnd)))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    R3Ok = case (WCbz == 3019898944) of true -> case (WCbnz == 3036676161) of true -> case (al_car(WCbzFar) == 3036676160) of true -> case (al_cdr(WCbzFar) == 335544321) of true -> case al_null(al_car(BadCbz)) of true -> case al_truthy(xa_be_a64_ir_has_op_p(al_nth(2, WidenCbz), 'cbz-far')) of true -> case (not al_null(xa_sb_get("rt_call_clo_vec", al_cdr(RtFullPr)))) of true -> case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(al_car(RtShkPr)), "rt_b_cons"))) of true -> case (not al_null(xa_sb_get("rt_gc_entry", al_cdr(RtShkPr)))) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(IrReg, 'stp-pre'))) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, 'stp-pre'))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrLeafFr, 'stp-pre')) of true -> case (LfId2p =:= (xa_cmod_xcmid(Cmod0) + 3)) of true -> case (al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, cbz)) orelse al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, cbnz))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrArith, csel)) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, csel)) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrLeafOk, [csel, 2, 16, 31, "ne"])) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'ldr-x')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'str-x')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrMem, cbz)) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'subs-i')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'ldr-b')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'str-b')) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_b_lt")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_b_gt")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_b_le")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_b_ge")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_b_num_eq")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_b_nth")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_f64_both")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_big_cmp_abs")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_el_core")) of true -> case al_truthy(xa_be_a64_rt_nogc_p("rt_ryu_ent_mv")) of true -> ((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_int"))) andalso (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_to_int"))) andalso (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_to_number"))) andalso (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_ref"))) andalso (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_elt")))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    SbTrIr = xa_be_a64_tramp_sb_ir(),
    IrClo = al_nth(4, Irs),
    AbiF64str = xa_be_a64_rt_abi("rt_f64_to_str_raw"),
    Bm0 = xa_be_a64_encode_bitmask(6148914691236517205),
    ImmBm0 = lists:reverse(xa_be_a64_emit_imm64_onto(0, 6148914691236517205, nil)),
    PeepIn = [[lbl, "fn"], ['mov-rr', 0, 0], ['add-i', 1, 1, 0], ['sub-i', 2, 2, 0], [b, 10], [lbl, 10], ['stur-x', 2, 29, -16], ['ldur-x', 3, 29, -16], ['mov-rr', 3, 2], ['mov-rr', 2, 3], ['stur-x', 4, 29, -24], ['ldur-x', 4, 29, -24], ['stur-x', 31, 29, -16], ['ldur-x', 0, 29, -16], [ret]],
    PeepOut = xa_be_a64_peephole(PeepIn),
    Sd16Ir = lists:reverse(al_nth(0, xa_be_a64_emit_storex([['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 16], [var, "v"]], #{}, RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]))),
    OvfAddR = xa_be_a64_emit_alu_ovf_core('add-ovf', [gpr | 0], nil, nil, [var, "b"], ['imm-i', 42], RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]),
    AddcNegR = xa_be_a64_emit_alu_ovf_core('add-c', [gpr | 0], nil, nil, [var, "b"], ['imm-i', -1], RxLm, RxVm, Mfr, #{}, [nil, nil, Cmod0]),
    FmaVm = xa_sb_put("d", 0, xa_sb_put("a", 1, xa_sb_put("b", 2, xa_sb_put("c", 3, #{})))),
    FmaLm = xa_sb_put(0, "d0", xa_sb_put(1, "d1", xa_sb_put(2, "d2", xa_sb_put(3, ['raw-slot', 0], #{})))),
    FmaIr = lists:reverse(al_nth(0, xa_be_a64_emit_fma([gpr | -1], "f64", [var, "a"], [var, "b"], [var, "c"], FmaLm, FmaVm, Mfr, #{}, [nil, nil, Cmod0]))),
    R5Src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))",
    R5Pr = xa_air_parse_str(R5Src),
    R5Mod = case al_truthy(al_car(R5Pr)) of
        true -> al_cdr(R5Pr);
        false -> error(("r5 parse: " ++ al_cdr(R5Pr)))
    end,
    R5Fmap = xa_sb_put("r5_tst", ["xfn_r5_tst", "xclo_r5_tst", 1], xa_sb_put("r5_mcp24", ["xfn_r5_mcp24", "xclo_r5_mcp24", 2], xa_sb_put("r5_mcp_big", ["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2], xa_sb_put("r5_f64str", ["xfn_r5_f64str", "xclo_r5_f64str", 1], xa_sb_put("r5_trap_leaf", ["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1], #{}))))),
    R5Cr = xa_be_a64_compile_mod_opts(R5Mod, R5Fmap, Cmod0, nil, true),
    _R5Chk = case al_truthy(xa_air_err_p(R5Cr)) of
        true -> error(al_cdr(R5Cr));
        false -> nil
    end,
    R5Irs = al_nth(0, al_cdr(R5Cr)),
    IrR5Tst = al_nth(0, R5Irs),
    IrR5Mcp = al_nth(1, R5Irs),
    IrR5McpBig = al_nth(2, R5Irs),
    IrR5F64 = al_nth(3, R5Irs),
    IrR5Trap = al_nth(4, R5Irs),
    ShkF64 = xa_be_a64_shake_rt_fns(R5Mod, xa_air_rt_full_mod("aarch64"), nil),
    BtblA64 = xa_be_a64_x86data_to_a64_loop([[0, "xa_exports_table"], [46, 0], [46, 1112817986], [46, 0]], nil),
    PkSst = xa_be_a64_stream_add_fn_ir([[lbl, "_start"], [lbl, 1], ['adr-lbl', 0, "msg"], [cbz, 0, 1], [bcond, "eq", "ext_miss"], [movz, 8, 93, 0], [svc, 0]], 0, xa_be_a64_stream_new(0, nil)),
    PkCh0 = xa_be_a64_stream_finish_chunk(PkSst),
    PkCh1 = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir([[lbl, "ext_miss"], [ret]], 0, xa_be_a64_stream_new(0, nil))),
    PkElf = xa_be_a64_par_merge_packed([PkCh0, PkCh1], [[lbl, "msg"], [bytes, "ok"], [zeros, 6]], 0),
    R5Ok = case al_truthy(xa_be_a64_packed_far_unconditional_selftest()) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, ['ldur-x', 0, 29, -240])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, [bl, "rt_arena_unwind_to_depth"])) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, [bl, "rt_arena_unwind_to"]))) of true -> case al_truthy(xa_be_a64_in_list_p("rt_arena_unwind_to_depth", ErNojit)) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrClo, [blr, 16])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrClo, [bl, "rt_call_clo"])) of true -> case (al_nth(1, AbiF64str) =:= 1) of true -> case al_null(al_nth(2, AbiF64str)) of true -> case (al_nth(3, AbiF64str) =:= true) of true -> case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_f64_to_str_raw"))) of true -> case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_ryu_format"))) of true -> case (xa_be_a64_inst_word([madd, 0, 1, 2, 3], 0, #{}) =:= 2600602656) of true -> case (not (Bm0 =:= nil orelse Bm0 =:= [])) of true -> case (al_nth(0, Bm0) =:= 0) of true -> case (xa_list_len(ImmBm0) =:= 1) of true -> case al_truthy(xa_be_a64_ir_has_op_p(ImmBm0, 'orr-bm0')) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['mov-rr', 3, 2])) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['mov-rr', 0, 0]))) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['mov-rr', 2, 3]))) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['add-i', 1, 1, 0]))) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, [b, 10]))) of true -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['ldur-x', 4, 29, -24]))) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['stur-x', 31, 29, -16])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['ldur-x', 0, 29, -16])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(Sd16Ir, ['add-i', 16, 0, 16])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(Sd16Ir, ['str-rx', 2, 16, 1, 1])) of true -> case al_truthy(xa_be_a64_ir_has_op_p(lists:reverse(al_nth(0, al_cdr(OvfAddR))), 'adds-i')) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(lists:reverse(al_nth(0, al_cdr(AddcNegR))), 'subs-i'))) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(FmaIr, 'stur-d'))) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(FmaIr, ['fmadd-d', 30, 1, 30, 31])) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrR5Tst, 'tst-bm')) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(IrR5Tst, 'and-bm'))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'ldp-off')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'stp-off')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'ldr-x')) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'str-x')) of true -> case (not al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'cmp-i'))) of true -> case al_truthy(xa_be_a64_ir_has_op_p(IrR5McpBig, 'cmp-i')) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5F64, [bl, "rt_f64_to_str_raw"])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, ['stp-pre', 29, 30, 31, -2])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, ['mov-rr', 29, 31])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, [bl, "rt_err_i64_val"])) of true -> case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, [brk, 0])) of true -> ((not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_print_backtrace"))) andalso (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_bt_scan_any"))) andalso (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_bt_scan_tbl"))) andalso (al_nth(2, BtblA64) =:= [u64, 1112817986]) andalso (al_car(PkElf) > 65536)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    case (al_truthy(xa_be_a64_far_unconditional_selftest()) andalso al_null(al_car(BadChk)) andalso al_null(al_car(BadBig)) andalso al_null(al_car(BadStl)) andalso al_null(al_car(BadOrd)) andalso al_truthy(M4bOk) andalso al_truthy(LimOk) andalso al_truthy(GateOk) andalso al_truthy(RxOk) andalso al_truthy(R3Ok) andalso al_truthy(R4Ok) andalso al_truthy(R5Ok)) of
        true -> true;
        false -> error(("a64 selftest failed: " ++ format_sexp([m4b, M4bOk, lim, LimOk, gate, GateOk, rx, RxOk, r3, R3Ok, r4, R4Ok, r5, R5Ok, wcbz, WCbz, wcbnz, WCbnz, wcfar, WCbzFar, badcbz, al_car(BadCbz), widen, xa_be_a64_ir_has_op_p(al_nth(2, WidenCbz), 'cbz-far'), 'reg-stp', xa_be_a64_ir_has_op_p(IrReg, 'stp-pre'), 'leaf-stp', xa_be_a64_ir_has_op_p(IrLeafOk, 'stp-pre'), 'lfr-stp', xa_be_a64_ir_has_op_p(IrLeafFr, 'stp-pre'), lfid, LfId2p, c0id, xa_cmod_xcmid(Cmod0), 'arith-csel', xa_be_a64_ir_has_op_p(IrArith, csel), 'leaf-csel', xa_be_a64_ir_has_op_p(IrLeafOk, csel), 'leaf-ir', IrLeafOk, 'mem-ir', IrMem, w64, xa_be_a64_inst_word(['ldr-rx', 0, 1, 2, 1], 0, #{}), w32, xa_be_a64_inst_word(['ldrsw-rx', 0, 1, 2, 1], 0, #{}), ws64, xa_be_a64_inst_word(['str-rx', 0, 1, 2, 0], 0, #{}), l64, RxL64, l32, RxL32, l1, RxL1, lf64, RxLf64, s64, RxS64, s32, RxS32, d16, RxD16, sc3, RxSc3])))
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

