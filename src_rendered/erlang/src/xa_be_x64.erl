% [Alien pure view (erlang) | 422 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xa_be_x64_fixnum_fits/1, xa_be_x64_i32_fits/1, xa_be_x64_align_up/2, xa_be_x64_max2/2, xa_be_x64_in_list_p/2, xa_be_x64_join_errs_loop/2, xa_be_x64_join_errs/1, xa_be_x64_hex_digit/1, xa_be_x64_parse_hex_loop/4, xa_be_x64_u64_to_i64/1, xa_be_x64_parse_hex_i64/1, xa_be_x64_float_special_bits/1, xa_be_x64_norm_qval_push_vec/4, xa_be_x64_norm_qval_map_alist/3, xa_be_x64_norm_qval_loop/2, xa_be_x64_norm_qval_take/4, xa_be_x64_norm_qval/1, xa_be_x64_fn_lbl/2, xa_be_x64_clo_lbl/2, xa_be_x64_fn_arity/2, xa_be_x64_c_clobbers/0, xa_be_x64_rt_variadic_p/1, xa_be_x64_rt_nogc_p/1, xa_be_x64_rt_fixed_arity_1/1, xa_be_x64_rt_fixed_arity_2/1, xa_be_x64_rt_abi/1, xa_be_x64_gpr_id/1, xa_be_x64_xmm_id/1, xa_be_x64_fr_counted_p/1, xa_be_x64_fr_frameless_p/1, xa_be_x64_fr_n_gc_ra/1, xa_be_x64_fr_max_stage/1, xa_be_x64_fr_n_tot/1, xa_be_x64_fr_stage_start/1, xa_be_x64_fr_saved_roots/1, xa_be_x64_fr_saved_raw_offs/1, xa_be_x64_fr_raw_map/1, xa_be_x64_fr_tmp0/1, xa_be_x64_fr_tmp1/1, xa_be_x64_fr_tmp2/1, xa_be_x64_fr_tmp3/1, xa_be_x64_fr_raw_sub/1, xa_be_x64_fr_tot_bytes/1, xa_be_x64_fr_vrep_m/1, xa_be_x64_fr_has_simd/1, xa_be_x64_fr_live_m/1, xa_be_x64_fr_prof_fid/1, xa_be_x64_fr_prof_off/1, xa_be_x64_fr_alloca_base/1, xa_be_x64_fr_alloca_map/1, xa_be_x64_fr_pos_after_prof/1, xa_be_x64_fr_top_used/1, xa_be_x64_fr_xloc_map/1, xa_be_x64_attr_flag_p/2, xa_be_x64_switch_jtbl_scan/5, xa_be_x64_switch_jtbl_info/2, xa_be_x64_scan_raw_slots/6, xa_be_x64_vregs_has_simd_p/3, xa_be_x64_split_raw_slots/5, xa_be_x64_map_16b_slots/3, xa_be_x64_map_8b_slots/3, xa_be_x64_extract_root_regs/2, xa_be_x64_map_saved_regs/3, xa_be_x64_count_params_kinds/3, xa_be_x64_count_args_kinds/4, xa_be_x64_extra_args_need_p/2, xa_be_x64_movs_need_tmp_p/1, xa_be_x64_parcopies_need_tmp_p/1, xa_be_x64_fn_has_any_call_p/3, xa_be_x64_insts_have_call_p/3, xa_be_x64_inst_stage_need/1, xa_be_x64_term_stage_need/1, xa_be_x64_blk_max_stage/4, xa_be_x64_inst_may_use_tmp_p/1, xa_be_x64_term_may_use_tmp_p/2, xa_be_x64_blk_uses_tmp_p/3, xa_be_x64_fn_uses_tmp_p/4, xa_be_x64_fn_max_stage/4, xa_be_x64_scan_blk_frame/5, xa_be_x64_scan_fn_frame/5, xa_be_x64_build_xloc_map/8, xa_be_x64_build_frame_opts/5, xa_be_x64_build_frame/4, xa_be_x64_resolve_loc_typed/3, xa_be_x64_resolve_loc/2, xa_be_x64_gc_slot_off/1, xa_be_x64_stage_slot_off/2, xa_be_x64_stage_argv_off/2, xa_be_x64_emit/2, xa_be_x64_emit_cold/2, xa_be_x64_new_lbl/2, xa_be_x64_op_gpr_id/1, xa_be_x64_op_xmm_id/1, xa_be_x64_pick_temp_loop/2, xa_be_x64_pick_gpr_temp/1, xa_be_x64_pick_xmm_temp/1, xa_be_x64_load_gpr/3, xa_be_x64_store_gpr/3, xa_be_x64_load_xmm/4, xa_be_x64_xmm_save_ins/4, xa_be_x64_xmm_rest_ins/4, xa_be_x64_store_xmm/4, xa_be_x64_mov_xloc/4, xa_be_x64_emit_parcopy_movs/3, xa_be_x64_new_data_lbl/2, xa_be_x64_emit_static_f64_box/3, xa_be_x64_emit_raw_str_data/3, xa_be_x64_raw_str_align_ok_p/1, xa_be_x64_bclo_align_ok_p/0, xa_be_x64_emit_byte_list_data/2, xa_be_x64_emit_i64_list_data/2, xa_be_x64_emit_i32_list_data/2, xa_be_x64_vec_to_list_loop/4, xa_be_x64_vec_to_list/1, xa_be_x64_load_const_reg/5, xa_be_x64_vreg_loc/4, xa_be_x64_load_op_gpr/8, xa_be_x64_load_op_xmm/7, xa_be_x64_const_i32_if_ok/3, xa_be_x64_store_const_xloc/5, xa_be_x64_move_op_to_xloc/8, xa_be_x64_mir_use_kind/1, xa_be_x64_mir_mk_use_cfg/5, xa_be_x64_mir_add_uses_nofixed/4, xa_be_x64_mir_add_uses_raw/9, xa_be_x64_mir_2addr_p/1, xa_be_x64_mir_def_fixed0/1, xa_be_x64_mir_build_defs_loop/12, xa_be_x64_mir_build_defs/11, xa_be_x64_mir_inst/5, xa_be_x64_collect_clo_self_insts/5, xa_be_x64_collect_clo_self_blks/5, xa_be_x64_mir_insts_loop/8, xa_be_x64_mir_insts_rev/9, xa_be_x64_mir_blocks_loop/14, xa_be_x64_build_mir/2, xa_be_x64_push_nil_slots/2, xa_be_x64_push_roots/2, xa_be_x64_save_raw_roots/2, xa_be_x64_restore_roots_counted/3, xa_be_x64_restore_roots_raw/2, xa_be_x64_emit_prof_entry/2, xa_be_x64_emit_prof_exit/2, xa_be_x64_collect_entry_names/2, xa_be_x64_fn_entry_aliases/2, xa_be_x64_emit_entry_aliases/2, xa_be_x64_emit_sb_fuel/1, xa_be_x64_emit_sb_fuel_loop/2, xa_be_x64_emit_prologue_opts/5, xa_be_x64_emit_prologue/3, xa_be_x64_emit_epilogue/2, xa_be_x64_live_vids_map/2, xa_be_x64_extra_arg_slot_ok_p/2, xa_be_x64_entry_param_split/10, xa_be_x64_load_extra_params/3, xa_be_x64_load_extra_params_loop/3, xa_be_x64_clo_self_pairs/4, xa_be_x64_emit_entry_params/8, xa_be_x64_mul_lea_sc/1, xa_be_x64_pow2_shift_loop/2, xa_be_x64_pow2_shift/1, xa_be_x64_w64_p/1, xa_be_x64_emit_alu_gpr/11, xa_be_x64_emit_alu_ovf_core/12, xa_be_x64_emit_alu_ovf/11, xa_be_x64_test0_cc/1, xa_be_x64_swap_cc/1, xa_be_x64_emit_cmp_flags_cc/9, xa_be_x64_emit_cmp_flags/8, xa_be_x64_emit_cmp_b1/9, xa_be_x64_emit_shift/12, xa_be_x64_wrap_reg_width/4, xa_be_x64_emit_divrem/10, xa_be_x64_emit_addr_add/8, xa_be_x64_load_from_mem/6, xa_be_x64_load_i16_safe/5, xa_be_x64_load_i16_atomic/8, xa_be_x64_emit_load_ex/10, xa_be_x64_emit_load/9, xa_be_x64_emit_sc_fence/2, xa_be_x64_store_to_mem/10, xa_be_x64_emit_store/7, xa_be_x64_emit_idx_addr_clean/10, xa_be_x64_sib_disp_val/1, xa_be_x64_imm_scale/1, xa_be_x64_sib_regs_ok_p/2, xa_be_x64_emit_loadx_ex/9, xa_be_x64_emit_loadx/8, xa_be_x64_emit_storex/7, xa_be_x64_emit_store_wb/6, xa_be_x64_emit_alloc_hdr/3, xa_be_x64_emit_alloc_const_fast/6, xa_be_x64_emit_alloc/10, xa_be_x64_emit_fill_clo_env/4, xa_be_x64_stage_args_loop/8, xa_be_x64_stage_argv_loop/8, xa_be_x64_scrub_stage_slots/3, xa_be_x64_scrub_stage_slots_loop/4, xa_be_x64_emit_clo_new/8, xa_be_x64_split_call_args/10, xa_be_x64_store_extra_call_args/7, xa_be_x64_store_extra_call_args_loop/8, xa_be_x64_load_imm_call_args/6, xa_be_x64_emit_fixed_args_setup/8, xa_be_x64_mv_reg_for_idx/1, xa_be_x64_emit_recv_fill_nil_xlocs/3, xa_be_x64_mv_build_parcopy_123/4, xa_be_x64_mv_off_ok_p/1, xa_be_x64_fp_ret_count_ok_p/1, xa_be_x64_emit_recv_mv_extra_4plus/5, xa_be_x64_drop_first_n/2, xa_be_x64_emit_mv_gpr_recv_core/6, xa_be_x64_vname_live_p/3, xa_be_x64_split_recv_dsts/9, xa_be_x64_emit_recv_results/5, xa_be_x64_args_all_gpr_p/2, xa_be_x64_emit_call_clo/8, xa_be_x64_emit_call_rt/8, xa_be_x64_emit_scrub_list/3, xa_be_x64_find_scrub_locs/2, xa_be_x64_move_stage_to_dsts/7, xa_be_x64_emit_arena_exit/9, xa_be_x64_emit_catch_enter/4, xa_be_x64_emit_clz_clean/7, xa_be_x64_load_op_xmm_typed/8, xa_be_x64_emit_xmm_binop_ex/12, xa_be_x64_emit_fcmp_flags/7, xa_be_x64_emit_fcmp/8, xa_be_x64_emit_cpuid_bit/8, xa_be_x64_emit_cpu_has/4, xa_be_x64_emit_tc_load/8, xa_be_x64_emit_tc_store_direct/7, xa_be_x64_emit_tc_store/6, xa_be_x64_sub64_mask/1, xa_be_x64_emit_sub64_atomic/9, xa_be_x64_vec_info/1, xa_be_x64_emit_v_load/8, xa_be_x64_emit_v_store/7, xa_be_x64_emit_v_broadcast/8, xa_be_x64_simd_lane_step/9, xa_be_x64_simd_lane_loop/11, xa_be_x64_emit_v_lane_op/11, xa_be_x64_emit_v_binop/9, xa_be_x64_op_xmm_reg/4, xa_be_x64_emit_soft_fma/11, xa_be_x64_emit_hw_fma/11, xa_be_x64_emit_hw_fma_core/11, xa_be_x64_emit_v_fma/8, xa_be_x64_pack_movemask_loop/6, xa_be_x64_emit_v_movemask/8, xa_be_x64_simd_red_float_step/6, xa_be_x64_simd_red_float_loop/9, xa_be_x64_simd_red_int_loop/8, xa_be_x64_emit_v_reduce/8, xa_be_x64_cmp_op_p/1, xa_be_x64_cmp_op_cc/1, xa_be_x64_sel_op_gpr/4, xa_be_x64_sel_arm_ok_p/4, xa_be_x64_const_flags_safe_p/1, xa_be_x64_emit_sel_load_gpr/5, xa_be_x64_emit_sel_cmov/7, xa_be_x64_emit_sel_branch/9, xa_be_x64_emit_select/9, xa_be_x64_emit_memcpy_imm_qwords/3, xa_be_x64_emit_memcpy_imm_bytes/3, xa_be_x64_emit_memcpy_imm/3, xa_be_x64_lower_inst/5, xa_be_x64_sys_num/1, xa_be_x64_emit_fma/10, xa_be_x64_bref_var_pairs/6, xa_be_x64_bref_edge_movs/3, xa_be_x64_const_edge_args/7, xa_be_x64_edge_has_const_p/1, xa_be_x64_bref_has_copies_p/3, xa_be_x64_emit_edge_copies_movs/5, xa_be_x64_emit_edge_copies/5, xa_be_x64_emit_jump_to_bref/6, xa_be_x64_load_imm_typed_args/6, xa_be_x64_partition_ret_args/5, xa_be_x64_typed_reg_pairs/7, xa_be_x64_store_mv_extra_typed/7, xa_be_x64_emit_ret/4, xa_be_x64_store_mv_extra/8, xa_be_x64_mv_reg_pairs_typed/7, xa_be_x64_emit_mv_fwd_epilogue/2, xa_be_x64_retguard_code/1, xa_be_x64_emit_tailcall_clo/5, xa_be_x64_emit_switch_arms/9, xa_be_x64_jtbl_prep_arms/6, xa_be_x64_emit_jtbl_data/5, xa_be_x64_emit_jtbl_tramps/5, xa_be_x64_emit_switch_jtbl/6, xa_be_x64_invert_cc/1, xa_be_x64_emit_cc_br/8, xa_be_x64_emit_fcmp2_br/8, xa_be_x64_count_ops_wl/2, xa_be_x64_count_insts_uses/4, xa_be_x64_count_fn_uses_blks/4, xa_be_x64_bref_var_count_loop/3, xa_be_x64_bref_subst_safe_loop/3, xa_be_x64_bref_subst_safe_p/4, xa_be_x64_bref_subst_args/4, xa_be_x64_bref_subst/3, xa_be_x64_and_test_info/6, xa_be_x64_fusible_br_kind/7, xa_be_x64_fusible_br_p/4, xa_be_x64_lower_fused_and_br/8, xa_be_x64_lower_fused_br/7, xa_be_x64_emit_trap_call/3, xa_be_x64_emit_trap_call_cold/3, xa_be_x64_trap_label/1, xa_be_x64_lower_term/6, xa_be_x64_collect_handler_params/7, xa_be_x64_emit_handler_entry/3, xa_be_x64_fusible_load_zext_p/3, xa_be_x64_lower_blk_insts/7, xa_be_x64_bool_join_info/3, xa_be_x64_build_bool_joins/5, xa_be_x64_resolve_bref/3, xa_be_x64_norm_term_bjoin/2, xa_be_x64_lower_blks_loop/4, xa_be_x64_partition_cold_order_ex/5, xa_be_x64_partition_cold_order/4, xa_be_x64_alloc_blk_lbls/4, xa_be_x64_chk_reg_p/1, xa_be_x64_chk_cc_p/1, xa_be_x64_chk_one_inst/3, xa_be_x64_chk_neg_rbp_p/1, xa_be_x64_ir_uses_neg_rbp_p/1, xa_be_x64_chk_scan_loop/10, xa_be_x64_chk_local_refs/3, xa_be_x64_check_ir_opts/4, xa_be_x64_ir_first_pushi/1, xa_be_x64_check_ir/3, xa_be_x64_peep_al_get/2, xa_be_x64_peep_al_del_copy/3, xa_be_x64_peep_al_del_and/3, xa_be_x64_peep_al_del_slot_reg/3, xa_be_x64_peep_al_del_slot_off/3, xa_be_x64_peep_local_lbl_p/1, xa_be_x64_peep_label_info/3, xa_be_x64_peep_flag_sink_p/1, xa_be_x64_peep_flag_transp_p/1, xa_be_x64_peep_flags_dead_next_p/3, xa_be_x64_peep_leading_lbl_p/2, xa_be_x64_peep_overwrites_gpr_p/2, xa_be_x64_peep_trim_acc_lbl/2, xa_be_x64_peep_single_gpr_def_p/1, xa_be_x64_peep_logic_op_p/1, xa_be_x64_peep_addsub_op_p/1, xa_be_x64_peep_fold_lea_load/2, xa_be_x64_peep_fold_lea_copy/2, xa_be_x64_peep_run/9, xa_be_x64_fn_has_jtbl_or_fp_p/5, xa_be_x64_blk_has_fp_get_p/3, xa_be_x64_peephole/4, xa_be_x64_ins_rbp_below_p/2, xa_be_x64_ir_uses_rbp_below_p/2, xa_be_x64_patch_prologue_sub/5, xa_be_x64_trim_frame/2, xa_be_x64_emit_fn_body_ex/18, xa_be_x64_gcd_split/6, xa_be_x64_gcd_skip_nils/3, xa_be_x64_gcd/5, xa_be_x64_gcd_last/1, xa_be_x64_gcd_cold_idx/3, xa_be_x64_gcd_set_count/4, xa_be_x64_emit_fn_body/17, xa_be_x64_compile_fn_with_tgt/7, xa_be_x64_compile_fn_opts/6, xa_be_x64_compile_fn/5, xa_be_x64_build_data_map_loop/2, xa_be_x64_compile_mod_loop_tgt/8, xa_be_x64_compile_mod_loop_opts/7, xa_be_x64_compile_mod_loop/6, xa_be_x64_compile_mod_full_opts/7, xa_be_x64_compile_mod_opts/5, xa_be_x64_compile_mod/4, xa_be_x64_jit_ext_tbl/2, xa_be_x64_jit_seed_tbl/3, xa_be_x64_jit_lookup_ext/2, xa_be_x64_jit_rel32_safe_p/2, xa_be_x64_jit_collect_lbls/2, xa_be_x64_jit_collect_irs_lbls/2, xa_be_x64_jit_norm_irs/2, xa_be_x64_jit_ext_target/2, xa_be_x64_cmod_reset_code/1, xa_be_x64_cmod_reset_hot/1, xa_be_x64_cmod_set_pure_o2/2, xa_be_x64_jit_free_ven_id/3, xa_be_x64_jit_add_veneer/5, xa_be_x64_jit_rw_branch/8, xa_be_x64_jit_rw_ins/6, xa_be_x64_jit_rw_loop/6, xa_be_x64_jit_rewrite_data/4, xa_be_x64_jit_stream_irs/6, xa_be_x64_emit_jit/6, xa_be_x64_jit_init_program_ir/3, xa_be_x64_jit_compile_irs/9, xa_be_x64_compile_jit_from_cmod/3, xa_be_x64_compile_jit/3, xa_be_x64_compile_jit_sandbox/4, xa_be_x64_check_all_fns_ir/2, xa_be_x64_ir_has_pushi_p/1, xa_be_x64_ir_has_op_p/2, xa_be_x64_ir_has_exact_op_p/2, xa_be_x64_ir_index_exact/3, xa_be_x64_ir_has_r10_copy_p/1, xa_be_x64_ir_has_lbl_ref_p/2, xa_be_x64_ir_has_lbl_def_p/2, xa_be_x64_ir_has_mov_reg_p/2, xa_be_x64_ir_has_src_reg_p/2, xa_be_x64_ir_count_op/3, xa_be_x64_tail_frame_test_loop/4, xa_be_x64_tail_frame_selftest/1, xa_be_x64_ir_fuel_tick_tgts/2, xa_be_x64_ir_has_fuel_stub_p/2, xa_be_x64_fuel_loop_tgts_ok_p/3, xa_be_x64_fuel_ticks_ok_p/3, xa_be_x64_ir_refs_fuel_p/1, xa_be_x64_jit_selftest/1, xa_be_x64_selftest/0]).
-export_type([xa_be_x64_str_list/0, xa_be_x64_i64_list/0, xa_be_x64_i64_pair/0, xa_be_x64_slot_map/0, xa_be_x64_reg_off_list/0, xa_be_x64_alist/2]).

%% Backend x86-64 type aliases (Wave 1+2 parameterized containers).
-type xa_be_x64_str_list() :: list(string()).

-type xa_be_x64_i64_list() :: list(integer()).

-type xa_be_x64_i64_pair() :: {integer(), integer()}.

-type xa_be_x64_slot_map() :: #{integer() => integer()}.

-type xa_be_x64_reg_off_list() :: list({string(), integer()}).

-type xa_be_x64_alist(K, V) :: list({K, V}).

%% Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
%% ([-2^60, 2^60 - 1]) so immediate constants can avoid heap bigint boxing.
xa_be_x64_fixnum_fits(N) ->
    ((N >= -1152921504606846976) andalso (N =< 1152921504606846975)).

%% Check whether a signed integer fits in x86-64's sign-extended imm32/disp32
%% encoding window ([-2^31, 2^31 - 1]) for compact ALU and memory forms.
xa_be_x64_i32_fits(N) ->
    ((N >= -2147483648) andalso (N =< 2147483647)).

%% Round a non-negative byte size up to the next multiple of the alignment
%% boundary for stack frames, SIMD spill slots, and static data objects.
% -spec xa_be_x64_align_up(integer(), integer()) -> integer().
xa_be_x64_align_up(N, Align) ->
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

%% Return the larger of two fixnums; used when sizing per-function staging slots.
% -spec xa_be_x64_max2(integer(), integer()) -> integer().
xa_be_x64_max2(A, B) ->
    case (A >= B) of
        true -> A;
        false -> B
    end.

%% Structural membership predicate over a list; used to avoid forbidden scratch
%% registers when picking temporary GPRs or XMM registers.
% -spec xa_be_x64_in_list_p(A, list(A)) -> boolean().
xa_be_x64_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_be_x64_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Tail-recursive accumulator that joins diagnostic items with "; " separators.
xa_be_x64_join_errs_loop(Errs, Acc) ->
    case (Errs =:= nil orelse Errs =:= []) of
        true -> Acc;
        false -> case (is_list(Errs) andalso Errs =/= []) of
            true -> S = case is_list(al_car(Errs)) of
                true -> al_car(Errs);
                false -> format_sexp(al_car(Errs))
            end,
            xa_be_x64_join_errs_loop(al_cdr(Errs), case (Acc =:= "") of
    true -> S;
    false -> xa_cat3(Acc, "; ", S)
end);
            false -> case is_list(Errs) of
                true -> Errs;
                false -> format_sexp(Errs)
            end
        end
    end.

%% Format a list of verification or checker error objects into one diagnostic string.
xa_be_x64_join_errs(Errs) ->
    xa_be_x64_join_errs_loop(Errs, "").

%% Convert an ASCII code point for '0'-'9', 'a'-'f', or 'A'-'F' to 0..15, or -1.
% -spec xa_be_x64_hex_digit(integer()) -> integer().
xa_be_x64_hex_digit(Cc) ->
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
xa_be_x64_parse_hex_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            D = xa_be_x64_hex_digit(al_at(S, I)),
            case (D < 0) of
                true -> Acc;
                false -> xa_be_x64_parse_hex_loop(S, al_wrap((I + 1)), N, ((Acc * 16) + D))
            end
    end.

%% Reinterpret an unsigned 64-bit integer above INT64_MAX as a signed two's-complement i64.
xa_be_x64_u64_to_i64(U) ->
    case (U > 9223372036854775807) of
        true -> (U - 18446744073709551616);
        false -> U
    end.

%% Parse a "0x..." hex float bit-pattern literal into a signed 64-bit bit pattern.
xa_be_x64_parse_hex_i64(S) ->
    xa_be_x64_u64_to_i64(xa_be_x64_parse_hex_loop(S, 2, al_len(S), 0)).

%% Map symbolic IEEE-754 special float literals (+inf, -inf, nan) to their
%% signed 64-bit bit patterns for static f64 boxing and immediate loads.
xa_be_x64_float_special_bits(S) ->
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
xa_be_x64_norm_qval_push_vec(V, I, N, Stk) ->
    case (I < 0) of
        true -> Stk;
        false -> xa_be_x64_norm_qval_push_vec(V, al_wrap((I - 1)), N, [[eval, al_at(V, I)] | Stk])
    end.

%% Convert a compile-time map literal into an association list for quote serialization.
% -spec xa_be_x64_norm_qval_map_alist(list(Tk), #{Tk => Tv}, xa_be_x64_alist(Tk, Tv)) -> xa_be_x64_alist(Tk, Tv).
xa_be_x64_norm_qval_map_alist(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xa_be_x64_norm_qval_map_alist(al_cdr(Ks), M, [[K | maps:get(K, M, nil)] | Acc])
    end.

%% Iterative stack machine that rewrites maps and vectors inside quoted AIR data
%% into tagged __xa_map_lit / __xa_vec_lit lists consumable by xa-cmod-add-quote.
xa_be_x64_norm_qval_loop(Stk, Valstk) ->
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
                    true -> Alist = xa_be_x64_norm_qval_map_alist(maps:keys(X), X, nil),
                    xa_be_x64_norm_qval_loop([[eval, Alist] | [[mkmap] | Rem]], Valstk);
                    false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                        true -> N = al_len(X),
                        xa_be_x64_norm_qval_loop(xa_be_x64_norm_qval_push_vec(X, al_wrap((N - 1)), N, [[mkvec, N] | Rem]), Valstk);
                        false -> case (is_list(X) andalso X =/= []) of
                            true -> xa_be_x64_norm_qval_loop([[eval, al_car(X)] | [[eval, al_cdr(X)] | [[mkcons] | Rem]]], Valstk);
                            false -> xa_be_x64_norm_qval_loop(Rem, [X | Valstk])
                        end
                    end
                end;
                false -> case (Tag =:= mkcons) of
                    true -> D = al_car(Valstk),
                    A = al_car(al_cdr(Valstk)),
                    xa_be_x64_norm_qval_loop(Rem, [[A | D] | al_cdr(al_cdr(Valstk))]);
                    false -> case (Tag =:= mkmap) of
                        true -> xa_be_x64_norm_qval_loop(Rem, [['__xa_map_lit' | al_car(Valstk)] | al_cdr(Valstk)]);
                        false -> case (Tag =:= mkvec) of
                            true -> xa_be_x64_norm_qval_take(al_nth(1, Cmd), Rem, Valstk, nil);
                            false -> xa_be_x64_norm_qval_loop(Rem, Valstk)
                        end
                    end
                end
            end
    end.

%% Pop k normalized elements off the value stack and wrap them in a __xa_vec_lit form.
xa_be_x64_norm_qval_take(K, Rem, Valstk, Acc) ->
    case (K =< 0) of
        true -> xa_be_x64_norm_qval_loop(Rem, [['__xa_vec_lit' | Acc] | Valstk]);
        false -> xa_be_x64_norm_qval_take(al_wrap((K - 1)), Rem, al_cdr(Valstk), [al_car(Valstk) | Acc])
    end.

%% Normalize a quoted constant datum (pairs, vectors, maps) for module quote interning.
xa_be_x64_norm_qval(X) ->
    xa_be_x64_norm_qval_loop([[eval, X]], nil).

%% Resolve an AIR function name to its x86-64 code label, defaulting to "xfn_<name>".
xa_be_x64_fn_lbl(Fname, FnLblMap) ->
    H = case (FnLblMap =:= nil orelse FnLblMap =:= []) of
        true -> nil;
        false -> maps:get(Fname, FnLblMap, nil)
    end,
    case (H =:= nil orelse H =:= []) of
        true -> ("xfn_" ++ Fname);
        false -> al_nth(0, H)
    end.

%% Resolve a function or __xa_b_ builtin name to its static closure label, keeping
%% builtin closure lookup immune to user-function label map hijacking.
xa_be_x64_clo_lbl(Fname, FnLblMap) ->
    case ((al_len(Fname) >= 7) andalso (al_sub(Fname, 0, 7) =:= "__xa_b_")) of
        true ->
            Bi = xa_builtin_info(al_sub(Fname, 7, al_len(Fname))),
            case (not (Bi =:= nil orelse Bi =:= [])) of
                true -> al_nth(2, Bi);
                false -> nil
            end;
        false ->
            H = case (FnLblMap =:= nil orelse FnLblMap =:= []) of
                true -> nil;
                false -> maps:get(Fname, FnLblMap, nil)
            end,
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

%% Look up a compiled function's declared fixed arity in the function label table, or -1.
xa_be_x64_fn_arity(Fname, FnLblMap) ->
    H = case (FnLblMap =:= nil orelse FnLblMap =:= []) of
        true -> nil;
        false -> maps:get(Fname, FnLblMap, nil)
    end,
    case (H =:= nil orelse H =:= []) of
        true -> -1;
        false -> al_nth(2, H)
    end.

%% Return all 25 caller-saved x86-64 registers (9 GPRs + 16 XMMs) clobbered
%% across C/runtime ABI calls.
% -spec xa_be_x64_c_clobbers() -> xa_be_x64_str_list().
xa_be_x64_c_clobbers() ->
    ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10", "r11", "xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15"].

%% Identify runtime entry points that use the variadic (argc, argv_ptr) ABI
%% instead of fixed SysV argument registers.
% -spec xa_be_x64_rt_variadic_p(string()) -> boolean().
xa_be_x64_rt_variadic_p(RtName) ->
    ((RtName =:= "rt_b_vec") orelse (RtName =:= "rt_b_list") orelse (RtName =:= "rt_b_append") orelse (RtName =:= "rt_b_string_append") orelse (RtName =:= "rt_b_print") orelse (RtName =:= "rt_b_print_err") orelse (RtName =:= "rt_b_funcall") orelse (RtName =:= "rt_b_apply") orelse (RtName =:= "rt_b_error") orelse (RtName =:= "rt_b_add") orelse (RtName =:= "rt_b_sub") orelse (RtName =:= "rt_b_mul") orelse (RtName =:= "rt_b_fx_sub_v") orelse (RtName =:= "rt_b_xa_jit_sandbox") orelse (RtName =:= "rt_b_xa_jit_sandbox_stats") orelse (RtName =:= "rt_b_xa_jit_sandbox_isolated")).

%% Whitelist runtime routines proven not to trigger GC so call.rt sites can omit
%% safepoint flags and avoid forcing a counted GC frame.
% -spec xa_be_x64_rt_nogc_p(string()) -> boolean().
xa_be_x64_rt_nogc_p(RtName) ->
    ((RtName =:= "rt_b_fx_add") orelse (RtName =:= "rt_b_fx_sub") orelse (RtName =:= "rt_b_fx_mul") orelse (RtName =:= "rt_b_fx_div") orelse (RtName =:= "rt_b_fx_mod") orelse (RtName =:= "rt_b_fx_lt") orelse (RtName =:= "rt_b_fx_gt") orelse (RtName =:= "rt_b_fx_le") orelse (RtName =:= "rt_b_fx_ge") orelse (RtName =:= "rt_b_fx_eq") orelse (RtName =:= "rt_b_fxand") orelse (RtName =:= "rt_b_fxor") orelse (RtName =:= "rt_b_fxxor") orelse (RtName =:= "rt_b_fxshl") orelse (RtName =:= "rt_b_fxshr") orelse (RtName =:= "rt_b_fx_sub_v") orelse (RtName =:= "rt_b_null") orelse (RtName =:= "rt_b_not") orelse (RtName =:= "rt_b_pairp") orelse (RtName =:= "rt_b_symbolp") orelse (RtName =:= "rt_b_stringp") orelse (RtName =:= "rt_b_numberp") orelse (RtName =:= "rt_b_functionp") orelse (RtName =:= "rt_b_vecp") orelse (RtName =:= "rt_b_mapp") orelse (RtName =:= "rt_b_pidp") orelse (RtName =:= "rt_b_slicep") orelse (RtName =:= "rt_b_futurep") orelse (RtName =:= "rt_b_f64p") orelse (RtName =:= "rt_b_f64_vecp") orelse (RtName =:= "rt_b_i64_vecp") orelse (RtName =:= "rt_b_f32_vecp") orelse (RtName =:= "rt_b_i32_vecp") orelse (RtName =:= "rt_b_u8_vecp") orelse (RtName =:= "rt_b_eq") orelse (RtName =:= "rt_b_equal") orelse (RtName =:= "rt_equal_bool") orelse (RtName =:= "rt_cmp") orelse (RtName =:= "rt_cmp_i") orelse (RtName =:= "rt_b_len") orelse (RtName =:= "rt_b_length") orelse (RtName =:= "rt_b_vec_len") orelse (RtName =:= "rt_b_string_length") orelse (RtName =:= "rt_b_slice_len") orelse (RtName =:= "rt_b_map_len") orelse (RtName =:= "rt_b_f64_vec_len") orelse (RtName =:= "rt_b_i64_vec_len") orelse (RtName =:= "rt_b_f32_vec_len") orelse (RtName =:= "rt_b_i32_vec_len") orelse (RtName =:= "rt_b_u8_vec_len") orelse (RtName =:= "rt_b_char_code") orelse (RtName =:= "rt_b_char_code_at") orelse (RtName =:= "rt_b_string_eq_at") orelse (RtName =:= "rt_b_string_find") orelse (RtName =:= "rt_b_f64_lt") orelse (RtName =:= "rt_b_f64_gt") orelse (RtName =:= "rt_b_f64_eq") orelse (RtName =:= "rt_b_i32_vec_ref") orelse (RtName =:= "rt_b_u8_vec_ref") orelse (RtName =:= "rt_b_u8_vec_find") orelse (RtName =:= "rt_b_u8_vec_sum") orelse (RtName =:= "rt_b_slice_ref") orelse (RtName =:= "rt_b_slice_eq") orelse (RtName =:= "rt_slice_chk") orelse (RtName =:= "rt_map_get_str_range") orelse (RtName =:= "rt_str_range_eq") orelse (RtName =:= "rt_b_map_has") orelse (RtName =:= "rt_b_map_get") orelse (RtName =:= "rt_b_map_get_raw") orelse (RtName =:= "rt_b_map_has_raw") orelse (RtName =:= "rt_b_map_get_sym_raw") orelse (RtName =:= "rt_b_map_has_sym_raw") orelse (RtName =:= "rt_b_bytes_byte") orelse (RtName =:= "rt_b_bytes_u32_at") orelse (RtName =:= "rt_b_bytes_find_byte") orelse (RtName =:= "rt_b_bytes_skip_ws") orelse (RtName =:= "rt_b_unix_close") orelse (RtName =:= "rt_rem_slot") orelse (RtName =:= "rt_arena_enter") orelse (RtName =:= "rt_arena_exit_mv") orelse (RtName =:= "rt_arena_unwind_to") orelse (RtName =:= "rt_arena_unwind_to_depth") orelse (RtName =:= "rt_f64_unbox") orelse (RtName =:= "rt_val_to_i64") orelse (RtName =:= "rt_val_to_raw_i64") orelse (RtName =:= "rt_b_recv_stash_take") orelse (RtName =:= "rt_b_recv_stash_put") orelse (RtName =:= "rt_b_recv_deadline") orelse (RtName =:= "rt_b_lt") orelse (RtName =:= "rt_b_gt") orelse (RtName =:= "rt_b_le") orelse (RtName =:= "rt_b_ge") orelse (RtName =:= "rt_b_num_eq") orelse (RtName =:= "rt_b_nth") orelse (RtName =:= "rt_f64_both") orelse (RtName =:= "rt_big_cmp_abs") orelse (RtName =:= "rt_el_core") orelse (RtName =:= "rt_ryu_ent_mv") orelse (RtName =:= "rt_sha256_blocks_shani")).

%% Lookup table for 0- and 1-argument fixed-arity runtime helpers (delegates >=2 to -2).
xa_be_x64_rt_fixed_arity_1(RtName) ->
    case ((RtName =:= "rt_b_make_map") orelse (RtName =:= "rt_b_read_line") orelse (RtName =:= "rt_b_cli_args") orelse (RtName =:= "rt_b_sys_argv") orelse (RtName =:= "rt_b_sys_time_ns") orelse (RtName =:= "rt_b_sys_getcwd") orelse (RtName =:= "rt_b_self") orelse (RtName =:= "rt_b_recv") orelse (RtName =:= "rt_b_recv_stash_take") orelse (RtName =:= "rt_arena_enter") orelse (RtName =:= "rt_arena_exit_mv")) of
        true -> 0;
        false -> case ((RtName =:= "rt_b_car") orelse (RtName =:= "rt_b_cdr") orelse (RtName =:= "rt_b_cadr") orelse (RtName =:= "rt_b_cddr") orelse (RtName =:= "rt_b_caar") orelse (RtName =:= "rt_b_cdar") orelse (RtName =:= "rt_b_null") orelse (RtName =:= "rt_b_not") orelse (RtName =:= "rt_b_pairp") orelse (RtName =:= "rt_b_symbolp") orelse (RtName =:= "rt_b_stringp") orelse (RtName =:= "rt_b_numberp") orelse (RtName =:= "rt_b_functionp") orelse (RtName =:= "rt_b_vecp") orelse (RtName =:= "rt_b_mapp") orelse (RtName =:= "rt_b_pidp") orelse (RtName =:= "rt_b_slicep") orelse (RtName =:= "rt_b_futurep") orelse (RtName =:= "rt_b_f64p") orelse (RtName =:= "rt_b_f64_vecp") orelse (RtName =:= "rt_b_i64_vecp") orelse (RtName =:= "rt_b_f32_vecp") orelse (RtName =:= "rt_b_i32_vecp") orelse (RtName =:= "rt_b_u8_vecp") orelse (RtName =:= "rt_b_len") orelse (RtName =:= "rt_b_length") orelse (RtName =:= "rt_b_vec_len") orelse (RtName =:= "rt_b_string_length") orelse (RtName =:= "rt_b_slice_len") orelse (RtName =:= "rt_b_map_len") orelse (RtName =:= "rt_b_map_keys") orelse (RtName =:= "rt_b_map_from_pairs") orelse (RtName =:= "rt_b_reverse") orelse (RtName =:= "rt_b_str") orelse (RtName =:= "rt_b_sym") orelse (RtName =:= "rt_b_int") orelse (RtName =:= "rt_b_char_code") orelse (RtName =:= "rt_b_string_downcase") orelse (RtName =:= "rt_b_string_to_symbol") orelse (RtName =:= "rt_b_symbol_to_string") orelse (RtName =:= "rt_b_string_to_number") orelse (RtName =:= "rt_b_number_to_string") orelse (RtName =:= "rt_b_f64") orelse (RtName =:= "rt_b_f64_to_int") orelse (RtName =:= "rt_b_f64_to_str") orelse (RtName =:= "rt_f64_to_str_raw") orelse (RtName =:= "rt_b_f64_sqrt") orelse (RtName =:= "rt_b_format_sexp") orelse (RtName =:= "rt_b_format_program") orelse (RtName =:= "rt_b_parse_lisp") orelse (RtName =:= "rt_b_sha256") orelse (RtName =:= "rt_b_read_file") orelse (RtName =:= "rt_b_mmap_file") orelse (RtName =:= "rt_b_write_stdout") orelse (RtName =:= "rt_b_sys_stat") orelse (RtName =:= "rt_b_sys_lstat") orelse (RtName =:= "rt_b_sys_readlink") orelse (RtName =:= "rt_b_sys_mkdir") orelse (RtName =:= "rt_b_sys_unlink") orelse (RtName =:= "rt_b_sys_readdir") orelse (RtName =:= "rt_b_xa_try") orelse (RtName =:= "rt_b_force") orelse (RtName =:= "rt_b_future") orelse (RtName =:= "rt_b_par_run") orelse (RtName =:= "rt_b_monitor") orelse (RtName =:= "rt_b_recv_timeout") orelse (RtName =:= "rt_b_recv_deadline") orelse (RtName =:= "rt_b_recv_mbox_raw") orelse (RtName =:= "rt_b_recv_stash_put") orelse (RtName =:= "rt_b_unix_listen") orelse (RtName =:= "rt_b_unix_accept") orelse (RtName =:= "rt_b_unix_connect") orelse (RtName =:= "rt_b_unix_read_line") orelse (RtName =:= "rt_b_unix_close") orelse (RtName =:= "rt_b_proc_spawn") orelse (RtName =:= "rt_b_proc_read_line") orelse (RtName =:= "rt_b_proc_wait") orelse (RtName =:= "rt_b_bytes_byte") orelse (RtName =:= "rt_b_bytes_u32") orelse (RtName =:= "rt_b_bytes_u64") orelse (RtName =:= "rt_b_bytes_concat") orelse (RtName =:= "rt_b_slice_to_string") orelse (RtName =:= "rt_b_slice_to_symbol") orelse (RtName =:= "rt_b_f64_vec_from_list") orelse (RtName =:= "rt_b_f64_vec_len") orelse (RtName =:= "rt_b_f64_vec_sum") orelse (RtName =:= "rt_b_i64_vec_from_list") orelse (RtName =:= "rt_b_i64_vec_len") orelse (RtName =:= "rt_b_i64_vec_sum") orelse (RtName =:= "rt_b_f32_vec_from_list") orelse (RtName =:= "rt_b_f32_vec_len") orelse (RtName =:= "rt_b_f32_vec_sum") orelse (RtName =:= "rt_b_i32_vec_from_list") orelse (RtName =:= "rt_b_i32_vec_len") orelse (RtName =:= "rt_b_i32_vec_sum") orelse (RtName =:= "rt_b_u8_vec_from_list") orelse (RtName =:= "rt_b_u8_vec_len") orelse (RtName =:= "rt_b_u8_vec_sum") orelse (RtName =:= "rt_alloc") orelse (RtName =:= "rt_neg") orelse (RtName =:= "rt_arena_exit") orelse (RtName =:= "rt_f64_unbox") orelse (RtName =:= "rt_f64_box") orelse (RtName =:= "rt_f64_box_slow") orelse (RtName =:= "rt_val_to_i64") orelse (RtName =:= "rt_val_to_raw_i64") orelse (RtName =:= "rt_i64_to_val") orelse (RtName =:= "rt_unwind_return") orelse (RtName =:= "rt_fbip_reverse") orelse (RtName =:= "rt_sb_longjmp") orelse (RtName =:= "rt_u64_to_val")) of
            true -> 1;
            false -> xa_be_x64_rt_fixed_arity_2(RtName)
        end
    end.

%% Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity runtime helpers, or -1 if unknown.
xa_be_x64_rt_fixed_arity_2(RtName) ->
    case ((RtName =:= "rt_b_cons") orelse (RtName =:= "rt_b_eq") orelse (RtName =:= "rt_b_equal") orelse (RtName =:= "rt_b_at") orelse (RtName =:= "rt_b_nth") orelse (RtName =:= "rt_b_elt") orelse (RtName =:= "rt_b_assoc") orelse (RtName =:= "rt_b_member") orelse (RtName =:= "rt_b_vec_ref") orelse (RtName =:= "rt_b_map_get") orelse (RtName =:= "rt_b_map_has") orelse (RtName =:= "rt_b_map_del") orelse (RtName =:= "rt_b_map_get_raw") orelse (RtName =:= "rt_b_map_has_raw") orelse (RtName =:= "rt_b_map_get_sym_raw") orelse (RtName =:= "rt_b_map_has_sym_raw") orelse (RtName =:= "rt_b_map_merge") orelse (RtName =:= "rt_b_char_code_at") orelse (RtName =:= "rt_b_string_ref") orelse (RtName =:= "rt_b_string_join") orelse (RtName =:= "rt_b_write_file") orelse (RtName =:= "rt_b_append_file") orelse (RtName =:= "rt_b_write_elf_raw") orelse (RtName =:= "rt_b_make_pid") orelse (RtName =:= "rt_b_spawn") orelse (RtName =:= "rt_b_send") orelse (RtName =:= "rt_b_node_listen") orelse (RtName =:= "rt_b_pmap") orelse (RtName =:= "rt_b_pmap_vec") orelse (RtName =:= "rt_b_sys_rename") orelse (RtName =:= "rt_b_sys_exec") orelse (RtName =:= "rt_b_proc_write") orelse (RtName =:= "rt_b_unix_write") orelse (RtName =:= "rt_b_slice_ref") orelse (RtName =:= "rt_b_slice_eq") orelse (RtName =:= "rt_b_hmac_sha256") orelse (RtName =:= "rt_b_bytes_u32_at") orelse (RtName =:= "rt_b_bytes_u64_at") orelse (RtName =:= "rt_b_bytes_i64_at") orelse (RtName =:= "rt_b_bytes_skip_ws") orelse (RtName =:= "rt_b_bytes_scan_atom") orelse (RtName =:= "rt_b_fx_add") orelse (RtName =:= "rt_b_fx_sub") orelse (RtName =:= "rt_b_fx_mul") orelse (RtName =:= "rt_b_fx_div") orelse (RtName =:= "rt_b_fx_mod") orelse (RtName =:= "rt_b_fx_lt") orelse (RtName =:= "rt_b_fx_gt") orelse (RtName =:= "rt_b_fx_le") orelse (RtName =:= "rt_b_fx_ge") orelse (RtName =:= "rt_b_fx_eq") orelse (RtName =:= "rt_b_fxand") orelse (RtName =:= "rt_b_fxor") orelse (RtName =:= "rt_b_fxxor") orelse (RtName =:= "rt_b_fxshl") orelse (RtName =:= "rt_b_fxshr") orelse (RtName =:= "rt_b_lt") orelse (RtName =:= "rt_b_gt") orelse (RtName =:= "rt_b_le") orelse (RtName =:= "rt_b_ge") orelse (RtName =:= "rt_b_num_eq") orelse (RtName =:= "rt_b_f64_add") orelse (RtName =:= "rt_b_f64_sub") orelse (RtName =:= "rt_b_f64_mul") orelse (RtName =:= "rt_b_f64_div") orelse (RtName =:= "rt_b_f64_lt") orelse (RtName =:= "rt_b_f64_gt") orelse (RtName =:= "rt_b_f64_eq") orelse (RtName =:= "rt_b_f64_vec_ref") orelse (RtName =:= "rt_b_f64_vec_dot") orelse (RtName =:= "rt_b_f64_vec_add") orelse (RtName =:= "rt_b_f64_vec_mul") orelse (RtName =:= "rt_b_f64_vec_scale") orelse (RtName =:= "rt_b_i64_vec_make") orelse (RtName =:= "rt_b_i64_vec_ref") orelse (RtName =:= "rt_b_f32_vec_make") orelse (RtName =:= "rt_b_f32_vec_ref") orelse (RtName =:= "rt_b_f32_vec_dot") orelse (RtName =:= "rt_b_f32_vec_add") orelse (RtName =:= "rt_b_f32_vec_scale") orelse (RtName =:= "rt_b_i32_vec_make") orelse (RtName =:= "rt_b_i32_vec_ref") orelse (RtName =:= "rt_b_i32_vec_add") orelse (RtName =:= "rt_b_i32_vec_dot") orelse (RtName =:= "rt_b_u8_vec_make") orelse (RtName =:= "rt_b_u8_vec_ref") orelse (RtName =:= "rt_add2") orelse (RtName =:= "rt_sub2") orelse (RtName =:= "rt_mul2") orelse (RtName =:= "rt_div2") orelse (RtName =:= "rt_mod2") orelse (RtName =:= "rt_cmp") orelse (RtName =:= "rt_cmp_i") orelse (RtName =:= "rt_equal_bool") orelse (RtName =:= "rt_str_append2") orelse (RtName =:= "rt_rem_slot") orelse (RtName =:= "rt_arena_unwind_to") orelse (RtName =:= "rt_arena_unwind_to_depth") orelse (RtName =:= "rt_vref_f64s") orelse (RtName =:= "rt_vref_i64s") orelse (RtName =:= "rt_cstr_to_num") orelse (RtName =:= "rt_call_clo_vec")) of
        true -> 2;
        false -> case ((RtName =:= "rt_b_vec_set") orelse (RtName =:= "rt_b_map_put") orelse (RtName =:= "rt_b_put") orelse (RtName =:= "rt_b_substring") orelse (RtName =:= "rt_b_string_eq_at") orelse (RtName =:= "rt_b_string_find") orelse (RtName =:= "rt_b_slice") orelse (RtName =:= "rt_b_node_connect") orelse (RtName =:= "rt_b_xa_jit_call") orelse (RtName =:= "rt_b_bytes_patch_u32") orelse (RtName =:= "rt_b_bytes_write_file") orelse (RtName =:= "rt_b_bytes_find_byte") orelse (RtName =:= "rt_b_unix_read_line_bounded") orelse (RtName =:= "rt_b_unix_write_bounded") orelse (RtName =:= "rt_b_f64_vec_axpy") orelse (RtName =:= "rt_b_f64_vec_set") orelse (RtName =:= "rt_b_i64_vec_set") orelse (RtName =:= "rt_b_f32_vec_set") orelse (RtName =:= "rt_b_i32_vec_set") orelse (RtName =:= "rt_b_u8_vec_set") orelse (RtName =:= "rt_b_u8_vec_find") orelse (RtName =:= "rt_call_clo") orelse (RtName =:= "rt_fbip_vec_set") orelse (RtName =:= "rt_fbip_map_put") orelse (RtName =:= "rt_slice_chk") orelse (RtName =:= "rt_str_range_to_str") orelse (RtName =:= "rt_str_range_to_sym") orelse (RtName =:= "rt_sha256_blocks_shani")) of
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

%% Build the runtime ABI descriptor (name, arity, variadic-p, gc-p, clobbers, kind)
%% driving MIR safepoint flags and call.rt / tailcall.rt lowering.
xa_be_x64_rt_abi(RtName) ->
    VarP = xa_be_x64_rt_variadic_p(RtName),
    Arity = case al_truthy(VarP) of
        true -> -1;
        false -> xa_be_x64_rt_fixed_arity_1(RtName)
    end,
    GcP = (not al_truthy(xa_be_x64_rt_nogc_p(RtName))),
    Clobs = xa_be_x64_c_clobbers(),
    Kind = case al_truthy(VarP) of
        true -> variadic;
        false -> fixed
    end,
    [RtName, Arity, VarP, GcP, Clobs, Kind].

%% Map an x86-64 GPR name ("rax".."r15") to its hardware encoding index 0..15, or -1.
xa_be_x64_gpr_id(Rname) ->
    case (not is_list(Rname)) of
        true -> -1;
        false ->
            N = al_len(Rname),
            case (N =:= 3) of
                true -> case (not (al_at(Rname, 0) =:= 114)) of
                    true -> -1;
                    false ->
                        case al_at(Rname, 1) of
                            97 -> case (al_at(Rname, 2) =:= 120) of
                                true -> 0;
                                false -> -1
                            end;
                            99 -> case (al_at(Rname, 2) =:= 120) of
                                true -> 1;
                                false -> -1
                            end;
                            100 -> case al_at(Rname, 2) of
                                120 -> 2;
                                105 -> 7;
                                _ -> -1
                            end;
                            98 -> case al_at(Rname, 2) of
                                120 -> 3;
                                112 -> 5;
                                _ -> -1
                            end;
                            115 -> case al_at(Rname, 2) of
                                112 -> 4;
                                105 -> 6;
                                _ -> -1
                            end;
                            49 -> C2 = al_at(Rname, 2),
                            case ((C2 >= 48) andalso (C2 =< 53)) of
                                true -> al_wrap((10 + al_wrap((C2 - 48))));
                                false -> -1
                            end;
                            _ -> -1
                        end
                end;
                false -> case (N =:= 2) of
                    true -> case (not (al_at(Rname, 0) =:= 114)) of
                        true -> -1;
                        false ->
                            case al_at(Rname, 1) of
                                56 -> 8;
                                57 -> 9;
                                _ -> -1
                            end
                    end;
                    false -> -1
                end
            end
    end.

%% Map an x86-64 XMM register name ("xmm0".."xmm15") to its index 0..15, or -1.
xa_be_x64_xmm_id(Rname) ->
    case (not is_list(Rname)) of
        true -> -1;
        false ->
            N = al_len(Rname),
            case ((N =:= 4) andalso (al_at(Rname, 0) =:= 120) andalso (al_at(Rname, 1) =:= 109) andalso (al_at(Rname, 2) =:= 109)) of
                true -> C3 = al_at(Rname, 3),
                case ((C3 >= 48) andalso (C3 =< 57)) of
                    true -> al_wrap((C3 - 48));
                    false -> -1
                end;
                false -> case ((N =:= 5) andalso (al_at(Rname, 0) =:= 120) andalso (al_at(Rname, 1) =:= 109) andalso (al_at(Rname, 2) =:= 109) andalso (al_at(Rname, 3) =:= 49)) of
                    true -> C4 = al_at(Rname, 4),
                    case ((C4 >= 48) andalso (C4 =< 53)) of
                        true -> al_wrap((10 + al_wrap((C4 - 48))));
                        false -> -1
                    end;
                    false -> -1
                end
            end
    end.

%% Frame descriptor:
%% (vec 'x64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
%%      stage-start saved-roots-regs saved-raw-offs raw-off-map
%%      tmp0-off tmp1-off tmp2-off tmp3-off raw-sub total-frame-bytes vrep-m has-simd live-m
%%      prof-fid prof-off alloca-base alloca-map
%%      pos-after-prof top-used xloc-map)
%% Frame accessor: whether the prologue emits a GC-scanned counted slot header.
xa_be_x64_fr_counted_p(Fr) ->
    al_at(Fr, 1).

%% Frame accessor: whether the function omits push rbp / mov rbp, rsp completely.
xa_be_x64_fr_frameless_p(Fr) ->
    al_at(Fr, 2).

%% Frame accessor: count of RA-assigned GC spill slots plus saved callee-root slots.
xa_be_x64_fr_n_gc_ra(Fr) ->
    al_at(Fr, 3).

%% Frame accessor: peak GC-rooted call/closure/arena staging slots needed in this function.
xa_be_x64_fr_max_stage(Fr) ->
    al_at(Fr, 4).

%% Frame accessor: total GC-scanned qwords pushed below rbp (RA GC slots + staging slots).
xa_be_x64_fr_n_tot(Fr) ->
    al_at(Fr, 5).

%% Frame accessor: starting GC-slot index of the reusable call/closure staging area.
xa_be_x64_fr_stage_start(Fr) ->
    al_at(Fr, 6).

%% Frame accessor: ordered list of callee-saved root GPR names preserved across the call.
xa_be_x64_fr_saved_roots(Fr) ->
    al_at(Fr, 7).

%% Frame accessor: (reg . rbp-disp) pairs for saving callee-saved roots in uncounted frames.
xa_be_x64_fr_saved_raw_offs(Fr) ->
    al_at(Fr, 8).

%% Frame accessor: map from RA raw/SIMD spill slot index to negative rbp byte displacement.
xa_be_x64_fr_raw_map(Fr) ->
    al_at(Fr, 9).

%% Frame accessor: rbp offset of 16B-aligned backend scratch region tmp0.
xa_be_x64_fr_tmp0(Fr) ->
    al_at(Fr, 10).

%% Frame accessor: rbp offset of 16B-aligned backend scratch region tmp1.
xa_be_x64_fr_tmp1(Fr) ->
    al_at(Fr, 11).

%% Frame accessor: rbp offset of 16B-aligned backend scratch region tmp2.
xa_be_x64_fr_tmp2(Fr) ->
    al_at(Fr, 12).

%% Frame accessor: rbp offset of 16B-aligned backend scratch region tmp3.
xa_be_x64_fr_tmp3(Fr) ->
    al_at(Fr, 13).

%% Frame accessor: bytes to subtract from rsp below the pushed GC header+slots.
xa_be_x64_fr_raw_sub(Fr) ->
    al_at(Fr, 14).

%% Frame accessor: total 16B-aligned frame bytes allocated below saved rbp.
xa_be_x64_fr_tot_bytes(Fr) ->
    al_at(Fr, 15).

%% Frame accessor: map from vreg id to normalized representation (e.g. "simd", "f64", "val").
xa_be_x64_fr_vrep_m(Fr) ->
    al_at(Fr, 16).

%% Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte XMM save/restore.
xa_be_x64_fr_has_simd(Fr) ->
    al_at(Fr, 17).

%% Frame accessor: set of vreg ids with non-negative live intervals (filters dead defs/params).
xa_be_x64_fr_live_m(Fr) ->
    al_at(Fr, 18).

%% Frame accessor: numeric profiler function id from (prof-fid N), or nil when unprofiled.
xa_be_x64_fr_prof_fid(Fr) ->
    al_at(Fr, 19).

%% Frame accessor: rbp offset of the 8-byte RDTSC entry timestamp slot when profiling is enabled.
xa_be_x64_fr_prof_off(Fr) ->
    al_at(Fr, 20).

%% Frame accessor: lowest negative rbp displacement anchoring l.alloca raw stack buffers.
xa_be_x64_fr_alloca_base(Fr) ->
    al_at(Fr, 21).

%% Frame accessor: map from l.alloca destination vreg name to byte offset from alloca-base.
xa_be_x64_fr_alloca_map(Fr) ->
    al_at(Fr, 22).

%% Frame accessor: frame byte offset immediately after the optional profiler timestamp slot.
xa_be_x64_fr_pos_after_prof(Fr) ->
    al_at(Fr, 23).

%% Frame accessor: total bytes occupied by GC header and slots above the raw frame area.
xa_be_x64_fr_top_used(Fr) ->
    al_at(Fr, 24).

%% Frame accessor: pre-resolved map from AIR vreg name directly to its concrete x86-64 operand.
xa_be_x64_fr_xloc_map(Fr) ->
    al_at(Fr, 25).

%% Test whether an AIR attribute list carries a truthy boolean flag (bare or (key val)).
xa_be_x64_attr_flag_p(Attrs, Key) ->
    H = xa_air_v_get_attr(Attrs, Key),
    case (H =:= nil orelse H =:= []) of
        true -> xa_air_v_has_attr_p(Attrs, Key);
        false -> (not al_null(al_cdr(H)))
    end.

%% Verify all switch arm keys are fixnum-sized integers and find their [min, max] bounds.
xa_be_x64_switch_jtbl_scan(Arms, ScrutValP, Mn, Mx, N) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> [N, Mn, Mx];
        false ->
            Key = xa_air_v_op_arg1(al_car(Arms)),
            case ((not is_number(Key)) orelse is_float(Key) orelse (not al_truthy(xa_be_x64_fixnum_fits(Key)))) of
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
                    xa_be_x64_switch_jtbl_scan(al_cdr(Arms), ScrutValP, Nmn, Nmx, al_wrap((N + 1)))
            end
    end.

%% Decide whether a switch terminator qualifies for dense jump-table lowering
%% (>=4 integer arms, span <= 256, density <= 2*n + 8) and extract its dispatch descriptor.
xa_be_x64_switch_jtbl_info(Args, Valtbl) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false ->
            OpScrut = al_car(Args),
            Sty = xa_air_v_op_type(OpScrut, Valtbl),
            ScrutValP = xa_air_v_type_is_p(Sty, "val"),
            RevRest = lists:reverse(al_cdr(Args)),
            DefBref = al_car(RevRest),
            Arms = lists:reverse(al_cdr(RevRest)),
            Sc = xa_be_x64_switch_jtbl_scan(Arms, ScrutValP, nil, nil, 0),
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

%% Scan allocated vregs to find the highest raw-slot index and mark which slots hold 16B SIMD values.
xa_be_x64_scan_raw_slots(Vregs, I, N, LocMap, SimdM, MaxIdx) ->
    case (I >= N) of
        true -> [SimdM | MaxIdx];
        false ->
            Vr = al_at(Vregs, I),
            Vid = xa_air_ra_vreg_id(Vr),
            Rep = xa_air_ra_vreg_rep(Vr),
            Loc = maps:get(Vid, LocMap, nil),
            case ((not (Loc =:= nil orelse Loc =:= [])) andalso al_truthy(xa_air_ra_raw_slot_p(Loc))) of
                true ->
                    Sidx = al_nth(1, Loc),
                    Nmax = case (Sidx > MaxIdx) of
                        true -> Sidx;
                        false -> MaxIdx
                    end,
                    Nsm = case (Rep =:= "simd") of
                        true -> al_put(SimdM, Sidx, true);
                        false -> SimdM
                    end,
                    xa_be_x64_scan_raw_slots(Vregs, al_wrap((I + 1)), N, LocMap, Nsm, Nmax);
                false -> xa_be_x64_scan_raw_slots(Vregs, al_wrap((I + 1)), N, LocMap, SimdM, MaxIdx)
            end
    end.

%% Detect whether any MIR vreg has "simd" representation so XMM helpers preserve full 128-bit lanes.
xa_be_x64_vregs_has_simd_p(Vregs, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (xa_air_ra_vreg_rep(al_at(Vregs, I)) =:= "simd") of
            true -> true;
            false -> xa_be_x64_vregs_has_simd_p(Vregs, al_wrap((I + 1)), N)
        end
    end.

%% Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
% -spec xa_be_x64_split_raw_slots(integer(), integer(), any(), xa_be_x64_i64_list(), xa_be_x64_i64_list()) -> {xa_be_x64_i64_list(), xa_be_x64_i64_list()}.
xa_be_x64_split_raw_slots(I, MaxIdx, SimdM, S16Acc, S8Acc) ->
    case (I > MaxIdx) of
        true -> [lists:reverse(S16Acc) | lists:reverse(S8Acc)];
        false -> case maps:is_key(I, SimdM) of
            true -> xa_be_x64_split_raw_slots(al_wrap((I + 1)), MaxIdx, SimdM, [I | S16Acc], S8Acc);
            false -> xa_be_x64_split_raw_slots(al_wrap((I + 1)), MaxIdx, SimdM, S16Acc, [I | S8Acc])
        end
    end.

%% Assign 16-byte-aligned negative rbp offsets to each SIMD raw spill slot.
% -spec xa_be_x64_map_16b_slots(xa_be_x64_i64_list(), integer(), xa_be_x64_slot_map()) -> xa_be_x64_slot_map().
xa_be_x64_map_16b_slots(Slots, BasePos, M) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> M;
        false ->
            Npos = al_wrap((BasePos + 16)),
            xa_be_x64_map_16b_slots(al_cdr(Slots), Npos, al_put(M, al_car(Slots), al_wrap((0 - Npos))))
    end.

%% Assign 8-byte negative rbp offsets to each scalar raw spill slot.
% -spec xa_be_x64_map_8b_slots(xa_be_x64_i64_list(), integer(), xa_be_x64_slot_map()) -> xa_be_x64_slot_map().
xa_be_x64_map_8b_slots(Slots, BasePos, M) ->
    case (Slots =:= nil orelse Slots =:= []) of
        true -> M;
        false ->
            Npos = al_wrap((BasePos + 8)),
            xa_be_x64_map_8b_slots(al_cdr(Slots), Npos, al_put(M, al_car(Slots), al_wrap((0 - Npos))))
    end.

%% Unwrap RA saved-root entries into a plain list of callee-saved GPR names.
% -spec xa_be_x64_extract_root_regs(any(), xa_be_x64_str_list()) -> xa_be_x64_str_list().
xa_be_x64_extract_root_regs(SavedRoots, Acc) ->
    case (SavedRoots =:= nil orelse SavedRoots =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(SavedRoots),
            R = case (is_list(It) andalso It =/= []) of
                true -> al_cdr(It);
                false -> It
            end,
            xa_be_x64_extract_root_regs(al_cdr(SavedRoots), [R | Acc])
    end.

%% Assign 8-byte negative rbp save offsets for callee-saved roots in uncounted frames.
% -spec xa_be_x64_map_saved_regs(xa_be_x64_str_list(), integer(), xa_be_x64_reg_off_list()) -> xa_be_x64_reg_off_list().
xa_be_x64_map_saved_regs(Regs, BasePos, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Npos = al_wrap((BasePos + 8)),
            xa_be_x64_map_saved_regs(al_cdr(Regs), Npos, [[al_car(Regs) | al_wrap((0 - Npos))] | Acc])
    end.

%% Count GPR versus FP/SIMD function parameters to detect SysV register overflow (>6 GPR or >8 XMM).
% -spec xa_be_x64_count_params_kinds(any(), integer(), integer()) -> xa_be_x64_i64_pair().
xa_be_x64_count_params_kinds(Params, Gcnt, Fcnt) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [Gcnt | Fcnt];
        false ->
            Pty = xa_air_v_param_type(al_car(Params)),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Pty =:= nil orelse Pty =:= []) of
    true -> "val";
    false -> Pty
end)),
            case ((Rk =:= fp) orelse (Rk =:= simd)) of
                true -> xa_be_x64_count_params_kinds(al_cdr(Params), Gcnt, al_wrap((Fcnt + 1)));
                false -> xa_be_x64_count_params_kinds(al_cdr(Params), al_wrap((Gcnt + 1)), Fcnt)
            end
    end.

%% Count GPR versus FP/SIMD call arguments to detect extra-arg staging needs.
% -spec xa_be_x64_count_args_kinds(any(), integer(), integer(), any()) -> xa_be_x64_i64_pair().
xa_be_x64_count_args_kinds(Args, Gcnt, Fcnt, Valtbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Gcnt | Fcnt];
        false ->
            Oty = xa_air_v_op_type(al_car(Args), Valtbl),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Oty =:= nil orelse Oty =:= []) of
    true -> "val";
    false -> Oty
end)),
            case ((Rk =:= fp) orelse (Rk =:= simd)) of
                true -> xa_be_x64_count_args_kinds(al_cdr(Args), Gcnt, al_wrap((Fcnt + 1)), Valtbl);
                false -> xa_be_x64_count_args_kinds(al_cdr(Args), al_wrap((Gcnt + 1)), Fcnt, Valtbl)
            end
    end.

%% Return true if a call's arguments exceed x86-64's 6 GPR or 8 XMM argument registers.
xa_be_x64_extra_args_need_p(Args, Valtbl) ->
    Kc = xa_be_x64_count_args_kinds(Args, 0, 0, Valtbl),
    ((al_car(Kc) > 6) orelse (al_cdr(Kc) > 8)).

%% Check whether a resolved parallel-copy sequence touches frame-relative scratch slots.
xa_be_x64_movs_need_tmp_p(Movs) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
    D = al_nth(1, al_car(Movs)),
    S = al_nth(2, al_car(Movs)),
    (((is_list(D) andalso D =/= []) andalso ((al_car(D) =:= 'scratch-slot') orelse (al_car(D) =:= 'fp-tmp') orelse (al_car(D) =:= 'fp-tmp2') orelse (al_car(D) =:= 'simd-tmp') orelse (al_car(D) =:= 'simd-tmp2'))) orelse ((is_list(S) andalso S =/= []) andalso ((al_car(S) =:= 'scratch-slot') orelse (al_car(S) =:= 'fp-tmp') orelse (al_car(S) =:= 'fp-tmp2') orelse (al_car(S) =:= 'simd-tmp') orelse (al_car(S) =:= 'simd-tmp2'))))
end) of
            true -> true;
            false -> xa_be_x64_movs_need_tmp_p(al_cdr(Movs))
        end
    end.

%% Check whether any RA-generated parallel copy in the function requires frame scratch slots.
xa_be_x64_parcopies_need_tmp_p(Pcs) ->
    case (Pcs =:= nil orelse Pcs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_movs_need_tmp_p(al_nth(2, al_car(Pcs)))) of
            true -> true;
            false -> xa_be_x64_parcopies_need_tmp_p(al_cdr(Pcs))
        end
    end.

%% Scan all blocks to determine if any instruction or terminator can invoke a runtime/callee
%% (disqualifying frameless leaf emission).
xa_be_x64_fn_has_any_call_p(Blks, I, N) ->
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
            case (al_truthy(xa_be_x64_insts_have_call_p(Insts, 0, Ni)) orelse (TmOp =:= "tailcall.clo") orelse (TmOp =:= "tailcall.rt") orelse (TmOp =:= "h.catch-ret") orelse ((TmOp =:= "trap") andalso al_pairp(xa_air_term_args(Term)) andalso (al_str(xa_air_v_op_arg1(al_car(xa_air_term_args(Term)))) =:= "user"))) of
                true -> true;
                false -> xa_be_x64_fn_has_any_call_p(Blks, al_wrap((I + 1)), N)
            end
    end.

%% Check whether a block's instruction vector contains any call, allocation, WB, arena, catch, or memset op.
xa_be_x64_insts_have_call_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.clo") orelse (Op =:= "call.rt") orelse (Op =:= "h.mv.call") orelse (Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill") orelse (Op =:= "l.store.wb") orelse (Op =:= "h.arena.enter") orelse (Op =:= "h.arena.exit") orelse (Op =:= "h.catch.enter") orelse (Op =:= "l.memset") orelse ((Op =:= "h.clo.new") andalso (xa_list_len(Args) > 1))) of
                true -> true;
                false -> xa_be_x64_insts_have_call_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Compute how many GC-rooted staging qwords one instruction needs across a safepoint
%% (closure/variadic argv, multi-value arena exit, closure env capture, or alloc.fill).
xa_be_x64_inst_stage_need(Ins) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
        true -> xa_be_x64_max2(0, al_wrap((xa_list_len(Args) - 1)));
        false -> case (Op =:= "call.rt") of
            true -> RtName = xa_air_v_callee_name(Args),
            case (is_list(RtName) andalso al_truthy(xa_be_x64_rt_variadic_p(RtName))) of
                true -> xa_be_x64_max2(0, al_wrap((xa_list_len(Args) - 1)));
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

%% Compute GC-rooted staging qwords required by tailcall.clo, variadic tailcall.rt, or user trap.
xa_be_x64_term_stage_need(Term) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> 0;
        false ->
            Op = al_str(xa_air_term_op(Term)),
            Args = xa_air_term_args(Term),
            case (Op =:= "tailcall.clo") of
                true -> xa_be_x64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                false -> case (Op =:= "tailcall.rt") of
                    true -> RtName = xa_air_v_callee_name(Args),
                    case (is_list(RtName) andalso al_truthy(xa_be_x64_rt_variadic_p(RtName))) of
                        true -> xa_be_x64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                        false -> 0
                    end;
                    false -> case (Op =:= "trap") of
                        true -> case ((is_list(Args) andalso Args =/= []) andalso (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "user")) of
                            true -> xa_be_x64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                            false -> 0
                        end;
                        false -> 0
                    end
                end
            end
    end.

%% Compute the maximum staging slot requirement across a single block's instructions.
xa_be_x64_blk_max_stage(Insts, I, N, Mx) ->
    case (I >= N) of
        true -> Mx;
        false ->
            Need = xa_be_x64_inst_stage_need(xa_air_v_inst_at(Insts, I)),
            xa_be_x64_blk_max_stage(Insts, al_wrap((I + 1)), N, xa_be_x64_max2(Mx, Need))
    end.

%% Conservatively detect instructions whose lowering may spill a register to [rbp+tmp0..tmp3].
xa_be_x64_inst_may_use_tmp_p(Ins) ->
    Op = al_str(xa_air_inst_op(Ins)),
    ((Op =:= "l.bswap") orelse (Op =:= "l.rotr32") orelse (Op =:= "l.cpu.has") orelse (Op =:= "l.fence") orelse (Op =:= "l.sys") orelse (Op =:= "l.xchg") orelse (Op =:= "l.xadd") orelse (Op =:= "l.cas") orelse (Op =:= "l.fma") orelse (Op =:= "l.fsqrt") orelse (Op =:= "l.fadd") orelse (Op =:= "l.fsub") orelse (Op =:= "l.fmul") orelse (Op =:= "l.fdiv") orelse (Op =:= "l.fcmp") orelse (Op =:= "l.cvt.i64.f64") orelse (Op =:= "l.cvt.f64.i64") orelse (Op =:= "l.cvt.f32.f64") orelse (Op =:= "l.cvt.f64.f32") orelse (Op =:= "l.shl") orelse (Op =:= "l.shr") orelse (Op =:= "l.sar") orelse (Op =:= "l.add.ovf") orelse (Op =:= "l.sub.ovf") orelse (Op =:= "l.mul.ovf") orelse (Op =:= "l.add.c") orelse (Op =:= "l.sub.c") orelse (Op =:= "l.load") orelse (Op =:= "l.load.imm") orelse (Op =:= "l.load.vol") orelse (Op =:= "l.load.acq") orelse (Op =:= "l.load.sc") orelse (Op =:= "l.loadx") orelse (Op =:= "l.store") orelse (Op =:= "l.store.rel") orelse (Op =:= "l.store.sc") orelse (Op =:= "l.storex") orelse (Op =:= "l.tc.load") orelse (Op =:= "l.tc.store") orelse (Op =:= "v.load") orelse (Op =:= "v.store") orelse (Op =:= "v.add") orelse (Op =:= "v.mul") orelse (Op =:= "v.fma") orelse (Op =:= "v.cmpeq") orelse (Op =:= "v.movemask") orelse (Op =:= "v.broadcast") orelse (Op =:= "v.reduce") orelse (Op =:= "l.eq") orelse (Op =:= "l.ne") orelse (Op =:= "l.lt") orelse (Op =:= "l.le") orelse (Op =:= "l.gt") orelse (Op =:= "l.ge") orelse (Op =:= "l.ult") orelse (Op =:= "l.ule") orelse (Op =:= "l.ugt") orelse (Op =:= "l.uge")).

%% Conservatively detect terminators (multi-arg tailcalls, jump-table switches, MV ret)
%% that may require rbp-relative scratch slots.
xa_be_x64_term_may_use_tmp_p(Tm, Valtbl) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt")) of true -> case (is_list(Args) andalso Args =/= []) of true -> begin
                Kc = xa_be_x64_count_args_kinds(al_cdr(Args), 0, 0, Valtbl),
                ((al_car(Kc) > 6) orelse (al_cdr(Kc) >= 2))
            end; false -> nil end; false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (((Op =:= "switch") andalso (is_list(Args) andalso Args =/= []) andalso ((not (xa_air_v_op_tag(al_car(Args)) =:= var)) orelse (not al_null(xa_be_x64_switch_jtbl_info(Args, Valtbl))))) orelse ((Op =:= "ret") andalso (xa_list_len(Args) > 1))) end
    end.

%% Check whether any instruction in a block may use frame scratch slots.
xa_be_x64_blk_uses_tmp_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_inst_may_use_tmp_p(xa_air_v_inst_at(Insts, I))) of
            true -> true;
            false -> xa_be_x64_blk_uses_tmp_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Check whether any block or terminator in a function may require rbp-relative scratch slots.
xa_be_x64_fn_uses_tmp_p(Blks, I, N, Valtbl) ->
    case (I >= N) of
        true -> nil;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            case (al_truthy(xa_be_x64_blk_uses_tmp_p(Insts, 0, xa_air_v_ninsts(Insts))) orelse al_truthy(xa_be_x64_term_may_use_tmp_p(xa_air_blk_term(Blk), Valtbl))) of
                true -> true;
                false -> xa_be_x64_fn_uses_tmp_p(Blks, al_wrap((I + 1)), N, Valtbl)
            end
    end.

%% Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
xa_be_x64_fn_max_stage(Blks, I, N, Mx) ->
    case (I >= N) of
        true -> Mx;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_be_x64_blk_max_stage(Insts, 0, xa_air_v_ninsts(Insts), Mx),
            M2 = xa_be_x64_term_stage_need(xa_air_blk_term(Blk)),
            xa_be_x64_fn_max_stage(Blks, al_wrap((I + 1)), N, xa_be_x64_max2(M1, M2))
    end.

%% Single-pass scan for (cons max-stage has-call) over all blocks/instructions
xa_be_x64_scan_blk_frame(Insts, I, N, Mx, Hc) ->
    case (I >= N) of
        true -> [Mx | Hc];
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            C0 = case (al_len(Op) > 0) of
                true -> al_at(Op, 0);
                false -> 0
            end,
            case (C0 =:= 99) of
                true -> Need = case (Op =:= "call.clo") of
                    true -> xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(Ins)) - 1)));
                    false -> case (Op =:= "call.rt") of
                        true -> Args = xa_air_inst_args(Ins),
                        RtName = xa_air_v_callee_name(Args),
                        case (is_list(RtName) andalso al_truthy(xa_be_x64_rt_variadic_p(RtName))) of
                            true -> xa_be_x64_max2(0, al_wrap((xa_list_len(Args) - 1)));
                            false -> 0
                        end;
                        false -> 0
                    end
                end,
                xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, xa_be_x64_max2(Mx, Need), true);
                false -> case (C0 =:= 104) of
                    true -> case (Op =:= "h.mv.call") of
                        true -> Need_1 = xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(Ins)) - 1))),
                        xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, xa_be_x64_max2(Mx, Need_1), true);
                        false -> case (Op =:= "h.arena.exit") of
                            true -> Need_2 = case (xa_list_len(xa_air_inst_dsts(Ins)) > 1) of
                                true -> xa_list_len(xa_air_inst_args(Ins));
                                false -> 0
                            end,
                            xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, xa_be_x64_max2(Mx, Need_2), true);
                            false -> case (Op =:= "h.clo.new") of
                                true -> Na = xa_list_len(xa_air_inst_args(Ins)),
                                case (Na > 1) of
                                    true -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, xa_be_x64_max2(Mx, Na), true);
                                    false -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, Hc)
                                end;
                                false -> case ((Op =:= "h.arena.enter") orelse (Op =:= "h.catch.enter")) of
                                    true -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, true);
                                    false -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, Hc)
                                end
                            end
                        end
                    end;
                    false -> case (C0 =:= 108) of
                        true -> C2 = case (al_len(Op) > 2) of
                            true -> al_at(Op, 2);
                            false -> 0
                        end,
                        case (C2 =:= 97) of
                            true -> case (Op =:= "l.alloc.fill") of
                                true -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, xa_be_x64_max2(Mx, 1), true);
                                false -> case (Op =:= "l.alloc") of
                                    true -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, true);
                                    false -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, Hc)
                                end
                            end;
                            false -> case ((C2 =:= 115) andalso (Op =:= "l.store.wb")) of
                                true -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, true);
                                false -> case ((C2 =:= 109) andalso (Op =:= "l.memset")) of
                                    true -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, true);
                                    false -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, Hc)
                                end
                            end
                        end;
                        false -> xa_be_x64_scan_blk_frame(Insts, al_wrap((I + 1)), N, Mx, Hc)
                    end
                end
            end
    end.

xa_be_x64_scan_fn_frame(Blks, I, N, Mx, Hc) ->
    case (I >= N) of
        true -> [Mx | Hc];
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            R1 = xa_be_x64_scan_blk_frame(Insts, 0, xa_air_v_ninsts(Insts), Mx, Hc),
            Mx1 = al_car(R1),
            Hc1 = al_cdr(R1),
            Term = xa_air_blk_term(Blk),
            case (Term =:= nil orelse Term =:= []) of
                true -> xa_be_x64_scan_fn_frame(Blks, al_wrap((I + 1)), N, Mx1, Hc1);
                false ->
                    TmOp0 = xa_air_term_op(Term),
                    TmOp = case is_list(TmOp0) of
                        true -> TmOp0;
                        false -> al_str(TmOp0)
                    end,
                    C0 = case (al_len(TmOp) > 0) of
                        true -> al_at(TmOp, 0);
                        false -> 0
                    end,
                    case (C0 =:= 116) of
                        true -> Targs = xa_air_term_args(Term),
                        Tneed = xa_be_x64_term_stage_need(Term),
                        Thc = case Hc1 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((TmOp =:= "tailcall.clo") orelse (TmOp =:= "tailcall.rt") orelse ((TmOp =:= "trap") andalso (is_list(Targs) andalso Targs =/= []) andalso (al_str(xa_air_v_op_arg1(al_car(Targs))) =:= "user"))) end,
                        xa_be_x64_scan_fn_frame(Blks, al_wrap((I + 1)), N, xa_be_x64_max2(Mx1, Tneed), Thc);
                        false -> case ((C0 =:= 104) andalso (TmOp =:= "h.catch-ret")) of
                            true -> xa_be_x64_scan_fn_frame(Blks, al_wrap((I + 1)), N, Mx1, true);
                            false -> xa_be_x64_scan_fn_frame(Blks, al_wrap((I + 1)), N, Mx1, Hc1)
                        end
                    end
            end
    end.

%% Pre-resolve every allocated vreg's concrete x86-64 operand into a single `vname -> xloc` map once per function.
xa_be_x64_build_xloc_map(Vregs, I, N, LocMap, Rmap1, Tmp0, Tmp1, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Vr = al_at(Vregs, I),
            Vid = xa_air_ra_vreg_id(Vr),
            Loc = maps:get(Vid, LocMap, nil),
            case (Loc =:= nil orelse Loc =:= []) of
                true -> xa_be_x64_build_xloc_map(Vregs, al_wrap((I + 1)), N, LocMap, Rmap1, Tmp0, Tmp1, Acc);
                false ->
                    Vname = xa_air_ra_vreg_name(Vr),
                    Xloc = case is_list(Loc) of
                        true -> Gid = xa_be_x64_gpr_id(Loc),
                        case (Gid >= 0) of
                            true -> [gpr | Gid];
                            false ->
                                Xid = xa_be_x64_xmm_id(Loc),
                                case (Xid >= 0) of
                                    true -> [xmm | Xid];
                                    false -> nil
                                end
                        end;
                        false -> case (is_list(Loc) andalso Loc =/= []) of
                            true -> Tag = al_car(Loc),
                            case (Tag =:= 'gc-slot') of
                                true -> [mem | al_wrap((-16 - al_wrap((8 * al_nth(1, Loc)))))];
                                false -> case (Tag =:= 'raw-slot') of
                                    true -> Off = maps:get(al_nth(1, Loc), Rmap1, nil),
                                    case (Off =:= nil orelse Off =:= []) of
                                        true -> nil;
                                        false ->
                                            [case (xa_air_ra_vreg_rep(Vr) =:= "simd") of
    true -> 'mem-simd';
    false -> mem
end | Off]
                                    end;
                                    false -> case (Tag =:= 'simd-slot') of
                                        true -> Off_1 = maps:get(al_nth(1, Loc), Rmap1, nil),
                                        case (Off_1 =:= nil orelse Off_1 =:= []) of
                                            true -> nil;
                                            false -> ['mem-simd' | Off_1]
                                        end;
                                        false -> case (Tag =:= 'scratch-slot') of
                                            true -> [mem | Tmp0];
                                            false -> case (Tag =:= 'fp-tmp') of
                                                true -> ['mem-16tmp' | Tmp0];
                                                false -> case (Tag =:= 'fp-tmp2') of
                                                    true -> ['mem-16tmp' | Tmp1];
                                                    false -> case (Tag =:= 'simd-tmp') of
                                                        true -> ['mem-simd' | Tmp0];
                                                        false -> case (Tag =:= 'simd-tmp2') of
                                                            true -> ['mem-simd' | Tmp1];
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
                    end,
                    Nacc = case (Xloc =:= nil orelse Xloc =:= []) of
                        true -> Acc;
                        false -> al_put(Acc, Vname, Xloc)
                    end,
                    xa_be_x64_build_xloc_map(Vregs, al_wrap((I + 1)), N, LocMap, Rmap1, Tmp0, Tmp1, Nacc)
            end
    end.

%% Compute the complete x86-64 stack frame layout (counted vs uncounted vs frameless,
%% GC header/slots, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area).
xa_be_x64_build_frame_opts(AirFn, Mfn, RaRes, VrepM, FramelessMode) ->
    Blks = xa_air_fn_blocks(AirFn),
    Nb = xa_air_v_nblks(Blks),
    Valtbl = xa_air_fn_valtbl(AirFn),
    Vregs = xa_air_ra_mfn_vregs(Mfn),
    Nv = al_len(Vregs),
    LocMap = xa_air_ra_res_loc_map(RaRes),
    RaCounted = xa_air_ra_res_counted_p(RaRes),
    RaNgc = xa_air_ra_res_n_gc_slots(RaRes),
    Fscan = xa_be_x64_scan_fn_frame(Blks, 0, Nb, 0, nil),
    MaxStage = al_car(Fscan),
    HasCall = al_cdr(Fscan),
    HasSimd = xa_be_x64_vregs_has_simd_p(Vregs, 0, Nv),
    LiveM = xa_be_x64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(RaRes)), #{}),
    PcTmp = xa_be_x64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(RaRes)),
    SavedRoots = xa_be_x64_extract_root_regs(xa_air_ra_res_saved_roots(RaRes), nil),
    KRoots = xa_list_len(SavedRoots),
    EffCounted = case RaCounted of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (MaxStage > 0) end,
    EffNgcRa = case al_truthy(EffCounted) of
        true ->
            case al_truthy(RaCounted) of
                true -> RaNgc;
                false -> KRoots
            end;
        false -> 0
    end,
    NTot = case al_truthy(EffCounted) of
        true -> al_wrap((EffNgcRa + MaxStage));
        false -> 0
    end,
    StageStart = EffNgcRa,
    Rscan = xa_be_x64_scan_raw_slots(Vregs, 0, Nv, LocMap, #{}, -1),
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
    HasMvExtras = (xa_list_len(xa_air_fn_rets(AirFn)) > 4),
    CanFramelessBase = ((not al_truthy(EffCounted)) andalso (not al_truthy(HasCall)) andalso (SavedRoots =:= nil orelse SavedRoots =:= []) andalso (not al_truthy(HasRaw)) andalso (ProfFid =:= nil orelse ProfFid =:= []) andalso (not al_truthy(HasAlloca)) andalso (not al_truthy(HasMvExtras))),
    FramelessP = case (FramelessMode =:= 'force-frame') of
        true -> nil;
        false -> case (FramelessMode =:= 'try-frameless') of
            true -> case al_truthy(CanFramelessBase) of true -> (not al_truthy(PcTmp)); false -> nil end;
            false -> case al_truthy(CanFramelessBase) of true -> case (not al_truthy(PcTmp)) of true -> case (not al_truthy(HasSimd)) of true -> case al_truthy(begin
    Pk = xa_be_x64_count_params_kinds(xa_air_fn_params(AirFn), 0, 0),
    ((al_car(Pk) =< 6) andalso (al_cdr(Pk) < 2))
end) of true -> (not al_truthy(xa_be_x64_fn_uses_tmp_p(Blks, 0, Nb, Valtbl))); false -> nil end; false -> nil end; false -> nil end; false -> nil end
        end
    end,
    Rsplit = case al_truthy(HasRaw) of
        true -> xa_be_x64_split_raw_slots(0, MaxRawIdx, SimdM, nil, nil);
        false -> [nil]
    end,
    S16 = al_car(Rsplit),
    S8 = al_cdr(Rsplit),
    N16 = xa_list_len(S16),
    N8 = xa_list_len(S8),
    TopUsed = al_wrap((8 * al_wrap((1 + NTot)))),
    SavedRawRegs = case al_truthy(EffCounted) of
        true -> nil;
        false -> SavedRoots
    end,
    NSavedRaw = xa_list_len(SavedRawRegs),
    PosAfter16 = case (N16 > 0) of
        true ->
            First16 = xa_be_x64_align_up(TopUsed, 16),
            al_wrap((First16 + al_wrap((16 * N16))));
        false -> TopUsed
    end,
    Rmap0 = case (N16 > 0) of
        true -> xa_be_x64_map_16b_slots(S16, xa_be_x64_align_up(TopUsed, 16), #{});
        false -> #{}
    end,
    SavedRawOffs = xa_be_x64_map_saved_regs(SavedRawRegs, PosAfter16, nil),
    PosAfterSaved = al_wrap((PosAfter16 + al_wrap((8 * NSavedRaw)))),
    Rmap1 = xa_be_x64_map_8b_slots(S8, PosAfterSaved, Rmap0),
    PosAfter8 = al_wrap((PosAfterSaved + al_wrap((8 * N8)))),
    ProfOff = case (ProfFid =:= nil orelse ProfFid =:= []) of
        true -> 0;
        false -> al_wrap((0 - al_wrap((PosAfter8 + 8))))
    end,
    PosAfterProf = case (ProfFid =:= nil orelse ProfFid =:= []) of
        true -> PosAfter8;
        false -> al_wrap((PosAfter8 + 8))
    end,
    TmpBase = xa_be_x64_align_up(PosAfterProf, 16),
    Tmp0Off = al_wrap((0 - al_wrap((TmpBase + 16)))),
    Tmp1Off = al_wrap((0 - al_wrap((TmpBase + 32)))),
    Tmp2Off = al_wrap((0 - al_wrap((TmpBase + 48)))),
    Tmp3Off = al_wrap((0 - al_wrap((TmpBase + 64)))),
    AllocaStartPos = xa_be_x64_align_up(al_wrap((TmpBase + 64)), 16),
    AllocaEndPos = xa_be_x64_align_up(al_wrap((AllocaStartPos + TotalAllocaBytes)), 16),
    AllocaBaseRbpOff = case al_truthy(HasAlloca) of
        true -> al_wrap((0 - AllocaEndPos));
        false -> 0
    end,
    TotalBelow = case al_truthy(FramelessP) of
        true -> 0;
        false -> case al_truthy(HasAlloca) of
            true -> AllocaEndPos;
            false -> xa_be_x64_align_up(al_wrap((TmpBase + 64)), 16)
        end
    end,
    RawSub = case al_truthy(FramelessP) of
        true -> 0;
        false -> al_wrap((TotalBelow - TopUsed))
    end,
    XlocMap = xa_be_x64_build_xloc_map(Vregs, 0, Nv, LocMap, Rmap1, Tmp0Off, Tmp1Off, #{}),
    al_vec(['x64-frame', EffCounted, FramelessP, EffNgcRa, MaxStage, NTot, StageStart, SavedRoots, SavedRawOffs, Rmap1, Tmp0Off, Tmp1Off, Tmp2Off, Tmp3Off, RawSub, TotalBelow, VrepM, HasSimd, LiveM, ProfFid, ProfOff, AllocaBaseRbpOff, AllocaOffsMap, PosAfterProf, TopUsed, XlocMap]).

%% Build the default x86-64 frame descriptor using conservative frameless eligibility.
xa_be_x64_build_frame(AirFn, Mfn, RaRes, VrepM) ->
    xa_be_x64_build_frame_opts(AirFn, Mfn, RaRes, VrepM, nil).

%% Convert RA loc -> concrete x64 operand:
%% (cons 'gpr id) | (cons 'xmm id) | (cons 'mem off) | (cons 'mem-simd off) | (cons 'mem-16tmp off)
xa_be_x64_resolve_loc_typed(Loc, SimdP, Fr) ->
    case is_list(Loc) of
        true -> Gid = xa_be_x64_gpr_id(Loc),
        case (Gid >= 0) of
            true -> [gpr | Gid];
            false ->
                Xid = xa_be_x64_xmm_id(Loc),
                case (Xid >= 0) of
                    true -> [xmm | Xid];
                    false -> error(("Unknown x64 register: " ++ Loc))
                end
        end;
        false -> case (is_list(Loc) andalso Loc =/= []) of
            true -> Tag = al_car(Loc),
            case (Tag =:= 'gc-slot') of
                true -> [mem | al_wrap((-16 - al_wrap((8 * al_nth(1, Loc)))))];
                false -> case (Tag =:= 'raw-slot') of
                    true -> Off = maps:get(al_nth(1, Loc), xa_be_x64_fr_raw_map(Fr), nil),
                    case (Off =:= nil orelse Off =:= []) of
                        true -> error(("Missing raw-slot offset: " ++ al_str(al_nth(1, Loc))));
                        false ->
                            [case al_truthy(SimdP) of
    true -> 'mem-simd';
    false -> mem
end | Off]
                    end;
                    false -> case (Tag =:= 'simd-slot') of
                        true -> Off_1 = maps:get(al_nth(1, Loc), xa_be_x64_fr_raw_map(Fr), nil),
                        case (Off_1 =:= nil orelse Off_1 =:= []) of
                            true -> error(("Missing simd-slot offset: " ++ al_str(al_nth(1, Loc))));
                            false -> ['mem-simd' | Off_1]
                        end;
                        false -> case (Tag =:= 'scratch-slot') of
                            true -> [mem | xa_be_x64_fr_tmp0(Fr)];
                            false -> case (Tag =:= 'fp-tmp') of
                                true -> ['mem-16tmp' | xa_be_x64_fr_tmp0(Fr)];
                                false -> case (Tag =:= 'fp-tmp2') of
                                    true -> ['mem-16tmp' | xa_be_x64_fr_tmp1(Fr)];
                                    false -> case (Tag =:= 'simd-tmp') of
                                        true -> ['mem-simd' | xa_be_x64_fr_tmp0(Fr)];
                                        false -> case (Tag =:= 'simd-tmp2') of
                                            true -> ['mem-simd' | xa_be_x64_fr_tmp1(Fr)];
                                            false -> error(("Unsupported loc: " ++ format_sexp(Loc)))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> error(("Invalid loc: " ++ format_sexp(Loc)))
        end
    end.

%% Resolve an RA location to a non-SIMD concrete x86-64 operand (gpr, xmm, or rbp-relative mem).
xa_be_x64_resolve_loc(Loc, Fr) ->
    xa_be_x64_resolve_loc_typed(Loc, nil, Fr).

%% Compute the rbp displacement for counted GC slot s: -16 - 8*s (below saved rbp and slot-count header).
xa_be_x64_gc_slot_off(S) ->
    al_wrap((-16 - al_wrap((8 * S)))).

%% Compute the rbp displacement for reusable GC staging slot idx.
xa_be_x64_stage_slot_off(Fr, Idx) ->
    xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(Fr) + Idx))).

%% Return the lowest rbp displacement of a reversed-order staged argv array so [argv + 8*j] ascends.
xa_be_x64_stage_argv_off(Fr, Argc) ->
    xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(Fr) + al_wrap((Argc - 1))))).

%% State threaded through codegen:
%% (list acc cold-acc cmod)
%% Prepend one x86-64 IR instruction onto the hot code accumulator in codegen state.
xa_be_x64_emit(Ins, St) ->
    [[Ins | al_car(St)] | al_cdr(St)].

%% Prepend one x86-64 IR instruction onto the out-of-line cold code accumulator.
xa_be_x64_emit_cold(Ins, St) ->
    [al_nth(0, St), [Ins | al_nth(1, St)], al_nth(2, St)].

%% Allocate a fresh local code label from the module state while preserving accumulators.
xa_be_x64_new_lbl(Pfx, St) ->
    Lp = xa_cmod_label(Pfx, al_nth(2, St)),
    [al_car(Lp) | [al_nth(0, St), al_nth(1, St), al_cdr(Lp)]].

%% Extract the hardware GPR id (0..15) from a resolved operand, or -1 if memory/XMM.
xa_be_x64_op_gpr_id(Xloc) ->
    case ((is_list(Xloc) andalso Xloc =/= []) andalso (al_car(Xloc) =:= gpr)) of
        true -> al_cdr(Xloc);
        false -> -1
    end.

%% Extract the hardware XMM id (0..15) from a resolved operand, or -1 if memory/GPR.
xa_be_x64_op_xmm_id(Xloc) ->
    case ((is_list(Xloc) andalso Xloc =/= []) andalso (al_car(Xloc) =:= xmm)) of
        true -> al_cdr(Xloc);
        false -> -1
    end.

%% Return the first candidate register id not present in the forbidden set.
% -spec xa_be_x64_pick_temp_loop(xa_be_x64_i64_list(), xa_be_x64_i64_list()) -> integer().
xa_be_x64_pick_temp_loop(Cands, Forbid) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> 0;
        false -> case al_truthy(xa_be_x64_in_list_p(al_car(Cands), Forbid)) of
            true -> xa_be_x64_pick_temp_loop(al_cdr(Cands), Forbid);
            false -> al_car(Cands)
        end
    end.

%% Pick a temporary GPR outside the forbidden list (preferring caller-saved regs) for save/restore use.
% -spec xa_be_x64_pick_gpr_temp(xa_be_x64_i64_list()) -> integer().
xa_be_x64_pick_gpr_temp(Forbid) ->
    xa_be_x64_pick_temp_loop([0, 1, 2, 6, 7, 8, 9, 10], Forbid).

%% Pick a temporary XMM register outside the forbidden list (preferring xmm15/xmm14 first).
% -spec xa_be_x64_pick_xmm_temp(xa_be_x64_i64_list()) -> integer().
xa_be_x64_pick_xmm_temp(Forbid) ->
    xa_be_x64_pick_temp_loop([15, 14, 0, 1, 2, 3], Forbid).

%% Emit a move loading a resolved GPR, rbp-relative slot, or XMM operand into a target GPR.
xa_be_x64_load_gpr(Xloc, Reg, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= gpr) of
        true -> case (Val =:= Reg) of
            true -> St;
            false -> xa_be_x64_emit([1, Reg, Val], St)
        end;
        false -> case (Tag =:= mem) of
            true -> xa_be_x64_emit([2, Reg, 5, Val], St);
            false -> case (Tag =:= xmm) of
                true -> xa_be_x64_emit([80, Reg, Val], St);
                false -> St
            end
        end
    end.

%% Emit a move storing a GPR value into a resolved GPR, rbp-relative slot, or XMM operand.
xa_be_x64_store_gpr(Xloc, Reg, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= gpr) of
        true -> case (Val =:= Reg) of
            true -> St;
            false -> xa_be_x64_emit([1, Val, Reg], St)
        end;
        false -> case (Tag =:= mem) of
            true -> xa_be_x64_emit([3, 5, Val, Reg], St);
            false -> case (Tag =:= xmm) of
                true -> xa_be_x64_emit([79, Val, Reg], St);
                false -> St
            end
        end
    end.

%% Load a resolved operand into an XMM register, preserving full 128-bit lanes via tmp3
%% when the function uses SIMD (since movsd only copies the low 64 bits).
xa_be_x64_load_xmm(Xloc, Xreg, Fr, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= xmm) of
        true -> case (Val =:= Xreg) of
            true -> St;
            false -> case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
                true -> Tmp3 = xa_be_x64_fr_tmp3(Fr),
                _Th1 = St,
                _Th2 = xa_be_x64_emit([98, 5, Tmp3, Val], _Th1),
                xa_be_x64_emit([97, Xreg, 5, Tmp3], _Th2);
                false -> xa_be_x64_emit([94, Xreg, Val], St)
            end
        end;
        false -> case (Tag =:= mem) of
            true -> xa_be_x64_emit([95, Xreg, 5, Val], St);
            false -> case ((Tag =:= 'mem-simd') orelse (Tag =:= 'mem-16tmp')) of
                true -> xa_be_x64_emit([97, Xreg, 5, Val], St);
                false -> case (Tag =:= gpr) of
                    true -> xa_be_x64_emit([79, Xreg, Val], St);
                    false -> St
                end
            end
        end
    end.

%% Construct a width-appropriate XMM save instruction (movups if SIMD is active, else movsd).
xa_be_x64_xmm_save_ins(Fr, Base, Disp, Xreg) ->
    [case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
    true -> 98;
    false -> 96
end, Base, Disp, Xreg].

%% Construct a width-appropriate XMM restore instruction (movups if SIMD is active, else movsd).
xa_be_x64_xmm_rest_ins(Fr, Xreg, Base, Disp) ->
    [case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
    true -> 97;
    false -> 95
end, Xreg, Base, Disp].

%% Store an XMM register into a resolved destination, preserving 128-bit SIMD lanes when active.
xa_be_x64_store_xmm(Xloc, Xreg, Fr, St) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    case (Tag =:= xmm) of
        true -> case (Val =:= Xreg) of
            true -> St;
            false -> case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
                true -> Tmp3 = xa_be_x64_fr_tmp3(Fr),
                _Th1 = St,
                _Th2 = xa_be_x64_emit([98, 5, Tmp3, Xreg], _Th1),
                xa_be_x64_emit([97, Val, 5, Tmp3], _Th2);
                false -> xa_be_x64_emit([94, Val, Xreg], St)
            end
        end;
        false -> case (Tag =:= mem) of
            true -> xa_be_x64_emit([96, 5, Val, Xreg], St);
            false -> case ((Tag =:= 'mem-simd') orelse (Tag =:= 'mem-16tmp')) of
                true -> xa_be_x64_emit([98, 5, Val, Xreg], St);
                false -> case (Tag =:= gpr) of
                    true -> xa_be_x64_emit([80, Val, Xreg], St);
                    false -> St
                end
            end
        end
    end.

%% Emit a move between any two resolved x86-64 locations, routing mem-to-mem copies through
%% unallocated scratch r11 (two 8-byte moves for 16-byte SIMD slots).
xa_be_x64_mov_xloc(DstXloc, SrcXloc, Fr, St) ->
    case (DstXloc =:= SrcXloc) of
        true -> St;
        false ->
            Dt = al_car(DstXloc),
            Dv = al_cdr(DstXloc),
            ST = al_car(SrcXloc),
            Sv = al_cdr(SrcXloc),
            case (Dt =:= gpr) of
                true -> xa_be_x64_load_gpr(SrcXloc, Dv, St);
                false -> case (ST =:= gpr) of
                    true -> xa_be_x64_store_gpr(DstXloc, Sv, St);
                    false -> case (Dt =:= xmm) of
                        true -> xa_be_x64_load_xmm(SrcXloc, Dv, Fr, St);
                        false -> case (ST =:= xmm) of
                            true -> xa_be_x64_store_xmm(DstXloc, Sv, Fr, St);
                            false -> case (((Dt =:= 'mem-simd') orelse (Dt =:= 'mem-16tmp')) andalso ((ST =:= 'mem-simd') orelse (ST =:= 'mem-16tmp'))) of
                                true -> _Th1 = St,
                                _Th2 = xa_be_x64_emit([2, 11, 5, Sv], _Th1),
                                _Th3 = xa_be_x64_emit([3, 5, Dv, 11], _Th2),
                                _Th4 = xa_be_x64_emit([2, 11, 5, al_wrap((Sv + 8))], _Th3),
                                xa_be_x64_emit([3, 5, al_wrap((Dv + 8)), 11], _Th4);
                                false -> _Th1_1 = St,
                                _Th2_1 = xa_be_x64_emit([2, 11, 5, Sv], _Th1_1),
                                xa_be_x64_emit([3, 5, Dv, 11], _Th2_1)
                            end
                        end
                    end
                end
            end
    end.

%% Lower a cycle-free sequence of RA parallel-copy moves into concrete x86-64 instructions.
xa_be_x64_emit_parcopy_movs(Movs, Fr, St) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> St;
        false ->
            M = al_car(Movs),
            Dloc = xa_be_x64_resolve_loc(al_nth(1, M), Fr),
            Sloc = xa_be_x64_resolve_loc(al_nth(2, M), Fr),
            xa_be_x64_emit_parcopy_movs(al_cdr(Movs), Fr, xa_be_x64_mov_xloc(Dloc, Sloc, Fr, St))
    end.

%% Allocate a parallel-safe, unique static data label prefixed with the module's object prefix.
xa_be_x64_new_data_lbl(Pfx, St) ->
    Lp = xa_cmod_next_id(al_nth(2, St)),
    Cm1 = al_cdr(Lp),
    [xa_obj_sym(Pfx, al_car(Lp), Cm1) | [al_nth(0, St), al_nth(1, St), Cm1]].

%% Emit an 8B-aligned immutable static f64 heap box (header 4312 + raw bits) in .data
%% and load its tag-5 pointer into reg.
xa_be_x64_emit_static_f64_box(Bits, Reg, St) ->
    Lp = xa_be_x64_new_data_lbl("xbx_df64_", St),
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
    _Th3_1 = xa_be_x64_emit([15, Reg, Lbl], _Th2_1),
    xa_be_x64_emit([11, Reg, 5], _Th3_1).

%% Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
%% 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
xa_be_x64_emit_raw_str_data(Lbl, Payload, Cm) ->
    N = al_len(Payload),
    _Th1 = Cm,
    _Th2 = xa_cmod_emit_data([50], _Th1),
    _Th3 = xa_cmod_emit_data([0, Lbl], _Th2),
    _Th4 = xa_cmod_emit_data([48, Payload], _Th3),
    xa_cmod_emit_data([49, al_wrap((xa_be_x64_align_up(al_wrap((N + 1)), 8) - N))], _Th4).

%% Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-x64-load-const-reg and laid
%% out from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
xa_be_x64_raw_str_align_ok_p(N) ->
    case (N < 0) of
        true -> true;
        false ->
            Dm = al_put(#{}, "rs", ["raw", al_sub("0123456789abcdefghijklmnopqrstuvwxyz", 0, N)]),
            St = xa_be_x64_load_const_reg(['imm-data', "rs"], 0, nil, Dm, [nil, nil, xa_cmod_new()]),
            Items = lists:reverse(xa_cmod_xcmdata(al_nth(2, St))),
            P1 = xa_pass1_loop(Items, 3, 0, nil),
            Li = al_nth(1, Items),
            case ((al_car(Li) =:= 0) andalso (xa_lookup_label(al_nth(1, Li), al_cdr(P1)) =:= 8) andalso (al_car(P1) =:= al_wrap((8 + xa_be_x64_align_up(al_wrap((N + 1)), 8))))) of
                true -> xa_be_x64_raw_str_align_ok_p(al_wrap((N - 1)));
                false -> nil
            end
    end.

%% Self-test helper: an xa-rt-data-bclo static closure record laid out from an odd offset must self-align to 8 (its
%% tagged value is address + 4) and span exactly 40 bytes.
xa_be_x64_bclo_align_ok_p() ->
    P1 = xa_pass1_loop(lists:reverse(xa_rt_data_bclo("c", "f", 1, nil)), 3, 0, nil),
    ((xa_lookup_label("c", al_cdr(P1)) =:= 8) andalso (al_car(P1) =:= 48)).

%% Pack a list of byte values little-endian into 64-bit data words in the module data section.
xa_be_x64_emit_byte_list_data(Xs, Cm) ->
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
            Qw = xa_be_x64_u64_to_i64((Lo32 + (Hi32 * 4294967296))),
            xa_be_x64_emit_byte_list_data(Rest, xa_cmod_emit_data([46, Qw], Cm))
    end.

%% Emit a sequence of 64-bit integer words into the module data section.
xa_be_x64_emit_i64_list_data(Xs, Cm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cm;
        false -> xa_be_x64_emit_i64_list_data(al_cdr(Xs), xa_cmod_emit_data([46, al_car(Xs)], Cm))
    end.

%% Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
xa_be_x64_emit_i32_list_data(Xs, Cm) ->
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
            Qw = xa_be_x64_u64_to_i64((W0 + (W1 * 4294967296))),
            xa_be_x64_emit_i32_list_data(Rest, xa_cmod_emit_data([46, Qw], Cm))
    end.

%% Tail-recursively convert a vector slice to a list.
% -spec xa_be_x64_vec_to_list_loop(list(A), integer(), integer(), list(A)) -> list(A).
xa_be_x64_vec_to_list_loop(V, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_be_x64_vec_to_list_loop(V, al_wrap((I + 1)), N, [al_at(V, I) | Acc])
    end.

%% Normalize a compile-time vector or list datum into a plain list for static data emission.
xa_be_x64_vec_to_list(V) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> xa_be_x64_vec_to_list_loop(V, 0, al_len(V), nil);
        false -> V
    end.

%% Load constant operand into GPR `reg`, updating `cmod` in `st`
xa_be_x64_load_const_reg(Op, Reg, BoxIntP, DataMap, St) ->
    Tag = xa_air_v_op_tag(Op),
    A1 = xa_air_v_op_arg1(Op),
    case (Tag =:= 'imm-nil') of
        true -> xa_be_x64_emit([4, Reg, 7], St);
        false -> case (Tag =:= 'imm-t') of
            true -> xa_be_x64_emit([16, Reg, "rt_val_t"], St);
            false -> case (Tag =:= 'imm-i') of
                true -> case al_truthy(BoxIntP) of
                    true ->
                        case al_truthy(xa_be_x64_fixnum_fits(A1)) of
                            true -> xa_be_x64_emit([4, Reg, (A1 * 8)], St);
                            false ->
                                Pair = xa_cmod_intern_big(number_to_string(A1), al_nth(2, St)),
                                Lbl = xa_obj_sym("xbig_", al_car(Pair), al_cdr(Pair)),
                                St1 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair)],
                                xa_be_x64_emit([16, Reg, Lbl], St1)
                        end;
                    false -> xa_be_x64_emit([4, Reg, A1], St)
                end;
                false -> case (Tag =:= 'imm-sym') of
                    true -> Low = string:lowercase(A1),
                    case (Low =:= "t") of
                        true -> xa_be_x64_emit([16, Reg, "rt_val_t"], St);
                        false ->
                            Pair_1 = xa_cmod_intern_sym(Low, al_nth(2, St)),
                            Lbl_1 = xa_obj_sym("xsym_", al_car(Pair_1), al_cdr(Pair_1)),
                            St1_1 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_1)],
                            xa_be_x64_emit([16, Reg, Lbl_1], St1_1)
                    end;
                    false -> case (Tag =:= 'imm-str') of
                        true -> case (al_len(A1) =:= 0) of
                            true -> xa_be_x64_emit([16, Reg, "rt_val_empty_str"], St);
                            false ->
                                Pair_2 = xa_cmod_intern_str(A1, al_nth(2, St)),
                                Lbl_2 = xa_obj_sym("xstr_", al_car(Pair_2), al_cdr(Pair_2)),
                                St1_2 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_2)],
                                _Th1 = St1_2,
                                _Th2 = xa_be_x64_emit([15, Reg, Lbl_2], _Th1),
                                xa_be_x64_emit([11, Reg, 2], _Th2)
                        end;
                        false -> case (Tag =:= 'imm-f') of
                            true -> Spbits = xa_be_x64_float_special_bits(A1),
                            case (not (Spbits =:= nil orelse Spbits =:= [])) of
                                true -> case al_truthy(BoxIntP) of
                                    true -> xa_be_x64_emit_static_f64_box(Spbits, Reg, St);
                                    false -> xa_be_x64_emit([4, Reg, Spbits], St)
                                end;
                                false -> case al_truthy(xa_air_hex_imm_p(A1)) of
                                    true -> Hbits = xa_be_x64_parse_hex_i64(A1),
                                    case al_truthy(BoxIntP) of
                                        true -> xa_be_x64_emit_static_f64_box(Hbits, Reg, St);
                                        false -> xa_be_x64_emit([4, Reg, Hbits], St)
                                    end;
                                    false -> Fv = al_f64(A1),
                                    Pair_3 = xa_cmod_add_quote(Fv, al_nth(2, St)),
                                    Lbl_3 = xa_obj_sym("xq_", al_car(Pair_3), al_cdr(Pair_3)),
                                    St1_3 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_3)],
                                    case al_truthy(BoxIntP) of
                                        true -> xa_be_x64_emit([16, Reg, Lbl_3], St1_3);
                                        false ->
                                            _Th1_1 = St1_3,
                                            _Th2_1 = xa_be_x64_emit([16, Reg, Lbl_3], _Th1_1),
                                            xa_be_x64_emit([2, Reg, Reg, 3], _Th2_1)
                                    end
                                end
                            end;
                            false -> case (Tag =:= 'imm-data') of
                                true -> Entry = case (DataMap =:= nil orelse DataMap =:= []) of
                                    true -> nil;
                                    false -> maps:get(A1, DataMap, nil)
                                end,
                                case (Entry =:= nil orelse Entry =:= []) of
                                    true -> xa_be_x64_emit([4, Reg, 7], St);
                                    false ->
                                        Kind = al_nth(0, Entry),
                                        Payload = al_nth(1, Entry),
                                        case (Kind =:= "string") of
                                            true -> xa_be_x64_load_const_reg(['imm-str', Payload], Reg, BoxIntP, DataMap, St);
                                            false -> case (Kind =:= "bytes") of
                                                true -> case is_list(Payload) of
                                                    true -> xa_be_x64_load_const_reg(['imm-str', Payload], Reg, BoxIntP, DataMap, St);
                                                    false ->
                                                        Lp = xa_be_x64_new_data_lbl("xbx_db_", St),
                                                        Lbl_4 = al_car(Lp),
                                                        St1_4 = al_cdr(Lp),
                                                        Bs = xa_be_x64_vec_to_list(Payload),
                                                        N = xa_list_len(Bs),
                                                        Aligned = xa_be_x64_align_up((17 + N), 8),
                                                        Hdr = (16 + (Aligned * 256)),
                                                        Cm0 = begin
                                                            _Th1_2 = al_nth(2, St1_4),
                                                            _Th2_2 = xa_cmod_emit_data([50], _Th1_2),
                                                            _Th3 = xa_cmod_emit_data([0, Lbl_4], _Th2_2),
                                                            _Th4 = xa_cmod_emit_data([46, Hdr], _Th3),
                                                            _Th5 = xa_cmod_emit_data([46, N], _Th4),
                                                            xa_be_x64_emit_byte_list_data(Bs, _Th5)
                                                        end,
                                                        Cm1 = case (al_mod(N, 8) =:= 0) of
                                                            true -> xa_cmod_emit_data([46, 0], Cm0);
                                                            false -> Cm0
                                                        end,
                                                        _Th1_3 = [al_nth(0, St1_4), al_nth(1, St1_4), Cm1],
                                                        _Th2_3 = xa_be_x64_emit([15, Reg, Lbl_4], _Th1_3),
                                                        xa_be_x64_emit([11, Reg, 2], _Th2_3)
                                                end;
                                                false -> case (Kind =:= "raw") of
                                                    true -> case is_number(Payload) of
                                                        true -> xa_be_x64_emit([4, Reg, Payload], St);
                                                        false -> case is_list(Payload) of
                                                            true -> Lp_1 = xa_be_x64_new_data_lbl("xbx_dr_", St),
                                                            Lbl_5 = al_car(Lp_1),
                                                            St1_5 = al_cdr(Lp_1),
                                                            Cm1_1 = xa_be_x64_emit_raw_str_data(Lbl_5, Payload, al_nth(2, St1_5)),
                                                            xa_be_x64_emit([15, Reg, Lbl_5], [al_nth(0, St1_5), al_nth(1, St1_5), Cm1_1]);
                                                            false -> case ((is_list(Payload) andalso Payload =/= []) orelse (is_tuple(Payload) andalso element(1, Payload) =:= al_vec)) of
                                                                true -> Lp_2 = xa_be_x64_new_data_lbl("xbx_dr_", St),
                                                                Lbl_6 = al_car(Lp_2),
                                                                St1_6 = al_cdr(Lp_2),
                                                                Bs_1 = xa_be_x64_vec_to_list(Payload),
                                                                Cm1_2 = xa_be_x64_emit_byte_list_data(Bs_1, xa_cmod_emit_data([0, Lbl_6], xa_cmod_emit_data([50], al_nth(2, St1_6)))),
                                                                xa_be_x64_emit([15, Reg, Lbl_6], [al_nth(0, St1_6), al_nth(1, St1_6), Cm1_2]);
                                                                false -> xa_be_x64_emit([4, Reg, 0], St)
                                                            end
                                                        end
                                                    end;
                                                    false -> case (Kind =:= "symbol") of
                                                        true -> xa_be_x64_load_const_reg(['imm-sym', al_str(Payload)], Reg, BoxIntP, DataMap, St);
                                                        false -> case (Kind =:= "bigint") of
                                                            true -> Dec = case is_list(Payload) of
                                                                true -> Payload;
                                                                false -> number_to_string(Payload)
                                                            end,
                                                            Pair_4 = xa_cmod_intern_big(Dec, al_nth(2, St)),
                                                            Lbl_7 = xa_obj_sym("xbig_", al_car(Pair_4), al_cdr(Pair_4)),
                                                            St1_7 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_4)],
                                                            xa_be_x64_emit([16, Reg, Lbl_7], St1_7);
                                                            false -> case (Kind =:= "f64") of
                                                                true -> S = case is_float(Payload) of
                                                                    true -> f64_to_str(Payload);
                                                                    false -> al_str(Payload)
                                                                end,
                                                                xa_be_x64_load_const_reg(['imm-f', S], Reg, BoxIntP, DataMap, St);
                                                                false -> case ((Kind =:= "u8-vec") orelse (Kind =:= "i32-vec") orelse (Kind =:= "i64-vec")) of
                                                                    true -> Lp_3 = xa_be_x64_new_data_lbl("xbx_dtv_", St),
                                                                    Lbl_8 = al_car(Lp_3),
                                                                    St1_8 = al_cdr(Lp_3),
                                                                    Xs = case (Payload =:= nil orelse Payload =:= []) of
                                                                        true -> nil;
                                                                        false -> xa_be_x64_vec_to_list(Payload)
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
                                                                    Aligned_1 = xa_be_x64_align_up((16 + (N_1 * Eb)), 8),
                                                                    Hdr_1 = (Knum + (Aligned_1 * 256)),
                                                                    Cm1_3 = begin
                                                                        _Th1_4 = al_nth(2, St1_8),
                                                                        _Th2_4 = xa_cmod_emit_data([50], _Th1_4),
                                                                        _Th3_1 = xa_cmod_emit_data([0, Lbl_8], _Th2_4),
                                                                        _Th4_1 = xa_cmod_emit_data([46, Hdr_1], _Th3_1),
                                                                        xa_cmod_emit_data([46, N_1], _Th4_1)
                                                                    end,
                                                                    _Th1_5 = case (Kind =:= "u8-vec") of
                                                                        true -> xa_be_x64_emit_byte_list_data(Xs, Cm1_3);
                                                                        false -> case (Kind =:= "i32-vec") of
                                                                            true -> xa_be_x64_emit_i32_list_data(Xs, Cm1_3);
                                                                            false -> xa_be_x64_emit_i64_list_data(Xs, Cm1_3)
                                                                        end
                                                                    end,
                                                                    _Th2_5 = [al_nth(0, St1_8), al_nth(1, St1_8), _Th1_5],
                                                                    _Th3_2 = xa_be_x64_emit([15, Reg, Lbl_8], _Th2_5),
                                                                    xa_be_x64_emit([11, Reg, 5], _Th3_2);
                                                                    false -> case ((Kind =:= "pair") orelse (Kind =:= "vec") orelse (Kind =:= "map")) of
                                                                        true -> Qv = xa_be_x64_norm_qval(Payload),
                                                                        Pair_5 = xa_cmod_add_quote(Qv, al_nth(2, St)),
                                                                        Lbl_9 = xa_obj_sym("xq_", al_car(Pair_5), al_cdr(Pair_5)),
                                                                        St1_9 = [al_nth(0, St), al_nth(1, St), al_cdr(Pair_5)],
                                                                        xa_be_x64_emit([16, Reg, Lbl_9], St1_9);
                                                                        false -> xa_be_x64_emit([4, Reg, 7], St)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                end;
                                false -> xa_be_x64_emit([4, Reg, 7], St)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Look up an AIR vreg's pre-resolved concrete x86-64 operand in O(1), falling back to exact error diagnostics on miss.
xa_be_x64_vreg_loc(Vname, LocMap, Vmap, Fr) ->
    Xloc = maps:get(Vname, al_at(Fr, 25), nil),
    case (not (Xloc =:= nil orelse Xloc =:= [])) of
        true -> Xloc;
        false ->
            Vid = maps:get(Vname, Vmap, nil),
            case (Vid =:= nil orelse Vid =:= []) of
                true -> error(("Unknown AIR vreg: " ++ Vname));
                false ->
                    Loc = maps:get(Vid, LocMap, nil),
                    case (Loc =:= nil orelse Loc =:= []) of
                        true -> error(("Unallocated AIR vreg: " ++ Vname));
                        false -> case is_list(Loc) of
                            true -> Gid = xa_be_x64_gpr_id(Loc),
                            case (Gid >= 0) of
                                true -> [gpr | Gid];
                                false ->
                                    Xid = xa_be_x64_xmm_id(Loc),
                                    case (Xid >= 0) of
                                        true -> [xmm | Xid];
                                        false -> error(("Unknown x64 register: " ++ Loc))
                                    end
                            end;
                            false -> Rep = maps:get(Vid, xa_be_x64_fr_vrep_m(Fr), nil),
                            SimdP = ((not (Rep =:= nil orelse Rep =:= [])) andalso (Rep =:= "simd")),
                            xa_be_x64_resolve_loc_typed(Loc, SimdP, Fr)
                        end
                    end
            end
    end.

%% Load either a vreg or a constant AIR operand into a target GPR.
xa_be_x64_load_op_gpr(Op, Reg, LocMap, Vmap, Fr, BoxIntP, DataMap, St) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_x64_load_gpr(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr), Reg, St);
        false -> xa_be_x64_load_const_reg(Op, Reg, BoxIntP, DataMap, St)
    end.

%% Load a vreg or constant AIR operand into an XMM register (routing immediates via r11 + movq).
xa_be_x64_load_op_xmm(Op, Xreg, LocMap, Vmap, Fr, DataMap, St) ->
    Tag = xa_air_v_op_tag(Op),
    case (Tag =:= var) of
        true -> xa_be_x64_load_xmm(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr), Xreg, Fr, St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_load_const_reg(Op, 11, nil, DataMap, _Th1),
            xa_be_x64_emit([79, Xreg, 11], _Th2)
    end.

%% Extract a sign-extended imm32 value for direct mov qword [mem], imm32 stores, or nil if unencodable.
xa_be_x64_const_i32_if_ok(Op, BoxIntP, DataMap) ->
    Tag = xa_air_v_op_tag(Op),
    A1 = xa_air_v_op_arg1(Op),
    case (Tag =:= 'imm-nil') of
        true -> 7;
        false -> case (Tag =:= 'imm-i') of
            true -> case al_truthy(BoxIntP) of
                true -> case al_truthy(xa_be_x64_fixnum_fits(A1)) of
                    true ->
                        V = (A1 * 8),
                        case al_truthy(xa_be_x64_i32_fits(V)) of
                            true -> V;
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> case al_truthy(xa_be_x64_i32_fits(A1)) of
                    true -> A1;
                    false -> nil
                end
            end;
            false -> case (Tag =:= 'imm-data') of
                true -> Entry = case (DataMap =:= nil orelse DataMap =:= []) of
                    true -> nil;
                    false -> maps:get(A1, DataMap, nil)
                end,
                case ((not (Entry =:= nil orelse Entry =:= [])) andalso (al_nth(0, Entry) =:= "raw") andalso is_number(al_nth(1, Entry)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(1, Entry)))) of
                    true -> al_nth(1, Entry);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Materialize a constant AIR operand directly into a GPR or memory slot (using mov-mi64 when imm32 fits).
xa_be_x64_store_const_xloc(DstXloc, Op, BoxIntP, DataMap, St) ->
    case (al_car(DstXloc) =:= gpr) of
        true -> xa_be_x64_load_const_reg(Op, al_cdr(DstXloc), BoxIntP, DataMap, St);
        false ->
            Imm32 = case (al_car(DstXloc) =:= mem) of
                true -> xa_be_x64_const_i32_if_ok(Op, BoxIntP, DataMap);
                false -> nil
            end,
            case (not (Imm32 =:= nil orelse Imm32 =:= [])) of
                true -> xa_be_x64_emit([142, 5, al_cdr(DstXloc), Imm32], St);
                false ->
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_const_reg(Op, 11, BoxIntP, DataMap, _Th1),
                    xa_be_x64_store_gpr(DstXloc, 11, _Th2)
            end
    end.

%% Move any AIR operand (vreg or constant) into any resolved destination (GPR, XMM, or memory).
xa_be_x64_move_op_to_xloc(DstXloc, Op, LocMap, Vmap, Fr, BoxIntP, DataMap, St) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> Sloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr),
        xa_be_x64_mov_xloc(DstXloc, Sloc, Fr, St);
        false -> case (al_car(DstXloc) =:= xmm) of
            true -> xa_be_x64_load_op_xmm(Op, al_cdr(DstXloc), LocMap, Vmap, Fr, DataMap, St);
            false -> xa_be_x64_store_const_xloc(DstXloc, Op, BoxIntP, DataMap, St)
        end
    end.

xa_be_x64_mir_use_kind(Opstr) ->
    N = al_len(Opstr),
    case ((N < 4) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> 0;
        false ->
            case al_at(Opstr, 2) of
                115 -> case ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.srem")) of
                    true -> 1;
                    false -> case ((Opstr =:= "l.shl") orelse (Opstr =:= "l.shr") orelse (Opstr =:= "l.sar")) of
                        true -> 2;
                        false -> case (Opstr =:= "l.sys") of
                            true -> 5;
                            false -> 0
                        end
                    end
                end;
                117 -> case ((Opstr =:= "l.udiv") orelse (Opstr =:= "l.urem") orelse (Opstr =:= "l.umulh")) of
                    true -> 1;
                    false -> 0
                end;
                109 -> case (Opstr =:= "l.mulh") of
                    true -> 1;
                    false -> case (Opstr =:= "l.memcpy") of
                        true -> 4;
                        false -> 0
                    end
                end;
                99 -> case (Opstr =:= "l.cas") of
                    true -> 3;
                    false -> 0
                end;
                _ -> 0
            end
    end.

%% Pack per-instruction register-constraint configuration (op name, arg/ret regs, CAS index)
%% for MIR use-list construction.
xa_be_x64_mir_mk_use_cfg(Opstr, RawArgs, Target, FixedCallP, RetP) ->
    Ukind = case al_truthy(FixedCallP) of
        true -> 0;
        false -> xa_be_x64_mir_use_kind(Opstr)
    end,
    ArgRegs = case al_truthy(FixedCallP) of
        true ->
            case al_truthy(RetP) of
                true -> xa_air_ra_tgt_rets(Target);
                false -> xa_air_ra_tgt_args(Target)
            end;
        false -> nil
    end,
    NTargs = case (ArgRegs =:= nil orelse ArgRegs =:= []) of
        true -> 0;
        false -> xa_list_len(ArgRegs)
    end,
    Tfp = case al_truthy(FixedCallP) of
        true -> xa_air_ra_tgt_fp(Target);
        false -> nil
    end,
    CasOldIdx = case ((Ukind =:= 3) andalso (is_list(RawArgs) andalso RawArgs =/= []) andalso (xa_air_v_op_tag(al_car(RawArgs)) =:= 'imm-type')) of
        true -> 3;
        false -> 2
    end,
    [Ukind, ArgRegs, Tfp, FixedCallP, CasOldIdx, NTargs].

%% Fast path when an instruction has NO fixed-register operand constraints (90%+ of MIR instructions)
xa_be_x64_mir_add_uses_nofixed(RawArgs, Vmap, VrepM, Acc) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(RawArgs),
            case (not (xa_air_v_op_tag(A) =:= var)) of
                true -> xa_be_x64_mir_add_uses_nofixed(al_cdr(RawArgs), Vmap, VrepM, Acc);
                false ->
                    Vid = maps:get(xa_air_v_op_arg1(A), Vmap, nil),
                    case (Vid =:= nil orelse Vid =:= []) of
                        true -> xa_be_x64_mir_add_uses_nofixed(al_cdr(RawArgs), Vmap, VrepM, Acc);
                        false ->
                            Rep0 = maps:get(Vid, VrepM, nil),
                            Con = case ((not (Rep0 =:= nil orelse Rep0 =:= [])) andalso ((Rep0 =:= "f64") orelse (Rep0 =:= "f32") orelse (Rep0 =:= "simd"))) of
                                true -> fp;
                                false -> any
                            end,
                            xa_be_x64_mir_add_uses_nofixed(al_cdr(RawArgs), Vmap, VrepM, [xa_air_ra_mk_use(Vid, Con) | Acc])
                    end
            end
    end.

%% Translate AIR operand uses into MIR RA use constraints (SysV call/ret regs, rax for div/mulh/cas,
%% rcx for shifts, rdi/rsi/rdx for memcpy, Linux syscall regs), relaxing duplicate fixed uses of one vreg.
xa_be_x64_mir_add_uses_raw(RawArgs, RawIdx, Vmap, VrepM, Ucfg, Gidx, Fidx, FixedSeen, Acc) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(RawArgs),
            case (not (xa_air_v_op_tag(A) =:= var)) of
                true -> xa_be_x64_mir_add_uses_raw(al_cdr(RawArgs), al_wrap((RawIdx + 1)), Vmap, VrepM, Ucfg, Gidx, Fidx, FixedSeen, Acc);
                false ->
                    Vid = maps:get(xa_air_v_op_arg1(A), Vmap, nil),
                    case (Vid =:= nil orelse Vid =:= []) of
                        true -> xa_be_x64_mir_add_uses_raw(al_cdr(RawArgs), al_wrap((RawIdx + 1)), Vmap, VrepM, Ucfg, Gidx, Fidx, FixedSeen, Acc);
                        false ->
                            Rep0 = maps:get(Vid, VrepM, nil),
                            FpOrSimd = ((not (Rep0 =:= nil orelse Rep0 =:= [])) andalso ((Rep0 =:= "f64") orelse (Rep0 =:= "f32") orelse (Rep0 =:= "simd"))),
                            Ukind = al_nth(0, Ucfg),
                            Targs = al_nth(1, Ucfg),
                            Tfp = al_nth(2, Ucfg),
                            FixedCallP = al_nth(3, Ucfg),
                            CasOldIdx = al_nth(4, Ucfg),
                            NTargs = al_nth(5, Ucfg),
                            ConRaw = case al_truthy(FixedCallP) of
                                true -> case al_truthy(FpOrSimd) of
                                    true -> case (Fidx < 8) of
                                        true -> [fixed, al_nth(Fidx, Tfp)];
                                        false -> fp
                                    end;
                                    false -> case (Gidx < NTargs) of
                                        true -> [fixed, al_nth(Gidx, Targs)];
                                        false -> any
                                    end
                                end;
                                false -> case ((Ukind =:= 1) andalso (RawIdx =:= 0)) of
                                    true -> [fixed, "rax"];
                                    false -> case ((Ukind =:= 2) andalso (RawIdx =:= 1)) of
                                        true -> [fixed, "rcx"];
                                        false -> case ((Ukind =:= 3) andalso (RawIdx =:= CasOldIdx)) of
                                            true -> [fixed, "rax"];
                                            false -> case ((Ukind =:= 4) andalso (RawIdx =:= 0)) of
                                                true -> [fixed, "rdi"];
                                                false -> case ((Ukind =:= 4) andalso (RawIdx =:= 1)) of
                                                    true -> [fixed, "rsi"];
                                                    false -> case ((Ukind =:= 4) andalso (RawIdx =:= 2)) of
                                                        true -> [fixed, "rdx"];
                                                        false -> case ((Ukind =:= 5) andalso (RawIdx < 7)) of
                                                            true -> [fixed, al_nth(RawIdx, ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"])];
                                                            false -> case al_truthy(FpOrSimd) of
                                                                true -> fp;
                                                                false -> any
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end,
                            IsFixed = ((is_list(ConRaw) andalso ConRaw =/= []) andalso (al_car(ConRaw) =:= fixed)),
                            DupFixed = case al_truthy(IsFixed) of true -> ((not (FixedSeen =:= nil orelse FixedSeen =:= [])) andalso maps:is_key(Vid, FixedSeen)); false -> nil end,
                            Con = case al_truthy(DupFixed) of
                                true ->
                                    case al_truthy(FpOrSimd) of
                                        true -> fp;
                                        false -> any
                                    end;
                                false -> ConRaw
                            end,
                            Fseen1 = case (al_truthy(IsFixed) andalso (not al_truthy(DupFixed))) of
                                true ->
                                    al_put(case (FixedSeen =:= nil orelse FixedSeen =:= []) of
    true -> #{};
    false -> FixedSeen
end, Vid, true);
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
                            xa_be_x64_mir_add_uses_raw(al_cdr(RawArgs), al_wrap((RawIdx + 1)), Vmap, VrepM, Ucfg, Gidx1, Fidx1, Fseen1, [xa_air_ra_mk_use(Vid, Con) | Acc])
                    end
            end
    end.

%% Identify x86-64 two-address ALU/FP ops whose destination prefers tying to operand 0 in RA.
xa_be_x64_mir_2addr_p(Opstr) ->
    case ((al_len(Opstr) < 4) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            case al_at(Opstr, 2) of
                97 -> ((Opstr =:= "l.add") orelse (Opstr =:= "l.and") orelse (Opstr =:= "l.add.ovf"));
                115 -> ((Opstr =:= "l.sub") orelse (Opstr =:= "l.shl") orelse (Opstr =:= "l.shr") orelse (Opstr =:= "l.sar") orelse (Opstr =:= "l.sub.ovf"));
                111 -> (Opstr =:= "l.or");
                120 -> (Opstr =:= "l.xor");
                102 -> ((Opstr =:= "l.fadd") orelse (Opstr =:= "l.fsub") orelse (Opstr =:= "l.fmul") orelse (Opstr =:= "l.fdiv"));
                _ -> nil
            end
    end.

%% Attach x86-64 RA definition constraints (fixed rax/rdx for div/rem/mulh/cas/cycles/sys,
%% tied-0 for 2-address ops, ABI return registers for calls) to an instruction's defs.
xa_be_x64_mir_def_fixed0(Opstr) ->
    case ((al_len(Opstr) < 4) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            case al_at(Opstr, 2) of
                115 -> case (Opstr =:= "l.sdiv") of
                    true -> "rax";
                    false -> case (Opstr =:= "l.srem") of
                        true -> "rdx";
                        false -> case (Opstr =:= "l.sys") of
                            true -> "rax";
                            false -> nil
                        end
                    end
                end;
                117 -> case (Opstr =:= "l.udiv") of
                    true -> "rax";
                    false -> case ((Opstr =:= "l.urem") orelse (Opstr =:= "l.umulh")) of
                        true -> "rdx";
                        false -> nil
                    end
                end;
                99 -> case ((Opstr =:= "l.cas") orelse (Opstr =:= "l.cycles")) of
                    true -> "rax";
                    false -> nil
                end;
                109 -> case (Opstr =:= "l.mulh") of
                    true -> "rdx";
                    false -> nil
                end;
                _ -> nil
            end
    end.

xa_be_x64_mir_build_defs_loop(Dvids, Idx, VrepM, Fixed0, Trets, NTrets, Tfp, CallOrRet, Tied0Ok, Gidx, Fidx, Acc) ->
    case (Dvids =:= nil orelse Dvids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Dvids),
            Rep0 = maps:get(Vid, VrepM, nil),
            FpOrSimd = ((not (Rep0 =:= nil orelse Rep0 =:= [])) andalso ((Rep0 =:= "f64") orelse (Rep0 =:= "f32") orelse (Rep0 =:= "simd"))),
            Con = case ((Idx =:= 0) andalso (not (Fixed0 =:= nil orelse Fixed0 =:= []))) of
                true -> [fixed, Fixed0];
                false -> case ((Idx =:= 0) andalso al_truthy(Tied0Ok)) of
                    true -> [tied, 0];
                    false -> case al_truthy(CallOrRet) of
                        true -> case al_truthy(FpOrSimd) of
                            true -> case (Fidx < 8) of
                                true -> [fixed, al_nth(Fidx, Tfp)];
                                false -> fp
                            end;
                            false -> case (Gidx < NTrets) of
                                true -> [fixed, al_nth(Gidx, Trets)];
                                false -> any
                            end
                        end;
                        false -> case al_truthy(FpOrSimd) of
                            true -> fp;
                            false -> any
                        end
                    end
                end
            end,
            Gidx1 = case (al_truthy(CallOrRet) andalso (not al_truthy(FpOrSimd))) of
                true -> al_wrap((Gidx + 1));
                false -> Gidx
            end,
            Fidx1 = case (al_truthy(CallOrRet) andalso al_truthy(FpOrSimd)) of
                true -> al_wrap((Fidx + 1));
                false -> Fidx
            end,
            xa_be_x64_mir_build_defs_loop(al_cdr(Dvids), al_wrap((Idx + 1)), VrepM, Fixed0, Trets, NTrets, Tfp, CallOrRet, Tied0Ok, Gidx1, Fidx1, [xa_air_ra_mk_def(Vid, Con) | Acc])
    end.

xa_be_x64_mir_build_defs(Dvids, Idx, VrepM, Opstr, Target, CallP, RetP, Tied0Ok, Gidx, Fidx, Acc) ->
    CallOrRet = case CallP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> RetP end,
    Fixed0 = case al_truthy(CallOrRet) of
        true -> nil;
        false -> xa_be_x64_mir_def_fixed0(Opstr)
    end,
    Trets = case al_truthy(CallOrRet) of
        true -> xa_air_ra_tgt_rets(Target);
        false -> nil
    end,
    NTrets = case al_truthy(CallOrRet) of
        true -> xa_list_len(Trets);
        false -> 0
    end,
    Tfp = case al_truthy(CallOrRet) of
        true -> xa_air_ra_tgt_fp(Target);
        false -> nil
    end,
    xa_be_x64_mir_build_defs_loop(Dvids, Idx, VrepM, Fixed0, Trets, NTrets, Tfp, CallOrRet, Tied0Ok, Gidx, Fidx, Acc).

%% Lower one AIR instruction to an RA MIR instruction with exact safepoint/call/arena/catch
%% flags, hardware clobber sets, and fixed/tied operand constraints.
xa_be_x64_mir_inst(Ins, Vmap, VrepM, Target, AllCallerClobs) ->
    Op0 = xa_air_inst_op(Ins),
    Opstr = case is_list(Op0) of
        true -> Op0;
        false -> al_str(Op0)
    end,
    C0 = case (al_len(Opstr) > 0) of
        true -> al_at(Opstr, 0);
        false -> 0
    end,
    RawArgs = xa_air_inst_args(Ins),
    DefVids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(Ins), Vmap, nil),
    case (C0 =:= 108) of
        true -> C2 = case (al_len(Opstr) > 2) of
            true -> al_at(Opstr, 2);
            false -> 0
        end,
        AllocP = ((C2 =:= 97) andalso ((Opstr =:= "l.alloc") orelse (Opstr =:= "l.alloc.fill"))),
        WbP = ((C2 =:= 115) andalso (Opstr =:= "l.store.wb")),
        MemsetP = ((C2 =:= 109) andalso (Opstr =:= "l.memset")),
        Flags = case al_truthy(AllocP) of
            true -> 1;
            false -> 0
        end,
        Clobbers = case (al_truthy(AllocP) orelse al_truthy(WbP) orelse al_truthy(MemsetP)) of
            true -> AllCallerClobs;
            false -> case (C2 =:= 115) of
                true -> case (Opstr =:= "l.sys") of
                    true -> ["rax", "rcx", "r11", "rdi", "rsi", "rdx", "r10", "r8", "r9"];
                    false -> case ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.srem")) of
                        true -> ["rax", "rdx"];
                        false -> nil
                    end
                end;
                false -> case (C2 =:= 117) of
                    true -> case ((Opstr =:= "l.udiv") orelse (Opstr =:= "l.urem") orelse (Opstr =:= "l.umulh")) of
                        true -> ["rax", "rdx"];
                        false -> nil
                    end;
                    false -> case (C2 =:= 99) of
                        true -> case (Opstr =:= "l.cas") of
                            true -> ["rax"];
                            false -> case (Opstr =:= "l.cpu.has") of
                                true -> ["rax", "rcx", "rdx"];
                                false -> case (Opstr =:= "l.cycles") of
                                    true -> ["rax", "rdx"];
                                    false -> nil
                                end
                            end
                        end;
                        false -> case (C2 =:= 109) of
                            true -> case (Opstr =:= "l.memcpy") of
                                true -> ["rdi", "rsi", "rdx", "rcx"];
                                false -> case (Opstr =:= "l.mulh") of
                                    true -> ["rax", "rdx"];
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end,
        Ukind = xa_be_x64_mir_use_kind(Opstr),
        Uses = case (Ukind =:= 0) of
            true -> xa_be_x64_mir_add_uses_nofixed(RawArgs, Vmap, VrepM, nil);
            false ->
                CasOldIdx = case ((Ukind =:= 3) andalso (is_list(RawArgs) andalso RawArgs =/= []) andalso (xa_air_v_op_tag(al_car(RawArgs)) =:= 'imm-type')) of
                    true -> 3;
                    false -> 2
                end,
                xa_be_x64_mir_add_uses_raw(RawArgs, 0, Vmap, VrepM, [Ukind, nil, nil, nil, CasOldIdx, 0], 0, 0, nil, nil)
        end,
        Tied0Ok = case al_truthy(xa_be_x64_mir_2addr_p(Opstr)) of true -> case al_truthy(xa_air_ra_bridge_raw_arg0_var_p(RawArgs)) of true -> ((is_list(Uses) andalso Uses =/= []) andalso (is_list(DefVids) andalso DefVids =/= [])); false -> nil end; false -> nil end,
        Defs = case ((C2 =:= 99) andalso (Opstr =:= "l.clo.self")) of
            true -> nil;
            false -> case (DefVids =:= nil orelse DefVids =:= []) of
                true -> nil;
                false -> Fixed0 = xa_be_x64_mir_def_fixed0(Opstr),
                xa_be_x64_mir_build_defs_loop(DefVids, 0, VrepM, Fixed0, nil, 0, nil, nil, Tied0Ok, 0, 0, nil)
            end
        end,
        xa_air_ra_mk_minst(Opstr, Uses, Defs, Clobbers, Flags);
        false -> case (C0 =:= 118) of
            true -> Uses_1 = xa_be_x64_mir_add_uses_nofixed(RawArgs, Vmap, VrepM, nil),
            Defs_1 = case (DefVids =:= nil orelse DefVids =:= []) of
                true -> nil;
                false -> xa_be_x64_mir_build_defs_loop(DefVids, 0, VrepM, nil, nil, 0, nil, nil, nil, 0, 0, nil)
            end,
            xa_air_ra_mk_minst(Opstr, Uses_1, Defs_1, nil, 0);
            false -> Attrs = xa_air_inst_attrs(Ins),
            CallP = case (C0 =:= 99) of
                true -> ((Opstr =:= "call") orelse (Opstr =:= "call.u") orelse (Opstr =:= "call.clo") orelse (Opstr =:= "call.rt"));
                false -> (Opstr =:= "h.mv.call")
            end,
            CloCallP = ((Opstr =:= "call.clo") orelse (Opstr =:= "h.mv.call")),
            RtCallP = ((C0 =:= 99) andalso (Opstr =:= "call.rt")),
            RtCallee = case (al_truthy(RtCallP) andalso (is_list(RawArgs) andalso RawArgs =/= [])) of
                true -> xa_air_v_callee_name(RawArgs);
                false -> nil
            end,
            RtGcP = case (RtCallee =:= nil orelse RtCallee =:= []) of
                true -> true;
                false -> (not al_truthy(xa_be_x64_rt_nogc_p(RtCallee)))
            end,
            NogcCallP = case al_truthy(RtCallP) of true -> case ((not al_truthy(RtGcP)) orelse ((is_list(Attrs) andalso Attrs =/= []) andalso al_truthy(begin
    NgAttr = xa_air_v_get_attr(Attrs, "nogc"),
    ((not (NgAttr =:= nil orelse NgAttr =:= [])) andalso (not al_null(al_cdr(NgAttr))) andalso ((al_cdr(xa_air_v_attr_eff_mask(Attrs, 0, nil)) band 28) =:= 0))
end))) of true -> ((Attrs =:= nil orelse Attrs =:= []) orelse al_null(xa_air_v_has_attr_p(Attrs, "safepoint"))); false -> nil end; false -> nil end,
            ArenaEnterP = ((C0 =:= 104) andalso (Opstr =:= "h.arena.enter")),
            ArenaExitP = ((C0 =:= 104) andalso (Opstr =:= "h.arena.exit")),
            CatchEnterP = ((C0 =:= 104) andalso (Opstr =:= "h.catch.enter")),
            CatchExitP = ((C0 =:= 104) andalso (Opstr =:= "h.catch.exit")),
            CloNewSpP = ((C0 =:= 104) andalso (Opstr =:= "h.clo.new") andalso (xa_list_len(RawArgs) > 1)),
            SafepointP = case case al_truthy(CallP) of true -> (not al_truthy(NogcCallP)); false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case ArenaExitP of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case CatchEnterP of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case CloNewSpP of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case (C0 =:= 104) of true -> xa_air_ra_bridge_is_h_gc_op_p(Opstr); false -> nil end end end end end,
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
            Flags_1 = case al_truthy(CatchExitP) of
                true -> (F6 bor 128);
                false -> F6
            end,
            Clobbers_1 = case (al_truthy(CallP) orelse al_truthy(ArenaExitP) orelse al_truthy(SafepointP) orelse al_truthy(ArenaEnterP)) of
                true -> AllCallerClobs;
                false -> nil
            end,
            VarRtP = case al_truthy(RtCallP) of true -> case (not (RtCallee =:= nil orelse RtCallee =:= [])) of true -> xa_be_x64_rt_variadic_p(RtCallee); false -> nil end; false -> nil end,
            FixedCallP = case al_truthy(CallP) of true -> ((not al_truthy(CloCallP)) andalso (not al_truthy(VarRtP))); false -> nil end,
            Uses_2 = case al_truthy(FixedCallP) of
                true ->
                    Ucfg = xa_be_x64_mir_mk_use_cfg(Opstr, RawArgs, Target, true, nil),
                    xa_be_x64_mir_add_uses_raw(RawArgs, 0, Vmap, VrepM, Ucfg, 0, 0, nil, nil);
                false -> xa_be_x64_mir_add_uses_nofixed(RawArgs, Vmap, VrepM, nil)
            end,
            Defs_2 = case (DefVids =:= nil orelse DefVids =:= []) of
                true -> nil;
                false -> xa_be_x64_mir_build_defs(DefVids, 0, VrepM, Opstr, Target, CallP, nil, nil, 0, 0, nil)
            end,
            xa_air_ra_mk_minst(Opstr, Uses_2, Defs_2, Clobbers_1, Flags_1)
        end
    end.

%% Collect vreg ids defined by l.clo.self in a block so they are captured from r10 at function entry.
xa_be_x64_collect_clo_self_insts(Insts, I, N, Vmap, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case ((Op =:= 'l.clo.self') orelse (Op =:= "l.clo.self")) of
                true ->
                    Dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(Ins), Vmap, nil),
                    xa_be_x64_collect_clo_self_insts(Insts, al_wrap((I + 1)), N, Vmap, xa_rev_prepend(Dvids, Acc));
                false -> xa_be_x64_collect_clo_self_insts(Insts, al_wrap((I + 1)), N, Vmap, Acc)
            end
    end.

%% Scan all blocks for l.clo.self destinations so entry block parameters keep closure-self live.
xa_be_x64_collect_clo_self_blks(Blocks, I, N, Vmap, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Insts = xa_air_blk_insts(Blk),
            Acc1 = xa_be_x64_collect_clo_self_insts(Insts, 0, xa_air_v_ninsts(Insts), Vmap, Acc),
            xa_be_x64_collect_clo_self_blks(Blocks, al_wrap((I + 1)), N, Vmap, Acc1)
    end.

%% Convert a block's AIR instructions into a list of RA MIR instructions.
xa_be_x64_mir_insts_loop(Insts, I, N, Vmap, VrepM, Target, AllCallerClobs, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_be_x64_mir_insts_loop(Insts, al_wrap((I + 1)), N, Vmap, VrepM, Target, AllCallerClobs, [xa_be_x64_mir_inst(xa_air_v_inst_at(Insts, I), Vmap, VrepM, Target, AllCallerClobs) | Acc])
    end.

xa_be_x64_mir_insts_rev(Insts, I, N, Vmap, VrepM, Target, AllCallerClobs, Acc, Fmask) ->
    case (I >= N) of
        true -> [Acc | Fmask];
        false ->
            Mi = xa_be_x64_mir_inst(xa_air_v_inst_at(Insts, I), Vmap, VrepM, Target, AllCallerClobs),
            xa_be_x64_mir_insts_rev(Insts, al_wrap((I + 1)), N, Vmap, VrepM, Target, AllCallerClobs, [Mi | Acc], (Fmask bor xa_air_ra_minst_flags(Mi)))
    end.

%% Lower every AIR block and terminator into RA MIR blocks, marking frame-retaining
%% tailcalls (tailcall.clo, variadic tailcall.rt) as safepoint calls and wiring abnormal catch edges.
xa_be_x64_mir_blocks_loop(Blocks, I, N, Bmap, Bpvids, Vmap, VrepM, AbnEdgesM, Target, AllCallerClobs, CloSelfVids, BlkAcc, SpP, CatchP) ->
    case (I >= N) of
        true -> [xa_air_list_to_vec(lists:reverse(BlkAcc)), SpP, CatchP];
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Bname = xa_air_blk_name(Blk),
            Battrs = xa_air_blk_attrs(Blk),
            ColdP = case (is_list(Battrs) andalso Battrs =/= []) of true -> xa_air_v_has_attr_p(Battrs, "cold"); false -> nil end,
            HandlerP = case (is_list(Battrs) andalso Battrs =/= []) of true -> xa_air_v_has_attr_p(Battrs, "handler"); false -> nil end,
            Params0 = al_at(Bpvids, I),
            Params = case ((I =:= 0) andalso (is_list(CloSelfVids) andalso CloSelfVids =/= [])) of
                true -> xa_append_fast(Params0, CloSelfVids);
                false -> Params0
            end,
            Insts = xa_air_blk_insts(Blk),
            Ni = xa_air_v_ninsts(Insts),
            MiRes = xa_be_x64_mir_insts_rev(Insts, 0, Ni, Vmap, VrepM, Target, AllCallerClobs, nil, 0),
            MinstsRev = al_car(MiRes),
            BodyFmask = al_cdr(MiRes),
            Tm = xa_air_blk_term(Blk),
            TmOp0 = xa_air_term_op(Tm),
            TmOp = case is_list(TmOp0) of
                true -> TmOp0;
                false -> al_str(TmOp0)
            end,
            TmArgs = xa_air_term_args(Tm),
            TcallP = xa_air_v_tailcall_op_p(TmOp),
            CloTcallP = (TmOp =:= "tailcall.clo"),
            RetP = (TmOp =:= "ret"),
            CretP = (TmOp =:= "h.catch-ret"),
            UserTrapP = ((TmOp =:= "trap") andalso (is_list(TmArgs) andalso TmArgs =/= []) andalso (al_str(xa_air_v_op_arg1(al_car(TmArgs))) =:= "user")),
            VarTrtP = case (TmOp =:= "tailcall.rt") of true -> case (is_list(TmArgs) andalso TmArgs =/= []) of true -> xa_be_x64_rt_variadic_p(xa_air_v_callee_name(TmArgs)); false -> nil end; false -> nil end,
            TmFixedCallP = case (al_truthy(RetP) orelse al_truthy(TcallP)) of true -> ((not al_truthy(CloTcallP)) andalso (not al_truthy(VarTrtP))); false -> nil end,
            TmUses = case al_truthy(TmFixedCallP) of
                true ->
                    TmUcfg = xa_be_x64_mir_mk_use_cfg(TmOp, TmArgs, Target, true, RetP),
                    xa_be_x64_mir_add_uses_raw(TmArgs, 0, Vmap, VrepM, TmUcfg, 0, 0, nil, nil);
                false -> xa_be_x64_mir_add_uses_nofixed(TmArgs, Vmap, VrepM, nil)
            end,
            RetainingCallP = case CloTcallP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> VarTrtP end,
            TmFlags = (case al_truthy(RetainingCallP) of
    true -> 2;
    false -> 0
end bor case (al_truthy(RetainingCallP) orelse al_truthy(CretP) orelse al_truthy(UserTrapP)) of
    true -> 1;
    false -> 0
end),
            TmMinst = xa_air_ra_mk_minst(TmOp, TmUses, nil, nil, TmFlags),
            Minsts = lists:reverse([TmMinst | MinstsRev]),
            AllFmask = (BodyFmask bor TmFlags),
            HcaseRefs = xa_air_ra_bridge_hcase_refs_insts(Insts, 0, Ni, Bmap, Bpvids, Vmap, nil, nil),
            Trefs = xa_air_ra_bridge_blk_refs_loop(TmArgs, Bmap, Bpvids, Vmap, nil, nil),
            AbnSuccs = maps:get(I, AbnEdgesM, nil),
            Succs = xa_air_ra_iset_from_list(xa_append_fast(AbnSuccs, xa_append_fast(al_car(HcaseRefs), al_car(Trefs)))),
            Ecs = xa_append_fast(al_cdr(HcaseRefs), al_cdr(Trefs)),
            BlkCatch = case HandlerP of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case (not ((AllFmask band 192) =:= 0)) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> CretP end end,
            BlkSp = case BlkCatch of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> (not ((AllFmask band 1) =:= 0)) end,
            Mblk = xa_air_ra_mk_mblk_h(I, Bname, ColdP, HandlerP, Params, Minsts, Succs, Ecs),
            xa_be_x64_mir_blocks_loop(Blocks, al_wrap((I + 1)), N, Bmap, Bpvids, Vmap, VrepM, AbnEdgesM, Target, AllCallerClobs, CloSelfVids, [Mblk | BlkAcc], case SpP of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> BlkSp end, case CatchP of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> BlkCatch end)
    end.

%% Build the x86-64 MIR function, vreg/block maps, representation map, and closure-self
%% vreg list needed to drive register allocation.
xa_be_x64_build_mir(AirFn, Target) ->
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
    CloSelfVids = xa_be_x64_collect_clo_self_blks(Blocks, 0, Nblks, Vmap, nil),
    AllCallerClobs = xa_air_ra_tgt_all_caller(Target),
    AbnEdgesM = case ((Nblks =:= 0) orelse (not al_truthy(xa_air_ra_blocks_have_handler_p(Blocks, 0, Nblks)))) of
        true -> #{};
        false -> xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, [nil]), al_put(#{}, 0, true), Blocks, Bmap, al_put(#{}, 0, nil), #{})
    end,
    Bres = xa_be_x64_mir_blocks_loop(Blocks, 0, Nblks, Bmap, Bpvids, Vmap, VrepM, AbnEdgesM, Target, AllCallerClobs, CloSelfVids, nil, nil, nil),
    [xa_air_ra_mk_mfn(xa_air_fn_name(AirFn), Vregs, al_nth(0, Bres), al_nth(1, Bres), al_nth(2, Bres), xa_air_fn_attrs(AirFn)), Vmap, VrepM, Bmap, CloSelfVids].

%% Emit prologue + entry parameter setup
%% Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
xa_be_x64_push_nil_slots(Cnt, St) ->
    case (Cnt =< 0) of
        true -> St;
        false -> xa_be_x64_push_nil_slots(al_wrap((Cnt - 1)), xa_be_x64_emit([20, 7], St))
    end.

%% Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
xa_be_x64_push_roots(Regs, St) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> St;
        false -> xa_be_x64_push_roots(al_cdr(Regs), xa_be_x64_emit([18, xa_be_x64_gpr_id(al_car(Regs))], St))
    end.

%% Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
xa_be_x64_save_raw_roots(Pairs, St) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> St;
        false ->
            P = al_car(Pairs),
            Rid = xa_be_x64_gpr_id(al_car(P)),
            Off = al_cdr(P),
            xa_be_x64_save_raw_roots(al_cdr(Pairs), xa_be_x64_emit([3, 5, Off, Rid], St))
    end.

%% Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
xa_be_x64_restore_roots_counted(Regs, Idx, St) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> St;
        false ->
            Rid = xa_be_x64_gpr_id(al_car(Regs)),
            Off = xa_be_x64_gc_slot_off(Idx),
            xa_be_x64_restore_roots_counted(al_cdr(Regs), al_wrap((Idx + 1)), xa_be_x64_emit([2, Rid, 5, Off], St))
    end.

%% Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
xa_be_x64_restore_roots_raw(Pairs, St) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> St;
        false ->
            P = al_car(Pairs),
            Rid = xa_be_x64_gpr_id(al_car(P)),
            Off = al_cdr(P),
            xa_be_x64_restore_roots_raw(al_cdr(Pairs), xa_be_x64_emit([2, Rid, 5, Off], St))
    end.

%% When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
xa_be_x64_emit_prof_entry(Fr, St) ->
    Fid = xa_be_x64_fr_prof_fid(Fr),
    case (Fid =:= nil orelse Fid =:= []) of
        true -> St;
        false ->
            Clbl = ("xpc_" ++ al_str(Fid) ++ "_c"),
            Poff = xa_be_x64_fr_prof_off(Fr),
            _Th1 = St,
            _Th2 = xa_be_x64_emit([16, 11, Clbl], _Th1),
            _Th3 = xa_be_x64_emit([11, 11, 1], _Th2),
            _Th4 = xa_be_x64_emit([17, Clbl, 11], _Th3),
            _Th5 = xa_be_x64_emit([18, 2], _Th4),
            _Th6 = xa_be_x64_emit([18, 0], _Th5),
            _Th7 = xa_be_x64_emit([68], _Th6),
            _Th8 = xa_be_x64_emit([34, 2, 32], _Th7),
            _Th9 = xa_be_x64_emit([25, 0, 2], _Th8),
            _Th10 = xa_be_x64_emit([3, 5, Poff, 0], _Th9),
            _Th11 = xa_be_x64_emit([19, 0], _Th10),
            xa_be_x64_emit([19, 2], _Th11)
    end.

%% When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
xa_be_x64_emit_prof_exit(Fr, St) ->
    Fid = xa_be_x64_fr_prof_fid(Fr),
    case (Fid =:= nil orelse Fid =:= []) of
        true -> St;
        false ->
            Tlbl = ("xpc_" ++ al_str(Fid) ++ "_t"),
            Poff = xa_be_x64_fr_prof_off(Fr),
            _Th1 = St,
            _Th2 = xa_be_x64_emit([18, 2], _Th1),
            _Th3 = xa_be_x64_emit([18, 0], _Th2),
            _Th4 = xa_be_x64_emit([68], _Th3),
            _Th5 = xa_be_x64_emit([34, 2, 32], _Th4),
            _Th6 = xa_be_x64_emit([25, 0, 2], _Th5),
            _Th7 = xa_be_x64_emit([2, 11, 5, Poff], _Th6),
            _Th8 = xa_be_x64_emit([24, 0, 11], _Th7),
            _Th9 = xa_be_x64_emit([16, 11, Tlbl], _Th8),
            _Th10 = xa_be_x64_emit([23, 11, 0], _Th9),
            _Th11 = xa_be_x64_emit([17, Tlbl, 11], _Th10),
            _Th12 = xa_be_x64_emit([19, 0], _Th11),
            xa_be_x64_emit([19, 2], _Th12)
    end.

%% Flatten string/symbol/list entry alias specifications into a list of assembly label names.
xa_be_x64_collect_entry_names(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            case is_list(X) of
                true -> xa_be_x64_collect_entry_names(al_cdr(Xs), [X | Acc]);
                false -> case is_atom(X) of
                    true -> xa_be_x64_collect_entry_names(al_cdr(Xs), [symbol_to_string(X) | Acc]);
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> case al_truthy(xa_air_proper_list_p(X)) of
                            true -> xa_be_x64_collect_entry_names(xa_append_fast(X, al_cdr(Xs)), Acc);
                            false -> xa_be_x64_collect_entry_names(al_cdr(Xs), Acc)
                        end;
                        false -> xa_be_x64_collect_entry_names(al_cdr(Xs), Acc)
                    end
                end
            end
    end.

%% Extract additional public entry labels declared via (entry ...) function attributes.
xa_be_x64_fn_entry_aliases(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Attrs),
            case ((is_list(It) andalso It =/= []) andalso (al_str(al_car(It)) =:= "entry") andalso al_pairp(al_cdr(It))) of
                true -> xa_be_x64_fn_entry_aliases(al_cdr(Attrs), xa_be_x64_collect_entry_names(al_cdr(It), Acc));
                false -> xa_be_x64_fn_entry_aliases(al_cdr(Attrs), Acc)
            end
    end.

%% Emit label definitions for all extra function entry aliases at the function's start address.
xa_be_x64_emit_entry_aliases(Aliases, St) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> St;
        false -> xa_be_x64_emit_entry_aliases(al_cdr(Aliases), xa_be_x64_emit([0, al_car(Aliases)], St))
    end.

%% Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
%% negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
xa_be_x64_emit_sb_fuel(St) ->
    _Th1 = St,
    _Th2 = xa_be_x64_emit([70, 11, 328], _Th1),
    _Th3 = xa_be_x64_emit([12, 11, 1], _Th2),
    _Th4 = xa_be_x64_emit([71, 328, 11], _Th3),
    xa_be_x64_emit([5, "l", "rt_sandbox_fuel_err"], _Th4).

%% Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
%% ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
xa_be_x64_emit_sb_fuel_loop(FramelessP, St) ->
    case al_truthy(FramelessP) of
        true -> xa_be_x64_emit_sb_fuel(St);
        false ->
            Lr = xa_be_x64_new_lbl(".Lsbf_", St),
            Lsbf = al_car(Lr),
            _Th1 = al_cdr(Lr),
            _Th2 = xa_be_x64_emit([70, 11, 328], _Th1),
            _Th3 = xa_be_x64_emit([12, 11, 1], _Th2),
            _Th4 = xa_be_x64_emit([71, 328, 11], _Th3),
            _Th5 = xa_be_x64_emit([5, "l", Lsbf], _Th4),
            _Th6 = xa_be_x64_emit_cold([0, Lsbf], _Th5),
            _Th7 = xa_be_x64_emit_cold([9, "rt_sandbox_fuel_err"], _Th6),
            xa_be_x64_emit_cold([75], _Th7)
    end.

%% Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
%% fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
xa_be_x64_emit_prologue_opts(FnLbl, Aliases, NoguardP, Fr, St) ->
    CountedP = xa_be_x64_fr_counted_p(Fr),
    FramelessP = xa_be_x64_fr_frameless_p(Fr),
    NTot = xa_be_x64_fr_n_tot(Fr),
    SavedRoots = xa_be_x64_fr_saved_roots(Fr),
    KRoots = xa_list_len(SavedRoots),
    RawSub = xa_be_x64_fr_raw_sub(Fr),
    SbP = case (not al_truthy(NoguardP)) of true -> xa_cmod_sandbox_p(al_nth(2, St)); false -> nil end,
    _SbFchk = case (al_truthy(SbP) andalso (xa_be_x64_fr_tot_bytes(Fr) > 32768)) of
        true -> error("Sandbox frame size limit exceeded");
        false -> true
    end,
    St0 = xa_be_x64_emit_entry_aliases(Aliases, xa_be_x64_emit([0, FnLbl], St)),
    St1a = case al_truthy(NoguardP) of
        true -> St0;
        false ->
            _Th1 = St0,
            _Th2 = xa_be_x64_emit([70, 11, 504], _Th1),
            _Th3 = xa_be_x64_emit([22, 4, 11], _Th2),
            xa_be_x64_emit([5, "be", "rt_sb_stack_err"], _Th3)
    end,
    St1 = case al_truthy(SbP) of
        true -> xa_be_x64_emit_sb_fuel(St1a);
        false -> St1a
    end,
    case al_truthy(FramelessP) of
        true -> St1;
        false -> case al_truthy(CountedP) of
            true -> St2 = begin
                _Th1_1 = St1,
                _Th2_1 = xa_be_x64_emit([18, 5], _Th1_1),
                _Th3_1 = xa_be_x64_emit([1, 5, 4], _Th2_1),
                xa_be_x64_emit([20, NTot], _Th3_1)
            end,
            St3 = xa_be_x64_push_roots(SavedRoots, St2),
            St4 = xa_be_x64_push_nil_slots(al_wrap((NTot - KRoots)), St3),
            St5 = case (RawSub > 0) of
                true -> xa_be_x64_emit([12, 4, RawSub], St4);
                false -> St4
            end,
            xa_be_x64_emit_prof_entry(Fr, St5);
            false -> St2_1 = begin
                _Th1_2 = St1,
                _Th2_2 = xa_be_x64_emit([18, 5], _Th1_2),
                _Th3_2 = xa_be_x64_emit([1, 5, 4], _Th2_2),
                xa_be_x64_emit([20, 0], _Th3_2)
            end,
            _Th1_3 = case (RawSub > 0) of
                true -> xa_be_x64_emit([12, 4, RawSub], St2_1);
                false -> St2_1
            end,
            _Th2_3 = xa_be_x64_save_raw_roots(xa_be_x64_fr_saved_raw_offs(Fr), _Th1_3),
            xa_be_x64_emit_prof_entry(Fr, _Th2_3)
        end
    end.

%% Emit the standard guarded prologue with no extra entry aliases.
xa_be_x64_emit_prologue(FnLbl, Fr, St) ->
    xa_be_x64_emit_prologue_opts(FnLbl, nil, nil, Fr, St).

%% Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
xa_be_x64_emit_epilogue(Fr, St) ->
    case al_truthy(xa_be_x64_fr_frameless_p(Fr)) of
        true -> St;
        false -> case al_truthy(xa_be_x64_fr_counted_p(Fr)) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(Fr), 0, _Th1),
            _Th3 = xa_be_x64_emit([1, 4, 5], _Th2),
            xa_be_x64_emit([19, 5], _Th3);
            false -> _Th1_1 = St,
            _Th2_1 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(Fr), _Th1_1),
            _Th3_1 = xa_be_x64_emit([1, 4, 5], _Th2_1),
            xa_be_x64_emit([19, 5], _Th3_1)
        end
    end.

%% Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
xa_be_x64_live_vids_map(Ivs, M) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> M;
        false ->
            Iv = al_car(Ivs),
            S = xa_air_ra_iv_start(Iv),
            xa_be_x64_live_vids_map(al_cdr(Ivs), case (S >= 0) of
    true -> al_put(M, xa_air_ra_iv_vid(Iv), true);
    false -> M
end)
    end.

%% Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk) ->
    Nq = case (Rk =:= simd) of
        true -> 2;
        false -> 1
    end,
    (al_wrap((Eidx + Nq)) =< 1024).

%% Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM) and gs:[512..]
%% overflow loads, skipping dead parameters.
xa_be_x64_entry_param_split(Params, Gidx, Fidx, Eidx, LocMap, Vmap, LiveM, Target, RegPairs, Extras) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case (Eidx > 1024) of
                true -> error(("x64 entry extra-args overflow: max 1024 qwords, got " ++ al_str(Eidx)));
                false -> [lists:reverse(RegPairs), lists:reverse(Extras)]
            end;
        false ->
            P = al_car(Params),
            Pname = xa_air_v_param_name(P),
            Pty = xa_air_v_param_type(P),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(Pty)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            SimdP = (Rk =:= simd),
            Vid0 = maps:get(Pname, Vmap, nil),
            Vid = case (Vid0 =:= nil orelse Vid0 =:= []) of
                true -> -1;
                false -> Vid0
            end,
            LiveP = ((Vid >= 0) andalso maps:is_key(Vid, LiveM)),
            LocRaw = case (not al_truthy(LiveP)) of
                true -> nil;
                false -> maps:get(Vid, LocMap, nil)
            end,
            Loc = case ((not (LocRaw =:= nil orelse LocRaw =:= [])) andalso al_truthy(SimdP) andalso al_truthy(xa_air_ra_raw_slot_p(LocRaw))) of
                true -> ['simd-slot', al_nth(1, LocRaw)];
                false -> LocRaw
            end,
            Targs = xa_air_ra_tgt_args(Target),
            Tfp = xa_air_ra_tgt_fp(Target),
            case al_truthy(FpOrSimd) of
                true -> case (Fidx < 8) of
                    true -> xa_be_x64_entry_param_split(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), Eidx, LocMap, Vmap, LiveM, Target, case (Loc =:= nil orelse Loc =:= []) of
    true -> RegPairs;
    false -> [[Loc | al_nth(Fidx, Tfp)] | RegPairs]
end, Extras);
                    false -> NextEidx = al_wrap((Eidx + case al_truthy(SimdP) of
    true -> 2;
    false -> 1
end)),
                    case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk))) of
                        true -> error(("x64 entry extra-args overflow at slot " ++ al_str(Eidx)));
                        false ->
                            xa_be_x64_entry_param_split(al_cdr(Params), Gidx, al_wrap((Fidx + 1)), NextEidx, LocMap, Vmap, LiveM, Target, RegPairs, case (Loc =:= nil orelse Loc =:= []) of
    true -> Extras;
    false -> [[Eidx, Rk, Loc] | Extras]
end)
                    end
                end;
                false -> case (Gidx < 6) of
                    true -> xa_be_x64_entry_param_split(al_cdr(Params), al_wrap((Gidx + 1)), Fidx, Eidx, LocMap, Vmap, LiveM, Target, case (Loc =:= nil orelse Loc =:= []) of
    true -> RegPairs;
    false -> [[Loc | al_nth(Gidx, Targs)] | RegPairs]
end, Extras);
                    false -> case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, gpr))) of
                        true -> error(("x64 entry extra-args overflow at slot " ++ al_str(Eidx)));
                        false ->
                            xa_be_x64_entry_param_split(al_cdr(Params), al_wrap((Gidx + 1)), Fidx, al_wrap((Eidx + 1)), LocMap, Vmap, LiveM, Target, RegPairs, case (Loc =:= nil orelse Loc =:= []) of
    true -> Extras;
    false -> [[Eidx, Rk, Loc] | Extras]
end)
                    end
                end
            end
    end.

%% Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc.
xa_be_x64_load_extra_params(Extras, Fr, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_load_extra_params_loop(Extras, Fr, _Th1),
            xa_be_x64_emit([150, 200, 0], _Th2)
    end.

%% Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
xa_be_x64_load_extra_params_loop(Extras, Fr, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            It = al_car(Extras),
            Eidx = al_nth(0, It),
            Rk = al_nth(1, It),
            _Chk = case al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk)) of
                true -> nil;
                false -> error(("x64 callee extra-args overflow at slot " ++ al_str(Eidx)))
            end,
            Xloc = xa_be_x64_resolve_loc_typed(al_nth(2, It), (Rk =:= simd), Fr),
            Off = al_wrap((512 + al_wrap((8 * Eidx)))),
            St1 = case (Rk =:= simd) of
                true -> case (al_car(Xloc) =:= xmm) of
                    true ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_emit([70, 11, 0], _Th1),
                        xa_be_x64_emit([97, al_cdr(Xloc), 11, Off], _Th2);
                    false ->
                        Tx = xa_be_x64_pick_xmm_temp(nil),
                        Tmp0 = xa_be_x64_fr_tmp0(Fr),
                        _Th1_1 = St,
                        _Th2_1 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th1_1),
                        _Th3 = xa_be_x64_emit([70, 11, 0], _Th2_1),
                        _Th4 = xa_be_x64_emit([97, Tx, 11, Off], _Th3),
                        _Th5 = xa_be_x64_store_xmm(Xloc, Tx, Fr, _Th4),
                        xa_be_x64_emit([97, Tx, 5, Tmp0], _Th5)
                end;
                false -> case (Rk =:= fp) of
                    true -> case (al_car(Xloc) =:= xmm) of
                        true ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_emit([70, 11, Off], _Th1_2),
                            xa_be_x64_emit([79, al_cdr(Xloc), 11], _Th2_2);
                        false ->
                            _Th1_3 = St,
                            _Th2_3 = xa_be_x64_emit([70, 11, Off], _Th1_3),
                            xa_be_x64_store_gpr(Xloc, 11, _Th2_3)
                    end;
                    false -> case (al_car(Xloc) =:= gpr) of
                        true -> xa_be_x64_emit([70, al_cdr(Xloc), Off], St);
                        false -> _Th1_4 = St,
                        _Th2_4 = xa_be_x64_emit([70, 11, Off], _Th1_4),
                        xa_be_x64_store_gpr(Xloc, 11, _Th2_4)
                    end
                end
            end,
            xa_be_x64_load_extra_params_loop(al_cdr(Extras), Fr, St1)
    end.

%% Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
xa_be_x64_clo_self_pairs(Vids, LocMap, LiveM, Acc) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Vids),
            LiveP = maps:is_key(Vid, LiveM),
            Loc = case al_truthy(LiveP) of
                true -> maps:get(Vid, LocMap, nil);
                false -> nil
            end,
            xa_be_x64_clo_self_pairs(al_cdr(Vids), LocMap, LiveM, case (Loc =:= nil orelse Loc =:= []) of
    true -> Acc;
    false -> [[Loc | "r10"] | Acc]
end)
    end.

%% Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
xa_be_x64_emit_entry_params(AirFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St) ->
    Params = xa_air_fn_params(AirFn),
    LiveM = xa_be_x64_fr_live_m(Fr),
    Sp = xa_be_x64_entry_param_split(Params, 0, 0, 0, LocMap, Vmap, LiveM, Target, nil, nil),
    CloPairs = xa_be_x64_clo_self_pairs(CloSelfVids, LocMap, LiveM, nil),
    RegPairs = xa_append_fast(al_nth(0, Sp), CloPairs),
    Extras = al_nth(1, Sp),
    Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(RegPairs, "r11")
    end,
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> error(("Entry parcopy error: " ++ al_nth(1, Movs)));
        false ->
            St1 = xa_be_x64_emit_parcopy_movs(Movs, Fr, St),
            xa_be_x64_load_extra_params(Extras, Fr, St1)
    end.

%% Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
xa_be_x64_mul_lea_sc(Imm) ->
    case (Imm =:= 3) of
        true -> 1;
        false -> case (Imm =:= 5) of
            true -> 2;
            false -> case (Imm =:= 9) of
                true -> 3;
                false -> 0
            end
        end
    end.

xa_be_x64_pow2_shift_loop(N, Sh) ->
    case (N =:= 1) of
        true -> Sh;
        false -> case ((N band 1) =:= 1) of
            true -> -1;
            false -> xa_be_x64_pow2_shift_loop((N bsr 1), al_wrap((Sh + 1)))
        end
    end.

xa_be_x64_pow2_shift(Imm) ->
    case ((Imm >= 2) andalso ((Imm band al_wrap((Imm - 1))) =:= 0)) of
        true -> xa_be_x64_pow2_shift_loop(Imm, 0);
        false -> -1
    end.

xa_be_x64_w64_p(Dty) ->
    ((Dty =:= "i64") orelse (Dty =:= "val") orelse (Dty =:= "ptr")).

%% Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
xa_be_x64_emit_alu_gpr(RrOp, RiOp, DstXloc, OpA0, OpB0, Dty, LocMap, Vmap, Fr, DataMap, St) ->
    CommP = ((RrOp =:= 23) orelse (RrOp =:= 37) orelse (RrOp =:= 26) orelse (RrOp =:= 25) orelse (RrOp =:= 27)),
    SwapAb = case al_truthy(CommP) of true -> ((xa_air_v_op_tag(OpA0) =:= 'imm-i') andalso (not (xa_air_v_op_tag(OpB0) =:= 'imm-i'))); false -> nil end,
    OpA = case al_truthy(SwapAb) of
        true -> OpB0;
        false -> OpA0
    end,
    OpB = case al_truthy(SwapAb) of
        true -> OpA0;
        false -> OpB0
    end,
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    Ag = case al_truthy(AVarP) of
        true -> xa_be_x64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    BImmOk = case (not (RiOp =:= nil orelse RiOp =:= [])) of true -> case (xa_air_v_op_tag(OpB) =:= 'imm-i') of true -> xa_be_x64_i32_fits(xa_air_v_op_arg1(OpB)); false -> nil end; false -> nil end,
    case al_truthy(BImmOk) of
        true -> RD = case (Dg >= 0) of
            true -> Dg;
            false -> 11
        end,
        Imm = xa_air_v_op_arg1(OpB),
        W64P = xa_be_x64_w64_p(Dty),
        MulSc = case ((RiOp =:= 77) andalso (Ag >= 0) andalso (not ((Ag band 7) =:= 4))) of
            true -> xa_be_x64_mul_lea_sc(Imm);
            false -> 0
        end,
        MulSh = case (RiOp =:= 77) of
            true -> xa_be_x64_pow2_shift(Imm);
            false -> -1
        end,
        St1 = case (al_truthy(W64P) andalso (Imm =:= 0) andalso ((RiOp =:= 11) orelse (RiOp =:= 12) orelse (RiOp =:= 32) orelse (RiOp =:= 33))) of
            true -> xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, St);
            false -> case (al_truthy(W64P) andalso (((RiOp =:= 31) andalso (Imm =:= -1)) orelse ((RiOp =:= 77) andalso (Imm =:= 1)))) of
                true -> xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> case ((Imm =:= 0) andalso ((RiOp =:= 77) orelse (RiOp =:= 31))) of
                    true -> xa_be_x64_emit([4, RD, 0], St);
                    false -> case ((RiOp =:= 77) andalso (Imm =:= 2) andalso (Ag >= 0) andalso (not (RD =:= Ag)) andalso (not ((Ag band 7) =:= 4))) of
                        true -> xa_be_x64_emit([148, RD, Ag, Ag, 0, 0], St);
                        false -> case ((RiOp =:= 77) andalso (MulSh > 0) andalso (MulSh < 64)) of
                            true -> _Th1 = St,
                            _Th2 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                            xa_be_x64_emit([34, RD, MulSh], _Th2);
                            false -> case (MulSc > 0) of
                                true -> xa_be_x64_emit([148, RD, Ag, Ag, MulSc, 0], St);
                                false -> case ((RiOp =:= 11) andalso (Ag >= 0) andalso (not (RD =:= Ag))) of
                                    true -> xa_be_x64_emit([14, RD, Ag, Imm], St);
                                    false -> case ((RiOp =:= 12) andalso (Ag >= 0) andalso (not (RD =:= Ag)) andalso al_truthy(xa_be_x64_i32_fits((0 - Imm)))) of
                                        true -> xa_be_x64_emit([14, RD, Ag, (0 - Imm)], St);
                                        false -> _Th1_1 = St,
                                        _Th2_1 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                                        xa_be_x64_emit(case (RiOp =:= 77) of
    true -> [77, RD, RD, Imm];
    false -> [RiOp, RD, Imm]
end, _Th2_1)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end,
        _Th1_2 = St1,
        _Th2_2 = xa_be_x64_wrap_reg_width(RD, Dty, true, _Th1_2),
        xa_be_x64_store_gpr(DstXloc, RD, _Th2_2);
        false -> case (Dg >= 0) of
            true -> AddSwap = ((Bg band 7) =:= 4),
            AddBase = case al_truthy(AddSwap) of
                true -> Bg;
                false -> Ag
            end,
            AddIdx = case al_truthy(AddSwap) of
                true -> Ag;
                false -> Bg
            end,
            CanLea3 = ((RrOp =:= 23) andalso (Ag >= 0) andalso (Bg >= 0) andalso (not (Dg =:= Ag)) andalso (not ((AddIdx band 7) =:= 4))),
            case al_truthy(CanLea3) of
                true -> _Th1_3 = St,
                _Th2_3 = xa_be_x64_emit([148, Dg, AddBase, AddIdx, 0, 0], _Th1_3),
                xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_3);
                false -> case (al_truthy(CommP) andalso (Bg =:= Dg) andalso (not (Ag =:= Dg))) of
                    true -> St1_1 = case (Ag >= 0) of
                        true -> St;
                        false -> xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, St)
                    end,
                    _Th1_4 = St1_1,
                    _Th2_4 = xa_be_x64_emit([RrOp, Dg, case (Ag >= 0) of
    true -> Ag;
    false -> 11
end], _Th1_4),
                    xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_4);
                    false -> case ((Bg =:= Dg) andalso (not (AXloc =:= BXloc))) of
                        true -> _Th1_5 = St,
                        _Th2_5 = xa_be_x64_emit([1, 11, Bg], _Th1_5),
                        _Th3 = xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, _Th2_5),
                        _Th4 = xa_be_x64_emit([RrOp, Dg, 11], _Th3),
                        xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th4);
                        false -> St1_2 = xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, St),
                        case (Bg >= 0) of
                            true ->
                                _Th1_6 = St1_2,
                                _Th2_6 = xa_be_x64_emit([RrOp, Dg, Bg], _Th1_6),
                                xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_6);
                            false ->
                                _Th1_7 = St1_2,
                                _Th2_7 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_7),
                                _Th3_1 = xa_be_x64_emit([RrOp, Dg, 11], _Th2_7),
                                xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th3_1)
                        end
                    end
                end
            end;
            false -> case (Bg >= 0) of
                true -> AddSwap_1 = ((Bg band 7) =:= 4),
                AddBase_1 = case al_truthy(AddSwap_1) of
                    true -> Bg;
                    false -> Ag
                end,
                AddIdx_1 = case al_truthy(AddSwap_1) of
                    true -> Ag;
                    false -> Bg
                end,
                CanLea3_1 = ((RrOp =:= 23) andalso (Ag >= 0) andalso (not ((AddIdx_1 band 7) =:= 4))),
                St1_3 = case al_truthy(CanLea3_1) of
                    true -> xa_be_x64_emit([148, 11, AddBase_1, AddIdx_1, 0, 0], St);
                    false ->
                        _Th1_8 = St,
                        _Th2_8 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_8),
                        xa_be_x64_emit([RrOp, 11, Bg], _Th2_8)
                end,
                _Th1_9 = St1_3,
                _Th2_9 = xa_be_x64_wrap_reg_width(11, Dty, true, _Th1_9),
                xa_be_x64_store_gpr(DstXloc, 11, _Th2_9);
                false -> T0 = xa_be_x64_pick_gpr_temp(case (Ag >= 0) of
    true -> [Ag];
    false -> nil
end),
                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                _Th1_10 = St,
                _Th2_10 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_10),
                _Th3_2 = xa_be_x64_load_op_gpr(OpA, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_10),
                _Th4_1 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th3_2),
                _Th5 = xa_be_x64_emit([RrOp, T0, 11], _Th4_1),
                _Th6 = xa_be_x64_wrap_reg_width(T0, Dty, true, _Th5),
                _Th7 = xa_be_x64_store_gpr(DstXloc, T0, _Th6),
                xa_be_x64_emit([2, T0, 5, Tmp0], _Th7)
            end
        end
    end.

%% Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
xa_be_x64_emit_alu_ovf_core(RrOp, Cc, DRes, DFlag, MatFlagP, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DRes),
    Fg = case al_truthy(MatFlagP) of
        true -> xa_be_x64_op_gpr_id(DFlag);
        false -> 0
    end,
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Ag = case al_truthy(AVarP) of
        true -> xa_be_x64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    NeedT0 = case (Dg < 0) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case al_truthy(MatFlagP) of true -> (Fg < 0); false -> nil end end,
    Forb = begin
        F1 = case (Dg >= 0) of
            true -> [Dg];
            false -> nil
        end,
        F2 = case (al_truthy(MatFlagP) andalso (Fg >= 0)) of
            true -> [Fg | F1];
            false -> F1
        end,
        F3 = case (Ag >= 0) of
            true -> [Ag | F2];
            false -> F2
        end,
        case (Bg >= 0) of
            true -> [Bg | F3];
            false -> F3
        end
    end,
    T0 = case al_truthy(NeedT0) of
        true -> xa_be_x64_pick_gpr_temp(Forb);
        false -> -1
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    RRes = case (Dg >= 0) of
        true -> Dg;
        false -> T0
    end,
    RFlg = case (al_truthy(MatFlagP) andalso (Fg >= 0)) of
        true -> Fg;
        false -> T0
    end,
    St0 = case al_truthy(NeedT0) of
        true -> xa_be_x64_emit([3, 5, Tmp0, T0], St);
        false -> St
    end,
    St1 = case ((Bg =:= RRes) andalso (not (AXloc =:= BXloc))) of
        true ->
            _Th1 = St0,
            _Th2 = xa_be_x64_emit([1, 11, Bg], _Th1),
            _Th3 = xa_be_x64_load_op_gpr(OpA, RRes, LocMap, Vmap, Fr, nil, DataMap, _Th2),
            xa_be_x64_emit([RrOp, RRes, 11], _Th3);
        false ->
            S1 = xa_be_x64_load_op_gpr(OpA, RRes, LocMap, Vmap, Fr, nil, DataMap, St0),
            case (Bg >= 0) of
                true -> xa_be_x64_emit([RrOp, RRes, Bg], S1);
                false ->
                    _Th1_1 = S1,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_x64_emit([RrOp, RRes, 11], _Th2_1)
            end
    end,
    St2 = case (Dg < 0) of
        true -> xa_be_x64_store_gpr(DRes, RRes, St1);
        false -> St1
    end,
    St4 = case (not al_truthy(MatFlagP)) of
        true -> St2;
        false ->
            St3 = begin
                _Th1_2 = St2,
                _Th2_2 = xa_be_x64_emit([140, Cc, RFlg], _Th1_2),
                xa_be_x64_emit([141, RFlg], _Th2_2)
            end,
            case (Fg < 0) of
                true -> xa_be_x64_store_gpr(DFlag, RFlg, St3);
                false -> St3
            end
    end,
    case al_truthy(NeedT0) of
        true -> xa_be_x64_emit([2, T0, 5, Tmp0], St4);
        false -> St4
    end.

%% Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
xa_be_x64_emit_alu_ovf(RrOp, Cc, DRes, DFlag, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_emit_alu_ovf_core(RrOp, Cc, DRes, DFlag, true, OpA, OpB, LocMap, Vmap, Fr, DataMap, St).

%% Map zero-comparison condition codes (e/ne/l/ge) to flag predicates valid after `test r, r`.
xa_be_x64_test0_cc(Cc) ->
    case ((Cc =:= "e") orelse (Cc =:= "ne")) of
        true -> Cc;
        false -> case (Cc =:= "l") of
            true -> "s";
            false -> case (Cc =:= "ge") of
                true -> "ns";
                false -> nil
            end
        end
    end.

xa_be_x64_swap_cc(Cc) ->
    case (Cc =:= "e") of
        true -> "e";
        false -> case (Cc =:= "ne") of
            true -> "ne";
            false -> case (Cc =:= "l") of
                true -> "g";
                false -> case (Cc =:= "g") of
                    true -> "l";
                    false -> case (Cc =:= "le") of
                        true -> "ge";
                        false -> case (Cc =:= "ge") of
                            true -> "le";
                            false -> case (Cc =:= "b") of
                                true -> "a";
                                false -> case (Cc =:= "a") of
                                    true -> "b";
                                    false -> case (Cc =:= "be") of
                                        true -> "ae";
                                        false -> case (Cc =:= "ae") of
                                            true -> "be";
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

%% Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
xa_be_x64_emit_cmp_flags_cc(Cc0, Forbid, OpA0, OpB0, LocMap, Vmap, Fr, DataMap, St) ->
    SwapCc = case ((not (Cc0 =:= nil orelse Cc0 =:= [])) andalso (xa_air_v_op_tag(OpA0) =:= 'imm-i') andalso al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(OpA0))) andalso (xa_air_v_op_tag(OpB0) =:= var)) of
        true -> xa_be_x64_swap_cc(Cc0);
        false -> nil
    end,
    Cc = case (SwapCc =:= nil orelse SwapCc =:= []) of
        true -> Cc0;
        false -> SwapCc
    end,
    OpA = case (SwapCc =:= nil orelse SwapCc =:= []) of
        true -> OpA0;
        false -> OpB0
    end,
    OpB = case (SwapCc =:= nil orelse SwapCc =:= []) of
        true -> OpB0;
        false -> OpA0
    end,
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Ag = case al_truthy(AVarP) of
        true -> xa_be_x64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    BImmOk = case (xa_air_v_op_tag(OpB) =:= 'imm-i') of true -> xa_be_x64_i32_fits(xa_air_v_op_arg1(OpB)); false -> nil end,
    T0cc = case (al_truthy(BImmOk) andalso (xa_air_v_op_arg1(OpB) =:= 0)) of
        true -> xa_be_x64_test0_cc(Cc);
        false -> nil
    end,
    case ((Ag >= 0) andalso (not (T0cc =:= nil orelse T0cc =:= []))) of
        true -> [T0cc | xa_be_x64_emit([28, Ag, Ag], St)];
        false -> case ((Ag >= 0) andalso al_truthy(BImmOk)) of
            true -> [Cc | xa_be_x64_emit([10, Ag, xa_air_v_op_arg1(OpB)], St)];
            false -> case ((Ag >= 0) andalso (Bg >= 0)) of
                true -> [Cc | xa_be_x64_emit([22, Ag, Bg], St)];
                false -> case (Ag >= 0) of
                    true -> [Cc | begin
    _Th1 = St,
    _Th2 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    xa_be_x64_emit([22, Ag, 11], _Th2)
end];
                    false -> case (not (T0cc =:= nil orelse T0cc =:= [])) of
                        true -> [T0cc | begin
    _Th1_1 = St,
    _Th2_1 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
    xa_be_x64_emit([28, 11, 11], _Th2_1)
end];
                        false -> case al_truthy(BImmOk) of
                            true -> [Cc | begin
    _Th1_2 = St,
    _Th2_2 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
    xa_be_x64_emit([10, 11, xa_air_v_op_arg1(OpB)], _Th2_2)
end];
                            false -> case (Bg >= 0) of
                                true -> [Cc | begin
    _Th1_3 = St,
    _Th2_3 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
    xa_be_x64_emit([22, 11, Bg], _Th2_3)
end];
                                false -> T0 = xa_be_x64_pick_gpr_temp(Forbid),
                                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                                [Cc | begin
    _Th1_4 = St,
    _Th2_4 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_4),
    _Th3 = xa_be_x64_load_op_gpr(OpA, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_4),
    _Th4 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th3),
    _Th5 = xa_be_x64_emit([22, T0, 11], _Th4),
    xa_be_x64_emit([2, T0, 5, Tmp0], _Th5)
end]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
xa_be_x64_emit_cmp_flags(Forbid, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    al_cdr(xa_be_x64_emit_cmp_flags_cc(nil, Forbid, OpA, OpB, LocMap, Vmap, Fr, DataMap, St)).

%% Emit integer comparison -> 0/1 in d-xloc
xa_be_x64_emit_cmp_b1(Cc, DXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DXloc),
    Cres = xa_be_x64_emit_cmp_flags_cc(Cc, case (Dg >= 0) of
    true -> [Dg];
    false -> nil
end, OpA, OpB, LocMap, Vmap, Fr, DataMap, St),
    EffCc = al_car(Cres),
    St1 = al_cdr(Cres),
    case (Dg >= 0) of
        true ->
            _Th1 = St1,
            _Th2 = xa_be_x64_emit([140, EffCc, Dg], _Th1),
            xa_be_x64_emit([141, Dg], _Th2);
        false ->
            _Th1_1 = St1,
            _Th2_1 = xa_be_x64_emit([140, EffCc, 11], _Th1_1),
            _Th3 = xa_be_x64_emit([141, 11], _Th2_1),
            xa_be_x64_store_gpr(DXloc, 11, _Th3)
    end.

%% Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
xa_be_x64_emit_shift(RiOp, RclOp, Skind, Dty, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    IsShr = (Skind =:= "shr"),
    IsSar = (Skind =:= "sar"),
    case (xa_air_v_op_tag(OpB) =:= 'imm-i') of
        true ->
            Cnt = al_mod(xa_air_v_op_arg1(OpB), 64),
            RD = case (Dg >= 0) of
                true -> Dg;
                false -> 11
            end,
            W64P = xa_be_x64_w64_p(Dty),
            Ag = case (xa_air_v_op_tag(OpA) =:= var) of
                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
                false -> -1
            end,
            case (al_truthy(W64P) andalso (Cnt =:= 0)) of
                true -> _Th1 = St,
                _Th2 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                xa_be_x64_store_gpr(DstXloc, RD, _Th2);
                false -> case (al_truthy(W64P) andalso (RiOp =:= 34) andalso (Cnt =:= 1) andalso (Ag >= 0) andalso (not (RD =:= Ag)) andalso (not ((Ag band 7) =:= 4))) of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([148, RD, Ag, Ag, 0, 0], _Th1_1),
                    xa_be_x64_store_gpr(DstXloc, RD, _Th2_1);
                    false -> S0 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, St),
                    S1 = case al_truthy(IsShr) of
                        true -> xa_be_x64_wrap_reg_width(RD, Dty, nil, S0);
                        false -> case al_truthy(IsSar) of
                            true -> xa_be_x64_wrap_reg_width(RD, Dty, true, S0);
                            false -> S0
                        end
                    end,
                    _Th1_2 = S1,
                    _Th2_2 = xa_be_x64_emit([RiOp, RD, Cnt], _Th1_2),
                    _Th3 = xa_be_x64_wrap_reg_width(RD, Dty, true, _Th2_2),
                    xa_be_x64_store_gpr(DstXloc, RD, _Th3)
                end
            end;
        false ->
            AVarP = (xa_air_v_op_tag(OpA) =:= var),
            AXloc = case al_truthy(AVarP) of
                true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
                false -> nil
            end,
            BXloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr),
            Ag_1 = case al_truthy(AVarP) of
                true -> xa_be_x64_op_gpr_id(AXloc);
                false -> -1
            end,
            Bg = xa_be_x64_op_gpr_id(BXloc),
            NeedSaveRcx = (not ((Bg =:= 1) orelse (Dg =:= 1))),
            case ((Dg >= 0) andalso (not (Dg =:= 1))) of
                true -> Tmp0 = xa_be_x64_fr_tmp0(Fr),
                St0 = case al_truthy(NeedSaveRcx) of
                    true -> xa_be_x64_emit([3, 5, Tmp0, 1], St);
                    false -> St
                end,
                St1 = case ((Ag_1 =:= 1) andalso (Bg =:= Dg)) of
                    true -> _Th1_3 = St0,
                    _Th2_3 = xa_be_x64_emit([1, 11, Dg], _Th1_3),
                    _Th3_1 = xa_be_x64_emit([1, Dg, 1], _Th2_3),
                    xa_be_x64_emit([1, 1, 11], _Th3_1);
                    false -> case (Ag_1 =:= 1) of
                        true -> _Th1_4 = St0,
                        _Th2_4 = xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                        xa_be_x64_load_gpr(BXloc, 1, _Th2_4);
                        false -> _Th1_5 = St0,
                        _Th2_5 = xa_be_x64_load_gpr(BXloc, 1, _Th1_5),
                        xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, _Th2_5)
                    end
                end,
                St1b = case al_truthy(IsShr) of
                    true -> xa_be_x64_wrap_reg_width(Dg, Dty, nil, St1);
                    false -> case al_truthy(IsSar) of
                        true -> xa_be_x64_wrap_reg_width(Dg, Dty, true, St1);
                        false -> St1
                    end
                end,
                St2 = begin
                    _Th1_6 = St1b,
                    _Th2_6 = xa_be_x64_emit([RclOp, Dg], _Th1_6),
                    xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_6)
                end,
                case al_truthy(NeedSaveRcx) of
                    true -> xa_be_x64_emit([2, 1, 5, Tmp0], St2);
                    false -> St2
                end;
                false -> Tmp0_1 = xa_be_x64_fr_tmp0(Fr),
                St0_1 = case al_truthy(NeedSaveRcx) of
                    true -> xa_be_x64_emit([3, 5, Tmp0_1, 1], St);
                    false -> St
                end,
                St1_1 = case (Ag_1 =:= 1) of
                    true ->
                        _Th1_7 = St0_1,
                        _Th2_7 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_7),
                        xa_be_x64_load_gpr(BXloc, 1, _Th2_7);
                    false ->
                        _Th1_8 = St0_1,
                        _Th2_8 = xa_be_x64_load_gpr(BXloc, 1, _Th1_8),
                        xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th2_8)
                end,
                St1b_1 = case al_truthy(IsShr) of
                    true -> xa_be_x64_wrap_reg_width(11, Dty, nil, St1_1);
                    false -> case al_truthy(IsSar) of
                        true -> xa_be_x64_wrap_reg_width(11, Dty, true, St1_1);
                        false -> St1_1
                    end
                end,
                St2_1 = begin
                    _Th1_9 = St1b_1,
                    _Th2_9 = xa_be_x64_emit([RclOp, 11], _Th1_9),
                    xa_be_x64_wrap_reg_width(11, Dty, true, _Th2_9)
                end,
                St3 = case al_truthy(NeedSaveRcx) of
                    true -> xa_be_x64_emit([2, 1, 5, Tmp0_1], St2_1);
                    false -> St2_1
                end,
                xa_be_x64_store_gpr(DstXloc, 11, St3)
            end
    end.

%% Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
%% Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
xa_be_x64_wrap_reg_width(Reg, Wty, SignedP, St) ->
    case (Wty =:= "i8") of
        true -> case al_truthy(SignedP) of
            true -> xa_be_x64_emit([145, 8, Reg, Reg], St);
            false -> xa_be_x64_emit([31, Reg, 255], St)
        end;
        false -> case (Wty =:= "i16") of
            true -> case al_truthy(SignedP) of
                true -> xa_be_x64_emit([145, 16, Reg, Reg], St);
                false -> xa_be_x64_emit([31, Reg, 65535], St)
            end;
            false -> case (Wty =:= "i32") of
                true -> case al_truthy(SignedP) of
                    true -> xa_be_x64_emit([145, 32, Reg, Reg], St);
                    false -> xa_be_x64_emit([56, Reg, Reg], St)
                end;
                false -> St
            end
        end
    end.

%% Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
%% and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
xa_be_x64_emit_divrem(Opstr, D0Ty, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    SignedP = ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.srem")),
    RemP = ((Opstr =:= "l.srem") orelse (Opstr =:= "l.urem")),
    Wty = al_str(D0Ty),
    LzR = xa_be_x64_new_lbl(".Ldivz_", St),
    Ldivz = al_car(LzR),
    St1 = begin
        _Th1 = al_cdr(LzR),
        _Th2 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
        _Th3 = xa_be_x64_load_op_gpr(OpA, 0, LocMap, Vmap, Fr, nil, DataMap, _Th2),
        _Th4 = xa_be_x64_wrap_reg_width(11, Wty, SignedP, _Th3),
        _Th5 = xa_be_x64_wrap_reg_width(0, Wty, SignedP, _Th4),
        _Th6 = xa_be_x64_emit([28, 11, 11], _Th5),
        _Th7 = xa_be_x64_emit([5, "e", Ldivz], _Th6),
        _Th8 = xa_be_x64_emit_cold([0, Ldivz], _Th7),
        xa_be_x64_emit_trap_call_cold("rt_div_zero", Fr, _Th8)
    end,
    case al_truthy(SignedP) of
        true ->
            L1 = xa_be_x64_new_lbl(".Ldivok_", St1),
            Lok = al_car(L1),
            L2 = xa_be_x64_new_lbl(".Ldivdn_", al_cdr(L1)),
            Ldn = al_car(L2),
            ResR = case al_truthy(RemP) of
                true -> 2;
                false -> 0
            end,
            St2 = begin
                _Th1_1 = al_cdr(L2),
                _Th2_1 = xa_be_x64_emit([10, 11, -1], _Th1_1),
                _Th3_1 = xa_be_x64_emit([5, "ne", Lok], _Th2_1),
                _Th4_1 = xa_be_x64_emit([4, 2, -9223372036854775808], _Th3_1),
                _Th5_1 = xa_be_x64_emit([22, 0, 2], _Th4_1),
                _Th6_1 = xa_be_x64_emit([5, "ne", Lok], _Th5_1),
                _Th7_1 = xa_be_x64_emit([4, ResR, case al_truthy(RemP) of
    true -> 0;
    false -> -9223372036854775808
end], _Th6_1),
                _Th8_1 = xa_be_x64_emit([7, Ldn], _Th7_1),
                _Th9 = xa_be_x64_emit([0, Lok], _Th8_1),
                _Th10 = xa_be_x64_emit([52], _Th9),
                _Th11 = xa_be_x64_emit([66, 11], _Th10),
                _Th12 = xa_be_x64_emit([0, Ldn], _Th11),
                xa_be_x64_wrap_reg_width(ResR, Wty, SignedP, _Th12)
            end,
            xa_be_x64_store_gpr(DstXloc, ResR, St2);
        false ->
            ResR_1 = case al_truthy(RemP) of
                true -> 2;
                false -> 0
            end,
            St2_1 = begin
                _Th1_2 = St1,
                _Th2_2 = xa_be_x64_emit([27, 2, 2], _Th1_2),
                _Th3_2 = xa_be_x64_emit([65, 11], _Th2_2),
                xa_be_x64_wrap_reg_width(ResR_1, Wty, true, _Th3_2)
            end,
            xa_be_x64_store_gpr(DstXloc, ResR_1, St2_1)
    end.

%% Compute byte address (base + off) into `addr-reg`
xa_be_x64_emit_addr_add(AddrReg, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St) ->
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = case (xa_air_v_op_tag(OpOff) =:= 'imm-i') of true -> xa_be_x64_i32_fits(xa_air_v_op_arg1(OpOff)); false -> nil end,
    case ((Bg >= 0) andalso al_truthy(OffImmP)) of
        true -> Imm = xa_air_v_op_arg1(OpOff),
        case (Imm =:= 0) of
            true ->
                case (AddrReg =:= Bg) of
                    true -> St;
                    false -> xa_be_x64_emit([1, AddrReg, Bg], St)
                end;
            false -> xa_be_x64_emit([14, AddrReg, Bg, Imm], St)
        end;
        false -> case al_truthy(OffImmP) of
            true -> Imm_1 = xa_air_v_op_arg1(OpOff),
            case (Imm_1 =:= 0) of
                true -> xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, St);
                false ->
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    xa_be_x64_emit([11, AddrReg, Imm_1], _Th2)
            end;
            false -> OVarP = (xa_air_v_op_tag(OpOff) =:= var),
            OXloc = case al_truthy(OVarP) of
                true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr);
                false -> nil
            end,
            Og = case al_truthy(OVarP) of
                true -> xa_be_x64_op_gpr_id(OXloc);
                false -> -1
            end,
            case ((Bg >= 0) andalso (Og >= 0) andalso ((not ((Og band 7) =:= 4)) orelse (not ((Bg band 7) =:= 4)))) of
                true -> SwapBo = ((Og band 7) =:= 4),
                Lb = case al_truthy(SwapBo) of
                    true -> Og;
                    false -> Bg
                end,
                Li = case al_truthy(SwapBo) of
                    true -> Bg;
                    false -> Og
                end,
                xa_be_x64_emit([148, AddrReg, Lb, Li, 0, 0], St);
                false -> case (al_truthy(OVarP) andalso (Og >= 0) andalso (not (Og =:= AddrReg))) of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_x64_emit([23, AddrReg, Og], _Th2_1);
                    false -> T0 = xa_be_x64_pick_gpr_temp(case (Bg >= 0) of
    true -> [AddrReg, Bg];
    false -> [AddrReg]
end),
                    Tmp2 = xa_be_x64_fr_tmp2(Fr),
                    _Th1_2 = St,
                    _Th2_2 = xa_be_x64_emit([3, 5, Tmp2, T0], _Th1_2),
                    _Th3 = xa_be_x64_load_op_gpr(OpOff, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_2),
                    _Th4 = xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                    _Th5 = xa_be_x64_emit([23, AddrReg, T0], _Th4),
                    xa_be_x64_emit([2, T0, 5, Tmp2], _Th5)
                end
            end
        end
    end.

%% Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
xa_be_x64_load_from_mem(DstXloc, Ty, BaseReg, Disp, Fr, St) ->
    case (Ty =:= "f64") of
        true -> Dx = xa_be_x64_op_xmm_id(DstXloc),
        case (Dx >= 0) of
            true -> xa_be_x64_emit([95, Dx, BaseReg, Disp], St);
            false ->
                _Th1 = St,
                _Th2 = xa_be_x64_emit([2, 11, BaseReg, Disp], _Th1),
                xa_be_x64_store_gpr(DstXloc, 11, _Th2)
        end;
        false -> case (Ty =:= "f32") of
            true -> Dx_1 = xa_be_x64_op_xmm_id(DstXloc),
            case (Dx_1 >= 0) of
                true -> xa_be_x64_emit([114, Dx_1, BaseReg, Disp], St);
                false ->
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([135, 11, BaseReg, Disp], _Th1_1),
                    xa_be_x64_store_gpr(DstXloc, 11, _Th2_1)
            end;
            false -> case (Ty =:= "b1") of
                true -> Dg = xa_be_x64_op_gpr_id(DstXloc),
                case (Dg >= 0) of
                    true ->
                        _Th1_2 = St,
                        _Th2_2 = xa_be_x64_emit([38, Dg, BaseReg, Disp], _Th1_2),
                        _Th3 = xa_be_x64_emit([28, Dg, Dg], _Th2_2),
                        _Th4 = xa_be_x64_emit([140, "ne", Dg], _Th3),
                        xa_be_x64_emit([141, Dg], _Th4);
                    false ->
                        T0 = xa_be_x64_pick_gpr_temp(nil),
                        Tmp1 = xa_be_x64_fr_tmp1(Fr),
                        _Th1_3 = St,
                        _Th2_3 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th1_3),
                        _Th3_1 = xa_be_x64_emit([38, T0, BaseReg, Disp], _Th2_3),
                        _Th4_1 = xa_be_x64_emit([28, T0, T0], _Th3_1),
                        _Th5 = xa_be_x64_emit([140, "ne", T0], _Th4_1),
                        _Th6 = xa_be_x64_emit([141, T0], _Th5),
                        _Th7 = xa_be_x64_store_gpr(DstXloc, T0, _Th6),
                        xa_be_x64_emit([2, T0, 5, Tmp1], _Th7)
                end;
                false -> case (Ty =:= "i8") of
                    true -> Dg_1 = xa_be_x64_op_gpr_id(DstXloc),
                    case (Dg_1 >= 0) of
                        true ->
                            _Th1_4 = St,
                            _Th2_4 = xa_be_x64_emit([38, Dg_1, BaseReg, Disp], _Th1_4),
                            xa_be_x64_wrap_reg_width(Dg_1, "i8", true, _Th2_4);
                        false ->
                            _Th1_5 = St,
                            _Th2_5 = xa_be_x64_emit([38, 11, BaseReg, Disp], _Th1_5),
                            _Th3_2 = xa_be_x64_wrap_reg_width(11, "i8", true, _Th2_5),
                            xa_be_x64_store_gpr(DstXloc, 11, _Th3_2)
                    end;
                    false -> case (Ty =:= "i16") of
                        true -> Dg_2 = xa_be_x64_op_gpr_id(DstXloc),
                        case (Dg_2 >= 0) of
                            true -> xa_be_x64_emit([143, Dg_2, BaseReg, Disp], St);
                            false ->
                                _Th1_6 = St,
                                _Th2_6 = xa_be_x64_emit([143, 11, BaseReg, Disp], _Th1_6),
                                xa_be_x64_store_gpr(DstXloc, 11, _Th2_6)
                        end;
                        false -> case (Ty =:= "i32") of
                            true -> Dg_3 = xa_be_x64_op_gpr_id(DstXloc),
                            case (Dg_3 >= 0) of
                                true ->
                                    _Th1_7 = St,
                                    _Th2_7 = xa_be_x64_emit([135, Dg_3, BaseReg, Disp], _Th1_7),
                                    xa_be_x64_wrap_reg_width(Dg_3, "i32", true, _Th2_7);
                                false ->
                                    _Th1_8 = St,
                                    _Th2_8 = xa_be_x64_emit([135, 11, BaseReg, Disp], _Th1_8),
                                    _Th3_3 = xa_be_x64_wrap_reg_width(11, "i32", true, _Th2_8),
                                    xa_be_x64_store_gpr(DstXloc, 11, _Th3_3)
                            end;
                            false -> Dg_4 = xa_be_x64_op_gpr_id(DstXloc),
                            case (Dg_4 >= 0) of
                                true -> xa_be_x64_emit([2, Dg_4, BaseReg, Disp], St);
                                false ->
                                    _Th1_9 = St,
                                    _Th2_9 = xa_be_x64_emit([2, 11, BaseReg, Disp], _Th1_9),
                                    xa_be_x64_store_gpr(DstXloc, 11, _Th2_9)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Clean 16-bit load via movsx r64, word ptr [base+disp] (Op 143)
xa_be_x64_load_i16_safe(DstXloc, BaseReg, Disp, Fr, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    case (Dg >= 0) of
        true -> xa_be_x64_emit([143, Dg, BaseReg, Disp], St);
        false -> case (not (BaseReg =:= 11)) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_emit([143, 11, BaseReg, Disp], _Th1),
            xa_be_x64_store_gpr(DstXloc, 11, _Th2);
            false -> T0 = xa_be_x64_pick_gpr_temp([BaseReg]),
            Tmp1 = xa_be_x64_fr_tmp1(Fr),
            _Th1_1 = St,
            _Th2_1 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th1_1),
            _Th3 = xa_be_x64_emit([143, T0, BaseReg, Disp], _Th2_1),
            _Th4 = xa_be_x64_store_gpr(DstXloc, T0, _Th3),
            xa_be_x64_emit([2, T0, 5, Tmp1], _Th4)
        end
    end.

%% Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc / l.load.vol)
xa_be_x64_load_i16_atomic(DstXloc, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    NeedSaveRcx = (not (Dg =:= 1)),
    T0 = case ((Dg >= 0) andalso (not (Dg =:= 1))) of
        true -> Dg;
        false -> xa_be_x64_pick_gpr_temp([1])
    end,
    NeedSaveT0 = (not (Dg =:= T0)),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp3 = xa_be_x64_fr_tmp3(Fr),
    S0 = case al_truthy(NeedSaveRcx) of
        true -> xa_be_x64_emit([3, 5, Tmp1, 1], St);
        false -> St
    end,
    S1 = case al_truthy(NeedSaveT0) of
        true -> xa_be_x64_emit([3, 5, Tmp3, T0], S0);
        false -> S0
    end,
    S2 = begin
        _Th1 = S1,
        _Th2 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1),
        _Th3 = xa_be_x64_emit([1, 1, 11], _Th2),
        _Th4 = xa_be_x64_emit([31, 1, 7], _Th3),
        _Th5 = xa_be_x64_emit([34, 1, 3], _Th4),
        _Th6 = xa_be_x64_emit([31, 11, -8], _Th5),
        _Th7 = xa_be_x64_emit([2, T0, 11, 0], _Th6),
        _Th8 = xa_be_x64_emit([58, T0], _Th7),
        _Th9 = xa_be_x64_emit([31, T0, 65535], _Th8),
        xa_be_x64_wrap_reg_width(T0, "i16", true, _Th9)
    end,
    S3 = case al_truthy(NeedSaveRcx) of
        true -> xa_be_x64_emit([2, 1, 5, Tmp1], S2);
        false -> S2
    end,
    S4 = xa_be_x64_store_gpr(DstXloc, T0, S3),
    case al_truthy(NeedSaveT0) of
        true -> xa_be_x64_emit([2, T0, 5, Tmp3], S4);
        false -> S4
    end.

%% Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
%% direct loads, computed addresses, and single-copy atomic 16-bit loads.
xa_be_x64_emit_load_ex(DstXloc, Args, Dty, AtomP, ZextP, LocMap, Vmap, Fr, DataMap, St) ->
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
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = case (xa_air_v_op_tag(OpOff) =:= 'imm-i') of true -> xa_be_x64_i32_fits(xa_air_v_op_arg1(OpOff)); false -> nil end,
    OVarP = (xa_air_v_op_tag(OpOff) =:= var),
    Og = case al_truthy(OVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr));
        false -> -1
    end,
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    case (al_truthy(AtomP) andalso (Mty =:= "i16")) of
        true -> xa_be_x64_load_i16_atomic(DstXloc, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St);
        false -> case ((Bg >= 0) andalso al_truthy(OffImmP)) of
            true -> Disp = xa_air_v_op_arg1(OpOff),
            case (al_truthy(ZextP) andalso (Mty =:= "i8")) of
                true -> Rd = case (Dg >= 0) of
                    true -> Dg;
                    false -> 11
                end,
                _Th1 = St,
                _Th2 = xa_be_x64_emit([38, Rd, Bg, Disp], _Th1),
                xa_be_x64_store_gpr(DstXloc, Rd, _Th2);
                false -> case (al_truthy(ZextP) andalso (Mty =:= "i32")) of
                    true -> Rd_1 = case (Dg >= 0) of
                        true -> Dg;
                        false -> 11
                    end,
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([135, Rd_1, Bg, Disp], _Th1_1),
                    xa_be_x64_store_gpr(DstXloc, Rd_1, _Th2_1);
                    false -> case (Mty =:= "i16") of
                        true -> xa_be_x64_load_i16_safe(DstXloc, Bg, Disp, Fr, St);
                        false -> xa_be_x64_load_from_mem(DstXloc, Mty, Bg, Disp, Fr, St)
                    end
                end
            end;
            false -> case (((Mty =:= "i8") orelse (Mty =:= "b1")) andalso (al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og)) orelse al_truthy(xa_be_x64_sib_regs_ok_p(Og, Bg)))) of
                true -> SwapBo = (not al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og))),
                Sb = case al_truthy(SwapBo) of
                    true -> Og;
                    false -> Bg
                end,
                Si = case al_truthy(SwapBo) of
                    true -> Bg;
                    false -> Og
                end,
                Rd_2 = case (Dg >= 0) of
                    true -> Dg;
                    false -> 11
                end,
                case (Mty =:= "b1") of
                    true -> _Th1_2 = St,
                    _Th2_2 = xa_be_x64_emit([40, Rd_2, Sb, Si], _Th1_2),
                    _Th3 = xa_be_x64_emit([28, Rd_2, Rd_2], _Th2_2),
                    _Th4 = xa_be_x64_emit([140, "ne", Rd_2], _Th3),
                    _Th5 = xa_be_x64_emit([141, Rd_2], _Th4),
                    xa_be_x64_store_gpr(DstXloc, Rd_2, _Th5);
                    false -> case al_truthy(ZextP) of
                        true -> _Th1_3 = St,
                        _Th2_3 = xa_be_x64_emit([40, Rd_2, Sb, Si], _Th1_3),
                        xa_be_x64_store_gpr(DstXloc, Rd_2, _Th2_3);
                        false -> _Th1_4 = St,
                        _Th2_4 = xa_be_x64_emit([40, Rd_2, Sb, Si], _Th1_4),
                        _Th3_1 = xa_be_x64_wrap_reg_width(Rd_2, "i8", true, _Th2_4),
                        xa_be_x64_store_gpr(DstXloc, Rd_2, _Th3_1)
                    end
                end;
                false -> UseT0 = ((Dg < 0) andalso (not (Mty =:= "f64")) andalso (not (Mty =:= "f32"))),
                Areg = case al_truthy(UseT0) of
                    true -> xa_be_x64_pick_gpr_temp(nil);
                    false -> 11
                end,
                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                St0 = case al_truthy(UseT0) of
                    true -> xa_be_x64_emit([3, 5, Tmp0, Areg], St);
                    false -> St
                end,
                St1 = xa_be_x64_emit_addr_add(Areg, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St0),
                St2 = case (al_truthy(ZextP) andalso (Mty =:= "i8")) of
                    true -> Rd_3 = case (Dg >= 0) of
                        true -> Dg;
                        false -> 11
                    end,
                    _Th1_5 = St1,
                    _Th2_5 = xa_be_x64_emit([38, Rd_3, Areg, 0], _Th1_5),
                    xa_be_x64_store_gpr(DstXloc, Rd_3, _Th2_5);
                    false -> case (al_truthy(ZextP) andalso (Mty =:= "i32")) of
                        true -> Rd_4 = case (Dg >= 0) of
                            true -> Dg;
                            false -> 11
                        end,
                        _Th1_6 = St1,
                        _Th2_6 = xa_be_x64_emit([135, Rd_4, Areg, 0], _Th1_6),
                        xa_be_x64_store_gpr(DstXloc, Rd_4, _Th2_6);
                        false -> case (Mty =:= "i16") of
                            true -> xa_be_x64_load_i16_safe(DstXloc, Areg, 0, Fr, St1);
                            false -> xa_be_x64_load_from_mem(DstXloc, Mty, Areg, 0, Fr, St1)
                        end
                    end
                end,
                case al_truthy(UseT0) of
                    true -> xa_be_x64_emit([2, Areg, 5, Tmp0], St2);
                    false -> St2
                end
            end
        end
    end.

xa_be_x64_emit_load(DstXloc, Args, Dty, AtomP, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_emit_load_ex(DstXloc, Args, Dty, AtomP, nil, LocMap, Vmap, Fr, DataMap, St).

%% Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
xa_be_x64_emit_sc_fence(Fr, St) ->
    _Th1 = St,
    _Th2 = xa_be_x64_emit([4, 11, 0], _Th1),
    xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(Fr), 11], _Th2).

%% Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
%% trailing SC fence when sequential consistency is required.
xa_be_x64_store_to_mem(Ty, BaseReg, Disp, OpVal, ScP, LocMap, Vmap, Fr, DataMap, St) ->
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    VXloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(VXloc);
        false -> -1
    end,
    Vx = case al_truthy(VVarP) of
        true -> xa_be_x64_op_xmm_id(VXloc);
        false -> -1
    end,
    St1 = case (Ty =:= "f64") of
        true -> case (Vx >= 0) of
            true -> xa_be_x64_emit([96, BaseReg, Disp, Vx], St);
            false ->
                T0 = xa_be_x64_pick_xmm_temp(nil),
                Tmp1 = xa_be_x64_fr_tmp1(Fr),
                _Th1 = St,
                _Th2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp1, T0), _Th1),
                _Th3 = xa_be_x64_load_op_xmm(OpVal, T0, LocMap, Vmap, Fr, DataMap, _Th2),
                _Th4 = xa_be_x64_emit([96, BaseReg, Disp, T0], _Th3),
                xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, T0, 5, Tmp1), _Th4)
        end;
        false -> case (Ty =:= "f32") of
            true -> NeedCvt = ((not al_truthy(VVarP)) andalso (not (xa_air_v_op_tag(OpVal) =:= 'imm-i'))),
            case ((Vx >= 0) andalso (not al_truthy(NeedCvt))) of
                true -> xa_be_x64_emit([115, BaseReg, Disp, Vx], St);
                false ->
                    T0_1 = xa_be_x64_pick_xmm_temp(nil),
                    Tmp1_1 = xa_be_x64_fr_tmp1(Fr),
                    S0 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp1_1, T0_1), St),
                    S1 = xa_be_x64_load_op_xmm(OpVal, T0_1, LocMap, Vmap, Fr, DataMap, S0),
                    S2 = case al_truthy(NeedCvt) of
                        true -> xa_be_x64_emit([117, T0_1, T0_1], S1);
                        false -> S1
                    end,
                    _Th1_1 = S2,
                    _Th2_1 = xa_be_x64_emit([115, BaseReg, Disp, T0_1], _Th1_1),
                    xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, T0_1, 5, Tmp1_1), _Th2_1)
            end;
            false -> case (Ty =:= "b1") of
                true -> case (not (BaseReg =:= 11)) of
                    true ->
                        _Th1_2 = St,
                        _Th2_2 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                        _Th3_1 = xa_be_x64_emit([28, 11, 11], _Th2_2),
                        _Th4_1 = xa_be_x64_emit([140, "ne", 11], _Th3_1),
                        _Th5 = xa_be_x64_emit([141, 11], _Th4_1),
                        xa_be_x64_emit([39, BaseReg, Disp, 11], _Th5);
                    false ->
                        T0_2 = xa_be_x64_pick_gpr_temp([BaseReg]),
                        Tmp1_2 = xa_be_x64_fr_tmp1(Fr),
                        _Th1_3 = St,
                        _Th2_3 = xa_be_x64_emit([3, 5, Tmp1_2, T0_2], _Th1_3),
                        _Th3_2 = xa_be_x64_load_op_gpr(OpVal, T0_2, LocMap, Vmap, Fr, nil, DataMap, _Th2_3),
                        _Th4_2 = xa_be_x64_emit([28, T0_2, T0_2], _Th3_2),
                        _Th5_1 = xa_be_x64_emit([140, "ne", T0_2], _Th4_2),
                        _Th6 = xa_be_x64_emit([141, T0_2], _Th5_1),
                        _Th7 = xa_be_x64_emit([39, BaseReg, Disp, T0_2], _Th6),
                        xa_be_x64_emit([2, T0_2, 5, Tmp1_2], _Th7)
                end;
                false -> case (Ty =:= "i8") of
                    true -> case (Vg >= 0) of
                        true -> xa_be_x64_emit([39, BaseReg, Disp, Vg], St);
                        false -> case (not (BaseReg =:= 11)) of
                            true -> _Th1_4 = St,
                            _Th2_4 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                            xa_be_x64_emit([39, BaseReg, Disp, 11], _Th2_4);
                            false -> T0_3 = xa_be_x64_pick_gpr_temp([BaseReg]),
                            Tmp1_3 = xa_be_x64_fr_tmp1(Fr),
                            _Th1_5 = St,
                            _Th2_5 = xa_be_x64_emit([3, 5, Tmp1_3, T0_3], _Th1_5),
                            _Th3_3 = xa_be_x64_load_op_gpr(OpVal, T0_3, LocMap, Vmap, Fr, nil, DataMap, _Th2_5),
                            _Th4_3 = xa_be_x64_emit([39, BaseReg, Disp, T0_3], _Th3_3),
                            xa_be_x64_emit([2, T0_3, 5, Tmp1_3], _Th4_3)
                        end
                    end;
                    false -> case (Ty =:= "i16") of
                        true -> case (Vg >= 0) of
                            true -> xa_be_x64_emit([144, BaseReg, Disp, Vg], St);
                            false -> case (not (BaseReg =:= 11)) of
                                true -> _Th1_6 = St,
                                _Th2_6 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_6),
                                xa_be_x64_emit([144, BaseReg, Disp, 11], _Th2_6);
                                false -> T0_4 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                Tmp1_4 = xa_be_x64_fr_tmp1(Fr),
                                _Th1_7 = St,
                                _Th2_7 = xa_be_x64_emit([3, 5, Tmp1_4, T0_4], _Th1_7),
                                _Th3_4 = xa_be_x64_load_op_gpr(OpVal, T0_4, LocMap, Vmap, Fr, nil, DataMap, _Th2_7),
                                _Th4_4 = xa_be_x64_emit([144, BaseReg, Disp, T0_4], _Th3_4),
                                xa_be_x64_emit([2, T0_4, 5, Tmp1_4], _Th4_4)
                            end
                        end;
                        false -> case (Ty =:= "i32") of
                            true -> case (Vg >= 0) of
                                true -> xa_be_x64_emit([136, BaseReg, Disp, Vg], St);
                                false -> case (not (BaseReg =:= 11)) of
                                    true -> _Th1_8 = St,
                                    _Th2_8 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_8),
                                    xa_be_x64_emit([136, BaseReg, Disp, 11], _Th2_8);
                                    false -> T0_5 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                    Tmp1_5 = xa_be_x64_fr_tmp1(Fr),
                                    _Th1_9 = St,
                                    _Th2_9 = xa_be_x64_emit([3, 5, Tmp1_5, T0_5], _Th1_9),
                                    _Th3_5 = xa_be_x64_load_op_gpr(OpVal, T0_5, LocMap, Vmap, Fr, nil, DataMap, _Th2_9),
                                    _Th4_5 = xa_be_x64_emit([136, BaseReg, Disp, T0_5], _Th3_5),
                                    xa_be_x64_emit([2, T0_5, 5, Tmp1_5], _Th4_5)
                                end
                            end;
                            false -> case al_truthy(ScP) of
                                true -> case (not (BaseReg =:= 11)) of
                                    true ->
                                        _Th1_10 = St,
                                        _Th2_10 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_10),
                                        xa_be_x64_emit([73, BaseReg, Disp, 11], _Th2_10);
                                    false ->
                                        T0_6 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                        Tmp1_6 = xa_be_x64_fr_tmp1(Fr),
                                        _Th1_11 = St,
                                        _Th2_11 = xa_be_x64_emit([3, 5, Tmp1_6, T0_6], _Th1_11),
                                        _Th3_6 = xa_be_x64_load_op_gpr(OpVal, T0_6, LocMap, Vmap, Fr, nil, DataMap, _Th2_11),
                                        _Th4_6 = xa_be_x64_emit([73, BaseReg, Disp, T0_6], _Th3_6),
                                        xa_be_x64_emit([2, T0_6, 5, Tmp1_6], _Th4_6)
                                end;
                                false -> case (Vg >= 0) of
                                    true -> xa_be_x64_emit([3, BaseReg, Disp, Vg], St);
                                    false ->
                                        Imm32 = xa_be_x64_const_i32_if_ok(OpVal, nil, DataMap),
                                        case (not (Imm32 =:= nil orelse Imm32 =:= [])) of
                                            true -> xa_be_x64_emit([142, BaseReg, Disp, Imm32], St);
                                            false -> case (not (BaseReg =:= 11)) of
                                                true -> _Th1_12 = St,
                                                _Th2_12 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_12),
                                                xa_be_x64_emit([3, BaseReg, Disp, 11], _Th2_12);
                                                false -> T0_7 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                                Tmp1_7 = xa_be_x64_fr_tmp1(Fr),
                                                _Th1_13 = St,
                                                _Th2_13 = xa_be_x64_emit([3, 5, Tmp1_7, T0_7], _Th1_13),
                                                _Th3_7 = xa_be_x64_load_op_gpr(OpVal, T0_7, LocMap, Vmap, Fr, nil, DataMap, _Th2_13),
                                                _Th4_7 = xa_be_x64_emit([3, BaseReg, Disp, T0_7], _Th3_7),
                                                xa_be_x64_emit([2, T0_7, 5, Tmp1_7], _Th4_7)
                                            end
                                        end
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    case (al_truthy(ScP) andalso ((Ty =:= "b1") orelse (Ty =:= "i8") orelse (Ty =:= "i16") orelse (Ty =:= "i32") orelse (Ty =:= "f32") orelse (Ty =:= "f64"))) of
        true -> xa_be_x64_emit_sc_fence(Fr, St1);
        false -> St1
    end.

%% Lower l.store / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
xa_be_x64_emit_store(Args, ScP, LocMap, Vmap, Fr, DataMap, St) ->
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
        true -> case al_null(maps:get(xa_air_v_op_arg1(OpVal), Vmap, nil)) of
            true -> "i64";
            false -> "val"
        end;
        false -> "i64"
    end
end),
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = case (xa_air_v_op_tag(OpOff) =:= 'imm-i') of true -> xa_be_x64_i32_fits(xa_air_v_op_arg1(OpOff)); false -> nil end,
    OVarP = (xa_air_v_op_tag(OpOff) =:= var),
    Og = case al_truthy(OVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr));
        false -> -1
    end,
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    VXloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(VXloc);
        false -> -1
    end,
    case ((Bg >= 0) andalso al_truthy(OffImmP)) of
        true -> xa_be_x64_store_to_mem(Mty, Bg, xa_air_v_op_arg1(OpOff), OpVal, ScP, LocMap, Vmap, Fr, DataMap, St);
        false -> case ((not al_truthy(ScP)) andalso (Mty =:= "i8") andalso (al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og)) orelse al_truthy(xa_be_x64_sib_regs_ok_p(Og, Bg)))) of
            true -> SwapBo = (not al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og))),
            Sb = case al_truthy(SwapBo) of
                true -> Og;
                false -> Bg
            end,
            Si = case al_truthy(SwapBo) of
                true -> Bg;
                false -> Og
            end,
            case (Vg >= 0) of
                true -> xa_be_x64_emit([41, Sb, Si, Vg], St);
                false ->
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    xa_be_x64_emit([41, Sb, Si, 11], _Th2)
            end;
            false -> case ((not al_truthy(ScP)) andalso (not (Mty =:= "b1")) andalso ((Vg >= 0) orelse (al_truthy(xa_be_x64_w64_p(Mty)) andalso (not al_null(xa_be_x64_const_i32_if_ok(OpVal, nil, DataMap)))))) of
                true -> _Th1_1 = St,
                _Th2_1 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_1),
                xa_be_x64_store_to_mem(Mty, 11, 0, OpVal, nil, LocMap, Vmap, Fr, DataMap, _Th2_1);
                false -> Areg = xa_be_x64_pick_gpr_temp(case (Vg >= 0) of
    true -> [Vg];
    false -> nil
end),
                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                _Th1_2 = St,
                _Th2_2 = xa_be_x64_emit([3, 5, Tmp0, Areg], _Th1_2),
                _Th3 = xa_be_x64_emit_addr_add(Areg, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th2_2),
                _Th4 = xa_be_x64_store_to_mem(Mty, Areg, 0, OpVal, ScP, LocMap, Vmap, Fr, DataMap, _Th3),
                xa_be_x64_emit([2, Areg, 5, Tmp0], _Th4)
            end
        end
    end.

%% Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
xa_be_x64_emit_idx_addr_clean(Areg, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, St) ->
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVarP = ((not (OpSc =:= nil orelse OpSc =:= [])) andalso (xa_air_v_op_tag(OpSc) =:= var)),
    Sg = case al_truthy(ScVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpSc), LocMap, Vmap, Fr));
        false -> -1
    end,
    DispVarP = ((not (OpDisp =:= nil orelse OpDisp =:= [])) andalso (xa_air_v_op_tag(OpDisp) =:= var)),
    Dg = case al_truthy(DispVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpDisp), LocMap, Vmap, Fr));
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
    DispImmOk = case (OpDisp =:= nil orelse OpDisp =:= []) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (xa_air_v_op_tag(OpDisp) =:= 'imm-i') of true -> xa_be_x64_i32_fits(xa_air_v_op_arg1(OpDisp)); false -> nil end end,
    DispVal = case (OpDisp =:= nil orelse OpDisp =:= []) of
        true -> 0;
        false -> case al_truthy(DispImmOk) of
            true -> xa_air_v_op_arg1(OpDisp);
            false -> 0
        end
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
    T0 = xa_be_x64_pick_gpr_temp(Forb),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    St0 = xa_be_x64_emit([3, 5, Tmp1, T0], St),
    St1 = xa_be_x64_load_op_gpr(OpIdx, T0, LocMap, Vmap, Fr, nil, DataMap, St0),
    St2 = case (ScVal =:= 1) of
        true -> St1;
        false -> case (ScVal =:= 2) of
            true -> xa_be_x64_emit([34, T0, 1], St1);
            false -> case (ScVal =:= 4) of
                true -> xa_be_x64_emit([34, T0, 2], St1);
                false -> case (ScVal =:= 8) of
                    true -> xa_be_x64_emit([34, T0, 3], St1);
                    false -> case ((ScVal >= 0) andalso al_truthy(xa_be_x64_i32_fits(ScVal))) of
                        true -> xa_be_x64_emit([77, T0, T0, ScVal], St1);
                        false -> _Th1 = St1,
                        _Th2 = xa_be_x64_load_op_gpr(OpSc, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                        xa_be_x64_emit([37, T0, 11], _Th2)
                    end
                end
            end
        end
    end,
    St3 = case ((not (OpDisp =:= nil orelse OpDisp =:= [])) andalso (not al_truthy(DispImmOk))) of
        true ->
            _Th1_1 = St2,
            _Th2_1 = xa_be_x64_load_op_gpr(OpDisp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
            xa_be_x64_emit([23, T0, 11], _Th2_1);
        false -> St2
    end,
    St4 = begin
        _Th1_2 = St3,
        _Th2_2 = xa_be_x64_load_op_gpr(OpBase, Areg, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
        xa_be_x64_emit([23, Areg, T0], _Th2_2)
    end,
    St5 = case (al_truthy(DispImmOk) andalso (not (DispVal =:= 0))) of
        true -> xa_be_x64_emit([11, Areg, DispVal], St4);
        false -> St4
    end,
    xa_be_x64_emit([2, T0, 5, Tmp1], St5).

%% Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
xa_be_x64_sib_disp_val(OpDisp) ->
    case (OpDisp =:= nil orelse OpDisp =:= []) of
        true -> 0;
        false -> case ((xa_air_v_op_tag(OpDisp) =:= 'imm-i') andalso al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(OpDisp)))) of
            true -> xa_air_v_op_arg1(OpDisp);
            false -> nil
        end
    end.

%% Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
xa_be_x64_imm_scale(OpSc) ->
    case (OpSc =:= nil orelse OpSc =:= []) of
        true -> 8;
        false -> case (xa_air_v_op_tag(OpSc) =:= 'imm-i') of
            true -> xa_air_v_op_arg1(OpSc);
            false -> -1
        end
    end.

%% Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and rsp/r12 index).
xa_be_x64_sib_regs_ok_p(Bg, Ig) ->
    ((Bg >= 0) andalso (not (Bg =:= 11)) andalso (Ig >= 0) andalso (not (Ig =:= 11)) andalso (not ((Ig band 7) =:= 4))).

%% Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
xa_be_x64_emit_loadx_ex(DstXloc, Args, Dty, ZextP, LocMap, Vmap, Fr, DataMap, St) ->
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
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    Ig = case (xa_air_v_op_tag(OpIdx) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpIdx), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVal = xa_be_x64_imm_scale(OpSc),
    DispVal = xa_be_x64_sib_disp_val(OpDisp),
    SibBoth = xa_be_x64_sib_regs_ok_p(Bg, Ig),
    SibLoadIdx = ((not al_truthy(SibBoth)) andalso (Bg >= 0) andalso (not (Bg =:= 11)) andalso (Ig < 0)),
    SibLoadBase = ((not al_truthy(SibBoth)) andalso (Bg < 0) andalso (Ig >= 0) andalso (not (Ig =:= 11)) andalso (not ((Ig band 7) =:= 4))),
    SibOk = case (not (DispVal =:= nil orelse DispVal =:= [])) of true -> case SibBoth of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case SibLoadIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SibLoadBase end end; false -> nil end,
    SibB = case al_truthy(SibLoadBase) of
        true -> 11;
        false -> Bg
    end,
    SibI = case al_truthy(SibLoadIdx) of
        true -> 11;
        false -> Ig
    end,
    case (al_truthy(SibOk) andalso (ScVal =:= 8) andalso ((Mty =:= "i64") orelse (Mty =:= "val") orelse (Mty =:= "ptr"))) of
        true -> Rd = case (Dg >= 0) of
            true -> Dg;
            false -> 11
        end,
        St0 = case al_truthy(SibLoadIdx) of
            true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
            false -> case al_truthy(SibLoadBase) of
                true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> St
            end
        end,
        _Th1 = St0,
        _Th2 = xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [44, Rd, SibB, SibI];
    false -> [44, Rd, SibB, SibI, DispVal]
end, _Th1),
        xa_be_x64_store_gpr(DstXloc, Rd, _Th2);
        false -> case (al_truthy(SibOk) andalso (ScVal =:= 4) andalso (Mty =:= "i32")) of
            true -> Rd_1 = case (Dg >= 0) of
                true -> Dg;
                false -> 11
            end,
            Opc = case al_truthy(ZextP) of
                true -> 42;
                false -> 120
            end,
            St0_1 = case al_truthy(SibLoadIdx) of
                true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> case al_truthy(SibLoadBase) of
                    true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                    false -> St
                end
            end,
            _Th1_1 = St0_1,
            _Th2_1 = xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [Opc, Rd_1, SibB, SibI];
    false -> [Opc, Rd_1, SibB, SibI, DispVal]
end, _Th1_1),
            xa_be_x64_store_gpr(DstXloc, Rd_1, _Th2_1);
            false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso (Mty =:= "i8")) of
                true -> Rd_2 = case (Dg >= 0) of
                    true -> Dg;
                    false -> 11
                end,
                St0_2 = case al_truthy(SibLoadIdx) of
                    true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                    false -> case al_truthy(SibLoadBase) of
                        true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                        false -> St
                    end
                end,
                case al_truthy(ZextP) of
                    true ->
                        _Th1_2 = St0_2,
                        _Th2_2 = xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [40, Rd_2, SibB, SibI];
    false -> [40, Rd_2, SibB, SibI, DispVal]
end, _Th1_2),
                        xa_be_x64_store_gpr(DstXloc, Rd_2, _Th2_2);
                    false ->
                        _Th1_3 = St0_2,
                        _Th2_3 = xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [40, Rd_2, SibB, SibI];
    false -> [40, Rd_2, SibB, SibI, DispVal]
end, _Th1_3),
                        _Th3 = xa_be_x64_wrap_reg_width(Rd_2, "i8", true, _Th2_3),
                        xa_be_x64_store_gpr(DstXloc, Rd_2, _Th3)
                end;
                false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso (Mty =:= "b1") andalso (Dg >= 0)) of
                    true -> St0_3 = case al_truthy(SibLoadIdx) of
                        true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                        false -> case al_truthy(SibLoadBase) of
                            true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                            false -> St
                        end
                    end,
                    _Th1_4 = St0_3,
                    _Th2_4 = xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [40, Dg, SibB, SibI];
    false -> [40, Dg, SibB, SibI, DispVal]
end, _Th1_4),
                    _Th3_1 = xa_be_x64_emit([28, Dg, Dg], _Th2_4),
                    _Th4 = xa_be_x64_emit([140, "ne", Dg], _Th3_1),
                    xa_be_x64_emit([141, Dg], _Th4);
                    false -> UseT0 = ((Dg < 0) andalso (not (Mty =:= "f64")) andalso (not (Mty =:= "f32"))),
                    Areg = case al_truthy(UseT0) of
                        true -> xa_be_x64_pick_gpr_temp(nil);
                        false -> 11
                    end,
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    St0_4 = case al_truthy(UseT0) of
                        true -> xa_be_x64_emit([3, 5, Tmp0, Areg], St);
                        false -> St
                    end,
                    St1 = xa_be_x64_emit_idx_addr_clean(Areg, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, St0_4),
                    St2 = case (al_truthy(ZextP) andalso (Mty =:= "i8")) of
                        true -> Rd_3 = case (Dg >= 0) of
                            true -> Dg;
                            false -> 11
                        end,
                        _Th1_5 = St1,
                        _Th2_5 = xa_be_x64_emit([38, Rd_3, Areg, 0], _Th1_5),
                        xa_be_x64_store_gpr(DstXloc, Rd_3, _Th2_5);
                        false -> case (al_truthy(ZextP) andalso (Mty =:= "i32")) of
                            true -> Rd_4 = case (Dg >= 0) of
                                true -> Dg;
                                false -> 11
                            end,
                            _Th1_6 = St1,
                            _Th2_6 = xa_be_x64_emit([135, Rd_4, Areg, 0], _Th1_6),
                            xa_be_x64_store_gpr(DstXloc, Rd_4, _Th2_6);
                            false -> case (Mty =:= "i16") of
                                true -> xa_be_x64_load_i16_safe(DstXloc, Areg, 0, Fr, St1);
                                false -> xa_be_x64_load_from_mem(DstXloc, Mty, Areg, 0, Fr, St1)
                            end
                        end
                    end,
                    case al_truthy(UseT0) of
                        true -> xa_be_x64_emit([2, Areg, 5, Tmp0], St2);
                        false -> St2
                    end
                end
            end
        end
    end.

xa_be_x64_emit_loadx(DstXloc, Args, Dty, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_emit_loadx_ex(DstXloc, Args, Dty, nil, LocMap, Vmap, Fr, DataMap, St).

%% Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
xa_be_x64_emit_storex(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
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
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    VXloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(VXloc);
        false -> -1
    end,
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    Ig = case (xa_air_v_op_tag(OpIdx) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpIdx), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVal = xa_be_x64_imm_scale(OpSc),
    DispVal = xa_be_x64_sib_disp_val(OpDisp),
    SibBoth = xa_be_x64_sib_regs_ok_p(Bg, Ig),
    SibLoadIdx = ((not al_truthy(SibBoth)) andalso (Bg >= 0) andalso (not (Bg =:= 11)) andalso (Ig < 0) andalso (Vg >= 0) andalso (not (Vg =:= 11))),
    SibLoadBase = ((not al_truthy(SibBoth)) andalso (Bg < 0) andalso (Ig >= 0) andalso (not (Ig =:= 11)) andalso (not ((Ig band 7) =:= 4)) andalso (Vg >= 0) andalso (not (Vg =:= 11))),
    SibOk = case (not (DispVal =:= nil orelse DispVal =:= [])) of true -> case SibBoth of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case SibLoadIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SibLoadBase end end; false -> nil end,
    SibOp = case (al_truthy(SibOk) andalso (ScVal =:= 8) andalso ((Mty =:= "i64") orelse (Mty =:= "val") orelse (Mty =:= "ptr"))) of
        true -> 45;
        false -> case (al_truthy(SibOk) andalso (ScVal =:= 4) andalso (Mty =:= "i32")) of
            true -> 43;
            false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso (Mty =:= "i8")) of
                true -> 41;
                false -> 0
            end
        end
    end,
    case (SibOp > 0) of
        true ->
            case al_truthy(SibLoadIdx) of
                true -> _Th1 = St,
                _Th2 = xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [SibOp, Bg, 11, Vg];
    false -> [SibOp, Bg, 11, Vg, DispVal]
end, _Th2);
                false -> case al_truthy(SibLoadBase) of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [SibOp, 11, Ig, Vg];
    false -> [SibOp, 11, Ig, Vg, DispVal]
end, _Th2_1);
                    false -> case (Vg >= 0) of
                        true -> xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [SibOp, Bg, Ig, Vg];
    false -> [SibOp, Bg, Ig, Vg, DispVal]
end, St);
                        false -> _Th1_2 = St,
                        _Th2_2 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                        xa_be_x64_emit(case (DispVal =:= 0) of
    true -> [SibOp, Bg, Ig, 11];
    false -> [SibOp, Bg, Ig, 11, DispVal]
end, _Th2_2)
                    end
                end
            end;
        false ->
            Areg = xa_be_x64_pick_gpr_temp(case (Vg >= 0) of
    true -> [Vg];
    false -> nil
end),
            Tmp0 = xa_be_x64_fr_tmp0(Fr),
            _Th1_3 = St,
            _Th2_3 = xa_be_x64_emit([3, 5, Tmp0, Areg], _Th1_3),
            _Th3 = xa_be_x64_emit_idx_addr_clean(Areg, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, _Th2_3),
            _Th4 = xa_be_x64_store_to_mem(Mty, Areg, 0, OpVal, nil, LocMap, Vmap, Fr, DataMap, _Th3),
            xa_be_x64_emit([2, Areg, 5, Tmp0], _Th4)
    end.

%% Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
%% active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
xa_be_x64_emit_store_wb(Args, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpOff = al_nth(1, Rem),
    OpVal = al_nth(2, Rem),
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr));
        false -> -1
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    LskipR = xa_be_x64_new_lbl(".Lwbs_", St),
    Lskip = al_car(LskipR),
    LcallR = xa_be_x64_new_lbl(".Lwbc_", al_cdr(LskipR)),
    Lcall = al_car(LcallR),
    St0 = al_cdr(LcallR),
    St1 = case (Vg =:= 7) of
        true ->
            _Th1 = St0,
            _Th2 = xa_be_x64_emit([3, 5, Tmp0, 7], _Th1),
            _Th3 = xa_be_x64_emit_addr_add(7, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th2),
            xa_be_x64_emit([2, 6, 5, Tmp0], _Th3);
        false ->
            _Th1_1 = St0,
            _Th2_1 = xa_be_x64_emit_addr_add(7, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_1),
            xa_be_x64_load_op_gpr(OpVal, 6, LocMap, Vmap, Fr, nil, DataMap, _Th2_1)
    end,
    _Th1_2 = St1,
    _Th2_2 = xa_be_x64_emit([3, 7, 0, 6], _Th1_2),
    _Th3_1 = xa_be_x64_emit([1, 0, 6], _Th2_2),
    _Th4 = xa_be_x64_emit([31, 0, 7], _Th3_1),
    _Th5 = xa_be_x64_emit([5, "e", Lskip], _Th4),
    _Th6 = xa_be_x64_emit([10, 0, 7], _Th5),
    _Th7 = xa_be_x64_emit([5, "e", Lskip], _Th6),
    _Th8 = xa_be_x64_emit([70, 10, 16], _Th7),
    _Th9 = xa_be_x64_emit([1, 11, 7], _Th8),
    _Th10 = xa_be_x64_emit([24, 11, 10], _Th9),
    _Th11 = xa_be_x64_emit([70, 10, 32], _Th10),
    _Th12 = xa_be_x64_emit([22, 11, 10], _Th11),
    _Th13 = xa_be_x64_emit([5, "ae", Lcall], _Th12),
    _Th14 = xa_be_x64_emit([70, 10, 65496], _Th13),
    _Th15 = xa_be_x64_emit([28, 10, 10], _Th14),
    _Th16 = xa_be_x64_emit([5, "ne", Lcall], _Th15),
    _Th17 = xa_be_x64_emit([0, Lskip], _Th16),
    _Th18 = xa_be_x64_emit_cold([0, Lcall], _Th17),
    _Th19 = xa_be_x64_emit_cold([9, "rt_rem_slot"], _Th18),
    xa_be_x64_emit_cold([7, Lskip], _Th19).

xa_be_x64_emit_alloc_hdr(RDst, Hdr, St) ->
    case al_truthy(xa_be_x64_i32_fits(Hdr)) of
        true -> xa_be_x64_emit([142, RDst, 0, Hdr], St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([4, 11, Hdr], _Th1),
            xa_be_x64_emit([3, RDst, 0, 11], _Th2)
    end.

%% Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
%% batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
xa_be_x64_emit_alloc_const_fast(DstXloc, N, Ntot, Hdr, BatchMemberP, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    RDst = case (Dg >= 0) of
        true -> Dg;
        false -> 0
    end,
    case al_truthy(BatchMemberP) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([1, RDst, 12], _Th1),
            _Th3 = xa_be_x64_emit([11, 12, N], _Th2),
            _Th4 = xa_be_x64_emit_alloc_hdr(RDst, Hdr, _Th3),
            xa_be_x64_store_gpr(DstXloc, RDst, _Th4);
        false ->
            LslowR = xa_be_x64_new_lbl(".Lalslow_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_x64_new_lbl(".Laldon_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St0 = al_cdr(LdoneR),
            St1 = begin
                _Th1_1 = St0,
                _Th2_1 = xa_be_x64_emit([14, 11, 12, Ntot], _Th1_1),
                _Th3_1 = xa_be_x64_emit([22, 11, 13], _Th2_1),
                _Th4_1 = xa_be_x64_emit([5, "a", Lslow], _Th3_1),
                _Th5 = xa_be_x64_emit([1, RDst, 12], _Th4_1),
                xa_be_x64_emit(case (Ntot =:= N) of
    true -> [1, 12, 11];
    false -> [11, 12, N]
end, _Th5)
            end,
            St2 = begin
                _Th1_2 = St1,
                _Th2_2 = xa_be_x64_emit_cold([0, Lslow], _Th1_2),
                _Th3_2 = xa_be_x64_emit_cold([4, 7, Ntot], _Th2_2),
                xa_be_x64_emit_cold([9, "rt_alloc"], _Th3_2)
            end,
            St3 = case (Ntot > N) of
                true -> xa_be_x64_emit_cold([14, 12, 0, N], St2);
                false -> St2
            end,
            St4 = case (RDst =:= 0) of
                true -> St3;
                false -> xa_be_x64_emit_cold([1, RDst, 0], St3)
            end,
            St5 = begin
                _Th1_3 = St4,
                _Th2_3 = xa_be_x64_emit_cold([7, Ldone], _Th1_3),
                _Th3_3 = xa_be_x64_emit([0, Ldone], _Th2_3),
                xa_be_x64_emit_alloc_hdr(RDst, Hdr, _Th3_3)
            end,
            xa_be_x64_store_gpr(DstXloc, RDst, St5)
    end.

%% Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
%% cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
xa_be_x64_emit_alloc(DstXloc, Args, Attrs, FillP, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    OpSz = al_nth(0, Args),
    OpHdr = al_nth(1, Args),
    SzImmP = case (xa_air_v_op_tag(OpSz) =:= 'imm-i') of true -> xa_be_x64_i32_fits(xa_air_v_op_arg1(OpSz)); false -> nil end,
    ImmRawSz = case al_truthy(SzImmP) of
        true -> xa_air_v_op_arg1(OpSz);
        false -> 0
    end,
    ImmOob = case al_truthy(SzImmP) of true -> ((ImmRawSz < 0) orelse (ImmRawSz > 536870912)); false -> nil end,
    ImmEffSz = case (al_truthy(SzImmP) andalso (not al_truthy(ImmOob))) of
        true ->
            A = xa_be_x64_align_up(ImmRawSz, 8),
            case (A < 8) of
                true -> 8;
                false -> A
            end;
        false -> 0
    end,
    ConstFastP = case (not al_truthy(FillP)) of true -> case al_truthy(SzImmP) of true -> ((not al_truthy(ImmOob)) andalso (ImmRawSz > 0) andalso (al_mod(ImmRawSz, 8) =:= 0) andalso (xa_air_v_op_tag(OpHdr) =:= 'imm-i')); false -> nil end; false -> nil end,
    case al_truthy(ConstFastP) of
        true ->
            BatchMemberP = xa_be_x64_attr_flag_p(Attrs, "alloc-batch-member"),
            BtH = xa_air_v_get_attr(Attrs, "alloc-batch-total"),
            Ntot = case ((not (BtH =:= nil orelse BtH =:= [])) andalso is_number(al_cdr(BtH)) andalso (al_cdr(BtH) >= ImmEffSz) andalso (al_cdr(BtH) =< 32768)) of
                true -> al_cdr(BtH);
                false -> ImmEffSz
            end,
            xa_be_x64_emit_alloc_const_fast(DstXloc, ImmEffSz, Ntot, xa_air_v_op_arg1(OpHdr), BatchMemberP, St);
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
            LslowR = xa_be_x64_new_lbl(".Lalslow_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_x64_new_lbl(".Laldon_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St0 = al_cdr(LdoneR),
            Tmp0 = xa_be_x64_fr_tmp0(Fr),
            Tmp1 = xa_be_x64_fr_tmp1(Fr),
            Tmp2 = xa_be_x64_fr_tmp2(Fr),
            Tmp3 = xa_be_x64_fr_tmp3(Fr),
            FillStageOff = xa_be_x64_stage_slot_off(Fr, 0),
            FillSlot = case al_truthy(ValFillP) of
                true -> FillStageOff;
                false -> Tmp2
            end,
            St1 = begin
                _Th1 = St0,
                _Th2 = xa_be_x64_load_op_gpr(OpSz, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                _Th3 = xa_be_x64_emit([3, 5, Tmp0, 11], _Th2),
                _Th4 = xa_be_x64_load_op_gpr(OpHdr, 11, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                xa_be_x64_emit([3, 5, Tmp1, 11], _Th4)
            end,
            St2a = case al_truthy(FillP) of
                true ->
                    _Th1_1 = St1,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpFill, 11, LocMap, Vmap, Fr, ValFillP, DataMap, _Th1_1),
                    xa_be_x64_emit([3, 5, FillSlot, 11], _Th2_1);
                false -> St1
            end,
            St2 = begin
                _Th1_2 = St2a,
                _Th2_2 = xa_be_x64_emit([2, 0, 5, Tmp0], _Th1_2),
                xa_be_x64_emit([2, 1, 5, Tmp1], _Th2_2)
            end,
            St3 = case al_truthy(ImmOob) of
                true -> xa_be_x64_emit([7, Lslow], St2);
                false -> case al_truthy(SzImmP) of
                    true -> _Th1_3 = St2,
                    _Th2_3 = xa_be_x64_emit([4, 11, ImmEffSz], _Th1_3),
                    _Th3_1 = xa_be_x64_emit([3, 5, Tmp0, 11], _Th2_3),
                    xa_be_x64_emit([14, 11, 12, ImmEffSz], _Th3_1);
                    false -> LnzR = xa_be_x64_new_lbl(".Laln0_", St2),
                    Lnz = al_car(LnzR),
                    _Th1_4 = al_cdr(LnzR),
                    _Th2_4 = xa_be_x64_emit([10, 0, 536870912], _Th1_4),
                    _Th3_2 = xa_be_x64_emit([5, "a", Lslow], _Th2_4),
                    _Th4_1 = xa_be_x64_emit([10, 0, 0], _Th3_2),
                    _Th5 = xa_be_x64_emit([5, "g", Lnz], _Th4_1),
                    _Th6 = xa_be_x64_emit([4, 0, 8], _Th5),
                    _Th7 = xa_be_x64_emit([0, Lnz], _Th6),
                    _Th8 = xa_be_x64_emit([11, 0, 7], _Th7),
                    _Th9 = xa_be_x64_emit([31, 0, -8], _Th8),
                    _Th10 = xa_be_x64_emit([3, 5, Tmp0, 0], _Th9),
                    _Th11 = xa_be_x64_emit([1, 11, 12], _Th10),
                    xa_be_x64_emit([23, 11, 0], _Th11)
                end
            end,
            St4 = case al_truthy(ImmOob) of
                true -> St3;
                false ->
                    _Th1_5 = St3,
                    _Th2_5 = xa_be_x64_emit([22, 11, 13], _Th1_5),
                    _Th3_3 = xa_be_x64_emit([5, "a", Lslow], _Th2_5),
                    _Th4_2 = xa_be_x64_emit([1, 0, 12], _Th3_3),
                    _Th5_1 = xa_be_x64_emit([1, 12, 11], _Th4_2),
                    xa_be_x64_emit([3, 0, 0, 1], _Th5_1)
            end,
            St5 = begin
                _Th1_6 = St4,
                _Th2_6 = xa_be_x64_emit_cold([0, Lslow], _Th1_6),
                _Th3_4 = xa_be_x64_emit_cold([2, 7, 5, Tmp0], _Th2_6),
                _Th4_3 = xa_be_x64_emit_cold([9, "rt_alloc"], _Th3_4),
                _Th5_2 = xa_be_x64_emit_cold([2, 1, 5, Tmp1], _Th4_3),
                _Th6_1 = xa_be_x64_emit_cold([3, 0, 0, 1], _Th5_2),
                xa_be_x64_emit_cold([7, Ldone], _Th6_1)
            end,
            St6 = xa_be_x64_emit([0, Ldone], St5),
            case (not al_truthy(FillP)) of
                true -> xa_be_x64_store_gpr(DstXloc, 0, St6);
                false ->
                    LloopR = xa_be_x64_new_lbl(".Lalfill_", St6),
                    Lloop = al_car(LloopR),
                    LfendR = xa_be_x64_new_lbl(".Lalfdn_", al_cdr(LloopR)),
                    Lfend = al_car(LfendR),
                    St7 = begin
                        _Th1_7 = al_cdr(LfendR),
                        _Th2_7 = xa_be_x64_emit([2, 1, 5, Tmp0], _Th1_7),
                        _Th3_5 = xa_be_x64_emit([2, 2, 5, FillSlot], _Th2_7),
                        _Th4_4 = xa_be_x64_emit([14, 8, 0, 8], _Th3_5),
                        _Th5_3 = xa_be_x64_emit([1, 9, 0], _Th4_4),
                        _Th6_2 = xa_be_x64_emit([23, 9, 1], _Th5_3),
                        _Th7_1 = xa_be_x64_emit([0, Lloop], _Th6_2),
                        _Th8_1 = xa_be_x64_emit([22, 8, 9], _Th7_1),
                        _Th9_1 = xa_be_x64_emit([5, "ae", Lfend], _Th8_1),
                        _Th10_1 = xa_be_x64_emit([3, 8, 0, 2], _Th9_1),
                        _Th11_1 = xa_be_x64_emit([11, 8, 8], _Th10_1),
                        _Th12 = xa_be_x64_emit([7, Lloop], _Th11_1),
                        xa_be_x64_emit([0, Lfend], _Th12)
                    end,
                    case ((not al_truthy(ValFillP)) orelse ((xa_air_v_op_tag(OpHdr) =:= 'imm-i') andalso (not al_truthy(xa_air_v_hdr_kind_has_val_p(al_mod(xa_air_v_op_arg1(OpHdr), 256)))))) of
                        true -> xa_be_x64_store_gpr(DstXloc, 0, St7);
                        false ->
                            LwbR = xa_be_x64_new_lbl(".Lalwb_", St7),
                            Lwb = al_car(LwbR),
                            LwbnR = xa_be_x64_new_lbl(".Lalwbn_", al_cdr(LwbR)),
                            Lwbn = al_car(LwbnR),
                            LwbdnR = xa_be_x64_new_lbl(".Lalwbdn_", al_cdr(LwbnR)),
                            Lwbdn = al_car(LwbdnR),
                            LskipR = xa_be_x64_new_lbl(".Lalwbsk_", al_cdr(LwbdnR)),
                            Lskip = al_car(LskipR),
                            WbStart = case ((xa_air_v_op_tag(OpHdr) =:= 'imm-i') andalso (al_mod(xa_air_v_op_arg1(OpHdr), 256) == 104)) of
                                true -> 16;
                                false -> 8
                            end,
                            St8 = begin
                                _Th1_8 = al_cdr(LskipR),
                                _Th2_8 = xa_be_x64_emit([1, 11, 2], _Th1_8),
                                _Th3_6 = xa_be_x64_emit([31, 11, 7], _Th2_8),
                                _Th4_5 = xa_be_x64_emit([5, "e", Lskip], _Th3_6),
                                _Th5_4 = xa_be_x64_emit([10, 11, 7], _Th4_5),
                                _Th6_3 = xa_be_x64_emit([5, "e", Lskip], _Th5_4),
                                _Th7_2 = xa_be_x64_emit([70, 8, 16], _Th6_3),
                                _Th8_2 = xa_be_x64_emit([1, 11, 0], _Th7_2),
                                _Th9_2 = xa_be_x64_emit([24, 11, 8], _Th8_2),
                                _Th10_2 = xa_be_x64_emit([70, 8, 32], _Th9_2),
                                _Th11_2 = xa_be_x64_emit([22, 11, 8], _Th10_2),
                                _Th12_1 = xa_be_x64_emit([5, "ae", Lwb], _Th11_2),
                                _Th13 = xa_be_x64_emit([70, 11, 65496], _Th12_1),
                                _Th14 = xa_be_x64_emit([28, 11, 11], _Th13),
                                _Th15 = xa_be_x64_emit([5, "ne", Lwb], _Th14),
                                _Th16 = xa_be_x64_emit([7, Lskip], _Th15),
                                _Th17 = xa_be_x64_emit([0, Lwb], _Th16),
                                _Th18 = xa_be_x64_emit([3, 5, Tmp1, 0], _Th17),
                                _Th19 = xa_be_x64_emit([14, 8, 0, WbStart], _Th18),
                                _Th20 = xa_be_x64_emit([3, 5, Tmp2, 8], _Th19),
                                _Th21 = xa_be_x64_emit([3, 5, Tmp3, 9], _Th20),
                                _Th22 = xa_be_x64_emit([0, Lwbn], _Th21),
                                _Th23 = xa_be_x64_emit([2, 8, 5, Tmp2], _Th22),
                                _Th24 = xa_be_x64_emit([2, 9, 5, Tmp3], _Th23),
                                _Th25 = xa_be_x64_emit([22, 8, 9], _Th24),
                                _Th26 = xa_be_x64_emit([5, "ae", Lwbdn], _Th25),
                                _Th27 = xa_be_x64_emit([1, 7, 8], _Th26),
                                _Th28 = xa_be_x64_emit([2, 6, 5, FillStageOff], _Th27),
                                _Th29 = xa_be_x64_emit([9, "rt_rem_slot"], _Th28),
                                _Th30 = xa_be_x64_emit([2, 8, 5, Tmp2], _Th29),
                                _Th31 = xa_be_x64_emit([11, 8, 8], _Th30),
                                _Th32 = xa_be_x64_emit([3, 5, Tmp2, 8], _Th31),
                                _Th33 = xa_be_x64_emit([7, Lwbn], _Th32),
                                _Th34 = xa_be_x64_emit([0, Lwbdn], _Th33),
                                _Th35 = xa_be_x64_emit([2, 0, 5, Tmp1], _Th34),
                                _Th36 = xa_be_x64_emit([0, Lskip], _Th35),
                                _Th37 = xa_be_x64_emit([4, 11, 7], _Th36),
                                xa_be_x64_emit([3, 5, FillStageOff, 11], _Th37)
                            end,
                            xa_be_x64_store_gpr(DstXloc, 0, St8)
                    end
            end
    end.

%% Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
xa_be_x64_emit_fill_clo_env(Envs, Idx, Fr, St) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> St;
        false ->
            CloOff = xa_be_x64_stage_slot_off(Fr, 0),
            EnvOff = xa_be_x64_stage_slot_off(Fr, al_wrap((Idx + 1))),
            SlotOff = al_wrap((36 + al_wrap((8 * Idx)))),
            xa_be_x64_emit_fill_clo_env(al_cdr(Envs), al_wrap((Idx + 1)), Fr, begin
    _Th1 = St,
    _Th2 = xa_be_x64_emit([2, 7, 5, CloOff], _Th1),
    _Th3 = xa_be_x64_emit([14, 7, 7, SlotOff], _Th2),
    _Th4 = xa_be_x64_emit([2, 6, 5, EnvOff], _Th3),
    xa_be_x64_emit([9, "rt_rem_slot"], _Th4)
end)
    end.

%% Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
xa_be_x64_stage_args_loop(Args, Idx, BaseSlot, LocMap, Vmap, Fr, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false ->
            Off = xa_be_x64_gc_slot_off(al_wrap((BaseSlot + Idx))),
            xa_be_x64_stage_args_loop(al_cdr(Args), al_wrap((Idx + 1)), BaseSlot, LocMap, Vmap, Fr, DataMap, xa_be_x64_move_op_to_xloc([mem | Off], al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St))
    end.

%% Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
xa_be_x64_stage_argv_loop(Args, J, Argc, Fr, LocMap, Vmap, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false ->
            Off = xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(Fr) + al_wrap((al_wrap((Argc - 1)) - J))))),
            xa_be_x64_stage_argv_loop(al_cdr(Args), al_wrap((J + 1)), Argc, Fr, LocMap, Vmap, DataMap, xa_be_x64_move_op_to_xloc([mem | Off], al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St))
    end.

%% Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
xa_be_x64_scrub_stage_slots(Cnt, Fr, St) ->
    case (Cnt =< 0) of
        true -> St;
        false -> case (Cnt =:= 1) of
            true -> xa_be_x64_emit([142, 5, xa_be_x64_stage_slot_off(Fr, 0), 7], St);
            false -> St1 = xa_be_x64_emit([4, 11, 7], St),
            xa_be_x64_scrub_stage_slots_loop(0, Cnt, Fr, St1)
        end
    end.

%% Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
xa_be_x64_scrub_stage_slots_loop(Idx, Cnt, Fr, St) ->
    case (Idx >= Cnt) of
        true -> St;
        false ->
            Off = xa_be_x64_stage_slot_off(Fr, Idx),
            xa_be_x64_scrub_stage_slots_loop(al_wrap((Idx + 1)), Cnt, Fr, xa_be_x64_emit([3, 5, Off, 11], St))
    end.

%% Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
%% allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
xa_be_x64_emit_clo_new(DstXloc, Args, FnLblMap, LocMap, Vmap, Fr, DataMap, St) ->
    Fname = xa_air_v_callee_name(Args),
    Envs = al_cdr(Args),
    Nenv = xa_list_len(Envs),
    case (Nenv =:= 0) of
        true ->
            Clbl = xa_be_x64_clo_lbl(Fname, FnLblMap),
            case (Clbl =:= nil orelse Clbl =:= []) of
                true -> error(("Unknown builtin closure: " ++ Fname));
                false ->
                    RD = case (xa_be_x64_op_gpr_id(DstXloc) >= 0) of
                        true -> xa_be_x64_op_gpr_id(DstXloc);
                        false -> 11
                    end,
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([15, RD, Clbl], _Th1),
                    _Th3 = xa_be_x64_emit([11, RD, 4], _Th2),
                    xa_be_x64_store_gpr(DstXloc, RD, _Th3)
            end;
        false ->
            Flbl = xa_be_x64_fn_lbl(Fname, FnLblMap),
            Fh = case (FnLblMap =:= nil orelse FnLblMap =:= []) of
                true -> nil;
                false -> maps:get(Fname, FnLblMap, nil)
            end,
            Arity = case (Fh =:= nil orelse Fh =:= []) of
                true -> 0;
                false -> al_nth(2, Fh)
            end,
            CloOff = xa_be_x64_stage_slot_off(Fr, 0),
            St1 = xa_be_x64_stage_args_loop(Envs, 1, xa_be_x64_fr_stage_start(Fr), LocMap, Vmap, Fr, DataMap, St),
            _Th1_2 = begin
                _Th1_1 = St1,
                _Th2_1 = xa_be_x64_emit([15, 7, Flbl], _Th1_1),
                _Th3_1 = xa_be_x64_emit([4, 6, Arity], _Th2_1),
                _Th4 = xa_be_x64_emit([4, 2, Nenv], _Th3_1),
                _Th5 = xa_be_x64_emit([4, 1, 7], _Th4),
                _Th6 = xa_be_x64_emit([9, "rt_alloc_clo"], _Th5),
                xa_be_x64_emit([3, 5, CloOff, 0], _Th6)
            end,
            _Th2_2 = xa_be_x64_emit_fill_clo_env(Envs, 0, Fr, _Th1_2),
            _Th3_2 = xa_be_x64_load_gpr([mem | CloOff], 0, _Th2_2),
            _Th4_1 = xa_be_x64_scrub_stage_slots(al_wrap((1 + Nenv)), Fr, _Th3_2),
            xa_be_x64_store_gpr(DstXloc, 0, _Th4_1)
    end.

%% Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
xa_be_x64_split_call_args(Args, Gidx, Fidx, Eidx, Vmap, Valtbl, LocMap, RegPairs, ImmRegs, Extras) ->
    case (Args =:= nil orelse Args =:= []) of
        true ->
            case (Eidx > 1024) of
                true -> error(("x64 call extra-args overflow: max 1024 qwords, got " ++ al_str(Eidx)));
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
            Targs = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"],
            Tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"],
            case al_truthy(FpOrSimd) of
                true -> case (Fidx < 8) of
                    true -> DstReg = al_nth(Fidx, Tfp),
                    case (Tag =:= var) of
                        true ->
                            Loc0 = maps:get(maps:get(xa_air_v_op_arg1(Op), Vmap, nil), LocMap, nil),
                            Loc = case (al_truthy(SimdP) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                                true -> ['simd-slot', al_nth(1, Loc0)];
                                false -> Loc0
                            end,
                            xa_be_x64_split_call_args(al_cdr(Args), Gidx, al_wrap((Fidx + 1)), Eidx, Vmap, Valtbl, LocMap, [[DstReg | Loc] | RegPairs], ImmRegs, Extras);
                        false -> xa_be_x64_split_call_args(al_cdr(Args), Gidx, al_wrap((Fidx + 1)), Eidx, Vmap, Valtbl, LocMap, RegPairs, [[DstReg | Op] | ImmRegs], Extras)
                    end;
                    false -> case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk))) of
                        true -> error(("x64 call extra-args overflow at slot " ++ al_str(Eidx)));
                        false -> xa_be_x64_split_call_args(al_cdr(Args), Gidx, al_wrap((Fidx + 1)), al_wrap((Eidx + case al_truthy(SimdP) of
    true -> 2;
    false -> 1
end)), Vmap, Valtbl, LocMap, RegPairs, ImmRegs, [[Eidx, Rk, Op] | Extras])
                    end
                end;
                false -> case (Gidx < 6) of
                    true -> DstReg_1 = al_nth(Gidx, Targs),
                    case (Tag =:= var) of
                        true ->
                            Loc_1 = maps:get(maps:get(xa_air_v_op_arg1(Op), Vmap, nil), LocMap, nil),
                            xa_be_x64_split_call_args(al_cdr(Args), al_wrap((Gidx + 1)), Fidx, Eidx, Vmap, Valtbl, LocMap, [[DstReg_1 | Loc_1] | RegPairs], ImmRegs, Extras);
                        false -> xa_be_x64_split_call_args(al_cdr(Args), al_wrap((Gidx + 1)), Fidx, Eidx, Vmap, Valtbl, LocMap, RegPairs, [[DstReg_1 | Op] | ImmRegs], Extras)
                    end;
                    false -> case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, gpr))) of
                        true -> error(("x64 call extra-args overflow at slot " ++ al_str(Eidx)));
                        false -> xa_be_x64_split_call_args(al_cdr(Args), al_wrap((Gidx + 1)), Fidx, al_wrap((Eidx + 1)), Vmap, Valtbl, LocMap, RegPairs, ImmRegs, [[Eidx, gpr, Op] | Extras])
                    end
                end
            end
    end.

%% Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
xa_be_x64_store_extra_call_args(Extras, NQwords, LocMap, Vmap, Fr, DataMap, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_store_extra_call_args_loop(Extras, 0, 0, LocMap, Vmap, Fr, DataMap, _Th1),
            xa_be_x64_emit([150, 200, NQwords], _Th2)
    end.

%% Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
xa_be_x64_store_extra_call_args_loop(Extras, T0, Tmp0, LocMap, Vmap, Fr, DataMap, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            It = al_car(Extras),
            Eidx = al_nth(0, It),
            Rk = al_nth(1, It),
            _Chk = case al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk)) of
                true -> nil;
                false -> error(("x64 call extra-args overflow at slot " ++ al_str(Eidx)))
            end,
            Op = al_nth(2, It),
            Off = al_wrap((512 + al_wrap((8 * Eidx)))),
            St1 = case (Rk =:= simd) of
                true -> Tx = xa_be_x64_pick_xmm_temp(nil),
                Tmp1 = xa_be_x64_fr_tmp1(Fr),
                _Th1 = St,
                _Th2 = xa_be_x64_emit([98, 5, Tmp1, Tx], _Th1),
                _Th3 = xa_be_x64_load_op_xmm(Op, Tx, LocMap, Vmap, Fr, DataMap, _Th2),
                _Th4 = xa_be_x64_emit([70, 11, 0], _Th3),
                _Th5 = xa_be_x64_emit([98, 11, Off, Tx], _Th4),
                xa_be_x64_emit([97, Tx, 5, Tmp1], _Th5);
                false -> case (Rk =:= fp) of
                    true -> VVarP = (xa_air_v_op_tag(Op) =:= var),
                    Vxloc = case al_truthy(VVarP) of
                        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr);
                        false -> nil
                    end,
                    Vx = case al_truthy(VVarP) of
                        true -> xa_be_x64_op_xmm_id(Vxloc);
                        false -> -1
                    end,
                    case (Vx >= 0) of
                        true ->
                            _Th1_1 = St,
                            _Th2_1 = xa_be_x64_emit([80, 11, Vx], _Th1_1),
                            xa_be_x64_emit([71, Off, 11], _Th2_1);
                        false ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_load_op_gpr(Op, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                            xa_be_x64_emit([71, Off, 11], _Th2_2)
                    end;
                    false -> VVarP_1 = (xa_air_v_op_tag(Op) =:= var),
                    Vg = case al_truthy(VVarP_1) of
                        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr));
                        false -> -1
                    end,
                    case (Vg >= 0) of
                        true -> xa_be_x64_emit([71, Off, Vg], St);
                        false ->
                            Imm32 = xa_be_x64_const_i32_if_ok(Op, nil, DataMap),
                            case (not (Imm32 =:= nil orelse Imm32 =:= [])) of
                                true -> xa_be_x64_emit([150, Off, Imm32], St);
                                false ->
                                    _Th1_3 = St,
                                    _Th2_3 = xa_be_x64_load_op_gpr(Op, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                                    xa_be_x64_emit([71, Off, 11], _Th2_3)
                            end
                    end
                end
            end,
            xa_be_x64_store_extra_call_args_loop(al_cdr(Extras), T0, Tmp0, LocMap, Vmap, Fr, DataMap, St1)
    end.

%% Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
xa_be_x64_load_imm_call_args(ImmRegs, LocMap, Vmap, Fr, DataMap, St) ->
    case (ImmRegs =:= nil orelse ImmRegs =:= []) of
        true -> St;
        false ->
            It = al_car(ImmRegs),
            Rname = al_car(It),
            Op = al_cdr(It),
            Gid = xa_be_x64_gpr_id(Rname),
            case (Gid >= 0) of
                true -> xa_be_x64_load_imm_call_args(al_cdr(ImmRegs), LocMap, Vmap, Fr, DataMap, xa_be_x64_load_const_reg(Op, Gid, nil, DataMap, St));
                false ->
                    Xid = xa_be_x64_xmm_id(Rname),
                    xa_be_x64_load_imm_call_args(al_cdr(ImmRegs), LocMap, Vmap, Fr, DataMap, xa_be_x64_load_op_xmm(Op, Xid, LocMap, Vmap, Fr, DataMap, St))
            end
    end.

%% Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
%% cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
xa_be_x64_emit_fixed_args_setup(Args, ExtraPairs, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Sp = xa_be_x64_split_call_args(Args, 0, 0, 0, Vmap, Valtbl, LocMap, nil, nil, nil),
    RegPairs = xa_append_fast(al_nth(0, Sp), ExtraPairs),
    ImmRegs = al_nth(1, Sp),
    Extras = al_nth(2, Sp),
    NQwords = al_nth(3, Sp),
    St1 = xa_be_x64_store_extra_call_args(Extras, NQwords, LocMap, Vmap, Fr, DataMap, St),
    Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(RegPairs, "r11")
    end,
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> error(("Call parcopy error: " ++ al_nth(1, Movs)));
        false ->
            _Th1 = St1,
            _Th2 = xa_be_x64_emit_parcopy_movs(Movs, Fr, _Th1),
            xa_be_x64_load_imm_call_args(ImmRegs, LocMap, Vmap, Fr, DataMap, _Th2)
    end.

%% Receive 1 or multiple return values into dsts
%% Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
xa_be_x64_mv_reg_for_idx(I) ->
    case I of
        0 -> "rax";
        1 -> "rdx";
        2 -> "rcx";
        3 -> "r8";
        _ -> nil
    end.

%% Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
xa_be_x64_emit_recv_fill_nil_xlocs(Xlocs, Lives, St) ->
    case ((Xlocs =:= nil orelse Xlocs =:= []) orelse (Lives =:= nil orelse Lives =:= [])) of
        true -> St;
        false ->
            xa_be_x64_emit_recv_fill_nil_xlocs(al_cdr(Xlocs), al_cdr(Lives), case al_truthy(al_car(Lives)) of
    true -> xa_be_x64_store_const_xloc(al_car(Xlocs), ['imm-nil'], nil, nil, St);
    false -> St
end)
    end.

%% Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
xa_be_x64_mv_build_parcopy_123(RawLocs, Lives, Idx, Acc) ->
    case ((RawLocs =:= nil orelse RawLocs =:= []) orelse (Lives =:= nil orelse Lives =:= []) orelse (Idx >= 4)) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(al_car(Lives)) of
            true -> xa_be_x64_mv_build_parcopy_123(al_cdr(RawLocs), al_cdr(Lives), al_wrap((Idx + 1)), [[al_car(RawLocs) | xa_be_x64_mv_reg_for_idx(Idx)] | Acc]);
            false -> xa_be_x64_mv_build_parcopy_123(al_cdr(RawLocs), al_cdr(Lives), al_wrap((Idx + 1)), Acc)
        end
    end.

%% Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
xa_be_x64_mv_off_ok_p(Idx) ->
    (al_wrap((232 + al_wrap((8 * al_wrap((Idx - 4)))))) < 264).

%% Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
xa_be_x64_fp_ret_count_ok_p(N) ->
    (N =< 8).

%% Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
xa_be_x64_emit_recv_mv_extra_4plus(Xlocs, Lives, Idx, Fr, St) ->
    case ((Xlocs =:= nil orelse Xlocs =:= []) orelse (Lives =:= nil orelse Lives =:= [])) of
        true -> St;
        false -> case (not al_truthy(xa_be_x64_mv_off_ok_p(Idx))) of
            true -> error(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
            false -> case (not al_truthy(al_car(Lives))) of
                true -> xa_be_x64_emit_recv_mv_extra_4plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), Fr, St);
                false -> Xloc = al_car(Xlocs),
                Tmp1 = xa_be_x64_fr_tmp1(Fr),
                GsOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 4)))))),
                LnilR = xa_be_x64_new_lbl(".Lmv4n_", St),
                Lnil = al_car(LnilR),
                LdoneR = xa_be_x64_new_lbl(".Lmv4d_", al_cdr(LnilR)),
                Ldone = al_car(LdoneR),
                St1 = begin
                    _Th1 = al_cdr(LdoneR),
                    _Th2 = xa_be_x64_emit([2, 11, 5, Tmp1], _Th1),
                    _Th3 = xa_be_x64_emit([10, 11, Idx], _Th2),
                    xa_be_x64_emit([5, "le", Lnil], _Th3)
                end,
                St2 = case (al_car(Xloc) =:= gpr) of
                    true -> xa_be_x64_emit([70, al_cdr(Xloc), GsOff], St1);
                    false ->
                        _Th1_1 = St1,
                        _Th2_1 = xa_be_x64_emit([70, 11, GsOff], _Th1_1),
                        xa_be_x64_store_gpr(Xloc, 11, _Th2_1)
                end,
                St3 = begin
                    _Th1_2 = St2,
                    _Th2_2 = xa_be_x64_emit([7, Ldone], _Th1_2),
                    _Th3_1 = xa_be_x64_emit([0, Lnil], _Th2_2),
                    _Th4 = xa_be_x64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, _Th3_1),
                    xa_be_x64_emit([0, Ldone], _Th4)
                end,
                xa_be_x64_emit_recv_mv_extra_4plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), Fr, St3)
            end
        end
    end.

%% Advance past the first n elements of a list (used to slice return destinations 4+).
xa_be_x64_drop_first_n(Xs, N) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> Xs;
        false -> xa_be_x64_drop_first_n(al_cdr(Xs), al_wrap((N - 1)))
    end.

%% Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
%% Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
xa_be_x64_emit_mv_gpr_recv_core(RaLocs, Xlocs, LiveFlags, Fr, SkipClearMarkerP, St) ->
    N = xa_list_len(Xlocs),
    LsngR = xa_be_x64_new_lbl(".Lmvsng_", St),
    Lsng = al_car(LsngR),
    LdoneR = xa_be_x64_new_lbl(".Lmvdon_", al_cdr(LsngR)),
    Ldone = al_car(LdoneR),
    Xloc0 = al_car(Xlocs),
    Live0 = al_car(LiveFlags),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Pairs123 = xa_be_x64_mv_build_parcopy_123(al_cdr(RaLocs), al_cdr(LiveFlags), 1, nil),
    Movs123 = case (Pairs123 =:= nil orelse Pairs123 =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(Pairs123, "r11")
    end,
    St0 = al_cdr(LdoneR),
    St1 = begin
        _Th1 = St0,
        _Th2 = xa_be_x64_emit([70, 11, 224], _Th1),
        _Th3 = xa_be_x64_emit([22, 11, 4], _Th2),
        _Th4 = xa_be_x64_emit([5, "ne", Lsng], _Th3),
        _Th5 = xa_be_x64_emit([3, 5, Tmp0, 0], _Th4),
        _Th6 = xa_be_x64_emit([70, 11, 216], _Th5),
        _Th7 = xa_be_x64_emit([3, 5, Tmp1, 11], _Th6),
        _Th8 = xa_be_x64_emit([4, 0, 7], _Th7),
        _Th9 = xa_be_x64_emit([10, 11, 1], _Th8),
        xa_be_x64_emit([76, "le", 2, 0], _Th9)
    end,
    St2 = case (N >= 3) of
        true ->
            _Th1_1 = St1,
            _Th2_1 = xa_be_x64_emit([10, 11, 2], _Th1_1),
            xa_be_x64_emit([76, "le", 1, 0], _Th2_1);
        false -> St1
    end,
    St3 = case (N >= 4) of
        true ->
            _Th1_2 = St2,
            _Th2_2 = xa_be_x64_emit([10, 11, 3], _Th1_2),
            xa_be_x64_emit([76, "le", 8, 0], _Th2_2);
        false -> St2
    end,
    St4 = case ((is_list(Movs123) andalso Movs123 =/= []) andalso (al_car(Movs123) =:= err)) of
        true -> error(("MV recv parcopy error: " ++ al_nth(1, Movs123)));
        false -> xa_be_x64_emit_parcopy_movs(Movs123, Fr, St3)
    end,
    Rest4 = xa_be_x64_drop_first_n(Xlocs, 4),
    Rest4L = xa_be_x64_drop_first_n(LiveFlags, 4),
    St4b = xa_be_x64_emit_recv_mv_extra_4plus(Rest4, Rest4L, 4, Fr, St4),
    St4c = case al_truthy(Live0) of
        true ->
            _Th1_3 = St4b,
            _Th2_3 = xa_be_x64_emit([2, 11, 5, Tmp0], _Th1_3),
            xa_be_x64_store_gpr(Xloc0, 11, _Th2_3);
        false -> St4b
    end,
    St4d = begin
        _Th1_4 = St4c,
        _Th2_4 = xa_be_x64_emit([7, Ldone], _Th1_4),
        xa_be_x64_emit([0, Lsng], _Th2_4)
    end,
    St4e = case al_truthy(Live0) of
        true -> xa_be_x64_store_gpr(Xloc0, 0, St4d);
        false -> St4d
    end,
    St5 = begin
        _Th1_5 = St4e,
        _Th2_5 = xa_be_x64_emit_recv_fill_nil_xlocs(al_cdr(Xlocs), al_cdr(LiveFlags), _Th1_5),
        xa_be_x64_emit([0, Ldone], _Th2_5)
    end,
    case al_truthy(SkipClearMarkerP) of
        true -> St5;
        false ->
            _Th1_6 = St5,
            _Th2_6 = xa_be_x64_emit([4, 11, 0], _Th1_6),
            xa_be_x64_emit([71, 224, 11], _Th2_6)
    end.

%% Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
xa_be_x64_vname_live_p(Vname, Vmap, LiveM) ->
    Vid = maps:get(Vname, Vmap, nil),
    ((not (Vid =:= nil orelse Vid =:= [])) andalso maps:is_key(Vid, LiveM)).

%% Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
xa_be_x64_split_recv_dsts(Dsts, LocMap, Vmap, Fr, Fidx, GprRa, GprXl, GprLive, FpPairs) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [lists:reverse(GprRa), lists:reverse(GprXl), lists:reverse(GprLive), lists:reverse(FpPairs)];
        false ->
            D = al_car(Dsts),
            Dname = xa_air_v_dst_name(D),
            Dty = xa_air_v_dst_type(D),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(Dty)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            Vid = maps:get(Dname, Vmap, nil),
            LiveP = maps:is_key(Vid, xa_be_x64_fr_live_m(Fr)),
            Loc0 = maps:get(Vid, LocMap, nil),
            Loc = case ((Rk =:= simd) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                true -> ['simd-slot', al_nth(1, Loc0)];
                false -> Loc0
            end,
            Tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"],
            case al_truthy(FpOrSimd) of
                true ->
                    case (not al_truthy(xa_be_x64_fp_ret_count_ok_p(al_wrap((Fidx + 1))))) of
                        true -> error(("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx " ++ al_str(Fidx)));
                        false ->
                            Np = case al_truthy(LiveP) of
                                true -> [[Loc | al_nth(Fidx, Tfp)] | FpPairs];
                                false -> FpPairs
                            end,
                            xa_be_x64_split_recv_dsts(al_cdr(Dsts), LocMap, Vmap, Fr, al_wrap((Fidx + 1)), GprRa, GprXl, GprLive, Np)
                    end;
                false -> xa_be_x64_split_recv_dsts(al_cdr(Dsts), LocMap, Vmap, Fr, Fidx, [Loc | GprRa], [xa_be_x64_resolve_loc(Loc, Fr) | GprXl], [LiveP | GprLive], FpPairs)
            end
    end.

%% Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> St;
        false ->
            Sp = xa_be_x64_split_recv_dsts(Dsts, LocMap, Vmap, Fr, 0, nil, nil, nil, nil),
            GprRa = al_nth(0, Sp),
            GprXl = al_nth(1, Sp),
            GprLive = al_nth(2, Sp),
            FpPairs = al_nth(3, Sp),
            FpMovs = case (FpPairs =:= nil orelse FpPairs =:= []) of
                true -> nil;
                false -> xa_air_ra_resolve_parcopy(FpPairs, "r11")
            end,
            St1 = case ((is_list(FpMovs) andalso FpMovs =/= []) andalso (al_car(FpMovs) =:= err)) of
                true -> error(("Recv FP parcopy error: " ++ al_nth(1, FpMovs)));
                false -> xa_be_x64_emit_parcopy_movs(FpMovs, Fr, St)
            end,
            Ng = xa_list_len(GprXl),
            case (Ng =:= 0) of
                true -> St1;
                false -> case (Ng =:= 1) of
                    true -> case al_truthy(al_car(GprLive)) of
                        true -> xa_be_x64_store_gpr(al_car(GprXl), 0, St1);
                        false -> St1
                    end;
                    false -> xa_be_x64_emit_mv_gpr_recv_core(GprRa, GprXl, GprLive, Fr, nil, St1)
                end
            end
    end.

%% Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
xa_be_x64_args_all_gpr_p(Args, Valtbl) ->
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
                false -> xa_be_x64_args_all_gpr_p(al_cdr(Args), Valtbl)
            end
    end.

%% Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
%% falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
xa_be_x64_emit_call_clo(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    OpClo = al_car(Args),
    Cargs = al_cdr(Args),
    Argc = xa_list_len(Cargs),
    case ((Argc =< 6) andalso (xa_list_len(Dsts) =< 1) andalso al_truthy(xa_be_x64_args_all_gpr_p(Cargs, Valtbl))) of
        true ->
            LslowR = xa_be_x64_new_lbl(".Lccslw_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_x64_new_lbl(".Lccdn_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St0 = al_cdr(LdoneR),
            St1 = begin
                _Th1 = St0,
                _Th2 = xa_be_x64_load_op_gpr(OpClo, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                _Th3 = xa_be_x64_emit([31, 11, 7], _Th2),
                _Th4 = xa_be_x64_emit([10, 11, 4], _Th3),
                _Th5 = xa_be_x64_emit([5, "ne", Lslow], _Th4),
                _Th6 = xa_be_x64_load_op_gpr(OpClo, 11, LocMap, Vmap, Fr, nil, DataMap, _Th5),
                _Th7 = xa_be_x64_emit([2, 11, 11, 12], _Th6),
                _Th8 = xa_be_x64_emit([10, 11, Argc], _Th7),
                xa_be_x64_emit([5, "ne", Lslow], _Th8)
            end,
            CloPair = case (xa_air_v_op_tag(OpClo) =:= var) of
                true -> [["r10" | maps:get(maps:get(xa_air_v_op_arg1(OpClo), Vmap, nil), LocMap, nil)]];
                false -> nil
            end,
            St2 = xa_be_x64_emit_fixed_args_setup(Cargs, CloPair, Valtbl, LocMap, Vmap, Fr, DataMap, St1),
            St3 = case (xa_air_v_op_tag(OpClo) =:= var) of
                true -> St2;
                false -> xa_be_x64_load_op_gpr(OpClo, 10, LocMap, Vmap, Fr, nil, DataMap, St2)
            end,
            St4 = begin
                _Th1_1 = St3,
                _Th2_1 = xa_be_x64_emit([2, 11, 10, 4], _Th1_1),
                _Th3_1 = xa_be_x64_emit([59, 11], _Th2_1),
                xa_be_x64_emit([0, Ldone], _Th3_1)
            end,
            St5a = xa_be_x64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, [[[0, Lslow] | al_nth(1, St4)], al_nth(0, St4), al_nth(2, St4)]),
            St5b = begin
                _Th1_2 = St5a,
                _Th2_2 = xa_be_x64_load_op_gpr(OpClo, 7, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                _Th3_2 = xa_be_x64_emit([4, 6, Argc], _Th2_2),
                _Th4_1 = xa_be_x64_emit(case (Argc =:= 0) of
    true -> [4, 2, 0];
    false -> [14, 2, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
end, _Th3_2),
                _Th5_1 = xa_be_x64_emit([9, "rt_call_clo"], _Th4_1),
                _Th6_1 = xa_be_x64_scrub_stage_slots(Argc, Fr, _Th5_1),
                xa_be_x64_emit([7, Ldone], _Th6_1)
            end,
            St5 = [al_nth(1, St5b), al_nth(0, St5b), al_nth(2, St5b)],
            xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St5);
        false ->
            St0_1 = case (xa_list_len(Dsts) > 1) of
                true -> xa_be_x64_emit([150, 224, 0], St);
                false -> St
            end,
            St1_1 = xa_be_x64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, St0_1),
            St2_1 = xa_be_x64_load_op_gpr(OpClo, 7, LocMap, Vmap, Fr, nil, DataMap, St1_1),
            _Th1_4 = begin
                _Th1_3 = St2_1,
                _Th2_3 = xa_be_x64_emit([4, 6, Argc], _Th1_3),
                _Th3_3 = xa_be_x64_emit(case (Argc =:= 0) of
    true -> [4, 2, 0];
    false -> [14, 2, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
end, _Th2_3),
                xa_be_x64_emit([9, "rt_call_clo"], _Th3_3)
            end,
            _Th2_4 = xa_be_x64_scrub_stage_slots(Argc, Fr, _Th1_4),
            xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, _Th2_4)
    end.

%% Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
xa_be_x64_emit_call_rt(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    RtName = xa_air_v_callee_name(Args),
    Cargs = al_cdr(Args),
    VarP = xa_be_x64_rt_variadic_p(RtName),
    St0 = case (xa_list_len(Dsts) > 1) of
        true -> xa_be_x64_emit([150, 224, 0], St);
        false -> St
    end,
    case al_truthy(VarP) of
        true ->
            Argc = xa_list_len(Cargs),
            St1 = xa_be_x64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, St0),
            _Th1_1 = begin
                _Th1 = St1,
                _Th2 = xa_be_x64_emit([4, 7, Argc], _Th1),
                _Th3 = xa_be_x64_emit(case (Argc =:= 0) of
    true -> [4, 6, 0];
    false -> [14, 6, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
end, _Th2),
                xa_be_x64_emit([9, RtName], _Th3)
            end,
            _Th2_1 = xa_be_x64_scrub_stage_slots(Argc, Fr, _Th1_1),
            xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, _Th2_1);
        false ->
            St1_1 = begin
                _Th1_2 = St0,
                _Th2_2 = xa_be_x64_emit_fixed_args_setup(Cargs, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_2),
                xa_be_x64_emit([9, RtName], _Th2_2)
            end,
            xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St1_1)
    end.

%% Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated.
xa_be_x64_emit_scrub_list(Locs, Fr, St) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> St;
        false ->
            Xloc = xa_be_x64_resolve_loc(al_car(Locs), Fr),
            xa_be_x64_emit_scrub_list(al_cdr(Locs), Fr, xa_be_x64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, St))
    end.

%% Look up the list of GC locations to scrub at a given arena-exit instruction position.
xa_be_x64_find_scrub_locs(AePos, Plan) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Plan)) =:= AePos) of
            true -> al_nth(1, al_car(Plan));
            false -> xa_be_x64_find_scrub_locs(AePos, al_cdr(Plan))
        end
    end.

%% Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations.
xa_be_x64_move_stage_to_dsts(Dsts, Idx, Argc, Fr, LocMap, Vmap, St) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> St;
        false ->
            D = al_car(Dsts),
            Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(D), LocMap, Vmap, Fr),
            St1 = case (Idx < Argc) of
                true -> xa_be_x64_mov_xloc(Xloc, [mem | xa_be_x64_stage_slot_off(Fr, Idx)], Fr, St);
                false -> xa_be_x64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, St)
            end,
            xa_be_x64_move_stage_to_dsts(al_cdr(Dsts), al_wrap((Idx + 1)), Argc, Fr, LocMap, Vmap, St1)
    end.

%% Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi).
xa_be_x64_emit_arena_exit(Dsts, Args, Ipos, RaRes, LocMap, Vmap, Fr, DataMap, St) ->
    Nd = xa_list_len(Dsts),
    Slocs = xa_be_x64_find_scrub_locs(Ipos, xa_air_ra_res_scrub_plan(RaRes)),
    case (Nd =< 1) of
        true ->
            St1 = case (is_list(Args) andalso Args =/= []) of
                true -> xa_be_x64_load_op_gpr(al_car(Args), 7, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> xa_be_x64_emit([4, 7, 7], St)
            end,
            St2 = xa_be_x64_emit_scrub_list(Slocs, Fr, St1),
            St3 = begin
                _Th1 = St2,
                _Th2 = xa_be_x64_emit([4, 11, 0], _Th1),
                _Th3 = xa_be_x64_emit([71, 224, 11], _Th2),
                xa_be_x64_emit([9, "rt_arena_exit"], _Th3)
            end,
            case (Nd =:= 1) of
                true -> xa_be_x64_store_gpr(xa_be_x64_vreg_loc(xa_air_v_dst_name(al_car(Dsts)), LocMap, Vmap, Fr), 0, St3);
                false -> St3
            end;
        false ->
            Argc = xa_list_len(Args),
            _Th1_1 = St,
            _Th2_1 = xa_be_x64_stage_args_loop(Args, 0, xa_be_x64_fr_stage_start(Fr), LocMap, Vmap, Fr, DataMap, _Th1_1),
            _Th3_1 = xa_be_x64_emit_scrub_list(Slocs, Fr, _Th2_1),
            _Th4 = xa_be_x64_emit([9, "rt_arena_exit_mv"], _Th3_1),
            _Th5 = xa_be_x64_move_stage_to_dsts(Dsts, 0, Argc, Fr, LocMap, Vmap, _Th4),
            xa_be_x64_scrub_stage_slots(Argc, Fr, _Th5)
    end.

%% Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
%% thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
xa_be_x64_emit_catch_enter(Args, BlkLblMap, Bmap, St) ->
    Bref = al_car(Args),
    Hbid = maps:get(xa_air_v_op_arg1(Bref), Bmap, nil),
    Hlbl = maps:get(Hbid, BlkLblMap, nil),
    LzR = xa_be_x64_new_lbl(".Lctz_", St),
    Lzer = al_car(LzR),
    LpR = xa_be_x64_new_lbl(".Lctp_", al_cdr(LzR)),
    Lpush = al_car(LpR),
    LeR = xa_be_x64_new_lbl(".Lcte_", al_cdr(LpR)),
    Lerr = al_car(LeR),
    _Th1 = al_cdr(LeR),
    _Th2 = xa_be_x64_emit([70, 1, 208], _Th1),
    _Th3 = xa_be_x64_emit([10, 1, 0], _Th2),
    _Th4 = xa_be_x64_emit([5, "e", Lzer], _Th3),
    _Th5 = xa_be_x64_emit([14, 2, 1, 32], _Th4),
    _Th6 = xa_be_x64_emit([70, 0, 0], _Th5),
    _Th7 = xa_be_x64_emit([11, 0, 63392], _Th6),
    _Th8 = xa_be_x64_emit([22, 2, 0], _Th7),
    _Th9 = xa_be_x64_emit([5, "ae", Lerr], _Th8),
    _Th10 = xa_be_x64_emit_cold([0, Lerr], _Th9),
    _Th11 = xa_be_x64_emit_cold([9, "rt_err_catch_depth"], _Th10),
    _Th12 = xa_be_x64_emit_cold([75], _Th11),
    _Th13 = xa_be_x64_emit([7, Lpush], _Th12),
    _Th14 = xa_be_x64_emit([0, Lzer], _Th13),
    _Th15 = xa_be_x64_emit([70, 2, 0], _Th14),
    _Th16 = xa_be_x64_emit([11, 2, 8704], _Th15),
    _Th17 = xa_be_x64_emit([0, Lpush], _Th16),
    _Th18 = xa_be_x64_emit([3, 2, 0, 1], _Th17),
    _Th19 = xa_be_x64_emit([3, 2, 8, 5], _Th18),
    _Th20 = xa_be_x64_emit([3, 2, 16, 4], _Th19),
    _Th21 = xa_be_x64_emit([15, 0, Hlbl], _Th20),
    _Th22 = xa_be_x64_emit([3, 2, 24, 0], _Th21),
    xa_be_x64_emit([71, 208, 2], _Th22).

%% Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required).
xa_be_x64_emit_clz_clean(DstXloc, OpA, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    RD = case (Dg >= 0) of
        true -> Dg;
        false -> 11
    end,
    LzeroR = xa_be_x64_new_lbl(".Lclz0_", St),
    Lzero = al_car(LzeroR),
    LdnR = xa_be_x64_new_lbl(".Lclzd_", al_cdr(LzeroR)),
    Ldn = al_car(LdnR),
    _Th1 = al_cdr(LdnR),
    _Th2 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    _Th3 = xa_be_x64_emit([28, 11, 11], _Th2),
    _Th4 = xa_be_x64_emit([5, "e", Lzero], _Th3),
    _Th5 = xa_be_x64_emit([139, RD, 11], _Th4),
    _Th6 = xa_be_x64_emit([33, RD, 63], _Th5),
    _Th7 = xa_be_x64_emit([7, Ldn], _Th6),
    _Th8 = xa_be_x64_emit([0, Lzero], _Th7),
    _Th9 = xa_be_x64_emit([4, RD, 64], _Th8),
    _Th10 = xa_be_x64_emit([0, Ldn], _Th9),
    xa_be_x64_store_gpr(DstXloc, RD, _Th10).

%% Load an operand into an XMM register, narrowing f64 immediates to f32 via cvtsd2ss when ety is "f32".
xa_be_x64_load_op_xmm_typed(Op, Ety, Xreg, LocMap, Vmap, Fr, DataMap, St) ->
    St1 = xa_be_x64_load_op_xmm(Op, Xreg, LocMap, Vmap, Fr, DataMap, St),
    case ((Ety =:= "f32") andalso (not (xa_air_v_op_tag(Op) =:= var))) of
        true -> xa_be_x64_emit([117, Xreg, Xreg], St1);
        false -> St1
    end.

%% Float/SIMD binary op helper on XMM (dst = a op b; `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore)
xa_be_x64_emit_xmm_binop_ex(XxOp, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St, Ety, F32CvtP, Simd16P) ->
    Dx = xa_be_x64_op_xmm_id(DstXloc),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    AXloc = case (xa_air_v_op_tag(OpA) =:= var) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bx = case al_truthy(BVarP) of
        true -> xa_be_x64_op_xmm_id(BXloc);
        false -> -1
    end,
    Ax = case (AXloc =:= nil orelse AXloc =:= []) of
        true -> -1;
        false -> xa_be_x64_op_xmm_id(AXloc)
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    LdOp = case (al_truthy(Simd16P) orelse al_truthy(xa_be_x64_fr_has_simd(Fr))) of
        true -> 97;
        false -> 95
    end,
    StOp = case (al_truthy(Simd16P) orelse al_truthy(xa_be_x64_fr_has_simd(Fr))) of
        true -> 98;
        false -> 96
    end,
    ImmBF32 = ((Ety =:= "f32") andalso (not al_truthy(BVarP))),
    RD = case (Dx >= 0) of
        true -> Dx;
        false ->
            xa_be_x64_pick_xmm_temp(case (Bx >= 0) of
    true -> [Bx];
    false -> nil
end)
    end,
    St0 = case (Dx < 0) of
        true -> xa_be_x64_emit([StOp, 5, Tmp0, RD], St);
        false -> St
    end,
    case (al_truthy(F32CvtP) orelse al_truthy(ImmBF32) orelse ((Bx >= 0) andalso (Bx =:= RD) andalso (not (AXloc =:= BXloc)))) of
        true ->
            T1 = xa_be_x64_pick_xmm_temp([RD, case (Ax >= 0) of
    true -> Ax;
    false -> -1
end, case (Bx >= 0) of
    true -> Bx;
    false -> -1
end]),
            S1 = begin
                _Th1 = St0,
                _Th2 = xa_be_x64_emit([StOp, 5, Tmp1, T1], _Th1),
                _Th3 = xa_be_x64_load_op_xmm_typed(OpB, Ety, T1, LocMap, Vmap, Fr, DataMap, _Th2),
                xa_be_x64_load_op_xmm_typed(OpA, Ety, RD, LocMap, Vmap, Fr, DataMap, _Th3)
            end,
            S2 = case al_truthy(F32CvtP) of
                true ->
                    _Th1_1 = S1,
                    _Th2_1 = xa_be_x64_emit([116, RD, RD], _Th1_1),
                    _Th3_1 = xa_be_x64_emit([116, T1, T1], _Th2_1),
                    _Th4 = xa_be_x64_emit([XxOp, RD, T1], _Th3_1),
                    xa_be_x64_emit([117, RD, RD], _Th4);
                false -> xa_be_x64_emit([XxOp, RD, T1], S1)
            end,
            S3 = begin
                _Th1_2 = S2,
                _Th2_2 = xa_be_x64_emit([LdOp, T1, 5, Tmp1], _Th1_2),
                xa_be_x64_store_xmm(DstXloc, RD, Fr, _Th2_2)
            end,
            case (Dx < 0) of
                true -> xa_be_x64_emit([LdOp, RD, 5, Tmp0], S3);
                false -> S3
            end;
        false ->
            St1 = xa_be_x64_load_op_xmm_typed(OpA, Ety, RD, LocMap, Vmap, Fr, DataMap, St0),
            St2 = case (Bx >= 0) of
                true -> xa_be_x64_emit([XxOp, RD, Bx], St1);
                false ->
                    T1_1 = xa_be_x64_pick_xmm_temp([RD]),
                    _Th1_3 = St1,
                    _Th2_3 = xa_be_x64_emit([StOp, 5, Tmp1, T1_1], _Th1_3),
                    _Th3_2 = xa_be_x64_load_op_xmm_typed(OpB, Ety, T1_1, LocMap, Vmap, Fr, DataMap, _Th2_3),
                    _Th4_1 = xa_be_x64_emit([XxOp, RD, T1_1], _Th3_2),
                    xa_be_x64_emit([LdOp, T1_1, 5, Tmp1], _Th4_1)
            end,
            St3 = xa_be_x64_store_xmm(DstXloc, RD, Fr, St2),
            case (Dx < 0) of
                true -> xa_be_x64_emit([LdOp, RD, 5, Tmp0], St3);
                false -> St3
            end
    end.

%% Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
%% without clobbering live XMM vregs, returning the normalized predicate.
xa_be_x64_emit_fcmp_flags(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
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
    SwapP = ((Pred =:= "olt") orelse (Pred =:= "lt") orelse (Pred =:= "ole") orelse (Pred =:= "le") orelse (Pred =:= "ugt") orelse (Pred =:= "uge")),
    Lhs = case al_truthy(SwapP) of
        true -> OpB;
        false -> OpA
    end,
    Rhs = case al_truthy(SwapP) of
        true -> OpA;
        false -> OpB
    end,
    Lx = case (xa_air_v_op_tag(Lhs) =:= var) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Lhs), LocMap, Vmap, Fr));
        false -> -1
    end,
    Rx = case (xa_air_v_op_tag(Rhs) =:= var) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Rhs), LocMap, Vmap, Fr));
        false -> -1
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    NeedTl = case F32P of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (Lx < 0) end,
    NeedTr = case F32P of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> (Rx < 0) end,
    Tl = case (not al_truthy(NeedTl)) of
        true -> Lx;
        false ->
            xa_be_x64_pick_xmm_temp(case (Rx >= 0) of
    true -> [Rx];
    false -> nil
end)
    end,
    Tr = case (not al_truthy(NeedTr)) of
        true -> Rx;
        false ->
            xa_be_x64_pick_xmm_temp([Tl, case (Lx >= 0) of
    true -> Lx;
    false -> -1
end])
    end,
    S0 = case al_truthy(NeedTl) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0, Tl), _Th1),
            xa_be_x64_load_op_xmm_typed(Lhs, case al_truthy(F32P) of
    true -> "f32";
    false -> "f64"
end, Tl, LocMap, Vmap, Fr, DataMap, _Th2);
        false -> St
    end,
    S0b = case al_truthy(F32P) of
        true -> xa_be_x64_emit([116, Tl, Tl], S0);
        false -> S0
    end,
    S1 = case al_truthy(NeedTr) of
        true ->
            _Th1_1 = S0b,
            _Th2_1 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp1, Tr), _Th1_1),
            xa_be_x64_load_op_xmm_typed(Rhs, case al_truthy(F32P) of
    true -> "f32";
    false -> "f64"
end, Tr, LocMap, Vmap, Fr, DataMap, _Th2_1);
        false -> S0b
    end,
    S1b = case al_truthy(F32P) of
        true -> xa_be_x64_emit([116, Tr, Tr], S1);
        false -> S1
    end,
    S2 = xa_be_x64_emit([91, Tl, Tr], S1b),
    S3 = case al_truthy(NeedTr) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tr, 5, Tmp1), S2);
        false -> S2
    end,
    S4 = case al_truthy(NeedTl) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tl, 5, Tmp0), S3);
        false -> S3
    end,
    [Pred | S4].

%% Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR.
xa_be_x64_emit_fcmp(DstXloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Res = xa_be_x64_emit_fcmp_flags(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St),
    Pred = al_car(Res),
    S4 = al_cdr(Res),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    T0 = case (Dg < 0) of
        true -> xa_be_x64_pick_gpr_temp(nil);
        false -> -1
    end,
    Rd2 = case (Dg >= 0) of
        true -> Dg;
        false -> T0
    end,
    S5 = case (Dg < 0) of
        true -> xa_be_x64_emit([3, 5, Tmp0, Rd2], S4);
        false -> S4
    end,
    S6 = case ((Pred =:= "oeq") orelse (Pred =:= "eq")) of
        true -> _Th1 = S5,
        _Th2 = xa_be_x64_emit([140, "e", Rd2], _Th1),
        _Th3 = xa_be_x64_emit([141, Rd2], _Th2),
        _Th4 = xa_be_x64_emit([4, 11, 0], _Th3),
        xa_be_x64_emit([76, "b", Rd2, 11], _Th4);
        false -> case (Pred =:= "ueq") of
            true -> _Th1_1 = S5,
            _Th2_1 = xa_be_x64_emit([140, "e", Rd2], _Th1_1),
            xa_be_x64_emit([141, Rd2], _Th2_1);
            false -> case (Pred =:= "one") of
                true -> _Th1_2 = S5,
                _Th2_2 = xa_be_x64_emit([140, "ne", Rd2], _Th1_2),
                xa_be_x64_emit([141, Rd2], _Th2_2);
                false -> case ((Pred =:= "une") orelse (Pred =:= "ne")) of
                    true -> _Th1_3 = S5,
                    _Th2_3 = xa_be_x64_emit([140, "ne", Rd2], _Th1_3),
                    _Th3_1 = xa_be_x64_emit([141, Rd2], _Th2_3),
                    _Th4_1 = xa_be_x64_emit([4, 11, 1], _Th3_1),
                    xa_be_x64_emit([76, "b", Rd2, 11], _Th4_1);
                    false -> case ((Pred =:= "ult") orelse (Pred =:= "ugt")) of
                        true -> _Th1_4 = S5,
                        _Th2_4 = xa_be_x64_emit([140, "b", Rd2], _Th1_4),
                        xa_be_x64_emit([141, Rd2], _Th2_4);
                        false -> case ((Pred =:= "ule") orelse (Pred =:= "uge")) of
                            true -> _Th1_5 = S5,
                            _Th2_5 = xa_be_x64_emit([140, "be", Rd2], _Th1_5),
                            xa_be_x64_emit([141, Rd2], _Th2_5);
                            false -> case (Pred =:= "ord") of
                                true -> _Th1_6 = S5,
                                _Th2_6 = xa_be_x64_emit([140, "ae", Rd2], _Th1_6),
                                _Th3_2 = xa_be_x64_emit([141, Rd2], _Th2_6),
                                _Th4_2 = xa_be_x64_emit([4, 11, 1], _Th3_2),
                                xa_be_x64_emit([76, "ne", Rd2, 11], _Th4_2);
                                false -> case (Pred =:= "uno") of
                                    true -> _Th1_7 = S5,
                                    _Th2_7 = xa_be_x64_emit([140, "b", Rd2], _Th1_7),
                                    _Th3_3 = xa_be_x64_emit([141, Rd2], _Th2_7),
                                    _Th4_3 = xa_be_x64_emit([4, 11, 0], _Th3_3),
                                    xa_be_x64_emit([76, "ne", Rd2, 11], _Th4_3);
                                    false -> Cc = case ((Pred =:= "ole") orelse (Pred =:= "le") orelse (Pred =:= "oge") orelse (Pred =:= "ge")) of
                                        true -> "ae";
                                        false -> "a"
                                    end,
                                    _Th1_8 = S5,
                                    _Th2_8 = xa_be_x64_emit([140, Cc, Rd2], _Th1_8),
                                    xa_be_x64_emit([141, Rd2], _Th2_8)
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    case (Dg >= 0) of
        true -> S6;
        false ->
            _Th1_9 = S6,
            _Th2_9 = xa_be_x64_store_gpr(DstXloc, Rd2, _Th1_9),
            xa_be_x64_emit([2, Rd2, 5, Tmp0], _Th2_9)
    end.

%% Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
%% OSXSAVE/XGETBV YMM state) returning 0/1.
xa_be_x64_emit_cpuid_bit(Leaf, Subleaf, RegId, Mask, NeedXgetbv, D0Xloc, Fr, St) ->
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    LfailR = xa_be_x64_new_lbl(".Lcpf_", St),
    Lfail = al_car(LfailR),
    LdoneR = xa_be_x64_new_lbl(".Lcpd_", al_cdr(LfailR)),
    Ldone = al_car(LdoneR),
    IsExt = (Leaf >= 2147483648),
    St1 = begin
        _Th1 = al_cdr(LdoneR),
        _Th2 = xa_be_x64_emit([3, 5, Tmp0, 3], _Th1),
        _Th3 = xa_be_x64_emit([4, 0, case al_truthy(IsExt) of
    true -> 2147483648;
    false -> 0
end], _Th2),
        _Th4 = xa_be_x64_emit([103], _Th3),
        _Th5 = xa_be_x64_emit([4, 11, Leaf], _Th4),
        _Th6 = xa_be_x64_emit([22, 0, 11], _Th5),
        xa_be_x64_emit([5, "b", Lfail], _Th6)
    end,
    St2 = case al_truthy(NeedXgetbv) of
        true ->
            _Th1_1 = St1,
            _Th2_1 = xa_be_x64_emit([4, 0, 1], _Th1_1),
            _Th3_1 = xa_be_x64_emit([103], _Th2_1),
            _Th4_1 = xa_be_x64_emit([31, 1, 402653184], _Th3_1),
            _Th5_1 = xa_be_x64_emit([10, 1, 402653184], _Th4_1),
            _Th6_1 = xa_be_x64_emit([5, "ne", Lfail], _Th5_1),
            _Th7 = xa_be_x64_emit([27, 1, 1], _Th6_1),
            _Th8 = xa_be_x64_emit([104], _Th7),
            _Th9 = xa_be_x64_emit([31, 0, 6], _Th8),
            _Th10 = xa_be_x64_emit([10, 0, 6], _Th9),
            xa_be_x64_emit([5, "ne", Lfail], _Th10);
        false -> St1
    end,
    St3 = begin
        _Th1_2 = St2,
        _Th2_2 = xa_be_x64_emit([4, 0, Leaf], _Th1_2),
        _Th3_2 = xa_be_x64_emit([4, 1, Subleaf], _Th2_2),
        _Th4_2 = xa_be_x64_emit([103], _Th3_2),
        _Th5_2 = xa_be_x64_emit([4, 11, Mask], _Th4_2),
        _Th6_2 = xa_be_x64_emit([28, RegId, 11], _Th5_2),
        _Th7_1 = xa_be_x64_emit([5, "e", Lfail], _Th6_2),
        _Th8_1 = xa_be_x64_emit([4, 11, 1], _Th7_1),
        _Th9_1 = xa_be_x64_emit([7, Ldone], _Th8_1),
        _Th10_1 = xa_be_x64_emit([0, Lfail], _Th9_1),
        _Th11 = xa_be_x64_emit([4, 11, 0], _Th10_1),
        _Th12 = xa_be_x64_emit([0, Ldone], _Th11),
        xa_be_x64_emit([2, 3, 5, Tmp0], _Th12)
    end,
    xa_be_x64_store_gpr(D0Xloc, 11, St3).

%% Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt).
xa_be_x64_emit_cpu_has(D0Xloc, Args, Fr, St) ->
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_car(Args);
        false -> nil
    end,
    Raw = case ((not (A0 =:= nil orelse A0 =:= [])) andalso is_list(xa_air_v_op_arg1(A0))) of
        true -> string:lowercase(xa_air_v_op_arg1(A0));
        false -> ""
    end,
    Dg = xa_be_x64_op_gpr_id(D0Xloc),
    case (Raw =:= "sse2") of
        true -> xa_be_x64_emit_cpuid_bit(1, 0, 2, 67108864, nil, D0Xloc, Fr, St);
        false -> case (Raw =:= "sse4.2") of
            true -> xa_be_x64_emit_cpuid_bit(1, 0, 1, 1048576, nil, D0Xloc, Fr, St);
            false -> case (Raw =:= "popcnt") of
                true -> xa_be_x64_emit_cpuid_bit(1, 0, 1, 8388608, nil, D0Xloc, Fr, St);
                false -> case (Raw =:= "fma") of
                    true -> xa_be_x64_emit_cpuid_bit(1, 0, 1, 4096, true, D0Xloc, Fr, St);
                    false -> case (Raw =:= "avx2") of
                        true -> xa_be_x64_emit_cpuid_bit(7, 0, 3, 32, true, D0Xloc, Fr, St);
                        false -> case ((Raw =:= "bmi1") orelse (Raw =:= "tzcnt")) of
                            true -> xa_be_x64_emit_cpuid_bit(7, 0, 3, 8, nil, D0Xloc, Fr, St);
                            false -> case (Raw =:= "bmi2") of
                                true -> xa_be_x64_emit_cpuid_bit(7, 0, 3, 256, nil, D0Xloc, Fr, St);
                                false -> case (Raw =:= "lzcnt") of
                                    true -> xa_be_x64_emit_cpuid_bit(2147483649, 0, 1, 32, nil, D0Xloc, Fr, St);
                                    false -> xa_be_x64_store_const_xloc(D0Xloc, ['imm-i', 0], nil, nil, St)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`).
xa_be_x64_emit_tc_load(DstXloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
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
    IdxImm = case al_truthy(HasIdx) of true -> case (xa_air_v_op_tag(OpIdx) =:= 'imm-i') of true -> xa_be_x64_i32_fits((Off + (8 * xa_air_v_op_arg1(OpIdx)))); false -> nil end; false -> nil end,
    EffOff = case al_truthy(IdxImm) of
        true -> (Off + (8 * xa_air_v_op_arg1(OpIdx)));
        false -> Off
    end,
    case ((not al_truthy(HasIdx)) orelse al_truthy(IdxImm)) of
        true ->
            case al_truthy(xa_air_v_float_type_p(D0Ty)) of
                true ->
                    Dx = xa_be_x64_op_xmm_id(DstXloc),
                    case (Dx >= 0) of
                        true ->
                            _Th1 = St,
                            _Th2 = xa_be_x64_emit([70, 11, EffOff], _Th1),
                            xa_be_x64_emit([79, Dx, 11], _Th2);
                        false ->
                            _Th1_1 = St,
                            _Th2_1 = xa_be_x64_emit([70, 11, EffOff], _Th1_1),
                            xa_be_x64_store_gpr(DstXloc, 11, _Th2_1)
                    end;
                false ->
                    Dg = xa_be_x64_op_gpr_id(DstXloc),
                    case (Dg >= 0) of
                        true -> xa_be_x64_emit([70, Dg, EffOff], St);
                        false ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_emit([70, 11, EffOff], _Th1_2),
                            xa_be_x64_store_gpr(DstXloc, 11, _Th2_2)
                    end
            end;
        false ->
            Dg_1 = xa_be_x64_op_gpr_id(DstXloc),
            Areg = xa_be_x64_pick_gpr_temp(case (Dg_1 >= 0) of
    true -> [Dg_1];
    false -> nil
end),
            T0 = xa_be_x64_pick_gpr_temp(case (Dg_1 >= 0) of
    true -> [Dg_1, Areg];
    false -> [Areg]
end),
            Tmp0 = xa_be_x64_fr_tmp0(Fr),
            Tmp1 = xa_be_x64_fr_tmp1(Fr),
            Mty = case al_truthy(xa_air_v_float_type_p(D0Ty)) of
                true -> "f64";
                false -> "i64"
            end,
            _Th1_3 = St,
            _Th2_3 = xa_be_x64_emit([3, 5, Tmp0, Areg], _Th1_3),
            _Th3 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th2_3),
            _Th4 = xa_be_x64_load_op_gpr(OpIdx, Areg, LocMap, Vmap, Fr, nil, DataMap, _Th3),
            _Th5 = xa_be_x64_emit([34, Areg, 3], _Th4),
            _Th6 = xa_be_x64_emit([70, T0, 0], _Th5),
            _Th7 = xa_be_x64_emit([23, Areg, T0], _Th6),
            _Th8 = xa_be_x64_emit([2, T0, 5, Tmp1], _Th7),
            _Th9 = xa_be_x64_load_from_mem(DstXloc, Mty, Areg, Off, Fr, _Th8),
            xa_be_x64_emit([2, Areg, 5, Tmp0], _Th9)
    end.

xa_be_x64_emit_tc_store_direct(Off, OpV, LocMap, Vmap, Fr, DataMap, St) ->
    VVarP = (xa_air_v_op_tag(OpV) =:= var),
    Vxloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpV), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(Vxloc);
        false -> -1
    end,
    Vx = case al_truthy(VVarP) of
        true -> xa_be_x64_op_xmm_id(Vxloc);
        false -> -1
    end,
    case (Vg >= 0) of
        true -> xa_be_x64_emit([71, Off, Vg], St);
        false -> case (Vx >= 0) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_emit([80, 11, Vx], _Th1),
            xa_be_x64_emit([71, Off, 11], _Th2);
            false -> Imm32 = xa_be_x64_const_i32_if_ok(OpV, nil, DataMap),
            case (not (Imm32 =:= nil orelse Imm32 =:= [])) of
                true -> xa_be_x64_emit([150, Off, Imm32], St);
                false ->
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpV, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_x64_emit([71, Off, 11], _Th2_1)
            end
        end
    end.

%% Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed).
xa_be_x64_emit_tc_store(Args, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    Sname = xa_air_v_tc_slot_name(al_car(Rem)),
    Sinfo = xa_air_tc_slot_info(Sname),
    Off = al_nth(0, Sinfo),
    Nrem = xa_list_len(Rem),
    case (Nrem =:= 2) of
        true -> xa_be_x64_emit_tc_store_direct(Off, al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, St);
        false ->
            OpIdx = al_nth(1, Rem),
            OpV = al_nth(2, Rem),
            IdxImm = case (xa_air_v_op_tag(OpIdx) =:= 'imm-i') of true -> xa_be_x64_i32_fits((Off + (8 * xa_air_v_op_arg1(OpIdx)))); false -> nil end,
            Vg = case (xa_air_v_op_tag(OpV) =:= var) of
                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpV), LocMap, Vmap, Fr));
                false -> -1
            end,
            Mty = case al_truthy(HasTy) of
                true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                false -> "i64"
            end,
            case al_truthy(IdxImm) of
                true -> xa_be_x64_emit_tc_store_direct((Off + (8 * xa_air_v_op_arg1(OpIdx))), OpV, LocMap, Vmap, Fr, DataMap, St);
                false ->
                    Areg = xa_be_x64_pick_gpr_temp(case (Vg >= 0) of
    true -> [Vg];
    false -> nil
end),
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([3, 5, Tmp0, Areg], _Th1),
                    _Th3 = xa_be_x64_load_op_gpr(OpIdx, Areg, LocMap, Vmap, Fr, nil, DataMap, _Th2),
                    _Th4 = xa_be_x64_emit([34, Areg, 3], _Th3),
                    _Th5 = xa_be_x64_emit([70, 11, 0], _Th4),
                    _Th6 = xa_be_x64_emit([23, Areg, 11], _Th5),
                    _Th7 = xa_be_x64_store_to_mem(Mty, Areg, Off, OpV, nil, LocMap, Vmap, Fr, DataMap, _Th6),
                    xa_be_x64_emit([2, Areg, 5, Tmp0], _Th7)
            end
    end.

%% Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation.
xa_be_x64_sub64_mask(Mty) ->
    case ((Mty =:= "b1") orelse (Mty =:= "i8")) of
        true -> 255;
        false -> case (Mty =:= "i16") of
            true -> 65535;
            false -> 4294967295
        end
    end.

%% Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword
xa_be_x64_emit_sub64_atomic(Kind, Mty, Dsts, Args, LocMap, Vmap, Fr, DataMap, St) ->
    OpBase = al_nth(0, Args),
    OpOff = al_nth(1, Args),
    IsCas = (Kind =:= "cas"),
    IsXadd = (Kind =:= "xadd"),
    IsStore = (Kind =:= "store"),
    OpOld = case al_truthy(IsCas) of
        true -> al_nth(2, Args);
        false -> nil
    end,
    OpVal = case al_truthy(IsCas) of
        true -> al_nth(3, Args);
        false -> al_nth(2, Args)
    end,
    Mask = xa_be_x64_sub64_mask(Mty),
    D0Xloc = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(0, Dsts)), LocMap, Vmap, Fr);
        false -> nil
    end,
    D1Xloc = case (al_truthy(IsCas) andalso (xa_list_len(Dsts) >= 2)) of
        true -> xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr);
        false -> nil
    end,
    D0g = case (D0Xloc =:= nil orelse D0Xloc =:= []) of
        true -> -1;
        false -> xa_be_x64_op_gpr_id(D0Xloc)
    end,
    D1g = case (D1Xloc =:= nil orelse D1Xloc =:= []) of
        true -> -1;
        false -> xa_be_x64_op_gpr_id(D1Xloc)
    end,
    SaveRax = ((not (D0g =:= 0)) andalso (not (D1g =:= 0))),
    T0 = xa_be_x64_pick_gpr_temp([0, 1]),
    T1 = xa_be_x64_pick_gpr_temp([0, 1, T0]),
    T2 = xa_be_x64_pick_gpr_temp([0, 1, T0, T1]),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp2 = xa_be_x64_fr_tmp2(Fr),
    Tmp3 = xa_be_x64_fr_tmp3(Fr),
    LloopR = xa_be_x64_new_lbl(".Ls64lp_", St),
    Lloop = al_car(LloopR),
    LfailR = xa_be_x64_new_lbl(".Ls64fl_", al_cdr(LloopR)),
    Lfail = al_car(LfailR),
    LdoneR = xa_be_x64_new_lbl(".Ls64dn_", al_cdr(LfailR)),
    Ldone = al_car(LdoneR),
    S0 = begin
        _Th1 = al_cdr(LdoneR),
        _Th2 = xa_be_x64_emit([18, 1], _Th1),
        _Th3 = xa_be_x64_emit([18, T0], _Th2),
        _Th4 = xa_be_x64_emit([18, T1], _Th3),
        xa_be_x64_emit([18, T2], _Th4)
    end,
    S0b = case al_truthy(SaveRax) of
        true -> xa_be_x64_emit([18, 0], S0);
        false -> S0
    end,
    S1 = begin
        _Th1_1 = S0b,
        _Th2_1 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
        xa_be_x64_emit([3, 5, Tmp1, 11], _Th2_1)
    end,
    S1b = case al_truthy(IsCas) of
        true ->
            _Th1_2 = S1,
            _Th2_2 = xa_be_x64_load_op_gpr(OpOld, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
            xa_be_x64_emit([3, 5, Tmp3, 11], _Th2_2);
        false -> S1
    end,
    S2 = begin
        _Th1_3 = S1b,
        _Th2_3 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_3),
        _Th3_1 = xa_be_x64_emit([1, 1, 11], _Th2_3),
        _Th4_1 = xa_be_x64_emit([31, 1, 7], _Th3_1),
        _Th5 = xa_be_x64_emit([34, 1, 3], _Th4_1),
        _Th6 = xa_be_x64_emit([1, T0, 11], _Th5),
        _Th7 = xa_be_x64_emit([31, T0, -8], _Th6),
        _Th8 = xa_be_x64_emit([4, 11, Mask], _Th7),
        _Th9 = xa_be_x64_emit([57, 11], _Th8),
        _Th10 = xa_be_x64_emit([62, 11], _Th9),
        _Th11 = xa_be_x64_emit([3, 5, Tmp0, 11], _Th10),
        xa_be_x64_emit([2, T1, 5, Tmp1], _Th11)
    end,
    S2b = case (Mty =:= "b1") of
        true -> _Th1_4 = S2,
        _Th2_4 = xa_be_x64_emit([28, T1, T1], _Th1_4),
        _Th3_2 = xa_be_x64_emit([140, "ne", T1], _Th2_4),
        xa_be_x64_emit([141, T1], _Th3_2);
        false -> case (Mty =:= "i8") of
            true -> xa_be_x64_emit([31, T1, 255], S2);
            false -> case (Mty =:= "i16") of
                true -> xa_be_x64_emit([31, T1, 65535], S2);
                false -> xa_be_x64_emit([56, T1, T1], S2)
            end
        end
    end,
    S3 = case al_truthy(IsCas) of
        true ->
            StO = xa_be_x64_emit([2, T2, 5, Tmp3], S2b),
            case (Mty =:= "b1") of
                true -> _Th1_5 = StO,
                _Th2_5 = xa_be_x64_emit([28, T2, T2], _Th1_5),
                _Th3_3 = xa_be_x64_emit([140, "ne", T2], _Th2_5),
                xa_be_x64_emit([141, T2], _Th3_3);
                false -> case (Mty =:= "i8") of
                    true -> xa_be_x64_emit([31, T2, 255], StO);
                    false -> case (Mty =:= "i16") of
                        true -> xa_be_x64_emit([31, T2, 65535], StO);
                        false -> xa_be_x64_emit([56, T2, T2], StO)
                    end
                end
            end;
        false -> S2b
    end,
    S4 = begin
        _Th1_6 = S3,
        _Th2_6 = xa_be_x64_emit([2, 0, T0, 0], _Th1_6),
        _Th3_4 = xa_be_x64_emit([0, Lloop], _Th2_6),
        _Th4_2 = xa_be_x64_emit([3, 5, Tmp1, 0], _Th3_4),
        xa_be_x64_emit([58, 0], _Th4_2)
    end,
    S4b = case (Mty =:= "b1") of
        true -> _Th1_7 = S4,
        _Th2_7 = xa_be_x64_emit([31, 0, 255], _Th1_7),
        _Th3_5 = xa_be_x64_emit([28, 0, 0], _Th2_7),
        _Th4_3 = xa_be_x64_emit([140, "ne", 0], _Th3_5),
        xa_be_x64_emit([141, 0], _Th4_3);
        false -> case (Mty =:= "i8") of
            true -> xa_be_x64_emit([31, 0, 255], S4);
            false -> case (Mty =:= "i16") of
                true -> xa_be_x64_emit([31, 0, 65535], S4);
                false -> xa_be_x64_emit([56, 0, 0], S4)
            end
        end
    end,
    S4c = xa_be_x64_emit([3, 5, Tmp2, 0], S4b),
    S5 = case al_truthy(IsCas) of
        true -> _Th1_8 = S4c,
        _Th2_8 = xa_be_x64_emit([22, 0, T2], _Th1_8),
        _Th3_6 = xa_be_x64_emit([5, "ne", Lfail], _Th2_8),
        xa_be_x64_emit([1, 0, T1], _Th3_6);
        false -> case al_truthy(IsXadd) of
            true -> _Th1_9 = S4c,
            xa_be_x64_emit([23, 0, T1], _Th1_9);
            false -> _Th1_10 = S4c,
            xa_be_x64_emit([1, 0, T1], _Th1_10)
        end
    end,
    S5b = case (Mty =:= "b1") of
        true -> xa_be_x64_emit([31, 0, 1], S5);
        false -> case (Mty =:= "i8") of
            true -> xa_be_x64_emit([31, 0, 255], S5);
            false -> case (Mty =:= "i16") of
                true -> xa_be_x64_emit([31, 0, 65535], S5);
                false -> xa_be_x64_emit([56, 0, 0], S5)
            end
        end
    end,
    S6 = begin
        _Th1_11 = S5b,
        _Th2_9 = xa_be_x64_emit([57, 0], _Th1_11),
        _Th3_7 = xa_be_x64_emit([2, 11, 5, Tmp1], _Th2_9),
        _Th4_4 = xa_be_x64_emit([18, 0], _Th3_7),
        _Th5_1 = xa_be_x64_emit([2, 0, 5, Tmp0], _Th4_4),
        _Th6_1 = xa_be_x64_emit([26, 11, 0], _Th5_1),
        _Th7_1 = xa_be_x64_emit([19, 0], _Th6_1),
        _Th8_1 = xa_be_x64_emit([25, 11, 0], _Th7_1),
        _Th9_1 = xa_be_x64_emit([2, 0, 5, Tmp1], _Th8_1),
        _Th10_1 = xa_be_x64_emit([74, T0, 0, 11], _Th9_1),
        _Th11_1 = xa_be_x64_emit([5, "ne", Lloop], _Th10_1),
        _Th12 = xa_be_x64_emit([4, 11, 1], _Th11_1),
        _Th13 = xa_be_x64_emit([3, 5, Tmp3, 11], _Th12),
        _Th14 = xa_be_x64_emit([7, Ldone], _Th13),
        _Th15 = xa_be_x64_emit([0, Lfail], _Th14),
        _Th16 = xa_be_x64_emit([4, 11, 0], _Th15),
        _Th17 = xa_be_x64_emit([3, 5, Tmp3, 11], _Th16),
        xa_be_x64_emit([0, Ldone], _Th17)
    end,
    S9 = case al_truthy(SaveRax) of
        true -> xa_be_x64_emit([19, 0], S6);
        false -> S6
    end,
    S10 = begin
        _Th1_12 = S9,
        _Th2_10 = xa_be_x64_emit([19, T2], _Th1_12),
        _Th3_8 = xa_be_x64_emit([19, T1], _Th2_10),
        _Th4_5 = xa_be_x64_emit([19, T0], _Th3_8),
        xa_be_x64_emit([19, 1], _Th4_5)
    end,
    S11 = case (D0Xloc =:= nil orelse D0Xloc =:= []) of
        true -> S10;
        false ->
            _Th1_13 = S10,
            _Th2_11 = xa_be_x64_emit([2, 11, 5, Tmp2], _Th1_13),
            _Th3_9 = xa_be_x64_wrap_reg_width(11, Mty, true, _Th2_11),
            xa_be_x64_store_gpr(D0Xloc, 11, _Th3_9)
    end,
    case (not (D1Xloc =:= nil orelse D1Xloc =:= [])) of
        true ->
            _Th1_14 = S11,
            _Th2_12 = xa_be_x64_emit([2, 11, 5, Tmp3], _Th1_14),
            xa_be_x64_store_gpr(D1Xloc, 11, _Th2_12);
        false -> S11
    end.

%% SIMD type helper: (list ety lanes eb tot-bytes)
xa_be_x64_vec_info(Vty) ->
    case ((is_list(Vty) andalso Vty =/= []) andalso (al_car(Vty) =:= vec)) of
        true ->
            Ety = al_str(al_nth(1, Vty)),
            Lanes = al_nth(2, Vty),
            Eb = xa_air_scalar_type_bytes(Ety),
            [Ety, Lanes, Eb, al_wrap((Lanes * Eb))];
        false -> ["f64", 2, 8, 16]
    end.

%% Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot.
xa_be_x64_emit_v_load(D0Xloc, D0Ty, Rem, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(D0Ty),
    Tb = al_nth(3, Vi),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Tx = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    Areg = xa_be_x64_pick_gpr_temp(nil),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    S0 = case (Dx < 0) of
        true -> xa_be_x64_emit([98, 5, Tmp0, Tx], St);
        false -> St
    end,
    S1 = begin
        _Th1 = S0,
        _Th2 = xa_be_x64_emit([3, 5, Tmp1, Areg], _Th1),
        _Th3 = xa_be_x64_emit_addr_add(Areg, al_nth(0, Rem), al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, _Th2),
        _Th4 = xa_be_x64_emit(case (Tb =< 4) of
    true -> [114, Tx, Areg, 0];
    false -> case (Tb =< 8) of
        true -> [95, Tx, Areg, 0];
        false -> [97, Tx, Areg, 0]
    end
end, _Th3),
        _Th5 = xa_be_x64_emit([2, Areg, 5, Tmp1], _Th4),
        xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th5)
    end,
    case (Dx < 0) of
        true -> xa_be_x64_emit([97, Tx, 5, Tmp0], S1);
        false -> S1
    end.

%% Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand.
xa_be_x64_emit_v_store(Vty, Rem, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(Vty),
    Tb = al_nth(3, Vi),
    Tx = xa_be_x64_pick_xmm_temp(nil),
    Areg = xa_be_x64_pick_gpr_temp(nil),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    _Th1 = St,
    _Th2 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th1),
    _Th3 = xa_be_x64_emit([3, 5, Tmp1, Areg], _Th2),
    _Th4 = xa_be_x64_emit_addr_add(Areg, al_nth(0, Rem), al_nth(1, Rem), LocMap, Vmap, Fr, DataMap, _Th3),
    _Th5 = xa_be_x64_load_op_xmm(al_nth(2, Rem), Tx, LocMap, Vmap, Fr, DataMap, _Th4),
    _Th6 = xa_be_x64_emit(case (Tb =< 4) of
    true -> [115, Areg, 0, Tx];
    false -> case (Tb =< 8) of
        true -> [96, Areg, 0, Tx];
        false -> [98, Areg, 0, Tx]
    end
end, _Th5),
    _Th7 = xa_be_x64_emit([2, Areg, 5, Tmp1], _Th6),
    xa_be_x64_emit([97, Tx, 5, Tmp0], _Th7).

%% Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply).
xa_be_x64_emit_v_broadcast(D0Xloc, D0Ty, SrcOp, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(D0Ty),
    Ety = al_nth(0, Vi),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    Tx = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    S0 = case (Dx < 0) of
        true -> xa_be_x64_emit([98, 5, Tmp0, Tx], St);
        false -> St
    end,
    S1 = case (Ety =:= "f64") of
        true -> _Th1 = S0,
        _Th2 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th1),
        xa_be_x64_emit([101, Tx, Tx], _Th2);
        false -> case (Ety =:= "f32") of
            true -> T0 = xa_be_x64_pick_gpr_temp(nil),
            _Th1_1 = S0,
            _Th2_1 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th1_1),
            _Th3 = xa_be_x64_load_op_xmm_typed(SrcOp, "f32", Tx, LocMap, Vmap, Fr, DataMap, _Th2_1),
            _Th4 = xa_be_x64_emit([80, 11, Tx], _Th3),
            _Th5 = xa_be_x64_emit([56, 11, 11], _Th4),
            _Th6 = xa_be_x64_emit([1, T0, 11], _Th5),
            _Th7 = xa_be_x64_emit([34, T0, 32], _Th6),
            _Th8 = xa_be_x64_emit([25, 11, T0], _Th7),
            _Th9 = xa_be_x64_emit([79, Tx, 11], _Th8),
            _Th10 = xa_be_x64_emit([85, Tx, Tx], _Th9),
            xa_be_x64_emit([2, T0, 5, Tmp1], _Th10);
            false -> case (Ety =:= "i64") of
                true -> _Th1_2 = S0,
                _Th2_2 = xa_be_x64_load_op_gpr(SrcOp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                _Th3_1 = xa_be_x64_emit([79, Tx, 11], _Th2_2),
                xa_be_x64_emit([85, Tx, Tx], _Th3_1);
                false -> case (Ety =:= "i32") of
                    true -> T0_1 = xa_be_x64_pick_gpr_temp(nil),
                    _Th1_3 = S0,
                    _Th2_3 = xa_be_x64_emit([3, 5, Tmp1, T0_1], _Th1_3),
                    _Th3_2 = xa_be_x64_load_op_gpr(SrcOp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th2_3),
                    _Th4_1 = xa_be_x64_emit([56, 11, 11], _Th3_2),
                    _Th5_1 = xa_be_x64_emit([1, T0_1, 11], _Th4_1),
                    _Th6_1 = xa_be_x64_emit([34, T0_1, 32], _Th5_1),
                    _Th7_1 = xa_be_x64_emit([25, 11, T0_1], _Th6_1),
                    _Th8_1 = xa_be_x64_emit([79, Tx, 11], _Th7_1),
                    _Th9_1 = xa_be_x64_emit([85, Tx, Tx], _Th8_1),
                    xa_be_x64_emit([2, T0_1, 5, Tmp1], _Th9_1);
                    false -> T0_2 = xa_be_x64_pick_gpr_temp(nil),
                    Mask = case (Ety =:= "i16") of
                        true -> 65535;
                        false -> 255
                    end,
                    MulK = case (Ety =:= "i16") of
                        true -> 281479271743489;
                        false -> 72340172838076673
                    end,
                    _Th1_4 = S0,
                    _Th2_4 = xa_be_x64_emit([3, 5, Tmp1, T0_2], _Th1_4),
                    _Th3_3 = xa_be_x64_load_op_gpr(SrcOp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th2_4),
                    _Th4_2 = xa_be_x64_emit([31, 11, Mask], _Th3_3),
                    _Th5_2 = xa_be_x64_emit([4, T0_2, MulK], _Th4_2),
                    _Th6_2 = xa_be_x64_emit([37, 11, T0_2], _Th5_2),
                    _Th7_2 = xa_be_x64_emit([79, Tx, 11], _Th6_2),
                    _Th8_2 = xa_be_x64_emit([85, Tx, Tx], _Th7_2),
                    xa_be_x64_emit([2, T0_2, 5, Tmp1], _Th8_2)
                end
            end
        end
    end,
    S2 = xa_be_x64_store_xmm(D0Xloc, Tx, Fr, S1),
    case (Dx < 0) of
        true -> xa_be_x64_emit([97, Tx, 5, Tmp0], S2);
        false -> S2
    end.

%% Emit scalar emulation for one SIMD lane (f32 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2.
xa_be_x64_simd_lane_step(Opstr, Ety, Off, Tmp0, Tmp1, Tmp2, Tx, T2, St) ->
    DA = al_wrap((Tmp0 + Off)),
    DB = al_wrap((Tmp1 + Off)),
    DC = al_wrap((Tmp2 + Off)),
    case (Ety =:= "f64") of
        true -> St;
        false -> case (Ety =:= "f32") of
            true -> case (Opstr =:= "v.add") of
                true -> _Th1 = St,
                _Th2 = xa_be_x64_emit([114, Tx, 5, DA], _Th1),
                _Th3 = xa_be_x64_emit([114, T2, 5, DB], _Th2),
                _Th4 = xa_be_x64_emit([118, Tx, T2], _Th3),
                xa_be_x64_emit([115, 5, DA, Tx], _Th4);
                false -> case (Opstr =:= "v.mul") of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([114, Tx, 5, DA], _Th1_1),
                    _Th3_1 = xa_be_x64_emit([114, T2, 5, DB], _Th2_1),
                    _Th4_1 = xa_be_x64_emit([119, Tx, T2], _Th3_1),
                    xa_be_x64_emit([115, 5, DA, Tx], _Th4_1);
                    false -> case (Opstr =:= "v.fma") of
                        true -> _Th1_2 = St,
                        _Th2_2 = xa_be_x64_emit([114, Tx, 5, DA], _Th1_2),
                        _Th3_2 = xa_be_x64_emit([114, T2, 5, DB], _Th2_2),
                        _Th4_2 = xa_be_x64_emit([116, Tx, Tx], _Th3_2),
                        _Th5 = xa_be_x64_emit([116, T2, T2], _Th4_2),
                        _Th6 = xa_be_x64_emit([88, Tx, T2], _Th5),
                        _Th7 = xa_be_x64_emit([114, T2, 5, DC], _Th6),
                        _Th8 = xa_be_x64_emit([116, T2, T2], _Th7),
                        _Th9 = xa_be_x64_emit([86, Tx, T2], _Th8),
                        _Th10 = xa_be_x64_emit([117, Tx, Tx], _Th9),
                        xa_be_x64_emit([115, 5, DA, Tx], _Th10);
                        false -> LfR = xa_be_x64_new_lbl(".Lvf32cf_", St),
                        Lf = al_car(LfR),
                        LdnR = xa_be_x64_new_lbl(".Lvf32cd_", al_cdr(LfR)),
                        Ldn = al_car(LdnR),
                        _Th1_3 = al_cdr(LdnR),
                        _Th2_3 = xa_be_x64_emit([114, Tx, 5, DA], _Th1_3),
                        _Th3_3 = xa_be_x64_emit([114, T2, 5, DB], _Th2_3),
                        _Th4_3 = xa_be_x64_emit([116, Tx, Tx], _Th3_3),
                        _Th5_1 = xa_be_x64_emit([116, T2, T2], _Th4_3),
                        _Th6_1 = xa_be_x64_emit([91, Tx, T2], _Th5_1),
                        _Th7_1 = xa_be_x64_emit([5, "b", Lf], _Th6_1),
                        _Th8_1 = xa_be_x64_emit([5, "ne", Lf], _Th7_1),
                        _Th9_1 = xa_be_x64_emit([4, 11, -1], _Th8_1),
                        _Th10_1 = xa_be_x64_emit([7, Ldn], _Th9_1),
                        _Th11 = xa_be_x64_emit([0, Lf], _Th10_1),
                        _Th12 = xa_be_x64_emit([4, 11, 0], _Th11),
                        _Th13 = xa_be_x64_emit([0, Ldn], _Th12),
                        xa_be_x64_emit([136, 5, DA, 11], _Th13)
                    end
                end
            end;
            false -> LdIns = case (Ety =:= "i8") of
                true -> 38;
                false -> case (Ety =:= "i32") of
                    true -> 135;
                    false -> 2
                end
            end,
            S1 = case (Ety =:= "i16") of
                true ->
                    _Th1_4 = St,
                    _Th2_4 = xa_be_x64_emit([38, 0, 5, DA], _Th1_4),
                    _Th3_4 = xa_be_x64_emit([38, 11, 5, al_wrap((DA + 1))], _Th2_4),
                    _Th4_4 = xa_be_x64_emit([34, 11, 8], _Th3_4),
                    xa_be_x64_emit([25, 0, 11], _Th4_4);
                false -> xa_be_x64_emit([LdIns, 0, 5, DA], St)
            end,
            S2 = case (Ety =:= "i16") of
                true ->
                    _Th1_5 = S1,
                    _Th2_5 = xa_be_x64_emit([38, 11, 5, DB], _Th1_5),
                    _Th3_5 = xa_be_x64_emit([18, 0], _Th2_5),
                    _Th4_5 = xa_be_x64_emit([38, 0, 5, al_wrap((DB + 1))], _Th3_5),
                    _Th5_2 = xa_be_x64_emit([34, 0, 8], _Th4_5),
                    _Th6_2 = xa_be_x64_emit([25, 11, 0], _Th5_2),
                    xa_be_x64_emit([19, 0], _Th6_2);
                false -> xa_be_x64_emit([LdIns, 11, 5, DB], S1)
            end,
            S3 = case (Opstr =:= "v.add") of
                true -> xa_be_x64_emit([23, 0, 11], S2);
                false -> case (Opstr =:= "v.mul") of
                    true -> xa_be_x64_emit([37, 0, 11], S2);
                    false -> case (Opstr =:= "v.fma") of
                        true -> S3a = xa_be_x64_emit([37, 0, 11], S2),
                        case (Ety =:= "i16") of
                            true ->
                                _Th1_6 = S3a,
                                _Th2_6 = xa_be_x64_emit([38, 11, 5, DC], _Th1_6),
                                _Th3_6 = xa_be_x64_emit([23, 0, 11], _Th2_6),
                                _Th4_6 = xa_be_x64_emit([38, 11, 5, al_wrap((DC + 1))], _Th3_6),
                                _Th5_3 = xa_be_x64_emit([34, 11, 8], _Th4_6),
                                xa_be_x64_emit([23, 0, 11], _Th5_3);
                            false ->
                                _Th1_7 = S3a,
                                _Th2_7 = xa_be_x64_emit([LdIns, 11, 5, DC], _Th1_7),
                                xa_be_x64_emit([23, 0, 11], _Th2_7)
                        end;
                        false -> _Th1_8 = S2,
                        _Th2_8 = xa_be_x64_emit([22, 0, 11], _Th1_8),
                        _Th3_7 = xa_be_x64_emit([4, 0, 0], _Th2_8),
                        _Th4_7 = xa_be_x64_emit([4, 11, -1], _Th3_7),
                        xa_be_x64_emit([76, "e", 0, 11], _Th4_7)
                    end
                end
            end,
            case (Ety =:= "i8") of
                true -> xa_be_x64_emit([39, 5, DA, 0], S3);
                false -> case (Ety =:= "i16") of
                    true -> _Th1_9 = S3,
                    _Th2_9 = xa_be_x64_emit([39, 5, DA, 0], _Th1_9),
                    _Th3_8 = xa_be_x64_emit([35, 0, 8], _Th2_9),
                    xa_be_x64_emit([39, 5, al_wrap((DA + 1)), 0], _Th3_8);
                    false -> case (Ety =:= "i32") of
                        true -> xa_be_x64_emit([136, 5, DA, 0], S3);
                        false -> xa_be_x64_emit([3, 5, DA, 0], S3)
                    end
                end
            end
        end
    end.

%% Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops).
xa_be_x64_simd_lane_loop(Opstr, Ety, Idx, Lanes, Eb, Tmp0, Tmp1, Tmp2, Tx, T2, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            Off = al_wrap((Idx * Eb)),
            St1 = case ((Ety =:= "f64") andalso (Opstr =:= "v.cmpeq")) of
                true ->
                    LfR = xa_be_x64_new_lbl(".Lvf64cf_", St),
                    Lf = al_car(LfR),
                    LdnR = xa_be_x64_new_lbl(".Lvf64cd_", al_cdr(LfR)),
                    Ldn = al_car(LdnR),
                    _Th1 = al_cdr(LdnR),
                    _Th2 = xa_be_x64_emit([95, Tx, 5, al_wrap((Tmp0 + Off))], _Th1),
                    _Th3 = xa_be_x64_emit([95, T2, 5, al_wrap((Tmp1 + Off))], _Th2),
                    _Th4 = xa_be_x64_emit([91, Tx, T2], _Th3),
                    _Th5 = xa_be_x64_emit([5, "b", Lf], _Th4),
                    _Th6 = xa_be_x64_emit([5, "ne", Lf], _Th5),
                    _Th7 = xa_be_x64_emit([4, 11, -1], _Th6),
                    _Th8 = xa_be_x64_emit([7, Ldn], _Th7),
                    _Th9 = xa_be_x64_emit([0, Lf], _Th8),
                    _Th10 = xa_be_x64_emit([4, 11, 0], _Th9),
                    _Th11 = xa_be_x64_emit([0, Ldn], _Th10),
                    xa_be_x64_emit([3, 5, al_wrap((Tmp0 + Off)), 11], _Th11);
                false -> xa_be_x64_simd_lane_step(Opstr, Ety, Off, Tmp0, Tmp1, Tmp2, Tx, T2, St)
            end,
            xa_be_x64_simd_lane_loop(Opstr, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, Tmp1, Tmp2, Tx, T2, St1)
    end.

%% Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result.
xa_be_x64_emit_v_lane_op(Opstr, D0Xloc, Vty, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp2 = xa_be_x64_fr_tmp2(Fr),
    Bx = case ((not (OpB =:= nil orelse OpB =:= [])) andalso (xa_air_v_op_tag(OpB) =:= var)) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr));
        false -> -1
    end,
    Cx = case ((not (OpC =:= nil orelse OpC =:= [])) andalso (xa_air_v_op_tag(OpC) =:= var)) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpC), LocMap, Vmap, Fr));
        false -> -1
    end,
    Tx = xa_be_x64_pick_xmm_temp([Bx, Cx]),
    T2 = xa_be_x64_pick_xmm_temp([Tx, Bx, Cx]),
    IsFl = ((Ety =:= "f64") orelse (Ety =:= "f32")),
    S0 = begin
        _Th1 = St,
        _Th2 = xa_be_x64_emit([12, 4, 32], _Th1),
        _Th3 = xa_be_x64_emit([98, 4, 0, Tx], _Th2),
        xa_be_x64_emit([98, 4, 16, T2], _Th3)
    end,
    S1 = case al_truthy(IsFl) of
        true -> S0;
        false -> xa_be_x64_emit([18, 0], S0)
    end,
    S2 = begin
        _Th1_1 = S1,
        _Th2_1 = xa_be_x64_load_op_xmm(OpA, Tx, LocMap, Vmap, Fr, DataMap, _Th1_1),
        _Th3_1 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th2_1),
        _Th4 = xa_be_x64_load_op_xmm(OpB, Tx, LocMap, Vmap, Fr, DataMap, _Th3_1),
        xa_be_x64_emit([98, 5, Tmp1, Tx], _Th4)
    end,
    S3 = case (OpC =:= nil orelse OpC =:= []) of
        true -> S2;
        false ->
            _Th1_2 = S2,
            _Th2_2 = xa_be_x64_load_op_xmm(OpC, Tx, LocMap, Vmap, Fr, DataMap, _Th1_2),
            xa_be_x64_emit([98, 5, Tmp2, Tx], _Th2_2)
    end,
    S4 = xa_be_x64_simd_lane_loop(Opstr, Ety, 0, Lanes, Eb, Tmp0, Tmp1, Tmp2, Tx, T2, S3),
    S5 = case al_truthy(IsFl) of
        true -> S4;
        false -> xa_be_x64_emit([19, 0], S4)
    end,
    S6 = begin
        _Th1_3 = S5,
        _Th2_3 = xa_be_x64_emit([97, T2, 4, 16], _Th1_3),
        _Th3_2 = xa_be_x64_emit([97, Tx, 4, 0], _Th2_3),
        xa_be_x64_emit([12, 4, -32], _Th3_2)
    end,
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    case (Dx >= 0) of
        true -> xa_be_x64_emit([97, Dx, 5, Tmp0], S6);
        false -> xa_be_x64_mov_xloc(D0Xloc, ['mem-simd' | Tmp0], Fr, S6)
    end.

%% Lower v.add, v.mul, and v.cmpeq using native SSE2 (addpd, mulpd, pcmpeqb) when available, else lane emulation.
xa_be_x64_emit_v_binop(Opstr, D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    OpA = al_nth(0, Args),
    OpB = al_nth(1, Args),
    Vty = xa_air_v_op_type(OpA, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    case ((Opstr =:= "v.add") andalso (Ety =:= "f64") andalso (Lanes =:= 2)) of
        true -> xa_be_x64_emit_xmm_binop_ex(99, D0Xloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St, "f64", nil, true);
        false -> case ((Opstr =:= "v.mul") andalso (Ety =:= "f64") andalso (Lanes =:= 2)) of
            true -> xa_be_x64_emit_xmm_binop_ex(100, D0Xloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St, "f64", nil, true);
            false -> case ((Opstr =:= "v.cmpeq") andalso (Ety =:= "i8") andalso (Lanes =:= 16)) of
                true -> xa_be_x64_emit_xmm_binop_ex(82, D0Xloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St, "i64", nil, true);
                false -> xa_be_x64_emit_v_lane_op(Opstr, D0Xloc, Vty, OpA, OpB, nil, LocMap, Vmap, Fr, DataMap, St)
            end
        end
    end.

%% Find an allocated XMM operand, or report that it needs materialization.
xa_be_x64_op_xmm_reg(Op, LocMap, Vmap, Fr) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr));
        false -> -1
    end.

%% Emit the SSE2 fallback with private temporaries for its destructive multiply/add.
xa_be_x64_emit_soft_fma(Simd16P, Ety, D0Xloc, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    F32P = (Ety =:= "f32"),
    Dx = xa_be_x64_op_xmm_id(D0Xloc),
    RD = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    Bx = xa_be_x64_op_xmm_reg(OpB, LocMap, Vmap, Fr),
    Cx = xa_be_x64_op_xmm_reg(OpC, LocMap, Vmap, Fr),
    T1 = xa_be_x64_pick_xmm_temp([RD, Cx, Bx]),
    T2 = xa_be_x64_pick_xmm_temp([RD, T1, Cx]),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp2 = xa_be_x64_fr_tmp2(Fr),
    S0 = case (Dx < 0) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0, RD), St);
        false -> St
    end,
    S1 = begin
        _Th1 = S0,
        _Th2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp1, T1), _Th1),
        _Th3 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp2, T2), _Th2),
        _Th4 = xa_be_x64_load_op_xmm_typed(OpA, Ety, T1, LocMap, Vmap, Fr, DataMap, _Th3),
        _Th5 = xa_be_x64_load_op_xmm_typed(OpB, Ety, T2, LocMap, Vmap, Fr, DataMap, _Th4),
        xa_be_x64_load_op_xmm_typed(OpC, Ety, RD, LocMap, Vmap, Fr, DataMap, _Th5)
    end,
    S2 = case al_truthy(F32P) of
        true -> _Th1_1 = S1,
        _Th2_1 = xa_be_x64_emit([116, T1, T1], _Th1_1),
        _Th3_1 = xa_be_x64_emit([116, T2, T2], _Th2_1),
        _Th4_1 = xa_be_x64_emit([116, RD, RD], _Th3_1),
        _Th5_1 = xa_be_x64_emit([88, T1, T2], _Th4_1),
        _Th6 = xa_be_x64_emit([86, RD, T1], _Th5_1),
        xa_be_x64_emit([117, RD, RD], _Th6);
        false -> case (not al_truthy(Simd16P)) of
            true -> _Th1_2 = S1,
            _Th2_2 = xa_be_x64_emit([88, T1, T2], _Th1_2),
            xa_be_x64_emit([86, RD, T1], _Th2_2);
            false -> _Th1_3 = S1,
            _Th2_3 = xa_be_x64_emit([100, T1, T2], _Th1_3),
            xa_be_x64_emit([99, RD, T1], _Th2_3)
        end
    end,
    S3 = begin
        _Th1_4 = S2,
        _Th2_4 = xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, T2, 5, Tmp2), _Th1_4),
        _Th3_2 = xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, T1, 5, Tmp1), _Th2_4),
        xa_be_x64_store_xmm(D0Xloc, RD, Fr, _Th3_2)
    end,
    case (Dx < 0) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, RD, 5, Tmp0), S3);
        false -> S3
    end.

%% Reuse allocated multiplicands and select scalar XMM or packed YMM FMA for the result.
%% Borrow a register for a spilled input or when loading the addend would overwrite a multiplicand.
xa_be_x64_emit_hw_fma(PackedP, Ety, Dst, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    Dx = xa_be_x64_op_xmm_id(Dst),
    Ax = xa_be_x64_op_xmm_reg(OpA, LocMap, Vmap, Fr),
    Bx = xa_be_x64_op_xmm_reg(OpB, LocMap, Vmap, Fr),
    Cx = xa_be_x64_op_xmm_reg(OpC, LocMap, Vmap, Fr),
    Rd = case (Dx >= 0) of
        true -> Dx;
        false -> xa_be_x64_pick_xmm_temp([Ax, Bx, Cx])
    end,
    Forbid = [Rd, Ax, Bx, Cx],
    SaveA = ((Ax < 0) orelse ((Ax =:= Rd) andalso (not (Cx =:= Rd)))),
    Ra = case al_truthy(SaveA) of
        true -> xa_be_x64_pick_xmm_temp(Forbid);
        false -> Ax
    end,
    SameAb = case al_truthy(SaveA) of true -> (OpA =:= OpB); false -> nil end,
    SaveB = ((not al_truthy(SameAb)) andalso ((Bx < 0) orelse ((Bx =:= Rd) andalso (not (Cx =:= Rd))))),
    Rb = case al_truthy(SameAb) of
        true -> Ra;
        false -> case al_truthy(SaveB) of
            true -> xa_be_x64_pick_xmm_temp([Ra | Forbid]);
            false -> Bx
        end
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp2 = xa_be_x64_fr_tmp2(Fr),
    S0 = case (Dx < 0) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0, Rd), St);
        false -> St
    end,
    S1 = case al_truthy(SaveA) of
        true ->
            _Th1 = S0,
            _Th2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp1, Ra), _Th1),
            xa_be_x64_load_op_xmm_typed(OpA, Ety, Ra, LocMap, Vmap, Fr, DataMap, _Th2);
        false -> S0
    end,
    S2 = case al_truthy(SaveB) of
        true ->
            _Th1_1 = S1,
            _Th2_1 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp2, Rb), _Th1_1),
            xa_be_x64_load_op_xmm_typed(OpB, Ety, Rb, LocMap, Vmap, Fr, DataMap, _Th2_1);
        false -> S1
    end,
    Opc = case al_truthy(PackedP) of
        true -> case (Ety =:= "f32") of
            true -> 125;
            false -> 110
        end;
        false -> case (Ety =:= "f32") of
            true -> 162;
            false -> 161
        end
    end,
    S3 = begin
        _Th1_2 = S2,
        _Th2_2 = xa_be_x64_load_op_xmm_typed(OpC, Ety, Rd, LocMap, Vmap, Fr, DataMap, _Th1_2),
        xa_be_x64_emit([Opc, Rd, Ra, Rb], _Th2_2)
    end,
    S3a = case al_truthy(PackedP) of
        true -> xa_be_x64_emit([105], S3);
        false -> S3
    end,
    S4 = case al_truthy(SaveB) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Rb, 5, Tmp2), S3a);
        false -> S3a
    end,
    S5 = case al_truthy(SaveA) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Ra, 5, Tmp1), S4);
        false -> S4
    end,
    S6 = xa_be_x64_store_xmm(Dst, Rd, Fr, S5),
    case (Dx < 0) of
        true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Rd, 5, Tmp0), S6);
        false -> S6
    end.

%% Guard FMA3 with the existing CPU/OS feature flag and keep the SSE2 fallback out of the hot path.
xa_be_x64_emit_hw_fma_core(Simd16P, Ety, Dst, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    Ls = xa_be_x64_new_lbl(".Lfmasf_", St),
    Ld = xa_be_x64_new_lbl(".Lfmadn_", al_cdr(Ls)),
    S0 = begin
        _Th1 = al_cdr(Ld),
        _Th2 = xa_be_x64_emit([16, 11, "rt_has_avx2_fma"], _Th1),
        _Th3 = xa_be_x64_emit([28, 11, 11], _Th2),
        _Th4 = xa_be_x64_emit([5, "e", al_car(Ls)], _Th3),
        _Th5 = xa_be_x64_emit_hw_fma(Simd16P, Ety, Dst, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, _Th4),
        xa_be_x64_emit([0, al_car(Ld)], _Th5)
    end,
    S1 = [[[0, al_car(Ls)]], nil, al_nth(2, S0)],
    S2 = case (al_truthy(Simd16P) andalso (Ety =:= "f32")) of
        true -> xa_be_x64_emit_v_lane_op("v.fma", Dst, [vec, f32, 4], OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, S1);
        false -> xa_be_x64_emit_soft_fma(Simd16P, Ety, Dst, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, S1)
    end,
    [al_nth(0, S0), xa_append_fast([[7, al_car(Ld)] | al_nth(0, S2)], al_nth(1, S0)), al_nth(2, S2)].

%% Lower v.fma using runtime-checked FMA3 for (vec f64 2) and (vec f32 4), or lane emulation for other vector types.
xa_be_x64_emit_v_fma(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    OpA = al_nth(0, Args),
    OpB = al_nth(1, Args),
    OpC = al_nth(2, Args),
    Vty = xa_air_v_op_type(OpA, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    case (((Ety =:= "f64") andalso (Lanes =:= 2)) orelse ((Ety =:= "f32") andalso (Lanes =:= 4))) of
        true -> xa_be_x64_emit_hw_fma_core(true, Ety, D0Xloc, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St);
        false -> xa_be_x64_emit_v_lane_op("v.fma", D0Xloc, Vty, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St)
    end.

%% Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits.
xa_be_x64_pack_movemask_loop(Idx, Lanes, Eb, Rd, Tmp0, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            St1 = begin
                _Th1 = St,
                _Th2 = xa_be_x64_emit([2, 11, 5, Tmp0], _Th1),
                _Th3 = xa_be_x64_emit([35, 11, al_wrap((al_wrap((Idx * Eb)) + al_wrap((Eb - 1))))], _Th2),
                xa_be_x64_emit([31, 11, 1], _Th3)
            end,
            xa_be_x64_pack_movemask_loop(al_wrap((Idx + 1)), Lanes, Eb, Rd, Tmp0, case (Idx =:= 0) of
    true -> xa_be_x64_emit([25, Rd, 11], St1);
    false ->
        _Th1_1 = St1,
        _Th2_1 = xa_be_x64_emit([34, 11, Idx], _Th1_1),
        xa_be_x64_emit([25, Rd, 11], _Th2_1)
end)
    end.

%% Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits.
xa_be_x64_emit_v_movemask(D0Xloc, SrcOp, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Vty = xa_air_v_op_type(SrcOp, Valtbl),
    Vi = xa_be_x64_vec_info(Vty),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    Dg = xa_be_x64_op_gpr_id(D0Xloc),
    T0 = case (Dg >= 0) of
        true -> Dg;
        false -> xa_be_x64_pick_gpr_temp(nil)
    end,
    Tx = xa_be_x64_pick_xmm_temp(nil),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    S0 = case (Dg < 0) of
        true -> xa_be_x64_emit([3, 5, Tmp1, T0], St);
        false -> St
    end,
    S1 = begin
        _Th1 = S0,
        _Th2 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th1),
        _Th3 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th2),
        _Th4 = xa_be_x64_emit([84, T0, Tx], _Th3),
        xa_be_x64_emit([97, Tx, 5, Tmp0], _Th4)
    end,
    S2 = case (Eb =:= 1) of
        true ->
            Lmask = al_wrap((al_wrap((1 bsl Lanes)) - 1)),
            case (Lanes < 16) of
                true -> xa_be_x64_emit([31, T0, Lmask], S1);
                false -> S1
            end;
        false ->
            _Th1_1 = S1,
            _Th2_1 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_1),
            _Th3_1 = xa_be_x64_emit([4, T0, 0], _Th2_1),
            xa_be_x64_pack_movemask_loop(0, Lanes, Eb, T0, Tmp0, _Th3_1)
    end,
    S3 = xa_be_x64_store_gpr(D0Xloc, T0, S2),
    case (Dg < 0) of
        true -> xa_be_x64_emit([2, T0, 5, Tmp1], S3);
        false -> S3
    end.

%% Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators.
xa_be_x64_simd_red_float_step(Rop, Ety, DX, Tx, T2, St) ->
    S0 = case (Ety =:= "f32") of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([114, T2, 5, DX], _Th1),
            xa_be_x64_emit([116, T2, T2], _Th2);
        false -> xa_be_x64_emit([95, T2, 5, DX], St)
    end,
    case (Rop =:= "mul") of
        true -> xa_be_x64_emit([88, Tx, T2], S0);
        false -> case ((Rop =:= "min") orelse (Rop =:= "max")) of
            true -> LskR = xa_be_x64_new_lbl(".Lvrfs_", S0),
            Lsk = al_car(LskR),
            LcpR = xa_be_x64_new_lbl(".Lvrfc_", al_cdr(LskR)),
            Lcp = al_car(LcpR),
            Cc = case (Rop =:= "min") of
                true -> "ae";
                false -> "be"
            end,
            _Th1_1 = al_cdr(LcpR),
            _Th2_1 = xa_be_x64_emit([91, Tx, Tx], _Th1_1),
            _Th3 = xa_be_x64_emit([5, "b", Lsk], _Th2_1),
            _Th4 = xa_be_x64_emit([91, T2, T2], _Th3),
            _Th5 = xa_be_x64_emit([5, "b", Lcp], _Th4),
            _Th6 = xa_be_x64_emit([91, T2, Tx], _Th5),
            _Th7 = xa_be_x64_emit([5, Cc, Lsk], _Th6),
            _Th8 = xa_be_x64_emit([0, Lcp], _Th7),
            _Th9 = xa_be_x64_emit([94, Tx, T2], _Th8),
            xa_be_x64_emit([0, Lsk], _Th9);
            false -> xa_be_x64_emit([86, Tx, T2], S0)
        end
    end.

%% Unroll horizontal floating-point vector reduction across lanes 1..N-1.
xa_be_x64_simd_red_float_loop(Rop, Ety, Idx, Lanes, Eb, Tmp0, Tx, T2, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false -> xa_be_x64_simd_red_float_loop(Rop, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, Tx, T2, xa_be_x64_simd_red_float_step(Rop, Ety, al_wrap((Tmp0 + al_wrap((Idx * Eb)))), Tx, T2, St))
    end.

%% Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1.
xa_be_x64_simd_red_int_loop(Rop, Ety, Idx, Lanes, Eb, Tmp0, RAcc, St) ->
    case (Idx >= Lanes) of
        true -> St;
        false ->
            DX = al_wrap((Tmp0 + al_wrap((Idx * Eb)))),
            S1 = case (Ety =:= "i8") of
                true -> xa_be_x64_emit([38, 11, 5, DX], St);
                false -> case (Ety =:= "i16") of
                    true -> _Th1 = St,
                    _Th2 = xa_be_x64_emit([38, 11, 5, DX], _Th1),
                    _Th3 = xa_be_x64_emit([18, RAcc], _Th2),
                    _Th4 = xa_be_x64_emit([38, RAcc, 5, al_wrap((DX + 1))], _Th3),
                    _Th5 = xa_be_x64_emit([34, RAcc, 8], _Th4),
                    _Th6 = xa_be_x64_emit([25, 11, RAcc], _Th5),
                    xa_be_x64_emit([19, RAcc], _Th6);
                    false -> case (Ety =:= "i32") of
                        true -> xa_be_x64_emit([135, 11, 5, DX], St);
                        false -> xa_be_x64_emit([2, 11, 5, DX], St)
                    end
                end
            end,
            Sh = case (Ety =:= "i8") of
                true -> 56;
                false -> case (Ety =:= "i16") of
                    true -> 48;
                    false -> case (Ety =:= "i32") of
                        true -> 32;
                        false -> 0
                    end
                end
            end,
            S2 = case (((Rop =:= "min") orelse (Rop =:= "max")) andalso (Sh > 0)) of
                true ->
                    _Th1_1 = S1,
                    _Th2_1 = xa_be_x64_emit([34, 11, Sh], _Th1_1),
                    xa_be_x64_emit([36, 11, Sh], _Th2_1);
                false -> S1
            end,
            S3 = case (Rop =:= "mul") of
                true -> xa_be_x64_emit([37, RAcc, 11], S2);
                false -> case (Rop =:= "and") of
                    true -> xa_be_x64_emit([26, RAcc, 11], S2);
                    false -> case (Rop =:= "or") of
                        true -> xa_be_x64_emit([25, RAcc, 11], S2);
                        false -> case (Rop =:= "xor") of
                            true -> xa_be_x64_emit([27, RAcc, 11], S2);
                            false -> case (Rop =:= "min") of
                                true -> _Th1_2 = S2,
                                _Th2_2 = xa_be_x64_emit([22, 11, RAcc], _Th1_2),
                                xa_be_x64_emit([76, "l", RAcc, 11], _Th2_2);
                                false -> case (Rop =:= "max") of
                                    true -> _Th1_3 = S2,
                                    _Th2_3 = xa_be_x64_emit([22, 11, RAcc], _Th1_3),
                                    xa_be_x64_emit([76, "g", RAcc, 11], _Th2_3);
                                    false -> xa_be_x64_emit([23, RAcc, 11], S2)
                                end
                            end
                        end
                    end
                end
            end,
            xa_be_x64_simd_red_int_loop(Rop, Ety, al_wrap((Idx + 1)), Lanes, Eb, Tmp0, RAcc, S3)
    end.

%% Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result.
xa_be_x64_emit_v_reduce(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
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
    Vi = xa_be_x64_vec_info(Vty),
    Ety = al_nth(0, Vi),
    Lanes = al_nth(1, Vi),
    Eb = al_nth(2, Vi),
    IsFl = ((Ety =:= "f64") orelse (Ety =:= "f32")),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tx = case (xa_be_x64_op_xmm_id(D0Xloc) >= 0) of
        true -> xa_be_x64_op_xmm_id(D0Xloc);
        false -> xa_be_x64_pick_xmm_temp(nil)
    end,
    case al_truthy(IsFl) of
        true ->
            Dx = xa_be_x64_op_xmm_id(D0Xloc),
            T2 = xa_be_x64_pick_xmm_temp([Tx]),
            S0 = case (Dx < 0) of
                true -> xa_be_x64_emit([98, 5, Tmp1, Tx], St);
                false -> St
            end,
            S1 = begin
                _Th1 = S0,
                _Th2 = xa_be_x64_emit([12, 4, 16], _Th1),
                _Th3 = xa_be_x64_emit([98, 4, 0, T2], _Th2),
                _Th4 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th3),
                xa_be_x64_emit([98, 5, Tmp0, Tx], _Th4)
            end,
            S2 = case (Ety =:= "f32") of
                true ->
                    _Th1_1 = S1,
                    xa_be_x64_emit([116, Tx, Tx], _Th1_1);
                false -> S1
            end,
            S3 = xa_be_x64_simd_red_float_loop(Rop, Ety, 1, Lanes, Eb, Tmp0, Tx, T2, S2),
            S4 = case (Ety =:= "f32") of
                true -> xa_be_x64_emit([117, Tx, Tx], S3);
                false -> S3
            end,
            S5 = begin
                _Th1_2 = S4,
                _Th2_1 = xa_be_x64_emit([97, T2, 4, 0], _Th1_2),
                _Th3_1 = xa_be_x64_emit([12, 4, -16], _Th2_1),
                xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th3_1)
            end,
            case (Dx < 0) of
                true -> xa_be_x64_emit([97, Tx, 5, Tmp1], S5);
                false -> S5
            end;
        false ->
            Dg = xa_be_x64_op_gpr_id(D0Xloc),
            Rd = case (Dg >= 0) of
                true -> Dg;
                false -> xa_be_x64_pick_gpr_temp(nil)
            end,
            S0_1 = case (Dg < 0) of
                true -> xa_be_x64_emit([3, 5, Tmp1, Rd], St);
                false -> St
            end,
            S1_1 = begin
                _Th1_3 = S0_1,
                _Th2_2 = xa_be_x64_emit([12, 4, 16], _Th1_3),
                _Th3_2 = xa_be_x64_emit([98, 4, 0, Tx], _Th2_2),
                _Th4_1 = xa_be_x64_load_op_xmm(SrcOp, Tx, LocMap, Vmap, Fr, DataMap, _Th3_2),
                _Th5 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th4_1),
                _Th6 = xa_be_x64_emit([97, Tx, 4, 0], _Th5),
                xa_be_x64_emit([12, 4, -16], _Th6)
            end,
            S2_1 = case (Ety =:= "i8") of
                true -> xa_be_x64_emit([38, Rd, 5, Tmp0], S1_1);
                false -> case (Ety =:= "i16") of
                    true -> _Th1_4 = S1_1,
                    _Th2_3 = xa_be_x64_emit([38, Rd, 5, Tmp0], _Th1_4),
                    _Th3_3 = xa_be_x64_emit([38, 11, 5, al_wrap((Tmp0 + 1))], _Th2_3),
                    _Th4_2 = xa_be_x64_emit([34, 11, 8], _Th3_3),
                    xa_be_x64_emit([25, Rd, 11], _Th4_2);
                    false -> case (Ety =:= "i32") of
                        true -> xa_be_x64_emit([135, Rd, 5, Tmp0], S1_1);
                        false -> xa_be_x64_emit([2, Rd, 5, Tmp0], S1_1)
                    end
                end
            end,
            Sh = case (Ety =:= "i8") of
                true -> 56;
                false -> case (Ety =:= "i16") of
                    true -> 48;
                    false -> case (Ety =:= "i32") of
                        true -> 32;
                        false -> 0
                    end
                end
            end,
            S2b = case (((Rop =:= "min") orelse (Rop =:= "max")) andalso (Sh > 0)) of
                true ->
                    _Th1_5 = S2_1,
                    _Th2_4 = xa_be_x64_emit([34, Rd, Sh], _Th1_5),
                    xa_be_x64_emit([36, Rd, Sh], _Th2_4);
                false -> S2_1
            end,
            S3_1 = xa_be_x64_simd_red_int_loop(Rop, Ety, 1, Lanes, Eb, Tmp0, Rd, S2b),
            S4_1 = xa_be_x64_wrap_reg_width(Rd, Ety, true, S3_1),
            S5_1 = xa_be_x64_store_gpr(D0Xloc, Rd, S4_1),
            case (Dg < 0) of
                true -> xa_be_x64_emit([2, Rd, 5, Tmp1], S5_1);
                false -> S5_1
            end
    end.

%% Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge).
xa_be_x64_cmp_op_p(Opstr) ->
    N = al_len(Opstr),
    case ((N < 4) orelse (N > 5) orelse (not (al_at(Opstr, 0) =:= 108))) of
        true -> nil;
        false ->
            case al_at(Opstr, 2) of
                101 -> (Opstr =:= "l.eq");
                110 -> (Opstr =:= "l.ne");
                108 -> ((Opstr =:= "l.lt") orelse (Opstr =:= "l.le"));
                103 -> ((Opstr =:= "l.gt") orelse (Opstr =:= "l.ge"));
                117 -> ((Opstr =:= "l.ult") orelse (Opstr =:= "l.ule") orelse (Opstr =:= "l.ugt") orelse (Opstr =:= "l.uge"));
                _ -> nil
            end
    end.

%% Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae).
xa_be_x64_cmp_op_cc(Opstr) ->
    case (Opstr =:= "l.eq") of
        true -> "e";
        false -> case (Opstr =:= "l.ne") of
            true -> "ne";
            false -> case (Opstr =:= "l.lt") of
                true -> "l";
                false -> case (Opstr =:= "l.le") of
                    true -> "le";
                    false -> case (Opstr =:= "l.gt") of
                        true -> "g";
                        false -> case (Opstr =:= "l.ge") of
                            true -> "ge";
                            false -> case (Opstr =:= "l.ult") of
                                true -> "b";
                                false -> case (Opstr =:= "l.ule") of
                                    true -> "be";
                                    false -> case (Opstr =:= "l.ugt") of
                                        true -> "a";
                                        false -> "ae"
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1.
xa_be_x64_sel_op_gpr(Op, LocMap, Vmap, Fr) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr));
        false -> -1
    end.

%% Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg).
xa_be_x64_sel_arm_ok_p(Op, LocMap, Vmap, Fr) ->
    ((not (xa_air_v_op_tag(Op) =:= var)) orelse (xa_be_x64_sel_op_gpr(Op, LocMap, Vmap, Fr) >= 0)).

%% Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags).
xa_be_x64_const_flags_safe_p(Op) ->
    Tag = xa_air_v_op_tag(Op),
    ((Tag =:= 'imm-nil') orelse (Tag =:= 'imm-t') orelse (Tag =:= 'imm-i') orelse (Tag =:= 'imm-sym') orelse ((Tag =:= 'imm-str') andalso (al_len(xa_air_v_op_arg1(Op)) =:= 0))).

%% Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup.
xa_be_x64_emit_sel_load_gpr(Op, Reg, GprId, DataMap, St) ->
    case (GprId >= 0) of
        true ->
            case (Reg =:= GprId) of
                true -> St;
                false -> xa_be_x64_emit([1, Reg, GprId], St)
            end;
        false -> xa_be_x64_load_const_reg(Op, Reg, nil, DataMap, St)
    end.

%% Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info.
xa_be_x64_emit_sel_cmov(Dg, OpT, Tg, OpF, Fg, DataMap, St) ->
    case ((Dg =:= Tg) andalso (Dg =:= Fg)) of
        true -> St;
        false -> case (Dg =:= Tg) of
            true -> St1 = case (Fg >= 0) of
                true -> St;
                false -> xa_be_x64_load_const_reg(OpF, 11, nil, DataMap, St)
            end,
            xa_be_x64_emit([76, "e", Dg, case (Fg >= 0) of
    true -> Fg;
    false -> 11
end], St1);
            false -> case (Dg =:= Fg) of
                true -> St1_1 = case (Tg >= 0) of
                    true -> St;
                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St)
                end,
                xa_be_x64_emit([76, "ne", Dg, case (Tg >= 0) of
    true -> Tg;
    false -> 11
end], St1_1);
                false -> St1_2 = xa_be_x64_emit_sel_load_gpr(OpF, Dg, Fg, DataMap, St),
                St2 = case (Tg >= 0) of
                    true -> St1_2;
                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St1_2)
                end,
                xa_be_x64_emit([76, "ne", Dg, case (Tg >= 0) of
    true -> Tg;
    false -> 11
end], St2)
            end
        end
    end.

%% Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering.
xa_be_x64_emit_sel_branch(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St) ->
    LfR = xa_be_x64_new_lbl(".Lself_", St),
    Lf = al_car(LfR),
    LdnR = xa_be_x64_new_lbl(".Lseldn_", al_cdr(LfR)),
    Ldn = al_car(LdnR),
    _Th1 = al_cdr(LdnR),
    _Th2 = xa_be_x64_load_op_gpr(OpC, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    _Th3 = xa_be_x64_emit([28, 11, 11], _Th2),
    _Th4 = xa_be_x64_emit([5, "e", Lf], _Th3),
    _Th5 = xa_be_x64_move_op_to_xloc(D0Xloc, OpT, LocMap, Vmap, Fr, nil, DataMap, _Th4),
    _Th6 = xa_be_x64_emit([7, Ldn], _Th5),
    _Th7 = xa_be_x64_emit([0, Lf], _Th6),
    _Th8 = xa_be_x64_move_op_to_xloc(D0Xloc, OpF, LocMap, Vmap, Fr, nil, DataMap, _Th7),
    xa_be_x64_emit([0, Ldn], _Th8).

%% Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch.
xa_be_x64_emit_select(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(D0Xloc),
    case (not ((Dg >= 0) andalso al_truthy(xa_be_x64_sel_arm_ok_p(OpT, LocMap, Vmap, Fr)) andalso al_truthy(xa_be_x64_sel_arm_ok_p(OpF, LocMap, Vmap, Fr)))) of
        true -> xa_be_x64_emit_sel_branch(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St);
        false ->
            Tg = xa_be_x64_sel_op_gpr(OpT, LocMap, Vmap, Fr),
            Fg = xa_be_x64_sel_op_gpr(OpF, LocMap, Vmap, Fr),
            Cg = xa_be_x64_sel_op_gpr(OpC, LocMap, Vmap, Fr),
            SafeT = case (Tg >= 0) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_be_x64_const_flags_safe_p(OpT) end,
            SafeF = case (Fg >= 0) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xa_be_x64_const_flags_safe_p(OpF) end,
            case (al_truthy(SafeT) andalso al_truthy(SafeF)) of
                true -> St1 = case (Cg >= 0) of
                    true -> xa_be_x64_emit([28, Cg, Cg], St);
                    false ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_load_op_gpr(OpC, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                        xa_be_x64_emit([28, 11, 11], _Th2)
                end,
                xa_be_x64_emit_sel_cmov(Dg, OpT, Tg, OpF, Fg, DataMap, St1);
                false -> case ((Cg >= 0) andalso (not (Cg =:= Dg))) of
                    true -> case ((Dg =:= Tg) andalso (Dg =:= Fg)) of
                        true -> St;
                        false -> case (Dg =:= Tg) of
                            true -> St1_1 = case (Fg >= 0) of
                                true -> St;
                                false -> xa_be_x64_load_const_reg(OpF, 11, nil, DataMap, St)
                            end,
                            _Th1_1 = St1_1,
                            _Th2_1 = xa_be_x64_emit([28, Cg, Cg], _Th1_1),
                            xa_be_x64_emit([76, "e", Dg, case (Fg >= 0) of
    true -> Fg;
    false -> 11
end], _Th2_1);
                            false -> case (Dg =:= Fg) of
                                true -> St1_2 = case (Tg >= 0) of
                                    true -> St;
                                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St)
                                end,
                                _Th1_2 = St1_2,
                                _Th2_2 = xa_be_x64_emit([28, Cg, Cg], _Th1_2),
                                xa_be_x64_emit([76, "ne", Dg, case (Tg >= 0) of
    true -> Tg;
    false -> 11
end], _Th2_2);
                                false -> St1_3 = xa_be_x64_emit_sel_load_gpr(OpF, Dg, Fg, DataMap, St),
                                St2 = case (Tg >= 0) of
                                    true -> St1_3;
                                    false -> xa_be_x64_load_const_reg(OpT, 11, nil, DataMap, St1_3)
                                end,
                                _Th1_3 = St2,
                                _Th2_3 = xa_be_x64_emit([28, Cg, Cg], _Th1_3),
                                xa_be_x64_emit([76, "ne", Dg, case (Tg >= 0) of
    true -> Tg;
    false -> 11
end], _Th2_3)
                            end
                        end
                    end;
                    false -> xa_be_x64_emit_sel_branch(D0Xloc, OpC, OpT, OpF, LocMap, Vmap, Fr, DataMap, St)
                end
            end
    end.

%% Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy.
xa_be_x64_emit_memcpy_imm_qwords(Off, Rem, St) ->
    case (Rem < 8) of
        true -> [Off | St];
        false ->
            xa_be_x64_emit_memcpy_imm_qwords(al_wrap((Off + 8)), al_wrap((Rem - 8)), begin
    _Th1 = St,
    _Th2 = xa_be_x64_emit([2, 11, 6, Off], _Th1),
    xa_be_x64_emit([3, 7, Off, 11], _Th2)
end)
    end.

%% Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy.
xa_be_x64_emit_memcpy_imm_bytes(Off, Rem, St) ->
    case (Rem =< 0) of
        true -> St;
        false ->
            xa_be_x64_emit_memcpy_imm_bytes(al_wrap((Off + 1)), al_wrap((Rem - 1)), begin
    _Th1 = St,
    _Th2 = xa_be_x64_emit([38, 11, 6, Off], _Th1),
    xa_be_x64_emit([39, 7, Off, 11], _Th2)
end)
    end.

%% Emit a fully unrolled 8B/4B/1B copy sequence for constant l.memcpy lengths <= 64 bytes.
xa_be_x64_emit_memcpy_imm(Off, Rem, St) ->
    Qr = xa_be_x64_emit_memcpy_imm_qwords(Off, Rem, St),
    Off1 = al_car(Qr),
    St1 = al_cdr(Qr),
    Rem1 = (Rem band 7),
    Has4 = (Rem1 >= 4),
    St2 = case al_truthy(Has4) of
        true ->
            _Th1 = St1,
            _Th2 = xa_be_x64_emit([135, 11, 6, Off1], _Th1),
            xa_be_x64_emit([136, 7, Off1, 11], _Th2);
        false -> St1
    end,
    Off2 = case al_truthy(Has4) of
        true -> al_wrap((Off1 + 4));
        false -> Off1
    end,
    Rem2 = case al_truthy(Has4) of
        true -> al_wrap((Rem1 - 4));
        false -> Rem1
    end,
    xa_be_x64_emit_memcpy_imm_bytes(Off2, Rem2, St2).

%% Fast first-char dispatch in main per-instruction lowering dispatcher
xa_be_x64_lower_inst(Ins, Ipos, AirFn, Ctx, St) ->
    Op0 = xa_air_inst_op(Ins),
    Opstr = case is_list(Op0) of
        true -> Op0;
        false -> al_str(Op0)
    end,
    C0 = case (al_len(Opstr) > 0) of
        true -> al_at(Opstr, 0);
        false -> 0
    end,
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    FnLblMap = al_at(Ctx, 0),
    DataMap = al_at(Ctx, 1),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    Fr = al_at(Ctx, 4),
    RaRes = al_at(Ctx, 5),
    BlkLblMap = al_at(Ctx, 6),
    Bmap = al_at(Ctx, 7),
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
        true -> xa_be_x64_vreg_loc(xa_air_v_dst_name(D0), LocMap, Vmap, Fr);
        false -> nil
    end,
    case (C0 =:= 99) of
        true -> case ((Opstr =:= "call") orelse (Opstr =:= "call.u")) of
            true -> Cname = xa_air_v_callee_name(Args),
            Flbl = xa_be_x64_fn_lbl(Cname, FnLblMap),
            St0 = case (xa_list_len(Dsts) > 1) of
                true -> xa_be_x64_emit([150, 224, 0], St);
                false -> St
            end,
            St1 = begin
                _Th1 = St0,
                _Th2 = xa_be_x64_emit_fixed_args_setup(al_cdr(Args), nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1),
                xa_be_x64_emit([9, Flbl], _Th2)
            end,
            xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St1);
            false -> case (Opstr =:= "call.rt") of
                true -> xa_be_x64_emit_call_rt(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
                false -> case (Opstr =:= "call.clo") of
                    true -> xa_be_x64_emit_call_clo(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
                    false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                end
            end
        end;
        false -> case (C0 =:= 104) of
            true -> case (Opstr =:= "h.const") of
                true -> xa_be_x64_store_const_xloc(D0Xloc, al_car(Args), true, DataMap, St);
                false -> case (Opstr =:= "h.refine") of
                    true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
                    false -> case (Opstr =:= "h.clo.new") of
                        true -> xa_be_x64_emit_clo_new(D0Xloc, Args, FnLblMap, LocMap, Vmap, Fr, DataMap, St);
                        false -> case (Opstr =:= "h.mv.call") of
                            true -> xa_be_x64_emit_call_clo(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
                            false -> case (Opstr =:= "h.arena.enter") of
                                true -> xa_be_x64_emit([9, "rt_arena_enter"], St);
                                false -> case (Opstr =:= "h.arena.exit") of
                                    true -> xa_be_x64_emit_arena_exit(Dsts, Args, Ipos, RaRes, LocMap, Vmap, Fr, DataMap, St);
                                    false -> case (Opstr =:= "h.catch.enter") of
                                        true -> xa_be_x64_emit_catch_enter(Args, BlkLblMap, Bmap, St);
                                        false -> case (Opstr =:= "h.catch.exit") of
                                            true -> _Th1_1 = St,
                                            _Th2_1 = xa_be_x64_emit([70, 11, 208], _Th1_1),
                                            _Th3 = xa_be_x64_emit([2, 11, 11, 0], _Th2_1),
                                            xa_be_x64_emit([71, 208, 11], _Th3);
                                            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> case (C0 =:= 118) of
                true -> case (Opstr =:= "v.load") of
                    true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                    Rem = case al_truthy(HasTy) of
                        true -> al_cdr(Args);
                        false -> Args
                    end,
                    xa_be_x64_emit_v_load(D0Xloc, D0Ty, Rem, LocMap, Vmap, Fr, DataMap, St);
                    false -> case (Opstr =:= "v.store") of
                        true -> HasTy_1 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                        Rem_1 = case al_truthy(HasTy_1) of
                            true -> al_cdr(Args);
                            false -> Args
                        end,
                        Vty = case al_truthy(HasTy_1) of
                            true -> xa_air_v_op_arg1(al_car(Args));
                            false -> xa_air_v_op_type(al_nth(2, Rem_1), Valtbl)
                        end,
                        xa_be_x64_emit_v_store(Vty, Rem_1, LocMap, Vmap, Fr, DataMap, St);
                        false -> case ((Opstr =:= "v.add") orelse (Opstr =:= "v.mul") orelse (Opstr =:= "v.cmpeq")) of
                            true -> xa_be_x64_emit_v_binop(Opstr, D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                            false -> case (Opstr =:= "v.fma") of
                                true -> xa_be_x64_emit_v_fma(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                false -> case (Opstr =:= "v.movemask") of
                                    true -> HasTy_2 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                    SrcOp = case al_truthy(HasTy_2) of
                                        true -> al_nth(1, Args);
                                        false -> al_car(Args)
                                    end,
                                    xa_be_x64_emit_v_movemask(D0Xloc, SrcOp, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                    false -> case (Opstr =:= "v.broadcast") of
                                        true -> HasTy_3 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                        SrcOp_1 = case al_truthy(HasTy_3) of
                                            true -> al_nth(1, Args);
                                            false -> al_car(Args)
                                        end,
                                        xa_be_x64_emit_v_broadcast(D0Xloc, D0Ty, SrcOp_1, LocMap, Vmap, Fr, DataMap, St);
                                        false -> case (Opstr =:= "v.reduce") of
                                            true -> xa_be_x64_emit_v_reduce(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                            false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> case ((Opstr =:= "l.load") orelse (Opstr =:= "l.load.imm")) of
                    true -> xa_be_x64_emit_load(D0Xloc, Args, D0Ty, nil, LocMap, Vmap, Fr, DataMap, St);
                    false -> case (Opstr =:= "l.store") of
                        true -> xa_be_x64_emit_store(Args, nil, LocMap, Vmap, Fr, DataMap, St);
                        false -> case (Opstr =:= "l.add") of
                            true -> xa_be_x64_emit_alu_gpr(23, 11, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                            false -> case (Opstr =:= "l.sub") of
                                true -> xa_be_x64_emit_alu_gpr(24, 12, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                false -> case (Opstr =:= "l.and") of
                                    true -> xa_be_x64_emit_alu_gpr(26, 31, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                    false -> case al_truthy(xa_be_x64_cmp_op_p(Opstr)) of
                                        true -> xa_be_x64_emit_cmp_b1(xa_be_x64_cmp_op_cc(Opstr), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                        false -> case (Opstr =:= "l.alloc") of
                                            true -> xa_be_x64_emit_alloc(D0Xloc, Args, xa_air_inst_attrs(Ins), nil, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                            false -> case (Opstr =:= "l.tag") of
                                                true -> OpA = al_nth(0, Args),
                                                Tg = xa_air_v_op_arg1(al_nth(1, Args)),
                                                Dg = xa_be_x64_op_gpr_id(D0Xloc),
                                                RD = case (Dg >= 0) of
                                                    true -> Dg;
                                                    false -> 11
                                                end,
                                                Ag = case (xa_air_v_op_tag(OpA) =:= var) of
                                                    true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
                                                    false -> -1
                                                end,
                                                case (Tg =:= 0) of
                                                    true -> xa_be_x64_move_op_to_xloc(D0Xloc, OpA, LocMap, Vmap, Fr, nil, DataMap, St);
                                                    false -> case ((Ag >= 0) andalso (not (RD =:= Ag)) andalso al_truthy(xa_be_x64_i32_fits(Tg))) of
                                                        true -> _Th1_2 = St,
                                                        _Th2_2 = xa_be_x64_emit([14, RD, Ag, Tg], _Th1_2),
                                                        xa_be_x64_store_gpr(D0Xloc, RD, _Th2_2);
                                                        false -> _Th1_3 = St,
                                                        _Th2_3 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                                                        _Th3_1 = xa_be_x64_emit([11, RD, Tg], _Th2_3),
                                                        xa_be_x64_store_gpr(D0Xloc, RD, _Th3_1)
                                                    end
                                                end;
                                                false -> case ((Opstr =:= "l.val.bits") orelse (Opstr =:= "l.ptr.to.i64") orelse (Opstr =:= "l.i64.to.ptr") orelse (Opstr =:= "l.val.from.i64")) of
                                                    true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
                                                    false -> case (Opstr =:= "l.ptr.add") of
                                                        true -> xa_be_x64_emit_alu_gpr(23, 11, D0Xloc, al_nth(0, Args), al_nth(1, Args), "i64", LocMap, Vmap, Fr, DataMap, St);
                                                        false -> case (Opstr =:= "l.clo.self") of
                                                            true -> St;
                                                            false -> case (Opstr =:= "l.tc.load") of
                                                                true -> xa_be_x64_emit_tc_load(D0Xloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St);
                                                                false -> case (Opstr =:= "l.tc.store") of
                                                                    true -> xa_be_x64_emit_tc_store(Args, LocMap, Vmap, Fr, DataMap, St);
                                                                    false -> case (Opstr =:= "l.hp.get") of
                                                                        true -> xa_be_x64_store_gpr(D0Xloc, 12, St);
                                                                        false -> case (Opstr =:= "l.hp.set") of
                                                                            true -> xa_be_x64_load_op_gpr(al_car(Args), 12, LocMap, Vmap, Fr, nil, DataMap, St);
                                                                            false -> case (Opstr =:= "l.hl.get") of
                                                                                true -> xa_be_x64_store_gpr(D0Xloc, 13, St);
                                                                                false -> case (Opstr =:= "l.hl.set") of
                                                                                    true -> xa_be_x64_load_op_gpr(al_car(Args), 13, LocMap, Vmap, Fr, nil, DataMap, St);
                                                                                    false -> case (Opstr =:= "l.fp.get") of
                                                                                        true -> xa_be_x64_store_gpr(D0Xloc, 5, St);
                                                                                        false -> case (Opstr =:= "l.alloca") of
                                                                                            true -> Dname = al_str(xa_air_v_dst_name(D0)),
                                                                                            Aoff = maps:get(Dname, xa_be_x64_fr_alloca_map(Fr), nil),
                                                                                            case (Aoff =:= nil orelse Aoff =:= []) of
                                                                                                true -> error(("Missing alloca frame slot for: " ++ Dname));
                                                                                                false ->
                                                                                                    EffOff = (xa_be_x64_fr_alloca_base(Fr) + Aoff),
                                                                                                    Dg_1 = xa_be_x64_op_gpr_id(D0Xloc),
                                                                                                    RD_1 = case (Dg_1 >= 0) of
                                                                                                        true -> Dg_1;
                                                                                                        false -> 11
                                                                                                    end,
                                                                                                    St1_1 = case al_truthy(xa_be_x64_i32_fits(EffOff)) of
                                                                                                        true -> xa_be_x64_emit([14, RD_1, 5, EffOff], St);
                                                                                                        false ->
                                                                                                            _Th1_4 = St,
                                                                                                            _Th2_4 = xa_be_x64_emit([4, RD_1, EffOff], _Th1_4),
                                                                                                            xa_be_x64_emit([23, RD_1, 5], _Th2_4)
                                                                                                    end,
                                                                                                    xa_be_x64_store_gpr(D0Xloc, RD_1, St1_1)
                                                                                            end;
                                                                                            false -> case (Opstr =:= "l.icache.flush") of
                                                                                                true -> St;
                                                                                                false -> case (Opstr =:= "l.sym.addr") of
                                                                                                    true -> Lbl = al_str(xa_air_v_op_arg1(al_nth(0, Args))),
                                                                                                    Dg_2 = xa_be_x64_op_gpr_id(D0Xloc),
                                                                                                    RD_2 = case (Dg_2 >= 0) of
                                                                                                        true -> Dg_2;
                                                                                                        false -> 11
                                                                                                    end,
                                                                                                    _Th1_5 = St,
                                                                                                    _Th2_5 = xa_be_x64_emit([15, RD_2, Lbl], _Th1_5),
                                                                                                    xa_be_x64_store_gpr(D0Xloc, RD_2, _Th2_5);
                                                                                                    false -> case (Opstr =:= "l.fix.word") of
                                                                                                        true -> case al_truthy(xa_be_x64_attr_flag_p(xa_air_inst_attrs(Ins), "tag0")) of
                                                                                                            true -> xa_be_x64_move_op_to_xloc(D0Xloc, al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St);
                                                                                                            false ->
                                                                                                                RD_3 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                    true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                    false -> 11
                                                                                                                end,
                                                                                                                _Th1_6 = St,
                                                                                                                _Th2_6 = xa_be_x64_load_op_gpr(al_car(Args), RD_3, LocMap, Vmap, Fr, nil, DataMap, _Th1_6),
                                                                                                                _Th3_2 = xa_be_x64_emit([31, RD_3, -8], _Th2_6),
                                                                                                                xa_be_x64_store_gpr(D0Xloc, RD_3, _Th3_2)
                                                                                                        end;
                                                                                                        false -> case (Opstr =:= "l.bitcast") of
                                                                                                            true -> HasTy_4 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                            SrcOp_2 = case al_truthy(HasTy_4) of
                                                                                                                true -> al_nth(1, Args);
                                                                                                                false -> al_car(Args)
                                                                                                            end,
                                                                                                            Dty = al_str(D0Ty),
                                                                                                            case ((Dty =:= "f32") andalso (xa_air_v_op_tag(SrcOp_2) =:= 'imm-f')) of
                                                                                                                true -> Dx = xa_be_x64_op_xmm_id(D0Xloc),
                                                                                                                Tx = case (Dx >= 0) of
                                                                                                                    true -> Dx;
                                                                                                                    false -> xa_be_x64_pick_xmm_temp(nil)
                                                                                                                end,
                                                                                                                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                S0 = case (Dx < 0) of
                                                                                                                    true -> xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0, Tx), St);
                                                                                                                    false -> St
                                                                                                                end,
                                                                                                                S1 = begin
                                                                                                                    _Th1_7 = S0,
                                                                                                                    _Th2_7 = xa_be_x64_load_op_xmm_typed(SrcOp_2, "f32", Tx, LocMap, Vmap, Fr, DataMap, _Th1_7),
                                                                                                                    xa_be_x64_store_xmm(D0Xloc, Tx, Fr, _Th2_7)
                                                                                                                end,
                                                                                                                case (Dx < 0) of
                                                                                                                    true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tx, 5, Tmp0), S1);
                                                                                                                    false -> S1
                                                                                                                end;
                                                                                                                false -> case (Dty =:= "i32") of
                                                                                                                    true -> S1_1 = xa_be_x64_move_op_to_xloc(D0Xloc, SrcOp_2, LocMap, Vmap, Fr, nil, DataMap, St),
                                                                                                                    Dg_3 = xa_be_x64_op_gpr_id(D0Xloc),
                                                                                                                    case (Dg_3 >= 0) of
                                                                                                                        true -> xa_be_x64_wrap_reg_width(Dg_3, "i32", true, S1_1);
                                                                                                                        false ->
                                                                                                                            _Th1_8 = S1_1,
                                                                                                                            _Th2_8 = xa_be_x64_load_gpr(D0Xloc, 11, _Th1_8),
                                                                                                                            _Th3_3 = xa_be_x64_wrap_reg_width(11, "i32", true, _Th2_8),
                                                                                                                            xa_be_x64_store_gpr(D0Xloc, 11, _Th3_3)
                                                                                                                    end;
                                                                                                                    false -> xa_be_x64_move_op_to_xloc(D0Xloc, SrcOp_2, LocMap, Vmap, Fr, nil, DataMap, St)
                                                                                                                end
                                                                                                            end;
                                                                                                            false -> case (Opstr =:= "l.zext") of
                                                                                                                true -> HasTy_5 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                SrcOp_3 = case al_truthy(HasTy_5) of
                                                                                                                    true -> al_nth(1, Args);
                                                                                                                    false -> al_car(Args)
                                                                                                                end,
                                                                                                                Sty = al_str(xa_air_v_op_type(SrcOp_3, Valtbl)),
                                                                                                                RD_4 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                    true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                    false -> 11
                                                                                                                end,
                                                                                                                St1_2 = xa_be_x64_load_op_gpr(SrcOp_3, RD_4, LocMap, Vmap, Fr, nil, DataMap, St),
                                                                                                                _Th1_9 = case (not (Sty =:= "b1")) of
                                                                                                                    true -> xa_be_x64_wrap_reg_width(RD_4, Sty, nil, St1_2);
                                                                                                                    false -> case al_truthy(xa_air_opt_l_cmp_result_p(SrcOp_3, Valtbl)) of
                                                                                                                        true -> St1_2;
                                                                                                                        false -> xa_be_x64_emit([31, RD_4, 1], St1_2)
                                                                                                                    end
                                                                                                                end,
                                                                                                                _Th2_9 = xa_be_x64_wrap_reg_width(RD_4, al_str(D0Ty), true, _Th1_9),
                                                                                                                xa_be_x64_store_gpr(D0Xloc, RD_4, _Th2_9);
                                                                                                                false -> case (Opstr =:= "l.sext") of
                                                                                                                    true -> HasTy_6 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                    SrcOp_4 = case al_truthy(HasTy_6) of
                                                                                                                        true -> al_nth(1, Args);
                                                                                                                        false -> al_car(Args)
                                                                                                                    end,
                                                                                                                    Sty_1 = al_str(xa_air_v_op_type(SrcOp_4, Valtbl)),
                                                                                                                    W = case (Sty_1 =:= "i8") of
                                                                                                                        true -> 8;
                                                                                                                        false -> case (Sty_1 =:= "i16") of
                                                                                                                            true -> 16;
                                                                                                                            false -> case (Sty_1 =:= "i32") of
                                                                                                                                true -> 32;
                                                                                                                                false -> 0
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end,
                                                                                                                    Dg_4 = xa_be_x64_op_gpr_id(D0Xloc),
                                                                                                                    RD_5 = case (Dg_4 >= 0) of
                                                                                                                        true -> Dg_4;
                                                                                                                        false -> 11
                                                                                                                    end,
                                                                                                                    Sg = case (xa_air_v_op_tag(SrcOp_4) =:= var) of
                                                                                                                        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(SrcOp_4), LocMap, Vmap, Fr));
                                                                                                                        false -> -1
                                                                                                                    end,
                                                                                                                    case (W > 0) of
                                                                                                                        true ->
                                                                                                                            case (Sg >= 0) of
                                                                                                                                true ->
                                                                                                                                    _Th1_10 = St,
                                                                                                                                    _Th2_10 = xa_be_x64_emit([145, W, RD_5, Sg], _Th1_10),
                                                                                                                                    xa_be_x64_store_gpr(D0Xloc, RD_5, _Th2_10);
                                                                                                                                false ->
                                                                                                                                    _Th1_11 = St,
                                                                                                                                    _Th2_11 = xa_be_x64_load_op_gpr(SrcOp_4, RD_5, LocMap, Vmap, Fr, nil, DataMap, _Th1_11),
                                                                                                                                    _Th3_4 = xa_be_x64_emit([145, W, RD_5, RD_5], _Th2_11),
                                                                                                                                    xa_be_x64_store_gpr(D0Xloc, RD_5, _Th3_4)
                                                                                                                            end;
                                                                                                                        false -> xa_be_x64_move_op_to_xloc(D0Xloc, SrcOp_4, LocMap, Vmap, Fr, nil, DataMap, St)
                                                                                                                    end;
                                                                                                                    false -> case (Opstr =:= "l.trunc") of
                                                                                                                        true -> HasTy_7 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                        SrcOp_5 = case al_truthy(HasTy_7) of
                                                                                                                            true -> al_nth(1, Args);
                                                                                                                            false -> al_car(Args)
                                                                                                                        end,
                                                                                                                        RD_6 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                            true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                            false -> 11
                                                                                                                        end,
                                                                                                                        _Th1_12 = St,
                                                                                                                        _Th2_12 = xa_be_x64_load_op_gpr(SrcOp_5, RD_6, LocMap, Vmap, Fr, nil, DataMap, _Th1_12),
                                                                                                                        _Th3_5 = xa_be_x64_wrap_reg_width(RD_6, al_str(D0Ty), true, _Th2_12),
                                                                                                                        xa_be_x64_store_gpr(D0Xloc, RD_6, _Th3_5);
                                                                                                                        false -> case (Opstr =:= "l.mul") of
                                                                                                                            true -> xa_be_x64_emit_alu_gpr(37, 77, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                            false -> case (Opstr =:= "l.or") of
                                                                                                                                true -> xa_be_x64_emit_alu_gpr(25, 32, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                false -> case (Opstr =:= "l.xor") of
                                                                                                                                    true -> xa_be_x64_emit_alu_gpr(27, 33, D0Xloc, al_nth(0, Args), al_nth(1, Args), al_str(D0Ty), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                    false -> case (Opstr =:= "l.not") of
                                                                                                                                        true -> RD_7 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                            true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                                            false -> 11
                                                                                                                                        end,
                                                                                                                                        _Th1_13 = St,
                                                                                                                                        _Th2_13 = xa_be_x64_load_op_gpr(al_car(Args), RD_7, LocMap, Vmap, Fr, nil, DataMap, _Th1_13),
                                                                                                                                        _Th3_6 = xa_be_x64_emit([62, RD_7], _Th2_13),
                                                                                                                                        _Th4 = xa_be_x64_wrap_reg_width(RD_7, al_str(D0Ty), true, _Th3_6),
                                                                                                                                        xa_be_x64_store_gpr(D0Xloc, RD_7, _Th4);
                                                                                                                                        false -> case (Opstr =:= "l.neg") of
                                                                                                                                            true -> RD_8 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                                                false -> 11
                                                                                                                                            end,
                                                                                                                                            _Th1_14 = St,
                                                                                                                                            _Th2_14 = xa_be_x64_load_op_gpr(al_car(Args), RD_8, LocMap, Vmap, Fr, nil, DataMap, _Th1_14),
                                                                                                                                            _Th3_7 = xa_be_x64_emit([61, RD_8], _Th2_14),
                                                                                                                                            _Th4_1 = xa_be_x64_wrap_reg_width(RD_8, al_str(D0Ty), true, _Th3_7),
                                                                                                                                            xa_be_x64_store_gpr(D0Xloc, RD_8, _Th4_1);
                                                                                                                                            false -> case ((Opstr =:= "l.add.ovf") orelse (Opstr =:= "l.sub.ovf") orelse (Opstr =:= "l.mul.ovf") orelse (Opstr =:= "l.add.c") orelse (Opstr =:= "l.sub.c")) of
                                                                                                                                                true -> D1Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr),
                                                                                                                                                RrOp = case ((Opstr =:= "l.add.ovf") orelse (Opstr =:= "l.add.c")) of
                                                                                                                                                    true -> 23;
                                                                                                                                                    false -> case ((Opstr =:= "l.sub.ovf") orelse (Opstr =:= "l.sub.c")) of
                                                                                                                                                        true -> 24;
                                                                                                                                                        false -> 37
                                                                                                                                                    end
                                                                                                                                                end,
                                                                                                                                                Cc = case ((Opstr =:= "l.add.c") orelse (Opstr =:= "l.sub.c")) of
                                                                                                                                                    true -> "b";
                                                                                                                                                    false -> "o"
                                                                                                                                                end,
                                                                                                                                                xa_be_x64_emit_alu_ovf(RrOp, Cc, D0Xloc, D1Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                false -> case (Opstr =:= "l.shl") of
                                                                                                                                                    true -> xa_be_x64_emit_shift(34, 57, "shl", al_str(D0Ty), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                    false -> case (Opstr =:= "l.shr") of
                                                                                                                                                        true -> xa_be_x64_emit_shift(35, 58, "shr", al_str(D0Ty), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                        false -> case (Opstr =:= "l.sar") of
                                                                                                                                                            true -> xa_be_x64_emit_shift(36, 67, "sar", al_str(D0Ty), D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                            false -> case ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.udiv") orelse (Opstr =:= "l.srem") orelse (Opstr =:= "l.urem")) of
                                                                                                                                                                true -> xa_be_x64_emit_divrem(Opstr, D0Ty, D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                false -> case ((Opstr =:= "l.mulh") orelse (Opstr =:= "l.umulh")) of
                                                                                                                                                                    true -> _Th1_15 = St,
                                                                                                                                                                    _Th2_15 = xa_be_x64_load_op_gpr(al_nth(1, Args), 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_15),
                                                                                                                                                                    _Th3_8 = xa_be_x64_load_op_gpr(al_nth(0, Args), 0, LocMap, Vmap, Fr, nil, DataMap, _Th2_15),
                                                                                                                                                                    _Th4_2 = xa_be_x64_emit([case (Opstr =:= "l.mulh") of
    true -> 64;
    false -> 63
end, 11], _Th3_8),
                                                                                                                                                                    xa_be_x64_store_gpr(D0Xloc, 2, _Th4_2);
                                                                                                                                                                    false -> case (Opstr =:= "l.select") of
                                                                                                                                                                        true -> xa_be_x64_emit_select(D0Xloc, al_nth(0, Args), al_nth(1, Args), al_nth(2, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                        false -> case (Opstr =:= "l.alloc") of
                                                                                                                                                                            true -> xa_be_x64_emit_alloc(D0Xloc, Args, xa_air_inst_attrs(Ins), nil, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                            false -> case (Opstr =:= "l.alloc.fill") of
                                                                                                                                                                                true -> xa_be_x64_emit_alloc(D0Xloc, Args, xa_air_inst_attrs(Ins), true, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                false -> case (Opstr =:= "l.addr") of
                                                                                                                                                                                    true -> RD_9 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                        true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                                                                                        false -> 11
                                                                                                                                                                                    end,
                                                                                                                                                                                    _Th1_16 = St,
                                                                                                                                                                                    _Th2_16 = xa_be_x64_load_op_gpr(al_nth(0, Args), RD_9, LocMap, Vmap, Fr, nil, DataMap, _Th1_16),
                                                                                                                                                                                    _Th3_9 = xa_be_x64_emit([31, RD_9, -8], _Th2_16),
                                                                                                                                                                                    xa_be_x64_store_gpr(D0Xloc, RD_9, _Th3_9);
                                                                                                                                                                                    false -> case ((Opstr =:= "l.load.imm") orelse (Opstr =:= "l.load.vol") orelse (Opstr =:= "l.load.acq") orelse (Opstr =:= "l.load.sc")) of
                                                                                                                                                                                        true -> xa_be_x64_emit_load(D0Xloc, Args, D0Ty, ((Opstr =:= "l.load.acq") orelse (Opstr =:= "l.load.sc")), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                        false -> case (Opstr =:= "l.loadx") of
                                                                                                                                                                                            true -> xa_be_x64_emit_loadx(D0Xloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                            false -> case ((Opstr =:= "l.store.rel") orelse (Opstr =:= "l.store.sc")) of
                                                                                                                                                                                                true -> HasTy_8 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                Mty = case al_truthy(HasTy_8) of
                                                                                                                                                                                                    true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                                                                                                                                                                                                    false -> "i64"
                                                                                                                                                                                                end,
                                                                                                                                                                                                Rem_2 = case al_truthy(HasTy_8) of
                                                                                                                                                                                                    true -> al_cdr(Args);
                                                                                                                                                                                                    false -> Args
                                                                                                                                                                                                end,
                                                                                                                                                                                                case ((Mty =:= "i16") andalso ((Opstr =:= "l.store.rel") orelse (Opstr =:= "l.store.sc"))) of
                                                                                                                                                                                                    true -> xa_be_x64_emit_sub64_atomic("store", "i16", nil, Rem_2, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                    false -> xa_be_x64_emit_store(Args, (Opstr =:= "l.store.sc"), LocMap, Vmap, Fr, DataMap, St)
                                                                                                                                                                                                end;
                                                                                                                                                                                                false -> case (Opstr =:= "l.storex") of
                                                                                                                                                                                                    true -> xa_be_x64_emit_storex(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                    false -> case (Opstr =:= "l.store.wb") of
                                                                                                                                                                                                        true -> xa_be_x64_emit_store_wb(Args, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                        false -> case (Opstr =:= "l.tc.load") of
                                                                                                                                                                                                            true -> xa_be_x64_emit_tc_load(D0Xloc, Args, D0Ty, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                            false -> case (Opstr =:= "l.tc.store") of
                                                                                                                                                                                                                true -> xa_be_x64_emit_tc_store(Args, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                false -> case (Opstr =:= "l.memcpy") of
                                                                                                                                                                                                                    true -> LenOp = al_nth(2, Args),
                                                                                                                                                                                                                    ImmLenP = (xa_air_v_op_tag(LenOp) =:= 'imm-i'),
                                                                                                                                                                                                                    ImmN = case al_truthy(ImmLenP) of
                                                                                                                                                                                                                        true -> xa_air_v_op_arg1(LenOp);
                                                                                                                                                                                                                        false -> 0
                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                    case (al_truthy(ImmLenP) andalso (ImmN =< 0)) of
                                                                                                                                                                                                                        true -> St;
                                                                                                                                                                                                                        false -> case (al_truthy(ImmLenP) andalso (ImmN =< 64)) of
                                                                                                                                                                                                                            true -> _Th1_17 = St,
                                                                                                                                                                                                                            _Th2_17 = xa_be_x64_emit_fixed_args_setup([al_nth(0, Args), al_nth(1, Args)], nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_17),
                                                                                                                                                                                                                            xa_be_x64_emit_memcpy_imm(0, ImmN, _Th2_17);
                                                                                                                                                                                                                            false -> LqR = xa_be_x64_new_lbl(".Lmcpq_", St),
                                                                                                                                                                                                                            Lq = al_car(LqR),
                                                                                                                                                                                                                            LbR = xa_be_x64_new_lbl(".Lmcpb_", al_cdr(LqR)),
                                                                                                                                                                                                                            Lb = al_car(LbR),
                                                                                                                                                                                                                            LbtR = xa_be_x64_new_lbl(".Lmcpt_", al_cdr(LbR)),
                                                                                                                                                                                                                            Lbt = al_car(LbtR),
                                                                                                                                                                                                                            LrepR = xa_be_x64_new_lbl(".Lmcpr_", al_cdr(LbtR)),
                                                                                                                                                                                                                            Lrep = al_car(LrepR),
                                                                                                                                                                                                                            LdnR = xa_be_x64_new_lbl(".Lmcdn_", al_cdr(LrepR)),
                                                                                                                                                                                                                            Ldn = al_car(LdnR),
                                                                                                                                                                                                                            _Th1_18 = al_cdr(LdnR),
                                                                                                                                                                                                                            _Th2_18 = xa_be_x64_emit_fixed_args_setup(Args, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_18),
                                                                                                                                                                                                                            _Th3_10 = xa_be_x64_emit([28, 2, 2], _Th2_18),
                                                                                                                                                                                                                            _Th4_3 = xa_be_x64_emit([5, "le", Ldn], _Th3_10),
                                                                                                                                                                                                                            _Th5 = xa_be_x64_emit([1, 1, 2], _Th4_3),
                                                                                                                                                                                                                            _Th6 = xa_be_x64_emit([10, 1, 64], _Th5),
                                                                                                                                                                                                                            _Th7 = xa_be_x64_emit([5, "ae", Lrep], _Th6),
                                                                                                                                                                                                                            _Th8 = xa_be_x64_emit([35, 1, 3], _Th7),
                                                                                                                                                                                                                            _Th9 = xa_be_x64_emit([5, "e", Lbt], _Th8),
                                                                                                                                                                                                                            _Th10 = xa_be_x64_emit([0, Lq], _Th9),
                                                                                                                                                                                                                            _Th11 = xa_be_x64_emit([2, 11, 6, 0], _Th10),
                                                                                                                                                                                                                            _Th12 = xa_be_x64_emit([3, 7, 0, 11], _Th11),
                                                                                                                                                                                                                            _Th13 = xa_be_x64_emit([11, 6, 8], _Th12),
                                                                                                                                                                                                                            _Th14 = xa_be_x64_emit([11, 7, 8], _Th13),
                                                                                                                                                                                                                            _Th15 = xa_be_x64_emit([12, 1, 1], _Th14),
                                                                                                                                                                                                                            _Th16 = xa_be_x64_emit([5, "ne", Lq], _Th15),
                                                                                                                                                                                                                            _Th17 = xa_be_x64_emit([0, Lbt], _Th16),
                                                                                                                                                                                                                            _Th18 = xa_be_x64_emit([31, 2, 7], _Th17),
                                                                                                                                                                                                                            _Th19 = xa_be_x64_emit([5, "e", Ldn], _Th18),
                                                                                                                                                                                                                            _Th20 = xa_be_x64_emit([0, Lb], _Th19),
                                                                                                                                                                                                                            _Th21 = xa_be_x64_emit([38, 11, 6, 0], _Th20),
                                                                                                                                                                                                                            _Th22 = xa_be_x64_emit([39, 7, 0, 11], _Th21),
                                                                                                                                                                                                                            _Th23 = xa_be_x64_emit([11, 6, 1], _Th22),
                                                                                                                                                                                                                            _Th24 = xa_be_x64_emit([11, 7, 1], _Th23),
                                                                                                                                                                                                                            _Th25 = xa_be_x64_emit([12, 2, 1], _Th24),
                                                                                                                                                                                                                            _Th26 = xa_be_x64_emit([5, "ne", Lb], _Th25),
                                                                                                                                                                                                                            _Th27 = xa_be_x64_emit([7, Ldn], _Th26),
                                                                                                                                                                                                                            _Th28 = xa_be_x64_emit([0, Lrep], _Th27),
                                                                                                                                                                                                                            _Th29 = xa_be_x64_emit([35, 1, 3], _Th28),
                                                                                                                                                                                                                            _Th30 = xa_be_x64_emit([55], _Th29),
                                                                                                                                                                                                                            _Th31 = xa_be_x64_emit([31, 2, 7], _Th30),
                                                                                                                                                                                                                            _Th32 = xa_be_x64_emit([5, "e", Ldn], _Th31),
                                                                                                                                                                                                                            _Th33 = xa_be_x64_emit([1, 1, 2], _Th32),
                                                                                                                                                                                                                            _Th34 = xa_be_x64_emit([54], _Th33),
                                                                                                                                                                                                                            xa_be_x64_emit([0, Ldn], _Th34)
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                    false -> case (Opstr =:= "l.memset") of
                                                                                                                                                                                                                        true -> LqwR = xa_be_x64_new_lbl(".Lmsqw_", St),
                                                                                                                                                                                                                        Lqw = al_car(LqwR),
                                                                                                                                                                                                                        LtlR = xa_be_x64_new_lbl(".Lmstl_", al_cdr(LqwR)),
                                                                                                                                                                                                                        Ltl = al_car(LtlR),
                                                                                                                                                                                                                        LbR_1 = xa_be_x64_new_lbl(".Lmset_", al_cdr(LtlR)),
                                                                                                                                                                                                                        Lb_1 = al_car(LbR_1),
                                                                                                                                                                                                                        LdnR_1 = xa_be_x64_new_lbl(".Lmsdn_", al_cdr(LbR_1)),
                                                                                                                                                                                                                        Ldn_1 = al_car(LdnR_1),
                                                                                                                                                                                                                        _Th1_19 = al_cdr(LdnR_1),
                                                                                                                                                                                                                        _Th2_19 = xa_be_x64_emit_fixed_args_setup(Args, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_19),
                                                                                                                                                                                                                        _Th3_11 = xa_be_x64_emit([28, 2, 2], _Th2_19),
                                                                                                                                                                                                                        _Th4_4 = xa_be_x64_emit([5, "le", Ldn_1], _Th3_11),
                                                                                                                                                                                                                        _Th5_1 = xa_be_x64_emit([10, 2, 8], _Th4_4),
                                                                                                                                                                                                                        _Th6_1 = xa_be_x64_emit([5, "l", Ltl], _Th5_1),
                                                                                                                                                                                                                        _Th7_1 = xa_be_x64_emit([31, 6, 255], _Th6_1),
                                                                                                                                                                                                                        _Th8_1 = xa_be_x64_emit([4, 0, 72340172838076673], _Th7_1),
                                                                                                                                                                                                                        _Th9_1 = xa_be_x64_emit([37, 0, 6], _Th8_1),
                                                                                                                                                                                                                        _Th10_1 = xa_be_x64_emit([0, Lqw], _Th9_1),
                                                                                                                                                                                                                        _Th11_1 = xa_be_x64_emit([3, 7, 0, 0], _Th10_1),
                                                                                                                                                                                                                        _Th12_1 = xa_be_x64_emit([11, 7, 8], _Th11_1),
                                                                                                                                                                                                                        _Th13_1 = xa_be_x64_emit([12, 2, 8], _Th12_1),
                                                                                                                                                                                                                        _Th14_1 = xa_be_x64_emit([10, 2, 8], _Th13_1),
                                                                                                                                                                                                                        _Th15_1 = xa_be_x64_emit([5, "ge", Lqw], _Th14_1),
                                                                                                                                                                                                                        _Th16_1 = xa_be_x64_emit([0, Ltl], _Th15_1),
                                                                                                                                                                                                                        _Th17_1 = xa_be_x64_emit([28, 2, 2], _Th16_1),
                                                                                                                                                                                                                        _Th18_1 = xa_be_x64_emit([5, "e", Ldn_1], _Th17_1),
                                                                                                                                                                                                                        _Th19_1 = xa_be_x64_emit([0, Lb_1], _Th18_1),
                                                                                                                                                                                                                        _Th20_1 = xa_be_x64_emit([39, 7, 0, 6], _Th19_1),
                                                                                                                                                                                                                        _Th21_1 = xa_be_x64_emit([11, 7, 1], _Th20_1),
                                                                                                                                                                                                                        _Th22_1 = xa_be_x64_emit([12, 2, 1], _Th21_1),
                                                                                                                                                                                                                        _Th23_1 = xa_be_x64_emit([5, "ne", Lb_1], _Th22_1),
                                                                                                                                                                                                                        xa_be_x64_emit([0, Ldn_1], _Th23_1);
                                                                                                                                                                                                                        false -> case (Opstr =:= "l.fadd") of
                                                                                                                                                                                                                            true -> F32P = (al_str(D0Ty) =:= "f32"),
                                                                                                                                                                                                                            xa_be_x64_emit_xmm_binop_ex(case al_truthy(F32P) of
    true -> 118;
    false -> 86
end, D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St, case al_truthy(F32P) of
    true -> "f32";
    false -> "f64"
end, nil, nil);
                                                                                                                                                                                                                            false -> case (Opstr =:= "l.fsub") of
                                                                                                                                                                                                                                true -> F32P_1 = (al_str(D0Ty) =:= "f32"),
                                                                                                                                                                                                                                xa_be_x64_emit_xmm_binop_ex(87, D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St, case al_truthy(F32P_1) of
    true -> "f32";
    false -> "f64"
end, F32P_1, nil);
                                                                                                                                                                                                                                false -> case (Opstr =:= "l.fmul") of
                                                                                                                                                                                                                                    true -> F32P_2 = (al_str(D0Ty) =:= "f32"),
                                                                                                                                                                                                                                    xa_be_x64_emit_xmm_binop_ex(case al_truthy(F32P_2) of
    true -> 119;
    false -> 88
end, D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St, case al_truthy(F32P_2) of
    true -> "f32";
    false -> "f64"
end, nil, nil);
                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.fdiv") of
                                                                                                                                                                                                                                        true -> F32P_3 = (al_str(D0Ty) =:= "f32"),
                                                                                                                                                                                                                                        xa_be_x64_emit_xmm_binop_ex(89, D0Xloc, al_nth(0, Args), al_nth(1, Args), LocMap, Vmap, Fr, DataMap, St, case al_truthy(F32P_3) of
    true -> "f32";
    false -> "f64"
end, F32P_3, nil);
                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.fsqrt") of
                                                                                                                                                                                                                                            true -> F32P_4 = (al_str(D0Ty) =:= "f32"),
                                                                                                                                                                                                                                            Ety = case al_truthy(F32P_4) of
                                                                                                                                                                                                                                                true -> "f32";
                                                                                                                                                                                                                                                false -> "f64"
                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                            Dx_1 = xa_be_x64_op_xmm_id(D0Xloc),
                                                                                                                                                                                                                                            Tx_1 = case (Dx_1 >= 0) of
                                                                                                                                                                                                                                                true -> Dx_1;
                                                                                                                                                                                                                                                false -> xa_be_x64_pick_xmm_temp(nil)
                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                            Tmp0_1 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                            S0_1 = case (Dx_1 < 0) of
                                                                                                                                                                                                                                                true -> xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0_1, Tx_1), St);
                                                                                                                                                                                                                                                false -> St
                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                            S1_2 = xa_be_x64_load_op_xmm_typed(al_car(Args), Ety, Tx_1, LocMap, Vmap, Fr, DataMap, S0_1),
                                                                                                                                                                                                                                            S2 = case al_truthy(F32P_4) of
                                                                                                                                                                                                                                                true -> xa_be_x64_emit([116, Tx_1, Tx_1], S1_2);
                                                                                                                                                                                                                                                false -> S1_2
                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                            S3 = xa_be_x64_emit([90, Tx_1, Tx_1], S2),
                                                                                                                                                                                                                                            S4 = case al_truthy(F32P_4) of
                                                                                                                                                                                                                                                true -> xa_be_x64_emit([117, Tx_1, Tx_1], S3);
                                                                                                                                                                                                                                                false -> S3
                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                            S5 = xa_be_x64_store_xmm(D0Xloc, Tx_1, Fr, S4),
                                                                                                                                                                                                                                            case (Dx_1 < 0) of
                                                                                                                                                                                                                                                true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tx_1, 5, Tmp0_1), S5);
                                                                                                                                                                                                                                                false -> S5
                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                            false -> case (Opstr =:= "l.fma") of
                                                                                                                                                                                                                                                true -> xa_be_x64_emit_fma(D0Xloc, D0Ty, al_nth(0, Args), al_nth(1, Args), al_nth(2, Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                false -> case (Opstr =:= "l.fcmp") of
                                                                                                                                                                                                                                                    true -> xa_be_x64_emit_fcmp(D0Xloc, Args, Valtbl, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.cvt.i64.f64") of
                                                                                                                                                                                                                                                        true -> Dx_2 = xa_be_x64_op_gpr_id(D0Xloc),
                                                                                                                                                                                                                                                        RD_10 = case (Dx_2 >= 0) of
                                                                                                                                                                                                                                                            true -> Dx_2;
                                                                                                                                                                                                                                                            false -> 11
                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                        Tx_2 = xa_be_x64_pick_xmm_temp(nil),
                                                                                                                                                                                                                                                        Tmp0_2 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                        S0_2 = begin
                                                                                                                                                                                                                                                            _Th1_20 = St,
                                                                                                                                                                                                                                                            _Th2_20 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0_2, Tx_2), _Th1_20),
                                                                                                                                                                                                                                                            _Th3_12 = xa_be_x64_load_op_xmm(al_car(Args), Tx_2, LocMap, Vmap, Fr, DataMap, _Th2_20),
                                                                                                                                                                                                                                                            _Th4_5 = xa_be_x64_emit([93, RD_10, Tx_2], _Th3_12),
                                                                                                                                                                                                                                                            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tx_2, 5, Tmp0_2), _Th4_5)
                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                        xa_be_x64_store_gpr(D0Xloc, RD_10, S0_2);
                                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.cvt.f64.i64") of
                                                                                                                                                                                                                                                            true -> Dx_3 = xa_be_x64_op_xmm_id(D0Xloc),
                                                                                                                                                                                                                                                            Tx_3 = case (Dx_3 >= 0) of
                                                                                                                                                                                                                                                                true -> Dx_3;
                                                                                                                                                                                                                                                                false -> xa_be_x64_pick_xmm_temp(nil)
                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                            Tmp0_3 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                            S0_3 = case (Dx_3 < 0) of
                                                                                                                                                                                                                                                                true -> xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0_3, Tx_3), St);
                                                                                                                                                                                                                                                                false -> St
                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                            S1_3 = begin
                                                                                                                                                                                                                                                                _Th1_21 = S0_3,
                                                                                                                                                                                                                                                                _Th2_21 = xa_be_x64_load_op_gpr(al_car(Args), 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_21),
                                                                                                                                                                                                                                                                _Th3_13 = xa_be_x64_emit([92, Tx_3, 11], _Th2_21),
                                                                                                                                                                                                                                                                xa_be_x64_store_xmm(D0Xloc, Tx_3, Fr, _Th3_13)
                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                            case (Dx_3 < 0) of
                                                                                                                                                                                                                                                                true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tx_3, 5, Tmp0_3), S1_3);
                                                                                                                                                                                                                                                                false -> S1_3
                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                            false -> case (Opstr =:= "l.cvt.f32.f64") of
                                                                                                                                                                                                                                                                true -> Dx_4 = xa_be_x64_op_xmm_id(D0Xloc),
                                                                                                                                                                                                                                                                Tx_4 = case (Dx_4 >= 0) of
                                                                                                                                                                                                                                                                    true -> Dx_4;
                                                                                                                                                                                                                                                                    false -> xa_be_x64_pick_xmm_temp(nil)
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                Tmp0_4 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                                S0_4 = case (Dx_4 < 0) of
                                                                                                                                                                                                                                                                    true -> xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0_4, Tx_4), St);
                                                                                                                                                                                                                                                                    false -> St
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                S1_4 = begin
                                                                                                                                                                                                                                                                    _Th1_22 = S0_4,
                                                                                                                                                                                                                                                                    _Th2_22 = xa_be_x64_load_op_xmm(al_car(Args), Tx_4, LocMap, Vmap, Fr, DataMap, _Th1_22),
                                                                                                                                                                                                                                                                    _Th3_14 = xa_be_x64_emit([117, Tx_4, Tx_4], _Th2_22),
                                                                                                                                                                                                                                                                    xa_be_x64_store_xmm(D0Xloc, Tx_4, Fr, _Th3_14)
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                case (Dx_4 < 0) of
                                                                                                                                                                                                                                                                    true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tx_4, 5, Tmp0_4), S1_4);
                                                                                                                                                                                                                                                                    false -> S1_4
                                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                                false -> case (Opstr =:= "l.cvt.f64.f32") of
                                                                                                                                                                                                                                                                    true -> Dx_5 = xa_be_x64_op_xmm_id(D0Xloc),
                                                                                                                                                                                                                                                                    Tx_5 = case (Dx_5 >= 0) of
                                                                                                                                                                                                                                                                        true -> Dx_5;
                                                                                                                                                                                                                                                                        false -> xa_be_x64_pick_xmm_temp(nil)
                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                    Tmp0_5 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                                    S0_5 = case (Dx_5 < 0) of
                                                                                                                                                                                                                                                                        true -> xa_be_x64_emit(xa_be_x64_xmm_save_ins(Fr, 5, Tmp0_5, Tx_5), St);
                                                                                                                                                                                                                                                                        false -> St
                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                    S1_5 = begin
                                                                                                                                                                                                                                                                        _Th1_23 = S0_5,
                                                                                                                                                                                                                                                                        _Th2_23 = xa_be_x64_load_op_xmm(al_car(Args), Tx_5, LocMap, Vmap, Fr, DataMap, _Th1_23),
                                                                                                                                                                                                                                                                        _Th3_15 = xa_be_x64_emit([116, Tx_5, Tx_5], _Th2_23),
                                                                                                                                                                                                                                                                        xa_be_x64_store_xmm(D0Xloc, Tx_5, Fr, _Th3_15)
                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                    case (Dx_5 < 0) of
                                                                                                                                                                                                                                                                        true -> xa_be_x64_emit(xa_be_x64_xmm_rest_ins(Fr, Tx_5, 5, Tmp0_5), S1_5);
                                                                                                                                                                                                                                                                        false -> S1_5
                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.popcnt") of
                                                                                                                                                                                                                                                                        true -> RD_11 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                                                            true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                                                            false -> 11
                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                        Dty_1 = al_str(D0Ty),
                                                                                                                                                                                                                                                                        S0_6 = xa_be_x64_load_op_gpr(al_car(Args), 11, LocMap, Vmap, Fr, nil, DataMap, St),
                                                                                                                                                                                                                                                                        S1_6 = case (Dty_1 =:= "i8") of
                                                                                                                                                                                                                                                                            true -> xa_be_x64_emit([31, 11, 255], S0_6);
                                                                                                                                                                                                                                                                            false -> case (Dty_1 =:= "i16") of
                                                                                                                                                                                                                                                                                true -> xa_be_x64_emit([31, 11, 65535], S0_6);
                                                                                                                                                                                                                                                                                false -> case (Dty_1 =:= "i32") of
                                                                                                                                                                                                                                                                                    true -> xa_be_x64_emit([56, 11, 11], S0_6);
                                                                                                                                                                                                                                                                                    false -> S0_6
                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                        _Th1_24 = S1_6,
                                                                                                                                                                                                                                                                        _Th2_24 = xa_be_x64_emit([69, RD_11, 11], _Th1_24),
                                                                                                                                                                                                                                                                        xa_be_x64_store_gpr(D0Xloc, RD_11, _Th2_24);
                                                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.ctz") of
                                                                                                                                                                                                                                                                            true -> RD_12 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                                                                true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                                                                false -> 11
                                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                                            LzeroR = xa_be_x64_new_lbl(".Lctz0_", St),
                                                                                                                                                                                                                                                                            Lzero = al_car(LzeroR),
                                                                                                                                                                                                                                                                            LdnR_2 = xa_be_x64_new_lbl(".Lctzd_", al_cdr(LzeroR)),
                                                                                                                                                                                                                                                                            Ldn_2 = al_car(LdnR_2),
                                                                                                                                                                                                                                                                            _Th1_25 = al_cdr(LdnR_2),
                                                                                                                                                                                                                                                                            _Th2_25 = xa_be_x64_load_op_gpr(al_car(Args), 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_25),
                                                                                                                                                                                                                                                                            _Th3_16 = xa_be_x64_emit([28, 11, 11], _Th2_25),
                                                                                                                                                                                                                                                                            _Th4_6 = xa_be_x64_emit([5, "e", Lzero], _Th3_16),
                                                                                                                                                                                                                                                                            _Th5_2 = xa_be_x64_emit([78, RD_12, 11], _Th4_6),
                                                                                                                                                                                                                                                                            _Th6_2 = xa_be_x64_emit([7, Ldn_2], _Th5_2),
                                                                                                                                                                                                                                                                            _Th7_2 = xa_be_x64_emit([0, Lzero], _Th6_2),
                                                                                                                                                                                                                                                                            _Th8_2 = xa_be_x64_emit([4, RD_12, 64], _Th7_2),
                                                                                                                                                                                                                                                                            _Th9_2 = xa_be_x64_emit([0, Ldn_2], _Th8_2),
                                                                                                                                                                                                                                                                            xa_be_x64_store_gpr(D0Xloc, RD_12, _Th9_2);
                                                                                                                                                                                                                                                                            false -> case (Opstr =:= "l.clz") of
                                                                                                                                                                                                                                                                                true -> xa_be_x64_emit_clz_clean(D0Xloc, al_car(Args), LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                false -> case (Opstr =:= "l.bswap") of
                                                                                                                                                                                                                                                                                    true -> RD_13 = case (xa_be_x64_op_gpr_id(D0Xloc) >= 0) of
                                                                                                                                                                                                                                                                                        true -> xa_be_x64_op_gpr_id(D0Xloc);
                                                                                                                                                                                                                                                                                        false -> 11
                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                    T0 = xa_be_x64_pick_gpr_temp([RD_13]),
                                                                                                                                                                                                                                                                                    Tmp0_6 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                                                    Dty_2 = al_str(D0Ty),
                                                                                                                                                                                                                                                                                    case (Dty_2 =:= "i8") of
                                                                                                                                                                                                                                                                                        true -> _Th1_26 = St,
                                                                                                                                                                                                                                                                                        _Th2_26 = xa_be_x64_load_op_gpr(al_car(Args), RD_13, LocMap, Vmap, Fr, nil, DataMap, _Th1_26),
                                                                                                                                                                                                                                                                                        _Th3_17 = xa_be_x64_wrap_reg_width(RD_13, "i8", true, _Th2_26),
                                                                                                                                                                                                                                                                                        xa_be_x64_store_gpr(D0Xloc, RD_13, _Th3_17);
                                                                                                                                                                                                                                                                                        false -> case (Dty_2 =:= "i16") of
                                                                                                                                                                                                                                                                                            true -> _Th1_27 = St,
                                                                                                                                                                                                                                                                                            _Th2_27 = xa_be_x64_load_op_gpr(al_car(Args), RD_13, LocMap, Vmap, Fr, nil, DataMap, _Th1_27),
                                                                                                                                                                                                                                                                                            _Th3_18 = xa_be_x64_emit([138, RD_13], _Th2_27),
                                                                                                                                                                                                                                                                                            _Th4_7 = xa_be_x64_emit([35, RD_13, 16], _Th3_18),
                                                                                                                                                                                                                                                                                            _Th5_3 = xa_be_x64_wrap_reg_width(RD_13, "i16", true, _Th4_7),
                                                                                                                                                                                                                                                                                            xa_be_x64_store_gpr(D0Xloc, RD_13, _Th5_3);
                                                                                                                                                                                                                                                                                            false -> case (Dty_2 =:= "i32") of
                                                                                                                                                                                                                                                                                                true -> _Th1_28 = St,
                                                                                                                                                                                                                                                                                                _Th2_28 = xa_be_x64_load_op_gpr(al_car(Args), RD_13, LocMap, Vmap, Fr, nil, DataMap, _Th1_28),
                                                                                                                                                                                                                                                                                                _Th3_19 = xa_be_x64_emit([138, RD_13], _Th2_28),
                                                                                                                                                                                                                                                                                                _Th4_8 = xa_be_x64_wrap_reg_width(RD_13, "i32", true, _Th3_19),
                                                                                                                                                                                                                                                                                                xa_be_x64_store_gpr(D0Xloc, RD_13, _Th4_8);
                                                                                                                                                                                                                                                                                                false -> _Th1_29 = St,
                                                                                                                                                                                                                                                                                                _Th2_29 = xa_be_x64_emit([3, 5, Tmp0_6, T0], _Th1_29),
                                                                                                                                                                                                                                                                                                _Th3_20 = xa_be_x64_load_op_gpr(al_car(Args), RD_13, LocMap, Vmap, Fr, nil, DataMap, _Th2_29),
                                                                                                                                                                                                                                                                                                _Th4_9 = xa_be_x64_emit([1, T0, RD_13], _Th3_20),
                                                                                                                                                                                                                                                                                                _Th5_4 = xa_be_x64_emit([138, T0], _Th4_9),
                                                                                                                                                                                                                                                                                                _Th6_3 = xa_be_x64_emit([34, T0, 32], _Th5_4),
                                                                                                                                                                                                                                                                                                _Th7_3 = xa_be_x64_emit([35, RD_13, 32], _Th6_3),
                                                                                                                                                                                                                                                                                                _Th8_3 = xa_be_x64_emit([138, RD_13], _Th7_3),
                                                                                                                                                                                                                                                                                                _Th9_3 = xa_be_x64_emit([25, RD_13, T0], _Th8_3),
                                                                                                                                                                                                                                                                                                _Th10_2 = xa_be_x64_emit([2, T0, 5, Tmp0_6], _Th9_3),
                                                                                                                                                                                                                                                                                                xa_be_x64_store_gpr(D0Xloc, RD_13, _Th10_2)
                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.rotr32") of
                                                                                                                                                                                                                                                                                        true -> Dg_5 = xa_be_x64_op_gpr_id(D0Xloc),
                                                                                                                                                                                                                                                                                        RD_14 = case ((Dg_5 >= 0) andalso (not (Dg_5 =:= 1))) of
                                                                                                                                                                                                                                                                                            true -> Dg_5;
                                                                                                                                                                                                                                                                                            false -> 11
                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                        Dty_3 = al_str(D0Ty),
                                                                                                                                                                                                                                                                                        WrapTy = case (Dty_3 =:= "i32") of
                                                                                                                                                                                                                                                                                            true -> "i32";
                                                                                                                                                                                                                                                                                            false -> "i64"
                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                        case (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') of
                                                                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                                                                Ri = case (Dg_5 >= 0) of
                                                                                                                                                                                                                                                                                                    true -> Dg_5;
                                                                                                                                                                                                                                                                                                    false -> 11
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                _Th1_30 = St,
                                                                                                                                                                                                                                                                                                _Th2_30 = xa_be_x64_load_op_gpr(al_nth(0, Args), Ri, LocMap, Vmap, Fr, nil, DataMap, _Th1_30),
                                                                                                                                                                                                                                                                                                _Th3_21 = xa_be_x64_emit([137, Ri, al_mod(xa_air_v_op_arg1(al_nth(1, Args)), 32)], _Th2_30),
                                                                                                                                                                                                                                                                                                _Th4_10 = xa_be_x64_wrap_reg_width(Ri, WrapTy, true, _Th3_21),
                                                                                                                                                                                                                                                                                                xa_be_x64_store_gpr(D0Xloc, Ri, _Th4_10);
                                                                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                                                                AXloc = case (xa_air_v_op_tag(al_nth(0, Args)) =:= var) of
                                                                                                                                                                                                                                                                                                    true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(al_nth(0, Args)), LocMap, Vmap, Fr);
                                                                                                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                BXloc = case (xa_air_v_op_tag(al_nth(1, Args)) =:= var) of
                                                                                                                                                                                                                                                                                                    true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(al_nth(1, Args)), LocMap, Vmap, Fr);
                                                                                                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                Ag_1 = case (AXloc =:= nil orelse AXloc =:= []) of
                                                                                                                                                                                                                                                                                                    true -> -1;
                                                                                                                                                                                                                                                                                                    false -> xa_be_x64_op_gpr_id(AXloc)
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                Bg = case (BXloc =:= nil orelse BXloc =:= []) of
                                                                                                                                                                                                                                                                                                    true -> -1;
                                                                                                                                                                                                                                                                                                    false -> xa_be_x64_op_gpr_id(BXloc)
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                F0 = case (Bg >= 0) of
                                                                                                                                                                                                                                                                                                    true -> [RD_14, 1, Bg];
                                                                                                                                                                                                                                                                                                    false -> [RD_14, 1]
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                Forb = case (Ag_1 >= 0) of
                                                                                                                                                                                                                                                                                                    true -> [Ag_1 | F0];
                                                                                                                                                                                                                                                                                                    false -> F0
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                T0_1 = xa_be_x64_pick_gpr_temp(Forb),
                                                                                                                                                                                                                                                                                                Tmp0_7 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                                                                Tmp1 = xa_be_x64_fr_tmp1(Fr),
                                                                                                                                                                                                                                                                                                NeedSaveRcx = (not (Dg_5 =:= 1)),
                                                                                                                                                                                                                                                                                                S0_7 = xa_be_x64_emit([3, 5, Tmp0_7, T0_1], St),
                                                                                                                                                                                                                                                                                                S1_7 = case al_truthy(NeedSaveRcx) of
                                                                                                                                                                                                                                                                                                    true -> xa_be_x64_emit([3, 5, Tmp1, 1], S0_7);
                                                                                                                                                                                                                                                                                                    false -> S0_7
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                S2_1 = begin
                                                                                                                                                                                                                                                                                                    _Th1_31 = S1_7,
                                                                                                                                                                                                                                                                                                    _Th2_31 = xa_be_x64_load_op_gpr(al_nth(0, Args), T0_1, LocMap, Vmap, Fr, nil, DataMap, _Th1_31),
                                                                                                                                                                                                                                                                                                    _Th3_22 = xa_be_x64_emit([56, T0_1, T0_1], _Th2_31),
                                                                                                                                                                                                                                                                                                    _Th4_11 = xa_be_x64_load_op_gpr(al_nth(1, Args), 1, LocMap, Vmap, Fr, nil, DataMap, _Th3_22),
                                                                                                                                                                                                                                                                                                    _Th5_5 = xa_be_x64_emit([31, 1, 31], _Th4_11),
                                                                                                                                                                                                                                                                                                    _Th6_4 = xa_be_x64_emit([1, RD_14, T0_1], _Th5_5),
                                                                                                                                                                                                                                                                                                    _Th7_4 = xa_be_x64_emit([58, RD_14], _Th6_4),
                                                                                                                                                                                                                                                                                                    _Th8_4 = xa_be_x64_emit([61, 1], _Th7_4),
                                                                                                                                                                                                                                                                                                    _Th9_4 = xa_be_x64_emit([11, 1, 32], _Th8_4),
                                                                                                                                                                                                                                                                                                    _Th10_3 = xa_be_x64_emit([31, 1, 31], _Th9_4),
                                                                                                                                                                                                                                                                                                    _Th11_2 = xa_be_x64_emit([57, T0_1], _Th10_3),
                                                                                                                                                                                                                                                                                                    _Th12_2 = xa_be_x64_emit([56, T0_1, T0_1], _Th11_2),
                                                                                                                                                                                                                                                                                                    _Th13_2 = xa_be_x64_emit([25, RD_14, T0_1], _Th12_2),
                                                                                                                                                                                                                                                                                                    xa_be_x64_wrap_reg_width(RD_14, WrapTy, true, _Th13_2)
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                S3_1 = case al_truthy(NeedSaveRcx) of
                                                                                                                                                                                                                                                                                                    true -> xa_be_x64_emit([2, 1, 5, Tmp1], S2_1);
                                                                                                                                                                                                                                                                                                    false -> S2_1
                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                _Th1_32 = S3_1,
                                                                                                                                                                                                                                                                                                _Th2_32 = xa_be_x64_emit([2, T0_1, 5, Tmp0_7], _Th1_32),
                                                                                                                                                                                                                                                                                                xa_be_x64_store_gpr(D0Xloc, RD_14, _Th2_32)
                                                                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.cycles") of
                                                                                                                                                                                                                                                                                            true -> _Th1_33 = St,
                                                                                                                                                                                                                                                                                            _Th2_33 = xa_be_x64_emit([68], _Th1_33),
                                                                                                                                                                                                                                                                                            _Th3_23 = xa_be_x64_emit([34, 2, 32], _Th2_33),
                                                                                                                                                                                                                                                                                            _Th4_12 = xa_be_x64_emit([25, 0, 2], _Th3_23),
                                                                                                                                                                                                                                                                                            xa_be_x64_store_gpr(D0Xloc, 0, _Th4_12);
                                                                                                                                                                                                                                                                                            false -> case (Opstr =:= "l.cpu.has") of
                                                                                                                                                                                                                                                                                                true -> xa_be_x64_emit_cpu_has(D0Xloc, Args, Fr, St);
                                                                                                                                                                                                                                                                                                false -> case (Opstr =:= "l.sys") of
                                                                                                                                                                                                                                                                                                    true -> SysRegs = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"],
                                                                                                                                                                                                                                                                                                    A0 = al_car(Args),
                                                                                                                                                                                                                                                                                                    SysArgs = case (xa_air_v_op_tag(A0) =:= 'imm-sym') of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            Sname = string:lowercase(xa_air_v_op_arg1(A0)),
                                                                                                                                                                                                                                                                                                            Snum = xa_be_x64_sys_num(Sname),
                                                                                                                                                                                                                                                                                                            case (Snum =:= nil orelse Snum =:= []) of
                                                                                                                                                                                                                                                                                                                true -> error(("Unknown Linux x86-64 syscall name in l.sys: " ++ Sname));
                                                                                                                                                                                                                                                                                                                false -> [['imm-i', Snum] | al_cdr(Args)]
                                                                                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                                                                                        false -> Args
                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                    Sp = xa_be_x64_mv_reg_pairs_typed(SysArgs, SysRegs, nil, LocMap, Vmap, nil, nil),
                                                                                                                                                                                                                                                                                                    Movs = case al_null(al_car(Sp)) of
                                                                                                                                                                                                                                                                                                        true -> nil;
                                                                                                                                                                                                                                                                                                        false -> xa_air_ra_resolve_parcopy(al_car(Sp), "r11")
                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                    _Th1_34 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                                                                                                                                                                                                                                                                                                        true -> error(("Syscall parcopy error: " ++ al_nth(1, Movs)));
                                                                                                                                                                                                                                                                                                        false -> xa_be_x64_emit_parcopy_movs(Movs, Fr, St)
                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                    _Th2_34 = xa_be_x64_load_imm_typed_args(al_cdr(Sp), LocMap, Vmap, Fr, DataMap, _Th1_34),
                                                                                                                                                                                                                                                                                                    _Th3_24 = xa_be_x64_emit([53], _Th2_34),
                                                                                                                                                                                                                                                                                                    xa_be_x64_store_gpr(D0Xloc, 0, _Th3_24);
                                                                                                                                                                                                                                                                                                    false -> case (Opstr =:= "l.fence") of
                                                                                                                                                                                                                                                                                                        true -> Ord = begin
                                                                                                                                                                                                                                                                                                            H = xa_air_v_get_attr(xa_air_inst_attrs(Ins), "ord"),
                                                                                                                                                                                                                                                                                                            case (H =:= nil orelse H =:= []) of
                                                                                                                                                                                                                                                                                                                true -> "sc";
                                                                                                                                                                                                                                                                                                                false -> al_str(al_cdr(H))
                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                                        case ((Ord =:= "sc") orelse (Ord =:= "acqrel")) of
                                                                                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                                                                                _Th1_35 = St,
                                                                                                                                                                                                                                                                                                                _Th2_35 = xa_be_x64_emit([4, 11, 0], _Th1_35),
                                                                                                                                                                                                                                                                                                                xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(Fr), 11], _Th2_35);
                                                                                                                                                                                                                                                                                                            false -> St
                                                                                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                                                                                        false -> case (Opstr =:= "l.spin-hint") of
                                                                                                                                                                                                                                                                                                            true -> xa_be_x64_emit([75], St);
                                                                                                                                                                                                                                                                                                            false -> case ((Opstr =:= "l.xchg") orelse (Opstr =:= "l.xadd")) of
                                                                                                                                                                                                                                                                                                                true -> HasTy_9 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                                                                                                                                Mty_1 = case al_truthy(HasTy_9) of
                                                                                                                                                                                                                                                                                                                    true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                                                                                                                                                                                                                                                                                                                    false -> al_str(D0Ty)
                                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                                Rem_3 = case al_truthy(HasTy_9) of
                                                                                                                                                                                                                                                                                                                    true -> al_cdr(Args);
                                                                                                                                                                                                                                                                                                                    false -> Args
                                                                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                                                                case ((Mty_1 =:= "b1") orelse (Mty_1 =:= "i8") orelse (Mty_1 =:= "i16") orelse (Mty_1 =:= "i32") orelse (Mty_1 =:= "f32")) of
                                                                                                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                                                                                                        xa_be_x64_emit_sub64_atomic(case (Opstr =:= "l.xchg") of
    true -> "xchg";
    false -> "xadd"
end, Mty_1, Dsts, Rem_3, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                                                                                                        OpBase = al_nth(0, Rem_3),
                                                                                                                                                                                                                                                                                                                        OpOff = al_nth(1, Rem_3),
                                                                                                                                                                                                                                                                                                                        OpVal = al_nth(2, Rem_3),
                                                                                                                                                                                                                                                                                                                        Dg_6 = xa_be_x64_op_gpr_id(D0Xloc),
                                                                                                                                                                                                                                                                                                                        T0_2 = case (Dg_6 >= 0) of
                                                                                                                                                                                                                                                                                                                            true -> Dg_6;
                                                                                                                                                                                                                                                                                                                            false -> xa_be_x64_pick_gpr_temp(nil)
                                                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                                                        Tmp0_8 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                                                                                        LckOp = case (Opstr =:= "l.xchg") of
                                                                                                                                                                                                                                                                                                                            true -> 73;
                                                                                                                                                                                                                                                                                                                            false -> 72
                                                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                                                        S0_8 = case (Dg_6 < 0) of
                                                                                                                                                                                                                                                                                                                            true -> xa_be_x64_emit([3, 5, Tmp0_8, T0_2], St);
                                                                                                                                                                                                                                                                                                                            false -> St
                                                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                                                        S1_8 = begin
                                                                                                                                                                                                                                                                                                                            _Th1_36 = S0_8,
                                                                                                                                                                                                                                                                                                                            _Th2_36 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_36),
                                                                                                                                                                                                                                                                                                                            _Th3_25 = xa_be_x64_load_op_gpr(OpVal, T0_2, LocMap, Vmap, Fr, nil, DataMap, _Th2_36),
                                                                                                                                                                                                                                                                                                                            _Th4_13 = xa_be_x64_emit([LckOp, 11, 0, T0_2], _Th3_25),
                                                                                                                                                                                                                                                                                                                            xa_be_x64_store_gpr(D0Xloc, T0_2, _Th4_13)
                                                                                                                                                                                                                                                                                                                        end,
                                                                                                                                                                                                                                                                                                                        case (Dg_6 < 0) of
                                                                                                                                                                                                                                                                                                                            true -> xa_be_x64_emit([2, T0_2, 5, Tmp0_8], S1_8);
                                                                                                                                                                                                                                                                                                                            false -> S1_8
                                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                                                                                false -> case (Opstr =:= "l.cas") of
                                                                                                                                                                                                                                                                                                                    true -> HasTy_10 = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
                                                                                                                                                                                                                                                                                                                    Mty_2 = case al_truthy(HasTy_10) of
                                                                                                                                                                                                                                                                                                                        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                                                                                                                                                                                                                                                                                                                        false -> al_str(D0Ty)
                                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                                    Rem_4 = case al_truthy(HasTy_10) of
                                                                                                                                                                                                                                                                                                                        true -> al_cdr(Args);
                                                                                                                                                                                                                                                                                                                        false -> Args
                                                                                                                                                                                                                                                                                                                    end,
                                                                                                                                                                                                                                                                                                                    case ((Mty_2 =:= "b1") orelse (Mty_2 =:= "i8") orelse (Mty_2 =:= "i16") orelse (Mty_2 =:= "i32") orelse (Mty_2 =:= "f32")) of
                                                                                                                                                                                                                                                                                                                        true -> xa_be_x64_emit_sub64_atomic("cas", Mty_2, Dsts, Rem_4, LocMap, Vmap, Fr, DataMap, St);
                                                                                                                                                                                                                                                                                                                        false ->
                                                                                                                                                                                                                                                                                                                            OpBase_1 = al_nth(0, Rem_4),
                                                                                                                                                                                                                                                                                                                            OpOff_1 = al_nth(1, Rem_4),
                                                                                                                                                                                                                                                                                                                            OpOld = al_nth(2, Rem_4),
                                                                                                                                                                                                                                                                                                                            OpNew = al_nth(3, Rem_4),
                                                                                                                                                                                                                                                                                                                            Og = case (xa_air_v_op_tag(OpOld) =:= var) of
                                                                                                                                                                                                                                                                                                                                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOld), LocMap, Vmap, Fr));
                                                                                                                                                                                                                                                                                                                                false -> -1
                                                                                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                                                                                            T0_3 = xa_be_x64_pick_gpr_temp(case (Og >= 0) of
    true -> [0, Og];
    false -> [0]
end),
                                                                                                                                                                                                                                                                                                                            Tmp0_9 = xa_be_x64_fr_tmp0(Fr),
                                                                                                                                                                                                                                                                                                                            S1_9 = begin
                                                                                                                                                                                                                                                                                                                                _Th1_37 = St,
                                                                                                                                                                                                                                                                                                                                _Th2_37 = xa_be_x64_emit([3, 5, Tmp0_9, T0_3], _Th1_37),
                                                                                                                                                                                                                                                                                                                                _Th3_26 = xa_be_x64_emit_addr_add(11, OpBase_1, OpOff_1, LocMap, Vmap, Fr, DataMap, _Th2_37),
                                                                                                                                                                                                                                                                                                                                _Th4_14 = xa_be_x64_load_op_gpr(OpNew, T0_3, LocMap, Vmap, Fr, nil, DataMap, _Th3_26),
                                                                                                                                                                                                                                                                                                                                _Th5_6 = xa_be_x64_load_op_gpr(OpOld, 0, LocMap, Vmap, Fr, nil, DataMap, _Th4_14),
                                                                                                                                                                                                                                                                                                                                _Th6_5 = xa_be_x64_emit([74, 11, 0, T0_3], _Th5_6),
                                                                                                                                                                                                                                                                                                                                _Th7_5 = xa_be_x64_emit([2, T0_3, 5, Tmp0_9], _Th6_5),
                                                                                                                                                                                                                                                                                                                                xa_be_x64_store_gpr(D0Xloc, 0, _Th7_5)
                                                                                                                                                                                                                                                                                                                            end,
                                                                                                                                                                                                                                                                                                                            case (xa_list_len(Dsts) >= 2) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    D1Xloc_1 = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_nth(1, Dsts)), LocMap, Vmap, Fr),
                                                                                                                                                                                                                                                                                                                                    D1g = xa_be_x64_op_gpr_id(D1Xloc_1),
                                                                                                                                                                                                                                                                                                                                    case (D1g >= 0) of
                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                            _Th1_38 = S1_9,
                                                                                                                                                                                                                                                                                                                                            _Th2_38 = xa_be_x64_emit([140, "e", D1g], _Th1_38),
                                                                                                                                                                                                                                                                                                                                            xa_be_x64_emit([141, D1g], _Th2_38);
                                                                                                                                                                                                                                                                                                                                        false ->
                                                                                                                                                                                                                                                                                                                                            _Th1_39 = S1_9,
                                                                                                                                                                                                                                                                                                                                            _Th2_39 = xa_be_x64_emit([3, 5, Tmp0_9, T0_3], _Th1_39),
                                                                                                                                                                                                                                                                                                                                            _Th3_27 = xa_be_x64_emit([140, "e", T0_3], _Th2_39),
                                                                                                                                                                                                                                                                                                                                            _Th4_15 = xa_be_x64_emit([141, T0_3], _Th3_27),
                                                                                                                                                                                                                                                                                                                                            _Th5_7 = xa_be_x64_store_gpr(D1Xloc_1, T0_3, _Th4_15),
                                                                                                                                                                                                                                                                                                                                            xa_be_x64_emit([2, T0_3, 5, Tmp0_9], _Th5_7)
                                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                                false -> S1_9
                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                                                                                    false -> error(("Unsupported AIR-L instruction in xa_be_x64: " ++ Opstr))
                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
xa_be_x64_sys_num(Sname) ->
    case (Sname =:= "read") of
        true -> 0;
        false -> case (Sname =:= "write") of
            true -> 1;
            false -> case (Sname =:= "open") of
                true -> 2;
                false -> case (Sname =:= "close") of
                    true -> 3;
                    false -> case (Sname =:= "stat") of
                        true -> 4;
                        false -> case (Sname =:= "fstat") of
                            true -> 5;
                            false -> case (Sname =:= "lstat") of
                                true -> 6;
                                false -> case (Sname =:= "poll") of
                                    true -> 7;
                                    false -> case (Sname =:= "lseek") of
                                        true -> 8;
                                        false -> case (Sname =:= "mmap") of
                                            true -> 9;
                                            false -> case (Sname =:= "mprotect") of
                                                true -> 10;
                                                false -> case (Sname =:= "munmap") of
                                                    true -> 11;
                                                    false -> case (Sname =:= "brk") of
                                                        true -> 12;
                                                        false -> case (Sname =:= "rt_sigaction") of
                                                            true -> 13;
                                                            false -> case (Sname =:= "ioctl") of
                                                                true -> 16;
                                                                false -> case (Sname =:= "pread64") of
                                                                    true -> 17;
                                                                    false -> case (Sname =:= "pwrite64") of
                                                                        true -> 18;
                                                                        false -> case (Sname =:= "pipe") of
                                                                            true -> 22;
                                                                            false -> case (Sname =:= "sched_yield") of
                                                                                true -> 24;
                                                                                false -> case (Sname =:= "dup") of
                                                                                    true -> 32;
                                                                                    false -> case (Sname =:= "dup2") of
                                                                                        true -> 33;
                                                                                        false -> case (Sname =:= "nanosleep") of
                                                                                            true -> 35;
                                                                                            false -> case (Sname =:= "getpid") of
                                                                                                true -> 39;
                                                                                                false -> case (Sname =:= "socket") of
                                                                                                    true -> 41;
                                                                                                    false -> case (Sname =:= "connect") of
                                                                                                        true -> 42;
                                                                                                        false -> case (Sname =:= "accept") of
                                                                                                            true -> 43;
                                                                                                            false -> case (Sname =:= "sendto") of
                                                                                                                true -> 44;
                                                                                                                false -> case (Sname =:= "recvfrom") of
                                                                                                                    true -> 45;
                                                                                                                    false -> case (Sname =:= "shutdown") of
                                                                                                                        true -> 48;
                                                                                                                        false -> case (Sname =:= "bind") of
                                                                                                                            true -> 49;
                                                                                                                            false -> case (Sname =:= "listen") of
                                                                                                                                true -> 50;
                                                                                                                                false -> case (Sname =:= "setsockopt") of
                                                                                                                                    true -> 54;
                                                                                                                                    false -> case (Sname =:= "getsockopt") of
                                                                                                                                        true -> 55;
                                                                                                                                        false -> case (Sname =:= "clone") of
                                                                                                                                            true -> 56;
                                                                                                                                            false -> case (Sname =:= "fork") of
                                                                                                                                                true -> 57;
                                                                                                                                                false -> case (Sname =:= "execve") of
                                                                                                                                                    true -> 59;
                                                                                                                                                    false -> case (Sname =:= "exit") of
                                                                                                                                                        true -> 60;
                                                                                                                                                        false -> case (Sname =:= "wait4") of
                                                                                                                                                            true -> 61;
                                                                                                                                                            false -> case (Sname =:= "kill") of
                                                                                                                                                                true -> 62;
                                                                                                                                                                false -> case (Sname =:= "fcntl") of
                                                                                                                                                                    true -> 72;
                                                                                                                                                                    false -> case (Sname =:= "flock") of
                                                                                                                                                                        true -> 73;
                                                                                                                                                                        false -> case (Sname =:= "fsync") of
                                                                                                                                                                            true -> 74;
                                                                                                                                                                            false -> case (Sname =:= "fdatasync") of
                                                                                                                                                                                true -> 75;
                                                                                                                                                                                false -> case (Sname =:= "ftruncate") of
                                                                                                                                                                                    true -> 77;
                                                                                                                                                                                    false -> case (Sname =:= "getcwd") of
                                                                                                                                                                                        true -> 79;
                                                                                                                                                                                        false -> case (Sname =:= "chdir") of
                                                                                                                                                                                            true -> 80;
                                                                                                                                                                                            false -> case (Sname =:= "rename") of
                                                                                                                                                                                                true -> 82;
                                                                                                                                                                                                false -> case (Sname =:= "mkdir") of
                                                                                                                                                                                                    true -> 83;
                                                                                                                                                                                                    false -> case (Sname =:= "rmdir") of
                                                                                                                                                                                                        true -> 84;
                                                                                                                                                                                                        false -> case (Sname =:= "unlink") of
                                                                                                                                                                                                            true -> 87;
                                                                                                                                                                                                            false -> case (Sname =:= "readlink") of
                                                                                                                                                                                                                true -> 89;
                                                                                                                                                                                                                false -> case (Sname =:= "chmod") of
                                                                                                                                                                                                                    true -> 90;
                                                                                                                                                                                                                    false -> case (Sname =:= "fchmod") of
                                                                                                                                                                                                                        true -> 91;
                                                                                                                                                                                                                        false -> case (Sname =:= "umask") of
                                                                                                                                                                                                                            true -> 95;
                                                                                                                                                                                                                            false -> case (Sname =:= "getrlimit") of
                                                                                                                                                                                                                                true -> 97;
                                                                                                                                                                                                                                false -> case (Sname =:= "getuid") of
                                                                                                                                                                                                                                    true -> 102;
                                                                                                                                                                                                                                    false -> case (Sname =:= "getgid") of
                                                                                                                                                                                                                                        true -> 104;
                                                                                                                                                                                                                                        false -> case (Sname =:= "geteuid") of
                                                                                                                                                                                                                                            true -> 107;
                                                                                                                                                                                                                                            false -> case (Sname =:= "getegid") of
                                                                                                                                                                                                                                                true -> 108;
                                                                                                                                                                                                                                                false -> case (Sname =:= "getppid") of
                                                                                                                                                                                                                                                    true -> 110;
                                                                                                                                                                                                                                                    false -> case (Sname =:= "prctl") of
                                                                                                                                                                                                                                                        true -> 157;
                                                                                                                                                                                                                                                        false -> case (Sname =:= "arch_prctl") of
                                                                                                                                                                                                                                                            true -> 158;
                                                                                                                                                                                                                                                            false -> case (Sname =:= "gettid") of
                                                                                                                                                                                                                                                                true -> 186;
                                                                                                                                                                                                                                                                false -> case (Sname =:= "futex") of
                                                                                                                                                                                                                                                                    true -> 202;
                                                                                                                                                                                                                                                                    false -> case (Sname =:= "getdents64") of
                                                                                                                                                                                                                                                                        true -> 217;
                                                                                                                                                                                                                                                                        false -> case (Sname =:= "clock_gettime") of
                                                                                                                                                                                                                                                                            true -> 228;
                                                                                                                                                                                                                                                                            false -> case (Sname =:= "exit_group") of
                                                                                                                                                                                                                                                                                true -> 231;
                                                                                                                                                                                                                                                                                false -> case (Sname =:= "openat") of
                                                                                                                                                                                                                                                                                    true -> 257;
                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "mkdirat") of
                                                                                                                                                                                                                                                                                        true -> 258;
                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "newfstatat") of
                                                                                                                                                                                                                                                                                            true -> 262;
                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "unlinkat") of
                                                                                                                                                                                                                                                                                                true -> 263;
                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "renameat") of
                                                                                                                                                                                                                                                                                                    true -> 264;
                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "readlinkat") of
                                                                                                                                                                                                                                                                                                        true -> 267;
                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "fchmodat") of
                                                                                                                                                                                                                                                                                                            true -> 268;
                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "ppoll") of
                                                                                                                                                                                                                                                                                                                true -> 271;
                                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "accept4") of
                                                                                                                                                                                                                                                                                                                    true -> 288;
                                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "dup3") of
                                                                                                                                                                                                                                                                                                                        true -> 292;
                                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "pipe2") of
                                                                                                                                                                                                                                                                                                                            true -> 293;
                                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "prlimit64") of
                                                                                                                                                                                                                                                                                                                                true -> 302;
                                                                                                                                                                                                                                                                                                                                false -> case (Sname =:= "renameat2") of
                                                                                                                                                                                                                                                                                                                                    true -> 316;
                                                                                                                                                                                                                                                                                                                                    false -> case (Sname =:= "seccomp") of
                                                                                                                                                                                                                                                                                                                                        true -> 317;
                                                                                                                                                                                                                                                                                                                                        false -> case (Sname =:= "getrandom") of
                                                                                                                                                                                                                                                                                                                                            true -> 318;
                                                                                                                                                                                                                                                                                                                                            false -> case (Sname =:= "statx") of
                                                                                                                                                                                                                                                                                                                                                true -> 332;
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
                                                    end
                                                end
                                            end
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

%% Exact hardware FMA (via rt_has_avx2_fma) + clean scalar fallback
xa_be_x64_emit_fma(DstXloc, D0Ty, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St) ->
    Ety = case (al_str(D0Ty) =:= "f32") of
        true -> "f32";
        false -> "f64"
    end,
    xa_be_x64_emit_hw_fma_core(nil, Ety, DstXloc, OpA, OpB, OpC, LocMap, Vmap, Fr, DataMap, St).

%% Collect (dst-param-loc . src-arg-loc) parallel-copy pairs for variable arguments on a block edge.
xa_be_x64_bref_var_pairs(Bparams, ArgOps, Vmap, LocMap, VrepM, Acc) ->
    case ((Bparams =:= nil orelse Bparams =:= []) orelse (ArgOps =:= nil orelse ArgOps =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Bparams),
            Aop = al_car(ArgOps),
            case (not (xa_air_v_op_tag(Aop) =:= var)) of
                true -> xa_be_x64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, Acc);
                false ->
                    Dvid = maps:get(xa_air_v_param_name(P), Vmap, nil),
                    Svid = maps:get(xa_air_v_op_arg1(Aop), Vmap, nil),
                    case ((Dvid =:= nil orelse Dvid =:= []) orelse (Svid =:= nil orelse Svid =:= [])) of
                        true -> xa_be_x64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, Acc);
                        false ->
                            Dloc = maps:get(Dvid, LocMap, nil),
                            Sloc = maps:get(Svid, LocMap, nil),
                            case ((Dloc =:= nil orelse Dloc =:= []) orelse (Sloc =:= nil orelse Sloc =:= [])) of
                                true -> xa_be_x64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, Acc);
                                false -> xa_be_x64_bref_var_pairs(al_cdr(Bparams), al_cdr(ArgOps), Vmap, LocMap, VrepM, [[xa_air_ra_parcopy_tag_loc(Dvid, Dloc, VrepM) | xa_air_ra_parcopy_tag_loc(Svid, Sloc, VrepM)] | Acc])
                            end
                    end
            end
    end.

%% Resolve SSA block-argument variable transfers on an outgoing edge into a cycle-free move list.
xa_be_x64_bref_edge_movs(Bref, AirFn, Ctx) ->
    Bname = xa_air_v_op_arg1(Bref),
    Bargs = xa_air_v_op_arg2(Bref),
    case (Bargs =:= nil orelse Bargs =:= []) of
        true -> nil;
        false ->
            DstBid = maps:get(Bname, al_at(Ctx, 7), nil),
            Dblk = xa_air_v_blk_at(xa_air_fn_blocks(AirFn), DstBid),
            LocMap = al_at(Ctx, 2),
            Vmap = al_at(Ctx, 3),
            VrepM = xa_be_x64_fr_vrep_m(al_at(Ctx, 4)),
            Pairs = xa_be_x64_bref_var_pairs(xa_air_blk_params(Dblk), Bargs, Vmap, LocMap, VrepM, nil),
            case (Pairs =:= nil orelse Pairs =:= []) of
                true -> nil;
                false ->
                    Movs = xa_air_ra_resolve_parcopy(Pairs, "r11"),
                    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                        true -> error(("Edge parcopy error: " ++ al_nth(1, Movs)));
                        false -> Movs
                    end
            end
    end.

%% Materialize constant block arguments into their target block-parameter locations on an outgoing edge.
xa_be_x64_const_edge_args(Bparams, ArgOps, LocMap, Vmap, Fr, DataMap, St) ->
    case ((Bparams =:= nil orelse Bparams =:= []) orelse (ArgOps =:= nil orelse ArgOps =:= [])) of
        true -> St;
        false ->
            P = al_car(Bparams),
            Aop = al_car(ArgOps),
            case (xa_air_v_op_tag(Aop) =:= var) of
                true -> xa_be_x64_const_edge_args(al_cdr(Bparams), al_cdr(ArgOps), LocMap, Vmap, Fr, DataMap, St);
                false ->
                    Ploc = xa_be_x64_vreg_loc(xa_air_v_param_name(P), LocMap, Vmap, Fr),
                    BoxP = xa_air_v_type_is_p(xa_air_v_param_type(P), "val"),
                    xa_be_x64_const_edge_args(al_cdr(Bparams), al_cdr(ArgOps), LocMap, Vmap, Fr, DataMap, xa_be_x64_move_op_to_xloc(Ploc, Aop, LocMap, Vmap, Fr, BoxP, DataMap, St))
            end
    end.

%% Return true if a block reference passes any non-variable (constant) edge argument.
xa_be_x64_edge_has_const_p(ArgOps) ->
    case (ArgOps =:= nil orelse ArgOps =:= []) of
        true -> nil;
        false -> case (not (xa_air_v_op_tag(al_car(ArgOps)) =:= var)) of
            true -> true;
            false -> xa_be_x64_edge_has_const_p(al_cdr(ArgOps))
        end
    end.

%% Check whether branching to a block reference requires emitting any variable or constant edge copies.
xa_be_x64_bref_has_copies_p(Bref, AirFn, Ctx) ->
    Bargs = xa_air_v_op_arg2(Bref),
    case (Bargs =:= nil orelse Bargs =:= []) of
        true -> nil;
        false -> case xa_be_x64_edge_has_const_p(Bargs) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_pairp(xa_be_x64_bref_edge_movs(Bref, AirFn, Ctx)) end
    end.

%% Emit pre-resolved variable parcopy moves followed by constant argument materializations for an edge.
xa_be_x64_emit_edge_copies_movs(Movs, Bref, AirFn, Ctx, St) ->
    Bname = xa_air_v_op_arg1(Bref),
    Bargs = xa_air_v_op_arg2(Bref),
    Bmap = al_at(Ctx, 7),
    DstBid = maps:get(Bname, Bmap, nil),
    Fr = al_at(Ctx, 4),
    St1 = xa_be_x64_emit_parcopy_movs(Movs, Fr, St),
    Dblk = xa_air_v_blk_at(xa_air_fn_blocks(AirFn), DstBid),
    xa_be_x64_const_edge_args(xa_air_blk_params(Dblk), Bargs, al_at(Ctx, 2), al_at(Ctx, 3), Fr, al_at(Ctx, 1), St1).

%% Resolve and emit all variable and constant SSA block-argument transfers for one CFG edge.
xa_be_x64_emit_edge_copies(SrcBid, Bref, AirFn, Ctx, St) ->
    xa_be_x64_emit_edge_copies_movs(xa_be_x64_bref_edge_movs(Bref, AirFn, Ctx), Bref, AirFn, Ctx, St).

%% Emit edge copies for a block reference and jump to its label unless it falls through to next-bid.
xa_be_x64_emit_jump_to_bref(SrcBid, Bref0, NextBid, AirFn, Ctx, St) ->
    BjoinM = al_at(Ctx, 9),
    Bref = case (BjoinM =:= nil orelse BjoinM =:= []) of
        true -> Bref0;
        false -> xa_be_x64_resolve_bref(Bref0, BjoinM, 6)
    end,
    Bname = xa_air_v_op_arg1(Bref),
    DstBid = maps:get(Bname, al_at(Ctx, 7), nil),
    DstLbl = maps:get(DstBid, al_at(Ctx, 6), nil),
    St1 = xa_be_x64_emit_edge_copies(SrcBid, Bref, AirFn, Ctx, St),
    case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (DstBid =:= NextBid)) of
        true -> St1;
        false -> xa_be_x64_emit([7, DstLbl], St1)
    end.

%% Materialize immediate arguments (with per-item boxing and f32/f64 typing) into target GPR/XMM regs.
xa_be_x64_load_imm_typed_args(Items, LocMap, Vmap, Fr, DataMap, St) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> St;
        false ->
            It = al_car(Items),
            Rname = al_nth(0, It),
            Op = al_nth(1, It),
            BoxP = al_nth(2, It),
            Ety = al_nth(3, It),
            Gid = xa_be_x64_gpr_id(Rname),
            case (Gid >= 0) of
                true -> xa_be_x64_load_imm_typed_args(al_cdr(Items), LocMap, Vmap, Fr, DataMap, xa_be_x64_load_const_reg(Op, Gid, BoxP, DataMap, St));
                false ->
                    Xid = xa_be_x64_xmm_id(Rname),
                    xa_be_x64_load_imm_typed_args(al_cdr(Items), LocMap, Vmap, Fr, DataMap, xa_be_x64_load_op_xmm_typed(Op, Ety, Xid, LocMap, Vmap, Fr, DataMap, St))
            end
    end.

%% Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
xa_be_x64_partition_ret_args(Args, Rets, Valtbl, Gacc, Facc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [lists:reverse(Gacc) | lists:reverse(Facc)];
        false ->
            Op = al_car(Args),
            Rty0 = case (is_list(Rets) andalso Rets =/= []) of
                true -> al_car(Rets);
                false -> xa_air_v_op_type(Op, Valtbl)
            end,
            Rty = case (Rty0 =:= nil orelse Rty0 =:= []) of
                true -> nil;
                false -> case (is_list(Rty0) andalso Rty0 =/= []) of
                    true -> Rty0;
                    false -> al_str(Rty0)
                end
            end,
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Rty =:= nil orelse Rty =:= []) of
    true -> "val";
    false -> Rty
end)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            Item = [Op | Rty],
            Nrets = case (is_list(Rets) andalso Rets =/= []) of
                true -> al_cdr(Rets);
                false -> nil
            end,
            case al_truthy(FpOrSimd) of
                true -> xa_be_x64_partition_ret_args(al_cdr(Args), Nrets, Valtbl, Gacc, [Item | Facc]);
                false -> xa_be_x64_partition_ret_args(al_cdr(Args), Nrets, Valtbl, [Item | Gacc], Facc)
            end
    end.

%% Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
xa_be_x64_typed_reg_pairs(Items, Regs, RkSimdP, Vmap, LocMap, RegAcc, ImmAcc) ->
    case ((Items =:= nil orelse Items =:= []) orelse (Regs =:= nil orelse Regs =:= [])) of
        true -> [lists:reverse(RegAcc) | lists:reverse(ImmAcc)];
        false ->
            It = al_car(Items),
            Op = al_car(It),
            Rty = al_cdr(It),
            Rname = al_car(Regs),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(case (Rty =:= nil orelse Rty =:= []) of
    true -> "val";
    false -> Rty
end)),
            SimdP = case al_truthy(RkSimdP) of true -> (Rk =:= simd); false -> nil end,
            BoxP = (al_str(Rty) =:= "val"),
            case (xa_air_v_op_tag(Op) =:= var) of
                true ->
                    Loc0 = maps:get(maps:get(xa_air_v_op_arg1(Op), Vmap, nil), LocMap, nil),
                    Loc = case (al_truthy(SimdP) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                        true -> ['simd-slot', al_nth(1, Loc0)];
                        false -> Loc0
                    end,
                    xa_be_x64_typed_reg_pairs(al_cdr(Items), al_cdr(Regs), RkSimdP, Vmap, LocMap, [[Rname | Loc] | RegAcc], ImmAcc);
                false -> xa_be_x64_typed_reg_pairs(al_cdr(Items), al_cdr(Regs), RkSimdP, Vmap, LocMap, RegAcc, [[Rname, Op, BoxP, Rty] | ImmAcc])
            end
    end.

%% Store multi-value GPR return values at indices 4..7 into thread-context mv-roots (gs:[232..256]).
xa_be_x64_store_mv_extra_typed(Items, Idx, LocMap, Vmap, Fr, DataMap, St) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> St;
        false -> case (Idx < 4) of
            true -> xa_be_x64_store_mv_extra_typed(al_cdr(Items), al_wrap((Idx + 1)), LocMap, Vmap, Fr, DataMap, St);
            false -> case (not al_truthy(xa_be_x64_mv_off_ok_p(Idx))) of
                true -> error(("x64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
                false -> It = al_car(Items),
                Op = al_car(It),
                BoxP = (al_str(al_cdr(It)) =:= "val"),
                GsOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 4)))))),
                xa_be_x64_store_mv_extra_typed(al_cdr(Items), al_wrap((Idx + 1)), LocMap, Vmap, Fr, DataMap, begin
    _Th1 = St,
    _Th2 = xa_be_x64_load_op_gpr(Op, 11, LocMap, Vmap, Fr, BoxP, DataMap, _Th1),
    xa_be_x64_emit([71, GsOff, 11], _Th2)
end)
            end
        end
    end.

%% Lower `ret`: populate xmm0..xmm7 and GPR return lanes (setting gs:[216]/gs:[224] for MV returns
%% or clearing gs:[224] for single returns), run profiler exit + epilogue, and emit `ret`.
xa_be_x64_emit_ret(Args, AirFn, Ctx, St) ->
    Fr = al_at(Ctx, 4),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    DataMap = al_at(Ctx, 1),
    Valtbl = xa_air_fn_valtbl(AirFn),
    Part = xa_be_x64_partition_ret_args(Args, xa_air_fn_rets(AirFn), Valtbl, nil, nil),
    GprItems = al_car(Part),
    FpItems = al_cdr(Part),
    _FpChk = case al_truthy(xa_be_x64_fp_ret_count_ok_p(xa_list_len(FpItems))) of
        true -> nil;
        false -> error(("x64 ret FP overflow: max 8 FP/SIMD return regs, got " ++ al_str(xa_list_len(FpItems))))
    end,
    Tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"],
    FpSp = case (FpItems =:= nil orelse FpItems =:= []) of
        true -> [nil];
        false -> xa_be_x64_typed_reg_pairs(FpItems, Tfp, true, Vmap, LocMap, nil, nil)
    end,
    FpMovs = case al_null(al_car(FpSp)) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(al_car(FpSp), "r11")
    end,
    StFp = case ((is_list(FpMovs) andalso FpMovs =/= []) andalso (al_car(FpMovs) =:= err)) of
        true -> error(("Ret FP parcopy error: " ++ al_nth(1, FpMovs)));
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit_parcopy_movs(FpMovs, Fr, _Th1),
            xa_be_x64_load_imm_typed_args(al_cdr(FpSp), LocMap, Vmap, Fr, DataMap, _Th2)
    end,
    Ng = xa_list_len(GprItems),
    case (Ng =:= 0) of
        true -> _Th1_1 = StFp,
        _Th2_1 = xa_be_x64_emit([4, 0, 7], _Th1_1),
        _Th3 = xa_be_x64_emit([150, 224, 0], _Th2_1),
        _Th4 = xa_be_x64_emit_prof_exit(Fr, _Th3),
        _Th5 = xa_be_x64_emit_epilogue(Fr, _Th4),
        xa_be_x64_emit([21], _Th5);
        false -> case (Ng =:= 1) of
            true -> It0 = al_car(GprItems),
            A0 = al_car(It0),
            Box0 = (al_str(al_cdr(It0)) =:= "val"),
            _Th1_2 = StFp,
            _Th2_2 = xa_be_x64_load_op_gpr(A0, 0, LocMap, Vmap, Fr, Box0, DataMap, _Th1_2),
            _Th3_1 = xa_be_x64_emit([150, 224, 0], _Th2_2),
            _Th4_1 = xa_be_x64_emit_prof_exit(Fr, _Th3_1),
            _Th5_1 = xa_be_x64_emit_epilogue(Fr, _Th4_1),
            xa_be_x64_emit([21], _Th5_1);
            false -> St1 = xa_be_x64_store_mv_extra_typed(GprItems, 0, LocMap, Vmap, Fr, DataMap, StFp),
            MvPairs = xa_be_x64_typed_reg_pairs(GprItems, ["rax", "rdx", "rcx", "r8"], nil, Vmap, LocMap, nil, nil),
            RegPairs = al_car(MvPairs),
            ImmItems = al_cdr(MvPairs),
            Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
                true -> nil;
                false -> xa_air_ra_resolve_parcopy(RegPairs, "r11")
            end,
            St2 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                true -> error(("Ret MV parcopy error: " ++ al_nth(1, Movs)));
                false -> xa_be_x64_emit_parcopy_movs(Movs, Fr, St1)
            end,
            St3 = xa_be_x64_load_imm_typed_args(ImmItems, LocMap, Vmap, Fr, DataMap, St2),
            FramelessP = xa_be_x64_fr_frameless_p(Fr),
            St4 = begin
                _Th1_3 = St3,
                _Th2_3 = xa_be_x64_emit([4, 11, Ng], _Th1_3),
                _Th3_2 = xa_be_x64_emit([71, 216, 11], _Th2_3),
                _Th4_2 = xa_be_x64_emit(case al_truthy(FramelessP) of
    true -> [14, 11, 4, 8];
    false -> [14, 11, 5, 16]
end, _Th3_2),
                xa_be_x64_emit([71, 224, 11], _Th4_2)
            end,
            _Th1_4 = St4,
            _Th2_4 = xa_be_x64_emit_prof_exit(Fr, _Th1_4),
            _Th3_3 = xa_be_x64_emit_epilogue(Fr, _Th2_4),
            xa_be_x64_emit([21], _Th3_3)
        end
    end.

%% Store extra multi-value catch-ret operands (index >= 4) into thread-context mv-roots (gs:[232..256]).
xa_be_x64_store_mv_extra(Args, Idx, BoxP, LocMap, Vmap, Fr, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false -> case (Idx < 4) of
            true -> xa_be_x64_store_mv_extra(al_cdr(Args), al_wrap((Idx + 1)), BoxP, LocMap, Vmap, Fr, DataMap, St);
            false -> case (not al_truthy(xa_be_x64_mv_off_ok_p(Idx))) of
                true -> error(("x64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
                false -> GsOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 4)))))),
                xa_be_x64_store_mv_extra(al_cdr(Args), al_wrap((Idx + 1)), BoxP, LocMap, Vmap, Fr, DataMap, begin
    _Th1 = St,
    _Th2 = xa_be_x64_load_op_gpr(al_car(Args), 11, LocMap, Vmap, Fr, BoxP, DataMap, _Th1),
    xa_be_x64_emit([71, GsOff, 11], _Th2)
end)
            end
        end
    end.

%% Partition operands for MV catch-ret or l.sys into fixed-register parcopy pairs and immediate items.
xa_be_x64_mv_reg_pairs_typed(Args, Regs, BoxP, LocMap, Vmap, RegAcc, ImmAcc) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Regs =:= nil orelse Regs =:= [])) of
        true -> [lists:reverse(RegAcc) | lists:reverse(ImmAcc)];
        false ->
            Op = al_car(Args),
            Rname = al_car(Regs),
            case (xa_air_v_op_tag(Op) =:= var) of
                true ->
                    Loc = maps:get(maps:get(xa_air_v_op_arg1(Op), Vmap, nil), LocMap, nil),
                    xa_be_x64_mv_reg_pairs_typed(al_cdr(Args), al_cdr(Regs), BoxP, LocMap, Vmap, [[Rname | Loc] | RegAcc], ImmAcc);
                false -> xa_be_x64_mv_reg_pairs_typed(al_cdr(Args), al_cdr(Regs), BoxP, LocMap, Vmap, RegAcc, [[Rname, Op, BoxP, "val"] | ImmAcc])
            end
    end.

%% Forward an active multi-value return across a frame-retaining tailcall by re-stamping
%% gs:[224] with the caller's expected rsp before running epilogue and `ret`.
xa_be_x64_emit_mv_fwd_epilogue(Fr, St) ->
    LskipR = xa_be_x64_new_lbl(".Lmvfw_", St),
    Lskip = al_car(LskipR),
    _Th1 = al_cdr(LskipR),
    _Th2 = xa_be_x64_emit([70, 9, 224], _Th1),
    _Th3 = xa_be_x64_emit([22, 9, 4], _Th2),
    _Th4 = xa_be_x64_emit([5, "ne", Lskip], _Th3),
    _Th5 = xa_be_x64_emit([14, 9, 5, 16], _Th4),
    _Th6 = xa_be_x64_emit([71, 224, 9], _Th5),
    _Th7 = xa_be_x64_emit([0, Lskip], _Th6),
    _Th8 = xa_be_x64_emit_prof_exit(Fr, _Th7),
    _Th9 = xa_be_x64_emit_epilogue(Fr, _Th8),
    xa_be_x64_emit([21], _Th9).

%% Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its x86-64 `rt_tail_guard` descriptor code (0..21), or nil.
xa_be_x64_retguard_code(Attrs) ->
    A = xa_air_v_get_attr(Attrs, "ret-guard"),
    case (A =:= nil orelse A =:= []) of
        true -> nil;
        false ->
            K = al_cdr(A),
            case (K =:= "any") of
                true -> 0;
                false -> case (K =:= "fix") of
                    true -> 1;
                    false -> case (K =:= "f64") of
                        true -> 2;
                        false -> case ((K =:= "string") orelse (K =:= "str")) of
                            true -> 3;
                            false -> case ((K =:= "symbol") orelse (K =:= "sym")) of
                                true -> 4;
                                false -> case (K =:= "pair") of
                                    true -> 5;
                                    false -> case (K =:= "list") of
                                        true -> 6;
                                        false -> case (K =:= "vec") of
                                            true -> 7;
                                            false -> case (K =:= "map") of
                                                true -> 8;
                                                false -> case ((K =:= "closure") orelse (K =:= "clo") orelse (K =:= "fn")) of
                                                    true -> 9;
                                                    false -> case (K =:= "slice") of
                                                        true -> 10;
                                                        false -> case (K =:= "pid") of
                                                            true -> 11;
                                                            false -> case (K =:= "i64-vec") of
                                                                true -> 12;
                                                                false -> case (K =:= "f64-vec") of
                                                                    true -> 13;
                                                                    false -> case (K =:= "f32-vec") of
                                                                        true -> 14;
                                                                        false -> case (K =:= "i32-vec") of
                                                                            true -> 15;
                                                                            false -> case (K =:= "u8-vec") of
                                                                                true -> 16;
                                                                                false -> case (K =:= "number") of
                                                                                    true -> 17;
                                                                                    false -> case (K =:= "bigint") of
                                                                                        true -> 18;
                                                                                        false -> case (K =:= "future") of
                                                                                            true -> 19;
                                                                                            false -> case (K =:= "raw-f64-struct") of
                                                                                                true -> 20;
                                                                                                false -> case (K =:= "raw-i64-struct") of
                                                                                                    true -> 21;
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
    end.

%% Lower tailcall.clo: inline tag-4/arity check + true tail jump (or rt_tail_guard) for matching closures,
%% falling back to GC-staged rt_call_clo + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
xa_be_x64_emit_tailcall_clo(Args, Attrs, AirFn, Ctx, St) ->
    OpClo = al_car(Args),
    Cargs = al_cdr(Args),
    Argc = xa_list_len(Cargs),
    Fr = al_at(Ctx, 4),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    DataMap = al_at(Ctx, 1),
    Valtbl = xa_air_fn_valtbl(AirFn),
    Tg = xa_be_x64_retguard_code(Attrs),
    LslowR = xa_be_x64_new_lbl(".Ltcslw_", St),
    Lslow = al_car(LslowR),
    St0 = al_cdr(LslowR),
    St1 = begin
        _Th1 = St0,
        _Th2 = xa_be_x64_load_op_gpr(OpClo, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
        _Th3 = xa_be_x64_emit([31, 11, 7], _Th2),
        _Th4 = xa_be_x64_emit([10, 11, 4], _Th3),
        _Th5 = xa_be_x64_emit([5, "ne", Lslow], _Th4),
        _Th6 = xa_be_x64_load_op_gpr(OpClo, 11, LocMap, Vmap, Fr, nil, DataMap, _Th5),
        _Th7 = xa_be_x64_emit([2, 11, 11, 12], _Th6),
        _Th8 = xa_be_x64_emit([10, 11, Argc], _Th7),
        xa_be_x64_emit([5, "ne", Lslow], _Th8)
    end,
    CloPair = case (xa_air_v_op_tag(OpClo) =:= var) of
        true -> [["r10" | maps:get(maps:get(xa_air_v_op_arg1(OpClo), Vmap, nil), LocMap, nil)]];
        false -> nil
    end,
    St2 = xa_be_x64_emit_fixed_args_setup(Cargs, CloPair, Valtbl, LocMap, Vmap, Fr, DataMap, St1),
    St3 = case (xa_air_v_op_tag(OpClo) =:= var) of
        true -> St2;
        false -> xa_be_x64_load_op_gpr(OpClo, 10, LocMap, Vmap, Fr, nil, DataMap, St2)
    end,
    St4a = begin
        _Th1_1 = St3,
        _Th2_1 = xa_be_x64_emit_prof_exit(Fr, _Th1_1),
        _Th3_1 = xa_be_x64_emit_epilogue(Fr, _Th2_1),
        xa_be_x64_emit([2, 11, 10, 4], _Th3_1)
    end,
    St4 = case (Tg =:= nil orelse Tg =:= []) of
        true -> xa_be_x64_emit([60, 11], St4a);
        false ->
            _Th1_2 = St4a,
            _Th2_2 = xa_be_x64_emit([4, 0, Tg], _Th1_2),
            xa_be_x64_emit([7, "rt_tail_guard"], _Th2_2)
    end,
    St5 = begin
        _Th1_3 = St4,
        _Th2_3 = xa_be_x64_emit([0, Lslow], _Th1_3),
        _Th3_2 = xa_be_x64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, _Th2_3),
        _Th4_1 = xa_be_x64_load_op_gpr(OpClo, 7, LocMap, Vmap, Fr, nil, DataMap, _Th3_2),
        _Th5_1 = xa_be_x64_emit([4, 6, Argc], _Th4_1),
        _Th6_1 = xa_be_x64_emit(case (Argc =:= 0) of
    true -> [4, 2, 0];
    false -> [14, 2, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
end, _Th5_1),
        _Th7_1 = xa_be_x64_emit([4, 11, 0], _Th6_1),
        _Th8_1 = xa_be_x64_emit([71, 224, 11], _Th7_1),
        _Th9 = xa_be_x64_emit([9, "rt_call_clo"], _Th8_1),
        xa_be_x64_scrub_stage_slots(Argc, Fr, _Th9)
    end,
    case (Tg =:= nil orelse Tg =:= []) of
        true -> xa_be_x64_emit_mv_fwd_epilogue(Fr, St5);
        false ->
            _Th1_4 = St5,
            _Th2_4 = xa_be_x64_emit([4, 11, Tg], _Th1_4),
            _Th3_3 = xa_be_x64_emit([9, "rt_tail_guard_chk"], _Th2_4),
            _Th4_2 = xa_be_x64_emit_prof_exit(Fr, _Th3_3),
            _Th5_2 = xa_be_x64_emit_epilogue(Fr, _Th4_2),
            xa_be_x64_emit([21], _Th5_2)
    end.

%% Lower a sparse `switch` terminator as a linear chain of compare-and-branch arm checks.
xa_be_x64_emit_switch_arms(SrcBid, OpScrut, ScrutValP, Arms, DefBref, NextBid, AirFn, Ctx, St) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> xa_be_x64_emit_jump_to_bref(SrcBid, DefBref, NextBid, AirFn, Ctx, St);
        false ->
            Arm = al_car(Arms),
            Key = xa_air_v_op_arg1(Arm),
            Bref = xa_air_v_op_arg2(Arm),
            Bname = xa_air_v_op_arg1(Bref),
            DstBid = maps:get(Bname, al_at(Ctx, 7), nil),
            DstLbl = maps:get(DstBid, al_at(Ctx, 6), nil),
            Fr = al_at(Ctx, 4),
            LocMap = al_at(Ctx, 2),
            Vmap = al_at(Ctx, 3),
            DataMap = al_at(Ctx, 1),
            KeyOp = case is_list(Key) of
                true -> ['imm-sym', Key];
                false -> case al_truthy(ScrutValP) of
                    true -> ['imm-i', Key];
                    false -> ['imm-i', Key]
                end
            end,
            Sg = case (xa_air_v_op_tag(OpScrut) =:= var) of
                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpScrut), LocMap, Vmap, Fr));
                false -> -1
            end,
            Movs = xa_be_x64_bref_edge_movs(Bref, AirFn, Ctx),
            HasEc = case xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(Bref)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (is_list(Movs) andalso Movs =/= []) end,
            StCmp = case ((Sg >= 0) andalso is_number(Key) andalso al_truthy(begin
    Kval = case al_truthy(ScrutValP) of
        true ->
            case al_truthy(xa_be_x64_fixnum_fits(Key)) of
                true -> (Key * 8);
                false -> nil
            end;
        false -> Key
    end,
    case (not (Kval =:= nil orelse Kval =:= [])) of true -> xa_be_x64_i32_fits(Kval); false -> nil end
end)) of
                true -> Kval_1 = case al_truthy(ScrutValP) of
                    true -> (Key * 8);
                    false -> Key
                end,
                xa_be_x64_emit([10, Sg, Kval_1], St);
                false -> case (Sg >= 0) of
                    true -> _Th1 = St,
                    _Th2 = xa_be_x64_load_const_reg(KeyOp, 11, ScrutValP, DataMap, _Th1),
                    xa_be_x64_emit([22, Sg, 11], _Th2);
                    false -> T0 = xa_be_x64_pick_gpr_temp(nil),
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_1),
                    _Th3 = xa_be_x64_load_op_gpr(OpScrut, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_1),
                    _Th4 = xa_be_x64_load_const_reg(KeyOp, 11, ScrutValP, DataMap, _Th3),
                    _Th5 = xa_be_x64_emit([22, T0, 11], _Th4),
                    xa_be_x64_emit([2, T0, 5, Tmp0], _Th5)
                end
            end,
            case (not al_truthy(HasEc)) of
                true -> xa_be_x64_emit_switch_arms(SrcBid, OpScrut, ScrutValP, al_cdr(Arms), DefBref, NextBid, AirFn, Ctx, xa_be_x64_emit([5, "e", DstLbl], StCmp));
                false ->
                    LnxtR = xa_be_x64_new_lbl(".Lswn_", StCmp),
                    Lnxt = al_car(LnxtR),
                    St2 = begin
                        _Th1_2 = al_cdr(LnxtR),
                        _Th2_2 = xa_be_x64_emit([5, "ne", Lnxt], _Th1_2),
                        _Th3_1 = xa_be_x64_emit_edge_copies_movs(Movs, Bref, AirFn, Ctx, _Th2_2),
                        _Th4_1 = xa_be_x64_emit([7, DstLbl], _Th3_1),
                        xa_be_x64_emit([0, Lnxt], _Th4_1)
                    end,
                    xa_be_x64_emit_switch_arms(SrcBid, OpScrut, ScrutValP, al_cdr(Arms), DefBref, NextBid, AirFn, Ctx, St2)
            end
    end.

%% Assign unique jump-table trampoline labels for each distinct switch key (keeping first arm on duplicates).
xa_be_x64_jtbl_prep_arms(SrcBid, Arms, Kmap, Tramps, Ctx, St) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> [Kmap, lists:reverse(Tramps), St];
        false ->
            Arm = al_car(Arms),
            Key = xa_air_v_op_arg1(Arm),
            Bref = xa_air_v_op_arg2(Arm),
            case maps:is_key(Key, Kmap) of
                true -> xa_be_x64_jtbl_prep_arms(SrcBid, al_cdr(Arms), Kmap, Tramps, Ctx, St);
                false ->
                    Bname = xa_air_v_op_arg1(Bref),
                    DstBid = maps:get(Bname, al_at(Ctx, 7), nil),
                    DstLbl = maps:get(DstBid, al_at(Ctx, 6), nil),
                    Lp = xa_be_x64_new_data_lbl("xjta_", St),
                    Tlbl = al_car(Lp),
                    xa_be_x64_jtbl_prep_arms(SrcBid, al_cdr(Arms), al_put(Kmap, Key, Tlbl), [[Tlbl, Bref, DstLbl] | Tramps], Ctx, al_cdr(Lp))
            end
    end.

%% Emit contiguous 8-byte label relocation entries in .data for a dense switch jump table.
xa_be_x64_emit_jtbl_data(Cur, Lim, Kmap, DefTarget, Cm) ->
    case (Cur >= Lim) of
        true -> Cm;
        false ->
            Hit = maps:get(Cur, Kmap, nil),
            xa_be_x64_emit_jtbl_data((Cur + 1), Lim, Kmap, DefTarget, xa_cmod_emit_data([47, case (Hit =:= nil orelse Hit =:= []) of
    true -> DefTarget;
    false -> Hit
end], Cm))
    end.

%% Emit per-arm jump-table landing pads that execute SSA edge copies before jumping to the target block.
xa_be_x64_emit_jtbl_tramps(SrcBid, Tramps, AirFn, Ctx, St) ->
    case (Tramps =:= nil orelse Tramps =:= []) of
        true -> St;
        false ->
            Tr = al_car(Tramps),
            Tlbl = al_nth(0, Tr),
            Bref = al_nth(1, Tr),
            DstLbl = al_nth(2, Tr),
            St1 = begin
                _Th1 = St,
                _Th2 = xa_be_x64_emit([0, Tlbl], _Th1),
                _Th3 = xa_be_x64_emit_edge_copies(SrcBid, Bref, AirFn, Ctx, _Th2),
                xa_be_x64_emit([7, DstLbl], _Th3)
            end,
            xa_be_x64_emit_jtbl_tramps(SrcBid, al_cdr(Tramps), AirFn, Ctx, St1)
    end.

%% Lower a dense integer `switch` into an O(1) bounds-checked jump table (handling fixnum tag check/untag
%% for val scrutinees, indirect `jmp r11`, and safe temp restoration on both arm and default paths).
xa_be_x64_emit_switch_jtbl(SrcBid, Info, NextBid, AirFn, Ctx, St) ->
    OpScrut = al_nth(0, Info),
    ScrutValP = al_nth(1, Info),
    Mn = al_nth(2, Info),
    Span = al_nth(3, Info),
    Arms = al_nth(4, Info),
    DefBref = al_nth(5, Info),
    Fr = al_at(Ctx, 4),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    DataMap = al_at(Ctx, 1),
    Bmap = al_at(Ctx, 7),
    BlkLblMap = al_at(Ctx, 6),
    DlR = xa_be_x64_new_lbl(".Lswdr_", St),
    DefEntry = al_car(DlR),
    DtR = xa_be_x64_new_data_lbl("xjtd_", al_cdr(DlR)),
    DefTarget = al_car(DtR),
    Pr = xa_be_x64_jtbl_prep_arms(SrcBid, Arms, #{}, nil, Ctx, al_cdr(DtR)),
    Kmap = al_nth(0, Pr),
    Tramps = al_nth(1, Pr),
    St1 = al_nth(2, Pr),
    Jlp = xa_be_x64_new_data_lbl("xjtbl_", St1),
    JtblLbl = al_car(Jlp),
    St2 = al_cdr(Jlp),
    Cm1 = begin
        _Th1 = al_nth(2, St2),
        _Th2 = xa_cmod_emit_data([50], _Th1),
        _Th3 = xa_cmod_emit_data([0, JtblLbl], _Th2),
        xa_be_x64_emit_jtbl_data(Mn, (Mn + Span), Kmap, DefTarget, _Th3)
    end,
    St3 = [al_nth(0, St2), al_nth(1, St2), Cm1],
    T0 = xa_be_x64_pick_gpr_temp(nil),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    St4 = begin
        _Th1_1 = St3,
        _Th2_1 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_1),
        xa_be_x64_load_op_gpr(OpScrut, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_1)
    end,
    St5 = case al_truthy(ScrutValP) of
        true ->
            _Th1_2 = St4,
            _Th2_2 = xa_be_x64_emit([13, T0, 7], _Th1_2),
            _Th3_1 = xa_be_x64_emit([5, "ne", DefEntry], _Th2_2),
            xa_be_x64_emit([36, T0, 3], _Th3_1);
        false -> St4
    end,
    St6 = case (Mn =:= 0) of
        true -> St5;
        false -> case al_truthy(xa_be_x64_i32_fits(Mn)) of
            true -> xa_be_x64_emit([12, T0, Mn], St5);
            false -> _Th1_3 = St5,
            _Th2_3 = xa_be_x64_emit([4, 11, Mn], _Th1_3),
            xa_be_x64_emit([24, T0, 11], _Th2_3)
        end
    end,
    St7 = begin
        _Th1_4 = St6,
        _Th2_4 = xa_be_x64_emit([10, T0, Span], _Th1_4),
        _Th3_2 = xa_be_x64_emit([5, "ae", DefEntry], _Th2_4),
        _Th4 = xa_be_x64_emit([15, 11, JtblLbl], _Th3_2),
        _Th5 = xa_be_x64_emit([44, 11, 11, T0], _Th4),
        _Th6 = xa_be_x64_emit([2, T0, 5, Tmp0], _Th5),
        _Th7 = xa_be_x64_emit([60, 11], _Th6),
        _Th8 = xa_be_x64_emit_jtbl_tramps(SrcBid, Tramps, AirFn, Ctx, _Th7),
        _Th9 = xa_be_x64_emit([0, DefEntry], _Th8),
        _Th10 = xa_be_x64_emit([2, T0, 5, Tmp0], _Th9),
        xa_be_x64_emit([0, DefTarget], _Th10)
    end,
    xa_be_x64_emit_jump_to_bref(SrcBid, DefBref, NextBid, AirFn, Ctx, St7).

%% Return the logical inverse of an x86-64 condition code (e.g. "e" <-> "ne", "l" <-> "ge").
xa_be_x64_invert_cc(Cc) ->
    case (Cc =:= "e") of
        true -> "ne";
        false -> case (Cc =:= "ne") of
            true -> "e";
            false -> case (Cc =:= "l") of
                true -> "ge";
                false -> case (Cc =:= "ge") of
                    true -> "l";
                    false -> case (Cc =:= "le") of
                        true -> "g";
                        false -> case (Cc =:= "g") of
                            true -> "le";
                            false -> case (Cc =:= "b") of
                                true -> "ae";
                                false -> case (Cc =:= "ae") of
                                    true -> "b";
                                    false -> case (Cc =:= "be") of
                                        true -> "a";
                                        false -> case (Cc =:= "a") of
                                            true -> "be";
                                            false -> case (Cc =:= "o") of
                                                true -> "no";
                                                false -> case (Cc =:= "no") of
                                                    true -> "o";
                                                    false -> case (Cc =:= "s") of
                                                        true -> "ns";
                                                        false -> case (Cc =:= "ns") of
                                                            true -> "s";
                                                            false -> "ne"
                                                        end
                                                    end
                                                end
                                            end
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

%% Emit a conditional branch from live RFLAGS with fallthrough optimization and minimal edge-copy blocks.
xa_be_x64_emit_cc_br(Cc, Bid, Tbref0, Fbref0, NextBid, AirFn, Ctx, St) ->
    BlkLblMap = al_at(Ctx, 6),
    Bmap = al_at(Ctx, 7),
    BjoinM = al_at(Ctx, 9),
    Tbref = case (BjoinM =:= nil orelse BjoinM =:= []) of
        true -> Tbref0;
        false -> xa_be_x64_resolve_bref(Tbref0, BjoinM, 6)
    end,
    Fbref = case (BjoinM =:= nil orelse BjoinM =:= []) of
        true -> Fbref0;
        false -> xa_be_x64_resolve_bref(Fbref0, BjoinM, 6)
    end,
    Tbid = maps:get(xa_air_v_op_arg1(Tbref), Bmap, nil),
    Fbid = maps:get(xa_air_v_op_arg1(Fbref), Bmap, nil),
    Tlbl = maps:get(Tbid, BlkLblMap, nil),
    Flbl = maps:get(Fbid, BlkLblMap, nil),
    Tmovs = xa_be_x64_bref_edge_movs(Tbref, AirFn, Ctx),
    Fmovs = xa_be_x64_bref_edge_movs(Fbref, AirFn, Ctx),
    TecP = case xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(Tbref)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (is_list(Tmovs) andalso Tmovs =/= []) end,
    FecP = case xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(Fbref)) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (is_list(Fmovs) andalso Fmovs =/= []) end,
    InvCc = xa_be_x64_invert_cc(Cc),
    case ((not al_truthy(TecP)) andalso (not al_truthy(FecP))) of
        true -> case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
            true -> xa_be_x64_emit([5, Cc, Tlbl], St);
            false -> case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Tbid =:= NextBid)) of
                true -> xa_be_x64_emit([5, InvCc, Flbl], St);
                false -> _Th1 = St,
                _Th2 = xa_be_x64_emit([5, Cc, Tlbl], _Th1),
                xa_be_x64_emit([7, Flbl], _Th2)
            end
        end;
        false -> case (al_truthy(TecP) andalso (not al_truthy(FecP))) of
            true -> St1 = begin
                _Th1_1 = St,
                _Th2_1 = xa_be_x64_emit([5, InvCc, Flbl], _Th1_1),
                xa_be_x64_emit_edge_copies_movs(Tmovs, Tbref, AirFn, Ctx, _Th2_1)
            end,
            case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Tbid =:= NextBid)) of
                true -> St1;
                false -> xa_be_x64_emit([7, Tlbl], St1)
            end;
            false -> case ((not al_truthy(TecP)) andalso al_truthy(FecP)) of
                true -> St1_1 = begin
                    _Th1_2 = St,
                    _Th2_2 = xa_be_x64_emit([5, Cc, Tlbl], _Th1_2),
                    xa_be_x64_emit_edge_copies_movs(Fmovs, Fbref, AirFn, Ctx, _Th2_2)
                end,
                case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
                    true -> St1_1;
                    false -> xa_be_x64_emit([7, Flbl], St1_1)
                end;
                false -> LfR = xa_be_x64_new_lbl(".Lbrf_", St),
                Lf = al_car(LfR),
                St1_2 = begin
                    _Th1_3 = al_cdr(LfR),
                    _Th2_3 = xa_be_x64_emit([5, InvCc, Lf], _Th1_3),
                    _Th3 = xa_be_x64_emit_edge_copies_movs(Tmovs, Tbref, AirFn, Ctx, _Th2_3),
                    _Th4 = xa_be_x64_emit([7, Tlbl], _Th3),
                    _Th5 = xa_be_x64_emit([0, Lf], _Th4),
                    xa_be_x64_emit_edge_copies_movs(Fmovs, Fbref, AirFn, Ctx, _Th5)
                end,
                case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
                    true -> St1_2;
                    false -> xa_be_x64_emit([7, Flbl], St1_2)
                end
            end
        end
    end.

%% Emit the 2-branch RFLAGS sequence required for compound IEEE-754 predicates (oeq, une, ord, uno) after ucomisd.
xa_be_x64_emit_fcmp2_br(Pred, Bid, Tbref0, Fbref0, NextBid, AirFn, Ctx, St) ->
    BlkLblMap = al_at(Ctx, 6),
    Bmap = al_at(Ctx, 7),
    BjoinM = al_at(Ctx, 9),
    Tbref = case (BjoinM =:= nil orelse BjoinM =:= []) of
        true -> Tbref0;
        false -> xa_be_x64_resolve_bref(Tbref0, BjoinM, 6)
    end,
    Fbref = case (BjoinM =:= nil orelse BjoinM =:= []) of
        true -> Fbref0;
        false -> xa_be_x64_resolve_bref(Fbref0, BjoinM, 6)
    end,
    Tbid = maps:get(xa_air_v_op_arg1(Tbref), Bmap, nil),
    Fbid = maps:get(xa_air_v_op_arg1(Fbref), Bmap, nil),
    Tlbl = maps:get(Tbid, BlkLblMap, nil),
    Flbl = maps:get(Fbid, BlkLblMap, nil),
    Tmovs = xa_be_x64_bref_edge_movs(Tbref, AirFn, Ctx),
    Fmovs = xa_be_x64_bref_edge_movs(Fbref, AirFn, Ctx),
    TecP = case xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(Tbref)) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (is_list(Tmovs) andalso Tmovs =/= []) end,
    FecP = case xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(Fbref)) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (is_list(Fmovs) andalso Fmovs =/= []) end,
    TrR = case al_truthy(TecP) of
        true -> xa_be_x64_new_lbl(".Lft_", St);
        false -> [Tlbl | St]
    end,
    TEdge = al_car(TrR),
    FrR = case al_truthy(FecP) of
        true -> xa_be_x64_new_lbl(".Lff_", al_cdr(TrR));
        false -> [Flbl | al_cdr(TrR)]
    end,
    FEdge = al_car(FrR),
    S0 = al_cdr(FrR),
    S1 = case ((Pred =:= "oeq") orelse (Pred =:= "eq")) of
        true -> _Th1 = S0,
        _Th2 = xa_be_x64_emit([5, "b", FEdge], _Th1),
        _Th3 = xa_be_x64_emit([5, "e", TEdge], _Th2),
        xa_be_x64_emit([7, FEdge], _Th3);
        false -> case ((Pred =:= "une") orelse (Pred =:= "ne")) of
            true -> _Th1_1 = S0,
            _Th2_1 = xa_be_x64_emit([5, "ne", TEdge], _Th1_1),
            _Th3_1 = xa_be_x64_emit([5, "b", TEdge], _Th2_1),
            xa_be_x64_emit([7, FEdge], _Th3_1);
            false -> case (Pred =:= "ord") of
                true -> _Th1_2 = S0,
                _Th2_2 = xa_be_x64_emit([5, "ne", TEdge], _Th1_2),
                _Th3_2 = xa_be_x64_emit([5, "ae", TEdge], _Th2_2),
                xa_be_x64_emit([7, FEdge], _Th3_2);
                false -> _Th1_3 = S0,
                _Th2_3 = xa_be_x64_emit([5, "ne", FEdge], _Th1_3),
                _Th3_3 = xa_be_x64_emit([5, "b", TEdge], _Th2_3),
                xa_be_x64_emit([7, FEdge], _Th3_3)
            end
        end
    end,
    S2 = case al_truthy(TecP) of
        true ->
            St1 = begin
                _Th1_4 = S1,
                _Th2_4 = xa_be_x64_emit([0, TEdge], _Th1_4),
                xa_be_x64_emit_edge_copies_movs(Tmovs, Tbref, AirFn, Ctx, _Th2_4)
            end,
            case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Tbid =:= NextBid) andalso (not al_truthy(FecP))) of
                true -> St1;
                false -> xa_be_x64_emit([7, Tlbl], St1)
            end;
        false -> S1
    end,
    case al_truthy(FecP) of
        true ->
            St2 = begin
                _Th1_5 = S2,
                _Th2_5 = xa_be_x64_emit([0, FEdge], _Th1_5),
                xa_be_x64_emit_edge_copies_movs(Fmovs, Fbref, AirFn, Ctx, _Th2_5)
            end,
            case ((not (NextBid =:= nil orelse NextBid =:= [])) andalso (Fbid =:= NextBid)) of
                true -> St2;
                false -> xa_be_x64_emit([7, Flbl], St2)
            end;
        false -> S2
    end.

%% Worklist-based traversal counting vreg occurrences across operands, block refs, and switch arms.
xa_be_x64_count_ops_wl(Wl, M) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> M;
        false ->
            Op = al_car(Wl),
            Rest = al_cdr(Wl),
            Tag = xa_air_v_op_tag(Op),
            case (Tag =:= var) of
                true -> Vn = xa_air_v_op_arg1(Op),
                C = maps:get(Vn, M, nil),
                xa_be_x64_count_ops_wl(Rest, al_put(M, Vn, case (C =:= nil orelse C =:= []) of
    true -> 1;
    false -> al_wrap((C + 1))
end));
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(Op), Rest), M);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> Bref = xa_air_v_op_arg2(Op),
                        xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(Bref), Rest), M);
                        false -> xa_be_x64_count_ops_wl(Rest, M)
                    end
                end
            end
    end.

%% Accumulate vreg use counts across all instructions in a block.
xa_be_x64_count_insts_uses(Insts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            xa_be_x64_count_insts_uses(Insts, al_wrap((I + 1)), N, xa_be_x64_count_ops_wl(xa_air_inst_args(Ins), M))
    end.

%% Compute per-vreg use counts across a whole function to identify single-use compare/ovf flags for branch fusion.
xa_be_x64_count_fn_uses_blks(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_be_x64_count_insts_uses(Insts, 0, xa_air_v_ninsts(Insts), M),
            Tm = xa_air_blk_term(Blk),
            M2 = case (Tm =:= nil orelse Tm =:= []) of
                true -> M1;
                false -> xa_be_x64_count_ops_wl(xa_air_term_args(Tm), M1)
            end,
            xa_be_x64_count_fn_uses_blks(Blks, al_wrap((I + 1)), N, M2)
    end.

xa_be_x64_bref_var_count_loop(Cname, Ops, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Ops),
            xa_be_x64_bref_var_count_loop(Cname, al_cdr(Ops), case ((xa_air_v_op_tag(Op) =:= var) andalso (xa_air_v_op_arg1(Op) =:= Cname)) of
    true -> al_wrap((Acc + 1));
    false -> Acc
end)
    end.

xa_be_x64_bref_subst_safe_loop(Cname, Bparams, Ops) ->
    case ((Bparams =:= nil orelse Bparams =:= []) orelse (Ops =:= nil orelse Ops =:= [])) of
        true -> true;
        false -> case ((xa_air_v_op_tag(al_car(Ops)) =:= var) andalso (xa_air_v_op_arg1(al_car(Ops)) =:= Cname) andalso al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(al_car(Bparams)), "val"))) of
            true -> nil;
            false -> xa_be_x64_bref_subst_safe_loop(Cname, al_cdr(Bparams), al_cdr(Ops))
        end
    end.

xa_be_x64_bref_subst_safe_p(Cname, Bref, AirFn, Bmap) ->
    Bname = xa_air_v_op_arg1(Bref),
    Bargs = xa_air_v_op_arg2(Bref),
    case (Bargs =:= nil orelse Bargs =:= []) of
        true -> true;
        false ->
            DstBid = maps:get(Bname, Bmap, nil),
            Dblk = xa_air_v_blk_at(xa_air_fn_blocks(AirFn), DstBid),
            xa_be_x64_bref_subst_safe_loop(Cname, xa_air_blk_params(Dblk), Bargs)
    end.

xa_be_x64_bref_subst_args(Cname, ImmVal, Ops, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Op = al_car(Ops),
            xa_be_x64_bref_subst_args(Cname, ImmVal, al_cdr(Ops), [case ((xa_air_v_op_tag(Op) =:= var) andalso (xa_air_v_op_arg1(Op) =:= Cname)) of
    true -> ['imm-i', ImmVal];
    false -> Op
end | Acc])
    end.

xa_be_x64_bref_subst(Cname, ImmVal, Bref) ->
    Bargs = xa_air_v_op_arg2(Bref),
    case (Bargs =:= nil orelse Bargs =:= []) of
        true -> Bref;
        false -> ['blk-ref', xa_air_v_op_arg1(Bref), xa_be_x64_bref_subst_args(Cname, ImmVal, Bargs, nil)]
    end.

%% Check if (l.and ...) + (l.eq/l.ne t 0) can fuse into a single x86 test + jcc
xa_be_x64_and_test_info(PrevIns, LastIns, UseCntM, LocMap, Vmap, Fr) ->
    Lop0 = xa_air_inst_op(LastIns),
    Lop = case is_list(Lop0) of
        true -> Lop0;
        false -> al_str(Lop0)
    end,
    case (not ((Lop =:= "l.eq") orelse (Lop =:= "l.ne"))) of
        true -> nil;
        false ->
            Largs = xa_air_inst_args(LastIns),
            La0 = al_nth(0, Largs),
            La1 = al_nth(1, Largs),
            Tname = case ((xa_air_v_op_tag(La0) =:= var) andalso (xa_air_v_op_tag(La1) =:= 'imm-i') andalso (xa_air_v_op_arg1(La1) =:= 0)) of
                true -> xa_air_v_op_arg1(La0);
                false -> case ((xa_air_v_op_tag(La1) =:= var) andalso (xa_air_v_op_tag(La0) =:= 'imm-i') andalso (xa_air_v_op_arg1(La0) =:= 0)) of
                    true -> xa_air_v_op_arg1(La1);
                    false -> nil
                end
            end,
            Pop0 = xa_air_inst_op(PrevIns),
            Pop = case is_list(Pop0) of
                true -> Pop0;
                false -> al_str(Pop0)
            end,
            case ((Tname =:= nil orelse Tname =:= []) orelse (not (maps:get(Tname, UseCntM, nil) =:= 1)) orelse (not (Pop =:= "l.and"))) of
                true -> nil;
                false ->
                    Pdsts = xa_air_inst_dsts(PrevIns),
                    case (not ((is_list(Pdsts) andalso Pdsts =/= []) andalso al_null(al_cdr(Pdsts)) andalso (xa_air_v_dst_name(al_car(Pdsts)) =:= Tname) andalso al_truthy(xa_be_x64_w64_p(al_str(xa_air_v_dst_type(al_car(Pdsts))))))) of
                        true -> nil;
                        false ->
                            Pargs = xa_air_inst_args(PrevIns),
                            P0 = al_nth(0, Pargs),
                            P1 = al_nth(1, Pargs),
                            Cc = case (Lop =:= "l.eq") of
                                true -> "e";
                                false -> "ne"
                            end,
                            case ((xa_air_v_op_tag(P1) =:= 'imm-i') andalso al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(P1)))) of
                                true -> [imm, Cc, P0, xa_air_v_op_arg1(P1)];
                                false -> case ((xa_air_v_op_tag(P0) =:= 'imm-i') andalso al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(P0)))) of
                                    true -> [imm, Cc, P1, xa_air_v_op_arg1(P0)];
                                    false -> case ((xa_air_v_op_tag(P0) =:= var) andalso (xa_air_v_op_tag(P1) =:= var)) of
                                        true -> G0 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(P0), LocMap, Vmap, Fr)),
                                        G1 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(P1), LocMap, Vmap, Fr)),
                                        case ((G0 >= 0) andalso (G1 >= 0)) of
                                            true -> [rr, Cc, G0, G1];
                                            false -> nil
                                        end;
                                        false -> nil
                                    end
                                end
                            end
                    end
            end
    end.

%% Returns 0 (not fusible), 1 (1-insn cmp/fcmp/ovf+br), or 2 (2-insn l.and + l.eq/ne 0 + br)
%% When from-bjoin-p is true, tbref/fbref came from a bool-join block J (not exclusively this block),
%% so edge-arg substitution is disallowed and uc == 1 is required strictly.
xa_be_x64_fusible_br_kind(Insts, Ni, Term, UseCntM, AirFn, Ctx, FromBjoinP) ->
    case ((Ni =< 0) orelse (Term =:= nil orelse Term =:= []) orelse al_truthy(begin
    Top = xa_air_term_op(Term),
    (not (case is_list(Top) of
    true -> Top;
    false -> al_str(Top)
end =:= "br"))
end)) of
        true -> 0;
        false ->
            Targs = xa_air_term_args(Term),
            case ((Targs =:= nil orelse Targs =:= []) orelse (not (xa_air_v_op_tag(al_car(Targs)) =:= var))) of
                true -> 0;
                false ->
                    Cname = xa_air_v_op_arg1(al_car(Targs)),
                    Uc = maps:get(Cname, UseCntM, nil),
                    Tbref = al_nth(1, Targs),
                    Fbref = al_nth(2, Targs),
                    NtUses = case al_truthy(FromBjoinP) of
                        true -> 0;
                        false -> xa_be_x64_bref_var_count_loop(Cname, xa_air_v_op_arg2(Tbref), 0)
                    end,
                    NfUses = case al_truthy(FromBjoinP) of
                        true -> 0;
                        false -> xa_be_x64_bref_var_count_loop(Cname, xa_air_v_op_arg2(Fbref), 0)
                    end,
                    NEdge = al_wrap((NtUses + NfUses)),
                    case ((Uc =:= nil orelse Uc =:= []) orelse (not (Uc =:= al_wrap((1 + NEdge))))) of
                        true -> 0;
                        false -> case ((NEdge > 0) andalso ((not al_truthy(xa_be_x64_bref_subst_safe_p(Cname, Tbref, AirFn, al_at(Ctx, 7)))) orelse (not al_truthy(xa_be_x64_bref_subst_safe_p(Cname, Fbref, AirFn, al_at(Ctx, 7)))))) of
                            true -> 0;
                            false -> LastIns = xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
                            Lop0 = xa_air_inst_op(LastIns),
                            Lop = case is_list(Lop0) of
                                true -> Lop0;
                                false -> al_str(Lop0)
                            end,
                            Ldsts = xa_air_inst_dsts(LastIns),
                            case (al_truthy(xa_be_x64_cmp_op_p(Lop)) orelse (Lop =:= "l.fcmp")) of
                                true -> case ((is_list(Ldsts) andalso Ldsts =/= []) andalso al_null(al_cdr(Ldsts)) andalso (xa_air_v_dst_name(al_car(Ldsts)) =:= Cname)) of
                                    true ->
                                        case ((Ni >= 2) andalso (not al_null(xa_be_x64_and_test_info(xa_air_v_inst_at(Insts, al_wrap((Ni - 2))), LastIns, UseCntM, al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4))))) of
                                            true -> 2;
                                            false -> 1
                                        end;
                                    false -> 0
                                end;
                                false -> case ((Lop =:= "l.add.ovf") orelse (Lop =:= "l.sub.ovf") orelse (Lop =:= "l.mul.ovf") orelse (Lop =:= "l.add.c") orelse (Lop =:= "l.sub.c")) of
                                    true -> case ((is_list(Ldsts) andalso Ldsts =/= []) andalso al_pairp(al_cdr(Ldsts)) andalso (xa_air_v_dst_name(al_nth(1, Ldsts)) =:= Cname)) of
                                        true -> 1;
                                        false -> 0
                                    end;
                                    false -> 0
                                end
                            end
                        end
                    end
            end
    end.

%% Check if a block's `br` consumes a single-use flag produced by the immediately preceding cmp/fcmp/ovf op.
xa_be_x64_fusible_br_p(Insts, Ni, Term, UseCntM) ->
    case ((Ni =< 0) orelse (Term =:= nil orelse Term =:= []) orelse al_truthy(begin
    Top = xa_air_term_op(Term),
    (not (case is_list(Top) of
    true -> Top;
    false -> al_str(Top)
end =:= "br"))
end)) of
        true -> nil;
        false ->
            Targs = xa_air_term_args(Term),
            case ((Targs =:= nil orelse Targs =:= []) orelse (not (xa_air_v_op_tag(al_car(Targs)) =:= var))) of
                true -> nil;
                false ->
                    Cname = xa_air_v_op_arg1(al_car(Targs)),
                    Uc = maps:get(Cname, UseCntM, nil),
                    case ((Uc =:= nil orelse Uc =:= []) orelse (not (Uc =:= 1))) of
                        true -> nil;
                        false ->
                            LastIns = xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
                            Lop0 = xa_air_inst_op(LastIns),
                            Lop = case is_list(Lop0) of
                                true -> Lop0;
                                false -> al_str(Lop0)
                            end,
                            Ldsts = xa_air_inst_dsts(LastIns),
                            case (al_truthy(xa_be_x64_cmp_op_p(Lop)) orelse (Lop =:= "l.fcmp")) of
                                true -> ((is_list(Ldsts) andalso Ldsts =/= []) andalso al_null(al_cdr(Ldsts)) andalso (xa_air_v_dst_name(al_car(Ldsts)) =:= Cname));
                                false -> case ((Lop =:= "l.add.ovf") orelse (Lop =:= "l.sub.ovf") orelse (Lop =:= "l.mul.ovf") orelse (Lop =:= "l.add.c") orelse (Lop =:= "l.sub.c")) of
                                    true -> ((is_list(Ldsts) andalso Ldsts =/= []) andalso al_pairp(al_cdr(Ldsts)) andalso (xa_air_v_dst_name(al_nth(1, Ldsts)) =:= Cname));
                                    false -> nil
                                end
                            end
                    end
            end
    end.

xa_be_x64_lower_fused_and_br(Bid, PrevIns, LastIns, Term, NextBid, AirFn, Ctx, St) ->
    Targs = xa_air_term_args(Term),
    Cname = xa_air_v_op_arg1(al_car(Targs)),
    Tbref = xa_be_x64_bref_subst(Cname, 1, al_nth(1, Targs)),
    Fbref = xa_be_x64_bref_subst(Cname, 0, al_nth(2, Targs)),
    DataMap = al_at(Ctx, 1),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    Fr = al_at(Ctx, 4),
    Tinfo = xa_be_x64_and_test_info(PrevIns, LastIns, al_at(Ctx, 8), LocMap, Vmap, Fr),
    Kind = al_nth(0, Tinfo),
    Cc = al_nth(1, Tinfo),
    St1 = case (Kind =:= imm) of
        true ->
            OpX = al_nth(2, Tinfo),
            Mask = al_nth(3, Tinfo),
            Xg = case (xa_air_v_op_tag(OpX) =:= var) of
                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpX), LocMap, Vmap, Fr));
                false -> -1
            end,
            case (Xg >= 0) of
                true -> xa_be_x64_emit([13, Xg, Mask], St);
                false ->
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_op_gpr(OpX, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    xa_be_x64_emit([13, 11, Mask], _Th2)
            end;
        false -> xa_be_x64_emit([28, al_nth(2, Tinfo), al_nth(3, Tinfo)], St)
    end,
    xa_be_x64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1).

%% Lower a fused compare/fcmp/ovf + `br` pair directly from RFLAGS without materializing a b1 boolean.
xa_be_x64_lower_fused_br(Bid, LastIns, Term, NextBid, AirFn, Ctx, St) ->
    Lop0 = xa_air_inst_op(LastIns),
    Lop = case is_list(Lop0) of
        true -> Lop0;
        false -> al_str(Lop0)
    end,
    Largs = xa_air_inst_args(LastIns),
    Ldsts = xa_air_inst_dsts(LastIns),
    Targs = xa_air_term_args(Term),
    Cname = xa_air_v_op_arg1(al_car(Targs)),
    Tbref = xa_be_x64_bref_subst(Cname, 1, al_nth(1, Targs)),
    Fbref = xa_be_x64_bref_subst(Cname, 0, al_nth(2, Targs)),
    DataMap = al_at(Ctx, 1),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    Fr = al_at(Ctx, 4),
    Valtbl = xa_air_fn_valtbl(AirFn),
    case al_truthy(xa_be_x64_cmp_op_p(Lop)) of
        true -> Cc0 = xa_be_x64_cmp_op_cc(Lop),
        Cres = xa_be_x64_emit_cmp_flags_cc(Cc0, nil, al_nth(0, Largs), al_nth(1, Largs), LocMap, Vmap, Fr, DataMap, St),
        xa_be_x64_emit_cc_br(al_car(Cres), Bid, Tbref, Fbref, NextBid, AirFn, Ctx, al_cdr(Cres));
        false -> case (Lop =:= "l.fcmp") of
            true -> Fres = xa_be_x64_emit_fcmp_flags(Largs, Valtbl, LocMap, Vmap, Fr, DataMap, St),
            Pred = al_car(Fres),
            St1 = al_cdr(Fres),
            case ((Pred =:= "oeq") orelse (Pred =:= "eq") orelse (Pred =:= "une") orelse (Pred =:= "ne") orelse (Pred =:= "ord") orelse (Pred =:= "uno")) of
                true -> xa_be_x64_emit_fcmp2_br(Pred, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1);
                false -> case (Pred =:= "ueq") of
                    true -> xa_be_x64_emit_cc_br("e", Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1);
                    false -> case (Pred =:= "one") of
                        true -> xa_be_x64_emit_cc_br("ne", Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1);
                        false -> case ((Pred =:= "ult") orelse (Pred =:= "ugt")) of
                            true -> xa_be_x64_emit_cc_br("b", Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1);
                            false -> case ((Pred =:= "ule") orelse (Pred =:= "uge")) of
                                true -> xa_be_x64_emit_cc_br("be", Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1);
                                false -> case ((Pred =:= "ole") orelse (Pred =:= "le") orelse (Pred =:= "oge") orelse (Pred =:= "ge")) of
                                    true -> xa_be_x64_emit_cc_br("ae", Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1);
                                    false -> xa_be_x64_emit_cc_br("a", Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1)
                                end
                            end
                        end
                    end
                end
            end;
            false -> D0Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_car(Ldsts)), LocMap, Vmap, Fr),
            RrOp = case ((Lop =:= "l.add.ovf") orelse (Lop =:= "l.add.c")) of
                true -> 23;
                false -> case ((Lop =:= "l.sub.ovf") orelse (Lop =:= "l.sub.c")) of
                    true -> 24;
                    false -> 37
                end
            end,
            Cc = case ((Lop =:= "l.add.c") orelse (Lop =:= "l.sub.c")) of
                true -> "b";
                false -> "o"
            end,
            St1_1 = xa_be_x64_emit_alu_ovf_core(RrOp, Cc, D0Xloc, nil, nil, al_nth(0, Largs), al_nth(1, Largs), LocMap, Vmap, Fr, DataMap, St),
            xa_be_x64_emit_cc_br(Cc, Bid, Tbref, Fbref, NextBid, AirFn, Ctx, St1_1)
        end
    end.

%% Emit an x86-64 inline trap call, establishing an rbp frame first when frameless so backtraces include the leaf.
xa_be_x64_emit_trap_call(Lbl, Fr, St) ->
    St1 = case al_truthy(xa_be_x64_fr_frameless_p(Fr)) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([18, 5], _Th1),
            xa_be_x64_emit([1, 5, 4], _Th2);
        false -> St
    end,
    _Th1_1 = St1,
    _Th2_1 = xa_be_x64_emit([9, Lbl], _Th1_1),
    xa_be_x64_emit([75], _Th2_1).

%% Emit a cold-path x86-64 trap call with a minimal rbp frame when frameless so backtraces preserve the trapping leaf.
xa_be_x64_emit_trap_call_cold(Lbl, Fr, St) ->
    St1 = case al_truthy(xa_be_x64_fr_frameless_p(Fr)) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit_cold([18, 5], _Th1),
            xa_be_x64_emit_cold([1, 5, 4], _Th2);
        false -> St
    end,
    _Th1_1 = St1,
    _Th2_1 = xa_be_x64_emit_cold([9, Lbl], _Th1_1),
    xa_be_x64_emit_cold([75], _Th2_1).

%% Map an AIR trap kind (type, bounds, div0, arity, overflow, cap, stack, fuel, oom, etc.) to its runtime trap symbol.
xa_be_x64_trap_label(Kind) ->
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

%% Lower all AIR block terminators (jump, br, switch, ret, tailcall/*, h.catch-ret with arena unwind, trap, unreachable).
xa_be_x64_lower_term(Bid, Term, NextBid, AirFn, Ctx, St) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> St;
        false ->
            Op0 = xa_air_term_op(Term),
            Opstr = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Args = xa_air_term_args(Term),
            FnLblMap = al_at(Ctx, 0),
            DataMap = al_at(Ctx, 1),
            LocMap = al_at(Ctx, 2),
            Vmap = al_at(Ctx, 3),
            Fr = al_at(Ctx, 4),
            RaRes = al_at(Ctx, 5),
            BlkLblMap = al_at(Ctx, 6),
            Bmap = al_at(Ctx, 7),
            Valtbl = xa_air_fn_valtbl(AirFn),
            Pcs = xa_air_ra_res_parcopies(RaRes),
            case (Opstr =:= "jump") of
                true -> xa_be_x64_emit_jump_to_bref(Bid, al_car(Args), NextBid, AirFn, Ctx, St);
                false -> case (Opstr =:= "br") of
                    true -> OpC = al_nth(0, Args),
                    Tbref = al_nth(1, Args),
                    Fbref = al_nth(2, Args),
                    Cg = case (xa_air_v_op_tag(OpC) =:= var) of
                        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpC), LocMap, Vmap, Fr));
                        false -> -1
                    end,
                    StTst = case (Cg >= 0) of
                        true -> xa_be_x64_emit([28, Cg, Cg], St);
                        false ->
                            _Th1 = St,
                            _Th2 = xa_be_x64_load_op_gpr(OpC, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                            xa_be_x64_emit([28, 11, 11], _Th2)
                    end,
                    xa_be_x64_emit_cc_br("ne", Bid, Tbref, Fbref, NextBid, AirFn, Ctx, StTst);
                    false -> case (Opstr =:= "switch") of
                        true -> Jinfo = xa_be_x64_switch_jtbl_info(Args, Valtbl),
                        case (not (Jinfo =:= nil orelse Jinfo =:= [])) of
                            true -> xa_be_x64_emit_switch_jtbl(Bid, Jinfo, NextBid, AirFn, Ctx, St);
                            false ->
                                OpScrut = al_car(Args),
                                Sty = xa_air_v_op_type(OpScrut, Valtbl),
                                ScrutValP = xa_air_v_type_is_p(Sty, "val"),
                                RevRest = lists:reverse(al_cdr(Args)),
                                DefBref = al_car(RevRest),
                                Arms = lists:reverse(al_cdr(RevRest)),
                                xa_be_x64_emit_switch_arms(Bid, OpScrut, ScrutValP, Arms, DefBref, NextBid, AirFn, Ctx, St)
                        end;
                        false -> case (Opstr =:= "ret") of
                            true -> xa_be_x64_emit_ret(Args, AirFn, Ctx, St);
                            false -> case ((Opstr =:= "tailcall") orelse (Opstr =:= "tailcall.u")) of
                                true -> Cname = xa_air_v_callee_name(Args),
                                Flbl = xa_be_x64_fn_lbl(Cname, FnLblMap),
                                Tg = xa_be_x64_retguard_code(xa_air_term_attrs(Term)),
                                St1 = begin
                                    _Th1_1 = St,
                                    _Th2_1 = xa_be_x64_emit_fixed_args_setup(al_cdr(Args), nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_1),
                                    _Th3 = xa_be_x64_emit_prof_exit(Fr, _Th2_1),
                                    xa_be_x64_emit_epilogue(Fr, _Th3)
                                end,
                                case (Tg =:= nil orelse Tg =:= []) of
                                    true -> xa_be_x64_emit([7, Flbl], St1);
                                    false ->
                                        _Th1_2 = St1,
                                        _Th2_2 = xa_be_x64_emit([15, 11, Flbl], _Th1_2),
                                        _Th3_1 = xa_be_x64_emit([4, 0, Tg], _Th2_2),
                                        xa_be_x64_emit([7, "rt_tail_guard"], _Th3_1)
                                end;
                                false -> case (Opstr =:= "tailcall.clo") of
                                    true -> xa_be_x64_emit_tailcall_clo(Args, xa_air_term_attrs(Term), AirFn, Ctx, St);
                                    false -> case (Opstr =:= "tailcall.rt") of
                                        true -> RtName = xa_air_v_callee_name(Args),
                                        Cargs = al_cdr(Args),
                                        VarP = xa_be_x64_rt_variadic_p(RtName),
                                        Tg_1 = xa_be_x64_retguard_code(xa_air_term_attrs(Term)),
                                        case al_truthy(VarP) of
                                            true ->
                                                Argc = xa_list_len(Cargs),
                                                St1_1 = begin
                                                    _Th1_3 = St,
                                                    _Th2_3 = xa_be_x64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, _Th1_3),
                                                    _Th3_2 = xa_be_x64_emit([4, 7, Argc], _Th2_3),
                                                    _Th4 = xa_be_x64_emit(case (Argc =:= 0) of
    true -> [4, 6, 0];
    false -> [14, 6, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
end, _Th3_2),
                                                    _Th5 = xa_be_x64_emit([150, 224, 0], _Th4),
                                                    _Th6 = xa_be_x64_emit([9, RtName], _Th5),
                                                    xa_be_x64_scrub_stage_slots(Argc, Fr, _Th6)
                                                end,
                                                case (Tg_1 =:= nil orelse Tg_1 =:= []) of
                                                    true -> xa_be_x64_emit_mv_fwd_epilogue(Fr, St1_1);
                                                    false ->
                                                        _Th1_4 = St1_1,
                                                        _Th2_4 = xa_be_x64_emit([4, 11, Tg_1], _Th1_4),
                                                        _Th3_3 = xa_be_x64_emit([9, "rt_tail_guard_chk"], _Th2_4),
                                                        _Th4_1 = xa_be_x64_emit_prof_exit(Fr, _Th3_3),
                                                        _Th5_1 = xa_be_x64_emit_epilogue(Fr, _Th4_1),
                                                        xa_be_x64_emit([21], _Th5_1)
                                                end;
                                            false ->
                                                St1_2 = begin
                                                    _Th1_5 = St,
                                                    _Th2_5 = xa_be_x64_emit_fixed_args_setup(Cargs, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_5),
                                                    _Th3_4 = xa_be_x64_emit_prof_exit(Fr, _Th2_5),
                                                    xa_be_x64_emit_epilogue(Fr, _Th3_4)
                                                end,
                                                case (Tg_1 =:= nil orelse Tg_1 =:= []) of
                                                    true -> xa_be_x64_emit([7, RtName], St1_2);
                                                    false ->
                                                        _Th1_6 = St1_2,
                                                        _Th2_6 = xa_be_x64_emit([15, 11, RtName], _Th1_6),
                                                        _Th3_5 = xa_be_x64_emit([4, 0, Tg_1], _Th2_6),
                                                        xa_be_x64_emit([7, "rt_tail_guard"], _Th3_5)
                                                end
                                        end;
                                        false -> case (Opstr =:= "h.catch-ret") of
                                            true -> M = xa_list_len(Args),
                                            case (M =:= 0) of
                                                true -> _Th1_7 = St,
                                                _Th2_7 = xa_be_x64_emit([150, 224, 0], _Th1_7),
                                                _Th3_6 = xa_be_x64_emit([4, 7, 7], _Th2_7),
                                                xa_be_x64_emit([7, "rt_unwind_return"], _Th3_6);
                                                false -> case (M =:= 1) of
                                                    true -> _Th1_8 = St,
                                                    _Th2_8 = xa_be_x64_emit([150, 224, 0], _Th1_8),
                                                    _Th3_7 = xa_be_x64_load_op_gpr(al_car(Args), 7, LocMap, Vmap, Fr, true, DataMap, _Th2_8),
                                                    xa_be_x64_emit([7, "rt_unwind_return"], _Th3_7);
                                                    false -> LnoaR = xa_be_x64_new_lbl(".Lcrna_", St),
                                                    Lnoa = al_car(LnoaR),
                                                    St1_3 = xa_be_x64_store_mv_extra(Args, 0, true, LocMap, Vmap, Fr, DataMap, al_cdr(LnoaR)),
                                                    MvPairs = xa_be_x64_mv_reg_pairs_typed(Args, ["rdi", "rdx", "rcx", "r8"], true, LocMap, Vmap, nil, nil),
                                                    Movs = case al_null(al_car(MvPairs)) of
                                                        true -> nil;
                                                        false -> xa_air_ra_resolve_parcopy(al_car(MvPairs), "r11")
                                                    end,
                                                    _Th1_9 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                                                        true -> error(("catch-ret parcopy err: " ++ al_nth(1, Movs)));
                                                        false -> xa_be_x64_emit_parcopy_movs(Movs, Fr, St1_3)
                                                    end,
                                                    _Th2_9 = xa_be_x64_load_imm_typed_args(al_cdr(MvPairs), LocMap, Vmap, Fr, DataMap, _Th1_9),
                                                    _Th3_8 = xa_be_x64_emit([70, 9, 208], _Th2_9),
                                                    _Th4_2 = xa_be_x64_emit([10, 9, 0], _Th3_8),
                                                    _Th5_2 = xa_be_x64_emit([5, "e", "rt_unwind_return"], _Th4_2),
                                                    _Th6_1 = xa_be_x64_emit([70, 0, 65496], _Th5_2),
                                                    _Th7 = xa_be_x64_emit([10, 0, 0], _Th6_1),
                                                    _Th8 = xa_be_x64_emit([5, "e", Lnoa], _Th7),
                                                    _Th9 = xa_be_x64_emit([18, 7], _Th8),
                                                    _Th10 = xa_be_x64_emit([18, 2], _Th9),
                                                    _Th11 = xa_be_x64_emit([18, 1], _Th10),
                                                    _Th12 = xa_be_x64_emit([18, 8], _Th11),
                                                    _Th13 = xa_be_x64_emit([18, 9], _Th12),
                                                    _Th14 = xa_be_x64_emit([1, 10, 4], _Th13),
                                                    _Th15 = xa_be_x64_emit([31, 4, -16], _Th14),
                                                    _Th16 = xa_be_x64_emit([18, 10], _Th15),
                                                    _Th17 = xa_be_x64_emit([12, 4, 8], _Th16),
                                                    _Th18 = xa_be_x64_emit([2, 7, 9, 8], _Th17),
                                                    _Th19 = xa_be_x64_emit([1, 6, 9], _Th18),
                                                    _Th20 = xa_be_x64_emit([9, "rt_arena_unwind_to"], _Th19),
                                                    _Th21 = xa_be_x64_emit([11, 4, 8], _Th20),
                                                    _Th22 = xa_be_x64_emit([19, 10], _Th21),
                                                    _Th23 = xa_be_x64_emit([1, 4, 10], _Th22),
                                                    _Th24 = xa_be_x64_emit([19, 9], _Th23),
                                                    _Th25 = xa_be_x64_emit([19, 8], _Th24),
                                                    _Th26 = xa_be_x64_emit([19, 1], _Th25),
                                                    _Th27 = xa_be_x64_emit([19, 2], _Th26),
                                                    _Th28 = xa_be_x64_emit([19, 7], _Th27),
                                                    _Th29 = xa_be_x64_emit([0, Lnoa], _Th28),
                                                    _Th30 = xa_be_x64_emit([4, 11, M], _Th29),
                                                    _Th31 = xa_be_x64_emit([71, 216, 11], _Th30),
                                                    _Th32 = xa_be_x64_emit([2, 10, 9, 16], _Th31),
                                                    _Th33 = xa_be_x64_emit([71, 224, 10], _Th32),
                                                    _Th34 = xa_be_x64_emit([2, 10, 9, 0], _Th33),
                                                    _Th35 = xa_be_x64_emit([71, 208, 10], _Th34),
                                                    _Th36 = xa_be_x64_emit([2, 5, 9, 8], _Th35),
                                                    _Th37 = xa_be_x64_emit([2, 4, 9, 16], _Th36),
                                                    _Th38 = xa_be_x64_emit([2, 11, 9, 24], _Th37),
                                                    _Th39 = xa_be_x64_emit([1, 0, 7], _Th38),
                                                    xa_be_x64_emit([60, 11], _Th39)
                                                end
                                            end;
                                            false -> case (Opstr =:= "trap") of
                                                true -> Kind = al_str(xa_air_v_op_arg1(al_car(Args))),
                                                case (Kind =:= "user") of
                                                    true -> Targs = al_cdr(Args),
                                                    Argc_1 = xa_list_len(Targs),
                                                    _Th1_10 = St,
                                                    _Th2_10 = xa_be_x64_stage_argv_loop(Targs, 0, Argc_1, Fr, LocMap, Vmap, DataMap, _Th1_10),
                                                    _Th3_9 = xa_be_x64_emit([4, 7, Argc_1], _Th2_10),
                                                    _Th4_3 = xa_be_x64_emit(case (Argc_1 =:= 0) of
    true -> [4, 6, 0];
    false -> [14, 6, 5, xa_be_x64_stage_argv_off(Fr, Argc_1)]
end, _Th3_9),
                                                    _Th5_3 = xa_be_x64_emit([9, "rt_b_error"], _Th4_3),
                                                    _Th6_2 = xa_be_x64_scrub_stage_slots(Argc_1, Fr, _Th5_3),
                                                    xa_be_x64_emit_mv_fwd_epilogue(Fr, _Th6_2);
                                                    false -> case ((Kind =:= "i64") andalso al_pairp(al_cdr(Args))) of
                                                        true -> _Th1_11 = St,
                                                        _Th2_11 = xa_be_x64_load_op_gpr(al_nth(1, Args), 7, LocMap, Vmap, Fr, nil, DataMap, _Th1_11),
                                                        _Th3_10 = xa_be_x64_emit([1, 6, 7], _Th2_11),
                                                        xa_be_x64_emit_trap_call(xa_be_x64_trap_label(Kind), Fr, _Th3_10);
                                                        false -> xa_be_x64_emit_trap_call(xa_be_x64_trap_label(Kind), Fr, St)
                                                    end
                                                end;
                                                false -> case (Opstr =:= "unreachable") of
                                                    true -> xa_be_x64_emit_trap_call("rt_err_type", Fr, St);
                                                    false -> error(("Unknown AIR terminator: " ++ Opstr))
                                                end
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

%% Gather RA locations, resolved x64 operands, and liveness flags for a catch handler block's parameters.
xa_be_x64_collect_handler_params(Params, LocMap, Vmap, Fr, RaAcc, XlAcc, LiveAcc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [lists:reverse(RaAcc), lists:reverse(XlAcc), lists:reverse(LiveAcc)];
        false ->
            Pname = xa_air_v_param_name(al_car(Params)),
            Vid = maps:get(Pname, Vmap, nil),
            LiveP = maps:is_key(Vid, xa_be_x64_fr_live_m(Fr)),
            Raloc = maps:get(Vid, LocMap, nil),
            Xloc = xa_be_x64_resolve_loc(Raloc, Fr),
            xa_be_x64_collect_handler_params(al_cdr(Params), LocMap, Vmap, Fr, [Raloc | RaAcc], [Xloc | XlAcc], [LiveP | LiveAcc])
    end.

%% Emit catch-handler landing-pad prologue: restore callee-saved roots from the counted frame
%% and receive single- or multi-value caught payloads while clearing the MV marker.
xa_be_x64_emit_handler_entry(Blk, Ctx, St) ->
    Fr = al_at(Ctx, 4),
    LocMap = al_at(Ctx, 2),
    Vmap = al_at(Ctx, 3),
    Params = xa_air_blk_params(Blk),
    Np = xa_list_len(Params),
    St1 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(Fr), 0, St),
    case (Np =:= 0) of
        true -> xa_be_x64_emit([150, 224, 0], St1);
        false -> case (Np =:= 1) of
            true -> P0 = al_car(Params),
            Pname = xa_air_v_param_name(P0),
            Live0 = xa_be_x64_vname_live_p(Pname, Vmap, xa_be_x64_fr_live_m(Fr)),
            St2 = case al_truthy(Live0) of
                true -> xa_be_x64_store_gpr(xa_be_x64_vreg_loc(Pname, LocMap, Vmap, Fr), 0, St1);
                false -> St1
            end,
            xa_be_x64_emit([150, 224, 0], St2);
            false -> Hp = xa_be_x64_collect_handler_params(Params, LocMap, Vmap, Fr, nil, nil, nil),
            xa_be_x64_emit_mv_gpr_recv_core(al_nth(0, Hp), al_nth(1, Hp), al_nth(2, Hp), Fr, nil, St1)
        end
    end.

%% Check if ins0 (l.load*/l.loadx of i8/i32) + ins1 (l.zext to i64/i32) can fuse directly
xa_be_x64_fusible_load_zext_p(Ins0, Ins1, UseCntM) ->
    Op1Raw = xa_air_inst_op(Ins1),
    Op1 = case is_list(Op1Raw) of
        true -> Op1Raw;
        false -> al_str(Op1Raw)
    end,
    case (not (Op1 =:= "l.zext")) of
        true -> nil;
        false ->
            Op0Raw = xa_air_inst_op(Ins0),
            Op0 = case is_list(Op0Raw) of
                true -> Op0Raw;
                false -> al_str(Op0Raw)
            end,
            case (not ((Op0 =:= "l.load") orelse (Op0 =:= "l.load.imm") orelse (Op0 =:= "l.load.vol") orelse (Op0 =:= "l.load.acq") orelse (Op0 =:= "l.load.sc") orelse (Op0 =:= "l.loadx"))) of
                true -> nil;
                false ->
                    D0s = xa_air_inst_dsts(Ins0),
                    D1s = xa_air_inst_dsts(Ins1),
                    case (not ((is_list(D0s) andalso D0s =/= []) andalso al_null(al_cdr(D0s)) andalso (is_list(D1s) andalso D1s =/= []) andalso al_null(al_cdr(D1s)))) of
                        true -> nil;
                        false ->
                            Ld0 = al_car(D0s),
                            Vname = xa_air_v_dst_name(Ld0),
                            Dty0 = al_str(xa_air_v_dst_type(Ld0)),
                            Args0 = xa_air_inst_args(Ins0),
                            HasTy0 = ((is_list(Args0) andalso Args0 =/= []) andalso (xa_air_v_op_tag(al_car(Args0)) =:= 'imm-type')),
                            Mty0 = case al_truthy(HasTy0) of
                                true -> al_str(xa_air_v_op_arg1(al_car(Args0)));
                                false -> Dty0
                            end,
                            Args1 = xa_air_inst_args(Ins1),
                            HasTy1 = ((is_list(Args1) andalso Args1 =/= []) andalso (xa_air_v_op_tag(al_car(Args1)) =:= 'imm-type')),
                            Src1 = case al_truthy(HasTy1) of
                                true -> al_nth(1, Args1);
                                false -> al_car(Args1)
                            end,
                            Dty1 = al_str(xa_air_v_dst_type(al_car(D1s))),
                            ((maps:get(Vname, UseCntM, nil) =:= 1) andalso (xa_air_v_op_tag(Src1) =:= var) andalso (xa_air_v_op_arg1(Src1) =:= Vname) andalso (((Mty0 =:= "i8") andalso (Dty0 =:= "i8") andalso ((Dty1 =:= "i64") orelse (Dty1 =:= "i32"))) orelse ((Mty0 =:= "i32") andalso (Dty0 =:= "i32") andalso (Dty1 =:= "i64"))))
                    end
            end
    end.

%% Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
xa_be_x64_lower_blk_insts(Insts, I, N, Bstart, AirFn, Ctx, St) ->
    case (I >= N) of
        true -> St;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            case ((al_wrap((I + 1)) < N) andalso al_truthy(xa_be_x64_fusible_load_zext_p(Ins, xa_air_v_inst_at(Insts, al_wrap((I + 1))), al_at(Ctx, 8)))) of
                true ->
                    Ins1 = xa_air_v_inst_at(Insts, al_wrap((I + 1))),
                    Op0Raw = xa_air_inst_op(Ins),
                    Op0 = case is_list(Op0Raw) of
                        true -> Op0Raw;
                        false -> al_str(Op0Raw)
                    end,
                    Zd0 = al_car(xa_air_inst_dsts(Ins1)),
                    Zd0Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(Zd0), al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4)),
                    Dty0 = xa_air_v_dst_type(al_car(xa_air_inst_dsts(Ins))),
                    St1 = case (Op0 =:= "l.loadx") of
                        true -> xa_be_x64_emit_loadx_ex(Zd0Xloc, xa_air_inst_args(Ins), Dty0, true, al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4), al_at(Ctx, 1), St);
                        false -> xa_be_x64_emit_load_ex(Zd0Xloc, xa_air_inst_args(Ins), Dty0, ((Op0 =:= "l.load.acq") orelse (Op0 =:= "l.load.sc")), true, al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4), al_at(Ctx, 1), St)
                    end,
                    xa_be_x64_lower_blk_insts(Insts, al_wrap((I + 2)), N, Bstart, AirFn, Ctx, St1);
                false ->
                    Ipos = al_wrap((Bstart + al_wrap((2 * al_wrap((I + 1)))))),
                    Op0Raw_1 = xa_air_inst_op(Ins),
                    Opstr = case is_list(Op0Raw_1) of
                        true -> Op0Raw_1;
                        false -> al_str(Op0Raw_1)
                    end,
                    St1_1 = case (Opstr =:= "l.fma") of
                        true ->
                            Args = xa_air_inst_args(Ins),
                            D0 = al_car(xa_air_inst_dsts(Ins)),
                            D0Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(D0), al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4)),
                            xa_be_x64_emit_fma(D0Xloc, xa_air_v_dst_type(D0), al_nth(0, Args), al_nth(1, Args), al_nth(2, Args), al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4), al_at(Ctx, 1), St);
                        false -> xa_be_x64_lower_inst(Ins, Ipos, AirFn, Ctx, St)
                    end,
                    xa_be_x64_lower_blk_insts(Insts, al_wrap((I + 1)), N, Bstart, AirFn, Ctx, St1_1)
            end
    end.

%% Detect pure boolean-join trampoline blocks J(p) -> (br p T F) [with optional 1-insn b1-normalize/eq0/ne0]
%% Soundness: p (and optional q) have total function use-cnt == 1, so neither T nor F nor any block reads p/q.
xa_be_x64_bool_join_info(Blk, Bid, UseCntM) ->
    case (Bid =:= 0) of
        true -> nil;
        false ->
            Battrs = xa_air_blk_attrs(Blk),
            case ((is_list(Battrs) andalso Battrs =/= []) andalso (al_truthy(xa_air_v_has_attr_p(Battrs, "handler")) orelse al_truthy(xa_air_v_has_attr_p(Battrs, "loop-header")))) of
                true -> nil;
                false ->
                    Params = xa_air_blk_params(Blk),
                    Tm = xa_air_blk_term(Blk),
                    case ((Params =:= nil orelse Params =:= []) orelse al_pairp(al_cdr(Params)) orelse (Tm =:= nil orelse Tm =:= []) orelse (not (al_str(xa_air_term_op(Tm)) =:= "br"))) of
                        true -> nil;
                        false ->
                            P0 = al_car(Params),
                            Pname = xa_air_v_param_name(P0),
                            Pty = xa_air_v_param_type(P0),
                            Bname = xa_air_blk_name(Blk),
                            Targs = xa_air_term_args(Tm),
                            Tc = al_car(Targs),
                            Tbref = al_nth(1, Targs),
                            Fbref = al_nth(2, Targs),
                            Insts = xa_air_blk_insts(Blk),
                            Ni = xa_air_v_ninsts(Insts),
                            case (al_truthy(xa_air_v_type_is_p(Pty, "val")) orelse (not (xa_air_v_op_tag(Tc) =:= var)) orelse (not (maps:get(Pname, UseCntM, nil) =:= 1)) orelse (xa_air_v_op_arg1(Tbref) =:= Bname) orelse (xa_air_v_op_arg1(Fbref) =:= Bname)) of
                                true -> nil;
                                false ->
                                    Cname = xa_air_v_op_arg1(Tc),
                                    case ((Ni =:= 0) andalso (Cname =:= Pname)) of
                                        true -> [Tbref, Fbref];
                                        false -> case (Ni =:= 1) of
                                            true -> Ins0 = xa_air_v_inst_at(Insts, 0),
                                            Op0Raw = xa_air_inst_op(Ins0),
                                            Op0 = case is_list(Op0Raw) of
                                                true -> Op0Raw;
                                                false -> al_str(Op0Raw)
                                            end,
                                            D0s = xa_air_inst_dsts(Ins0),
                                            A0s = xa_air_inst_args(Ins0),
                                            case (not ((is_list(D0s) andalso D0s =/= []) andalso al_null(al_cdr(D0s)) andalso (xa_air_v_dst_name(al_car(D0s)) =:= Cname) andalso (maps:get(Cname, UseCntM, nil) =:= 1))) of
                                                true -> nil;
                                                false -> case (((Op0 =:= "l.ne") orelse (Op0 =:= "l.eq")) andalso al_truthy(begin
    X0 = al_nth(0, A0s),
    X1 = al_nth(1, A0s),
    (((xa_air_v_op_tag(X0) =:= var) andalso (xa_air_v_op_arg1(X0) =:= Pname) andalso (xa_air_v_op_tag(X1) =:= 'imm-i') andalso (xa_air_v_op_arg1(X1) =:= 0)) orelse ((xa_air_v_op_tag(X1) =:= var) andalso (xa_air_v_op_arg1(X1) =:= Pname) andalso (xa_air_v_op_tag(X0) =:= 'imm-i') andalso (xa_air_v_op_arg1(X0) =:= 0)))
end)) of
                                                    true -> case (Op0 =:= "l.eq") of
                                                        true -> [Fbref, Tbref];
                                                        false -> [Tbref, Fbref]
                                                    end;
                                                    false -> case (al_truthy(xa_air_v_type_is_p(Pty, "b1")) andalso (Op0 =:= "l.and") andalso al_truthy(begin
    X0_1 = al_nth(0, A0s),
    X1_1 = al_nth(1, A0s),
    (((xa_air_v_op_tag(X0_1) =:= var) andalso (xa_air_v_op_arg1(X0_1) =:= Pname) andalso (xa_air_v_op_tag(X1_1) =:= 'imm-i') andalso (xa_air_v_op_arg1(X1_1) =:= 1)) orelse ((xa_air_v_op_tag(X1_1) =:= var) andalso (xa_air_v_op_arg1(X1_1) =:= Pname) andalso (xa_air_v_op_tag(X0_1) =:= 'imm-i') andalso (xa_air_v_op_arg1(X0_1) =:= 1)))
end)) of
                                                        true -> [Tbref, Fbref];
                                                        false -> case (al_truthy(xa_air_v_type_is_p(Pty, "b1")) andalso (Op0 =:= "l.zext")) of
                                                            true -> HasTy = ((is_list(A0s) andalso A0s =/= []) andalso (xa_air_v_op_tag(al_car(A0s)) =:= 'imm-type')),
                                                            S0 = case al_truthy(HasTy) of
                                                                true -> al_nth(1, A0s);
                                                                false -> al_car(A0s)
                                                            end,
                                                            case ((xa_air_v_op_tag(S0) =:= var) andalso (xa_air_v_op_arg1(S0) =:= Pname)) of
                                                                true -> [Tbref, Fbref];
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
                            end
                    end
            end
    end.

xa_be_x64_build_bool_joins(Blks, I, N, UseCntM, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Info = xa_be_x64_bool_join_info(Blk, I, UseCntM),
            xa_be_x64_build_bool_joins(Blks, al_wrap((I + 1)), N, UseCntM, case (Info =:= nil orelse Info =:= []) of
    true -> M;
    false -> al_put(M, xa_air_blk_name(Blk), Info)
end)
    end.

xa_be_x64_resolve_bref(Bref, BjoinM, Hops) ->
    case ((Hops =< 0) orelse (BjoinM =:= nil orelse BjoinM =:= [])) of
        true -> Bref;
        false ->
            Bname = xa_air_v_op_arg1(Bref),
            Bargs = xa_air_v_op_arg2(Bref),
            Ent = case ((is_list(Bargs) andalso Bargs =/= []) andalso al_null(al_cdr(Bargs))) of
                true -> maps:get(Bname, BjoinM, nil);
                false -> nil
            end,
            case ((not (Ent =:= nil orelse Ent =:= [])) andalso (xa_air_v_op_tag(al_car(Bargs)) =:= 'imm-i')) of
                true ->
                    Nxt = case (xa_air_v_op_arg1(al_car(Bargs)) =:= 0) of
                        true -> al_nth(1, Ent);
                        false -> al_nth(0, Ent)
                    end,
                    xa_be_x64_resolve_bref(Nxt, BjoinM, al_wrap((Hops - 1)));
                false -> Bref
            end
    end.

xa_be_x64_norm_term_bjoin(Term, BjoinM) ->
    case ((Term =:= nil orelse Term =:= []) orelse (BjoinM =:= nil orelse BjoinM =:= []) orelse al_truthy(begin
    Top = xa_air_term_op(Term),
    (not (case is_list(Top) of
    true -> Top;
    false -> al_str(Top)
end =:= "jump"))
end)) of
        true -> Term;
        false ->
            Bref = al_car(xa_air_term_args(Term)),
            Bname = xa_air_v_op_arg1(Bref),
            Bargs = xa_air_v_op_arg2(Bref),
            Ent = case ((is_list(Bargs) andalso Bargs =/= []) andalso al_null(al_cdr(Bargs))) of
                true -> maps:get(Bname, BjoinM, nil);
                false -> nil
            end,
            case (Ent =:= nil orelse Ent =:= []) of
                true -> Term;
                false ->
                    A0 = al_car(Bargs),
                    case (xa_air_v_op_tag(A0) =:= var) of
                        true -> xa_air_mk_term(br, [A0, xa_be_x64_resolve_bref(al_nth(0, Ent), BjoinM, 5), xa_be_x64_resolve_bref(al_nth(1, Ent), BjoinM, 5)], nil, nil);
                        false -> case (xa_air_v_op_tag(A0) =:= 'imm-i') of
                            true -> xa_air_mk_term(jump, [xa_be_x64_resolve_bref(Bref, BjoinM, 6)], nil, nil);
                            false -> Term
                        end
                    end
            end
    end.

%% Emit all blocks in hot-before-cold order with 16B loop-header alignment, sandbox loop-header fuel ticks, handler
%% entries, and cmp+br fusion.
xa_be_x64_lower_blks_loop(Ord, AirFn, Ctx, St) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> St;
        false ->
            Bid = al_car(Ord),
            NextBid = case al_pairp(al_cdr(Ord)) of
                true -> al_car(al_cdr(Ord));
                false -> nil
            end,
            Blk = xa_air_v_blk_at(xa_air_fn_blocks(AirFn), Bid),
            Blbl = maps:get(Bid, al_at(Ctx, 6), nil),
            Ivinfo = xa_air_ra_res_ivinfo(al_at(Ctx, 5)),
            Bsh = maps:get(Bid, xa_air_ra_ivinfo_blk_spans(Ivinfo), nil),
            Bstart = case (Bsh =:= nil orelse Bsh =:= []) of
                true -> 0;
                false -> al_car(Bsh)
            end,
            Battrs = xa_air_blk_attrs(Blk),
            AlignM = al_at(Ctx, 10),
            AlignRecord = case (AlignM =:= nil orelse AlignM =:= []) of
                true -> nil;
                false -> maps:get(Bid, AlignM, nil)
            end,
            LhAlignP = case (AlignRecord =:= body) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (AlignRecord =:= nil orelse AlignRecord =:= []) of true -> case (not (Bid =:= 0)) of true -> case (is_list(Battrs) andalso Battrs =/= []) of true -> xa_air_v_has_attr_p(Battrs, "loop-header"); false -> nil end; false -> nil end; false -> nil end end,
            StAl = case al_truthy(LhAlignP) of
                true -> xa_be_x64_emit([51], St);
                false -> St
            end,
            St0 = xa_be_x64_emit([0, Blbl], StAl),
            LhTickP = case al_truthy(xa_cmod_sandbox_p(al_nth(2, St0))) of true -> case (is_list(Battrs) andalso Battrs =/= []) of true -> case al_truthy(xa_air_v_has_attr_p(Battrs, "loop-header")) of true -> (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirFn), "noguard"))); false -> nil end; false -> nil end; false -> nil end,
            St0b = case al_truthy(LhTickP) of
                true -> xa_be_x64_emit_sb_fuel_loop(xa_be_x64_fr_frameless_p(al_at(Ctx, 4)), St0);
                false -> St0
            end,
            HandlerP = case (is_list(Battrs) andalso Battrs =/= []) of true -> xa_air_v_has_attr_p(Battrs, "handler"); false -> nil end,
            St1 = case al_truthy(HandlerP) of
                true -> xa_be_x64_emit_handler_entry(Blk, Ctx, St0b);
                false -> St0b
            end,
            Insts = xa_air_blk_insts(Blk),
            Ni = xa_air_v_ninsts(Insts),
            OrigTerm = xa_air_blk_term(Blk),
            Term = xa_be_x64_norm_term_bjoin(OrigTerm, al_at(Ctx, 9)),
            FromBjoinP = (not (Term =:= OrigTerm)),
            Fkind = xa_be_x64_fusible_br_kind(Insts, Ni, Term, al_at(Ctx, 8), AirFn, Ctx, FromBjoinP),
            EmitN = case (Fkind =:= 2) of
                true -> al_wrap((Ni - 2));
                false -> case (Fkind =:= 1) of
                    true -> al_wrap((Ni - 1));
                    false -> Ni
                end
            end,
            St2 = xa_be_x64_lower_blk_insts(Insts, 0, EmitN, Bstart, AirFn, Ctx, St1),
            St3 = case (Fkind =:= 2) of
                true -> xa_be_x64_lower_fused_and_br(Bid, xa_air_v_inst_at(Insts, al_wrap((Ni - 2))), xa_air_v_inst_at(Insts, al_wrap((Ni - 1))), Term, NextBid, AirFn, Ctx, St2);
                false -> case (Fkind =:= 1) of
                    true -> xa_be_x64_lower_fused_br(Bid, xa_air_v_inst_at(Insts, al_wrap((Ni - 1))), Term, NextBid, AirFn, Ctx, St2);
                    false -> xa_be_x64_lower_term(Bid, Term, NextBid, AirFn, Ctx, St2)
                end
            end,
            xa_be_x64_lower_blks_loop(al_cdr(Ord), AirFn, Ctx, St3)
    end.

%% Partition the RA block order so non-entry `cold` blocks are deferred after hot blocks to improve I-cache locality.
xa_be_x64_partition_cold_order_ex(Ord, Blks, BjoinM, HotAcc, ColdAcc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> xa_append_fast(lists:reverse(HotAcc), lists:reverse(ColdAcc));
        false ->
            Bid = al_car(Ord),
            Blk = xa_air_v_blk_at(Blks, Bid),
            ColdP = case (not (Bid =:= 0)) of true -> case case al_pairp(xa_air_blk_attrs(Blk)) of true -> xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold"); false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((not (BjoinM =:= nil orelse BjoinM =:= [])) andalso maps:is_key(xa_air_blk_name(Blk), BjoinM)) end; false -> nil end,
            case al_truthy(ColdP) of
                true -> xa_be_x64_partition_cold_order_ex(al_cdr(Ord), Blks, BjoinM, HotAcc, [Bid | ColdAcc]);
                false -> xa_be_x64_partition_cold_order_ex(al_cdr(Ord), Blks, BjoinM, [Bid | HotAcc], ColdAcc)
            end
    end.

xa_be_x64_partition_cold_order(Ord, Blks, HotAcc, ColdAcc) ->
    xa_be_x64_partition_cold_order_ex(Ord, Blks, nil, HotAcc, ColdAcc).

%% Pre-allocate a unique `.Lb_*` code label for every block id in the function.
xa_be_x64_alloc_blk_lbls(I, N, LblMap, Cmod) ->
    case (I >= N) of
        true -> [LblMap | Cmod];
        false ->
            Lp = xa_cmod_label(".Lb_", Cmod),
            xa_be_x64_alloc_blk_lbls(al_wrap((I + 1)), N, al_put(LblMap, I, al_car(Lp)), al_cdr(Lp))
    end.

%% Validate that an IR register operand is an integer hardware register index in 0..15.
xa_be_x64_chk_reg_p(R) ->
    (is_number(R) andalso (R >= 0) andalso (R =< 15)).

%% Validate that a condition code string is a legal x86-64 jcc/setcc/cmovcc mnemonic.
xa_be_x64_chk_cc_p(Cc) ->
    (is_list(Cc) andalso ((Cc =:= "o") orelse (Cc =:= "no") orelse (Cc =:= "b") orelse (Cc =:= "ae") orelse (Cc =:= "e") orelse (Cc =:= "ne") orelse (Cc =:= "be") orelse (Cc =:= "a") orelse (Cc =:= "s") orelse (Cc =:= "ns") orelse (Cc =:= "l") orelse (Cc =:= "ge") orelse (Cc =:= "le") orelse (Cc =:= "g"))).

%% Validate one emitted x86-64 IR instruction's opcode range, register indices, imm32 bounds,
%% shift counts, and SIB index legality (rejecting rsp as SIB index).
xa_be_x64_chk_one_inst(Ins, Idx, Errs) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> [("non-pair IR instruction at #" ++ al_str(Idx)) | Errs];
        false ->
            Op = al_car(Ins),
            case (not is_number(Op)) of
                true -> [("non-integer opcode at #" ++ al_str(Idx)) | Errs];
                false -> case ((Op < 0) orelse (Op > 163) orelse (Op =:= 146) orelse (Op =:= 147) orelse (Op =:= 149)) of
                    true -> [("opcode out of range 0..163 at #" ++ al_str(Idx)) | Errs];
                    false -> case (Op =:= 0) of
                        true -> case al_null(al_nth(1, Ins)) of
                            true -> [("missing label name at #" ++ al_str(Idx)) | Errs];
                            false -> Errs
                        end;
                        false -> case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) of
                            true -> case al_null(al_nth(1, Ins)) of
                                true -> [("missing jump/call target at #" ++ al_str(Idx)) | Errs];
                                false -> Errs
                            end;
                            false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                true -> case (al_truthy(xa_be_x64_chk_cc_p(al_nth(1, Ins))) andalso (not al_null(al_nth(2, Ins)))) of
                                    true -> Errs;
                                    false -> [("invalid jcc operand at #" ++ al_str(Idx)) | Errs]
                                end;
                                false -> case (Op =:= 4) of
                                    true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso is_number(al_nth(2, Ins))) of
                                        true -> Errs;
                                        false -> [("invalid mov-ri operand at #" ++ al_str(Idx)) | Errs]
                                    end;
                                    false -> case ((Op =:= 10) orelse (Op =:= 11) orelse (Op =:= 12) orelse (Op =:= 13) orelse (Op =:= 31) orelse (Op =:= 32) orelse (Op =:= 33)) of
                                        true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso is_number(al_nth(2, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(2, Ins)))) of
                                            true -> Errs;
                                            false -> [("invalid reg-imm32 operand at #" ++ al_str(Idx)) | Errs]
                                        end;
                                        false -> case ((Op =:= 34) orelse (Op =:= 35) orelse (Op =:= 36) orelse (Op =:= 137)) of
                                            true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso is_number(al_nth(2, Ins)) andalso (al_nth(2, Ins) >= 0) andalso (al_nth(2, Ins) =< 63)) of
                                                true -> Errs;
                                                false -> [("invalid shift/rot imm operand at #" ++ al_str(Idx)) | Errs]
                                            end;
                                            false -> case ((Op =:= 15) orelse (Op =:= 16)) of
                                                true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso (not al_null(al_nth(2, Ins)))) of
                                                    true -> Errs;
                                                    false -> [("invalid rip load operand at #" ++ al_str(Idx)) | Errs]
                                                end;
                                                false -> case (Op =:= 17) of
                                                    true -> case ((not al_null(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins)))) of
                                                        true -> Errs;
                                                        false -> [("invalid rip store operand at #" ++ al_str(Idx)) | Errs]
                                                    end;
                                                    false -> case ((Op =:= 18) orelse (Op =:= 19) orelse (Op =:= 57) orelse (Op =:= 58) orelse (Op =:= 59) orelse (Op =:= 60) orelse (Op =:= 61) orelse (Op =:= 62) orelse (Op =:= 63) orelse (Op =:= 64) orelse (Op =:= 65) orelse (Op =:= 66) orelse (Op =:= 67) orelse (Op =:= 138)) of
                                                        true -> case al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) of
                                                            true -> Errs;
                                                            false -> [("invalid unary/shift reg operand at #" ++ al_str(Idx)) | Errs]
                                                        end;
                                                        false -> case (Op =:= 20) of
                                                            true -> case (is_number(al_nth(1, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(1, Ins)))) of
                                                                true -> Errs;
                                                                false -> [("invalid push-i operand at #" ++ al_str(Idx)) | Errs]
                                                            end;
                                                            false -> case (Op =:= 70) of
                                                                true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso is_number(al_nth(2, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(2, Ins)))) of
                                                                    true -> Errs;
                                                                    false -> [("invalid mov-rgs operand at #" ++ al_str(Idx)) | Errs]
                                                                end;
                                                                false -> case (Op =:= 71) of
                                                                    true -> case (is_number(al_nth(1, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins)))) of
                                                                        true -> Errs;
                                                                        false -> [("invalid mov-gsr operand at #" ++ al_str(Idx)) | Errs]
                                                                    end;
                                                                    false -> case (Op =:= 77) of
                                                                        true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso is_number(al_nth(3, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(3, Ins)))) of
                                                                            true -> Errs;
                                                                            false -> [("invalid imul-rri operand at #" ++ al_str(Idx)) | Errs]
                                                                        end;
                                                                        false -> case ((Op =:= 1) orelse (Op =:= 22) orelse (Op =:= 23) orelse (Op =:= 24) orelse (Op =:= 25) orelse (Op =:= 26) orelse (Op =:= 27) orelse (Op =:= 28) orelse (Op =:= 29) orelse (Op =:= 30) orelse (Op =:= 37) orelse (Op =:= 56) orelse (Op =:= 69) orelse (Op =:= 78) orelse (Op =:= 79) orelse (Op =:= 80) orelse (Op =:= 82) orelse (Op =:= 83) orelse (Op =:= 84) orelse (Op =:= 85) orelse (Op =:= 86) orelse (Op =:= 87) orelse (Op =:= 88) orelse (Op =:= 89) orelse (Op =:= 90) orelse (Op =:= 91) orelse (Op =:= 92) orelse (Op =:= 93) orelse (Op =:= 94) orelse (Op =:= 99) orelse (Op =:= 100) orelse (Op =:= 101) orelse (Op =:= 102) orelse (Op =:= 116) orelse (Op =:= 117) orelse (Op =:= 118) orelse (Op =:= 119) orelse (Op =:= 132) orelse (Op =:= 133) orelse (Op =:= 139) orelse (Op =:= 163) orelse (Op =:= 152) orelse (Op =:= 153) orelse (Op =:= 154) orelse (Op =:= 156) orelse (Op =:= 158) orelse (Op =:= 159) orelse (Op =:= 160)) of
                                                                            true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins)))) of
                                                                                true -> Errs;
                                                                                false -> [("invalid reg operand at #" ++ al_str(Idx)) | Errs]
                                                                            end;
                                                                            false -> case ((Op =:= 155) orelse (Op =:= 157)) of
                                                                                true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso is_number(al_nth(3, Ins)) andalso (al_nth(3, Ins) >= 0) andalso (al_nth(3, Ins) =< 255)) of
                                                                                    true -> Errs;
                                                                                    false -> [("invalid xxi imm8 operand at #" ++ al_str(Idx)) | Errs]
                                                                                end;
                                                                                false -> case ((Op =:= 2) orelse (Op =:= 14) orelse (Op =:= 38) orelse (Op =:= 81) orelse (Op =:= 95) orelse (Op =:= 97) orelse (Op =:= 114) orelse (Op =:= 135) orelse (Op =:= 143) orelse (Op =:= 106) orelse (Op =:= 111) orelse (Op =:= 121) orelse (Op =:= 126) orelse (Op =:= 127) orelse (Op =:= 134)) of
                                                                                    true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso is_number(al_nth(3, Ins))) of
                                                                                        true -> Errs;
                                                                                        false -> [("invalid mem load operand at #" ++ al_str(Idx)) | Errs]
                                                                                    end;
                                                                                    false -> case ((Op =:= 3) orelse (Op =:= 39) orelse (Op =:= 72) orelse (Op =:= 73) orelse (Op =:= 74) orelse (Op =:= 96) orelse (Op =:= 98) orelse (Op =:= 115) orelse (Op =:= 136) orelse (Op =:= 144) orelse (Op =:= 107) orelse (Op =:= 122) orelse (Op =:= 128) orelse (Op =:= 151)) of
                                                                                        true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso is_number(al_nth(2, Ins)) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(3, Ins)))) of
                                                                                            true -> Errs;
                                                                                            false -> [("invalid mem store operand at #" ++ al_str(Idx)) | Errs]
                                                                                        end;
                                                                                        false -> case (Op =:= 140) of
                                                                                            true -> case (al_truthy(xa_be_x64_chk_cc_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins)))) of
                                                                                                true -> Errs;
                                                                                                false -> [("invalid setcc operand at #" ++ al_str(Idx)) | Errs]
                                                                                            end;
                                                                                            false -> case (Op =:= 141) of
                                                                                                true -> case al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) of
                                                                                                    true -> Errs;
                                                                                                    false -> [("invalid movzx-rb operand at #" ++ al_str(Idx)) | Errs]
                                                                                                end;
                                                                                                false -> case (Op =:= 142) of
                                                                                                    true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso is_number(al_nth(2, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(2, Ins))) andalso is_number(al_nth(3, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(3, Ins)))) of
                                                                                                        true -> Errs;
                                                                                                        false -> [("invalid mov-mi64 operand at #" ++ al_str(Idx)) | Errs]
                                                                                                    end;
                                                                                                    false -> case (Op =:= 145) of
                                                                                                        true -> Wty = al_nth(1, Ins),
                                                                                                        case (is_number(Wty) andalso ((Wty =:= 8) orelse (Wty =:= 16) orelse (Wty =:= 32)) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(3, Ins)))) of
                                                                                                            true -> Errs;
                                                                                                            false -> [("invalid movsx-rr operand at #" ++ al_str(Idx)) | Errs]
                                                                                                        end;
                                                                                                        false -> case (Op =:= 148) of
                                                                                                            true -> Sc = al_nth(4, Ins),
                                                                                                            Dp = al_nth(5, Ins),
                                                                                                            case (not (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(3, Ins))))) of
                                                                                                                true -> [("invalid lea-sib reg at #" ++ al_str(Idx)) | Errs];
                                                                                                                false -> case (al_nth(3, Ins) =:= 4) of
                                                                                                                    true -> [("illegal rsp lea-sib index at #" ++ al_str(Idx)) | Errs];
                                                                                                                    false -> case (not (is_number(Sc) andalso (Sc >= 0) andalso (Sc =< 3) andalso is_number(Dp) andalso al_truthy(xa_be_x64_i32_fits(Dp)))) of
                                                                                                                        true -> [("invalid lea-sib scale/disp at #" ++ al_str(Idx)) | Errs];
                                                                                                                        false -> Errs
                                                                                                                    end
                                                                                                                end
                                                                                                            end;
                                                                                                            false -> case (Op =:= 150) of
                                                                                                                true -> case (is_number(al_nth(1, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(1, Ins))) andalso is_number(al_nth(2, Ins)) andalso al_truthy(xa_be_x64_i32_fits(al_nth(2, Ins)))) of
                                                                                                                    true -> Errs;
                                                                                                                    false -> [("invalid mov-gsi64 operand at #" ++ al_str(Idx)) | Errs]
                                                                                                                end;
                                                                                                                false -> case ((Op =:= 40) orelse (Op =:= 41) orelse (Op =:= 42) orelse (Op =:= 43) orelse (Op =:= 44) orelse (Op =:= 45) orelse (Op =:= 120)) of
                                                                                                                    true -> IdxR = case ((Op =:= 41) orelse (Op =:= 43) orelse (Op =:= 45)) of
                                                                                                                        true -> al_nth(2, Ins);
                                                                                                                        false -> al_nth(3, Ins)
                                                                                                                    end,
                                                                                                                    T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                                                                                                                    case (not (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(3, Ins))))) of
                                                                                                                        true -> [("invalid SIB reg at #" ++ al_str(Idx)) | Errs];
                                                                                                                        false -> case (IdxR =:= 4) of
                                                                                                                            true -> [("illegal rsp SIB index at #" ++ al_str(Idx)) | Errs];
                                                                                                                            false -> case ((is_list(T4) andalso T4 =/= []) andalso (not (is_number(al_car(T4)) andalso al_truthy(xa_be_x64_i32_fits(al_car(T4)))))) of
                                                                                                                                true -> [("invalid SIB disp at #" ++ al_str(Idx)) | Errs];
                                                                                                                                false -> Errs
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end;
                                                                                                                    false -> case ((Op =:= 108) orelse (Op =:= 109) orelse (Op =:= 110) orelse (Op =:= 113) orelse (Op =:= 123) orelse (Op =:= 124) orelse (Op =:= 125) orelse (Op =:= 129) orelse (Op =:= 130) orelse (Op =:= 131) orelse (Op =:= 161) orelse (Op =:= 162)) of
                                                                                                                        true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(3, Ins)))) of
                                                                                                                            true -> Errs;
                                                                                                                            false -> [("invalid 3-reg AVX operand at #" ++ al_str(Idx)) | Errs]
                                                                                                                        end;
                                                                                                                        false -> case (Op =:= 112) of
                                                                                                                            true -> case (al_truthy(xa_be_x64_chk_reg_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso is_number(al_nth(3, Ins))) of
                                                                                                                                true -> Errs;
                                                                                                                                false -> [("invalid vextractf128 operand at #" ++ al_str(Idx)) | Errs]
                                                                                                                            end;
                                                                                                                            false -> case (Op =:= 76) of
                                                                                                                                true -> case (al_truthy(xa_be_x64_chk_cc_p(al_nth(1, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(2, Ins))) andalso al_truthy(xa_be_x64_chk_reg_p(al_nth(3, Ins)))) of
                                                                                                                                    true -> Errs;
                                                                                                                                    false -> [("invalid cmovcc at #" ++ al_str(Idx)) | Errs]
                                                                                                                                end;
                                                                                                                                false -> Errs
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Detect whether an IR instruction dereferences a negative `[rbp - k]` offset (illegal in frameless leaves).
xa_be_x64_chk_neg_rbp_p(Ins) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> nil;
        false ->
            Op = al_car(Ins),
            case ((Op =:= 2) orelse (Op =:= 14) orelse (Op =:= 38) orelse (Op =:= 81) orelse (Op =:= 95) orelse (Op =:= 97) orelse (Op =:= 114) orelse (Op =:= 135) orelse (Op =:= 143) orelse (Op =:= 106) orelse (Op =:= 111) orelse (Op =:= 121) orelse (Op =:= 126) orelse (Op =:= 127) orelse (Op =:= 134)) of
                true -> ((al_nth(2, Ins) =:= 5) andalso is_number(al_nth(3, Ins)) andalso (al_nth(3, Ins) < 0));
                false -> case ((Op =:= 3) orelse (Op =:= 39) orelse (Op =:= 72) orelse (Op =:= 73) orelse (Op =:= 74) orelse (Op =:= 96) orelse (Op =:= 98) orelse (Op =:= 115) orelse (Op =:= 136) orelse (Op =:= 142) orelse (Op =:= 144) orelse (Op =:= 107) orelse (Op =:= 122) orelse (Op =:= 128)) of
                    true -> ((al_nth(1, Ins) =:= 5) andalso is_number(al_nth(2, Ins)) andalso (al_nth(2, Ins) < 0));
                    false -> case (Op =:= 148) of
                        true -> ((al_nth(2, Ins) =:= 5) andalso is_number(al_nth(5, Ins)) andalso (al_nth(5, Ins) < 0));
                        false -> case ((Op =:= 40) orelse (Op =:= 42) orelse (Op =:= 44) orelse (Op =:= 120)) of
                            true -> T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                            ((al_nth(2, Ins) =:= 5) andalso (is_list(T4) andalso T4 =/= []) andalso is_number(al_car(T4)) andalso (al_car(T4) < 0));
                            false -> case ((Op =:= 41) orelse (Op =:= 43) orelse (Op =:= 45)) of
                                true -> T4_1 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                                ((al_nth(1, Ins) =:= 5) andalso (is_list(T4_1) andalso T4_1 =/= []) andalso is_number(al_car(T4_1)) andalso (al_car(T4_1) < 0));
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Scan an emitted IR list for any negative `[rbp - k]` access to trigger 2-pass frameless fallback.
xa_be_x64_ir_uses_neg_rbp_p(Ir) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_chk_neg_rbp_p(al_car(Ir))) of
            true -> true;
            false -> xa_be_x64_ir_uses_neg_rbp_p(al_cdr(Ir))
        end
    end.

%% Single-pass IR scanner verifying per-instruction syntax, stack guard presence, frame prologue,
%% push-i GC header, negative rbp usage, and local label definitions/references.
xa_be_x64_chk_scan_loop(Xs, Idx, HasGuard, HasPushRbp, HasMovRbp, PushIVal, UsesNegRbp, DefinedLbls, RefLbls, Errs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [HasGuard, HasPushRbp, HasMovRbp, PushIVal, DefinedLbls, RefLbls, Errs, UsesNegRbp];
        false ->
            Ins = al_car(Xs),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> -1
            end,
            E1 = xa_be_x64_chk_one_inst(Ins, Idx, Errs),
            Hg1 = case HasGuard of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (al_pairp(al_cdr(Xs)) andalso al_pairp(al_cdr(al_cdr(Xs))) andalso (Ins =:= [70, 11, 504]) andalso (al_car(al_cdr(Xs)) =:= [22, 4, 11]) andalso (al_car(al_cdr(al_cdr(Xs))) =:= [5, "be", "rt_sb_stack_err"])) end,
            Hpr = case HasPushRbp of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (Ins =:= [18, 5]) end,
            Hmr = case HasMovRbp of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> (Ins =:= [1, 5, 4]) end,
            Unr = case UsesNegRbp of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> xa_be_x64_chk_neg_rbp_p(Ins) end,
            Piv = case ((PushIVal =:= nil orelse PushIVal =:= []) andalso (Op =:= 20) andalso al_pairp(al_cdr(Ins))) of
                true -> al_nth(1, Ins);
                false -> PushIVal
            end,
            Dl1 = case (Op =:= 0) of
                true -> al_put(DefinedLbls, al_nth(1, Ins), true);
                false -> DefinedLbls
            end,
            Rl1 = case ((Op =:= 7) orelse (Op =:= 8)) of
                true -> [al_nth(1, Ins) | RefLbls];
                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                    true -> [al_nth(2, Ins) | RefLbls];
                    false -> RefLbls
                end
            end,
            xa_be_x64_chk_scan_loop(al_cdr(Xs), al_wrap((Idx + 1)), Hg1, Hpr, Hmr, Piv, Unr, Dl1, Rl1, E1)
    end.

%% Verify that every numeric local branch target referenced in the IR has a matching label definition.
xa_be_x64_chk_local_refs(Refs, DefinedLbls, Errs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Errs;
        false ->
            Lbl = al_car(Refs),
            case (is_number(Lbl) andalso (not maps:is_key(Lbl, DefinedLbls))) of
                true -> xa_be_x64_chk_local_refs(al_cdr(Refs), DefinedLbls, [("undefined local numeric label: " ++ al_str(Lbl)) | Errs]);
                false -> xa_be_x64_chk_local_refs(al_cdr(Refs), DefinedLbls, Errs)
            end
    end.

%% Run post-emission structural verification on a compiled x86-64 IR function (entry label,
%% stack guard, frameless safety, counted frame header >= n-gc-slots, and resolved local labels).
xa_be_x64_check_ir_opts(X86IrList, CountedP, NGcSlots, NoguardP) ->
    case ((X86IrList =:= nil orelse X86IrList =:= []) orelse (not al_pairp(al_car(X86IrList))) orelse (not (al_car(al_car(X86IrList)) =:= 0))) of
        true -> [nil | ["x86-ir-list must start with (0 fn-lbl)"]];
        false ->
            Sr = xa_be_x64_chk_scan_loop(X86IrList, 0, nil, nil, nil, nil, nil, #{}, nil, nil),
            HasGuard = al_nth(0, Sr),
            HasPush = al_nth(1, Sr),
            HasMov = al_nth(2, Sr),
            PushIVal = al_nth(3, Sr),
            DefLbls = al_nth(4, Sr),
            RefLbls = al_nth(5, Sr),
            E0 = al_nth(6, Sr),
            UsesNegRbp = al_nth(7, Sr),
            E1 = case (al_truthy(NoguardP) orelse al_truthy(HasGuard)) of
                true -> E0;
                false -> ["missing entry stack guard (gs:[504])" | E0]
            end,
            E1b = case (al_truthy(UsesNegRbp) andalso (not (al_truthy(HasPush) andalso al_truthy(HasMov)))) of
                true -> ["frameless function accesses negative [rbp-k] frame offset" | E1];
                false -> E1
            end,
            E2 = case al_truthy(CountedP) of
                true ->
                    case (not (al_truthy(HasPush) andalso al_truthy(HasMov))) of
                        true -> ["counted frame missing push rbp; mov rbp, rsp" | E1b];
                        false -> case ((PushIVal =:= nil orelse PushIVal =:= []) orelse (PushIVal < NGcSlots)) of
                            true -> ["counted frame push-i header smaller than n-gc-slots" | E1b];
                            false -> E1b
                        end
                    end;
                false -> E1b
            end,
            E3 = xa_be_x64_chk_local_refs(RefLbls, DefLbls, E2),
            FinalErrs = lists:reverse(E3),
            [(FinalErrs =:= nil orelse FinalErrs =:= []) | FinalErrs]
    end.

%% Value of the first push-i of a function's IR (its counted-frame header), or nil. At -O2 a header below n-gc-slots
%% is the xa-gcd-run prologue (running or floor count); the checker then only requires it to cover the saved roots.
xa_be_x64_ir_first_pushi(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 20) of
            true -> al_nth(1, al_car(Xs));
            false -> xa_be_x64_ir_first_pushi(al_cdr(Xs))
        end
    end.

%% Run post-emission x86-64 IR verification with stack guard enforcement enabled.
xa_be_x64_check_ir(X86IrList, CountedP, NGcSlots) ->
    xa_be_x64_check_ir_opts(X86IrList, CountedP, NGcSlots, nil).

%% Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
xa_be_x64_peep_al_get(K, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Al)) =:= K) of
            true -> al_cdr(al_car(Al));
            false -> xa_be_x64_peep_al_get(K, al_cdr(Al))
        end
    end.

xa_be_x64_peep_al_del_copy(R, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            case ((al_car(P) =:= R) orelse (al_cdr(P) =:= R)) of
                true -> xa_be_x64_peep_al_del_copy(R, al_cdr(Al), Acc);
                false -> xa_be_x64_peep_al_del_copy(R, al_cdr(Al), [P | Acc])
            end
    end.

xa_be_x64_peep_al_del_and(R, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            case ((al_car(P) =:= R) orelse (al_car(al_cdr(P)) =:= R)) of
                true -> xa_be_x64_peep_al_del_and(R, al_cdr(Al), Acc);
                false -> xa_be_x64_peep_al_del_and(R, al_cdr(Al), [P | Acc])
            end
    end.

xa_be_x64_peep_al_del_slot_reg(R, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            case (al_cdr(P) =:= R) of
                true -> xa_be_x64_peep_al_del_slot_reg(R, al_cdr(Al), Acc);
                false -> xa_be_x64_peep_al_del_slot_reg(R, al_cdr(Al), [P | Acc])
            end
    end.

xa_be_x64_peep_al_del_slot_off(Off, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            case (al_car(P) =:= Off) of
                true -> xa_be_x64_peep_al_del_slot_off(Off, al_cdr(Al), Acc);
                false -> xa_be_x64_peep_al_del_slot_off(Off, al_cdr(Al), [P | Acc])
            end
    end.

xa_be_x64_peep_local_lbl_p(Lbl) ->
    (is_number(Lbl) orelse (is_list(Lbl) andalso (al_len(Lbl) >= 2) andalso (al_at(Lbl, 0) =:= 46) andalso (al_at(Lbl, 1) =:= 76))).

%% Collect referenced labels and independently prove which label entries discard incoming flags.
xa_be_x64_peep_label_info(Xs, RefM, FlagM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [RefM | FlagM];
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> xa_be_x64_peep_label_info(al_cdr(Xs), RefM, case al_truthy(xa_be_x64_peep_flags_dead_next_p(al_cdr(Xs), nil, 8)) of
    true -> al_put(FlagM, al_nth(1, Ins), true);
    false -> FlagM
end);
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 15; AlCase_1 =:= 16 -> L = al_nth(2, Ins),
                xa_be_x64_peep_label_info(al_cdr(Xs), case maps:is_key(L, RefM) of
    true -> RefM;
    false -> al_put(RefM, L, true)
end, FlagM);
                AlCase_2 when AlCase_2 =:= 7; AlCase_2 =:= 8; AlCase_2 =:= 17; AlCase_2 =:= 47 -> L_1 = al_nth(1, Ins),
                xa_be_x64_peep_label_info(al_cdr(Xs), case maps:is_key(L_1, RefM) of
    true -> RefM;
    false -> al_put(RefM, L_1, true)
end, FlagM);
                _ -> xa_be_x64_peep_label_info(al_cdr(Xs), RefM, FlagM)
            end
    end.

%% Recognize complete arithmetic flag overwrites and AIR ABI calls/returns, which pass no flags.
xa_be_x64_peep_flag_sink_p(Op) ->
    ((Op =:= 9) orelse (Op =:= 10) orelse (Op =:= 11) orelse (Op =:= 12) orelse (Op =:= 13) orelse (Op =:= 21) orelse (Op =:= 22) orelse (Op =:= 23) orelse (Op =:= 24) orelse (Op =:= 25) orelse (Op =:= 26) orelse (Op =:= 27) orelse (Op =:= 28) orelse (Op =:= 31) orelse (Op =:= 32) orelse (Op =:= 33) orelse (Op =:= 69) orelse (Op =:= 91) orelse (Op =:= 163)).

%% Allow straight-line copies and address calculations between a zero and its flag overwrite.
xa_be_x64_peep_flag_transp_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 3; AlCase_1 =:= 4; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 17; AlCase_1 =:= 18; AlCase_1 =:= 19; AlCase_1 =:= 20; AlCase_1 =:= 38; AlCase_1 =:= 39; AlCase_1 =:= 40; AlCase_1 =:= 41; AlCase_1 =:= 42; AlCase_1 =:= 43; AlCase_1 =:= 44; AlCase_1 =:= 45; AlCase_1 =:= 51; AlCase_1 =:= 56; AlCase_1 =:= 70; AlCase_1 =:= 71; AlCase_1 =:= 79; AlCase_1 =:= 80; AlCase_1 =:= 81; AlCase_1 =:= 92; AlCase_1 =:= 93; AlCase_1 =:= 94; AlCase_1 =:= 95; AlCase_1 =:= 96; AlCase_1 =:= 97; AlCase_1 =:= 98; AlCase_1 =:= 114; AlCase_1 =:= 115; AlCase_1 =:= 120; AlCase_1 =:= 135; AlCase_1 =:= 136; AlCase_1 =:= 141; AlCase_1 =:= 142; AlCase_1 =:= 143; AlCase_1 =:= 144; AlCase_1 =:= 145; AlCase_1 =:= 148; AlCase_1 =:= 150; AlCase_1 =:= 151; AlCase_1 =:= 152 -> true;
        _ -> nil
    end.

%% Look through a bounded run of transparent instructions or to a separately proven jump target.
xa_be_x64_peep_flags_dead_next_p(Rest, FlagM, Fuel) ->
    case ((Rest =:= nil orelse Rest =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Rest),
            Op = al_car(Ins),
            case al_truthy(xa_be_x64_peep_flag_sink_p(Op)) of
                true -> (not al_truthy(xa_peep_nop_p(Ins)));
                false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                    true -> ((not (FlagM =:= nil orelse FlagM =:= [])) andalso maps:is_key(al_nth(1, Ins), FlagM));
                    false -> case al_truthy(xa_be_x64_peep_flag_transp_p(Op)) of
                        true -> xa_be_x64_peep_flags_dead_next_p(al_cdr(Rest), FlagM, al_wrap((Fuel - 1)));
                        false -> nil
                    end
                end
            end
    end.

%% Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
xa_be_x64_peep_leading_lbl_p(Xs, TargetLbl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> case (al_nth(1, Ins) =:= TargetLbl) of
                    true -> true;
                    false -> xa_be_x64_peep_leading_lbl_p(al_cdr(Xs), TargetLbl)
                end;
                false -> case (Op =:= 51) of
                    true -> xa_be_x64_peep_leading_lbl_p(al_cdr(Xs), TargetLbl);
                    false -> nil
                end
            end
    end.

%% Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
xa_be_x64_peep_overwrites_gpr_p(Ins1, D) ->
    Op1 = al_car(Ins1),
    case (Op1 =:= 1) of
        true -> ((al_nth(1, Ins1) =:= D) andalso (not (al_nth(2, Ins1) =:= D)));
        false -> case (Op1 =:= 4) of
            true -> (al_nth(1, Ins1) =:= D);
            false -> case (Op1 =:= 2) of
                true -> ((al_nth(1, Ins1) =:= D) andalso (not (al_nth(2, Ins1) =:= D)));
                false -> case (Op1 =:= 14) of
                    true -> ((al_nth(1, Ins1) =:= D) andalso (not (al_nth(2, Ins1) =:= D)));
                    false -> case ((Op1 =:= 27) orelse (Op1 =:= 163)) of
                        true -> ((al_nth(1, Ins1) =:= D) andalso (al_nth(2, Ins1) =:= D));
                        false -> nil
                    end
                end
            end
        end
    end.

%% Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
xa_be_x64_peep_trim_acc_lbl(Acc, Lbl) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> Acc;
        false ->
            P0 = al_car(Acc),
            Op0 = al_car(P0),
            case ((Op0 =:= 7) andalso (al_nth(1, P0) =:= Lbl)) of
                true -> xa_be_x64_peep_trim_acc_lbl(al_cdr(Acc), Lbl);
                false -> case ((Op0 =:= 5) andalso (al_nth(2, P0) =:= Lbl)) of
                    true -> xa_be_x64_peep_trim_acc_lbl(al_cdr(Acc), Lbl);
                    false -> case ((Op0 =:= 7) andalso al_pairp(al_cdr(Acc)) andalso (al_car(al_car(al_cdr(Acc))) =:= 5) andalso (al_nth(2, al_car(al_cdr(Acc))) =:= Lbl)) of
                        true -> [[5, xa_be_x64_invert_cc(al_nth(1, al_car(al_cdr(Acc)))), al_nth(1, P0)] | al_cdr(al_cdr(Acc))];
                        false -> Acc
                    end
                end
            end
    end.

xa_be_x64_peep_single_gpr_def_p(Op) ->
    ((Op =:= 1) orelse (Op =:= 2) orelse (Op =:= 4) orelse (Op =:= 11) orelse (Op =:= 12) orelse (Op =:= 14) orelse (Op =:= 15) orelse (Op =:= 16) orelse (Op =:= 23) orelse (Op =:= 24) orelse (Op =:= 25) orelse (Op =:= 26) orelse (Op =:= 27) orelse (Op =:= 29) orelse (Op =:= 30) orelse (Op =:= 31) orelse (Op =:= 32) orelse (Op =:= 33) orelse (Op =:= 34) orelse (Op =:= 35) orelse (Op =:= 36) orelse (Op =:= 37) orelse (Op =:= 38) orelse (Op =:= 40) orelse (Op =:= 42) orelse (Op =:= 44) orelse (Op =:= 56) orelse (Op =:= 57) orelse (Op =:= 58) orelse (Op =:= 61) orelse (Op =:= 62) orelse (Op =:= 67) orelse (Op =:= 69) orelse (Op =:= 70) orelse (Op =:= 77) orelse (Op =:= 78) orelse (Op =:= 80) orelse (Op =:= 84) orelse (Op =:= 93) orelse (Op =:= 120) orelse (Op =:= 132) orelse (Op =:= 135) orelse (Op =:= 137) orelse (Op =:= 138) orelse (Op =:= 139) orelse (Op =:= 141) orelse (Op =:= 143) orelse (Op =:= 148)).

xa_be_x64_peep_logic_op_p(Op) ->
    ((Op =:= 25) orelse (Op =:= 26) orelse (Op =:= 27) orelse (Op =:= 31) orelse (Op =:= 32) orelse (Op =:= 33)).

xa_be_x64_peep_addsub_op_p(Op) ->
    ((Op =:= 11) orelse (Op =:= 12) orelse (Op =:= 23) orelse (Op =:= 24)).

xa_be_x64_peep_fold_lea_load(Ins, Ins1) ->
    R = al_nth(1, Ins),
    Base = al_nth(2, Ins),
    Disp = al_nth(3, Ins),
    Op1 = al_car(Ins1),
    case (((Op1 =:= 40) orelse (Op1 =:= 42) orelse (Op1 =:= 44) orelse (Op1 =:= 120)) andalso (al_nth(1, Ins1) =:= R) andalso (al_nth(2, Ins1) =:= R) andalso (not (al_nth(3, Ins1) =:= R)) andalso al_truthy(xa_be_x64_sib_regs_ok_p(Base, al_nth(3, Ins1)))) of
        true -> T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins1)))),
        Disp2 = case (is_list(T4) andalso T4 =/= []) of
            true -> al_car(T4);
            false -> 0
        end,
        Sum = (Disp + Disp2),
        case (al_truthy(xa_be_x64_i32_fits(Sum)) andalso (not ((Base =:= 5) andalso (Sum < 0)))) of
            true ->
                case (Sum =:= 0) of
                    true -> [Op1, R, Base, al_nth(3, Ins1)];
                    false -> [Op1, R, Base, al_nth(3, Ins1), Sum]
                end;
            false -> nil
        end;
        false -> case (((Op1 =:= 2) orelse (Op1 =:= 38) orelse (Op1 =:= 135) orelse (Op1 =:= 143)) andalso (al_nth(1, Ins1) =:= R) andalso (al_nth(2, Ins1) =:= R)) of
            true -> Sum_1 = (Disp + al_nth(3, Ins1)),
            case (al_truthy(xa_be_x64_i32_fits(Sum_1)) andalso (not ((Base =:= 5) andalso (Sum_1 < 0)))) of
                true -> [Op1, R, Base, Sum_1];
                false -> nil
            end;
            false -> nil
        end
    end.

%% Retarget an address calculation copied back to its base when the next instruction kills the temporary.
xa_be_x64_peep_fold_lea_copy(Ins, Rest) ->
    Mv = al_car(Rest),
    Tmp = al_nth(1, Ins),
    Base = al_nth(2, Ins),
    case ((al_car(Mv) =:= 1) andalso (al_nth(1, Mv) =:= Base) andalso (al_nth(2, Mv) =:= Tmp) andalso (not (Base =:= Tmp)) andalso (not ((Base =:= 4) orelse (Base =:= 5) orelse (Tmp =:= 4) orelse (Tmp =:= 5))) andalso al_pairp(al_cdr(Rest))) of
        true ->
            Kill = al_car(al_cdr(Rest)),
            KOp = al_car(Kill),
            case (((KOp =:= 1) orelse (KOp =:= 4) orelse (KOp =:= 14)) andalso (al_nth(1, Kill) =:= Tmp) andalso ((KOp =:= 4) orelse (not (al_nth(2, Kill) =:= Tmp)))) of
                true -> [14, Base, Base, al_nth(3, Ins)];
                false -> nil
            end;
        false -> nil
    end.

xa_be_x64_peep_run(Xs, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            case Op of
                0 -> Lbl = al_nth(1, Ins),
                Acc1 = xa_be_x64_peep_trim_acc_lbl(Acc, al_nth(1, Ins)),
                case ((not al_truthy(HasJtblP)) andalso al_truthy(xa_be_x64_peep_local_lbl_p(Lbl)) andalso (not maps:is_key(Lbl, al_car(RefM)))) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, [Ins | Acc1]);
                    false -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, nil, nil, nil, nil, [Ins | Acc1])
                end;
                51 -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, [Ins | Acc]);
                1 -> D = al_nth(1, Ins),
                S = al_nth(2, Ins),
                case (D =:= S) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, Acc);
                    false -> case ((not (D =:= 4)) andalso (not (D =:= 5)) andalso (is_list(R1) andalso R1 =/= []) andalso al_truthy(xa_be_x64_peep_overwrites_gpr_p(al_car(R1), D))) of
                        true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, Acc);
                        false -> case ((is_list(R1) andalso R1 =/= []) andalso (al_car(al_car(R1)) =:= 31) andalso (al_nth(1, al_car(R1)) =:= D)) of
                            true -> Ins1 = al_car(R1),
                            Imm = al_nth(2, Ins1),
                            R2 = al_cdr(R1),
                            CurAnd = case (AndM =:= nil orelse AndM =:= []) of
                                true -> nil;
                                false -> xa_be_x64_peep_al_get(D, AndM)
                            end,
                            NextCmpP = case (not (CurAnd =:= nil orelse CurAnd =:= [])) of true -> case (al_car(CurAnd) =:= S) of true -> case (al_cdr(CurAnd) =:= Imm) of true -> case (is_list(R2) andalso R2 =/= []) of true -> begin
                                Op2 = al_car(al_car(R2)),
                                (((Op2 =:= 10) andalso (al_nth(1, al_car(R2)) =:= D)) orelse ((Op2 =:= 22) andalso ((al_nth(1, al_car(R2)) =:= D) orelse (al_nth(2, al_car(R2)) =:= D))))
                            end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
                            case al_truthy(NextCmpP) of
                                true -> xa_be_x64_peep_run(R2, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                                false ->
                                    Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                                        true -> nil;
                                        false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
                                    end,
                                    Am1 = [[D | [S | Imm]] | case (AndM =:= nil orelse AndM =:= []) of
    true -> nil;
    false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
end],
                                    Sm1 = case (SlotM =:= nil orelse SlotM =:= []) of
                                        true -> nil;
                                        false -> xa_be_x64_peep_al_del_slot_reg(D, SlotM, nil)
                                    end,
                                    xa_be_x64_peep_run(R2, RefM, SafeSlotMin, HasJtblP, Cm1, Am1, Sm1, [logic | D], [Ins1 | [Ins | Acc]])
                            end;
                            false -> case ((not (CopyM =:= nil orelse CopyM =:= [])) andalso al_truthy(begin
    C1 = xa_be_x64_peep_al_get(D, CopyM),
    C2 = xa_be_x64_peep_al_get(S, CopyM),
    (((not (C1 =:= nil orelse C1 =:= [])) andalso (C1 =:= S)) orelse ((not (C2 =:= nil orelse C2 =:= [])) andalso (C2 =:= D)))
end)) of
                                true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                                false -> case ((not (D =:= 4)) andalso (not (S =:= 4)) andalso (not (D =:= 5)) andalso (not (S =:= 5)) andalso (is_list(R1) andalso R1 =/= []) andalso ((al_car(al_car(R1)) =:= 11) orelse (al_car(al_car(R1)) =:= 12)) andalso (al_nth(1, al_car(R1)) =:= D) andalso al_truthy(begin
    Disp = case (al_car(al_car(R1)) =:= 11) of
        true -> al_nth(2, al_car(R1));
        false -> al_wrap((0 - al_nth(2, al_car(R1))))
    end,
    case al_truthy(xa_be_x64_i32_fits(Disp)) of true -> xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8); false -> nil end
end)) of
                                    true -> Disp_1 = case (al_car(al_car(R1)) =:= 11) of
                                        true -> al_nth(2, al_car(R1));
                                        false -> al_wrap((0 - al_nth(2, al_car(R1))))
                                    end,
                                    case (Disp_1 =:= 0) of
                                        true -> xa_be_x64_peep_run([Ins | al_cdr(R1)], RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                                        false -> xa_be_x64_peep_run([[14, D, S, Disp_1] | al_cdr(R1)], RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc)
                                    end;
                                    false -> Cm1_1 = [[D | S] | case (CopyM =:= nil orelse CopyM =:= []) of
    true -> nil;
    false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
end],
                                    Am1_1 = case (AndM =:= nil orelse AndM =:= []) of
                                        true -> nil;
                                        false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
                                    end,
                                    Sm1_1 = case (SlotM =:= nil orelse SlotM =:= []) of
                                        true -> nil;
                                        false -> xa_be_x64_peep_al_del_slot_reg(D, SlotM, nil)
                                    end,
                                    xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_1, Am1_1, Sm1_1, nil, [Ins | Acc])
                                end
                            end
                        end
                    end
                end;
                2 -> R = al_nth(1, Ins),
                Base = al_nth(2, Ins),
                Off = al_nth(3, Ins),
                case ((Base =:= 5) andalso (Off < 0) andalso (Off >= SafeSlotMin)) of
                    true ->
                        Cached = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_get(Off, SlotM)
                        end,
                        case ((not (Cached =:= nil orelse Cached =:= [])) andalso (Cached =:= R)) of
                            true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                            false -> case (not (Cached =:= nil orelse Cached =:= [])) of
                                true -> xa_be_x64_peep_run([[1, R, Cached] | R1], RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, Acc);
                                false -> Cm1_2 = case (CopyM =:= nil orelse CopyM =:= []) of
                                    true -> nil;
                                    false -> xa_be_x64_peep_al_del_copy(R, CopyM, nil)
                                end,
                                Am1_2 = case (AndM =:= nil orelse AndM =:= []) of
                                    true -> nil;
                                    false -> xa_be_x64_peep_al_del_and(R, AndM, nil)
                                end,
                                Sm0 = case (SlotM =:= nil orelse SlotM =:= []) of
                                    true -> nil;
                                    false -> xa_be_x64_peep_al_del_slot_reg(R, xa_be_x64_peep_al_del_slot_off(Off, SlotM, nil), nil)
                                end,
                                Sm1_2 = case (R =:= 5) of
                                    true -> Sm0;
                                    false -> [[Off | R] | Sm0]
                                end,
                                xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_2, Am1_2, Sm1_2, nil, [Ins | Acc])
                            end
                        end;
                    false ->
                        Cm1_3 = case (CopyM =:= nil orelse CopyM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_copy(R, CopyM, nil)
                        end,
                        Am1_3 = case (AndM =:= nil orelse AndM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_and(R, AndM, nil)
                        end,
                        Sm1_3 = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_slot_reg(R, SlotM, nil)
                        end,
                        xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_3, Am1_3, Sm1_3, nil, [Ins | Acc])
                end;
                3 -> Base_1 = al_nth(1, Ins),
                Off_1 = al_nth(2, Ins),
                R_1 = al_nth(3, Ins),
                case (not (Base_1 =:= 5)) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, [Ins | Acc]);
                    false -> case ((Off_1 < 0) andalso (Off_1 >= SafeSlotMin)) of
                        true -> Cached_1 = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_get(Off_1, SlotM)
                        end,
                        case ((not (Cached_1 =:= nil orelse Cached_1 =:= [])) andalso (Cached_1 =:= R_1)) of
                            true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, Acc);
                            false ->
                                Sm0_1 = case (SlotM =:= nil orelse SlotM =:= []) of
                                    true -> nil;
                                    false -> xa_be_x64_peep_al_del_slot_off(Off_1, SlotM, nil)
                                end,
                                Sm1_4 = case (R_1 =:= 5) of
                                    true -> Sm0_1;
                                    false -> [[Off_1 | R_1] | Sm0_1]
                                end,
                                xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, Sm1_4, LastFlags, [Ins | Acc])
                        end;
                        false -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, nil, nil, [Ins | Acc])
                    end
                end;
                4 -> R_2 = al_nth(1, Ins),
                Cm1_4 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(R_2, CopyM, nil)
                end,
                Am1_4 = case (AndM =:= nil orelse AndM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_and(R_2, AndM, nil)
                end,
                Sm1_5 = case (SlotM =:= nil orelse SlotM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_slot_reg(R_2, SlotM, nil)
                end,
                case ((al_nth(2, Ins) =:= 0) andalso al_truthy(xa_be_x64_peep_flags_dead_next_p(R1, al_cdr(RefM), 8))) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_4, Am1_4, Sm1_5, [logic | R_2], [[163, R_2, R_2] | Acc]);
                    false -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_4, Am1_4, Sm1_5, nil, [Ins | Acc])
                end;
                5 -> case al_truthy(xa_be_x64_peep_leading_lbl_p(R1, al_nth(2, Ins))) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                    false -> case ((is_list(R1) andalso R1 =/= []) andalso (al_car(al_car(R1)) =:= 7) andalso al_truthy(xa_be_x64_peep_leading_lbl_p(al_cdr(R1), al_nth(2, Ins)))) of
                        true -> Tgt2 = al_nth(1, al_car(R1)),
                        Inv = [5, xa_be_x64_invert_cc(al_nth(1, Ins)), Tgt2],
                        xa_be_x64_peep_run(al_cdr(R1), RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, case al_truthy(xa_be_x64_peep_leading_lbl_p(al_cdr(R1), Tgt2)) of
    true -> Acc;
    false -> [Inv | Acc]
end);
                        false -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, [Ins | Acc])
                    end
                end;
                7 -> case al_truthy(xa_be_x64_peep_leading_lbl_p(R1, al_nth(1, Ins))) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                    false -> case ((is_list(Acc) andalso Acc =/= []) andalso (al_car(al_car(Acc)) =:= 5) andalso al_truthy(xa_be_x64_peep_leading_lbl_p(R1, al_nth(2, al_car(Acc))))) of
                        true -> Inv_1 = [5, xa_be_x64_invert_cc(al_nth(1, al_car(Acc))), al_nth(1, Ins)],
                        xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, nil, nil, nil, nil, [Inv_1 | al_cdr(Acc)]);
                        false -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, nil, nil, nil, nil, [Ins | Acc])
                    end
                end;
                AlCase_1 when AlCase_1 =:= 6; AlCase_1 =:= 10; AlCase_1 =:= 13; AlCase_1 =:= 22 -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, [Ins | Acc]);
                28 -> case ((not (LastFlags =:= nil orelse LastFlags =:= [])) andalso (al_nth(1, Ins) =:= al_nth(2, Ins)) andalso (al_cdr(LastFlags) =:= al_nth(1, Ins)) andalso (al_car(LastFlags) =:= logic)) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                    false -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, [Ins | Acc])
                end;
                14 -> Folded = case (is_list(R1) andalso R1 =/= []) of
                    true -> case xa_be_x64_peep_fold_lea_copy(Ins, R1) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xa_be_x64_peep_fold_lea_load(Ins, al_car(R1)) end;
                    false -> nil
                end,
                case (not (Folded =:= nil orelse Folded =:= [])) of
                    true -> R_3 = al_nth(1, Folded),
                    Cm1_5 = case (CopyM =:= nil orelse CopyM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_copy(R_3, CopyM, nil)
                    end,
                    Am1_5 = case (AndM =:= nil orelse AndM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_and(R_3, AndM, nil)
                    end,
                    Sm1_6 = case (SlotM =:= nil orelse SlotM =:= []) of
                        true -> nil;
                        false -> xa_be_x64_peep_al_del_slot_reg(R_3, SlotM, nil)
                    end,
                    xa_be_x64_peep_run(al_cdr(R1), RefM, SafeSlotMin, HasJtblP, Cm1_5, Am1_5, Sm1_6, nil, [Folded | Acc]);
                    false -> case ((is_list(R1) andalso R1 =/= []) andalso al_truthy(begin
    D_1 = al_nth(1, Ins),
    Base_2 = al_nth(2, Ins),
    Ins1_1 = al_car(R1),
    case (not (D_1 =:= 4)) of true -> case (not (D_1 =:= 5)) of true -> case (not (Base_2 =:= 4)) of true -> case (not (Base_2 =:= 5)) of true -> case ((al_car(Ins1_1) =:= 11) orelse (al_car(Ins1_1) =:= 12)) of true -> case (al_nth(1, Ins1_1) =:= D_1) of true -> begin
        Sum = (al_nth(3, Ins) + case (al_car(Ins1_1) =:= 11) of
    true -> al_nth(2, Ins1_1);
    false -> al_wrap((0 - al_nth(2, Ins1_1)))
end),
        case al_truthy(xa_be_x64_i32_fits(Sum)) of true -> xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8); false -> nil end
    end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end
end)) of
                        true -> D_2 = al_nth(1, Ins),
                        Base_3 = al_nth(2, Ins),
                        Ins1_2 = al_car(R1),
                        Sum_1 = (al_nth(3, Ins) + case (al_car(Ins1_2) =:= 11) of
    true -> al_nth(2, Ins1_2);
    false -> al_wrap((0 - al_nth(2, Ins1_2)))
end),
                        case ((Sum_1 =:= 0) andalso (D_2 =:= Base_3)) of
                            true -> xa_be_x64_peep_run(al_cdr(R1), RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                            false -> case (Sum_1 =:= 0) of
                                true -> xa_be_x64_peep_run([[1, D_2, Base_3] | al_cdr(R1)], RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                                false -> xa_be_x64_peep_run([[14, D_2, Base_3, Sum_1] | al_cdr(R1)], RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc)
                            end
                        end;
                        false -> D_3 = al_nth(1, Ins),
                        Cm1_6 = case (CopyM =:= nil orelse CopyM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_copy(D_3, CopyM, nil)
                        end,
                        Am1_6 = case (AndM =:= nil orelse AndM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_and(D_3, AndM, nil)
                        end,
                        Sm1_7 = case ((al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) < 0)) of
                            true -> nil;
                            false -> case (SlotM =:= nil orelse SlotM =:= []) of
                                true -> nil;
                                false -> xa_be_x64_peep_al_del_slot_reg(D_3, SlotM, nil)
                            end
                        end,
                        xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_6, Am1_6, Sm1_7, nil, [Ins | Acc])
                    end
                end;
                145 -> case ((al_nth(1, Ins) =:= 8) andalso (al_nth(2, Ins) =:= al_nth(3, Ins)) andalso (is_list(R1) andalso R1 =/= []) andalso (al_car(al_car(R1)) =:= 31) andalso (al_nth(1, al_car(R1)) =:= al_nth(2, Ins)) andalso (al_nth(2, al_car(R1)) =:= 255)) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                    false ->
                        D_4 = al_nth(2, Ins),
                        Cm1_7 = case (CopyM =:= nil orelse CopyM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_copy(D_4, CopyM, nil)
                        end,
                        Am1_7 = case (AndM =:= nil orelse AndM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_and(D_4, AndM, nil)
                        end,
                        Sm1_8 = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_slot_reg(D_4, SlotM, nil)
                        end,
                        xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_7, Am1_7, Sm1_8, nil, [Ins | Acc])
                end;
                AlCase_2 when AlCase_2 =:= 76; AlCase_2 =:= 140 -> D_5 = al_nth(2, Ins),
                Cm1_8 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(D_5, CopyM, nil)
                end,
                Am1_8 = case (AndM =:= nil orelse AndM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_and(D_5, AndM, nil)
                end,
                Sm1_9 = case (SlotM =:= nil orelse SlotM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_slot_reg(D_5, SlotM, nil)
                end,
                xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_8, Am1_8, Sm1_9, nil, [Ins | Acc]);
                AlCase_3 when AlCase_3 =:= 41; AlCase_3 =:= 43; AlCase_3 =:= 45; AlCase_3 =:= 71; AlCase_3 =:= 150; AlCase_3 =:= 79; AlCase_3 =:= 94; AlCase_3 =:= 95; AlCase_3 =:= 97; AlCase_3 =:= 114 -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, [Ins | Acc]);
                AlCase_4 when AlCase_4 =:= 39; AlCase_4 =:= 136; AlCase_4 =:= 142; AlCase_4 =:= 144; AlCase_4 =:= 96; AlCase_4 =:= 98; AlCase_4 =:= 115 -> case (not (al_nth(1, Ins) =:= 5)) of
                    true -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, [Ins | Acc]);
                    false -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, nil, nil, [Ins | Acc])
                end;
                AlCase_5 when AlCase_5 =:= 25; AlCase_5 =:= 26; AlCase_5 =:= 27; AlCase_5 =:= 31; AlCase_5 =:= 32; AlCase_5 =:= 33 -> D_6 = al_nth(1, Ins),
                Cm1_9 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(D_6, CopyM, nil)
                end,
                Am1_9 = case (AndM =:= nil orelse AndM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_and(D_6, AndM, nil)
                end,
                Sm1_10 = case (SlotM =:= nil orelse SlotM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_slot_reg(D_6, SlotM, nil)
                end,
                xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_9, Am1_9, Sm1_10, case al_truthy(xa_peep_nop_p(Ins)) of
    true -> nil;
    false -> [logic | D_6]
end, [case ((Op =:= 27) andalso (D_6 =:= al_nth(2, Ins))) of
    true -> [163, D_6, D_6];
    false -> Ins
end | Acc]);
                AlCase_6 when AlCase_6 =:= 11; AlCase_6 =:= 12 -> D_7 = al_nth(1, Ins),
                case ((not (D_7 =:= 4)) andalso (not (D_7 =:= 5)) andalso (is_list(R1) andalso R1 =/= []) andalso ((al_car(al_car(R1)) =:= 11) orelse (al_car(al_car(R1)) =:= 12)) andalso (al_nth(1, al_car(R1)) =:= D_7) andalso al_truthy(begin
    Op1 = al_car(al_car(R1)),
    D1 = case (Op =:= 11) of
        true -> al_nth(2, Ins);
        false -> al_wrap((0 - al_nth(2, Ins)))
    end,
    D2 = case (Op1 =:= 11) of
        true -> al_nth(2, al_car(R1));
        false -> al_wrap((0 - al_nth(2, al_car(R1))))
    end,
    Delta = al_wrap((D1 + D2)),
    case (Delta >= -2147483647) of true -> case (Delta =< 2147483647) of true -> xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8); false -> nil end; false -> nil end
end)) of
                    true ->
                        Op1_1 = al_car(al_car(R1)),
                        D1_1 = case (Op =:= 11) of
                            true -> al_nth(2, Ins);
                            false -> al_wrap((0 - al_nth(2, Ins)))
                        end,
                        D2_1 = case (Op1_1 =:= 11) of
                            true -> al_nth(2, al_car(R1));
                            false -> al_wrap((0 - al_nth(2, al_car(R1))))
                        end,
                        Delta_1 = al_wrap((D1_1 + D2_1)),
                        case (Delta_1 =:= 0) of
                            true -> xa_be_x64_peep_run(al_cdr(R1), RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc);
                            false ->
                                Folded_1 = case (Delta_1 > 0) of
                                    true -> [11, D_7, Delta_1];
                                    false -> [12, D_7, al_wrap((0 - Delta_1))]
                                end,
                                xa_be_x64_peep_run([Folded_1 | al_cdr(R1)], RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, nil, Acc)
                        end;
                    false ->
                        Cm1_10 = case (CopyM =:= nil orelse CopyM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_copy(D_7, CopyM, nil)
                        end,
                        Am1_10 = case (AndM =:= nil orelse AndM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_and(D_7, AndM, nil)
                        end,
                        Sm1_11 = case (SlotM =:= nil orelse SlotM =:= []) of
                            true -> nil;
                            false -> xa_be_x64_peep_al_del_slot_reg(D_7, SlotM, nil)
                        end,
                        xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_10, Am1_10, Sm1_11, nil, [Ins | Acc])
                end;
                AlCase_7 when AlCase_7 =:= 15; AlCase_7 =:= 16; AlCase_7 =:= 23; AlCase_7 =:= 24; AlCase_7 =:= 29; AlCase_7 =:= 30; AlCase_7 =:= 34; AlCase_7 =:= 35; AlCase_7 =:= 36; AlCase_7 =:= 37; AlCase_7 =:= 38; AlCase_7 =:= 40; AlCase_7 =:= 42; AlCase_7 =:= 44; AlCase_7 =:= 56; AlCase_7 =:= 57; AlCase_7 =:= 58; AlCase_7 =:= 61; AlCase_7 =:= 62; AlCase_7 =:= 67; AlCase_7 =:= 69; AlCase_7 =:= 70; AlCase_7 =:= 77; AlCase_7 =:= 78; AlCase_7 =:= 80; AlCase_7 =:= 84; AlCase_7 =:= 93; AlCase_7 =:= 120; AlCase_7 =:= 132; AlCase_7 =:= 135; AlCase_7 =:= 137; AlCase_7 =:= 138; AlCase_7 =:= 139; AlCase_7 =:= 141; AlCase_7 =:= 143; AlCase_7 =:= 148 -> D_8 = al_nth(1, Ins),
                Cm1_11 = case (CopyM =:= nil orelse CopyM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_copy(D_8, CopyM, nil)
                end,
                Am1_11 = case (AndM =:= nil orelse AndM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_and(D_8, AndM, nil)
                end,
                Sm1_12 = case (SlotM =:= nil orelse SlotM =:= []) of
                    true -> nil;
                    false -> xa_be_x64_peep_al_del_slot_reg(D_8, SlotM, nil)
                end,
                xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, Cm1_11, Am1_11, Sm1_12, nil, [Ins | Acc]);
                _ -> xa_be_x64_peep_run(R1, RefM, SafeSlotMin, HasJtblP, nil, nil, nil, nil, [Ins | Acc])
            end
    end.

xa_be_x64_fn_has_jtbl_or_fp_p(Blks, I, N, HasSw, HasFp) ->
    case (I >= N) of
        true -> [HasSw | HasFp];
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Tm = xa_air_blk_term(Blk),
            Sw1 = case HasSw of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "switch")) end,
            Fp1 = case HasFp of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(Blk), 0, xa_air_v_ninsts(xa_air_blk_insts(Blk))) end,
            xa_be_x64_fn_has_jtbl_or_fp_p(Blks, al_wrap((I + 1)), N, Sw1, Fp1)
    end.

xa_be_x64_blk_has_fp_get_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
    Op = xa_air_inst_op(xa_air_v_inst_at(Insts, I)),
    ((Op =:= 'l.fp.get') orelse (Op =:= "l.fp.get"))
end) of
            true -> true;
            false -> xa_be_x64_blk_has_fp_get_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Run the x86 peephole with label and frame-slot facts gathered for this function.
xa_be_x64_peephole(IrList, Fr, HasJtblP, HasFpGetP) ->
    case (IrList =:= nil orelse IrList =:= []) of
        true -> IrList;
        false ->
            RefM = xa_be_x64_peep_label_info(IrList, #{}, #{}),
            SafeSlotMin = case al_truthy(HasFpGetP) of
                true -> 0;
                false -> case (xa_be_x64_fr_alloca_base(Fr) < 0) of
                    true -> xa_be_x64_fr_tmp3(Fr);
                    false -> -1000000000
                end
            end,
            xa_be_x64_peep_run(IrList, RefM, SafeSlotMin, HasJtblP, nil, nil, nil, nil, nil)
    end.

%% Check whether any instruction in `ir` addresses [rbp + disp] with disp < limit
xa_be_x64_ins_rbp_below_p(Ins, Limit) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> nil;
        false ->
            Op = al_car(Ins),
            case ((Op =:= 2) orelse (Op =:= 14) orelse (Op =:= 38) orelse (Op =:= 81) orelse (Op =:= 95) orelse (Op =:= 97) orelse (Op =:= 114) orelse (Op =:= 135) orelse (Op =:= 143) orelse (Op =:= 106) orelse (Op =:= 111) orelse (Op =:= 121) orelse (Op =:= 126) orelse (Op =:= 127) orelse (Op =:= 134)) of
                true -> ((al_nth(2, Ins) =:= 5) andalso is_number(al_nth(3, Ins)) andalso (al_nth(3, Ins) < Limit));
                false -> case ((Op =:= 3) orelse (Op =:= 39) orelse (Op =:= 72) orelse (Op =:= 73) orelse (Op =:= 74) orelse (Op =:= 96) orelse (Op =:= 98) orelse (Op =:= 115) orelse (Op =:= 136) orelse (Op =:= 142) orelse (Op =:= 144) orelse (Op =:= 107) orelse (Op =:= 122) orelse (Op =:= 128) orelse (Op =:= 151)) of
                    true -> ((al_nth(1, Ins) =:= 5) andalso is_number(al_nth(2, Ins)) andalso (al_nth(2, Ins) < Limit));
                    false -> case (Op =:= 148) of
                        true -> ((al_nth(2, Ins) =:= 5) andalso is_number(al_nth(5, Ins)) andalso (al_nth(5, Ins) < Limit));
                        false -> case ((Op =:= 40) orelse (Op =:= 42) orelse (Op =:= 44) orelse (Op =:= 120)) of
                            true -> T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                            ((al_nth(2, Ins) =:= 5) andalso (is_list(T4) andalso T4 =/= []) andalso is_number(al_car(T4)) andalso (al_car(T4) < Limit));
                            false -> case ((Op =:= 41) orelse (Op =:= 43) orelse (Op =:= 45)) of
                                true -> T4_1 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
                                ((al_nth(1, Ins) =:= 5) andalso (is_list(T4_1) andalso T4_1 =/= []) andalso is_number(al_car(T4_1)) andalso (al_car(T4_1) < Limit));
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

xa_be_x64_ir_uses_rbp_below_p(Ir, Limit) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_ins_rbp_below_p(al_car(Ir), Limit)) of
            true -> true;
            false -> xa_be_x64_ir_uses_rbp_below_p(al_cdr(Ir), Limit)
        end
    end.

xa_be_x64_patch_prologue_sub(Xs, OldSub, NewSub, SeenPro, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (al_truthy(SeenPro) andalso (Op =:= 12) andalso (al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) =:= OldSub)) of
                true -> case (NewSub > 0) of
                    true -> xa_rev_prepend(Acc, [[12, 4, NewSub] | al_cdr(Xs)]);
                    false -> xa_rev_prepend(Acc, al_cdr(Xs))
                end;
                false -> case (al_truthy(SeenPro) andalso (Op =:= 0)) of
                    true -> xa_rev_prepend(Acc, Xs);
                    false -> xa_be_x64_patch_prologue_sub(al_cdr(Xs), OldSub, NewSub, case SeenPro of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) end, [Ins | Acc])
                end
            end
    end.

xa_be_x64_trim_frame(IrList, Fr) ->
    PosProf = xa_be_x64_fr_pos_after_prof(Fr),
    TopUsed = xa_be_x64_fr_top_used(Fr),
    case (al_truthy(xa_be_x64_fr_frameless_p(Fr)) orelse (xa_be_x64_fr_alloca_base(Fr) < 0) orelse (PosProf =:= nil orelse PosProf =:= []) orelse (TopUsed =:= nil orelse TopUsed =:= [])) of
        true -> IrList;
        false ->
            OldRawSub = xa_be_x64_fr_raw_sub(Fr),
            NewTot = xa_be_x64_align_up(PosProf, 16),
            NewRawSub = al_wrap((NewTot - TopUsed)),
            case ((NewRawSub >= 0) andalso (NewRawSub < OldRawSub) andalso (not al_truthy(xa_be_x64_ir_uses_rbp_below_p(IrList, al_wrap((0 - PosProf)))))) of
                true -> xa_be_x64_patch_prologue_sub(IrList, OldRawSub, NewRawSub, nil, nil);
                false -> IrList
            end
    end.

xa_be_x64_emit_fn_body_ex(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, BjoinM, EmitOrd, Target, CloSelfVids, Cmod1) ->
    Blks = xa_air_fn_blocks(AirLFn),
    Layout = xa_air_opt_loop_layout(EmitOrd, Blks, Bmap, nil, nil),
    Ctx = al_vec([FnLblMap, DataMap, LocMap, Vmap, Fr, RaRes, BlkLblMap, Bmap, UseCntM, BjoinM, al_cdr(Layout)]),
    St0 = [nil, nil, Cmod1],
    St1 = xa_be_x64_emit_prologue_opts(FnLbl, EntryAliases, NoguardP, Fr, St0),
    St2 = xa_be_x64_emit_entry_params(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St1),
    St3 = xa_be_x64_lower_blks_loop(al_car(Layout), AirLFn, Ctx, St2),
    IrRaw = xa_append_fast(lists:reverse(al_nth(0, St3)), lists:reverse(al_nth(1, St3))),
    Sf = xa_be_x64_fn_has_jtbl_or_fp_p(Blks, 0, xa_air_v_nblks(Blks), nil, nil),
    IrPeep = xa_be_x64_peephole(IrRaw, Fr, al_car(Sf), al_cdr(Sf)),
    IrList = xa_be_x64_gcd(xa_be_x64_trim_frame(IrPeep, Fr), Fr, Cmod1, al_nth(2, St3), xa_be_x64_gcd_last(al_nth(1, St3))),
    [IrList | al_nth(2, St3)].

%% Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
%% mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
%% sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
xa_be_x64_gcd_split(Xs, NTot, Roots, K, Phase, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            case Phase of
                0 -> case (al_car(Ins) =:= 0) of
                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, [Ins | Acc]);
                    false -> case (Ins =:= [70, 11, 504]) of
                        true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, [Ins | Acc]);
                        false -> case (Ins =:= [22, 4, 11]) of
                            true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, [Ins | Acc]);
                            false -> case (Ins =:= [5, "be", "rt_sb_stack_err"]) of
                                true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, [Ins | Acc]);
                                false -> case (Ins =:= [18, 5]) of
                                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 1, [Ins | Acc]);
                                    false -> nil
                                end
                            end
                        end
                    end
                end;
                1 -> case (Ins =:= [1, 5, 4]) of
                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 2, [Ins | Acc]);
                    false -> nil
                end;
                2 -> case (Ins =:= [20, NTot]) of
                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 3, [[20, K] | Acc]);
                    false -> nil
                end;
                3 -> case (not (Roots =:= nil orelse Roots =:= [])) of
                    true -> case (Ins =:= [18, xa_be_x64_gpr_id(al_car(Roots))]) of
                        true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, al_cdr(Roots), K, 3, [Ins | Acc]);
                        false -> nil
                    end;
                    false -> xa_be_x64_gcd_skip_nils(Xs, al_wrap((NTot - K)), Acc)
                end;
                _ -> nil
            end
    end.

%% Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
xa_be_x64_gcd_skip_nils(Xs, N, Acc) ->
    case (N > 0) of
        true -> case ((not (Xs =:= nil orelse Xs =:= [])) andalso (al_car(Xs) =:= [20, 7])) of
            true -> xa_be_x64_gcd_skip_nils(al_cdr(Xs), al_wrap((N - 1)), Acc);
            false -> nil
        end;
        false -> case ((not (Xs =:= nil orelse Xs =:= [])) andalso (al_car(al_car(Xs)) =:= 12) andalso (al_nth(1, al_car(Xs)) =:= 4) andalso is_number(al_nth(2, al_car(Xs)))) of
            true -> [Acc, al_nth(2, al_car(Xs)), al_cdr(Xs)];
            false -> [Acc, 0, Xs]
        end
    end.

%% Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
%% of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
%% safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
xa_be_x64_gcd(Ir, Fr, CmodIn, CmodOut, ColdFirst) ->
    case ((not al_truthy(xa_be_x64_fr_counted_p(Fr))) orelse al_truthy(xa_be_x64_fr_frameless_p(Fr)) orelse (not al_truthy(xa_cmod_o2_p(CmodOut)))) of
        true -> Ir;
        false ->
            NTot = xa_be_x64_fr_n_tot(Fr),
            Roots = xa_be_x64_fr_saved_roots(Fr),
            K = xa_list_len(Roots),
            Sp = case (K < NTot) of
                true -> xa_be_x64_gcd_split(Ir, NTot, Roots, K, 0, nil);
                false -> nil
            end,
            Dyn = case (Sp =:= nil orelse Sp =:= []) of
                true -> nil;
                false -> xa_gcd_run([al_nth(2, Sp)], NTot, K, xa_cmod_xcmdata(CmodOut), xa_cmod_xcmdata(CmodIn), #{}, xa_be_x64_gcd_cold_idx(al_nth(2, Sp), ColdFirst, 0))
            end,
            case (Dyn =:= nil orelse Dyn =:= []) of
                true -> Ir;
                false ->
                    Sub = al_wrap((al_wrap((8 * al_wrap((NTot - K)))) + al_nth(1, Sp))),
                    Pre = xa_be_x64_gcd_set_count(al_nth(0, Sp), K, al_nth(2, Dyn), nil),
                    Acc = case (Sub > 0) of
                        true -> [[12, 4, Sub] | Pre];
                        false -> Pre
                    end,
                    lists:reverse(xa_gcd_rewrite(al_nth(2, Sp), nil, 0, al_nth(1, Dyn), xa_gcd_emit_fills(al_car(Dyn), 0, Acc)))
            end
    end.

%% Last element of a list (the first instruction of a reversed cold-code accumulator), or nil.
xa_be_x64_gcd_last(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_car(Xs);
            false -> xa_be_x64_gcd_last(al_cdr(Xs))
        end
    end.

%% Index in XS of the label instruction COLD-FIRST that starts the out-of-line cold code (xa-gcd-run treats safepoints
%% from there on as slow paths), or a huge index when it is absent or not a label.
xa_be_x64_gcd_cold_idx(Xs, ColdFirst, I) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (not (is_list(ColdFirst) andalso ColdFirst =/= [])) orelse (not (al_car(ColdFirst) =:= 0))) of
        true -> 1073741824;
        false -> case ((al_car(al_car(Xs)) =:= 0) andalso (al_car(Xs) =:= ColdFirst)) of
            true -> I;
            false -> xa_be_x64_gcd_cold_idx(al_cdr(Xs), ColdFirst, al_wrap((I + 1)))
        end
    end.

%% Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
%% xa-gcd-run chose (k in running mode, the largest needed count in static mode).
xa_be_x64_gcd_set_count(Xs, K, C, Acc) ->
    case (K =:= C) of
        true -> Xs;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> lists:reverse(Acc);
            false -> case (al_car(Xs) =:= [20, K]) of
                true -> xa_rev_prepend(Acc, [[20, C] | al_cdr(Xs)]);
                false -> xa_be_x64_gcd_set_count(al_cdr(Xs), K, C, [al_car(Xs) | Acc])
            end
        end
    end.

xa_be_x64_emit_fn_body(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, EmitOrd, Target, CloSelfVids, Cmod1) ->
    xa_be_x64_emit_fn_body_ex(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, nil, EmitOrd, Target, CloSelfVids, Cmod1).

%% Compile one AIR-L function to x86-64 IR: MIR build, full or fast RA, optional post-RA check,
%% optimistic frameless emission with automatic framed retry on negative-rbp access, and IR check.
xa_be_x64_compile_fn_with_tgt(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target) ->
    MirRes = xa_be_x64_build_mir(AirLFn, Target),
    Mfn = al_nth(0, MirRes),
    Vmap = al_nth(1, MirRes),
    VrepM = al_nth(2, MirRes),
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
        true -> xa_air_err(("Post-RA check failed in " ++ (xa_air_fn_name(AirLFn) ++ (": " ++ xa_be_x64_join_errs(al_nth(1, RaChk))))));
        false ->
            Fname = xa_air_fn_name(AirLFn),
            FnLbl = xa_be_x64_fn_lbl(Fname, FnLblMap),
            Fattrs = xa_air_fn_attrs(AirLFn),
            NoguardP = xa_air_v_has_attr_p(Fattrs, "noguard"),
            EntryAliases = xa_be_x64_fn_entry_aliases(Fattrs, nil),
            Blks = xa_air_fn_blocks(AirLFn),
            Nblks = xa_air_v_nblks(Blks),
            BlRes = xa_be_x64_alloc_blk_lbls(0, Nblks, #{}, Cmod),
            BlkLblMap = al_car(BlRes),
            Cmod1 = al_cdr(BlRes),
            LocMap = xa_air_ra_res_loc_map(RaRes),
            UseCntM = xa_be_x64_count_fn_uses_blks(Blks, 0, Nblks, #{}),
            BjoinM = xa_be_x64_build_bool_joins(Blks, 0, Nblks, UseCntM, #{}),
            EmitOrd = xa_be_x64_partition_cold_order_ex(xa_air_ra_res_order(RaRes), Blks, BjoinM, nil, nil),
            Fr0 = xa_be_x64_build_frame_opts(AirLFn, Mfn, RaRes, VrepM, 'try-frameless'),
            Res0 = xa_be_x64_emit_fn_body_ex(AirLFn, RaRes, LocMap, Vmap, Fr0, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, BjoinM, EmitOrd, Target, CloSelfVids, Cmod1),
            NeedRetry = case al_truthy(xa_be_x64_fr_frameless_p(Fr0)) of true -> xa_be_x64_ir_uses_neg_rbp_p(al_car(Res0)); false -> nil end,
            Fr = case al_truthy(NeedRetry) of
                true -> xa_be_x64_build_frame_opts(AirLFn, Mfn, RaRes, VrepM, 'force-frame');
                false -> Fr0
            end,
            Res1 = case al_truthy(NeedRetry) of
                true -> xa_be_x64_emit_fn_body_ex(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, BjoinM, EmitOrd, Target, CloSelfVids, Cmod1);
                false -> Res0
            end,
            IrList = al_car(Res1),
            NewCmod = al_cdr(Res1),
            NVregs = al_len(xa_air_ra_mfn_vregs(Mfn)),
            NGcSlots = xa_be_x64_fr_n_tot(Fr),
            TotBytes = xa_be_x64_fr_tot_bytes(Fr),
            Pushi0 = xa_be_x64_ir_first_pushi(IrList),
            NGcMin = case (is_number(Pushi0) andalso (Pushi0 < NGcSlots) andalso al_truthy(xa_cmod_o2_p(Cmod1))) of
                true -> xa_list_len(xa_be_x64_fr_saved_roots(Fr));
                false -> NGcSlots
            end,
            Chk = case al_truthy(CheckP) of
                true -> xa_be_x64_check_ir_opts(IrList, xa_be_x64_fr_counted_p(Fr), NGcMin, NoguardP);
                false -> [true]
            end,
            case al_null(al_car(Chk)) of
                true -> xa_air_err(("Post-emission IR check failed in " ++ (Fname ++ (": " ++ xa_be_x64_join_errs(al_cdr(Chk))))));
                false -> xa_air_ok([IrList, NewCmod, [NVregs, NGcSlots, TotBytes, xa_air_ra_res_mode(RaRes)]])
            end
    end.

xa_be_x64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    xa_be_x64_compile_fn_with_tgt(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, xa_air_ra_target_x64()).

%% Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
xa_be_x64_compile_fn(AirLFn, FnLblMap, DataMap, Cmod, FastRaP) ->
    xa_be_x64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, true).

%% Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
xa_be_x64_build_data_map_loop(Entries, Dm) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Dm;
        false ->
            D = al_car(Entries),
            xa_be_x64_build_data_map_loop(al_cdr(Entries), al_put(Dm, al_str(al_nth(0, D)), [al_str(al_nth(1, D)), al_nth(2, D)]))
    end.

%% Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
xa_be_x64_compile_mod_loop_tgt(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([lists:reverse(Acc), Cmod]);
        false ->
            Res = xa_be_x64_compile_fn_with_tgt(al_car(Funcs), FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    Cmod1 = al_nth(1, Payload),
                    xa_be_x64_compile_mod_loop_tgt(al_cdr(Funcs), FnLblMap, DataMap, Cmod1, FastRaP, CheckP, Target, [FnIr | Acc])
            end
    end.

%% Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
xa_be_x64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Acc) ->
    xa_be_x64_compile_mod_loop_tgt(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, xa_air_ra_target_x64(), Acc).

%% Compile a module's function list with post-RA and post-emission checks enabled.
xa_be_x64_compile_mod_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Acc) ->
    xa_be_x64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, true, Acc).

%% Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
xa_be_x64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_x64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_x64_compile_mod_loop_opts(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP, nil)
    end.

%% Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
xa_be_x64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP) ->
    xa_be_x64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, true, true).

%% Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
xa_be_x64_compile_mod(AirLMod, FnLblMap, Cmod, FastRaP) ->
    xa_be_x64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, nil).

%% Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
xa_be_x64_jit_ext_tbl(Symalist, Tbl) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true -> Tbl;
        false ->
            Ent = al_car(Symalist),
            xa_be_x64_jit_ext_tbl(al_cdr(Symalist), al_put(Tbl, al_car(Ent), al_cdr(Ent)))
    end.

%% Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
%% reference to a local definition can never be pre-bound to a same-named runtime address.
xa_be_x64_jit_seed_tbl(Symalist, LocalLbls, Tbl) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true -> Tbl;
        false ->
            Ent = al_car(Symalist),
            xa_be_x64_jit_seed_tbl(al_cdr(Symalist), LocalLbls, case maps:is_key(al_car(Ent), LocalLbls) of
    true -> Tbl;
    false -> xa_lbl_put(al_car(Ent), al_cdr(Ent), Tbl)
end)
    end.

%% Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
xa_be_x64_jit_lookup_ext(Sym, ExtTbl) ->
    Hit = maps:get(Sym, ExtTbl, nil),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> error(("Unknown x86-64 JIT symbol: " ++ al_str(Sym)));
        false -> Hit
    end.

%% True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
%% reaches `addr` without signed 32-bit displacement overflow.
xa_be_x64_jit_rel32_safe_p(Addr, Jitvbase) ->
    (((Addr - (Jitvbase + 33619968)) >= -2147483648) andalso ((Addr - Jitvbase) =< 2147483647)).

%% Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
xa_be_x64_jit_collect_lbls(Insts, Tbl) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Tbl;
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso (al_car(Ins) =:= 0) andalso is_list(al_nth(1, Ins))) of
                true -> xa_be_x64_jit_collect_lbls(al_cdr(Insts), al_put(Tbl, al_nth(1, Ins), true));
                false -> xa_be_x64_jit_collect_lbls(al_cdr(Insts), Tbl)
            end
    end.

%% Record the string labels of every normalized function IR in `irs`.
xa_be_x64_jit_collect_irs_lbls(Irs, Tbl) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Tbl;
        false -> xa_be_x64_jit_collect_irs_lbls(al_cdr(Irs), xa_be_x64_jit_collect_lbls(al_car(Irs), Tbl))
    end.

%% Normalize every function IR in `irs` to numeric opcodes, preserving order.
xa_be_x64_jit_norm_irs(Irs, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_x64_jit_norm_irs(al_cdr(Irs), [xa_norm_insts(al_car(Irs)) | Acc])
    end.

%% External target of a label operand: a string label not defined by the unit itself, else nil.
xa_be_x64_jit_ext_target(Lbl, LocalLbls) ->
    case (is_list(Lbl) andalso (not maps:is_key(Lbl, LocalLbls))) of
        true -> Lbl;
        false -> nil
    end.

%% Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
%% macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
xa_be_x64_cmod_reset_code(Mod) ->
    [nil | [nil | al_cdr(al_cdr(Mod))]].

%% Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
xa_be_x64_cmod_reset_hot(Mod) ->
    [nil | al_cdr(Mod)].

%% Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
xa_be_x64_cmod_set_pure_o2(Mod, O2val) ->
    xa_cmod_with_v(Mod, al_put(al_put(al_cdr(al_cdr(al_cdr(Mod))), 20, true), 21, O2val)).

%% First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
xa_be_x64_jit_free_ven_id(Id, LocalLbls, ExtTbl) ->
    Vlbl = (".Ljit_ven_" ++ al_str(Id)),
    case (maps:is_key(Vlbl, LocalLbls) orelse maps:is_key(Vlbl, ExtTbl)) of
        true -> xa_be_x64_jit_free_ven_id(al_wrap((Id + 1)), LocalLbls, ExtTbl);
        false -> Id
    end.

%% Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
%% `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
%% Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
xa_be_x64_jit_add_veneer(Sym, Jc, NextId, VenMap, VenRev) ->
    Hit = maps:get(Sym, VenMap, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> [Hit, NextId, VenMap, VenRev];
        false ->
            Addr = xa_be_x64_jit_lookup_ext(Sym, al_nth(1, Jc)),
            Vid = xa_be_x64_jit_free_ven_id(NextId, al_nth(0, Jc), al_nth(1, Jc)),
            Vlbl = (".Ljit_ven_" ++ al_str(Vid)),
            VenRev2 = [[46, Addr] | [[46, 796855659068007935] | [[0, Vlbl] | VenRev]]],
            [Vlbl, al_wrap((Vid + 1)), al_put(VenMap, Sym, Vlbl), VenRev2]
    end.

%% Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
%% short rel8 forms are widened since external targets are never within rel8 range.
xa_be_x64_jit_rw_branch(Wop, Cc, Ext, Jc, NextId, VenMap, VenRev, Acc) ->
    Addr = xa_be_x64_jit_lookup_ext(Ext, al_nth(1, Jc)),
    case al_truthy(xa_be_x64_jit_rel32_safe_p(Addr, al_nth(2, Jc))) of
        true ->
            [[case (Cc =:= nil orelse Cc =:= []) of
    true -> [Wop, Ext];
    false -> [Wop, Cc, Ext]
end | Acc], NextId, VenMap, VenRev];
        false ->
            Vr = xa_be_x64_jit_add_veneer(Ext, Jc, NextId, VenMap, VenRev),
            Vlbl = al_nth(0, Vr),
            [[case (Cc =:= nil orelse Cc =:= []) of
    true -> [Wop, Vlbl];
    false -> [Wop, Cc, Vlbl]
end | Acc], al_nth(1, Vr), al_nth(2, Vr), al_nth(3, Vr)]
    end.

%% Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
%% (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
%% through r11, and external `quad-label` words become absolute quads.
xa_be_x64_jit_rw_ins(Ins, Jc, NextId, VenMap, VenRev, Acc) ->
    Op = al_car(Ins),
    LocalLbls = al_nth(0, Jc),
    ExtTbl = al_nth(1, Jc),
    Jitvbase = al_nth(2, Jc),
    case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) of
        true -> Ext = xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls),
        case (Ext =:= nil orelse Ext =:= []) of
            true -> [[Ins | Acc], NextId, VenMap, VenRev];
            false ->
                xa_be_x64_jit_rw_branch(case (Op =:= 9) of
    true -> 9;
    false -> 7
end, nil, Ext, Jc, NextId, VenMap, VenRev, Acc)
        end;
        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
            true -> Ext_1 = xa_be_x64_jit_ext_target(al_nth(2, Ins), LocalLbls),
            case (Ext_1 =:= nil orelse Ext_1 =:= []) of
                true -> [[Ins | Acc], NextId, VenMap, VenRev];
                false -> xa_be_x64_jit_rw_branch(5, al_nth(1, Ins), Ext_1, Jc, NextId, VenMap, VenRev, Acc)
            end;
            false -> case ((Op =:= 15) orelse (Op =:= 16)) of
                true -> Ext_2 = xa_be_x64_jit_ext_target(al_nth(2, Ins), LocalLbls),
                case (Ext_2 =:= nil orelse Ext_2 =:= []) of
                    true -> [[Ins | Acc], NextId, VenMap, VenRev];
                    false ->
                        Addr = xa_be_x64_jit_lookup_ext(Ext_2, ExtTbl),
                        Reg = al_nth(1, Ins),
                        case al_truthy(xa_be_x64_jit_rel32_safe_p(Addr, Jitvbase)) of
                            true -> [[Ins | Acc], NextId, VenMap, VenRev];
                            false -> case (Op =:= 15) of
                                true -> [[[4, Reg, Addr] | Acc], NextId, VenMap, VenRev];
                                false -> [[[2, Reg, Reg, 0] | [[4, Reg, Addr] | Acc]], NextId, VenMap, VenRev]
                            end
                        end
                end;
                false -> case (Op =:= 17) of
                    true -> Ext_3 = xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls),
                    case (Ext_3 =:= nil orelse Ext_3 =:= []) of
                        true -> [[Ins | Acc], NextId, VenMap, VenRev];
                        false ->
                            Addr_1 = xa_be_x64_jit_lookup_ext(Ext_3, ExtTbl),
                            Reg_1 = al_nth(2, Ins),
                            case al_truthy(xa_be_x64_jit_rel32_safe_p(Addr_1, Jitvbase)) of
                                true -> [[Ins | Acc], NextId, VenMap, VenRev];
                                false -> case (Reg_1 =:= 11) of
                                    true -> error("x86-64 JIT far mov-ripr from r11 unsupported");
                                    false -> [[[3, 11, 0, Reg_1] | [[4, 11, Addr_1] | Acc]], NextId, VenMap, VenRev]
                                end
                            end
                    end;
                    false -> case (Op =:= 47) of
                        true -> Ext_4 = xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls),
                        case (Ext_4 =:= nil orelse Ext_4 =:= []) of
                            true -> [[Ins | Acc], NextId, VenMap, VenRev];
                            false -> [[[46, xa_be_x64_jit_lookup_ext(Ext_4, ExtTbl)] | Acc], NextId, VenMap, VenRev]
                        end;
                        false -> [[Ins | Acc], NextId, VenMap, VenRev]
                    end
                end
            end
        end
    end.

%% Rewrite one normalized function IR's external references, returning (insts next-id ven-map ven-rev).
xa_be_x64_jit_rw_loop(Insts, Jc, NextId, VenMap, VenRev, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [lists:reverse(Acc), NextId, VenMap, VenRev];
        false ->
            R = xa_be_x64_jit_rw_ins(al_car(Insts), Jc, NextId, VenMap, VenRev, Acc),
            xa_be_x64_jit_rw_loop(al_cdr(Insts), Jc, al_nth(1, R), al_nth(2, R), al_nth(3, R), al_nth(0, R))
    end.

%% Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
xa_be_x64_jit_rewrite_data(Dforms, LocalLbls, ExtTbl, Acc) ->
    case (Dforms =:= nil orelse Dforms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Dforms),
            Ext = case (al_car(Ins) =:= 47) of
                true -> xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls);
                false -> nil
            end,
            xa_be_x64_jit_rewrite_data(al_cdr(Dforms), LocalLbls, ExtTbl, [case (Ext =:= nil orelse Ext =:= []) of
    true -> Ins;
    false -> [46, xa_be_x64_jit_lookup_ext(Ext, ExtTbl)]
end | Acc])
    end.

%% Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
%% returns (sst next-id ven-map ven-rev).
xa_be_x64_jit_stream_irs(Irs, Jc, NextId, VenMap, VenRev, Sst) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> [Sst, NextId, VenMap, VenRev];
        false ->
            Rw = xa_be_x64_jit_rw_loop(al_car(Irs), Jc, NextId, VenMap, VenRev, nil),
            xa_be_x64_jit_stream_irs(al_cdr(Irs), Jc, al_nth(1, Rw), al_nth(2, Rw), al_nth(3, Rw), xa_stream_add_fn_ir(al_nth(0, Rw), al_nth(2, Jc), Sst))
    end.

%% Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
%% `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it.
xa_be_x64_emit_jit(UIrs, InitIr, TopIrs, Udata, Symalist, Jitvbase) ->
    UN = xa_be_x64_jit_norm_irs(UIrs, nil),
    InitN = xa_norm_insts(InitIr),
    TopN = xa_be_x64_jit_norm_irs(TopIrs, nil),
    UdataN = xa_norm_insts(Udata),
    LocalLbls = begin
        _Th1 = #{},
        _Th2 = xa_be_x64_jit_collect_irs_lbls(UN, _Th1),
        _Th3 = xa_be_x64_jit_collect_lbls(InitN, _Th2),
        _Th4 = xa_be_x64_jit_collect_irs_lbls(TopN, _Th3),
        xa_be_x64_jit_collect_lbls(UdataN, _Th4)
    end,
    ExtTbl = xa_be_x64_jit_ext_tbl(Symalist, #{}),
    Jc = [LocalLbls, ExtTbl, Jitvbase],
    Sst0 = xa_stream_new(0, xa_be_x64_jit_seed_tbl(Symalist, LocalLbls, nil)),
    R1 = xa_be_x64_jit_stream_irs(UN, Jc, 0, #{}, nil, Sst0),
    R2 = xa_be_x64_jit_stream_irs([InitN], Jc, al_nth(1, R1), al_nth(2, R1), al_nth(3, R1), al_nth(0, R1)),
    R3 = xa_be_x64_jit_stream_irs(TopN, Jc, al_nth(1, R2), al_nth(2, R2), al_nth(3, R2), al_nth(0, R2)),
    VenRev = al_nth(3, R3),
    Sst4 = case (VenRev =:= nil orelse VenRev =:= []) of
        true -> al_nth(0, R3);
        false -> xa_stream_add_ir(lists:reverse(VenRev), Jitvbase, al_nth(0, R3))
    end,
    xa_stream_finish_jit(Sst4, xa_be_x64_jit_rewrite_data(UdataN, LocalLbls, ExtTbl, nil), Jitvbase).

%% Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
%% symbol/bigint/quote init, then a call to the post-init top-level function (no standalone const freeze or
%% sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
xa_be_x64_jit_init_program_ir(Cmod, TopFn, FnLblMap) ->
    Initregs = [3, 14, 15],
    Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, Initregs, 0, nil),
    Qmod0 = xa_be_x64_cmod_reset_code(Cmod),
    Rq = xa_init_quotes_loop(lists:reverse(xa_cmod_xcmquos(Qmod0)), Ctx0, Qmod0),
    Qmod1 = al_cdr(Rq),
    Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
    Smod2 = xa_be_x64_cmod_reset_hot(Qmod1),
    Objpfx = xa_cmod_xcmobjpfx(Smod2),
    Nslots0 = al_wrap((3 + xa_fnctx_xfcmaxslot(al_car(Rq)))),
    Nslots = case ((Nslots0 band 1) =:= 0) of
        true -> al_wrap((Nslots0 + 1));
        false -> Nslots0
    end,
    SbP = xa_cmod_sandbox_p(Smod2),
    _SbFchk = case (al_truthy(SbP) andalso (Nslots > 4096)) of
        true -> error("Sandbox frame size limit exceeded");
        false -> true
    end,
    B0 = xa_asm(nil, label("xa_init_program"), mov_rgs(11, 504), add_ri(11, al_wrap((8 * al_wrap((case (Nslots > 4096) of
    true -> 4096;
    false -> Nslots
end + 4))))), cmp_rr(4, 11), jcc("be", "rt_sb_stack_err")),
    B1 = case al_truthy(SbP) of
        true -> xa_asm(B0, mov_rgs(11, 328), sub_ri(11, 1), mov_gsr(328, 11), jcc("l", "rt_sandbox_fuel_err"));
        false -> B0
    end,
    B2 = xa_rt_pro_with(Nslots, 0, B1),
    B3 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod2)), Objpfx, B2),
    B4 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod2)), Objpfx, B3),
    B5 = xa_rev_prepend(Quocode, B4),
    B6 = case al_null(xa_cmod_xcmtops(Smod2)) of
        true -> B5;
        false -> xa_asm(B5, call(xa_be_x64_fn_lbl(TopFn, FnLblMap)))
    end,
    B7 = xa_rt_epi_onto(B6),
    [Smod2 | xa_peephole_for_mod(lists:reverse(B7), Smod2)].

%% Compile AIR-L functions to peepholed x86-64 IR lists (`o2-peep-p`: the AOT O2 peephole used for non-sandbox
%% user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
xa_be_x64_jit_compile_irs(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, O2PeepP, Target, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> [lists:reverse(Acc) | Cmod];
        false ->
            Res = xa_be_x64_compile_fn_with_tgt(al_car(Funcs), FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    Cmod1 = xa_be_x64_cmod_reset_hot(al_nth(1, Payload)),
                    Ir = al_nth(0, Payload),
                    Opt = case al_truthy(O2PeepP) of
                        true -> xa_peephole_o2(Ir);
                        false -> xa_peephole_for_mod(Ir, Cmod1)
                    end,
                    xa_be_x64_jit_compile_irs(al_cdr(Funcs), FnLblMap, DataMap, Cmod1, FastRaP, CheckP, O2PeepP, Target, [Opt | Acc])
            end
    end.

%% Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
%% sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
%% `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
xa_be_x64_compile_jit_from_cmod(Cmod0, Symalist, Jitvbase) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["jit", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Hfuncs0 = xa_air_mod_funcs(Hmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Hfuncs0, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(Hfuncs0, FnLblMap, TopFn, Cmod0),
    DataMap = xa_air_build_data_map_loop(xa_air_mod_data(Hmod), #{}),
    Sb = (not al_null(xa_cmod_sandbox_p(Cmod0b))),
    Lmod = case al_truthy(Sb) of
        true -> xa_air_opt_verify_hmod(true, Hmod);
        false -> xa_air_opt_compile_hmod(nil, Hmod)
    end,
    Target = xa_air_ra_target_x64(),
    FSp = xa_air_split_top_fn(xa_air_mod_funcs(Lmod), TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
    Upr = xa_be_x64_jit_compile_irs(al_car(FSp), FnLblMap, DataMap, Cmod0b, Sb, Sb, (not al_truthy(Sb)), Target, nil),
    Tpr = xa_be_x64_jit_compile_irs(al_cdr(FSp), FnLblMap, DataMap, al_cdr(Upr), Sb, Sb, nil, Target, nil),
    Ipr = xa_be_x64_jit_init_program_ir(al_cdr(Tpr), TopFn, FnLblMap),
    xa_be_x64_emit_jit(al_car(Upr), al_cdr(Ipr), al_car(Tpr), xa_build_user_data(al_car(Ipr)), Symalist, Jitvbase).

%% Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
%% AIR W^X JIT package linked against the host runtime symbols in `symalist`.
% !caps: (!jit !io !try)
xa_be_x64_compile_jit(Forms, Symalist, Jitvbase) ->
    Uforms = xa_expand_user_macros(Forms),
    Mforms = xa_prep_forms_with(Uforms, xa_forms_use_std_p([Uforms])),
    NoTc = xa_cli_no_typecheck_p(),
    Mod0a = xa_cmod_new(),
    Mod0 = case al_truthy(NoTc) of
        true -> xa_cmod_set_o2(Mod0a, [nil, nil, nil, xa_cflags_with_no_tc(nil, true)]);
        false -> Mod0a
    end,
    Mod1 = xa_scan_top_loop_pre(Mforms, Mod0),
    Mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), nil)), nil),
    Mod1f = xa_infer_fixparams(Mod1s),
    Mod1ty = xa_infer_types_mod(Mod1f),
    xa_be_x64_compile_jit_from_cmod(Mod1ty, Symalist, Jitvbase).

%% Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
%% compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package.
% !caps: !io
xa_be_x64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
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
    Cf = xa_cflags_with_no_tc([nil, Cspec, true], xa_cli_no_typecheck_direct_p()),
    Mod0a = xa_cmod_new(),
    Mod0 = xa_be_x64_cmod_set_pure_o2(Mod0a, [nil, nil, nil, Cf]),
    Mod1 = xa_scan_top_loop(Pforms, Mod0),
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), true)),
    Mod1s = xa_shake_mod(Mod1u, nil),
    Mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(Mod1s, true)),
    Mod1f = xa_infer_fixparams(Mod1c),
    Mod1ty = xa_infer_types_mod(Mod1f),
    xa_be_x64_compile_jit_from_cmod(Mod1ty, Symalist, Jitvbase).

%% Re-run the post-emission IR checker across every compiled function in a selftest module.
xa_be_x64_check_all_fns_ir(FnIrs, Fns) ->
    case (FnIrs =:= nil orelse FnIrs =:= []) of
        true -> true;
        false ->
            F = al_car(Fns),
            Counted = case (not al_null(xa_air_fn_attrs(F))) of true -> nil; false -> nil end,
            NoguardP = xa_air_v_has_attr_p(xa_air_fn_attrs(F), "noguard"),
            Ir = al_car(FnIrs),
            HasPushI = xa_be_x64_ir_has_pushi_p(Ir),
            C = xa_be_x64_check_ir_opts(Ir, HasPushI, 0, NoguardP),
            case al_truthy(al_car(C)) of
                true -> xa_be_x64_check_all_fns_ir(al_cdr(FnIrs), al_cdr(Fns));
                false -> nil
            end
    end.

%% Selftest helper: check whether an IR list emits a counted-frame `push imm` (opcode 20).
xa_be_x64_ir_has_pushi_p(Ir) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= 20)) of
            true -> true;
            false -> xa_be_x64_ir_has_pushi_p(al_cdr(Ir))
        end
    end.

%% Selftest helper: check whether an IR list contains any instruction with the given opcode number.
xa_be_x64_ir_has_op_p(Ir, Op) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> true;
            false -> xa_be_x64_ir_has_op_p(al_cdr(Ir), Op)
        end
    end.

%% Selftest helper: check whether an IR list contains an instruction matching an exact tuple.
xa_be_x64_ir_has_exact_op_p(Ir, Pat) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= Pat) of
            true -> true;
            false -> xa_be_x64_ir_has_exact_op_p(al_cdr(Ir), Pat)
        end
    end.

%% Selftest helper: return the 0-based index of the first IR instruction matching `pat`, or -1 if absent.
xa_be_x64_ir_index_exact(Ir, Pat, Idx) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> -1;
        false -> case (al_car(Ir) =:= Pat) of
            true -> Idx;
            false -> xa_be_x64_ir_index_exact(al_cdr(Ir), Pat, al_wrap((Idx + 1)))
        end
    end.

%% Selftest helper: verify that an IR list copies closure-self out of entry register r10 (id 10).
xa_be_x64_ir_has_r10_copy_p(Ir) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso al_truthy(begin
    Ins = al_car(Ir),
    (((al_car(Ins) =:= 1) andalso (al_nth(2, Ins) =:= 10)) orelse ((al_car(Ins) =:= 3) andalso (al_nth(3, Ins) =:= 10)))
end)) of
            true -> true;
            false -> xa_be_x64_ir_has_r10_copy_p(al_cdr(Ir))
        end
    end.

%% Selftest helper: check whether an IR list references a given RIP-relative symbol label.
xa_be_x64_ir_has_lbl_ref_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso al_truthy(begin
    Ins = al_car(Ir),
    ((((al_car(Ins) =:= 16) orelse (al_car(Ins) =:= 15)) andalso (al_nth(2, Ins) =:= Lbl)) orelse ((al_car(Ins) =:= 17) andalso (al_nth(1, Ins) =:= Lbl)))
end)) of
            true -> true;
            false -> xa_be_x64_ir_has_lbl_ref_p(al_cdr(Ir), Lbl)
        end
    end.

%% Selftest helper: check whether an IR list defines a given assembly label (opcode 0).
xa_be_x64_ir_has_lbl_def_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= 0) andalso (al_nth(1, al_car(Ir)) =:= Lbl)) of
            true -> true;
            false -> xa_be_x64_ir_has_lbl_def_p(al_cdr(Ir), Lbl)
        end
    end.

%% Selftest helper: check whether an IR list moves from or into a specific GPR id (e.g. hp=r12, hl=r13).
xa_be_x64_ir_has_mov_reg_p(Ir, Reg) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso al_truthy(begin
    Ins = al_car(Ir),
    Op = al_car(Ins),
    (((Op =:= 1) andalso ((al_nth(1, Ins) =:= Reg) orelse (al_nth(2, Ins) =:= Reg))) orelse ((Op =:= 2) andalso (al_nth(1, Ins) =:= Reg)) orelse ((Op =:= 3) andalso (al_nth(3, Ins) =:= Reg)))
end)) of
            true -> true;
            false -> xa_be_x64_ir_has_mov_reg_p(al_cdr(Ir), Reg)
        end
    end.

%% Selftest helper: check whether an IR list reads a specific GPR id as a move/store source.
xa_be_x64_ir_has_src_reg_p(Ir, Reg) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ir)) andalso al_truthy(begin
    Ins = al_car(Ir),
    Op = al_car(Ins),
    (((Op =:= 1) andalso (al_nth(2, Ins) =:= Reg)) orelse ((Op =:= 3) andalso (al_nth(3, Ins) =:= Reg)))
end)) of
            true -> true;
            false -> xa_be_x64_ir_has_src_reg_p(al_cdr(Ir), Reg)
        end
    end.

%% Selftest helper: count occurrences of a specific numeric opcode in an IR list.
xa_be_x64_ir_count_op(Ir, Op, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> xa_be_x64_ir_count_op(al_cdr(Ir), Op, al_wrap((Acc + 1)));
            false -> xa_be_x64_ir_count_op(al_cdr(Ir), Op, Acc)
        end
    end.

%% Verify tailcall frame-retention and safepoint invariants across fixture functions for x64 or a64.
xa_be_x64_tail_frame_test_loop(Fns, Target, A64P, FastP) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> true;
        false ->
            F = al_car(Fns),
            Name = xa_air_fn_name(F),
            Retains = ((Name =:= "closure_zero") orelse (Name =:= "variadic_zero") orelse (Name =:= "variadic_one")),
            Counted = case Retains of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Name =:= "normal_call") end,
            Pr = case al_truthy(A64P) of
                true -> xa_be_a64_build_mir(F, Target);
                false -> xa_be_x64_build_mir(F, Target)
            end,
            Mfn = al_nth(0, Pr),
            Minsts = xa_air_ra_mblk_minsts(al_at(xa_air_ra_mfn_blks(Mfn), 0)),
            Flags = xa_air_ra_minst_flags(al_at(Minsts, al_wrap((al_len(Minsts) - 1)))),
            Ra = case al_truthy(FastP) of
                true -> xa_air_ra_allocate_fast(Mfn, Target);
                false -> xa_air_ra_allocate(Mfn, Target)
            end,
            Fr = case al_truthy(A64P) of
                true -> xa_be_a64_build_frame(F, Mfn, Ra, al_nth(2, Pr));
                false -> xa_be_x64_build_frame(F, Mfn, Ra, al_nth(2, Pr))
            end,
            FrCounted = case al_truthy(A64P) of
                true -> xa_be_a64_fr_counted_p(Fr);
                false -> xa_be_x64_fr_counted_p(Fr)
            end,
            Stage = case al_truthy(A64P) of
                true -> xa_be_a64_fr_max_stage(Fr);
                false -> xa_be_x64_fr_max_stage(Fr)
            end,
            RawRoots = case al_truthy(A64P) of
                true -> xa_be_a64_fr_saved_raw_offs(Fr);
                false -> xa_be_x64_fr_saved_raw_offs(Fr)
            end,
            case (((not al_null(xa_air_ra_mfn_has_safepoint(Mfn))) =:= Counted) andalso ((not al_null(xa_air_ra_res_counted_p(Ra))) =:= Counted) andalso ((not (FrCounted =:= nil orelse FrCounted =:= [])) =:= Counted) andalso al_truthy(case al_truthy(Retains) of
    true -> ((Flags band 3) =:= 3);
    false -> ((Flags band 1) =:= 0)
end) andalso (Stage =:= case (Name =:= "variadic_one") of
    true -> 1;
    false -> 0
end) andalso ((not al_truthy(Counted)) orelse (RawRoots =:= nil orelse RawRoots =:= [])) andalso al_truthy(al_car(xa_air_ra_check_result(Mfn, Target, Ra)))) of
                true -> xa_be_x64_tail_frame_test_loop(al_cdr(Fns), Target, A64P, FastP);
                false -> error(("tail frame layout mismatch in " ++ xa_air_ra_tgt_name(Target) ++ " " ++ Name))
            end
    end.

%% Run tailcall frame-layout regression checks under both full and fast RA on x64 or a64.
xa_be_x64_tail_frame_selftest(A64P) ->
    Src = "(air-module tail_frame\n             (func closure_zero ((c val)) -> (val)\n               (block entry ((c val)) (tailcall.clo c)))\n             (func variadic_zero () -> (val)\n               (block entry () (tailcall.rt (sym rt_b_vec))))\n             (func variadic_one ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_vec) v)))\n             (func normal_call () -> (val)\n               (block entry ()\n                 (= (v val) (call.rt (sym rt_b_vec)))\n                 (ret v)))\n             (func fixed_jump ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_car) v)))\n             (func user_jump () -> (val)\n               (block entry () (tailcall variadic_zero))))",
    Parsed = xa_air_parse_str(Src),
    Fns = case al_truthy(al_car(Parsed)) of
        true -> xa_air_mod_funcs(al_cdr(Parsed));
        false -> error(("tail frame fixture: " ++ al_cdr(Parsed)))
    end,
    Target = case al_truthy(A64P) of
        true -> xa_air_ra_target_a64();
        false -> xa_air_ra_target_x64()
    end,
    case al_truthy(xa_be_x64_tail_frame_test_loop(Fns, Target, A64P, nil)) of true -> xa_be_x64_tail_frame_test_loop(Fns, Target, A64P, true); false -> nil end.

%% Selftest helper: collect the `jl` targets of every contiguous sandbox fuel tick (gs:[328] load, `sub 1`, store, `jl`).
xa_be_x64_ir_fuel_tick_tgts(Ir, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((al_car(Ir) =:= [70, 11, 328]) andalso (al_nth(1, Ir) =:= [12, 11, 1]) andalso (al_nth(2, Ir) =:= [71, 328, 11]) andalso al_pairp(al_nth(3, Ir)) andalso (al_car(al_nth(3, Ir)) =:= 5) andalso (al_nth(1, al_nth(3, Ir)) =:= "l")) of
            true -> xa_be_x64_ir_fuel_tick_tgts(al_cdr(Ir), [al_nth(2, al_nth(3, Ir)) | Acc]);
            false -> xa_be_x64_ir_fuel_tick_tgts(al_cdr(Ir), Acc)
        end
    end.

%% Selftest helper: true iff `ir` defines label `lbl` immediately followed by `call rt_sandbox_fuel_err; pause`.
xa_be_x64_ir_has_fuel_stub_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case ((al_car(Ir) =:= [0, Lbl]) andalso (al_nth(1, Ir) =:= [9, "rt_sandbox_fuel_err"]) andalso (al_nth(2, Ir) =:= [75])) of
            true -> true;
            false -> xa_be_x64_ir_has_fuel_stub_p(al_cdr(Ir), Lbl)
        end
    end.

%% Selftest helper: every loop-header tick target is a direct `rt_sandbox_fuel_err` (`cold-p` nil) or a local label
%% whose cold stub CALLs it (`cold-p` t).
xa_be_x64_fuel_loop_tgts_ok_p(Ir, Tgts, ColdP) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> true;
        false -> case al_truthy(case al_truthy(ColdP) of
    true -> case is_number(al_car(Tgts)) of true -> xa_be_x64_ir_has_fuel_stub_p(Ir, al_car(Tgts)); false -> nil end;
    false -> (al_car(Tgts) =:= "rt_sandbox_fuel_err")
end) of
            true -> xa_be_x64_fuel_loop_tgts_ok_p(Ir, al_cdr(Tgts), ColdP);
            false -> nil
        end
    end.

%% Selftest helper: true iff `ir` carries exactly one direct prologue fuel tick followed by `n-loop` loop-header ticks
%% of the expected kind (direct `jl` when frameless, cold CALL stub when framed).
xa_be_x64_fuel_ticks_ok_p(Ir, NLoop, ColdP) ->
    Tgts = xa_be_x64_ir_fuel_tick_tgts(Ir, nil),
    case (xa_list_len(Tgts) =:= al_wrap((1 + NLoop))) of true -> case (al_car(Tgts) =:= "rt_sandbox_fuel_err") of true -> xa_be_x64_fuel_loop_tgts_ok_p(Ir, al_cdr(Tgts), ColdP); false -> nil end; false -> nil end.

%% Selftest helper: true iff `ir` references the sandbox fuel trap anywhere (it must not in non-sandbox code).
xa_be_x64_ir_refs_fuel_p(Ir) ->
    case xa_be_x64_ir_has_exact_op_p(Ir, [5, "l", "rt_sandbox_fuel_err"]) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case xa_be_x64_ir_has_exact_op_p(Ir, [9, "rt_sandbox_fuel_err"]) of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (not al_null(xa_be_x64_ir_fuel_tick_tgts(Ir, nil))) end end.

%% Selftest for the M6 x86-64 AIR JIT: sandbox prologue/loop-header fuel ticks (direct `jl` in frameless bodies,
%% cold CALL stub in framed ones) that survive both peepholes and stay out of non-sandbox code, plus near/far
%% external-reference rewriting, data relocation, and shadow-safe seeding. Returns t or a diagnostic list.
xa_be_x64_jit_selftest(Cmod0) ->
    Pr = xa_air_parse_str("(air-module jit_sb_x64\n                  (func jsb_framed ((n i64) (f f64)) -> (i64)\n                    (attrs (effects read write alloc move hp trap div) (caps))\n                    (block entry ((n i64) (f f64))\n                      (jump (lh n)))\n                    (block lh ((k i64)) (attrs loop-header)\n                      (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex k1) (lh k1)))\n                    (block ex ((res i64))\n                      (ret res)))\n                  (func jsb_leaf ((x i64)) -> (i64)\n                    (attrs (effects div) (caps))\n                    (block entry ((x i64))\n                      (jump (lh2 x)))\n                    (block lh2 ((k i64)) (attrs loop-header)\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex2 k1) (lh2 k1)))\n                    (block ex2 ((res i64))\n                      (ret res))))"),
    Amod = case al_truthy(al_car(Pr)) of
        true -> al_cdr(Pr);
        false -> nil
    end,
    SbCmod = xa_be_x64_cmod_set_pure_o2(Cmod0, [nil, nil, nil, [nil, nil, true]]),
    FaRes = case (Amod =:= nil orelse Amod =:= []) of
        true -> xa_air_err("jit parse");
        false -> xa_be_x64_compile_mod(Amod, #{}, SbCmod, true)
    end,
    FuRes = case (Amod =:= nil orelse Amod =:= []) of
        true -> xa_air_err("jit parse");
        false -> xa_be_x64_compile_mod(Amod, #{}, SbCmod, nil)
    end,
    PlRes = case (Amod =:= nil orelse Amod =:= []) of
        true -> xa_air_err("jit parse");
        false -> xa_be_x64_compile_mod(Amod, #{}, Cmod0, nil)
    end,
    FaIrs = case al_truthy(xa_air_err_p(FaRes)) of
        true -> nil;
        false -> al_nth(0, al_cdr(FaRes))
    end,
    FuIrs = case al_truthy(xa_air_err_p(FuRes)) of
        true -> nil;
        false -> al_nth(0, al_cdr(FuRes))
    end,
    PlIrs = case al_truthy(xa_air_err_p(PlRes)) of
        true -> nil;
        false -> al_nth(0, al_cdr(PlRes))
    end,
    FrIr = al_nth(0, FaIrs),
    LfIr = al_nth(1, FuIrs),
    FuelOk = case (not al_truthy(xa_air_err_p(FaRes))) of true -> case (not al_truthy(xa_air_err_p(FuRes))) of true -> case (not al_truthy(xa_air_err_p(PlRes))) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(FrIr, [18, 5])) of true -> case al_truthy(xa_be_x64_fuel_ticks_ok_p(FrIr, 1, true)) of true -> case al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_for_mod(FrIr, SbCmod), 1, true)) of true -> case al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_o2(FrIr), 1, true)) of true -> case (not al_truthy(xa_be_x64_ir_has_exact_op_p(LfIr, [18, 5]))) of true -> case al_truthy(xa_be_x64_fuel_ticks_ok_p(LfIr, 1, nil)) of true -> case al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_for_mod(LfIr, SbCmod), 1, nil)) of true -> case al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_o2(LfIr), 1, nil)) of true -> ((not al_truthy(xa_be_x64_ir_has_exact_op_p(LfIr, [9, "rt_sandbox_fuel_err"]))) andalso (not al_truthy(xa_be_x64_ir_refs_fuel_p(al_nth(0, PlIrs)))) andalso (not al_truthy(xa_be_x64_ir_refs_fuel_p(al_nth(1, PlIrs))))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    Ext = xa_be_x64_jit_ext_tbl([["rt_alloc" | 4200000], ["rt_val_t" | 4204096], ["rt_clo_x" | 4208192]], #{}),
    Lcl = al_put(#{}, "xfn_f", true),
    Src = [[0, "xfn_f"], [9, "rt_alloc"], [6, "e", "rt_alloc"], [8, "rt_alloc"], [16, 0, "rt_val_t"], [15, 1, "rt_clo_x"], [17, "rt_val_t", 2], [9, "xfn_f"], [21]],
    Far = xa_be_x64_jit_rw_loop(Src, [Lcl, Ext, 139637976727552], 0, #{}, nil, nil),
    Near = xa_be_x64_jit_rw_loop(Src, [Lcl, Ext, 134217728], 0, #{}, nil, nil),
    RwOk = case (al_nth(0, Far) =:= [[0, "xfn_f"], [9, ".Ljit_ven_0"], [5, "e", ".Ljit_ven_0"], [7, ".Ljit_ven_0"], [4, 0, 4204096], [2, 0, 0, 0], [4, 1, 4208192], [4, 11, 4204096], [3, 11, 0, 2], [9, "xfn_f"], [21]]) of true -> case (al_nth(1, Far) =:= 1) of true -> case (lists:reverse(al_nth(3, Far)) =:= [[0, ".Ljit_ven_0"], [46, 796855659068007935], [46, 4200000]]) of true -> case (al_nth(0, Near) =:= [[0, "xfn_f"], [9, "rt_alloc"], [5, "e", "rt_alloc"], [7, "rt_alloc"], [16, 0, "rt_val_t"], [15, 1, "rt_clo_x"], [17, "rt_val_t", 2], [9, "xfn_f"], [21]]) of true -> case al_null(al_nth(3, Near)) of true -> case (xa_be_x64_jit_rewrite_data([[47, "rt_clo_x"], [47, "xfn_f"], [46, 5]], Lcl, Ext, nil) =:= [[46, 4208192], [47, "xfn_f"], [46, 5]]) of true -> case al_truthy(begin
    Seed = xa_be_x64_jit_seed_tbl([["xfn_f" | 1], ["rt_alloc" | 4200000]], Lcl, nil),
    ((maps:get("rt_alloc", Seed, nil) =:= 4200000) andalso (not maps:is_key("xfn_f", Seed)))
end) of true -> case al_truthy(begin
    Cv = xa_be_x64_jit_rw_loop([[9, "rt_alloc"], [9, ".Ljit_ven_0"]], [al_put(Lcl, ".Ljit_ven_0", true), Ext, 139637976727552], 0, #{}, nil, nil),
    ((al_nth(0, Cv) =:= [[9, ".Ljit_ven_1"], [9, ".Ljit_ven_0"]]) andalso (al_nth(1, Cv) =:= 2) andalso (lists:reverse(al_nth(3, Cv)) =:= [[0, ".Ljit_ven_1"], [46, 796855659068007935], [46, 4200000]]))
end) of true -> case al_truthy(xa_be_x64_jit_rel32_safe_p((134217728 + 2147483647), 134217728)) of true -> case (not al_truthy(xa_be_x64_jit_rel32_safe_p((134217728 + 2147483648), 134217728))) of true -> case al_truthy(xa_be_x64_jit_rel32_safe_p(((134217728 + 33619968) - 2147483648), 134217728)) of true -> (not al_truthy(xa_be_x64_jit_rel32_safe_p(((134217728 + 33619968) - 2147483649), 134217728))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    case (al_truthy(FuelOk) andalso al_truthy(RwOk)) of
        true -> true;
        false ->
            [fuel, FuelOk, errs, [case al_truthy(xa_air_err_p(FaRes)) of
    true -> al_cdr(FaRes);
    false -> true
end, case al_truthy(xa_air_err_p(FuRes)) of
    true -> al_cdr(FuRes);
    false -> true
end, case al_truthy(xa_air_err_p(PlRes)) of
    true -> al_cdr(PlRes);
    false -> true
end], framed, xa_be_x64_ir_fuel_tick_tgts(FrIr, nil), leaf, [xa_be_x64_ir_has_exact_op_p(LfIr, [18, 5]), xa_be_x64_ir_fuel_tick_tgts(LfIr, nil)], rw, RwOk, far, al_nth(0, Far)]
    end.

%% Comprehensive built-in self-test covering runtime ABIs, full/fast RA codegen, SIMD/FP/atomics,
%% arenas/catches, privileged ops, SIB addressing, branch fusion, jump tables, and frameless retry.
xa_be_x64_selftest() ->
    _TailFrameCheck = xa_be_x64_tail_frame_selftest(nil),
    AbiVec = xa_be_x64_rt_abi("rt_b_vec"),
    AbiCons = xa_be_x64_rt_abi("rt_b_cons"),
    AbiFxadd = xa_be_x64_rt_abi("rt_b_fx_add"),
    AbiVsum = xa_be_x64_rt_abi("rt_b_i64_vec_sum"),
    AbiAuw = xa_be_x64_rt_abi("rt_arena_unwind_to"),
    AbiSelf = xa_be_x64_rt_abi("rt_b_self"),
    AbiUnk = xa_be_x64_rt_abi("rt_b_custom_unknown"),
    AbiSchk = xa_be_x64_rt_abi("rt_slice_chk"),
    AbiSrstr = xa_be_x64_rt_abi("rt_str_range_to_str"),
    AbiSrsym = xa_be_x64_rt_abi("rt_str_range_to_sym"),
    AbiMgsr = xa_be_x64_rt_abi("rt_map_get_str_range"),
    AbiSreq = xa_be_x64_rt_abi("rt_str_range_eq"),
    AbiNump = xa_be_x64_rt_abi("rt_b_numberp"),
    AbiV2i = xa_be_x64_rt_abi("rt_val_to_i64"),
    AbiI2v = xa_be_x64_rt_abi("rt_i64_to_val"),
    AbiFbox = xa_be_x64_rt_abi("rt_f64_box_slow"),
    AbiRst = xa_be_x64_rt_abi("rt_b_recv_stash_take"),
    AbiRsp = xa_be_x64_rt_abi("rt_b_recv_stash_put"),
    AbiRdl = xa_be_x64_rt_abi("rt_b_recv_deadline"),
    AbiRmb = xa_be_x64_rt_abi("rt_b_recv_mbox_raw"),
    AbiPar = xa_be_x64_rt_abi("rt_b_par_run"),
    AbiFut = xa_be_x64_rt_abi("rt_b_future"),
    AbiFrc = xa_be_x64_rt_abi("rt_b_force"),
    AbiSpw = xa_be_x64_rt_abi("rt_b_spawn"),
    AbiSnd = xa_be_x64_rt_abi("rt_b_send"),
    AbiRcv = xa_be_x64_rt_abi("rt_b_recv"),
    AbiRtm = xa_be_x64_rt_abi("rt_b_recv_timeout"),
    AbiMon = xa_be_x64_rt_abi("rt_b_monitor"),
    AbiPmp = xa_be_x64_rt_abi("rt_b_pmap"),
    AbiPmv = xa_be_x64_rt_abi("rt_b_pmap_vec"),
    AbiPfd = xa_be_x64_rt_abi("rt_b_pfold"),
    AbiHmc = xa_be_x64_rt_abi("rt_b_hmac_sha256"),
    HijackFm = al_put(al_put(#{}, "__xa_b_bogus", ["xfn_evil2", "xclo_evil2", 1]), "__xa_b_car", ["xfn_evil", "xclo_evil", 1]),
    AbiOk = ((al_nth(2, AbiVec) =:= true) andalso (al_nth(5, AbiVec) =:= variadic) andalso (al_nth(3, AbiVec) =:= true) andalso al_null(al_nth(2, AbiCons)) andalso (al_nth(5, AbiCons) =:= fixed) andalso (al_nth(1, AbiCons) =:= 2) andalso al_null(al_nth(2, AbiFxadd)) andalso al_null(al_nth(3, AbiFxadd)) andalso (al_nth(3, AbiVsum) =:= true) andalso (al_nth(3, AbiSelf) =:= true) andalso al_null(al_nth(3, AbiAuw)) andalso al_null(al_nth(2, AbiUnk)) andalso (al_nth(3, AbiUnk) =:= true) andalso (xa_list_len(al_nth(4, AbiUnk)) =:= 25) andalso (al_nth(1, AbiSchk) =:= 3) andalso al_null(al_nth(2, AbiSchk)) andalso al_null(al_nth(3, AbiSchk)) andalso (al_nth(1, AbiSrstr) =:= 3) andalso al_null(al_nth(2, AbiSrstr)) andalso (al_nth(3, AbiSrstr) =:= true) andalso (al_nth(1, AbiSrsym) =:= 3) andalso al_null(al_nth(2, AbiSrsym)) andalso (al_nth(3, AbiSrsym) =:= true) andalso (al_nth(1, AbiMgsr) =:= 4) andalso al_null(al_nth(2, AbiMgsr)) andalso al_null(al_nth(3, AbiMgsr)) andalso (al_nth(1, AbiSreq) =:= 4) andalso al_null(al_nth(2, AbiSreq)) andalso al_null(al_nth(3, AbiSreq)) andalso (al_nth(1, AbiNump) =:= 1) andalso al_null(al_nth(2, AbiNump)) andalso al_null(al_nth(3, AbiNump)) andalso (al_nth(1, AbiV2i) =:= 1) andalso al_null(al_nth(2, AbiV2i)) andalso al_null(al_nth(3, AbiV2i)) andalso (al_nth(1, AbiI2v) =:= 1) andalso al_null(al_nth(2, AbiI2v)) andalso (al_nth(3, AbiI2v) =:= true) andalso (al_nth(1, AbiFbox) =:= 1) andalso al_null(al_nth(2, AbiFbox)) andalso (al_nth(3, AbiFbox) =:= true) andalso (al_nth(1, AbiRst) =:= 0) andalso al_null(al_nth(2, AbiRst)) andalso al_null(al_nth(3, AbiRst)) andalso (al_nth(1, AbiRsp) =:= 1) andalso al_null(al_nth(2, AbiRsp)) andalso al_null(al_nth(3, AbiRsp)) andalso (al_nth(1, AbiRdl) =:= 1) andalso al_null(al_nth(2, AbiRdl)) andalso al_null(al_nth(3, AbiRdl)) andalso (al_nth(1, AbiRmb) =:= 1) andalso al_null(al_nth(2, AbiRmb)) andalso (al_nth(3, AbiRmb) =:= true) andalso (al_nth(1, AbiPar) =:= 1) andalso al_null(al_nth(2, AbiPar)) andalso (al_nth(3, AbiPar) =:= true) andalso (al_nth(1, AbiFut) =:= 1) andalso al_null(al_nth(2, AbiFut)) andalso (al_nth(3, AbiFut) =:= true) andalso (al_nth(1, AbiFrc) =:= 1) andalso al_null(al_nth(2, AbiFrc)) andalso (al_nth(3, AbiFrc) =:= true) andalso (al_nth(1, AbiSpw) =:= 2) andalso al_null(al_nth(2, AbiSpw)) andalso (al_nth(3, AbiSpw) =:= true) andalso (al_nth(1, AbiSnd) =:= 2) andalso al_null(al_nth(2, AbiSnd)) andalso (al_nth(3, AbiSnd) =:= true) andalso (al_nth(1, AbiRcv) =:= 0) andalso al_null(al_nth(2, AbiRcv)) andalso (al_nth(3, AbiRcv) =:= true) andalso (al_nth(1, AbiRtm) =:= 1) andalso al_null(al_nth(2, AbiRtm)) andalso (al_nth(3, AbiRtm) =:= true) andalso (al_nth(1, AbiMon) =:= 1) andalso al_null(al_nth(2, AbiMon)) andalso (al_nth(3, AbiMon) =:= true) andalso (al_nth(1, AbiPmp) =:= 2) andalso al_null(al_nth(2, AbiPmp)) andalso (al_nth(3, AbiPmp) =:= true) andalso (al_nth(1, AbiPmv) =:= 2) andalso al_null(al_nth(2, AbiPmv)) andalso (al_nth(3, AbiPmv) =:= true) andalso (al_nth(1, AbiPfd) =:= 4) andalso al_null(al_nth(2, AbiPfd)) andalso (al_nth(3, AbiPfd) =:= true) andalso (al_nth(1, AbiHmc) =:= 2) andalso al_null(al_nth(2, AbiHmc)) andalso (al_nth(3, AbiHmc) =:= true) andalso (xa_be_x64_clo_lbl("__xa_b_car", HijackFm) =:= "rt_clo_car") andalso al_null(xa_be_x64_clo_lbl("__xa_b_bogus", HijackFm))),
    AirSrc = "(air-module be_x64_test\n              (data d_str string \"hello\")\n              (data d_big bigint 123456789012345678901234567890)\n              (data d_f64 f64 3.5)\n              (data d_pair pair (1 . 2))\n              (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) a)\n                  (l.store (type val) p (i 16) g)\n                  (= (pv val) (l.tag p (i 1)))\n                  (l.store.wb (type val) pv (i 7) b)\n                  (ret pv g)))\n              (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n                (attrs (effects div trap) (caps))\n                (block entry ((x i64) (y i64) (fx f64) (fy f64))\n                  (= ((s i64) (ovf b1)) (l.add.ovf x y))\n                  (= (q i64) (l.sdiv s y))\n                  (= (r i64) (l.srem x y))\n                  (= (sh i64) (l.shl q r))\n                  (= (rt i32) (l.trunc q))\n                  (= (r32 i32) (l.trunc r))\n                  (= (rr i32) (l.rotr32 rt r32))\n                  (= (pc i64) (l.popcnt sh))\n                  (= (lz i64) (l.clz pc))\n                  (= (tz i64) (l.ctz lz))\n                  (= (has_sse2 b1) (l.cpu.has (sym sse2)))\n                  (= (fz f64) (l.fadd fx fy))\n                  (= (fm f64) (l.fma fx fy fz))\n                  (= (fs f64) (l.fsqrt fm))\n                  (= (fc b1) (l.fcmp (sym ult) fx fs))\n                  (= (f32a f32) (l.cvt.f32.f64 fx))\n                  (= (f32b f32) (l.cvt.f32.f64 fy))\n                  (= (f32m f32) (l.fma f32a f32b f32a))\n                  (= (f32s f32) (l.fsqrt f32m))\n                  (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n                  (= (fc64 i64) (l.zext fc))\n                  (= (f32c64 i64) (l.zext f32c))\n                  (= (cboth i64) (l.or fc64 f32c64))\n                  (= (tzc i64) (l.add tz cboth))\n                  (= (rri i64) (l.zext rr))\n                  (= (tzi i64) (l.add tzc rri))\n                  (= (fi i64) (l.cvt.i64.f64 fm))\n                  (= (sel i64) (l.select ovf fi tzi))\n                  (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n                (block b0 ((v0 i64))\n                  (= (b0v i64) (l.add v0 (i 10)))\n                  (ret b0v))\n                (block b1 ((v1 i64))\n                  (= (b1v i64) (l.sub v1 (i 1)))\n                  (ret b1v))\n                (block bdef ((vd i64))\n                  (ret vd)))\n              (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n                (attrs (effects) (caps))\n                (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n                  (= (s89 f64) (l.fadd a8 a9))\n                  (= (s f64) (l.fadd a0 s89))\n                  (= (cinf val) (h.const (f inf)))\n                  (ret cinf s)))\n              (func simd_mem ((p ptr) (n i64)) -> (i64)\n                (attrs (effects read write alloc move hp sync) (caps))\n                (block entry ((p ptr) (n i64))\n                  (l.storex (type i64) p n (i 8) (i 0) (i 42))\n                  (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n                  (= (c1 i32) (l.trunc (i 1)))\n                  (= (c2 i32) (l.trunc (i 2)))\n                  (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n                  (= (cnil val) (h.const nil))\n                  (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n                  (= (dynt val) (l.tag dynp (i 1)))\n                  (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n                  (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n                  (= (vc (vec f64 2)) (v.fma va vb va))\n                  (v.store (type (vec f64 2)) dynp (i 0) vc)\n                  (= (rsum f64) (v.reduce vc))\n                  (= (c7 i32) (l.trunc (i 7)))\n                  (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n                  (= (vj (vec i32 4)) (v.add vi vi))\n                  (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n                  (= (msk i64) (v.movemask vceq))\n                  (= (ri i64) (l.cvt.i64.f64 rsum))\n                  (= (s1 i64) (l.add msk ri))\n                  (= (s2 i64) (l.add lv s1))\n                  (ret s2)))\n              (func arena_catch_mv ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps dyn))\n                (block entry ((x val) (n i64))\n                  (= cnil (h.const nil))\n                  (= ct (h.const t))\n                  (= csym (h.const (sym foo)))\n                  (= cstr (h.const \"hi\"))\n                  (= cs (h.const (data d_str)))\n                  (= cb (h.const (data d_big)))\n                  (= cf (h.const (data d_f64)))\n                  (= cp (h.const (data d_pair)))\n                  (= clo0 (h.clo.new (sym helper)))\n                  (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n                  (h.arena.enter)\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) r0)\n                  (l.store (type val) p (i 16) r1)\n                  (= (av val) (l.tag p (i 1)))\n                  (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n                  (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n                  (h.catch.enter (blk hblk))\n                  (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n                  (h.catch.exit)\n                  (ret cv))\n                (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n                  (ret hv0)))\n              (func tc_catch ((c val) (a0 val) (a1 val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync noreturn) (caps dyn))\n                (block entry ((c val) (a0 val) (a1 val))\n                  (= (x0 i64) (l.tc.load (type i64) (sym extra-argc)))\n                  (l.tc.store (sym mv-roots) (i 1) a0)\n                  (l.tc.store (type i64) (sym mv-count) x0)\n                  (h.catch.enter (blk hblk))\n                  (h.catch-ret a0 a1))\n                (block hblk ((hv0 val) (hv1 val)) (attrs handler)\n                  (tailcall.clo c hv0 hv1 c c c c c)))\n              (func tail_fp_target ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (= (s f64) (l.fadd a b))\n                  (ret s)))\n              (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (tailcall tail_fp_target b a)))\n              (func tail_leaf ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x y))\n                  (br c tblk fblk))\n                (block tblk ()\n                  (ret x))\n                (block fblk ()\n                  (ret y)))\n              (func self_gc ((x val)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((x val))\n                  (= (me val) (call.rt (sym rt_b_self)))\n                  (l.store.wb (type val) x (i 7) me)\n                  (ret x)))\n              (func m3_features ((x val) (y i64) (fx f64) (fy f64)) -> (val)\n                (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n                (block entry ((x val) (y i64) (fx f64) (fy f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n                  (l.store (type val) p1 (i 8) x)\n                  (l.store (type val) p1 (i 16) x)\n                  (= (t1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n                  (l.store (type val) p2 (i 8) t1)\n                  (l.store (type val) p2 (i 16) t1)\n                  (= (t2 val) (l.tag p2 (i 1)))\n                  (= (clo1 val) (h.clo.new (sym tail_leaf) t1 t2))\n                  (= (w1 i64) (l.shl y (i 3)))\n                  (= (v1 val) (l.fix.word w1) (attr tag0 t))\n                  (= ((s i64) (ovf b1)) (l.add.ovf y (i 1)))\n                  (br ovf (bovf s) (bfcmp s)))\n                (block bovf ((sv i64))\n                  (= (fv val) (l.fix.word sv))\n                  (ret fv))\n                (block bfcmp ((sv2 i64))\n                  (= (fc2 b1) (l.fcmp (sym oeq) fx fy))\n                  (br fc2 (bsw x) (bdef x)))\n                (block bsw ((k val))\n                  (switch k\n                    ((i 10) (barm0 k))\n                    ((i 11) (barm1 k))\n                    ((i 12) (barm0 k))\n                    ((i 13) (barm1 k))\n                    ((i 14) (barm0 k))\n                    (default (bdef k))))\n                (block barm0 ((a0 val))\n                  (ret a0))\n                (block barm1 ((a1 val))\n                  (ret a1))\n                (block bdef ((ad val))\n                  (ret ad))))",
    Pr = xa_air_parse_str(AirSrc),
    ParsedOk = al_car(Pr),
    ModIr = case al_truthy(ParsedOk) of
        true -> al_cdr(Pr);
        false -> nil
    end,
    FnLblMap = begin
        M = #{},
        M_1 = al_put(M, "helper", ["xfn_helper", "xclo_helper", 7]),
        M_2 = al_put(M_1, "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4]),
        M_3 = al_put(M_2, "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11]),
        M_4 = al_put(M_3, "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2]),
        M_5 = al_put(M_4, "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]),
        M_6 = al_put(M_5, "tc_catch", ["xfn_tc_catch", "xclo_tc_catch", 3]),
        M_7 = al_put(M_6, "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2]),
        M_8 = al_put(M_7, "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]),
        M_9 = al_put(M_8, "tail_leaf", ["xfn_tail_leaf", "xclo_tail_leaf", 2]),
        M_10 = al_put(M_9, "self_gc", ["xfn_self_gc", "xclo_self_gc", 1]),
        M_11 = al_put(M_10, "m3_features", ["xfn_m3_features", "xclo_m3_features", 4]),
        M_11
    end,
    Cmod0 = xa_cmod_new(),
    ResFull = case al_truthy(ParsedOk) of
        true -> xa_be_x64_compile_mod(ModIr, FnLblMap, Cmod0, nil);
        false -> xa_air_err("parse failed")
    end,
    ResFast = case al_truthy(ParsedOk) of
        true -> xa_be_x64_compile_mod(ModIr, FnLblMap, Cmod0, true);
        false -> xa_air_err("parse failed")
    end,
    FullOk = case (not al_truthy(xa_air_err_p(ResFull))) of true -> xa_be_x64_check_all_fns_ir(al_nth(0, al_cdr(ResFull)), xa_air_mod_funcs(ModIr)); false -> nil end,
    FastOk = case (not al_truthy(xa_air_err_p(ResFast))) of true -> xa_be_x64_check_all_fns_ir(al_nth(0, al_cdr(ResFast)), xa_air_mod_funcs(ModIr)); false -> nil end,
    M3Ir = case al_truthy(FullOk) of
        true -> al_car(lists:reverse(al_nth(0, al_cdr(ResFull))));
        false -> nil
    end,
    ArithIr = case al_truthy(FullOk) of
        true -> al_nth(1, al_nth(0, al_cdr(ResFull)));
        false -> nil
    end,
    SimdIr = case al_truthy(FullOk) of
        true -> al_nth(3, al_nth(0, al_cdr(ResFull)));
        false -> nil
    end,
    LeafIr = case al_truthy(FullOk) of
        true -> al_nth(8, al_nth(0, al_cdr(ResFull)));
        false -> nil
    end,
    SelfGcIr = case al_truthy(FullOk) of
        true -> al_nth(9, al_nth(0, al_cdr(ResFull)));
        false -> nil
    end,
    M3Checks = case al_truthy(FullOk) of true -> case al_truthy(xa_be_x64_ir_has_op_p(ArithIr, 161)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(ArithIr, 162)) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(ArithIr, 105))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(SimdIr, 110)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(SimdIr, 105)) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(LeafIr, 76))) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(LeafIr, 28))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(M3Ir, 44)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(M3Ir, 60)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(M3Ir, 68)) of true -> case al_truthy(xa_be_x64_ir_has_lbl_ref_p(M3Ir, "xpc_42_c")) of true -> xa_be_x64_ir_has_lbl_ref_p(M3Ir, "xpc_42_t"); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    PeepOk = case al_truthy(FullOk) of
        true ->
            P0 = xa_peephole_for_mod(al_car(al_nth(0, al_cdr(ResFull))), al_nth(1, al_cdr(ResFull))),
            ((is_list(P0) andalso P0 =/= []) andalso (al_car(P0) =:= [0, "xfn_helper"]));
        false -> nil
    end,
    VbSrc = "(air-module vb_mod\n              (func vb_test ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (w i64) (l.val.bits x))\n                  (= (y val) (l.fix.word w) (attr tag0 t))\n                  (ret y))))",
    VbPr = xa_air_parse_str(VbSrc),
    VbRes = case al_truthy(al_car(VbPr)) of
        true -> xa_be_x64_compile_fn(al_car(xa_air_mod_funcs(al_cdr(VbPr))), FnLblMap, #{}, Cmod0, nil);
        false -> xa_air_err("vb parse failed")
    end,
    VbOk = case (not al_truthy(xa_air_err_p(VbRes))) of true -> case al_truthy(al_car(xa_be_x64_check_ir(al_nth(0, al_cdr(VbRes)), nil, 0))) of true -> (not al_truthy(xa_be_x64_ir_has_op_p(al_nth(0, al_cdr(VbRes)), 31))); false -> nil end; false -> nil end,
    CsSrc = "(air-module cs_mod\n              (func cs_fn ((x val)) -> (val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (me val) (h.const nil))\n                  (= (p val) (call.rt (sym rt_b_cons) me x))\n                  (= (r val) (call.rt (sym rt_b_cons) p me))\n                  (ret r))))",
    CsPr = xa_air_parse_str(CsSrc),
    CsFn0 = case al_truthy(al_car(CsPr)) of
        true -> al_car(xa_air_mod_funcs(al_cdr(CsPr)));
        false -> nil
    end,
    CsBlk0 = case (CsFn0 =:= nil orelse CsFn0 =:= []) of
        true -> nil;
        false -> xa_air_v_blk_at(xa_air_fn_blocks(CsFn0), 0)
    end,
    CsInsts = case (CsBlk0 =:= nil orelse CsBlk0 =:= []) of
        true -> nil;
        false -> xa_air_list_to_vec([xa_air_mk_inst([["me", "val"]], "l.clo.self", nil, nil, nil, nil), xa_air_v_inst_at(xa_air_blk_insts(CsBlk0), 1), xa_air_v_inst_at(xa_air_blk_insts(CsBlk0), 2)])
    end,
    CsFn1 = case (CsFn0 =:= nil orelse CsFn0 =:= []) of
        true -> nil;
        false -> xa_air_mk_fn(xa_air_fn_name(CsFn0), xa_air_fn_params(CsFn0), xa_air_fn_rets(CsFn0), xa_air_fn_effects(CsFn0), xa_air_fn_caps(CsFn0), xa_air_list_to_vec([xa_air_mk_blk(0, "entry", xa_air_blk_params(CsBlk0), CsInsts, xa_air_blk_term(CsBlk0), xa_air_blk_attrs(CsBlk0))]), xa_air_fn_valtbl(CsFn0), xa_air_fn_valord(CsFn0), xa_air_fn_blkidx(CsFn0), xa_air_fn_attrs(CsFn0))
    end,
    CsResFull = case (CsFn1 =:= nil orelse CsFn1 =:= []) of
        true -> xa_air_err("cs parse");
        false -> xa_be_x64_compile_fn(CsFn1, FnLblMap, #{}, Cmod0, nil)
    end,
    CsResFast = case (CsFn1 =:= nil orelse CsFn1 =:= []) of
        true -> xa_air_err("cs parse");
        false -> xa_be_x64_compile_fn(CsFn1, FnLblMap, #{}, Cmod0, true)
    end,
    CsOk = case (not al_truthy(xa_air_err_p(CsResFull))) of true -> case (not al_truthy(xa_air_err_p(CsResFast))) of true -> case al_truthy(xa_be_x64_ir_has_pushi_p(al_nth(0, al_cdr(CsResFull)))) of true -> case al_truthy(xa_be_x64_ir_has_pushi_p(al_nth(0, al_cdr(CsResFast)))) of true -> case al_truthy(xa_be_x64_ir_has_r10_copy_p(al_nth(0, al_cdr(CsResFull)))) of true -> xa_be_x64_ir_has_r10_copy_p(al_nth(0, al_cdr(CsResFast))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    ParCmod = make_xa_cmod(xa_cmod_xcmcode(Cmod0), xa_cmod_xcmcold(Cmod0), xa_cmod_xcmid(Cmod0), xa_cmod_xcmfuns(Cmod0), xa_cmod_xcmfunord(Cmod0), xa_cmod_xcmglobs(Cmod0), xa_cmod_xcmglobord(Cmod0), xa_cmod_xcmtops(Cmod0), xa_cmod_xcmlams(Cmod0), xa_cmod_xcmsyms(Cmod0), xa_cmod_xcmsymord(Cmod0), xa_cmod_xcmstrs(Cmod0), xa_cmod_xcmstrord(Cmod0), xa_cmod_xcmbigs(Cmod0), xa_cmod_xcmbigord(Cmod0), xa_cmod_xcmquos(Cmod0), xa_cmod_xcmdata(Cmod0), xa_cmod_xcminline(Cmod0), xa_cmod_xcmlocals(Cmod0), xa_cmod_xcmexports(Cmod0), xa_cmod_xcmfixparams(Cmod0), xa_cmod_xcmprof(Cmod0), "_p2_", xa_cmod_xcmpure(Cmod0), xa_cmod_xcmo2(Cmod0)),
    ParLblOk = (al_car(xa_be_x64_new_data_lbl("xjtbl_", [nil, nil, ParCmod])) =:= "_p2_xjtbl_1"),
    NegChk = xa_be_x64_check_ir([[0, "xfn_bad"], [21]], true, 2),
    NegOk = al_null(al_car(NegChk)),
    H2Src = "(air-module h2_mod\n              (func h2_fn ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.const 576460752303423488))\n                  (= (w i64) (l.val.bits c))\n                  (= (s i64) (l.shl (i 1) w))\n                  (= (r i64) (l.rotr32 (i 305419896) w))\n                  (= (sm i64) (l.add s r))\n                  (= (sh i64) (l.shl sm (i 3)))\n                  (= (out val) (l.fix.word sh) (attr tag0 t))\n                  (ret out))))",
    H2Pr = xa_air_parse_str(H2Src),
    H2Opt = case al_truthy(al_car(H2Pr)) of
        true -> xa_air_opt_l_fn(al_car(xa_air_mod_funcs(al_cdr(H2Pr))));
        false -> nil
    end,
    H2Res = case (H2Opt =:= nil orelse H2Opt =:= []) of
        true -> xa_air_err("h2 parse failed");
        false -> xa_be_x64_compile_fn(H2Opt, FnLblMap, #{}, Cmod0, nil)
    end,
    H2Ok = case (not al_truthy(xa_air_err_p(H2Res))) of true -> al_car(xa_be_x64_check_ir(al_nth(0, al_cdr(H2Res)), nil, 0)); false -> nil end,
    SelfCountedOk = case al_truthy(FullOk) of true -> xa_be_x64_ir_has_pushi_p(SelfGcIr); false -> nil end,
    PrivSrc = "(air-module priv_mod\n              (attrs privileged)\n              (func rt_priv_test ((x i64)) -> (val)\n                (attrs (effects read hp) noguard (entry \"rt_alias_test\"))\n                (block entry ((x i64))\n                  (= (hp i64) (l.hp.get))\n                  (= (hl i64) (l.hl.get))\n                  (= (fp i64) (l.fp.get))\n                  (= (p0 ptr) (l.i64.to.ptr hp))\n                  (= (p1 ptr) (l.ptr.add p0 (i 16)))\n                  (= (p2 ptr) (l.ptr.add p1 x))\n                  (= (a0 i64) (l.ptr.to.i64 p2))\n                  (= (sa i64) (l.sym.addr (sym rt_val_t)))\n                  (= (sum0 i64) (l.add a0 hl))\n                  (= (sum1 i64) (l.add sum0 fp))\n                  (= (sum2 i64) (l.add sum1 sa))\n                  (l.hp.set hp)\n                  (l.hl.set hl)\n                  (= (out val) (l.val.from.i64 sum2))\n                  (ret out))))",
    PrivPr = xa_air_parse_str(PrivSrc),
    PrivMod = case al_truthy(al_car(PrivPr)) of
        true -> al_cdr(PrivPr);
        false -> nil
    end,
    PrivNoprivErr = case (PrivMod =:= nil orelse PrivMod =:= []) of
        true -> nil;
        false -> xa_air_err_p(xa_be_x64_compile_mod(PrivMod, FnLblMap, Cmod0, nil))
    end,
    PrivResFull = case (PrivMod =:= nil orelse PrivMod =:= []) of
        true -> xa_air_err("priv parse");
        false -> xa_be_x64_compile_mod_opts(PrivMod, FnLblMap, Cmod0, nil, true)
    end,
    PrivResFast = case (PrivMod =:= nil orelse PrivMod =:= []) of
        true -> xa_air_err("priv parse");
        false -> xa_be_x64_compile_mod_opts(PrivMod, FnLblMap, Cmod0, true, true)
    end,
    PrivIrFull = case al_truthy(xa_air_err_p(PrivResFull)) of
        true -> nil;
        false -> al_car(al_nth(0, al_cdr(PrivResFull)))
    end,
    PrivIrFast = case al_truthy(xa_air_err_p(PrivResFast)) of
        true -> nil;
        false -> al_car(al_nth(0, al_cdr(PrivResFast)))
    end,
    PrivOk = case (not (PrivMod =:= nil orelse PrivMod =:= [])) of true -> case al_truthy(PrivNoprivErr) of true -> case (not al_truthy(xa_air_err_p(PrivResFull))) of true -> case (not al_truthy(xa_air_err_p(PrivResFast))) of true -> case al_truthy(xa_be_x64_ir_has_lbl_def_p(PrivIrFull, "xfn_rt_priv_test")) of true -> case al_truthy(xa_be_x64_ir_has_lbl_def_p(PrivIrFull, "rt_alias_test")) of true -> case al_truthy(xa_be_x64_ir_has_lbl_def_p(PrivIrFast, "xfn_rt_priv_test")) of true -> case al_truthy(xa_be_x64_ir_has_lbl_def_p(PrivIrFast, "rt_alias_test")) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(PrivIrFull, 70))) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(PrivIrFast, 70))) of true -> case al_truthy(xa_be_x64_ir_has_lbl_ref_p(PrivIrFull, "rt_val_t")) of true -> case al_truthy(xa_be_x64_ir_has_lbl_ref_p(PrivIrFast, "rt_val_t")) of true -> case (al_truthy(xa_be_x64_ir_has_op_p(PrivIrFull, 11)) orelse al_truthy(xa_be_x64_ir_has_op_p(PrivIrFull, 14))) of true -> case (al_truthy(xa_be_x64_ir_has_op_p(PrivIrFast, 11)) orelse al_truthy(xa_be_x64_ir_has_op_p(PrivIrFast, 14))) of true -> case (al_truthy(xa_be_x64_ir_has_op_p(PrivIrFull, 23)) orelse al_truthy(xa_be_x64_ir_has_op_p(PrivIrFull, 148))) of true -> case (al_truthy(xa_be_x64_ir_has_op_p(PrivIrFast, 23)) orelse al_truthy(xa_be_x64_ir_has_op_p(PrivIrFast, 148))) of true -> case al_truthy(xa_be_x64_ir_has_mov_reg_p(PrivIrFull, 12)) of true -> case al_truthy(xa_be_x64_ir_has_mov_reg_p(PrivIrFast, 12)) of true -> case al_truthy(xa_be_x64_ir_has_mov_reg_p(PrivIrFull, 13)) of true -> case al_truthy(xa_be_x64_ir_has_mov_reg_p(PrivIrFast, 13)) of true -> case al_truthy(xa_be_x64_ir_has_src_reg_p(PrivIrFull, 5)) of true -> case al_truthy(xa_be_x64_ir_has_src_reg_p(PrivIrFast, 5)) of true -> case al_truthy(al_car(xa_be_x64_check_ir_opts(PrivIrFull, nil, 0, true))) of true -> al_car(xa_be_x64_check_ir_opts(PrivIrFast, nil, 0, true)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    M4bSysOk = ((xa_be_x64_sys_num("fchmod") =:= 91) andalso (xa_be_x64_sys_num("prctl") =:= 157) andalso (xa_be_x64_sys_num("accept4") =:= 288) andalso (xa_be_x64_sys_num("prlimit64") =:= 302) andalso (xa_be_x64_sys_num("seccomp") =:= 317) andalso (xa_be_x64_sys_num("statx") =:= 332) andalso (xa_be_x64_sys_num("close_range") =:= 436)),
    M4bSrc = "(air-module m4b_x64_mod (attrs privileged)\n              (func m4b_alloca_only ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 7))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_only ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))",
    M4bPr = xa_air_parse_str(M4bSrc),
    M4bMod = case al_truthy(al_car(M4bPr)) of
        true -> al_cdr(M4bPr);
        false -> nil
    end,
    M4bRes = case (M4bMod =:= nil orelse M4bMod =:= []) of
        true -> xa_air_err("m4b parse");
        false -> xa_be_x64_compile_mod_opts(M4bMod, FnLblMap, Cmod0, nil, true)
    end,
    M4bIrs = case al_truthy(xa_air_err_p(M4bRes)) of
        true -> nil;
        false -> al_nth(0, al_cdr(M4bRes))
    end,
    M4bAlIr = case (M4bIrs =:= nil orelse M4bIrs =:= []) of
        true -> nil;
        false -> al_nth(0, M4bIrs)
    end,
    M4bFlIr = case (M4bIrs =:= nil orelse M4bIrs =:= []) of
        true -> nil;
        false -> al_nth(1, M4bIrs)
    end,
    M4bSyIr = case (M4bIrs =:= nil orelse M4bIrs =:= []) of
        true -> nil;
        false -> al_nth(2, M4bIrs)
    end,
    M4bOk = case al_truthy(M4bSysOk) of true -> case (not (M4bMod =:= nil orelse M4bMod =:= [])) of true -> case (not al_truthy(xa_air_err_p(M4bRes))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(M4bAlIr, 18)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(M4bAlIr, 14)) of true -> case al_truthy(al_car(xa_be_x64_check_ir_opts(M4bAlIr, nil, 0, true))) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(M4bFlIr, 18))) of true -> case al_truthy(al_car(xa_be_x64_check_ir_opts(M4bFlIr, nil, 0, true))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(M4bSyIr, 53)) of true -> al_car(xa_be_x64_check_ir_opts(M4bSyIr, nil, 0, true)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    ShFr = al_vec(['x64-frame', nil, nil, 0, 0, 0, 0, nil, nil, #{}, -16, -24, -32, -40, 48, 48, #{}, nil, #{}, nil, 0, 0, #{}, 0, 0, #{}]),
    ShVm = al_put(al_put(#{}, "b", 1), "a", 0),
    ShLm = al_put(al_put(#{}, 1, "rax"), 0, "rcx"),
    ShIr = lists:reverse(al_nth(0, xa_be_x64_emit_shift(57, 57, "shl", "i64", [gpr | 0], [var, "a"], [var, "b"], ShLm, ShVm, ShFr, #{}, [nil, nil, Cmod0]))),
    ShOk = case al_truthy(xa_be_x64_ir_has_exact_op_p(ShIr, [1, 11, 0])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(ShIr, [1, 0, 1])) of true -> xa_be_x64_ir_has_exact_op_p(ShIr, [1, 1, 11]); false -> nil end; false -> nil end,
    LimOk = case al_truthy(xa_be_x64_mv_off_ok_p(7)) of true -> case (not al_truthy(xa_be_x64_mv_off_ok_p(8))) of true -> case al_truthy(xa_be_x64_fp_ret_count_ok_p(8)) of true -> case (not al_truthy(xa_be_x64_fp_ret_count_ok_p(9))) of true -> case al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, gpr)) of true -> case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(1024, gpr))) of true -> case al_truthy(xa_be_x64_extra_arg_slot_ok_p(1022, simd)) of true -> (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, simd))); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    SxVm = al_put(al_put(al_put(al_put(al_put(al_put(al_put(#{}, "r12", 6), "sp", 5), "r13", 4), "bp", 3), "v", 2), "i", 1), "b", 0),
    SxLm = al_put(al_put(al_put(al_put(al_put(al_put(al_put(#{}, 6, "r12"), 5, "rsp"), 4, "r13"), 3, "rbp"), 2, "rdx"), 1, "rcx"), 0, "rax"),
    SxL64 = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0]], "i64", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxL32 = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i32"], [var, "b"], [var, "i"], ['imm-i', 4], ['imm-i', 0]], "i32", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxL8 = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i8"], [var, "b"], [var, "i"], ['imm-i', 1], ['imm-i', 0]], "i8", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxS64 = lists:reverse(al_nth(0, xa_be_x64_emit_storex([['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0], [var, "v"]], #{}, SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxS32 = lists:reverse(al_nth(0, xa_be_x64_emit_storex([['imm-type', "i32"], [var, "b"], [var, "i"], ['imm-i', 4], ['imm-i', 0], [var, "v"]], #{}, SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxS8 = lists:reverse(al_nth(0, xa_be_x64_emit_storex([['imm-type', "i8"], [var, "b"], [var, "i"], ['imm-i', 1], ['imm-i', 0], [var, "v"]], #{}, SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxRbp = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "bp"], [var, "i"], ['imm-i', 8], ['imm-i', 0]], "i64", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxR13 = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "r13"], [var, "i"], ['imm-i', 8], ['imm-i', 0]], "i64", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxRsp = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "sp"], ['imm-i', 8], ['imm-i', 0]], "i64", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxR12 = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "r12"], ['imm-i', 8], ['imm-i', 0]], "i64", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxD16 = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 16]], "i64", SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxSd16 = lists:reverse(al_nth(0, xa_be_x64_emit_storex([['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 16], [var, "v"]], #{}, SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SxOk = case al_truthy(xa_be_x64_ir_has_exact_op_p(SxL64, [44, 2, 0, 1])) of true -> case (xa_list_len(SxL64) =:= 1) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxL32, [120, 2, 0, 1])) of true -> case (xa_be_x64_ir_count_op(SxL32, 34, 0) =:= 0) of true -> case (xa_be_x64_ir_count_op(SxL32, 36, 0) =:= 0) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxL8, [40, 2, 0, 1])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxS64, [45, 0, 1, 2])) of true -> case (xa_list_len(SxS64) =:= 1) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxS32, [43, 0, 1, 2])) of true -> case (xa_list_len(SxS32) =:= 1) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxS8, [41, 0, 1, 2])) of true -> case (xa_list_len(SxS8) =:= 1) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxRbp, [44, 2, 5, 1])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxR13, [44, 2, 13, 1])) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(SxRsp, 44))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(SxRsp, 34)) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(SxR12, 44))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(SxR12, 34)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxD16, [44, 2, 0, 1, 16])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxSd16, [45, 0, 1, 2, 16])) of true -> case al_truthy(al_car(xa_be_x64_check_ir_opts([[0, "xfn_sx"] | xa_append_fast(SxRbp, [[21]])], nil, 0, true))) of true -> al_car(xa_be_x64_check_ir_opts([[0, "xfn_sx"] | xa_append_fast(SxR13, [[21]])], nil, 0, true)); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    R3NogcOk = (al_null(al_nth(3, xa_be_x64_rt_abi("rt_b_lt"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_b_gt"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_b_le"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_b_ge"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_b_num_eq"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_b_nth"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_f64_both"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_big_cmp_abs"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_el_core"))) andalso al_null(al_nth(3, xa_be_x64_rt_abi("rt_ryu_ent_mv"))) andalso (al_nth(3, xa_be_x64_rt_abi("rt_b_int")) =:= true) andalso (al_nth(3, xa_be_x64_rt_abi("rt_b_f64_to_int")) =:= true) andalso (al_nth(3, xa_be_x64_rt_abi("rt_b_string_to_number")) =:= true) andalso (al_nth(3, xa_be_x64_rt_abi("rt_b_string_ref")) =:= true) andalso (al_nth(3, xa_be_x64_rt_abi("rt_b_elt")) =:= true)),
    R3Src = "(air-module r3_mod\n              (func r3_clz_leaf ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (z i64) (l.clz x))\n                  (ret z)))\n              (func r3_sel_leaf ((c b1) (a i64) (b i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((c b1) (a i64) (b i64))\n                  (= (s i64) (l.select c a b))\n                  (ret s)))\n              (func r3_load_leaf ((p ptr)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((p ptr))\n                  (= (v i64) (l.load (type i64) p (i 8)))\n                  (= (w i64) (l.shl v (i 2)))\n                  (ret w)))\n              (func r3_bswap_fallback ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (y i64) (l.bswap x))\n                  (ret y)))\n              (func r3_mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memset d (i 65) n)\n                  (l.memcpy d s n)\n                  (ret n))))",
    R3Pr = xa_air_parse_str(R3Src),
    R3Mod = case al_truthy(al_car(R3Pr)) of
        true -> al_cdr(R3Pr);
        false -> nil
    end,
    R3FnMap = begin
        M_12 = #{},
        M_13 = al_put(M_12, "r3_clz_leaf", ["xfn_r3_clz", "xclo_r3_clz", 1]),
        M_14 = al_put(M_13, "r3_sel_leaf", ["xfn_r3_sel", "xclo_r3_sel", 3]),
        M_15 = al_put(M_14, "r3_load_leaf", ["xfn_r3_load", "xclo_r3_load", 1]),
        M_16 = al_put(M_15, "r3_bswap_fallback", ["xfn_r3_bswap", "xclo_r3_bswap", 1]),
        M_17 = al_put(M_16, "r3_mem_ops", ["xfn_r3_mem", "xclo_r3_mem", 3]),
        M_17
    end,
    R3Res = case (R3Mod =:= nil orelse R3Mod =:= []) of
        true -> xa_air_err("r3 parse");
        false -> xa_be_x64_compile_mod(R3Mod, R3FnMap, Cmod0, nil)
    end,
    R3Irs = case al_truthy(xa_air_err_p(R3Res)) of
        true -> nil;
        false -> al_nth(0, al_cdr(R3Res))
    end,
    R3ClzIr = case (R3Irs =:= nil orelse R3Irs =:= []) of
        true -> nil;
        false -> al_nth(0, R3Irs)
    end,
    R3SelIr = case (R3Irs =:= nil orelse R3Irs =:= []) of
        true -> nil;
        false -> al_nth(1, R3Irs)
    end,
    R3LoadIr = case (R3Irs =:= nil orelse R3Irs =:= []) of
        true -> nil;
        false -> al_nth(2, R3Irs)
    end,
    R3BswIr = case (R3Irs =:= nil orelse R3Irs =:= []) of
        true -> nil;
        false -> al_nth(3, R3Irs)
    end,
    R3MemIr = case (R3Irs =:= nil orelse R3Irs =:= []) of
        true -> nil;
        false -> al_nth(4, R3Irs)
    end,
    SelVm = al_put(al_put(al_put(#{}, "f", 2), "t", 1), "c", 0),
    SelLmC = al_put(al_put(al_put(#{}, 2, "rdx"), 1, "rcx"), 0, "rax"),
    SelCAlias = lists:reverse(al_nth(0, xa_be_x64_emit_select([gpr | 0], [var, "c"], [var, "t"], ['imm-i', 9], SelLmC, SelVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SelTAlias = lists:reverse(al_nth(0, xa_be_x64_emit_select([gpr | 1], [var, "c"], [var, "t"], ['imm-i', 9], SelLmC, SelVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SelFAlias = lists:reverse(al_nth(0, xa_be_x64_emit_select([gpr | 2], [var, "c"], ['imm-i', 4], [var, "f"], SelLmC, SelVm, ShFr, #{}, [nil, nil, Cmod0]))),
    SelStrC = lists:reverse(al_nth(0, xa_be_x64_emit_select([gpr | 0], [var, "c"], ['imm-str', "hi"], ['imm-nil'], SelLmC, SelVm, ShFr, #{}, [nil, nil, Cmod0]))),
    ClzAlias = lists:reverse(al_nth(0, xa_be_x64_emit_clz_clean([gpr | 0], [var, "c"], SelLmC, SelVm, ShFr, #{}, [nil, nil, Cmod0]))),
    R3Ok = case al_truthy(R3NogcOk) of true -> case (not (R3Mod =:= nil orelse R3Mod =:= [])) of true -> case (not al_truthy(xa_air_err_p(R3Res))) of true -> case al_truthy(xa_be_x64_check_all_fns_ir(R3Irs, xa_air_mod_funcs(R3Mod))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3ClzIr, 139)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3ClzIr, 33)) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R3ClzIr, 18))) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(ClzAlias, [1, 11, 0])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(ClzAlias, [139, 0, 11])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R3MemIr, [4, 0, 72340172838076673])) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3MemIr, 37)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R3MemIr, [3, 7, 0, 0])) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3MemIr, 39)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3MemIr, 55)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3MemIr, 54)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3SelIr, 76)) of true -> case (xa_be_x64_ir_count_op(R3SelIr, 5, 0) =:= 1) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R3SelIr, 7))) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R3SelIr, 18))) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SelCAlias, [28, 0, 0])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SelCAlias, [76, "ne", 0, 1])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SelTAlias, [76, "e", 1, 11])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SelFAlias, [76, "ne", 2, 11])) of true -> case al_truthy(xa_be_x64_ir_has_op_p(SelStrC, 5)) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R3LoadIr, 18))) of true -> xa_be_x64_ir_has_op_p(R3BswIr, 18); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    R4eSrc = "(air-module r4e_mod\n              (func r4e_mcp_imm ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 15))\n                  (ret (i 15))))\n              (func r4e_call_clo_fast ((c val) (a val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                (block entry ((c val) (a val))\n                  (= (r val) (call.clo c c a))\n                  (ret r))))",
    R4ePr = xa_air_parse_str(R4eSrc),
    R4eMod = case al_truthy(al_car(R4ePr)) of
        true -> al_cdr(R4ePr);
        false -> nil
    end,
    R4eRes = case (R4eMod =:= nil orelse R4eMod =:= []) of
        true -> xa_air_err("r4e parse");
        false -> xa_be_x64_compile_mod(R4eMod, #{}, Cmod0, nil)
    end,
    R4eIrs = case al_truthy(xa_air_err_p(R4eRes)) of
        true -> nil;
        false -> al_nth(0, al_cdr(R4eRes))
    end,
    R4eMcpIr = case (R4eIrs =:= nil orelse R4eIrs =:= []) of
        true -> nil;
        false -> al_nth(0, R4eIrs)
    end,
    R4eCloIr = case (R4eIrs =:= nil orelse R4eIrs =:= []) of
        true -> nil;
        false -> al_nth(1, R4eIrs)
    end,
    R4eOk = case (not (R4eMod =:= nil orelse R4eMod =:= [])) of true -> case (not al_truthy(xa_air_err_p(R4eRes))) of true -> case al_truthy(xa_be_x64_check_all_fns_ir(R4eIrs, xa_air_mod_funcs(R4eMod))) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 55))) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 54))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 2)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 3)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 135)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 136)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 38)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R4eMcpIr, 39)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R3MemIr, [10, 1, 64])) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R3MemIr, 38)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R4eCloIr, [59, 11])) of true -> xa_be_x64_ir_has_exact_op_p(R4eCloIr, [9, "rt_call_clo"]); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    AbiF64str = xa_be_x64_rt_abi("rt_f64_to_str_raw"),
    R5Src = "(air-module r5_mod\n              (func r5_ops ((p ptr) (x i64) (y i64)) -> (i64)\n                (attrs (effects read write div) (caps))\n                (block entry ((p ptr) (x i64) (y i64))\n                  (l.store (type i64) p (i 8) (i 0))\n                  (= (w16 i16) (l.load (type i16) p (i 16)))\n                  (l.store (type i16) p (i 16) w16)\n                  (= (w32 i32) (l.trunc x))\n                  (= (w32e i64) (l.sext w32))\n                  (= (m5 i64) (l.mul x (i 5)))\n                  (= (a3 i64) (l.add y w32e))\n                  (= (negp b1) (l.lt x (i 0)))\n                  (= (neg64 i64) (l.zext negp))\n                  (= (s0 i64) (l.add m5 a3))\n                  (= (s1 i64) (l.add s0 neg64))\n                  (jump (loop_hdr s1)))\n                (block loop_hdr ((k i64)) (attrs loop-header)\n                  (= (k1 i64) (l.sub k (i 1)))\n                  (= (done b1) (l.eq k1 (i 0)))\n                  (br done (exit_b k1) (loop_hdr k1)))\n                (block exit_b ((res i64))\n                  (ret res)))\n              (func r5_f64_str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1))))",
    R5Pr = xa_air_parse_str(R5Src),
    R5Mod = case al_truthy(al_car(R5Pr)) of
        true -> al_cdr(R5Pr);
        false -> nil
    end,
    R5Res = case (R5Mod =:= nil orelse R5Mod =:= []) of
        true -> xa_air_err("r5 parse");
        false -> xa_be_x64_compile_mod(R5Mod, #{}, Cmod0, nil)
    end,
    R5Irs = case al_truthy(xa_air_err_p(R5Res)) of
        true -> nil;
        false -> al_nth(0, al_cdr(R5Res))
    end,
    R5OpsIr = case (R5Irs =:= nil orelse R5Irs =:= []) of
        true -> nil;
        false -> al_nth(0, R5Irs)
    end,
    R5F64Ir = case (R5Irs =:= nil orelse R5Irs =:= []) of
        true -> nil;
        false -> al_nth(1, R5Irs)
    end,
    R5CrIr = case (R5Irs =:= nil orelse R5Irs =:= []) of
        true -> nil;
        false -> al_nth(2, R5Irs)
    end,
    TcAuwIdx = xa_be_x64_ir_index_exact(R5CrIr, [9, "rt_arena_unwind_to"], 0),
    TcMvcIdx = xa_be_x64_ir_index_exact(R5CrIr, [71, 216, 11], 0),
    TcMvmIdx = xa_be_x64_ir_index_exact(R5CrIr, [71, 224, 10], 0),
    WbOnlyPr = xa_air_parse_str("(air-module wb_only_x64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))"),
    WbOnlyRefs = case al_truthy(al_car(WbOnlyPr)) of
        true -> xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(al_cdr(WbOnlyPr)), nil);
        false -> nil
    end,
    R5Cmp0 = lists:reverse(al_nth(0, xa_be_x64_emit_cmp_b1("l", [gpr | 0], [var, "b"], ['imm-i', 0], SxLm, SxVm, ShFr, #{}, [nil, nil, Cmod0]))),
    R5Ok = case (al_nth(1, AbiF64str) =:= 1) of true -> case al_null(al_nth(2, AbiF64str)) of true -> case (al_nth(3, AbiF64str) =:= true) of true -> case (not (R5Mod =:= nil orelse R5Mod =:= [])) of true -> case (not al_truthy(xa_air_err_p(R5Res))) of true -> case al_truthy(xa_be_x64_check_all_fns_ir(R5Irs, xa_air_mod_funcs(R5Mod))) of true -> case (TcAuwIdx >= 0) of true -> case (TcAuwIdx < TcMvcIdx) of true -> case (TcAuwIdx < TcMvmIdx) of true -> case al_truthy(xa_air_rt_in_list_p("rt_rem_slot", WbOnlyRefs)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R5Cmp0, [28, 0, 0])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R5Cmp0, [140, "s", 0])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R5Cmp0, [141, 0])) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 140)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 141)) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 31))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 142)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 143)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 144)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 145)) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 148)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R5OpsIr, [150, 224, 0])) of true -> case al_truthy(xa_be_x64_ir_has_op_p(R5OpsIr, 51)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(R5F64Ir, [9, "rt_f64_to_str_raw"])) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(R5F64Ir, 80))) of true -> xa_be_x64_ir_has_exact_op_p(R5F64Ir, [150, 224, 0]); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    BjPr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))"),
    BjMod = case al_truthy(al_car(BjPr)) of
        true -> al_cdr(BjPr);
        false -> error(("bj parse: " ++ al_cdr(BjPr)))
    end,
    BjFmap = al_put(#{}, "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2]),
    BjRes = xa_be_x64_compile_mod_opts(BjMod, BjFmap, Cmod0, nil, true),
    BjIr = case al_truthy(xa_air_err_p(BjRes)) of
        true -> nil;
        false -> al_nth(0, al_nth(0, al_cdr(BjRes)))
    end,
    BiAndOk = al_null(xa_be_x64_and_test_info(xa_air_mk_inst([["t", "i64"]], "l.and", [[var, "x"], ['imm-i', 7]], nil, nil, nil), xa_air_mk_inst([["c", "b1"]], "l.eq", [[var, "t"], ['imm-i', -9223372036854775808]], nil, nil, nil), al_put(#{}, "t", 1), #{}, #{}, nil)),
    BiBjOk = al_null(xa_be_x64_bool_join_info(['air-blk', 1, "j", [["p", "i64", nil]], xa_air_list_to_vec([xa_air_mk_inst([["q", "b1"]], "l.eq", [[var, "p"], ['imm-i', -9223372036854775808]], nil, nil, nil)]), xa_air_mk_term(br, [[var, "q"], ['blk-ref', "t", nil], ['blk-ref', "f", nil]], nil, nil), nil], 1, al_put(al_put(#{}, "q", 1), "p", 1))),
    FlPeep = xa_be_x64_peep_run([[23, 0, 1], [28, 0, 0], [5, "e", 10], [10, 3, 0], [0, 10], [76, "o", 2, 1]], [al_put(#{}, 10, true) | #{}], -1000000000, true, nil, nil, nil, nil, nil),
    LiveFlags = [[22, 2, 3], [4, 8, 0], [7, 10], [0, 9], [21], [0, 10], [76, "b", 8, 9]],
    ZeroLive = xa_be_x64_peep_run(LiveFlags, xa_be_x64_peep_label_info(LiveFlags, #{}, #{}), -1000000000, nil, nil, nil, nil, nil, nil),
    JumpDead = [[4, 8, 0], [7, 10], [0, 9], [21], [0, 10], [22, 2, 3], [21]],
    ZeroJump = xa_be_x64_peep_run(JumpDead, xa_be_x64_peep_label_info(JumpDead, #{}, #{}), -1000000000, nil, nil, nil, nil, nil, nil),
    ZeroDead = xa_be_x64_peep_run([[4, 8, 0], [1, 3, 2], [28, 8, 8], [21]], [#{} | #{}], -1000000000, nil, nil, nil, nil, nil, nil),
    RemovedSink = [[10, 7, 0], [4, 11, 0], [1, 8, 9], [1, 10, 12], [32, 6, 0], [5, "e", 9], [4, 0, 7], [0, 9], [21]],
    ZeroThroughO2 = xa_peephole_o2(xa_be_x64_peep_run(RemovedSink, xa_be_x64_peep_label_info(RemovedSink, #{}, #{}), -1000000000, nil, nil, nil, nil, nil, nil)),
    TestAfterNop = [[32, 6, 0], [28, 6, 6], [21]],
    TestThroughO2 = xa_peephole_o2(xa_be_x64_peep_run(TestAfterNop, [#{} | #{}], -1000000000, nil, nil, nil, nil, nil, nil)),
    LeaCopy = xa_be_x64_peep_run([[14, 11, 2, 8], [1, 2, 11], [14, 11, 2, 8], [21]], [#{} | #{}], -1000000000, nil, nil, nil, nil, nil, nil),
    LeaLive = [[14, 11, 2, 8], [1, 2, 11], [14, 11, 11, 8], [21]],
    PInv = xa_be_x64_peep_run([[5, "e", 10], [7, 20], [51], [0, 9], [0, 10], [7, 11], [0, 11], [0, 20]], [al_put(al_put(al_put(#{}, 20, true), 11, true), 10, true) | #{}], -1000000000, true, nil, nil, nil, nil, nil),
    PDmv = xa_be_x64_peep_run([[1, 3, 11], [1, 3, 10], [4, 1, 0], [51], [0, 10], [14, 2, 3, 8], [22, 2, 1]], [al_put(#{}, 10, true) | #{}], -1000000000, true, nil, nil, nil, nil, nil),
    PAdd = xa_be_x64_peep_run([[11, 0, 16], [11, 0, 7], [1, 1, 3], [12, 1, 5], [2, 1, 1, 16], [21]], [#{} | #{}], -1000000000, true, nil, nil, nil, nil, nil),
    SxSpVm = al_put(al_put(al_put(#{}, "v", 2), "i", 1), "b", 0),
    SxSpLm = al_put(al_put(al_put(#{}, 2, "rdx"), 1, ['raw-slot', 0]), 0, "rax"),
    SxSpFr = al_vec(['x64-frame', nil, nil, 0, 0, 0, 0, nil, nil, al_put(#{}, 0, -16), -32, -48, -64, -80, 96, 96, #{}, nil, #{}, nil, 0, 0, #{}, 0, 0, #{}]),
    SxSpSt = lists:reverse(al_nth(0, xa_be_x64_emit_storex([['imm-type', "i32"], [var, "b"], [var, "i"], ['imm-i', 4], ['imm-i', 16], [var, "v"]], #{}, SxSpLm, SxSpVm, SxSpFr, #{}, [nil, nil, Cmod0]))),
    SxSpLd = lists:reverse(al_nth(0, xa_be_x64_emit_loadx([gpr | 2], [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 16]], "i64", SxSpLm, SxSpVm, SxSpFr, #{}, [nil, nil, Cmod0]))),
    AdvOk = case (not al_truthy(xa_air_err_p(BjRes))) of true -> case al_truthy(xa_be_x64_ir_has_op_p(BjIr, 140)) of true -> case al_truthy(BiAndOk) of true -> case al_truthy(BiBjOk) of true -> case (ZeroLive =:= LiveFlags) of true -> case (ZeroJump =:= [[163, 8, 8] | al_cdr(JumpDead)]) of true -> case (ZeroDead =:= [[163, 8, 8], [1, 3, 2], [28, 8, 8], [21]]) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(ZeroThroughO2, [4, 11, 0])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(TestThroughO2, [28, 6, 6])) of true -> case (LeaCopy =:= [[14, 2, 2, 8], [14, 11, 2, 8], [21]]) of true -> case (LeaLive =:= xa_be_x64_peep_run(LeaLive, [#{} | #{}], -1000000000, nil, nil, nil, nil, nil, nil)) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(FlPeep, [28, 0, 0])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(PInv, [5, "ne", 20])) of true -> case (not al_truthy(xa_be_x64_ir_has_op_p(PInv, 7))) of true -> case (not al_truthy(xa_be_x64_ir_has_exact_op_p(PDmv, [1, 3, 11]))) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(PDmv, [163, 1, 1])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(PAdd, [11, 0, 23])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(PAdd, [2, 1, 3, 11])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxSpSt, [2, 11, 5, -16])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxSpSt, [43, 0, 11, 2, 16])) of true -> case (xa_list_len(SxSpSt) =:= 2) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxSpLd, [2, 11, 5, -16])) of true -> case al_truthy(xa_be_x64_ir_has_exact_op_p(SxSpLd, [44, 2, 0, 11, 16])) of true -> (xa_list_len(SxSpLd) =:= 2); false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    RawOk = case al_truthy(xa_be_x64_raw_str_align_ok_p(24)) of true -> xa_be_x64_bclo_align_ok_p(); false -> nil end,
    JitRes = xa_be_x64_jit_selftest(Cmod0),
    JitOk = (JitRes =:= true),
    AllOk = case al_truthy(AbiOk) of true -> case al_truthy(ParsedOk) of true -> case al_truthy(FullOk) of true -> case al_truthy(FastOk) of true -> case al_truthy(M3Checks) of true -> case al_truthy(PeepOk) of true -> case al_truthy(VbOk) of true -> case al_truthy(CsOk) of true -> case al_truthy(ParLblOk) of true -> case al_truthy(NegOk) of true -> case al_truthy(H2Ok) of true -> case al_truthy(SelfCountedOk) of true -> case al_truthy(PrivOk) of true -> case al_truthy(M4bOk) of true -> case al_truthy(ShOk) of true -> case al_truthy(LimOk) of true -> case al_truthy(SxOk) of true -> case al_truthy(R3Ok) of true -> case al_truthy(R4eOk) of true -> case al_truthy(R5Ok) of true -> case al_truthy(AdvOk) of true -> case al_truthy(RawOk) of true -> JitOk; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end; false -> nil end,
    case al_truthy(AllOk) of
        true ->
            xa_air_ok([abi, AbiOk, full, FullOk, fast, FastOk, m3, M3Checks, peephole, PeepOk, 'val-bits', VbOk, 'clo-self', CsOk, 'par-lbl', ParLblOk, 'neg-caught', NegOk, 'h2-big-shift', H2Ok, priv, PrivOk, m4b, M4bOk, 'shift-clobber', ShOk, limits, LimOk, 'sib-loadx-storex', SxOk, r3, R3Ok, r4e, R4eOk, r5, R5Ok, 'raw-data', RawOk, jit, JitOk, 'n-funcs', case al_truthy(FullOk) of
    true -> xa_list_len(al_nth(0, al_cdr(ResFull)));
    false -> 0
end]);
        false ->
            xa_air_err([abi, AbiOk, parsed, case al_truthy(ParsedOk) of
    true -> true;
    false -> al_cdr(Pr)
end, full, case al_truthy(xa_air_err_p(ResFull)) of
    true -> al_cdr(ResFull);
    false -> FullOk
end, fast, case al_truthy(xa_air_err_p(ResFast)) of
    true -> al_cdr(ResFast);
    false -> FastOk
end, m3, M3Checks, peephole, PeepOk, 'val-bits', case al_truthy(xa_air_err_p(VbRes)) of
    true -> al_cdr(VbRes);
    false -> VbOk
end, 'clo-self', case al_truthy(xa_air_err_p(CsResFull)) of
    true -> al_cdr(CsResFull);
    false -> CsOk
end, 'par-lbl', ParLblOk, 'neg-caught', NegOk, 'h2-big-shift', case al_truthy(xa_air_err_p(H2Res)) of
    true -> al_cdr(H2Res);
    false -> H2Ok
end, priv, case al_truthy(xa_air_err_p(PrivResFull)) of
    true -> al_cdr(PrivResFull);
    false -> PrivOk
end, m4b, case al_truthy(xa_air_err_p(M4bRes)) of
    true -> al_cdr(M4bRes);
    false -> case al_truthy(M4bOk) of
        true -> true;
        false -> [sys, M4bSysOk, al18, xa_be_x64_ir_has_op_p(M4bAlIr, 18), al14, xa_be_x64_ir_has_op_p(M4bAlIr, 14), alchk, xa_be_x64_check_ir_opts(M4bAlIr, nil, 0, true), fl18, xa_be_x64_ir_has_op_p(M4bFlIr, 18), flchk, xa_be_x64_check_ir_opts(M4bFlIr, nil, 0, true), sy53, xa_be_x64_ir_has_op_p(M4bSyIr, 53), sychk, xa_be_x64_check_ir_opts(M4bSyIr, nil, 0, true)]
    end
end, 'shift-clobber', ShOk, limits, LimOk, 'sib-loadx-storex', [l64, xa_be_x64_ir_has_exact_op_p(SxL64, [44, 2, 0, 1]), l64len, xa_list_len(SxL64), l32, xa_be_x64_ir_has_exact_op_p(SxL32, [120, 2, 0, 1]), l32sh, xa_be_x64_ir_count_op(SxL32, 34, 0), l32sa, xa_be_x64_ir_count_op(SxL32, 36, 0), l8, xa_be_x64_ir_has_exact_op_p(SxL8, [40, 2, 0, 1]), s64, xa_be_x64_ir_has_exact_op_p(SxS64, [45, 0, 1, 2]), s32, xa_be_x64_ir_has_exact_op_p(SxS32, [43, 0, 1, 2]), s8, xa_be_x64_ir_has_exact_op_p(SxS8, [41, 0, 1, 2]), rbp, xa_be_x64_ir_has_exact_op_p(SxRbp, [44, 2, 5, 1]), r13, xa_be_x64_ir_has_exact_op_p(SxR13, [44, 2, 13, 1]), rsp, [(not al_truthy(xa_be_x64_ir_has_op_p(SxRsp, 44))), xa_be_x64_ir_has_op_p(SxRsp, 34)], r12, [(not al_truthy(xa_be_x64_ir_has_op_p(SxR12, 44))), xa_be_x64_ir_has_op_p(SxR12, 34)], d16, xa_be_x64_ir_has_exact_op_p(SxD16, [44, 2, 0, 1, 16]), sd16, xa_be_x64_ir_has_exact_op_p(SxSd16, [45, 0, 1, 2, 16]), chk1, xa_be_x64_check_ir_opts([[0, "xfn_sx"] | xa_append_fast(SxRbp, [[21]])], nil, 0, true), chk2, xa_be_x64_check_ir_opts([[0, "xfn_sx"] | xa_append_fast(SxR13, [[21]])], nil, 0, true)], r3, case al_truthy(xa_air_err_p(R3Res)) of
    true -> al_cdr(R3Res);
    false -> case al_truthy(R3Ok) of
        true -> true;
        false -> [nogc, R3NogcOk, chk, xa_be_x64_check_all_fns_ir(R3Irs, xa_air_mod_funcs(R3Mod)), clz, [xa_be_x64_ir_has_op_p(R3ClzIr, 139), (not al_truthy(xa_be_x64_ir_has_op_p(R3ClzIr, 18)))], mem, [xa_be_x64_ir_has_exact_op_p(R3MemIr, [4, 0, 72340172838076673]), xa_be_x64_ir_has_op_p(R3MemIr, 37), xa_be_x64_ir_has_exact_op_p(R3MemIr, [3, 7, 0, 0]), xa_be_x64_ir_has_op_p(R3MemIr, 39), xa_be_x64_ir_has_op_p(R3MemIr, 55), xa_be_x64_ir_has_op_p(R3MemIr, 54)], sel, [xa_be_x64_ir_has_op_p(R3SelIr, 76), xa_be_x64_ir_count_op(R3SelIr, 5, 0), (not al_truthy(xa_be_x64_ir_has_op_p(R3SelIr, 7))), (not al_truthy(xa_be_x64_ir_has_op_p(R3SelIr, 18))), xa_be_x64_ir_has_exact_op_p(SelCAlias, [28, 0, 0]), xa_be_x64_ir_has_exact_op_p(SelCAlias, [76, "ne", 0, 1]), xa_be_x64_ir_has_exact_op_p(SelTAlias, [76, "e", 1, 11]), xa_be_x64_ir_has_exact_op_p(SelFAlias, [76, "ne", 2, 11]), xa_be_x64_ir_has_op_p(SelStrC, 5)], frameless, [(not al_truthy(xa_be_x64_ir_has_op_p(R3LoadIr, 18))), xa_be_x64_ir_has_op_p(R3BswIr, 18)]]
    end
end, r4e, case al_truthy(xa_air_err_p(R4eRes)) of
    true -> al_cdr(R4eRes);
    false -> R4eOk
end, r5, case al_truthy(xa_air_err_p(R5Res)) of
    true -> al_cdr(R5Res);
    false -> R5Ok
end, 'raw-data', RawOk, jit, JitRes])
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

