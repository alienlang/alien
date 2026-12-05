% [Alien pure view (erlang) | 411 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_cat3/3, xa_cat4/4, xa_cat5/5, xa_join_pass/2, xa_join_chunks/1, xa_join_rev/1, xa_rev_prepend/2, xa_append_fast/2, xa_list_len/1, xa_op_id_bad/1, xa_op_id_a/1, xa_op_id_c/1, xa_op_id_m/1, xa_op_id_m2/1, xa_op_id_p/1, xa_op_id_s/1, xa_op_id_v/1, xa_op_id_v2/1, xa_op_id/1, xa_norm_insts_loop/2, xa_has_str_op_p/1, xa_norm_insts/1, xa_op0/2, xa_op1/3, xa_op2/4, xa_op3/5, xa_asm_is_xa_sym_p/1, xa_asm_forbid_nested_p/1, xa_asm_proper_list_p/1, xa_asm_step/1, xa_asm_steps_loop/2, xa_emit_step/1, xa_emit_steps_loop/2, xa_sys_memq/2, xa_rt_pro_loop/2, xa_rt_pro_push7_loop/2, xa_rt_pro_slots/2, xa_rt_pro_with/3, xa_rt_epi_onto/1, xa_rt_data_cstr/3, xa_rt_data_q/3, xa_slot_off/1, xa_frame_max_slots/0, xa_frame_slots_check/1, xa_init_qvec_slot_budget/0, xa_init_qvec_staged_p/2, xa_rt_data_bclo/4, xa_rt_act_emit_u32s_onto/2, xa_rt_act_sha_k_list/0, xa_rt_act_emit_shani_group_onto/2, xa_rt_act_emit_shani_groups_loop/2, xa_rt_act_emit_shani_64rounds_onto/1, xa_str_cmp_rev/3, xa_str_cmp/2, xa_max2/2, xa_avl_put/3, xa_avl_get/2, xa_sb_get/2, xa_sb_put/3, xa_sb_get_val/2, xa_sb_has_p/2, xa_lbl_put/3, xa_reg_name/1, xa_reg8_name/1, xa_reg32_name/1, xa_reg16_name/1, xa_xmm_name/1, xa_ymm_name/1, xa_cc_code/1, xa_hex_byte/1, xa_hex_zeros_loop/2, xa_hex_str_loop/4, xa_hex_ascii/1, xa_pk1/1, xa_pk2/2, xa_pk3/3, xa_pk4/4, xa_pk5/5, xa_pk6/6, xa_pk_u32/1, xa_pk1_u32/2, xa_pk2_u32/3, xa_pk3_u32/4, xa_push_u64_raw/2, xa_push_nops_raw/2, xa_u32_fits/1, xa_i32_fits/1, xa_chk_i32/2, xa_i8_fits/1, xa_reg_hi/1, xa_reg_lo/1, xa_rex/4, xa_rex_w1/2, xa_rex_rb/3, xa_rex_b/1, xa_modrm/3, xa_peep_emit/2, xa_peep_fold_movmov/3, xa_peep_fold_pp/3, xa_peep_fold_storeload/3, xa_peep_nop_p/1, xa_peep_loop/2, xa_peephole/1, xa_o2_branch_to_p/2, xa_o2_overwrites_reg_p/2, xa_o2_skip_labels/1, xa_o2_fwd_alist_to_map/2, xa_o2_fwd_put/4, xa_o2_build_fwd_loop/3, xa_o2_resolve_lbl/4, xa_o2_thread_inst/2, xa_peep_fwd_dst/1, xa_peep_fwd_find/4, xa_peep_fwd_storeload2/2, xa_peep_o2_fold_lea/5, xa_peep_op_modifies_reg_p/2, xa_peep_eflags_safe_next_p/1, xa_peep_eflags_dead_p/2, xa_peep_next_real_ins/1, xa_peep_o2_dead_before_store/4, xa_peep_o2_zero_ri/3, xa_peep_o2_emit/3, xa_peep_o2_emit_lbl/3, xa_peep_o2_copy3_src_p/1, xa_peep_o2_copy3_rewrite/2, xa_peep_o2_alu_ri_p/1, xa_peep_o2_emit_copy3/4, xa_peep_o2_fold_movmov/4, xa_peep_o2_fold_pp/4, xa_peep_o2_fold_storeload/4, xa_peep_o2_pass_chg/1, xa_peep_o2_pass/1, xa_peephole_o2/1, xa_gcd_lowmask/1, xa_gcd_hibit/2, xa_gcd_memop/1, xa_gcd_regpos/1, xa_gcd_reg_at_p/3, xa_gcd_range_mask/3, xa_gcd_window_ok_p/2, xa_gcd_scratch_reg_p/1, xa_gcd_jtables/3, xa_gcd_new_data/3, xa_gcd_label_ids/6, xa_gcd_local_ids/3, xa_gcd_jt_touch_p/2, xa_gcd_jt_gap_ok_p/4, xa_gcd_jt_match_p/2, xa_gcd_table_ids/3, xa_gcd_flush/3, xa_gcd_fwd_rbp/6, xa_gcd_fwd_mem/5, xa_gcd_fwd_gen/6, xa_gcd_fwd_exit/6, xa_gcd_fwd/6, xa_gcd_lv/4, xa_gcd_lv_union/6, xa_gcd_iota/2, xa_gcd_bwd/6, xa_gcd_solve/5, xa_gcd_zeros/2, xa_gcd_decide/5, xa_gcd_emit_fills/3, xa_gcd_label_pos/2, xa_gcd_min_back/4, xa_gcd_back_edges/5, xa_gcd_loop_head_p/3, xa_gcd_loop_floor/5, xa_gcd_needs_above_p/2, xa_gcd_rewrite/5, xa_gcd_run/7, xa_gas_mem/2, xa_gas_idxmem_disp/4, xa_gas_bytes_loop/4, xa_gas_alu_op/1, xa_gas_ascii/1, xa_gas_lbl/1, xa_gas_inst/1, xa_gas_movsx_rr/3, xa_gas_rm/4, xa_gas_learm/3, xa_gas_mr/4, xa_gas_rx_disp/7, xa_gas_xr_disp/6, xa_gas_movzxrm/3, xa_gas_xm/5, xa_gas_movdquxm/3, xa_gas_movsdxm/3, xa_gas_xx/3, xa_gas_ym/5, xa_gas_yyy/4, xa_gas_xxx/4, xa_gas_alu_line/3, xa_emit_gas_loop/2, xa_emit_gas/3, xa_mem_tail_len/2, xa_idx_disp/1, xa_idx_disp_tail_len/2, xa_align8_pad/1, xa_align16_pad/1, xa_inst_size/2, xa_pushi_size/1, xa_movri_size/2, xa_testri_size/2, xa_testri8_size/1, xa_aluri_size/1, xa_alu_rr_opcode/1, xa_alu_ri_ext/1, xa_unary_ext/1, xa_shift_ext/1, xa_alist_get_val/2, xa_lbl_get_val/2, xa_lookup_label/2, xa_push_zeros_raw/2, xa_push_ascii_raw/2, xa_enc_rr_word/3, xa_enc_movrr_raw/3, xa_enc_inst_raw/4, xa_enc_gsbase_raw/3, xa_enc_jmps_raw_to/4, xa_enc_jccs_raw/5, xa_enc_rel5_dst/5, xa_enc_rel5_raw/5, xa_enc_jcc_dst/5, xa_enc_jcc_raw/5, xa_enc_movrr32_raw/3, xa_enc_xorrr32_raw/3, xa_chk_reg16/2, xa_enc_ror32_raw/3, xa_enc_bswap32_raw/2, xa_enc_memop32_raw/5, xa_enc_memop32_nr/5, xa_chk_shift/1, xa_enc_shiftcl_raw/3, xa_enc_pushpop_raw/3, xa_enc_pushi_raw/2, xa_enc_regff_raw/3, xa_enc_cmovcc_raw/4, xa_enc_imulrri_raw/4, xa_enc_bsf_raw/3, xa_enc_bsr_raw/3, xa_enc_pfx_rexw_xr_raw/5, xa_enc_pfx_xmem_raw/6, xa_enc_movdquxm_raw/4, xa_enc_xx_raw/5, xa_chk_u8/2, xa_enc_xxi_raw/6, xa_enc_pfx_0f38_xx_raw/5, xa_enc_pfx_0f3a_xxi_raw/6, xa_enc_0f38_xx_raw/4, xa_enc_0f_xx_raw/4, xa_enc_pmovmskb_raw/3, xa_enc_cvttsd2si_raw/3, xa_vex_b1/3, xa_vex_b2_pp/4, xa_vex_b2/2, xa_enc_vex_rrr_pp_raw/9, xa_enc_vex_yyy_pp_raw/8, xa_enc_vex_yyy_raw/7, xa_enc_vex_ymem_pp_raw/7, xa_enc_vex_ymem_raw/6, xa_enc_vex_yy_pp_raw/6, xa_enc_vextractf128_raw/4, xa_enc_alurr_raw/3, xa_enc_ripop_dst/6, xa_enc_ripop_raw/6, xa_enc_movri_raw/3, xa_enc_movri_u32/4, xa_enc_memop_raw/6, xa_enc_mem0_raw/5, xa_enc_mem8_raw/6, xa_enc_mem32_raw/6, xa_enc_popcnt_raw/3, xa_enc_gsop_raw/4, xa_enc_mem_tail0_raw/4, xa_enc_mem_tail8_raw/5, xa_enc_mem_tail32_raw/5, xa_enc_mem_tail_raw/4, xa_enc_lock0f_raw/5, xa_enc_lockxchg_raw/4, xa_enc_movzx_mem_raw/4, xa_enc_mz0_raw/4, xa_enc_mz8_raw/5, xa_enc_mz32_raw/5, xa_enc_movzx_idx_disp_raw/5, xa_enc_idxop_disp_raw/8, xa_enc_setcc_raw/3, xa_enc_movzx_rb_raw/2, xa_enc_mov_mi64_raw/4, xa_enc_movsx_rm16_raw/4, xa_enc_mov_mr16_raw/4, xa_enc_movsx_rr_raw/4, xa_enc_mov_gsi64_raw/3, xa_enc_imulrr_raw/3, xa_enc_shiftr_raw/4, xa_enc_unary_raw/3, xa_enc_testri_raw/3, xa_enc_testri8_raw/3, xa_enc_aluri_raw/4, xa_pass1_loop/4, xa_push_data_u64_raw/2, xa_pass2_raw_loop/5, xa_page_align/1, xa_push_elf_ehdr_phnum_raw/3, xa_push_elf_ehdr_raw/2, xa_elf_air_jit_code_off/0, xa_push_air_jit_note_raw/3, xa_push_elf_phdr_raw/6, xa_abs_val/1, xa_pass1_align_loop/5, xa_can_short_br_p/4, xa_relax_pass1_loop/8, xa_relax_p1_align16/9, xa_relax_p1_align8/9, xa_relax_code_chunk/4, xa_emit_elf_core/3, xa_emit_elf_packed/3, xa_stream_new/2, xa_stream_push_rel5/4, xa_stream_enc_rel5/5, xa_stream_push_jcc/4, xa_stream_enc_jcc/5, xa_stream_push_ripop/5, xa_stream_enc_ripop/6, xa_pack_pos_acnt/2, xa_can_short_br_pos_p/4, xa_stream_pass1_align_fn/5, xa_build_tbla_map/2, xa_build_tbla_alist/2, xa_apply_evts_nobr/5, xa_stream_add_ir/3, xa_relax_fn_events/8, xa_stream_fn_enc_inst/5, xa_stream_fn_pass2_loop/6, xa_stream_fn_pass2_unaligned/7, xa_stream_fn_pass2/7, xa_stream_add_fn_ir_norm/5, xa_stream_add_fn_ir/3, xa_stream_resolve_rels_rev/5, xa_stream_resolve_rels/5, xa_stream_resolve_chunk/2, xa_stream_resolve_ref/4, xa_stream_resolve_chunk_task/1, xa_stream_collect_vec_tasks/4, xa_stream_tasks_to_vec/1, xa_stream_resolve_par_loop/5, xa_stream_resolve_all/3, xa_stream_resolve_loop/3, xa_rt_bss_split/3, xa_rt_bss_bind_labels/3, xa_stream_finish_elf_opts/5, xa_stream_finish_jit/3, xa_pk_hex_loop/3, xa_pvec_chunk_hex_loop/7, xa_chunk_to_hex/1, xa_chunks_to_hex_loop/2, xa_obj_unpack_pk/3, xa_obj_unpack_zeros/2, xa_obj_unpack_str/4, xa_obj_unpack_chunks_loop/2, xa_obj_chunks_str/1, xa_obj_dot_lbl_p/1, xa_obj_x64_pass1/4, xa_obj_x64_next_nondot_off/2, xa_obj_x64_mk_sec_syms/5, xa_obj_x64_classify_lbl/5, xa_obj_x64_pass2_code/8, xa_obj_x64_pass2_data/8, xa_obj_x64_str_set/2, xa_obj_x64_index_bss/3, xa_obj_x64_sym_map/2, xa_obj_x64_resolve_globals/3, xa_obj_x64_opt_get/3, xa_obj_x64_apply_sym_names/3, xa_emit_x64_obj_bundle/6, xa_enc_r15op_raw/4, xa_enc_mov_r15i64_raw/3, xa_inst_size_opts/3, xa_enc_inst_raw_opts/6, xa_obj_x64_pass1_opts/5, xa_obj_x64_pass2_code_opts/10, xa_obj_x64_win64_nonvol_p/1, xa_obj_x64_unw_pre_ok_p/1, xa_obj_x64_unw_fp_close/4, xa_obj_x64_unw_drop_allocs/3, xa_obj_x64_unw_chk_cutoff/3, xa_obj_x64_unw_chk_tail_pushes/2, xa_obj_x64_unw_prolog_op_p/1, xa_obj_x64_unw_final/5, xa_obj_x64_unw_emit/6, xa_obj_x64_unw_zero_offs/2, xa_obj_x64_unw_push_op/2, xa_obj_x64_collect_unwind/10, xa_obj_x64_win64_probes/3, xa_obj_x64_win64_probe_expand/2, xa_emit_x64_obj_bundle_opts/6]).
-export_type([xa_ir_str_list/0, xa_ir_int_list/0, xa_ir_str_pair/0, xa_ir_int_pair/0, xa_ir_id_map/0, xa_ir_str_set/0]).

%% List of string chunks, label names, or mnemonics used across IR and assembler passes.
-type xa_ir_str_list() :: list(string()).

%% List of fixnum integers used for register indices, opcodes, and packed byte chunks.
-type xa_ir_int_list() :: list(integer()).

%% Pair of strings for two-part assembler and label records.
-type xa_ir_str_pair() :: {string(), string()}.

%% Pair of fixnum integers for offset/size and code/data records.
-type xa_ir_int_pair() :: {integer(), integer()}.

%% String-to-integer map alias for assembler label and symbol tables.
-type xa_ir_id_map() :: #{string() => integer()}.

%% String membership set alias for assembler label and routine tables.
-type xa_ir_str_set() :: #{string() => boolean()}.

%% Concatenate three strings using Stage-0-safe fixed-arity cat.
% -spec xa_cat3(string(), string(), string()) -> string().
xa_cat3(S1, S2, S3) ->
    (S1 ++ S2 ++ S3).

%% Concatenate four strings without variadic cat overhead in Stage-0.
% -spec xa_cat4(string(), string(), string(), string()) -> string().
xa_cat4(S1, S2, S3, S4) ->
    (S1 ++ (S2 ++ S3 ++ S4)).

%% Concatenate five strings via nested fixed-arity cat calls for Stage-0 compatibility.
% -spec xa_cat5(string(), string(), string(), string(), string()) -> string().
xa_cat5(S1, S2, S3, S4, S5) ->
    (S1 ++ xa_cat4(S2, S3, S4, S5)).

%% Pairwise-merge adjacent strings in one O(n) pass so tree-joining avoids quadratic copying.
% -spec xa_join_pass(xa_ir_str_list(), xa_ir_str_list()) -> xa_ir_str_list().
xa_join_pass(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_cdr(Xs)) of
            true -> lists:reverse(al_cons(al_car(Xs), Acc));
            false -> Merged = (al_car(Xs) ++ al_nth(1, Xs)),
            xa_join_pass(al_cdr(al_cdr(Xs)), al_cons(Merged, Acc))
        end
    end.

%% Concatenate a list of string chunks in O(n log n) via repeated pairwise merges.
% -spec xa_join_chunks(xa_ir_str_list()) -> string().
xa_join_chunks(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> "";
        false -> case al_null(al_cdr(Xs)) of
            true -> al_car(Xs);
            false -> xa_join_chunks(xa_join_pass(Xs, nil))
        end
    end.

%% Reverse an accumulated string-chunk list and join it via balanced pairwise concatenation.
% -spec xa_join_rev(xa_ir_str_list()) -> string().
xa_join_rev(Revxs) ->
    xa_join_chunks(lists:reverse(Revxs)).

%% Prepend two cells at a time so the native compiler can combine their allocation checks.
% local
xa_rev_prepend_pairs(Xs, Acc) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> Rest = al_cdr(Xs),
        case (is_list(Rest) andalso Rest =/= []) of
            true -> xa_rev_prepend_pairs(al_cdr(Rest), [al_car(Rest) | al_cons(al_car(Xs), Acc)]);
            false -> case (Rest =:= nil orelse Rest =:= []) of
                true -> al_cons(al_car(Xs), Acc);
                false -> error("Expected a proper list")
            end
        end;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Acc;
            false -> error("Expected a proper list")
        end
    end.

%% Reverse-prepend without copying the destination tail. An empty tail needs only the native reverse.
% -spec xa_rev_prepend(list(), any()) -> any().
xa_rev_prepend(Xs, Acc) ->
    case (Acc =:= nil orelse Acc =:= []) of
        true -> lists:reverse(Xs);
        false -> xa_rev_prepend_pairs(Xs, Acc)
    end.

%% Append two lists, copying only the first rather than building and then copying its reversal.
% -spec xa_append_fast(list(), list()) -> list().
xa_append_fast(Xs, Ys) ->
    (Xs ++ Ys).

%% Count a proper compiler list using the native unrolled list traversal.
% -spec xa_list_len(list()) -> integer().
xa_list_len(Xs) ->
    al_len(Xs).

%% Abort compilation with an explicit diagnostic when an unknown x86-64 IR mnemonic is encountered.
% -spec xa_op_id_bad(string()) -> integer().
xa_op_id_bad(Op) ->
    error(("Unknown IR opcode: " ++ Op)).

%% Map 'a'-prefixed x86-64 IR mnemonics (add/and/adc/ascii/align/SSE add) to dense integer opcode IDs.
% -spec xa_op_id_a(string()) -> integer().
xa_op_id_a(Op) ->
    case (Op =:= "add-ri") of
        true -> 11;
        false -> case (Op =:= "add-rr") of
            true -> 23;
            false -> case (Op =:= "and-ri") of
                true -> 31;
                false -> case (Op =:= "and-rr") of
                    true -> 26;
                    false -> case (Op =:= "adc-rr") of
                        true -> 29;
                        false -> case (Op =:= "ascii") of
                            true -> 48;
                            false -> case (Op =:= "align8") of
                                true -> 50;
                                false -> case (Op =:= "align16") of
                                    true -> 51;
                                    false -> case (Op =:= "addsd-xx") of
                                        true -> 86;
                                        false -> case (Op =:= "addpd-xx") of
                                            true -> 99;
                                            false -> case (Op =:= "addss-xx") of
                                                true -> 118;
                                                false -> case (Op =:= "addps-xx") of
                                                    true -> 169;
                                                    false -> xa_op_id_bad(Op)
                                                end
                                            end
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

%% Map 'c'-prefixed x86-64 IR mnemonics (cmp/call/cpuid/cqo/cmovcc/FP conversions) to opcode IDs.
% -spec xa_op_id_c(string()) -> integer().
xa_op_id_c(Op) ->
    case (Op =:= "cmp-ri") of
        true -> 10;
        false -> case (Op =:= "cmp-rr") of
            true -> 22;
            false -> case (Op =:= "call") of
                true -> 9;
                false -> case (Op =:= "call-r") of
                    true -> 59;
                    false -> case (Op =:= "cpuid") of
                        true -> 103;
                        false -> case (Op =:= "cqo") of
                            true -> 52;
                            false -> case (Op =:= "cmovcc") of
                                true -> 76;
                                false -> case (Op =:= "cvtsi2sd-xr") of
                                    true -> 92;
                                    false -> case (Op =:= "cvttsd2si-rx") of
                                        true -> 93;
                                        false -> case (Op =:= "cvtss2sd-xx") of
                                            true -> 116;
                                            false -> case (Op =:= "cvtsd2ss-xx") of
                                                true -> 117;
                                                false -> xa_op_id_bad(Op)
                                            end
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

%% Map the primary 'm'-prefixed x86-64 IR mov/movzx mnemonics to dense integer opcode IDs.
% -spec xa_op_id_m(string()) -> integer().
xa_op_id_m(Op) ->
    case (Op =:= "mov-rr") of
        true -> 1;
        false -> case (Op =:= "mov-rm") of
            true -> 2;
            false -> case (Op =:= "mov-mr") of
                true -> 3;
                false -> case (Op =:= "mov-ri") of
                    true -> 4;
                    false -> case (Op =:= "mov-rrip") of
                        true -> 16;
                        false -> case (Op =:= "mov-ripr") of
                            true -> 17;
                            false -> case (Op =:= "mov-mr8") of
                                true -> 39;
                                false -> case (Op =:= "movzx-rm8") of
                                    true -> 38;
                                    false -> case (Op =:= "movzx-rx8") of
                                        true -> 40;
                                        false -> case (Op =:= "mov-xr8") of
                                            true -> 41;
                                            false -> case (Op =:= "mov-rx32") of
                                                true -> 42;
                                                false -> xa_op_id_m2(Op)
                                            end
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

%% Map extended 'm'-prefixed IR mnemonics (indexed/32-bit/16-bit/TLS/SSE/mul) to opcode IDs.
% -spec xa_op_id_m2(string()) -> integer().
xa_op_id_m2(Op) ->
    case (Op =:= "mov-xr32") of
        true -> 43;
        false -> case (Op =:= "mov-rx64") of
            true -> 44;
            false -> case (Op =:= "mov-xr64") of
                true -> 45;
                false -> case (Op =:= "mov-rr32") of
                    true -> 56;
                    false -> case (Op =:= "mov-rgs") of
                        true -> 70;
                        false -> case (Op =:= "mov-gsr") of
                            true -> 71;
                            false -> case (Op =:= "mul-r") of
                                true -> 63;
                                false -> case (Op =:= "movq-xr") of
                                    true -> 79;
                                    false -> case (Op =:= "movq-rx") of
                                        true -> 80;
                                        false -> case (Op =:= "movdqu-xm") of
                                            true -> 81;
                                            false -> case (Op =:= "mulsd-xx") of
                                                true -> 88;
                                                false -> case (Op =:= "mulpd-xx") of
                                                    true -> 100;
                                                    false -> case (Op =:= "movsd-xx") of
                                                        true -> 94;
                                                        false -> case (Op =:= "movsd-xm") of
                                                            true -> 95;
                                                            false -> case (Op =:= "movsd-mx") of
                                                                true -> 96;
                                                                false -> case (Op =:= "movupd-xm") of
                                                                    true -> 97;
                                                                    false -> case (Op =:= "movupd-mx") of
                                                                        true -> 98;
                                                                        false -> case (Op =:= "movss-xm") of
                                                                            true -> 114;
                                                                            false -> case (Op =:= "movss-mx") of
                                                                                true -> 115;
                                                                                false -> case (Op =:= "mulss-xx") of
                                                                                    true -> 119;
                                                                                    false -> case (Op =:= "mulps-xx") of
                                                                                        true -> 170;
                                                                                        false -> case (Op =:= "movsxd-rx32") of
                                                                                            true -> 120;
                                                                                            false -> case (Op =:= "mov-rm32") of
                                                                                                true -> 135;
                                                                                                false -> case (Op =:= "mov-mr32") of
                                                                                                    true -> 136;
                                                                                                    false -> case (Op =:= "movzx-rb") of
                                                                                                        true -> 141;
                                                                                                        false -> case (Op =:= "mov-mi64") of
                                                                                                            true -> 142;
                                                                                                            false -> case (Op =:= "movsx-rm16") of
                                                                                                                true -> 143;
                                                                                                                false -> case (Op =:= "mov-mr16") of
                                                                                                                    true -> 144;
                                                                                                                    false -> case (Op =:= "movsx-rr") of
                                                                                                                        true -> 145;
                                                                                                                        false -> case (Op =:= "mov-gsi64") of
                                                                                                                            true -> 150;
                                                                                                                            false -> case (Op =:= "movdqu-mx") of
                                                                                                                                true -> 151;
                                                                                                                                false -> case (Op =:= "movdqa-xx") of
                                                                                                                                    true -> 152;
                                                                                                                                    false -> xa_op_id_bad(Op)
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Map 'p'-prefixed IR mnemonics (push/pop/popcnt/pause/SSE/SSSE3 packed ops) to dense opcode IDs.
% -spec xa_op_id_p(string()) -> integer().
xa_op_id_p(Op) ->
    case (Op =:= "push") of
        true -> 18;
        false -> case (Op =:= "pop") of
            true -> 19;
            false -> case (Op =:= "push-i") of
                true -> 20;
                false -> case (Op =:= "popcnt-rr") of
                    true -> 69;
                    false -> case (Op =:= "pause") of
                        true -> 75;
                        false -> case (Op =:= "pcmpeqb-xx") of
                            true -> 82;
                            false -> case (Op =:= "por-xx") of
                                true -> 83;
                                false -> case (Op =:= "pmovmskb-rx") of
                                    true -> 84;
                                    false -> case (Op =:= "punpcklqdq-xx") of
                                        true -> 85;
                                        false -> case (Op =:= "punpckhqdq-xx") of
                                            true -> 153;
                                            false -> case (Op =:= "paddd-xx") of
                                                true -> 154;
                                                false -> case (Op =:= "paddb-xx") of
                                                    true -> 179;
                                                    false -> case (Op =:= "pshufd-xxi") of
                                                        true -> 155;
                                                        false -> case (Op =:= "pshufb-xx") of
                                                            true -> 156;
                                                            false -> case (Op =:= "palignr-xxi") of
                                                                true -> 157;
                                                                false -> case (Op =:= "pxor-xx") of
                                                                    true -> 168;
                                                                    false -> xa_op_id_bad(Op)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Map 's'-prefixed IR mnemonics (sub/sbb/shifts/syscall/SSE scalar/setcc/SHA-NI) to opcode IDs.
% -spec xa_op_id_s(string()) -> integer().
xa_op_id_s(Op) ->
    case (Op =:= "sub-ri") of
        true -> 12;
        false -> case (Op =:= "sub-rr") of
            true -> 24;
            false -> case (Op =:= "sbb-rr") of
                true -> 30;
                false -> case (Op =:= "shl-ri") of
                    true -> 34;
                    false -> case (Op =:= "shr-ri") of
                        true -> 35;
                        false -> case (Op =:= "sar-ri") of
                            true -> 36;
                            false -> case (Op =:= "syscall") of
                                true -> 53;
                                false -> case (Op =:= "shl-rcl") of
                                    true -> 57;
                                    false -> case (Op =:= "shr-rcl") of
                                        true -> 58;
                                        false -> case (Op =:= "sar-rcl") of
                                            true -> 67;
                                            false -> case (Op =:= "subsd-xx") of
                                                true -> 87;
                                                false -> case (Op =:= "sqrtsd-xx") of
                                                    true -> 90;
                                                    false -> case (Op =:= "setcc") of
                                                        true -> 140;
                                                        false -> case (Op =:= "sha256rnds2-xx") of
                                                            true -> 158;
                                                            false -> case (Op =:= "sha256msg1-xx") of
                                                                true -> 159;
                                                                false -> case (Op =:= "sha256msg2-xx") of
                                                                    true -> 160;
                                                                    false -> xa_op_id_bad(Op)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Map primary AVX/AVX2/FMA 'v'-prefixed f64 and vzeroupper IR mnemonics to opcode IDs.
% -spec xa_op_id_v(string()) -> integer().
xa_op_id_v(Op) ->
    case (Op =:= "vzeroupper") of
        true -> 105;
        false -> case (Op =:= "vmovupd-ym") of
            true -> 106;
            false -> case (Op =:= "vmovupd-my") of
                true -> 107;
                false -> case (Op =:= "vaddpd-yyy") of
                    true -> 108;
                    false -> case (Op =:= "vmulpd-yyy") of
                        true -> 109;
                        false -> case (Op =:= "vfmadd231pd-yyy") of
                            true -> 110;
                            false -> case (Op =:= "vfmadd231sd-xxx") of
                                true -> 161;
                                false -> case (Op =:= "vbroadcastsd-ym") of
                                    true -> 111;
                                    false -> case (Op =:= "vextractf128-xyi") of
                                        true -> 112;
                                        false -> case (Op =:= "vpxor-yyy") of
                                            true -> 113;
                                            false -> xa_op_id_v2(Op)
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

%% Map secondary AVX/AVX2/FMA 'v'-prefixed f32 and packed-integer IR mnemonics to opcode IDs.
% -spec xa_op_id_v2(string()) -> integer().
xa_op_id_v2(Op) ->
    case (Op =:= "vmovups-ym") of
        true -> 121;
        false -> case (Op =:= "vmovups-my") of
            true -> 122;
            false -> case (Op =:= "vaddps-yyy") of
                true -> 123;
                false -> case (Op =:= "vmulps-yyy") of
                    true -> 124;
                    false -> case (Op =:= "vfmadd231ps-yyy") of
                        true -> 125;
                        false -> case (Op =:= "vfmadd231ss-xxx") of
                            true -> 162;
                            false -> case (Op =:= "vbroadcastss-ym") of
                                true -> 126;
                                false -> case (Op =:= "vmovdqu-ym") of
                                    true -> 127;
                                    false -> case (Op =:= "vmovdqu-my") of
                                        true -> 128;
                                        false -> case (Op =:= "vpaddd-yyy") of
                                            true -> 129;
                                            false -> case (Op =:= "vpmulld-yyy") of
                                                true -> 130;
                                                false -> case (Op =:= "vpcmpeqb-yyy") of
                                                    true -> 131;
                                                    false -> case (Op =:= "vpmovmskb-ry") of
                                                        true -> 132;
                                                        false -> case (Op =:= "vpbroadcastb-yx") of
                                                            true -> 133;
                                                            false -> case (Op =:= "vcvtps2pd-ym") of
                                                                true -> 134;
                                                                false -> case (Op =:= "vmovapd-yy") of
                                                                    true -> 164;
                                                                    false -> case (Op =:= "vbroadcastsd-yx") of
                                                                        true -> 165;
                                                                        false -> case (Op =:= "vbroadcastss-yx") of
                                                                            true -> 166;
                                                                            false -> case (Op =:= "vcvtps2pd-yx") of
                                                                                true -> 167;
                                                                                false -> case (Op =:= "vpmovsxdq-ym") of
                                                                                    true -> 171;
                                                                                    false -> case (Op =:= "vpaddq-yyy") of
                                                                                        true -> 172;
                                                                                        false -> case (Op =:= "vpmovsxdq-yx") of
                                                                                            true -> 173;
                                                                                            false -> case (Op =:= "vpor-yyy") of
                                                                                                true -> 174;
                                                                                                false -> case (Op =:= "vfmadd213pd-yyy") of
                                                                                                    true -> 175;
                                                                                                    false -> case (Op =:= "vfmadd213ps-yyy") of
                                                                                                        true -> 176;
                                                                                                        false -> xa_op_id_bad(Op)
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Dispatch an IR mnemonic string (or passthrough integer ID) by first byte to its numeric opcode.
% -spec xa_op_id(any()) -> integer().
xa_op_id(Op) ->
    case is_number(Op) of
        true -> Op;
        false -> case (al_len(Op) =:= 0) of
            true -> error("Empty IR opcode");
            false -> case al_at(Op, 0) of
                97 -> xa_op_id_a(Op);
                98 -> case (Op =:= "bsf-rr") of
                    true -> 78;
                    false -> case (Op =:= "bsr-rr") of
                        true -> 139;
                        false -> case (Op =:= "bswap32") of
                            true -> 138;
                            false -> xa_op_id_bad(Op)
                        end
                    end
                end;
                99 -> xa_op_id_c(Op);
                100 -> case (Op =:= "div-r") of
                    true -> 65;
                    false -> case (Op =:= "divsd-xx") of
                        true -> 89;
                        false -> xa_op_id_bad(Op)
                    end
                end;
                105 -> case (Op =:= "imul-rr") of
                    true -> 37;
                    false -> case (Op =:= "imul-r") of
                        true -> 64;
                        false -> case (Op =:= "idiv-r") of
                            true -> 66;
                            false -> case (Op =:= "imul-rri") of
                                true -> 77;
                                false -> xa_op_id_bad(Op)
                            end
                        end
                    end
                end;
                106 -> case (Op =:= "jcc") of
                    true -> 5;
                    false -> case (Op =:= "jcc-s") of
                        true -> 6;
                        false -> case (Op =:= "jmp") of
                            true -> 7;
                            false -> case (Op =:= "jmp-s") of
                                true -> 8;
                                false -> case (Op =:= "jmp-r") of
                                    true -> 60;
                                    false -> xa_op_id_bad(Op)
                                end
                            end
                        end
                    end
                end;
                108 -> case (Op =:= "label") of
                    true -> 0;
                    false -> case (Op =:= "lea-rm") of
                        true -> 14;
                        false -> case (Op =:= "lea-rip") of
                            true -> 15;
                            false -> case (Op =:= "lea-sib") of
                                true -> 148;
                                false -> case (Op =:= "lock-xadd-mr") of
                                    true -> 72;
                                    false -> case (Op =:= "lock-xchg-mr") of
                                        true -> 73;
                                        false -> case (Op =:= "lock-cmpxchg-mr") of
                                            true -> 74;
                                            false -> xa_op_id_bad(Op)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                109 -> xa_op_id_m(Op);
                110 -> case (Op =:= "neg-r") of
                    true -> 61;
                    false -> case (Op =:= "not-r") of
                        true -> 62;
                        false -> xa_op_id_bad(Op)
                    end
                end;
                111 -> case (Op =:= "or-rr") of
                    true -> 25;
                    false -> case (Op =:= "or-ri") of
                        true -> 32;
                        false -> xa_op_id_bad(Op)
                    end
                end;
                112 -> xa_op_id_p(Op);
                113 -> case (Op =:= "quad-data") of
                    true -> 46;
                    false -> case (Op =:= "quad-label") of
                        true -> 47;
                        false -> xa_op_id_bad(Op)
                    end
                end;
                114 -> case (Op =:= "ret") of
                    true -> 21;
                    false -> case (Op =:= "rep-movsb") of
                        true -> 54;
                        false -> case (Op =:= "rep-movsq") of
                            true -> 55;
                            false -> case (Op =:= "rdtsc") of
                                true -> 68;
                                false -> case (Op =:= "ror-ri32") of
                                    true -> 137;
                                    false -> case (Op =:= "rdgsbase") of
                                        true -> 177;
                                        false -> xa_op_id_bad(Op)
                                    end
                                end
                            end
                        end
                    end
                end;
                115 -> xa_op_id_s(Op);
                116 -> case (Op =:= "test-ri") of
                    true -> 13;
                    false -> case (Op =:= "test-rr") of
                        true -> 28;
                        false -> xa_op_id_bad(Op)
                    end
                end;
                117 -> case (Op =:= "ucomisd-xx") of
                    true -> 91;
                    false -> case (Op =:= "unpcklpd-xx") of
                        true -> 101;
                        false -> case (Op =:= "unpckhpd-xx") of
                            true -> 102;
                            false -> xa_op_id_bad(Op)
                        end
                    end
                end;
                118 -> xa_op_id_v(Op);
                119 -> case (Op =:= "wrgsbase") of
                    true -> 178;
                    false -> xa_op_id_bad(Op)
                end;
                120 -> case (Op =:= "xor-rr") of
                    true -> 27;
                    false -> case (Op =:= "xor-rr32") of
                        true -> 163;
                        false -> case (Op =:= "xor-ri") of
                            true -> 33;
                            false -> case (Op =:= "xgetbv") of
                                true -> 104;
                                false -> xa_op_id_bad(Op)
                            end
                        end
                    end
                end;
                122 -> case (Op =:= "zero-bytes") of
                    true -> 49;
                    false -> xa_op_id_bad(Op)
                end;
                _ -> xa_op_id_bad(Op)
            end
        end
    end.

%% Tail-recursively convert any string-head IR instructions into dense numeric-opcode form.
xa_norm_insts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case is_number(Op) of
                true -> xa_norm_insts_loop(al_cdr(Xs), al_cons(Ins, Acc));
                false ->
                    Nins = al_cons(xa_op_id(Op), al_cdr(Ins)),
                    xa_norm_insts_loop(al_cdr(Xs), al_cons(Nins, Acc))
            end
    end.

%% Fast-path scan checking whether an instruction list still contains string mnemonics needing normalization.
xa_has_str_op_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(is_number(al_car(al_car(Xs)))) of
            true -> true;
            false -> xa_has_str_op_p(al_cdr(Xs))
        end
    end.

%% Normalize an IR stream to numeric opcodes only if any string mnemonics are present.
xa_norm_insts(Xs) ->
    case al_null(xa_has_str_op_p(Xs)) of
        true -> Xs;
        false -> xa_norm_insts_loop(Xs, nil)
    end.

%% Prepend a zero-operand x86-64 IR instruction onto a reverse instruction accumulator.
xa_op0(Op, Acc) ->
    al_cons([xa_op_id(Op)], Acc).

%% Prepend a one-operand x86-64 IR instruction onto a reverse instruction accumulator.
xa_op1(Op, X, Acc) ->
    al_cons([xa_op_id(Op), X], Acc).

%% Prepend a two-operand x86-64 IR instruction onto a reverse instruction accumulator.
xa_op2(Op, X, Y, Acc) ->
    al_cons([xa_op_id(Op), X, Y], Acc).

%% Prepend a three-operand x86-64 IR instruction onto a reverse instruction accumulator.
xa_op3(Op, X, Y, Z, Acc) ->
    al_cons([xa_op_id(Op), X, Y, Z], Acc).

%% Detect symbols with the 'xa-' prefix so xa-asm/xa-emit pass helper calls through unchanged.
xa_asm_is_xa_sym_p(S) ->
    case al_null(is_atom(S)) of
        true -> nil;
        false ->
            St = string:lowercase(al_str(S)),
            ((al_len(St) >= 3) andalso (al_sub(St, 0, 3) =:= "xa-"))
    end.

%% Reject nested xa-asm/xa-emit/xa-cmod-upd/xa-fnctx-upd macros inside instruction pipelines.
xa_asm_forbid_nested_p(S) ->
    case al_null(is_atom(S)) of
        true -> nil;
        false ->
            St = string:lowercase(al_str(S)),
            ((St =:= "xa-asm") orelse
                (St =:= "xa-emit") orelse
                (St =:= "xa-cmod-upd") orelse
                (St =:= "xa-fnctx-upd"))
    end.

%% Verify an S-expression operand list is nil-terminated before macro-expanding IR steps.
xa_asm_proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_asm_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Lower one xa-asm step into a threaded xa-op0..3 call or pass through a valid xa-* helper.
xa_asm_step(Op) ->
    case (is_atom(Op) andalso (not (Op =:= nil orelse Op =:= [])) andalso (not (Op =:= true))) of
        true -> case al_truthy(xa_asm_forbid_nested_p(Op)) of
            true -> error(("xa-asm: nested macro step not allowed: " ++ al_str(Op)));
            false -> Op
        end;
        false -> case ((is_list(Op) andalso Op =/= []) andalso al_truthy(xa_asm_is_xa_sym_p(al_car(Op)))) of
            true -> case al_truthy(xa_asm_forbid_nested_p(al_car(Op))) of
                true -> error(("xa-asm: nested macro step not allowed: " ++ al_str(al_car(Op))));
                false -> Op
            end;
            false -> case ((is_list(Op) andalso Op =/= []) andalso
                is_atom(al_car(Op)) andalso
                al_truthy(xa_asm_proper_list_p(al_cdr(Op)))) of
                true -> Mn = string:lowercase(al_str(al_car(Op))),
                Id = xa_op_id(Mn),
                Args = al_cdr(Op),
                N = xa_list_len(Args),
                case (N =:= 0) of
                    true -> ['xa-op0', Id];
                    false -> case (N =:= 1) of
                        true -> ['xa-op1', Id, al_nth(0, Args)];
                        false -> case (N =:= 2) of
                            true -> ['xa-op2', Id, al_nth(0, Args), al_nth(1, Args)];
                            false -> case (N =:= 3) of
                                true -> ['xa-op3', Id, al_nth(0, Args), al_nth(1, Args), al_nth(2, Args)];
                                false -> error(("xa-asm: invalid operand count for " ++ Mn))
                            end
                        end
                    end
                end;
                false -> error("xa-asm: invalid instruction form")
            end
        end
    end.

%% Tail-recursively expand every step in an xa-asm body into a list of ->> pipeline forms.
xa_asm_steps_loop(Ops, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_asm_steps_loop(al_cdr(Ops), al_cons(xa_asm_step(al_car(Ops)), Acc))
    end.

%% Compile-time macro threading x86-64 IR instructions onto a reverse accumulator via ->>.
% @macro
xa_asm(Acc, Ops) ->
    ['->>' | al_cons(Acc, xa_asm_steps_loop(Ops, nil))].

%% Lower one xa-emit step into an xa-cmod-emit call or pass through a valid xa-* module helper.
xa_emit_step(Op) ->
    case (is_atom(Op) andalso (not (Op =:= nil orelse Op =:= [])) andalso (not (Op =:= true))) of
        true -> case al_truthy(xa_asm_forbid_nested_p(Op)) of
            true -> error(("xa-emit: nested macro step not allowed: " ++ al_str(Op)));
            false -> Op
        end;
        false -> case ((is_list(Op) andalso Op =/= []) andalso al_truthy(xa_asm_is_xa_sym_p(al_car(Op)))) of
            true -> case al_truthy(xa_asm_forbid_nested_p(al_car(Op))) of
                true -> error(("xa-emit: nested macro step not allowed: " ++ al_str(al_car(Op))));
                false -> Op
            end;
            false -> case ((is_list(Op) andalso Op =/= []) andalso
                is_atom(al_car(Op)) andalso
                al_truthy(xa_asm_proper_list_p(al_cdr(Op)))) of
                true -> Mn = string:lowercase(al_str(al_car(Op))),
                Id = xa_op_id(Mn),
                Args = al_cdr(Op),
                N = xa_list_len(Args),
                case (N > 4) of
                    true -> error(("xa-emit: invalid operand count for " ++ Mn));
                    false -> ['xa-cmod-emit', [list | al_cons(Id, Args)]]
                end;
                false -> error("xa-emit: invalid instruction form")
            end
        end
    end.

%% Tail-recursively expand every step in an xa-emit body into a list of ->> pipeline forms.
xa_emit_steps_loop(Ops, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_emit_steps_loop(al_cdr(Ops), al_cons(xa_emit_step(al_car(Ops)), Acc))
    end.

%% Compile-time macro threading x86-64 IR instructions directly onto a compiler module state via ->>.
% @macro
xa_emit(Mod, Ops) ->
    ['->>' | al_cons(Mod, xa_emit_steps_loop(Ops, nil))].

%% Linear membership test over small keyword, register, and label lists.
% -spec xa_sys_memq(A, list(A)) -> boolean().
xa_sys_memq(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> true;
            false -> xa_sys_memq(X, al_cdr(Xs))
        end
    end.

%% Emit cnt pushes of rax (= tag 7 nil) to zero-initialize large GC root frames.
xa_rt_pro_loop(Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> Acc;
        false ->
            Buf = xa_asm(Acc, [push(0)]),
            xa_rt_pro_loop((Cnt - 1), Buf)
    end.

%% Emit cnt compact push-imm 7 instructions to initialize small GC root slots to nil.
xa_rt_pro_push7_loop(Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> Acc;
        false ->
            Buf = xa_asm(Acc, [push_i(7)]),
            xa_rt_pro_push7_loop((Cnt - 1), Buf)
    end.

%% Initialize extra GC-traced stack frame slots with tagged nil (7) using inline pushes or rax.
xa_rt_pro_slots(Extra, Acc) ->
    case (Extra =< 0) of
        true -> Acc;
        false -> case (Extra =< 4) of
            true -> xa_rt_pro_push7_loop(Extra, Acc);
            false -> Buf = xa_asm(Acc, [mov_ri(0, 7)]),
            xa_rt_pro_loop(Extra, Buf)
        end
    end.

%% Emit the standard Alien runtime GC-scannable frame prologue: push rbp, nslots tag, rbx/r14/r15, nil slots, and raw scratch.
%% A frame needing more GC slots than the walkers scan fails the compile (`xa-frame-slots-check`).
xa_rt_pro_with(Nslots, Rawb, Acc) ->
    _N = xa_frame_slots_check(Nslots),
    Buf = xa_asm(Acc, [push(5)]),
    Buf_1 = xa_asm(Buf, [mov_rr(5, 4)]),
    Buf_2 = xa_asm(Buf_1, [push_i(Nslots)]),
    Buf_3 = xa_asm(Buf_2, [push(3)]),
    Buf_4 = xa_asm(Buf_3, [push(14)]),
    Buf_5 = xa_asm(Buf_4, [push(15)]),
    Extra = (Nslots - 3),
    Buf_6 = xa_rt_pro_slots(Extra, Buf_5),
    case (Rawb > 0) of
        true -> xa_asm(Buf_6, [sub_ri(4, Rawb)]);
        false -> Buf_6
    end.

%% Emit the standard Alien runtime frame epilogue restoring r15/r14/rbx/rsp/rbp and returning.
xa_rt_epi_onto(Acc) ->
    xa_asm(
        Acc,
        [mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), ret()]
    ).

%% Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl (shared by the
%% portable-runtime and AIR XAO data emitters).
xa_rt_data_cstr(Lbl, Text, Acc) ->
    xa_asm(Acc, [label(Lbl), ascii(Text), zero_bytes(1), align8()]).

%% Emit a labeled 64-bit integer scalar word into .data.
xa_rt_data_q(Lbl, Val, Acc) ->
    Buf = xa_asm(Acc, [label(Lbl)]),
    xa_asm(Buf, [quad_data(Val)]).

%% Convert a 0-based local frame slot index to its negative rbp byte offset below the saved prologue registers
%% (shared by the buffer-based init/quote emitters).
% -spec xa_slot_off(integer()) -> integer().
xa_slot_off(Slot) ->
    S8 = (Slot * 8),
    (-40 - S8).

%% Largest GC slot count a counted frame may declare in its `[fp-8]` header: the runtime GC stack walkers scan a frame
%% only while that header is below 65536, so the slots of a larger frame would never be traced or updated.
% -spec xa_frame_max_slots() -> integer().
xa_frame_max_slots() ->
    65535.

%% Return `nslots` when a counted frame of that many GC slots stays within `xa-frame-max-slots`; otherwise fail the
%% compile, since the GC would silently skip the whole frame and leave its objects stale after the first collection.
% -spec xa_frame_slots_check(integer()) -> integer().
xa_frame_slots_check(Nslots) ->
    case (Nslots > xa_frame_max_slots()) of
        true -> error(("Frame error: a counted GC frame needs " ++ (al_str(Nslots) ++ " slots, above the 65535 the GC stack walkers scan (nest quoted literals less deeply or split the function)")));
        false -> Nslots
    end.

%% Highest init-frame GC slot a quoted `#(...)` literal may stage its elements in for one `rt_b_vec` call (16 KiB of
%% slots, half the 4096-slot sandbox frame cap). A literal whose `n` staging slots would end past it is built in place in
%% a heap vector instead (one slot), which keeps every startup init frame small and far below `xa-frame-max-slots`
%% however wide its quoted vectors are.
% -spec xa_init_qvec_slot_budget() -> integer().
xa_init_qvec_slot_budget() ->
    2048.

%% True when a quoted vector literal of `n` elements whose staging slots start at init-frame slot `slot` evaluates its
%% elements into consecutive GC slots for `rt_b_vec`; nil selects the in-place build (`rt_w2p_alloc_vec_nil`, then one
%% `rt_rem_slot` barrier store per element). Every x86-64 and AArch64 quote emitter and slot counter uses this test.
% -spec xa_init_qvec_staged_p(integer(), integer()) -> boolean().
xa_init_qvec_staged_p(Slot, N) ->
    (al_wrap((Slot + N)) =< xa_init_qvec_slot_budget()).

%% Emits one static 40-byte first-class builtin closure descriptor (header 10272, entry label, arity, nenv=0, self=nil),
%% self-aligned to 8 bytes: its tagged value is address + 4, so an odd start after an unaligned record reads as tag 5.
xa_rt_data_bclo(Clbl, Flbl, Arity, Acc) ->
    xa_asm(
        Acc,
        [align8(), label(Clbl), quad_data(10272), quad_label(Flbl), quad_data(Arity), quad_data(0), quad_data(7)]
    ).

%% Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words.
xa_rt_act_emit_u32s_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            W0 = al_car(Xs),
            W1 = al_nth(1, Xs),
            Q = ((W1 * 4294967296) + W0),
            xa_rt_act_emit_u32s_onto(al_cdr(al_cdr(Xs)), xa_asm(Acc, [quad_data(Q)]))
    end.

%% Return the 64 FIPS 180-4 SHA-256 round constants K[0..63].
xa_rt_act_sha_k_list() ->
    [
        1116352408,
        1899447441,
        3049323471,
        3921009573,
        961987163,
        1508970993,
        2453635748,
        2870763221,
        3624381080,
        310598401,
        607225278,
        1426881987,
        1925078388,
        2162078206,
        2614888103,
        3248222580,
        3835390401,
        4022224774,
        264347078,
        604807628,
        770255983,
        1249150122,
        1555081692,
        1996064986,
        2554220882,
        2821834349,
        2952996808,
        3210313671,
        3336571891,
        3584528711,
        113926993,
        338241895,
        666307205,
        773529912,
        1294757372,
        1396182291,
        1695183700,
        1986661051,
        2177026350,
        2456956037,
        2730485921,
        2820302411,
        3259730800,
        3345764771,
        3516065817,
        3600352804,
        4094571909,
        275423344,
        430227734,
        506948616,
        659060556,
        883997877,
        958139571,
        1322822218,
        1537002063,
        1747873779,
        1955562222,
        2024104815,
        2227730452,
        2361852424,
        2428436474,
        2756734187,
        3204031479,
        3329325298
    ].

%% Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
%% Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
xa_rt_act_emit_shani_group_onto(G, Acc) ->
    M0 = (3 + (G band 3)),
    M1 = (3 + ((G + 1) band 3)),
    M3 = (3 + ((G + 3) band 3)),
    Koff = (G * 16),
    A1 = case (G < 4) of
        true -> xa_asm(Acc, [movdqu_xm(M0, 6, Koff), pshufb_xx(M0, 8)]);
        false -> Acc
    end,
    A2 = xa_asm(A1, [movdqu_xm(0, 8, Koff), paddd_xx(0, M0), sha256rnds2_xx(2, 1)]),
    A3 = case ((G >= 3) andalso (G =< 14)) of
        true -> xa_asm(A2, [movdqa_xx(7, M0), palignr_xxi(7, M3, 4), paddd_xx(M1, 7), sha256msg2_xx(M1, M0)]);
        false -> A2
    end,
    A4 = xa_asm(A3, [pshufd_xxi(0, 0, 14), sha256rnds2_xx(1, 2)]),
    case ((G >= 1) andalso (G =< 12)) of
        true -> xa_asm(A4, [sha256msg1_xx(M3, M0)]);
        false -> A4
    end.

%% Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63).
xa_rt_act_emit_shani_groups_loop(G, Acc) ->
    case (G >= 16) of
        true -> Acc;
        false -> xa_rt_act_emit_shani_groups_loop((G + 1), xa_rt_act_emit_shani_group_onto(G, Acc))
    end.

%% Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
%% Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
xa_rt_act_emit_shani_64rounds_onto(Acc) ->
    _Th1 = xa_asm(Acc, [movdqa_xx(9, 1), movdqa_xx(10, 2)]),
    _Th2 = xa_rt_act_emit_shani_groups_loop(0, _Th1),
    _Th3 = xa_op2("paddd-xx", 1, 9, _Th2),
    xa_op2("paddd-xx", 2, 10, _Th3).

%% Compare two equal-length strings right-to-left so label suffixes (e.g. .L123) diverge immediately.
% -spec xa_str_cmp_rev(string(), string(), integer()) -> integer().
xa_str_cmp_rev(S1, S2, Idx) ->
    case (Idx < 0) of
        true -> 0;
        false ->
            C1 = al_at(S1, Idx),
            C2 = al_at(S2, Idx),
            case (C1 < C2) of
                true -> -1;
                false -> case (C1 > C2) of
                    true -> 1;
                    false -> xa_str_cmp_rev(S1, S2, al_wrap((Idx - 1)))
                end
            end
    end.

%% Fast length-first, reverse-byte string comparator providing a total order for AVL symbol trees.
% -spec xa_str_cmp(string(), string()) -> integer().
xa_str_cmp(S1, S2) ->
    case (S1 =:= S2) of
        true -> 0;
        false ->
            L1 = al_len(S1),
            L2 = al_len(S2),
            case (L1 < L2) of
                true -> -1;
                false -> case (L1 > L2) of
                    true -> 1;
                    false -> xa_str_cmp_rev(S1, S2, al_wrap((L1 - 1)))
                end
            end
    end.

%% Return the greater of two numbers (used for AVL subtree height maintenance).
xa_max2(X, Y) ->
    case (X > Y) of
        true -> X;
        false -> Y
    end.

%% Insert or update a key-value entry in an immutable Stage-0 AVL map.
xa_avl_put(K, V, Tr) ->
    al_put(case (Tr =:= nil orelse Tr =:= []) of
    true -> #{};
    false -> Tr
end, K, V).

%% Look up a string key in an AVL tree, returning (t . val) if present or nil if absent.
xa_avl_get(K, Tr) ->
    case (Tr =:= nil orelse Tr =:= []) of
        true -> nil;
        false ->
            V = maps:get(K, Tr, nil),
            case (V =:= nil orelse V =:= []) of
                true ->
                    case maps:is_key(K, Tr) of
                        true -> [true];
                        false -> nil
                    end;
                false -> al_cons(true, V)
            end
    end.

%% Look up a key in a hash-map symbol table, returning (t . val) to disambiguate stored nil from absent.
xa_sb_get(S, Sb) ->
    case (Sb =:= nil orelse Sb =:= []) of
        true -> nil;
        false ->
            V = maps:get(S, Sb, nil),
            case (V =:= nil orelse V =:= []) of
                true ->
                    case maps:is_key(S, Sb) of
                        true -> [true];
                        false -> nil
                    end;
                false -> al_cons(true, V)
            end
    end.

%% Insert or update a key in a hash-map symbol table, lazily allocating the map when nil.
xa_sb_put(S, V, Sb) ->
    al_put(case (Sb =:= nil orelse Sb =:= []) of
    true -> #{};
    false -> Sb
end, S, V).

%% Non-consing lookup: returns the stored value directly (nil if absent).
%% ONLY use on maps whose stored values are never nil (else absent vs nil is ambiguous).
xa_sb_get_val(S, Sb) ->
    case (Sb =:= nil orelse Sb =:= []) of
        true -> nil;
        false -> maps:get(S, Sb, nil)
    end.

%% Non-consing membership test.
xa_sb_has_p(S, Sb) ->
    case (Sb =:= nil orelse Sb =:= []) of
        true -> nil;
        false -> maps:is_key(S, Sb)
    end.

%% Record a label's address/entry in the assembler label map, lazily creating the map if nil.
xa_lbl_put(Lbl, V, Ltbl) ->
    al_put(case (Ltbl =:= nil orelse Ltbl =:= []) of
    true -> #{};
    false -> Ltbl
end, Lbl, V).

%% Map x86-64 GPR number 0..15 to its 64-bit Intel/GAS register name (rax..r15).
% -spec xa_reg_name(integer()) -> string().
xa_reg_name(R) ->
    case R of
        0 -> "rax";
        1 -> "rcx";
        2 -> "rdx";
        3 -> "rbx";
        4 -> "rsp";
        5 -> "rbp";
        6 -> "rsi";
        7 -> "rdi";
        8 -> "r8";
        9 -> "r9";
        10 -> "r10";
        11 -> "r11";
        12 -> "r12";
        13 -> "r13";
        14 -> "r14";
        _ -> "r15"
    end.

%% Map x86-64 GPR number 0..15 to its low 8-bit register name (al..r15b).
% -spec xa_reg8_name(integer()) -> string().
xa_reg8_name(R) ->
    case R of
        0 -> "al";
        1 -> "cl";
        2 -> "dl";
        3 -> "bl";
        4 -> "spl";
        5 -> "bpl";
        6 -> "sil";
        7 -> "dil";
        8 -> "r8b";
        9 -> "r9b";
        10 -> "r10b";
        11 -> "r11b";
        12 -> "r12b";
        13 -> "r13b";
        14 -> "r14b";
        _ -> "r15b"
    end.

%% Map x86-64 GPR number 0..15 to its 32-bit register name (eax..r15d).
% -spec xa_reg32_name(integer()) -> string().
xa_reg32_name(R) ->
    case R of
        0 -> "eax";
        1 -> "ecx";
        2 -> "edx";
        3 -> "ebx";
        4 -> "esp";
        5 -> "ebp";
        6 -> "esi";
        7 -> "edi";
        8 -> "r8d";
        9 -> "r9d";
        10 -> "r10d";
        11 -> "r11d";
        12 -> "r12d";
        13 -> "r13d";
        14 -> "r14d";
        _ -> "r15d"
    end.

%% Map x86-64 GPR number 0..15 to its 16-bit register name (ax..r15w).
% -spec xa_reg16_name(integer()) -> string().
xa_reg16_name(R) ->
    case R of
        0 -> "ax";
        1 -> "cx";
        2 -> "dx";
        3 -> "bx";
        4 -> "sp";
        5 -> "bp";
        6 -> "si";
        7 -> "di";
        8 -> "r8w";
        9 -> "r9w";
        10 -> "r10w";
        11 -> "r11w";
        12 -> "r12w";
        13 -> "r13w";
        14 -> "r14w";
        _ -> "r15w"
    end.

%% Format an XMM vector register index as its Intel/GAS name (xmm0..xmm15).
% -spec xa_xmm_name(integer()) -> string().
xa_xmm_name(R) ->
    ("xmm" ++ al_str(R)).

%% Format a YMM AVX register index as its Intel/GAS name (ymm0..ymm15).
% -spec xa_ymm_name(integer()) -> string().
xa_ymm_name(R) ->
    ("ymm" ++ al_str(R)).

%% Map a condition-code mnemonic string (o/b/e/l/g/...) to its 4-bit x86-64 opcode nibble 0..15.
% -spec xa_cc_code(string()) -> integer().
xa_cc_code(Cc) ->
    case (al_len(Cc) =:= 0) of
        true -> 15;
        false ->
            case al_at(Cc, 0) of
                110 -> case (Cc =:= "ne") of
                    true -> 5;
                    false -> case (Cc =:= "no") of
                        true -> 1;
                        false -> case (Cc =:= "ns") of
                            true -> 9;
                            false -> 15
                        end
                    end
                end;
                101 -> case (Cc =:= "e") of
                    true -> 4;
                    false -> 15
                end;
                108 -> case (Cc =:= "l") of
                    true -> 12;
                    false -> case (Cc =:= "le") of
                        true -> 14;
                        false -> 15
                    end
                end;
                103 -> case (Cc =:= "ge") of
                    true -> 13;
                    false -> 15
                end;
                97 -> case (Cc =:= "a") of
                    true -> 7;
                    false -> case (Cc =:= "ae") of
                        true -> 3;
                        false -> 15
                    end
                end;
                98 -> case (Cc =:= "b") of
                    true -> 2;
                    false -> case (Cc =:= "be") of
                        true -> 6;
                        false -> 15
                    end
                end;
                111 -> case (Cc =:= "o") of
                    true -> 0;
                    false -> 15
                end;
                115 -> case (Cc =:= "s") of
                    true -> 8;
                    false -> 15
                end;
                _ -> 15
            end
    end.

%% Format the low 8 bits of an integer as a two-character lowercase hex string via table slice.
% -spec xa_hex_byte(integer()) -> string().
xa_hex_byte(B) ->
    U = (B band 255),
    Off = al_wrap((U bsl 1)),
    al_sub("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", Off, al_wrap((Off + 2))).

%% Build a hex string of cnt zero bytes using 8-byte chunks for fast padding.
% -spec xa_hex_zeros_loop(integer(), xa_ir_str_list()) -> string().
xa_hex_zeros_loop(Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> xa_join_rev(Acc);
        false -> case (Cnt >= 8) of
            true -> xa_hex_zeros_loop(al_wrap((Cnt - 8)), al_cons("0000000000000000", Acc));
            false -> xa_hex_zeros_loop(al_wrap((Cnt - 1)), al_cons("00", Acc))
        end
    end.

%% Tail-recursively hex-encode bytes of an ASCII/raw string slice into a chunk accumulator.
% -spec xa_hex_str_loop(string(), integer(), integer(), xa_ir_str_list()) -> string().
xa_hex_str_loop(S, Idx, Lim, Acc) ->
    case (Idx >= Lim) of
        true -> xa_join_rev(Acc);
        false ->
            Cc = al_at(S, Idx),
            xa_hex_str_loop(S, al_wrap((Idx + 1)), Lim, al_cons(xa_hex_byte(Cc), Acc))
    end.

%% Encode a raw byte string into lowercase hex for ELF hex output.
% -spec xa_hex_ascii(string()) -> string().
xa_hex_ascii(S) ->
    xa_hex_str_loop(S, 0, al_len(S), nil).

%% Pack 1 machine-code byte into a tagged fixnum chunk (byte count 1 in bits 56..63).
% -spec xa_pk1(integer()) -> integer().
xa_pk1(B0) ->
    (72057594037927936 bor (B0 band 255)).

%% Pack 2 machine-code bytes little-endian into a single fixnum chunk (length 2 in high byte).
% -spec xa_pk2(integer(), integer()) -> integer().
xa_pk2(B0, B1) ->
    (144115188075855872 bor ((B0 band 255) bor al_wrap(((B1 band 255) bsl 8)))).

%% Pack 3 machine-code bytes little-endian into a single fixnum chunk (length 3 in high byte).
% -spec xa_pk3(integer(), integer(), integer()) -> integer().
xa_pk3(B0, B1, B2) ->
    (216172782113783808 bor ((B0 band 255) bor (al_wrap(((B1 band 255) bsl 8)) bor al_wrap(((B2 band 255) bsl 16))))).

%% Pack 4 machine-code bytes little-endian into a single fixnum chunk (length 4 in high byte).
% -spec xa_pk4(integer(), integer(), integer(), integer()) -> integer().
xa_pk4(B0, B1, B2, B3) ->
    (288230376151711744 bor ((B0 band 255) bor (al_wrap(((B1 band 255) bsl 8)) bor (al_wrap(((B2 band 255) bsl 16)) bor al_wrap(((B3 band 255) bsl 24)))))).

%% Pack 5 machine-code bytes little-endian into a single fixnum chunk (length 5 in high byte).
% -spec xa_pk5(integer(), integer(), integer(), integer(), integer()) -> integer().
xa_pk5(B0, B1, B2, B3, B4) ->
    (360287970189639680 bor ((B0 band 255) bor (al_wrap(((B1 band 255) bsl 8)) bor (al_wrap(((B2 band 255) bsl 16)) bor (al_wrap(((B3 band 255) bsl 24)) bor al_wrap(((B4 band 255) bsl 32))))))).

%% Pack 6 machine-code bytes little-endian into a single fixnum chunk (length 6 in high byte).
% -spec xa_pk6(integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
xa_pk6(B0, B1, B2, B3, B4, B5) ->
    (432345564227567616 bor ((B0 band 255) bor (al_wrap(((B1 band 255) bsl 8)) bor (al_wrap(((B2 band 255) bsl 16)) bor (al_wrap(((B3 band 255) bsl 24)) bor (al_wrap(((B4 band 255) bsl 32)) bor al_wrap(((B5 band 255) bsl 40)))))))).

%% Pack a little-endian 32-bit word into a 4-byte fixnum chunk (length 4 in bits 56..63).
% -spec xa_pk_u32(integer()) -> integer().
xa_pk_u32(N) ->
    (288230376151711744 bor (N band 4294967295)).

%% Pack 1 prefix/opcode byte followed by a little-endian 32-bit word into a 5-byte fixnum chunk.
% -spec xa_pk1_u32(integer(), integer()) -> integer().
xa_pk1_u32(B0, N) ->
    (360287970189639680 bor ((B0 band 255) bor al_wrap(((N band 4294967295) bsl 8)))).

%% Pack 2 prefix/opcode bytes followed by a little-endian 32-bit word into a 6-byte fixnum chunk.
% -spec xa_pk2_u32(integer(), integer(), integer()) -> integer().
xa_pk2_u32(B0, B1, N) ->
    (432345564227567616 bor ((B0 band 255) bor (al_wrap(((B1 band 255) bsl 8)) bor al_wrap(((N band 4294967295) bsl 16))))).

%% Pack 3 prefix/opcode/ModRM bytes followed by a little-endian 32-bit word into a 7-byte fixnum chunk.
% -spec xa_pk3_u32(integer(), integer(), integer(), integer()) -> integer().
xa_pk3_u32(B0, B1, B2, N) ->
    (504403158265495552 bor ((B0 band 255) bor (al_wrap(((B1 band 255) bsl 8)) bor (al_wrap(((B2 band 255) bsl 16)) bor al_wrap(((N band 4294967295) bsl 24)))))).

%% Emit a 64-bit little-endian integer as two 4-byte packed chunks onto the raw byte stream.
xa_push_u64_raw(N, Acc) ->
    case ((N >= 0) andalso (N =< 1152921504606846975)) of
        true ->
            Lo = (N band 4294967295),
            Hi = (N bsr 32),
            [xa_pk_u32(Hi) | al_cons(xa_pk_u32(Lo), Acc)];
        false ->
            Lo_1 = al_mod(N, 4294967296),
            Diff = (N - Lo_1),
            Q = al_div(Diff, 4294967296),
            Hi_1 = al_mod(Q, 4294967296),
            A1 = al_cons(xa_pk_u32(Lo_1), Acc),
            al_cons(xa_pk_u32(Hi_1), A1)
    end.

%% Emit cnt bytes of NOP alignment padding as few instructions using pre-packed 1..7-byte fixnum chunks: the
%% recommended multi-byte forms 0F 1F /0 (3..7 bytes) and 90 / 90 90 for 1..2, so fall-through paths decode fast.
xa_push_nops_raw(Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> Acc;
        false -> case (Cnt >= 7) of
            true -> xa_push_nops_raw(al_wrap((Cnt - 7)), al_cons(504403158273892111, Acc));
            false -> case Cnt of
                6 -> al_cons(432345565370453862, Acc);
                5 -> al_cons(360287970194104079, Acc);
                4 -> al_cons(288230376155913999, Acc);
                3 -> al_cons(216172782113791759, Acc);
                2 -> al_cons(144115188075892880, Acc);
                _ -> al_cons(72057594037928080, Acc)
            end
        end
    end.

%% Test whether an integer fits in unsigned 32-bit range [0, 2^32 - 1] (enables shorter mov r32, imm32).
xa_u32_fits(N) ->
    ((N >= 0) andalso (N =< 4294967295)).

%% Test whether an integer fits in signed 32-bit range [-2^31, 2^31 - 1].
xa_i32_fits(N) ->
    ((N >= -2147483648) andalso (N =< 2147483647)).

%% Assert that a displacement, immediate, or branch offset fits in signed 32-bit range.
xa_chk_i32(N, Ctx) ->
    case al_truthy(xa_i32_fits(N)) of
        true -> N;
        false -> error(("32-bit immediate/disp/rel out of range: " ++ Ctx))
    end.

%% Verifies a signed 32-bit relocation fits in `i32`, formatting the label name only on overflow to keep the hot path allocation-free.
% local
% -spec xa_chk_i32_lbl(integer(), any()) -> any().
xa_chk_i32_lbl(N, Lbl) ->
    case ((N >= -2147483648) andalso (N =< 2147483647)) of
        true -> N;
        false -> error(("32-bit immediate/disp/rel out of range: " ++ xa_gas_lbl(Lbl)))
    end.

%% Test whether a displacement, immediate, or short-branch offset fits in signed 8-bit [-128, 127].
% -spec xa_i8_fits(integer()) -> boolean().
xa_i8_fits(N) ->
    ((N >= -128) andalso (N =< 127)).

%% Return 1 if register index is extended (r8..r15 / xmm8..xmm15), else 0 for REX/VEX encoding.
% -spec xa_reg_hi(integer()) -> integer().
xa_reg_hi(R) ->
    case (R >= 8) of
        true -> 1;
        false -> 0
    end.

%% Extract the low 3-bit hardware register encoding field (0..7).
% -spec xa_reg_lo(integer()) -> integer().
xa_reg_lo(R) ->
    (R band 7).

%% Compose an x86-64 REX prefix byte (0x40 | W<<3 | R<<2 | X<<1 | B).
% -spec xa_rex(integer(), integer(), integer(), integer()) -> integer().
xa_rex(W, R, X, B) ->
    (64 bor (al_wrap((W bsl 3)) bor (al_wrap((R bsl 2)) bor (al_wrap((X bsl 1)) bor B)))).

%% Encodes a 64-bit x86-64 REX.W (`0x48`) prefix byte with `R` and `B` high-register bits and `X=0`.
% -spec xa_rex_w1(integer(), integer()) -> integer().
xa_rex_w1(Rhi, Bhi) ->
    (72 bor (al_wrap((Rhi bsl 2)) bor Bhi)).

%% Encodes an x86-64 REX prefix byte with configurable `W`, `R`, and `B` bits and `X=0`.
% -spec xa_rex_rb(integer(), integer(), integer()) -> integer().
xa_rex_rb(W, Rhi, Bhi) ->
    ((64 bor al_wrap((W bsl 3))) bor (al_wrap((Rhi bsl 2)) bor Bhi)).

%% Encodes a 64-bit REX.W (`0x48`) prefix byte with only the `B` register-extension bit set.
% -spec xa_rex_b(integer()) -> integer().
xa_rex_b(Bhi) ->
    (72 bor Bhi).

%% Compose an x86-64 ModR/M byte (mod<<6 | reg<<3 | rm).
% -spec xa_modrm(integer(), integer(), integer()) -> integer().
xa_modrm(M, Reg, Rm) ->
    (al_wrap((M bsl 6)) bor (al_wrap((Reg bsl 3)) bor Rm)).

%% O1 streaming peephole emitter: folds push/pop, jmp-to-next-label, redundant movs, and dead imm loads.
%% It has no lookahead, so only flag-preserving shifts by 0 are dropped here (never `add/sub/or/xor r, 0`).
xa_peep_emit(Ins, Acc) ->
    Op2 = al_car(Ins),
    case (Acc =:= nil orelse Acc =:= []) of
        true ->
            case Op2 of
                AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 94 -> case (al_car(al_cdr(Ins)) =:= al_car(al_cdr(al_cdr(Ins)))) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end;
                AlCase_2 when AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36 -> case (al_car(al_cdr(al_cdr(Ins))) =:= 0) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end;
                _ -> al_cons(Ins, Acc)
            end;
        false ->
            Prev = al_car(Acc),
            Op1 = al_car(Prev),
            case Op2 of
                0 -> case (((Op1 =:= 7) orelse (Op1 =:= 8)) andalso (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins)))) of
                    true -> al_cons(Ins, al_cdr(Acc));
                    false -> al_cons(Ins, Acc)
                end;
                1 -> case (al_car(al_cdr(Ins)) =:= al_car(al_cdr(al_cdr(Ins)))) of
                    true -> Acc;
                    false -> case (Op1 =:= 1) of
                        true -> xa_peep_fold_movmov(Prev, Ins, Acc);
                        false -> case ((Op1 =:= 4) andalso (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins)))) of
                            true -> xa_peep_emit(Ins, al_cdr(Acc));
                            false -> al_cons(Ins, Acc)
                        end
                    end
                end;
                2 -> case ((Op1 =:= 3) andalso
                    (al_car(al_cdr(Prev)) =:= 5) andalso
                    (al_car(al_cdr(al_cdr(Ins))) =:= 5) andalso
                    (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(al_cdr(Ins)))))) of
                    true -> xa_peep_fold_storeload(al_car(al_cdr(al_cdr(al_cdr(Prev)))), al_car(al_cdr(Ins)), Acc);
                    false -> case ((Op1 =:= 2) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins)))) andalso
                        (al_car(al_cdr(al_cdr(al_cdr(Prev)))) =:= al_car(al_cdr(al_cdr(al_cdr(Ins))))) andalso
                        (not (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Prev)))))) of
                        true -> Acc;
                        false -> case (al_car(al_cdr(al_cdr(Ins))) =:= 5) of
                            true ->
                                Fw = xa_peep_fwd_storeload2(Ins, Acc),
                                case (Fw =:= nil orelse Fw =:= []) of
                                    true -> al_cons(Ins, Acc);
                                    false -> Fw
                                end;
                            false -> al_cons(Ins, Acc)
                        end
                    end
                end;
                4 -> case (((Op1 =:= 4) orelse (Op1 =:= 1)) andalso (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins)))) of
                    true -> xa_peep_emit(Ins, al_cdr(Acc));
                    false -> al_cons(Ins, Acc)
                end;
                AlCase_3 when AlCase_3 =:= 34; AlCase_3 =:= 35; AlCase_3 =:= 36 -> case (al_car(al_cdr(al_cdr(Ins))) =:= 0) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end;
                19 -> case (Op1 =:= 18) of
                    true -> xa_peep_fold_pp(al_car(al_cdr(Prev)), al_car(al_cdr(Ins)), al_cdr(Acc));
                    false -> al_cons(Ins, Acc)
                end;
                79 -> case ((Op1 =:= 79) andalso
                    (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                    (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins))))) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end;
                80 -> case (((Op1 =:= 79) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Ins)))) andalso
                        (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(Ins)))) orelse
                    ((Op1 =:= 80) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins)))))) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end;
                94 -> case (al_car(al_cdr(Ins)) =:= al_car(al_cdr(al_cdr(Ins)))) of
                    true -> Acc;
                    false -> case ((Op1 =:= 94) andalso
                        (((al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Ins)))) andalso
                                (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(Ins)))) orelse
                            ((al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                                (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins))))))) of
                        true -> Acc;
                        false -> al_cons(Ins, Acc)
                    end
                end;
                _ -> al_cons(Ins, Acc)
            end
    end.

%% O1 peephole rule canceling back-to-back inverse or overwritten mov-rr pairs.
xa_peep_fold_movmov(Prev, Ins, Acc) ->
    P1 = al_car(al_cdr(Prev)),
    P2 = al_car(al_cdr(al_cdr(Prev))),
    I1 = al_car(al_cdr(Ins)),
    I2 = al_car(al_cdr(al_cdr(Ins))),
    case ((P1 =:= I2) andalso (P2 =:= I1)) of
        true -> Acc;
        false -> case (P1 =:= I1) of
            true -> case (P2 =:= I2) of
                true -> Acc;
                false -> case (not (I2 =:= I1)) of
                    true -> xa_peep_emit(Ins, al_cdr(Acc));
                    false -> al_cons(Ins, Acc)
                end
            end;
            false -> al_cons(Ins, Acc)
        end
    end.

%% Fold push src; pop dst into nothing (same reg) or mov-rr dst, src during O1 peephole.
xa_peep_fold_pp(Src, Dst, Acc) ->
    case (Src =:= Dst) of
        true -> Acc;
        false -> xa_peep_emit([1, Dst, Src], Acc)
    end.

%% Forward a value stored to [rbp+off] directly into an immediate reload from the same stack slot.
xa_peep_fold_storeload(Sreg, Dreg, Acc) ->
    case (Sreg =:= Dreg) of
        true -> Acc;
        false -> xa_peep_emit([1, Dreg, Sreg], Acc)
    end.

%% Detect flag-preserving no-op IR instructions (self-moves, shifts by 0) to drop anywhere. `add/sub/or/xor r, 0`
%% are NOT listed: they rewrite ZF/SF/PF/CF/OF, so they may only be elided when the next real instruction kills EFLAGS.
xa_peep_nop_p(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 94 -> (al_nth(1, Ins) =:= al_nth(2, Ins));
        AlCase_2 when AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36 -> (al_nth(2, Ins) =:= 0);
        _ -> nil
    end.

%% Tail-recursively drive the O1 peephole pass over an IR stream; returns `'xa-need-norm` if symbolic opcodes appear.
xa_peep_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            I1 = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(I1),
            case Op of
                AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 4; AlCase_1 =:= 19; AlCase_1 =:= 79; AlCase_1 =:= 80; AlCase_1 =:= 94 -> xa_peep_loop(R1, xa_peep_emit(I1, Acc));
                AlCase_2 when AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36 -> case (al_nth(2, I1) =:= 0) of
                    true -> xa_peep_loop(R1, Acc);
                    false -> xa_peep_loop(R1, al_cons(I1, Acc))
                end;
                AlCase_3 when AlCase_3 =:= 11; AlCase_3 =:= 12; AlCase_3 =:= 32; AlCase_3 =:= 33 -> case ((al_nth(2, I1) =:= 0) andalso al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(R1)))) of
                    true -> xa_peep_loop(R1, Acc);
                    false -> xa_peep_loop(R1, al_cons(I1, Acc))
                end;
                _ -> case is_number(Op) of
                    true -> xa_peep_loop(R1, al_cons(I1, Acc));
                    false -> 'xa-need-norm'
                end
            end
    end.

%% Run the O1 peephole optimizer over an instruction list, normalizing symbolic opcodes lazily on demand.
xa_peephole(Insts) ->
    Res = xa_peep_loop(Insts, nil),
    case (Res =:= 'xa-need-norm') of
        true -> xa_peep_loop(xa_norm_insts_loop(Insts, nil), nil);
        false -> Res
    end.

%% Test whether an instruction is a direct jmp or jcc targeting a specific label.
xa_o2_branch_to_p(Ins, Lbl) ->
    Op = al_car(Ins),
    case ((Op =:= 7) orelse (Op =:= 8)) of
        true -> (al_nth(1, Ins) =:= Lbl);
        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
            true -> (al_nth(2, Ins) =:= Lbl);
            false -> nil
        end
    end.

%% Test whether an instruction unconditionally overwrites a register without reading it first.
xa_o2_overwrites_reg_p(Ins, Reg) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 4; AlCase_1 =:= 16 -> (al_nth(1, Ins) =:= Reg);
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 2; AlCase_2 =:= 14 -> ((al_nth(1, Ins) =:= Reg) andalso (not (al_nth(2, Ins) =:= Reg)));
        _ -> nil
    end.

%% Advance past consecutive numeric label definitions to inspect the first real instruction at that address.
xa_o2_skip_labels(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 0) of
            true -> xa_o2_skip_labels(al_cdr(Xs));
            false -> Xs
        end
    end.

%% Promote a small jump-threading alist to a hash map when more than 8 labels are recorded.
xa_o2_fwd_alist_to_map(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            E = al_car(Xs),
            xa_o2_fwd_alist_to_map(al_cdr(Xs), al_put(M, al_car(E), al_cdr(E)))
    end.

%% Insert a label -> forward-target entry into the O2 jump-threading table (alist for <=8 entries, hash map above).
xa_o2_fwd_put(Lbl, Val, Tbl, Cnt) ->
    case (Cnt < 8) of
        true -> al_cons(al_cons(Lbl, Val), Tbl);
        false -> case (Cnt =:= 8) of
            true -> al_put(xa_o2_fwd_alist_to_map(lists:reverse(Tbl), #{}), Lbl, Val);
            false -> al_put(Tbl, Lbl, Val)
        end
    end.

%% Build the O2 jump-threading table mapping labels that land directly on jmp or ret to their targets;
%% returns `'xa-need-norm` if any symbolic (non-numeric) opcode is encountered.
xa_o2_build_fwd_loop(Xs, Tbl, Cnt) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Tbl;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> Nxt = xa_o2_skip_labels(al_cdr(Xs)),
                case (Nxt =:= nil orelse Nxt =:= []) of
                    true -> xa_o2_build_fwd_loop(al_cdr(Xs), Tbl, Cnt);
                    false ->
                        Lbl = al_nth(1, Ins),
                        Ni = al_car(Nxt),
                        Nop = al_car(Ni),
                        case (not is_number(Nop)) of
                            true -> 'xa-need-norm';
                            false -> case ((Nop =:= 7) orelse (Nop =:= 8)) of
                                true -> Dst = al_nth(1, Ni),
                                case (not (Lbl =:= Dst)) of
                                    true -> xa_o2_build_fwd_loop(al_cdr(Xs), xa_o2_fwd_put(Lbl, al_cons(1, Dst), Tbl, Cnt), al_wrap((Cnt + 1)));
                                    false -> xa_o2_build_fwd_loop(al_cdr(Xs), Tbl, Cnt)
                                end;
                                false -> case (Nop =:= 21) of
                                    true -> xa_o2_build_fwd_loop(al_cdr(Xs), xa_o2_fwd_put(Lbl, al_cons(2, true), Tbl, Cnt), al_wrap((Cnt + 1)));
                                    false -> xa_o2_build_fwd_loop(al_cdr(Xs), Tbl, Cnt)
                                end
                            end
                        end
                end;
                false -> case is_number(Op) of
                    true -> xa_o2_build_fwd_loop(al_cdr(Xs), Tbl, Cnt);
                    false -> 'xa-need-norm'
                end
            end
    end.

%% Chase up to hops entries in the O2 jump-threading table, collapsing jump chains and jmp-to-ret.
xa_o2_resolve_lbl(Lbl, Ftbl, Hops, Isjmp) ->
    case (Hops =< 0) of
        true -> al_cons(1, Lbl);
        false ->
            Ent = xa_lbl_get_val(Lbl, Ftbl),
            case (Ent =:= nil orelse Ent =:= []) of
                true -> al_cons(1, Lbl);
                false -> case (al_car(Ent) =:= 2) of
                    true -> case al_truthy(Isjmp) of
                        true -> al_cons(2, true);
                        false -> al_cons(1, Lbl)
                    end;
                    false -> Dst = al_cdr(Ent),
                    case (Dst =:= Lbl) of
                        true -> al_cons(1, Lbl);
                        false -> xa_o2_resolve_lbl(Dst, Ftbl, al_wrap((Hops - 1)), Isjmp)
                    end
                end
            end
    end.

%% Rewrite jmp/jcc targets through the O2 jump-threading table (converting jmp-to-ret into ret).
xa_o2_thread_inst(Ins, Ftbl) ->
    case (Ftbl =:= nil orelse Ftbl =:= []) of
        true -> Ins;
        false ->
            Op = al_car(Ins),
            case ((Op =:= 7) orelse (Op =:= 8)) of
                true -> Lbl = al_nth(1, Ins),
                Res = xa_o2_resolve_lbl(Lbl, Ftbl, 4, true),
                case (al_car(Res) =:= 2) of
                    true -> [21];
                    false -> case (not (al_cdr(Res) =:= Lbl)) of
                        true -> [7, al_cdr(Res)];
                        false -> Ins
                    end
                end;
                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                    true -> Lbl_1 = al_nth(2, Ins),
                    Res_1 = xa_o2_resolve_lbl(Lbl_1, Ftbl, 4, nil),
                    case (not (al_cdr(Res_1) =:= Lbl_1)) of
                        true -> [5, al_nth(1, Ins), al_cdr(Res_1)];
                        false -> Ins
                    end;
                    false -> Ins
                end
            end
    end.

%% Register-only instruction (no store, call, branch, label or implicit register) that a stack-slot reload may be
%% forwarded across: returns its destination register, -1 if it writes only flags, or nil if it is not such an op.
xa_peep_fwd_dst(X) ->
    case al_car(X) of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 4; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36; AlCase_1 =:= 37; AlCase_1 =:= 77; AlCase_1 =:= 61; AlCase_1 =:= 62; AlCase_1 =:= 38; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 44; AlCase_1 =:= 163 -> al_nth(1, X);
        AlCase_2 when AlCase_2 =:= 10; AlCase_2 =:= 13; AlCase_2 =:= 22; AlCase_2 =:= 28 -> -1;
        _ -> nil
    end.

%% Walk back over at most `k` already-emitted instructions looking for a store `mov [rbp+off], S` or prior load
%% `mov R, [rbp+off]` that a reload of [rbp+off] can be forwarded from; `wmask` accumulates registers written on the
%% way. Only register-only ops, conditional branches (fall-through path), and 8-byte stores (`mov-mr`/`mov-mi64`) to
%% OTHER, non-overlapping rbp slots may intervene; anything writing rbp is a blocker. Returns source reg, or nil.
xa_peep_fwd_find(Xs, Off, K, Wmask) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K =< 0)) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Op = al_car(X),
            case (Op =:= 3) of
                true -> case (not (al_nth(1, X) =:= 5)) of
                    true -> nil;
                    false -> case (al_nth(2, X) =:= Off) of
                        true -> Sr = al_nth(3, X),
                        case ((Sr =:= 5) orelse (Sr =:= 4) orelse (not ((Wmask band al_wrap((1 bsl (Sr band 63)))) =:= 0))) of
                            true -> nil;
                            false -> Sr
                        end;
                        false -> case ((al_wrap((al_nth(2, X) - Off)) >= 8) orelse (al_wrap((Off - al_nth(2, X))) >= 8)) of
                            true -> xa_peep_fwd_find(al_cdr(Xs), Off, al_wrap((K - 1)), Wmask);
                            false -> nil
                        end
                    end
                end;
                false -> case (Op =:= 142) of
                    true -> case ((al_nth(1, X) =:= 5) andalso
                        ((al_wrap((al_nth(2, X) - Off)) >= 8) orelse (al_wrap((Off - al_nth(2, X))) >= 8))) of
                        true -> xa_peep_fwd_find(al_cdr(Xs), Off, al_wrap((K - 1)), Wmask);
                        false -> nil
                    end;
                    false -> case (Op =:= 2) of
                        true -> Xd = al_nth(1, X),
                        case (Xd =:= 5) of
                            true -> nil;
                            false -> case ((al_nth(2, X) =:= 5) andalso
                                (al_nth(3, X) =:= Off) andalso
                                (not (Xd =:= 4)) andalso
                                ((Wmask band al_wrap((1 bsl (Xd band 63)))) =:= 0)) of
                                true -> Xd;
                                false -> xa_peep_fwd_find(al_cdr(Xs), Off, al_wrap((K - 1)), (Wmask bor al_wrap((1 bsl (Xd band 63)))))
                            end
                        end;
                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                            true -> xa_peep_fwd_find(al_cdr(Xs), Off, al_wrap((K - 1)), Wmask);
                            false -> Xd_1 = xa_peep_fwd_dst(X),
                            case (Xd_1 =:= nil orelse Xd_1 =:= []) of
                                true -> nil;
                                false -> case (Xd_1 =:= -1) of
                                    true -> xa_peep_fwd_find(al_cdr(Xs), Off, al_wrap((K - 1)), Wmask);
                                    false -> case (Xd_1 =:= 5) of
                                        true -> nil;
                                        false -> xa_peep_fwd_find(al_cdr(Xs), Off, al_wrap((K - 1)), (Wmask bor al_wrap((1 bsl (Xd_1 band 63)))))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Store/load-to-load forwarding: `mov [rbp+off], S` or `mov S, [rbp+off]` followed by `mov D, [rbp+off]` becomes
%% `mov D, S` (or drops the reload when D = S) when intervening instructions leave S and the slot intact (no GC).
%% Returns the new accumulator, or nil when the pattern does not apply.
xa_peep_fwd_storeload2(Ins, Acc) ->
    case ((Acc =:= nil orelse Acc =:= []) orelse (not (al_car(al_cdr(al_cdr(Ins))) =:= 5))) of
        true -> nil;
        false ->
            Sr = xa_peep_fwd_find(Acc, al_car(al_cdr(al_cdr(al_cdr(Ins)))), 8, 0),
            case (Sr =:= nil orelse Sr =:= []) of
                true -> nil;
                false -> case (Sr =:= al_car(al_cdr(Ins))) of
                    true -> Acc;
                    false -> al_cons([1, al_car(al_cdr(Ins)), Sr], Acc)
                end
            end
    end.

%% O2 peephole rule folding dead lea overwrites and combining lea + mov-rm/lea displacements within i32.
xa_peep_o2_fold_lea(Prev, Ins, Op2, Acc, Rem) ->
    case (al_nth(1, Prev) =:= al_nth(1, Ins)) of
        true ->
            case (Op2 =:= 4) of
                true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                false -> case ((Op2 =:= 1) andalso (not (al_nth(2, Ins) =:= al_nth(1, Ins)))) of
                    true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                    false -> case (((Op2 =:= 2) orelse (Op2 =:= 14)) andalso (al_nth(1, Prev) =:= al_nth(2, Ins))) of
                        true -> Sum = (al_nth(3, Prev) + al_nth(3, Ins)),
                        case al_truthy(xa_i32_fits(Sum)) of
                            true -> xa_peep_o2_emit([Op2, al_nth(1, Ins), al_nth(2, Prev), Sum], al_cdr(Acc), Rem);
                            false -> al_cons(Ins, Acc)
                        end;
                        false -> al_cons(Ins, Acc)
                    end
                end
            end;
        false -> al_cons(Ins, Acc)
    end.

%% Test whether an instruction writes a register or imposes a barrier to cross-instruction peephole copy tracking.
xa_peep_op_modifies_reg_p(Ins, Reg) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 3; AlCase_1 =:= 10; AlCase_1 =:= 13; AlCase_1 =:= 17; AlCase_1 =:= 22; AlCase_1 =:= 28; AlCase_1 =:= 39; AlCase_1 =:= 41; AlCase_1 =:= 43; AlCase_1 =:= 45; AlCase_1 =:= 71; AlCase_1 =:= 75; AlCase_1 =:= 136; AlCase_1 =:= 142; AlCase_1 =:= 144; AlCase_1 =:= 150; AlCase_1 =:= 79; AlCase_1 =:= 81; AlCase_1 =:= 82; AlCase_1 =:= 83; AlCase_1 =:= 85; AlCase_1 =:= 86; AlCase_1 =:= 87; AlCase_1 =:= 88; AlCase_1 =:= 89; AlCase_1 =:= 90; AlCase_1 =:= 91; AlCase_1 =:= 92; AlCase_1 =:= 94; AlCase_1 =:= 95; AlCase_1 =:= 96; AlCase_1 =:= 97; AlCase_1 =:= 98; AlCase_1 =:= 99; AlCase_1 =:= 100; AlCase_1 =:= 101; AlCase_1 =:= 102; AlCase_1 =:= 105; AlCase_1 =:= 106; AlCase_1 =:= 107; AlCase_1 =:= 108; AlCase_1 =:= 109; AlCase_1 =:= 110; AlCase_1 =:= 111; AlCase_1 =:= 112; AlCase_1 =:= 113; AlCase_1 =:= 114; AlCase_1 =:= 115; AlCase_1 =:= 116; AlCase_1 =:= 117; AlCase_1 =:= 118; AlCase_1 =:= 119; AlCase_1 =:= 121; AlCase_1 =:= 122; AlCase_1 =:= 123; AlCase_1 =:= 124; AlCase_1 =:= 125; AlCase_1 =:= 126; AlCase_1 =:= 127; AlCase_1 =:= 128; AlCase_1 =:= 129; AlCase_1 =:= 130; AlCase_1 =:= 131; AlCase_1 =:= 133; AlCase_1 =:= 134; AlCase_1 =:= 161; AlCase_1 =:= 162; AlCase_1 =:= 164; AlCase_1 =:= 165; AlCase_1 =:= 166; AlCase_1 =:= 167; AlCase_1 =:= 168; AlCase_1 =:= 169; AlCase_1 =:= 170; AlCase_1 =:= 171; AlCase_1 =:= 172; AlCase_1 =:= 173; AlCase_1 =:= 174; AlCase_1 =:= 175; AlCase_1 =:= 176; AlCase_1 =:= 178; AlCase_1 =:= 179 -> nil;
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 2; AlCase_2 =:= 4; AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 14; AlCase_2 =:= 15; AlCase_2 =:= 16; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33; AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36; AlCase_2 =:= 37; AlCase_2 =:= 38; AlCase_2 =:= 40; AlCase_2 =:= 42; AlCase_2 =:= 44; AlCase_2 =:= 56; AlCase_2 =:= 57; AlCase_2 =:= 58; AlCase_2 =:= 61; AlCase_2 =:= 62; AlCase_2 =:= 67; AlCase_2 =:= 69; AlCase_2 =:= 70; AlCase_2 =:= 77; AlCase_2 =:= 78; AlCase_2 =:= 80; AlCase_2 =:= 84; AlCase_2 =:= 93; AlCase_2 =:= 120; AlCase_2 =:= 132; AlCase_2 =:= 135; AlCase_2 =:= 137; AlCase_2 =:= 138; AlCase_2 =:= 139; AlCase_2 =:= 141; AlCase_2 =:= 143; AlCase_2 =:= 148; AlCase_2 =:= 163; AlCase_2 =:= 177 -> (al_nth(1, Ins) =:= Reg);
        AlCase_3 when AlCase_3 =:= 76; AlCase_3 =:= 140; AlCase_3 =:= 145 -> (al_nth(2, Ins) =:= Reg);
        _ -> true
    end.

%% Test whether a single lookahead instruction is guaranteed to clobber EFLAGS without reading them.
xa_peep_eflags_safe_next_p(Ins) ->
    case al_null((is_list(Ins) andalso Ins =/= [])) of
        true -> nil;
        false ->
            case al_car(Ins) of
                AlCase_1 when AlCase_1 =:= 9; AlCase_1 =:= 10; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 13; AlCase_1 =:= 21; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 59; AlCase_1 =:= 163 -> true;
                _ -> nil
            end
    end.

%% Test whether EFLAGS is provably dead across at most `depth` straight-line non-flag-reading instructions before
%% reaching an instruction that unconditionally kills EFLAGS without reading them.
xa_peep_eflags_dead_p(Xs, Depth) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Depth =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case al_truthy(xa_peep_nop_p(Ins)) of
                true -> xa_peep_eflags_dead_p(al_cdr(Xs), Depth);
                false -> case ((Op =:= 50) orelse (Op =:= 51)) of
                    true -> xa_peep_eflags_dead_p(al_cdr(Xs), Depth);
                    false -> case al_truthy(xa_peep_eflags_safe_next_p(Ins)) of
                        true -> true;
                        false -> case Op of
                            AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 3; AlCase_1 =:= 4; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 17; AlCase_1 =:= 18; AlCase_1 =:= 19; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36; AlCase_1 =:= 38; AlCase_1 =:= 39; AlCase_1 =:= 40; AlCase_1 =:= 41; AlCase_1 =:= 42; AlCase_1 =:= 43; AlCase_1 =:= 44; AlCase_1 =:= 45; AlCase_1 =:= 56; AlCase_1 =:= 70; AlCase_1 =:= 71; AlCase_1 =:= 135; AlCase_1 =:= 136; AlCase_1 =:= 142; AlCase_1 =:= 150 -> xa_peep_eflags_dead_p(al_cdr(Xs), al_wrap((Depth - 1)));
                            _ -> nil
                        end
                    end
                end
            end
    end.

%% Scan lookahead instruction stream skipping nops and align directives to find the next real instruction.
xa_peep_next_real_ins(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_peep_nop_p(al_car(Xs))) of
            true -> xa_peep_next_real_ins(al_cdr(Xs));
            false -> case al_truthy(begin
                Op = al_car(al_car(Xs)),
                ((Op =:= 50) orelse (Op =:= 51))
            end) of
                true -> xa_peep_next_real_ins(al_cdr(Xs));
                false -> al_car(Xs)
            end
        end
    end.

%% Drop a dead pure register producer `prev2` sitting immediately behind a non-reading `mov-mr`/`mov-mi64` store
%% `prev` when `ins` unconditionally overwrites `prev2`'s destination register without reading it.
xa_peep_o2_dead_before_store(Prev, Ins, Acc, Rem) ->
    case al_null(al_cdr(Acc)) of
        true -> nil;
        false ->
            Prev2 = al_car(al_cdr(Acc)),
            Op2a = al_car(Prev2),
            case ((Op2a =:= 1) orelse
                (Op2a =:= 4) orelse
                (Op2a =:= 14) orelse
                ((Op2a =:= 2) andalso (al_car(al_cdr(al_cdr(Prev2))) =:= 5))) of
                true ->
                    Ra = al_car(al_cdr(Prev2)),
                    Op1 = al_car(Prev),
                    case (al_truthy(xa_o2_overwrites_reg_p(Ins, Ra)) andalso
                        (not (al_car(al_cdr(Prev)) =:= Ra)) andalso
                        ((Op1 =:= 142) orelse (not (al_car(al_cdr(al_cdr(al_cdr(Prev)))) =:= Ra)))) of
                        true -> xa_peep_o2_emit(Ins, al_cons(Prev, al_cdr(al_cdr(Acc))), Rem);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Process mov-rr against immediate previous instruction in O2 peephole pass.
% local
xa_peep_o2_emit_mov(Prev, Op1, Ins, Acc, Rem) ->
    case (Op1 =:= 1) of
        true -> xa_peep_o2_fold_movmov(Prev, Ins, Acc, Rem);
        false -> case (Op1 =:= 14) of
            true -> xa_peep_o2_fold_lea(Prev, Ins, 1, Acc, Rem);
            false -> case ((Op1 =:= 4) andalso
                (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                (not (al_car(al_cdr(al_cdr(Ins))) =:= al_car(al_cdr(Ins))))) of
                true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                false -> case ((Op1 =:= 2) andalso
                    (al_car(al_cdr(al_cdr(Prev))) =:= 5) andalso
                    (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                    (not (al_car(al_cdr(al_cdr(Ins))) =:= al_car(al_cdr(Ins))))) of
                    true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                    false -> case ((Op1 =:= 3) orelse (Op1 =:= 142)) of
                        true -> Ds = xa_peep_o2_dead_before_store(Prev, Ins, Acc, Rem),
                        case (Ds =:= nil orelse Ds =:= []) of
                            true -> al_cons(Ins, Acc);
                            false -> Ds
                        end;
                        false -> al_cons(Ins, Acc)
                    end
                end
            end
        end
    end.

%% Fold `mov r, 0` into the shorter zero-latency `xor r64, r64` (`27`) when EFLAGS is provably dead and
%% the next instruction does not immediately overwrite or copy-fold `r`.
xa_peep_o2_zero_ri(Ins, Acc, Rem) ->
    case ((al_car(al_cdr(al_cdr(Ins))) =:= 0) andalso
        (not ((is_list(Rem) andalso Rem =/= []) andalso
            (al_truthy(xa_o2_overwrites_reg_p(al_car(Rem), al_car(al_cdr(Ins)))) orelse
                ((al_car(al_car(Rem)) =:= 1) andalso (al_nth(2, al_car(Rem)) =:= al_car(al_cdr(Ins))))))) andalso
        al_truthy(xa_peep_eflags_dead_p(Rem, 3))) of
        true -> al_cons([27, al_car(al_cdr(Ins)), al_car(al_cdr(Ins))], Acc);
        false -> al_cons(Ins, Acc)
    end.

%% Primary O2 streaming peephole emitter adding label branch-fallthrough elimination, base forwarding, and lea folding.
%% EFLAGS-visible rewrites (zero-imm ALU elision, add/sub/shl/sar folds) lazily inspect `rem` for a flag-killing next instruction.
xa_peep_o2_emit(Ins, Acc, Rem) ->
    Op2 = al_car(Ins),
    case (Acc =:= nil orelse Acc =:= []) of
        true ->
            case (Op2 =:= 4) of
                true -> xa_peep_o2_zero_ri(Ins, Acc, Rem);
                false -> case (((Op2 =:= 11) orelse (Op2 =:= 12) orelse (Op2 =:= 32) orelse (Op2 =:= 33)) andalso
                    (al_car(al_cdr(al_cdr(Ins))) =:= 0) andalso
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end
            end;
        false ->
            Prev = al_car(Acc),
            Op1 = al_car(Prev),
            case Op2 of
                0 -> xa_peep_o2_emit_lbl(Ins, Acc, Rem);
                1 -> case (al_car(al_cdr(Ins)) =:= al_car(al_cdr(al_cdr(Ins)))) of
                    true -> Acc;
                    false -> case ((not al_null(al_cdr(Acc))) andalso (al_car(al_car(al_cdr(Acc))) =:= 1)) of
                        true -> Prev2 = al_car(al_cdr(Acc)),
                        Ra = al_car(al_cdr(Prev2)),
                        Rb = al_car(al_cdr(al_cdr(Prev2))),
                        I1 = al_car(al_cdr(Ins)),
                        I2 = al_car(al_cdr(al_cdr(Ins))),
                        case ((((I1 =:= Rb) andalso (I2 =:= Ra)) orelse ((I1 =:= Ra) andalso (I2 =:= Rb))) andalso
                            al_null(xa_peep_op_modifies_reg_p(Prev, Ra)) andalso
                            al_null(xa_peep_op_modifies_reg_p(Prev, Rb))) of
                            true -> Acc;
                            false -> xa_peep_o2_emit_mov(Prev, Op1, Ins, Acc, Rem)
                        end;
                        false -> xa_peep_o2_emit_mov(Prev, Op1, Ins, Acc, Rem)
                    end
                end;
                2 -> case (Op1 =:= 1) of
                    true -> case ((al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Ins))))) of
                        true ->
                            xa_peep_o2_emit(
                                [2, al_car(al_cdr(Ins)), al_car(al_cdr(al_cdr(Prev))), al_car(al_cdr(al_cdr(al_cdr(Ins))))],
                                al_cdr(Acc),
                                Rem
                            );
                        false -> xa_peep_o2_emit_copy3(Prev, Ins, Acc, Rem)
                    end;
                    false -> case (Op1 =:= 14) of
                        true -> xa_peep_o2_fold_lea(Prev, Ins, 2, Acc, Rem);
                        false -> case ((Op1 =:= 3) andalso
                            (al_car(al_cdr(Prev)) =:= 5) andalso
                            (al_car(al_cdr(al_cdr(Ins))) =:= 5) andalso
                            (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(al_cdr(Ins)))))) of
                            true -> xa_peep_o2_fold_storeload(al_car(al_cdr(al_cdr(al_cdr(Prev)))), al_car(al_cdr(Ins)), Acc, Rem);
                            false -> case ((Op1 =:= 2) andalso
                                (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                                (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins)))) andalso
                                (al_car(al_cdr(al_cdr(al_cdr(Prev)))) =:= al_car(al_cdr(al_cdr(al_cdr(Ins))))) andalso
                                (not (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Prev)))))) of
                                true -> Acc;
                                false -> Ds = case ((Op1 =:= 3) orelse (Op1 =:= 142)) of
                                    true -> xa_peep_o2_dead_before_store(Prev, Ins, Acc, Rem);
                                    false -> nil
                                end,
                                case (not (Ds =:= nil orelse Ds =:= [])) of
                                    true -> Ds;
                                    false -> case (al_car(al_cdr(al_cdr(Ins))) =:= 5) of
                                        true -> Fw = xa_peep_fwd_storeload2(Ins, Acc),
                                        case (Fw =:= nil orelse Fw =:= []) of
                                            true -> al_cons(Ins, Acc);
                                            false -> Fw
                                        end;
                                        false -> al_cons(Ins, Acc)
                                    end
                                end
                            end
                        end
                    end
                end;
                3 -> case ((Op1 =:= 1) andalso
                    (al_car(al_cdr(al_cdr(al_cdr(Ins)))) =:= al_car(al_cdr(Prev))) andalso
                    (not (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Prev)))))) of
                    true -> al_cons([3, al_car(al_cdr(Ins)), al_car(al_cdr(al_cdr(Ins))), al_car(al_cdr(al_cdr(Prev)))], Acc);
                    false -> case ((Op1 =:= 2) andalso
                        (al_car(al_cdr(al_cdr(Prev))) =:= 5) andalso
                        (al_car(al_cdr(Ins)) =:= 5) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(al_cdr(Ins))))) andalso
                        (al_car(al_cdr(al_cdr(al_cdr(Prev)))) =:= al_car(al_cdr(al_cdr(Ins)))) andalso
                        (not (al_car(al_cdr(Prev)) =:= 5))) of
                        true -> Acc;
                        false -> case ((Op1 =:= 3) andalso
                            (al_car(al_cdr(Prev)) =:= 5) andalso
                            (al_car(al_cdr(Ins)) =:= 5) andalso
                            (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins))))) of
                            true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                            false -> al_cons(Ins, Acc)
                        end
                    end
                end;
                4 -> case (Op1 =:= 14) of
                    true -> xa_peep_o2_fold_lea(Prev, Ins, 4, Acc, Rem);
                    false -> case ((Op1 =:= 4) andalso (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins)))) of
                        true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                        false -> case (Op1 =:= 1) of
                            true -> case (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) of
                                true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                                false -> xa_peep_o2_emit_copy3(Prev, Ins, Acc, Rem)
                            end;
                            false -> case ((Op1 =:= 2) andalso
                                (al_car(al_cdr(al_cdr(Prev))) =:= 5) andalso
                                (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins)))) of
                                true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                                false -> case ((Op1 =:= 3) orelse (Op1 =:= 142)) of
                                    true -> Ds_1 = xa_peep_o2_dead_before_store(Prev, Ins, Acc, Rem),
                                    case (not (Ds_1 =:= nil orelse Ds_1 =:= [])) of
                                        true -> Ds_1;
                                        false -> xa_peep_o2_zero_ri(Ins, Acc, Rem)
                                    end;
                                    false -> xa_peep_o2_zero_ri(Ins, Acc, Rem)
                                end
                            end
                        end
                    end
                end;
                11 -> case ((al_car(al_cdr(al_cdr(Ins))) =:= 0) andalso
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                    true -> Acc;
                    false -> case ((Op1 =:= 11) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                        true -> Sum = (al_car(al_cdr(al_cdr(Prev))) + al_car(al_cdr(al_cdr(Ins)))),
                        case (Sum =:= 0) of
                            true -> al_cdr(Acc);
                            false -> case al_truthy(xa_i32_fits(Sum)) of
                                true -> xa_peep_o2_emit([11, al_car(al_cdr(Ins)), Sum], al_cdr(Acc), Rem);
                                false -> al_cons(Ins, Acc)
                            end
                        end;
                        false -> al_cons(Ins, Acc)
                    end
                end;
                12 -> case ((al_car(al_cdr(al_cdr(Ins))) =:= 0) andalso
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                    true -> Acc;
                    false -> case ((Op1 =:= 12) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                        true -> Sum_1 = (al_car(al_cdr(al_cdr(Prev))) + al_car(al_cdr(al_cdr(Ins)))),
                        case (Sum_1 =:= 0) of
                            true -> al_cdr(Acc);
                            false -> case al_truthy(xa_i32_fits(Sum_1)) of
                                true -> xa_peep_o2_emit([12, al_car(al_cdr(Ins)), Sum_1], al_cdr(Acc), Rem);
                                false -> al_cons(Ins, Acc)
                            end
                        end;
                        false -> al_cons(Ins, Acc)
                    end
                end;
                14 -> case (Op1 =:= 1) of
                    true -> case ((al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Ins))))) of
                        true ->
                            xa_peep_o2_emit(
                                [14, al_car(al_cdr(Ins)), al_car(al_cdr(al_cdr(Prev))), al_car(al_cdr(al_cdr(al_cdr(Ins))))],
                                al_cdr(Acc),
                                Rem
                            );
                        false -> xa_peep_o2_emit_copy3(Prev, Ins, Acc, Rem)
                    end;
                    false -> case (Op1 =:= 14) of
                        true -> xa_peep_o2_fold_lea(Prev, Ins, 14, Acc, Rem);
                        false -> case ((Op1 =:= 3) orelse (Op1 =:= 142)) of
                            true -> Ds_2 = xa_peep_o2_dead_before_store(Prev, Ins, Acc, Rem),
                            case (Ds_2 =:= nil orelse Ds_2 =:= []) of
                                true -> al_cons(Ins, Acc);
                                false -> Ds_2
                            end;
                            false -> al_cons(Ins, Acc)
                        end
                    end
                end;
                16 -> case (Op1 =:= 1) of
                    true -> xa_peep_o2_emit_copy3(Prev, Ins, Acc, Rem);
                    false -> case ((Op1 =:= 3) orelse (Op1 =:= 142)) of
                        true -> Ds_3 = xa_peep_o2_dead_before_store(Prev, Ins, Acc, Rem),
                        case (Ds_3 =:= nil orelse Ds_3 =:= []) of
                            true -> al_cons(Ins, Acc);
                            false -> Ds_3
                        end;
                        false -> al_cons(Ins, Acc)
                    end
                end;
                19 -> case (Op1 =:= 18) of
                    true -> xa_peep_o2_fold_pp(al_car(al_cdr(Prev)), al_car(al_cdr(Ins)), al_cdr(Acc), Rem);
                    false -> al_cons(Ins, Acc)
                end;
                31 -> case ((Op1 =:= 31) andalso (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins)))) of
                    true ->
                        K = (al_car(al_cdr(al_cdr(Prev))) band al_car(al_cdr(al_cdr(Ins)))),
                        xa_peep_o2_emit([31, al_car(al_cdr(Ins)), K], al_cdr(Acc), Rem);
                    false -> al_cons(Ins, Acc)
                end;
                34 -> case (al_car(al_cdr(al_cdr(Ins))) =:= 0) of
                    true -> Acc;
                    false -> case ((Op1 =:= 34) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                        true -> K1 = al_car(al_cdr(al_cdr(Prev))),
                        K2 = al_car(al_cdr(al_cdr(Ins))),
                        Sum_2 = (K1 + K2),
                        case ((K1 > 0) andalso (K1 < 64) andalso (K2 > 0) andalso (K2 < 64) andalso (Sum_2 < 64)) of
                            true -> xa_peep_o2_emit([34, al_car(al_cdr(Ins)), Sum_2], al_cdr(Acc), Rem);
                            false -> al_cons(Ins, Acc)
                        end;
                        false -> al_cons(Ins, Acc)
                    end
                end;
                36 -> case (al_car(al_cdr(al_cdr(Ins))) =:= 0) of
                    true -> Acc;
                    false -> case ((Op1 =:= 36) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                        true -> K1_1 = al_car(al_cdr(al_cdr(Prev))),
                        K2_1 = al_car(al_cdr(al_cdr(Ins))),
                        Sum_3 = (K1_1 + K2_1),
                        case ((K1_1 > 0) andalso (K1_1 < 64) andalso (K2_1 > 0) andalso (K2_1 < 64) andalso (Sum_3 < 64)) of
                            true -> xa_peep_o2_emit([36, al_car(al_cdr(Ins)), Sum_3], al_cdr(Acc), Rem);
                            false -> al_cons(Ins, Acc)
                        end;
                        false -> al_cons(Ins, Acc)
                    end
                end;
                35 -> case (al_car(al_cdr(al_cdr(Ins))) =:= 0) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end;
                AlCase_1 when AlCase_1 =:= 32; AlCase_1 =:= 33 -> case ((al_car(al_cdr(al_cdr(Ins))) =:= 0) andalso
                    al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(Rem)))) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end;
                _ -> case Op2 of
                    79 -> case ((Op1 =:= 79) andalso
                        (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                        (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins))))) of
                        true -> Acc;
                        false -> al_cons(Ins, Acc)
                    end;
                    80 -> case (((Op1 =:= 79) andalso
                            (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Ins)))) andalso
                            (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(Ins)))) orelse
                        ((Op1 =:= 80) andalso
                            (al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                            (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins)))))) of
                        true -> Acc;
                        false -> al_cons(Ins, Acc)
                    end;
                    94 -> case ((Op1 =:= 94) andalso
                        (((al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Ins)))) andalso
                                (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(Ins)))) orelse
                            ((al_car(al_cdr(Prev)) =:= al_car(al_cdr(Ins))) andalso
                                (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(al_cdr(Ins))))))) of
                        true -> Acc;
                        false -> al_cons(Ins, Acc)
                    end;
                    _ -> al_cons(Ins, Acc)
                end
            end
    end.

%% Drop redundant jumps/conditional branches immediately preceding their target label (even across align16).
xa_peep_o2_emit_lbl(Ins, Acc, Rem) ->
    Lbl = al_nth(1, Ins),
    Prev = al_car(Acc),
    case al_truthy(xa_o2_branch_to_p(Prev, Lbl)) of
        true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
        false -> case ((al_car(Prev) =:= 51) andalso
            (not al_null(al_cdr(Acc))) andalso
            al_truthy(xa_o2_branch_to_p(al_car(al_cdr(Acc)), Lbl))) of
            true -> xa_peep_o2_emit(Ins, al_cons(Prev, al_cdr(al_cdr(Acc))), Rem);
            false -> al_cons(Ins, Acc)
        end
    end.

%% Identify single-destination producer ops (mov/lea/mov-rrip) eligible for O2 3-instruction copy retargeting.
xa_peep_o2_copy3_src_p(Op) ->
    ((Op =:= 1) orelse (Op =:= 2) orelse (Op =:= 14) orelse (Op =:= 4) orelse (Op =:= 16)).

%% Retarget a producer instruction directly to the final destination register in O2 copy3 folding.
xa_peep_o2_copy3_rewrite(Prev2, Rc) ->
    Op2a = al_car(Prev2),
    case ((Op2a =:= 2) orelse (Op2a =:= 14)) of
        true -> [Op2a, Rc, al_nth(2, Prev2), al_nth(3, Prev2)];
        false -> [Op2a, Rc, al_nth(2, Prev2)]
    end.

%% Identify register-immediate ALU/shift opcodes eligible for O2 `mov rA,rB; op rA,imm; mov rB,rA; kill rA` folding.
xa_peep_o2_alu_ri_p(Op) ->
    ((Op =:= 11) orelse
        (Op =:= 12) orelse
        (Op =:= 31) orelse
        (Op =:= 32) orelse
        (Op =:= 33) orelse
        (Op =:= 34) orelse
        (Op =:= 35) orelse
        (Op =:= 36)).

%% O2 3/4-instruction window collapsing `prod rB; mov rC, rB; kill rB` into `prod rC`, and collapsing
%% `mov rA, rB; alu-ri rA, imm; mov rB, rA; kill rA` directly into `alu-ri rB, imm` (exact same EFLAGS).
xa_peep_o2_emit_copy3(Prev, Ins, Acc, Rem) ->
    case ((not al_null(al_cdr(Acc))) andalso (al_car(Prev) =:= 1)) of
        true ->
            Prev2 = al_car(al_cdr(Acc)),
            Op2a = al_car(Prev2),
            case (al_truthy(xa_peep_o2_copy3_src_p(Op2a)) andalso
                (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(Prev2))) andalso
                (not (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Prev))))) andalso
                al_truthy(xa_o2_overwrites_reg_p(Ins, al_car(al_cdr(Prev2))))) of
                true -> Rc = al_car(al_cdr(Prev)),
                case ((Op2a =:= 1) andalso (Rc =:= al_car(al_cdr(al_cdr(Prev2))))) of
                    true -> xa_peep_o2_emit(Ins, al_cdr(al_cdr(Acc)), Rem);
                    false -> xa_peep_o2_emit(Ins, al_cons(xa_peep_o2_copy3_rewrite(Prev2, Rc), al_cdr(al_cdr(Acc))), Rem)
                end;
                false -> case (al_truthy(xa_peep_o2_alu_ri_p(Op2a)) andalso
                    (al_car(al_cdr(al_cdr(Prev))) =:= al_car(al_cdr(Prev2))) andalso
                    (not (al_car(al_cdr(Prev)) =:= al_car(al_cdr(al_cdr(Prev))))) andalso
                    (not al_null(al_cdr(al_cdr(Acc)))) andalso
                    al_truthy(xa_o2_overwrites_reg_p(Ins, al_car(al_cdr(Prev2))))) of
                    true -> Prev3 = al_car(al_cdr(al_cdr(Acc))),
                    case ((al_car(Prev3) =:= 1) andalso
                        (al_nth(1, Prev3) =:= al_car(al_cdr(Prev2))) andalso
                        (al_nth(2, Prev3) =:= al_car(al_cdr(Prev)))) of
                        true ->
                            xa_peep_o2_emit(
                                Ins,
                                al_cons([Op2a, al_car(al_cdr(Prev)), al_car(al_cdr(al_cdr(Prev2)))], al_cdr(al_cdr(al_cdr(Acc)))),
                                Rem
                            );
                        false -> al_cons(Ins, Acc)
                    end;
                    false -> al_cons(Ins, Acc)
                end
            end;
        false -> al_cons(Ins, Acc)
    end.

%% O2 peephole rule canceling redundant/inverse mov-rr pairs or delegating to 3-instruction copy folding.
xa_peep_o2_fold_movmov(Prev, Ins, Acc, Rem) ->
    P1 = al_car(al_cdr(Prev)),
    P2 = al_car(al_cdr(al_cdr(Prev))),
    I1 = al_car(al_cdr(Ins)),
    I2 = al_car(al_cdr(al_cdr(Ins))),
    case ((P1 =:= I2) andalso (P2 =:= I1)) of
        true -> Acc;
        false -> case (P1 =:= I1) of
            true -> case (P2 =:= I2) of
                true -> Acc;
                false -> case (not (I2 =:= I1)) of
                    true -> xa_peep_o2_emit(Ins, al_cdr(Acc), Rem);
                    false -> al_cons(Ins, Acc)
                end
            end;
            false -> xa_peep_o2_emit_copy3(Prev, Ins, Acc, Rem)
        end
    end.

%% Fold push src; pop dst into nothing or mov-rr dst, src during O2 peephole.
xa_peep_o2_fold_pp(Src, Dst, Acc, Rem) ->
    case (Src =:= Dst) of
        true -> Acc;
        false -> xa_peep_o2_emit([1, Dst, Src], Acc, Rem)
    end.

%% Forward a stored rbp stack value directly into a subsequent reload during O2 peephole.
xa_peep_o2_fold_storeload(Sreg, Dreg, Acc, Rem) ->
    case (Sreg =:= Dreg) of
        true -> Acc;
        false -> xa_peep_o2_emit([1, Dreg, Sreg], Acc, Rem)
    end.

%% Combine dead-code elimination, jump threading and folding. Return (insts . t) on change, else nil.
% local
xa_peep_o2_loop(Xs, Acc, Ftbl, Dead, Chg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> al_cons(lists:reverse(Acc), true);
                false -> nil
            end;
        false ->
            Orig = al_car(Xs),
            R1 = al_cdr(Xs),
            Op0 = al_car(Orig),
            case al_truthy(Dead) of
                true ->
                    case (Op0 =:= 0) of
                        true -> A1 = xa_peep_o2_emit(Orig, Acc, R1),
                        xa_peep_o2_loop(
                            R1,
                            A1,
                            Ftbl,
                            nil,
                            case Chg of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    (not ((is_list(A1) andalso A1 =/= []) andalso (al_car(A1) =:= Orig) andalso (al_cdr(A1) =:= Acc)))
                            end
                        );
                        false -> case ((Op0 >= 46) andalso (Op0 =< 51)) of
                            true -> xa_peep_o2_loop(R1, al_cons(Orig, Acc), Ftbl, true, Chg);
                            false -> xa_peep_o2_loop(R1, Acc, Ftbl, true, true)
                        end
                    end;
                false ->
                    case Op0 of
                        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 2; AlCase_1 =:= 3; AlCase_1 =:= 4; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 16; AlCase_1 =:= 19; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33 -> A1_1 = xa_peep_o2_emit(Orig, Acc, R1),
                        xa_peep_o2_loop(
                            R1,
                            A1_1,
                            Ftbl,
                            nil,
                            case Chg of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    (not ((is_list(A1_1) andalso A1_1 =/= []) andalso
                                (al_car(A1_1) =:= Orig) andalso
                                (al_cdr(A1_1) =:= Acc)))
                            end
                        );
                        1 -> case (al_car(al_cdr(Orig)) =:= al_car(al_cdr(al_cdr(Orig)))) of
                            true -> xa_peep_o2_loop(R1, Acc, Ftbl, nil, true);
                            false ->
                                A1_2 = xa_peep_o2_emit(Orig, Acc, R1),
                                xa_peep_o2_loop(
                                    R1,
                                    A1_2,
                                    Ftbl,
                                    nil,
                                    case Chg of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            (not ((is_list(A1_2) andalso A1_2 =/= []) andalso
                                        (al_car(A1_2) =:= Orig) andalso
                                        (al_cdr(A1_2) =:= Acc)))
                                    end
                                )
                        end;
                        14 -> I0 = case (al_car(al_cdr(al_cdr(al_cdr(Orig)))) =:= 0) of
                            true -> [1, al_car(al_cdr(Orig)), al_car(al_cdr(al_cdr(Orig)))];
                            false -> Orig
                        end,
                        case ((al_car(I0) =:= 1) andalso (al_car(al_cdr(I0)) =:= al_car(al_cdr(al_cdr(I0))))) of
                            true -> xa_peep_o2_loop(R1, Acc, Ftbl, nil, true);
                            false ->
                                A1_3 = xa_peep_o2_emit(I0, Acc, R1),
                                xa_peep_o2_loop(
                                    R1,
                                    A1_3,
                                    Ftbl,
                                    nil,
                                    case Chg of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            (not ((I0 =:= Orig) andalso
                                        (is_list(A1_3) andalso A1_3 =/= []) andalso
                                        (al_car(A1_3) =:= Orig) andalso
                                        (al_cdr(A1_3) =:= Acc)))
                                    end
                                )
                        end;
                        AlCase_2 when AlCase_2 =:= 34; AlCase_2 =:= 36 -> case (al_car(al_cdr(al_cdr(Orig))) =:= 0) of
                            true -> xa_peep_o2_loop(R1, Acc, Ftbl, nil, true);
                            false ->
                                A1_4 = xa_peep_o2_emit(Orig, Acc, R1),
                                xa_peep_o2_loop(
                                    R1,
                                    A1_4,
                                    Ftbl,
                                    nil,
                                    case Chg of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            (not ((is_list(A1_4) andalso A1_4 =/= []) andalso
                                        (al_car(A1_4) =:= Orig) andalso
                                        (al_cdr(A1_4) =:= Acc)))
                                    end
                                )
                        end;
                        35 -> case (al_car(al_cdr(al_cdr(Orig))) =:= 0) of
                            true -> xa_peep_o2_loop(R1, Acc, Ftbl, nil, true);
                            false -> xa_peep_o2_loop(R1, al_cons(Orig, Acc), Ftbl, nil, Chg)
                        end;
                        AlCase_3 when AlCase_3 =:= 7; AlCase_3 =:= 8 -> Ti = case (Ftbl =:= nil orelse Ftbl =:= []) of
                            true -> Orig;
                            false -> xa_o2_thread_inst(Orig, Ftbl)
                        end,
                        Nchg = case Chg of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> (not (Ti =:= Orig)) end,
                        xa_peep_o2_loop(R1, al_cons(Ti, Acc), Ftbl, true, Nchg);
                        AlCase_4 when AlCase_4 =:= 5; AlCase_4 =:= 6 -> Ti_1 = case (Ftbl =:= nil orelse Ftbl =:= []) of
                            true -> Orig;
                            false -> xa_o2_thread_inst(Orig, Ftbl)
                        end,
                        Nchg_1 = case Chg of
                            AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                            _ ->
                                (not (Ti_1 =:= Orig))
                        end,
                        xa_peep_o2_loop(R1, al_cons(Ti_1, Acc), Ftbl, nil, Nchg_1);
                        21 -> xa_peep_o2_loop(R1, al_cons(Orig, Acc), Ftbl, true, Chg);
                        _ -> case Op0 of
                            60 -> xa_peep_o2_loop(R1, al_cons(Orig, Acc), Ftbl, true, Chg);
                            AlCase_5 when AlCase_5 =:= 79; AlCase_5 =:= 80 -> A1_5 = xa_peep_o2_emit(Orig, Acc, R1),
                            xa_peep_o2_loop(
                                R1,
                                A1_5,
                                Ftbl,
                                nil,
                                case Chg of
                                    AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                    _ ->
                                        (not ((is_list(A1_5) andalso A1_5 =/= []) andalso
                                    (al_car(A1_5) =:= Orig) andalso
                                    (al_cdr(A1_5) =:= Acc)))
                                end
                            );
                            94 -> case (al_car(al_cdr(Orig)) =:= al_car(al_cdr(al_cdr(Orig)))) of
                                true -> xa_peep_o2_loop(R1, Acc, Ftbl, nil, true);
                                false ->
                                    A1_6 = xa_peep_o2_emit(Orig, Acc, R1),
                                    xa_peep_o2_loop(
                                        R1,
                                        A1_6,
                                        Ftbl,
                                        nil,
                                        case Chg of
                                            AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                            _ ->
                                                (not ((is_list(A1_6) andalso A1_6 =/= []) andalso
                                            (al_car(A1_6) =:= Orig) andalso
                                            (al_cdr(A1_6) =:= Acc)))
                                        end
                                    )
                            end;
                            _ -> xa_peep_o2_loop(R1, al_cons(Orig, Acc), Ftbl, nil, Chg)
                        end
                    end
            end
    end.

%% Reuse the original forward list if no rewrite changed any instruction or its position.
% local
xa_peep_o2_run(Insts, Ftbl) ->
    Res = xa_peep_o2_loop(Insts, nil, Ftbl, nil, nil),
    case (Res =:= nil orelse Res =:= []) of
        true -> [Insts];
        false -> Res
    end.

%% Runs one `-O2` IR peephole/jump-threading/DCE pass and returns `(insts . changed-p)` so `xa-peephole-o2` skips redundant passes.
xa_peep_o2_pass_chg(Insts) ->
    Ftbl = xa_o2_build_fwd_loop(Insts, nil, 0),
    case (Ftbl =:= 'xa-need-norm') of
        true ->
            N = xa_norm_insts_loop(Insts, nil),
            xa_peep_o2_run(N, xa_o2_build_fwd_loop(N, nil, 0));
        false -> xa_peep_o2_run(Insts, Ftbl)
    end.

%% Build the jump-threading table and execute one full O2 optimization pass over an IR stream.
xa_peep_o2_pass(Insts) ->
    al_car(xa_peep_o2_pass_chg(Insts)).

%% Run two consecutive O2 peephole/threading/DCE passes so secondary simplifications converge.
xa_peephole_o2(Insts) ->
    P1 = xa_peep_o2_pass_chg(Insts),
    case al_truthy(al_cdr(P1)) of
        true -> xa_peep_o2_pass(al_car(P1));
        false -> al_car(P1)
    end.

%% Bitmask with bits 0..k-1 set: the GC slots a running count of k scans.
xa_gcd_lowmask(K) ->
    case (K =< 0) of
        true -> 0;
        false -> al_wrap((al_wrap((1 bsl (K band 63))) - 1))
    end.

%% Count of slots needed to cover a slot mask: one plus the index of its highest set bit (0 when empty).
xa_gcd_hibit(M, I) ->
    case (M =:= 0) of
        true -> I;
        false -> xa_gcd_hibit((M bsr 1), al_wrap((I + 1)))
    end.

%% Memory operand of an IR instruction as (base disp width kind): kind 0 load, 1 validating 8-byte store,
%% 2 other store, 3 read-modify-write, 4 lea, 5 indexed (disp/width unknown); nil when it has none.
xa_gcd_memop(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 135; AlCase_1 =:= 143; AlCase_1 =:= 38 -> [
            al_nth(2, Ins),
            al_nth(3, Ins),
            case Op of
                2 -> 8;
                135 -> 4;
                143 -> 2;
                _ -> 1
            end,
            0
        ];
        AlCase_2 when AlCase_2 =:= 81; AlCase_2 =:= 95; AlCase_2 =:= 97; AlCase_2 =:= 106; AlCase_2 =:= 111; AlCase_2 =:= 114; AlCase_2 =:= 121; AlCase_2 =:= 126; AlCase_2 =:= 127; AlCase_2 =:= 134; AlCase_2 =:= 171 -> [
            al_nth(2, Ins),
            al_nth(3, Ins),
            case Op of
                AlCase_3 when AlCase_3 =:= 106; AlCase_3 =:= 121; AlCase_3 =:= 127 -> 32;
                AlCase_4 when AlCase_4 =:= 81; AlCase_4 =:= 97; AlCase_4 =:= 134; AlCase_4 =:= 171 -> 16;
                AlCase_5 when AlCase_5 =:= 114; AlCase_5 =:= 126 -> 4;
                _ -> 8
            end,
            0
        ];
        3 -> [al_nth(1, Ins), al_nth(2, Ins), 8, 1];
        142 -> [
            al_nth(1, Ins),
            al_nth(2, Ins),
            8,
            case ((al_nth(3, Ins) =:= 7) orelse ((al_nth(3, Ins) band 7) =:= 0)) of
                true -> 1;
                false -> 2
            end
        ];
        AlCase_6 when AlCase_6 =:= 39; AlCase_6 =:= 136; AlCase_6 =:= 144; AlCase_6 =:= 96; AlCase_6 =:= 98; AlCase_6 =:= 107; AlCase_6 =:= 115; AlCase_6 =:= 122; AlCase_6 =:= 128; AlCase_6 =:= 151 -> [
            al_nth(1, Ins),
            al_nth(2, Ins),
            case Op of
                39 -> 1;
                144 -> 2;
                AlCase_7 when AlCase_7 =:= 136; AlCase_7 =:= 115 -> 4;
                96 -> 8;
                AlCase_8 when AlCase_8 =:= 98; AlCase_8 =:= 151 -> 16;
                _ -> 32
            end,
            2
        ];
        AlCase_9 when AlCase_9 =:= 72; AlCase_9 =:= 73; AlCase_9 =:= 74 -> [al_nth(1, Ins), al_nth(2, Ins), 8, 3];
        14 -> [al_nth(2, Ins), al_nth(3, Ins), 0, 4];
        AlCase_10 when AlCase_10 =:= 40; AlCase_10 =:= 42; AlCase_10 =:= 44; AlCase_10 =:= 120; AlCase_10 =:= 148 -> [al_nth(2, Ins), nil, nil, 5];
        AlCase_11 when AlCase_11 =:= 41; AlCase_11 =:= 43; AlCase_11 =:= 45 -> [al_nth(1, Ins), nil, nil, 5];
        _ -> nil
    end.

%% Register operand positions (excluding memory bases) of a known IR opcode, or 'unk for an opcode the pass does not model.
xa_gcd_regpos(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 20; AlCase_1 =:= 21; AlCase_1 =:= 46; AlCase_1 =:= 47; AlCase_1 =:= 48; AlCase_1 =:= 49; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 52; AlCase_1 =:= 53; AlCase_1 =:= 54; AlCase_1 =:= 55; AlCase_1 =:= 68; AlCase_1 =:= 75; AlCase_1 =:= 103; AlCase_1 =:= 104; AlCase_1 =:= 105; AlCase_1 =:= 142; AlCase_1 =:= 150 -> nil;
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 22; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 28; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 37; AlCase_2 =:= 56; AlCase_2 =:= 69; AlCase_2 =:= 77; AlCase_2 =:= 78; AlCase_2 =:= 139; AlCase_2 =:= 163 -> [1, 2];
        AlCase_3 when AlCase_3 =:= 4; AlCase_3 =:= 10; AlCase_3 =:= 11; AlCase_3 =:= 12; AlCase_3 =:= 13; AlCase_3 =:= 31; AlCase_3 =:= 32; AlCase_3 =:= 33; AlCase_3 =:= 34; AlCase_3 =:= 35; AlCase_3 =:= 36; AlCase_3 =:= 15; AlCase_3 =:= 16; AlCase_3 =:= 18; AlCase_3 =:= 19; AlCase_3 =:= 57; AlCase_3 =:= 58; AlCase_3 =:= 59; AlCase_3 =:= 60; AlCase_3 =:= 61; AlCase_3 =:= 62; AlCase_3 =:= 63; AlCase_3 =:= 64; AlCase_3 =:= 65; AlCase_3 =:= 66; AlCase_3 =:= 67; AlCase_3 =:= 70; AlCase_3 =:= 80; AlCase_3 =:= 84; AlCase_3 =:= 93; AlCase_3 =:= 132; AlCase_3 =:= 137; AlCase_3 =:= 138; AlCase_3 =:= 141; AlCase_3 =:= 177; AlCase_3 =:= 178 -> [1];
        AlCase_4 when AlCase_4 =:= 2; AlCase_4 =:= 14; AlCase_4 =:= 38; AlCase_4 =:= 135; AlCase_4 =:= 143 -> [1];
        AlCase_5 when AlCase_5 =:= 3; AlCase_5 =:= 39; AlCase_5 =:= 136; AlCase_5 =:= 144; AlCase_5 =:= 72; AlCase_5 =:= 73; AlCase_5 =:= 74 -> [3];
        AlCase_6 when AlCase_6 =:= 17; AlCase_6 =:= 71; AlCase_6 =:= 79; AlCase_6 =:= 92; AlCase_6 =:= 140 -> [2];
        AlCase_7 when AlCase_7 =:= 40; AlCase_7 =:= 42; AlCase_7 =:= 44; AlCase_7 =:= 120; AlCase_7 =:= 148 -> [1, 3];
        AlCase_8 when AlCase_8 =:= 41; AlCase_8 =:= 43; AlCase_8 =:= 45 -> [2, 3];
        AlCase_9 when AlCase_9 =:= 76; AlCase_9 =:= 145 -> [2, 3];
        AlCase_10 when AlCase_10 =:= 81; AlCase_10 =:= 82; AlCase_10 =:= 83; AlCase_10 =:= 85; AlCase_10 =:= 86; AlCase_10 =:= 87; AlCase_10 =:= 88; AlCase_10 =:= 89; AlCase_10 =:= 90; AlCase_10 =:= 91; AlCase_10 =:= 94; AlCase_10 =:= 95; AlCase_10 =:= 96; AlCase_10 =:= 97; AlCase_10 =:= 98; AlCase_10 =:= 99; AlCase_10 =:= 100; AlCase_10 =:= 101; AlCase_10 =:= 102; AlCase_10 =:= 106; AlCase_10 =:= 107; AlCase_10 =:= 108; AlCase_10 =:= 109; AlCase_10 =:= 110; AlCase_10 =:= 111; AlCase_10 =:= 112; AlCase_10 =:= 113; AlCase_10 =:= 114; AlCase_10 =:= 115; AlCase_10 =:= 116; AlCase_10 =:= 117; AlCase_10 =:= 118; AlCase_10 =:= 119; AlCase_10 =:= 121; AlCase_10 =:= 122; AlCase_10 =:= 123; AlCase_10 =:= 124; AlCase_10 =:= 125; AlCase_10 =:= 126; AlCase_10 =:= 127; AlCase_10 =:= 128; AlCase_10 =:= 129; AlCase_10 =:= 130; AlCase_10 =:= 131; AlCase_10 =:= 133; AlCase_10 =:= 134; AlCase_10 =:= 151; AlCase_10 =:= 152; AlCase_10 =:= 153; AlCase_10 =:= 154; AlCase_10 =:= 155; AlCase_10 =:= 156; AlCase_10 =:= 157; AlCase_10 =:= 158; AlCase_10 =:= 159; AlCase_10 =:= 160; AlCase_10 =:= 161; AlCase_10 =:= 162; AlCase_10 =:= 164; AlCase_10 =:= 165; AlCase_10 =:= 166; AlCase_10 =:= 167; AlCase_10 =:= 168; AlCase_10 =:= 169; AlCase_10 =:= 170; AlCase_10 =:= 171; AlCase_10 =:= 172; AlCase_10 =:= 173; AlCase_10 =:= 174; AlCase_10 =:= 175; AlCase_10 =:= 176; AlCase_10 =:= 179 -> nil;
        _ -> unk
    end.

%% True when register r occupies one of the given operand positions of ins.
xa_gcd_reg_at_p(Ins, Poss, R) ->
    case (Poss =:= nil orelse Poss =:= []) of
        true -> nil;
        false -> case (al_nth(al_car(Poss), Ins) =:= R) of
            true -> true;
            false -> xa_gcd_reg_at_p(Ins, al_cdr(Poss), R)
        end
    end.

%% Slot mask of the rbp-relative byte range [lo, lo+w) inside the GC area of an n-slot frame, or -1 when the range
%% touches the count header or straddles the GC area boundary (0 when it lies wholly outside the area).
xa_gcd_range_mask(Lo, W, N) ->
    Hi = al_wrap((Lo + al_wrap((case (W < 1) of
    true -> 1;
    false -> W
end - 1)))),
    Gclo = al_wrap((-8 - al_wrap((8 * N)))),
    case (Lo >= 0) of
        true -> 0;
        false -> case (Hi < Gclo) of
            true -> 0;
            false -> case (Hi >= -8) of
                true -> -1;
                false -> case (Lo < Gclo) of
                    true -> -1;
                    false -> Ihi = (al_wrap((-9 - Lo)) bsr 3),
                    Ilo = (al_wrap((-9 - Hi)) bsr 3),
                    (xa_gcd_lowmask(al_wrap((Ihi + 1))) band (xa_gcd_lowmask(Ilo) bxor -1))
                end
            end
        end
    end.

%% True when ins may sit between a slot-address lea and the call that consumes it: a simple move/lea/store that
%% neither reads nor overwrites any pending staged-pointer register.
xa_gcd_window_ok_p(Ins, Regs) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 4; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 70 -> (not al_truthy(xa_sys_memq(al_nth(1, Ins), Regs)));
        1 -> ((not al_truthy(xa_sys_memq(al_nth(1, Ins), Regs))) andalso
            (not al_truthy(xa_sys_memq(al_nth(2, Ins), Regs))));
        AlCase_2 when AlCase_2 =:= 2; AlCase_2 =:= 14 -> ((not al_truthy(xa_sys_memq(al_nth(1, Ins), Regs))) andalso
            (not al_truthy(xa_sys_memq(al_nth(2, Ins), Regs))));
        3 -> ((not al_truthy(xa_sys_memq(al_nth(1, Ins), Regs))) andalso
            (not al_truthy(xa_sys_memq(al_nth(3, Ins), Regs))));
        142 -> (not al_truthy(xa_sys_memq(al_nth(1, Ins), Regs)));
        _ -> nil
    end.

%% Caller-saved registers that may carry a staged-argument slot pointer into the call that consumes it.
xa_gcd_scratch_reg_p(R) ->
    xa_sys_memq(R, [0, 1, 2, 6, 7, 8, 9, 10, 11]).

%% Jump tables emitted to the data section, as label -> list of target labels (data entries in forward order).
xa_gcd_jtables(Ds, Cur, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false -> case (al_car(al_car(Ds)) =:= 0) of
            true -> xa_gcd_jtables(al_cdr(Ds), al_nth(1, al_car(Ds)), Acc);
            false -> case ((al_car(al_car(Ds)) =:= 47) andalso (not (Cur =:= nil orelse Cur =:= []))) of
                true -> xa_gcd_jtables(
                    al_cdr(Ds),
                    Cur,
                    al_put(Acc, Cur, al_cons(al_nth(1, al_car(Ds)), case maps:is_key(Cur, Acc) of
                        true -> maps:get(Cur, Acc, nil);
                        false -> nil
                    end))
                );
                false -> xa_gcd_jtables(al_cdr(Ds), nil, Acc)
            end
        end
    end.

%% Data entries a function added to the module data accumulator: the prefix of CUR before OLD, in forward order.
xa_gcd_new_data(Cur, Old, Acc) ->
    case ((Cur =:= nil orelse Cur =:= []) orelse (Cur =:= Old)) of
        true -> Acc;
        false -> xa_gcd_new_data(al_cdr(Cur), Old, al_cons(al_car(Cur), Acc))
    end.

%% Label pre-pass over the instruction chunks: (ids leas jmpr-p count), IDS numbering the function's labels 0, 1,
%% ... in order (map label -> id), LEAS the labels materialized by lea-rip, JMPR-P whether it has an indirect jump,
%% COUNT the number of label definitions (more than the size of IDS only if a label is defined twice).
xa_gcd_label_ids(Xs, Chunks, K, Ids, Leas, Jr) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> case (Chunks =:= nil orelse Chunks =:= []) of
            true -> [Ids, Leas, Jr, K];
            false -> xa_gcd_label_ids(al_car(Chunks), al_cdr(Chunks), K, Ids, Leas, Jr)
        end;
        false -> case (al_car(al_car(Xs)) =:= 0) of
            true -> xa_gcd_label_ids(
                al_cdr(Xs),
                Chunks,
                al_wrap((K + 1)),
                al_put(Ids, al_car(al_cdr(al_car(Xs))), K),
                Leas,
                Jr
            );
            false -> case (al_car(al_car(Xs)) =:= 15) of
                true -> xa_gcd_label_ids(al_cdr(Xs), Chunks, K, Ids, al_cons(al_car(al_cdr(al_cdr(al_car(Xs)))), Leas), Jr);
                false -> case (al_car(al_car(Xs)) =:= 60) of
                    true -> xa_gcd_label_ids(al_cdr(Xs), Chunks, K, Ids, Leas, true);
                    false -> xa_gcd_label_ids(al_cdr(Xs), Chunks, K, Ids, Leas, Jr)
                end
            end
        end
    end.

%% Ids of the labels of a list that the function defines (address-taken code labels = possible landing pads).
xa_gcd_local_ids(Ls, Ids, Acc) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> Acc;
        false -> case (maps:is_key(al_car(Ls), Ids) andalso
            (not al_truthy(xa_sys_memq(maps:get(al_car(Ls), Ids, nil), Acc)))) of
            true -> xa_gcd_local_ids(al_cdr(Ls), Ids, al_cons(maps:get(al_car(Ls), Ids, nil), Acc));
            false -> xa_gcd_local_ids(al_cdr(Ls), Ids, Acc)
        end
    end.

%% True when ins may disturb a jump-table dispatch register rb between its table load and the jmp-r: control flow,
%% an opcode the pass does not model, or any use of rb as a register operand or memory base.
xa_gcd_jt_touch_p(Ins, Rb) ->
    Op = al_car(Ins),
    Rp = xa_gcd_regpos(Op),
    Mo = xa_gcd_memop(Ins),
    case xa_sys_memq(Op, [0, 5, 6, 7, 8, 9, 21, 46, 47, 48, 49, 59, 60]) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Rp =:= unk) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_gcd_reg_at_p(Ins, Rp, Rb) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            ((not (Mo =:= nil orelse Mo =:= [])) andalso (al_car(Mo) =:= Rb))
                    end
            end
    end.

%% True when the instructions after a table load, up to K of them, reach the jmp-r JINS itself without disturbing rb.
xa_gcd_jt_gap_ok_p(Xs, Jins, Rb, K) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Jins) of
            true -> true;
            false -> case ((K =< 0) orelse al_truthy(xa_gcd_jt_touch_p(al_car(Xs), Rb))) of
                true -> nil;
                false -> xa_gcd_jt_gap_ok_p(al_cdr(Xs), Jins, Rb, al_wrap((K - 1)))
            end
        end
    end.

%% True when TAIL (the instruction list from a lea-rip of a jump table) is exactly a dispatch through it ending at the
%% jmp-r JINS: lea-rip rA, table; mov rB, [rA + idx*8]; up to two instructions that leave rB alone; jmp-r rB.
xa_gcd_jt_match_p(Tail, Jins) ->
    Lea = al_car(Tail),
    Ld = case al_pairp(al_cdr(Tail)) of
        true -> al_car(al_cdr(Tail));
        false -> nil
    end,
    case (is_list(Ld) andalso Ld =/= []) of
        true ->
            case (al_car(Lea) =:= 15) of
                true ->
                    case (al_car(Ld) =:= 44) of
                        true ->
                            case (al_nth(2, Ld) =:= al_nth(1, Lea)) of
                                true ->
                                    case (al_nth(1, Ld) =:= al_nth(1, Jins)) of
                                        true ->
                                            xa_gcd_jt_gap_ok_p(al_cdr(al_cdr(Tail)), Jins, al_nth(1, Jins), 2);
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

%% Ids of a jump table's targets, or 'all when a target is not a label of this function.
xa_gcd_table_ids(Ls, Ids, Acc) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> Acc;
        false -> case maps:is_key(al_car(Ls), Ids) of
            true -> xa_gcd_table_ids(al_cdr(Ls), Ids, al_cons(maps:get(al_car(Ls), Ids, nil), Acc));
            false -> all
        end
    end.

%% Flush the pending GC slot effects as an event.
xa_gcd_flush(Gen, Kill, Evs) ->
    case ((Gen =:= 0) andalso (Kill =:= 0)) of
        true -> Evs;
        false -> al_cons(al_vec([0, Gen, Kill]), Evs)
    end.

%% Effect of an rbp-based memory operand (base disp width kind) or 'bail: (gen kill st).
xa_gcd_fwd_rbp(Ins, I, Mo, Gen, Kill, St) ->
    M = xa_gcd_range_mask(al_nth(1, Mo), al_nth(2, Mo), al_at(St, 2)),
    Knd = al_nth(3, Mo),
    Pregs = al_at(St, 5),
    case al_truthy(al_at(St, 4)) of
        true -> bail;
        false -> case (Knd =:= 5) of
            true -> bail;
            false -> case (M < 0) of
                true -> bail;
                false -> case (M =:= 0) of
                    true -> [Gen, Kill, St];
                    false -> case ((not (Pregs =:= nil orelse Pregs =:= [])) andalso (not (Knd =:= 4))) of
                        true -> bail;
                        false -> case (Knd =:= 0) of
                            true -> [(Gen bor (M band (Kill bxor -1))), Kill, St];
                            false -> case ((Knd =:= 1) andalso ((al_nth(1, Mo) band 7) =:= 0) andalso (M =:= (M band al_wrap((0 - M))))) of
                                true -> [Gen, (Kill bor M), St];
                                false -> case ((Knd =:= 4) andalso
                                    al_truthy(xa_gcd_scratch_reg_p(al_nth(1, Ins))) andalso
                                    (not al_truthy(xa_sys_memq(al_nth(1, Ins), Pregs)))) of
                                    true -> [
                                        Gen,
                                        Kill,
                                        al_put(al_put(case (Pregs =:= nil orelse Pregs =:= []) of
                                            true -> al_put(St, 11, I);
                                            false -> St
                                        end, 5, al_cons(al_nth(1, Ins), Pregs)), 6, (al_at(St, 6) bor xa_gcd_lowmask(xa_gcd_hibit(M, 0))))
                                    ];
                                    false -> bail
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Effect of any other instruction (register operands, memory operands, lea-rip) or 'bail: (gen kill st).
xa_gcd_fwd_mem(Ins, I, Gen, Kill, St) ->
    Rp = xa_gcd_regpos(al_car(Ins)),
    Pregs = al_at(St, 5),
    case (Rp =:= unk) of
        true -> bail;
        false -> case al_truthy(xa_gcd_reg_at_p(Ins, Rp, 5)) of
            true -> bail;
            false -> case ((not (Pregs =:= nil orelse Pregs =:= [])) andalso
                (not al_truthy(xa_gcd_window_ok_p(Ins, Pregs)))) of
                true -> bail;
                false -> case (al_car(Ins) =:= 15) of
                    true -> [Gen, Kill, al_put(St, 7, al_nth(2, Ins))];
                    false -> Mo = xa_gcd_memop(Ins),
                    case (Mo =:= nil orelse Mo =:= []) of
                        true -> [Gen, Kill, St];
                        false -> case (al_car(Mo) =:= 4) of
                            true -> case ((al_nth(3, Mo) =:= 4) andalso al_truthy(al_at(St, 4))) of
                                true -> [Gen, Kill, St];
                                false -> bail
                            end;
                            false -> case (al_car(Mo) =:= 5) of
                                true -> xa_gcd_fwd_rbp(Ins, I, Mo, Gen, Kill, St);
                                false -> [Gen, Kill, St]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Generic forward step through xa-gcd-fwd-mem.
xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St) ->
    R = xa_gcd_fwd_mem(al_car(Xs), I, Gen, Kill, St),
    case (R =:= bail) of
        true -> bail;
        false -> case (al_car(al_car(Xs)) =:= 15) of
            true -> xa_gcd_fwd(
                al_cdr(Xs),
                al_wrap((I + 1)),
                al_nth(0, R),
                al_nth(1, R),
                Evs,
                al_put(al_nth(2, R), 8, Xs)
            );
            false -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), al_nth(0, R), al_nth(1, R), Evs, al_nth(2, R))
        end
    end.

%% Close a block at an exit: flush, emit the exit event and leave frame-dead mode (no staged pointer may be pending).
xa_gcd_fwd_exit(Xs, I, Gen, Kill, Evs, St) ->
    case (not al_null(al_at(St, 5))) of
        true -> bail;
        false ->
            xa_gcd_fwd(
                al_cdr(Xs),
                al_wrap((I + 1)),
                0,
                0,
                al_cons(al_vec([4]), xa_gcd_flush(Gen, Kill, Evs)),
                case al_truthy(al_at(St, 4)) of
                    true -> al_put(St, 4, nil);
                    false -> St
                end
            )
    end.

%% Forward validation pass over the instruction chunks: checks every rbp use, records GC slot effects, labels,
%% branches, calls and exits as reversed events. Returns (events . instruction-count) or 'bail. Code after the
%% epilogue's mov rsp, rbp may only pop rbp, use non-rbp operands and leave the function.
xa_gcd_fwd(Xs, I, Gen, Kill, Evs, St) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            More = al_at(St, 9),
            case (not (More =:= nil orelse More =:= [])) of
                true -> xa_gcd_fwd(al_car(More), I, Gen, Kill, Evs, al_put(St, 9, al_cdr(More)));
                false -> case ((not al_null(al_at(St, 5))) orelse al_truthy(al_at(St, 4))) of
                    true -> bail;
                    false -> al_cons(xa_gcd_flush(Gen, Kill, Evs), I)
                end
            end;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case Op of
                AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 13; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36; AlCase_1 =:= 4; AlCase_1 =:= 61; AlCase_1 =:= 62; AlCase_1 =:= 63; AlCase_1 =:= 64; AlCase_1 =:= 65; AlCase_1 =:= 66; AlCase_1 =:= 57; AlCase_1 =:= 58; AlCase_1 =:= 67; AlCase_1 =:= 18; AlCase_1 =:= 20; AlCase_1 =:= 70; AlCase_1 =:= 137; AlCase_1 =:= 138 -> case ((al_car(al_cdr(Ins)) =:= 5) orelse (not al_null(al_at(St, 5)))) of
                    true -> xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St);
                    false -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St)
                end;
                AlCase_2 when AlCase_2 =:= 22; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 28; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 37; AlCase_2 =:= 56; AlCase_2 =:= 69; AlCase_2 =:= 77; AlCase_2 =:= 78; AlCase_2 =:= 139; AlCase_2 =:= 163 -> case ((al_car(al_cdr(Ins)) =:= 5) orelse
                    (al_car(al_cdr(al_cdr(Ins))) =:= 5) orelse
                    (not al_null(al_at(St, 5)))) of
                    true -> xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St);
                    false -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St)
                end;
                2 -> B = al_car(al_cdr(al_cdr(Ins))),
                case ((B =:= 5) andalso
                    al_null(al_at(St, 5)) andalso
                    (not al_truthy(al_at(St, 4))) andalso
                    (not (al_car(al_cdr(Ins)) =:= 5))) of
                    true -> M = xa_gcd_range_mask(al_nth(3, Ins), 8, al_at(St, 2)),
                    case (M =:= 0) of
                        true -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St);
                        false -> case (M > 0) of
                            true -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), (Gen bor (M band (Kill bxor -1))), Kill, Evs, St);
                            false -> bail
                        end
                    end;
                    false -> case ((B =:= 5) orelse
                        (B =:= 4) orelse
                        (al_car(al_cdr(Ins)) =:= 5) orelse
                        (not al_null(al_at(St, 5)))) of
                        true -> xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St);
                        false -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St)
                    end
                end;
                3 -> B_1 = al_car(al_cdr(Ins)),
                case ((B_1 =:= 5) andalso
                    al_null(al_at(St, 5)) andalso
                    (not al_truthy(al_at(St, 4))) andalso
                    (not (al_nth(3, Ins) =:= 5))) of
                    true -> M_1 = xa_gcd_range_mask(al_nth(2, Ins), 8, al_at(St, 2)),
                    case (M_1 =:= 0) of
                        true -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St);
                        false -> case ((M_1 > 0) andalso ((al_nth(2, Ins) band 7) =:= 0)) of
                            true -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, (Kill bor M_1), Evs, St);
                            false -> bail
                        end
                    end;
                    false -> case ((B_1 =:= 5) orelse
                        (B_1 =:= 4) orelse
                        (al_nth(3, Ins) =:= 5) orelse
                        (not al_null(al_at(St, 5)))) of
                        true -> xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St);
                        false -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St)
                    end
                end;
                0 -> case (al_truthy(al_at(St, 4)) orelse (not al_null(al_at(St, 5)))) of
                    true -> bail;
                    false ->
                        xa_gcd_fwd(
                            al_cdr(Xs),
                            al_wrap((I + 1)),
                            0,
                            0,
                            al_cons(al_vec([1, maps:get(al_car(al_cdr(Ins)), al_at(St, 0), nil), I]), xa_gcd_flush(Gen, Kill, Evs)),
                            St
                        )
                end;
                AlCase_3 when AlCase_3 =:= 5; AlCase_3 =:= 6 -> Id = maps:get(al_nth(2, Ins), al_at(St, 0), nil),
                case (al_truthy(al_at(St, 4)) orelse (not al_null(al_at(St, 5)))) of
                    true -> bail;
                    false -> case (not (Id =:= nil orelse Id =:= [])) of
                        true -> xa_gcd_fwd(
                            al_cdr(Xs),
                            al_wrap((I + 1)),
                            0,
                            0,
                            al_cons(al_vec([2, Id, I]), xa_gcd_flush(Gen, Kill, Evs)),
                            St
                        );
                        false -> case al_truthy(al_at(St, 1)) of
                            true -> xa_gcd_fwd(
                                al_cdr(Xs),
                                al_wrap((I + 1)),
                                0,
                                0,
                                al_cons(al_vec([7, I, 0]), xa_gcd_flush(Gen, Kill, Evs)),
                                St
                            );
                            false -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St)
                        end
                    end
                end;
                AlCase_4 when AlCase_4 =:= 7; AlCase_4 =:= 8 -> Id_1 = maps:get(al_car(al_cdr(Ins)), al_at(St, 0), nil),
                case (not al_null(al_at(St, 5))) of
                    true -> bail;
                    false -> case (not (Id_1 =:= nil orelse Id_1 =:= [])) of
                        true -> case al_truthy(al_at(St, 4)) of
                            true -> bail;
                            false ->
                                xa_gcd_fwd(
                                    al_cdr(Xs),
                                    al_wrap((I + 1)),
                                    0,
                                    0,
                                    al_cons(al_vec([3, Id_1, I]), xa_gcd_flush(Gen, Kill, Evs)),
                                    St
                                )
                        end;
                        false -> case (al_truthy(al_at(St, 1)) andalso (not al_truthy(al_at(St, 4)))) of
                            true -> xa_gcd_fwd(
                                al_cdr(Xs),
                                al_wrap((I + 1)),
                                0,
                                0,
                                [al_vec([4]) | al_cons(al_vec([7, I, 1]), xa_gcd_flush(Gen, Kill, Evs))],
                                St
                            );
                            false -> xa_gcd_fwd_exit(Xs, I, Gen, Kill, Evs, St)
                        end
                    end
                end;
                60 -> case ((not al_null(al_at(St, 5))) orelse (al_car(al_cdr(Ins)) =:= 5)) of
                    true -> bail;
                    false -> case al_truthy(al_at(St, 4)) of
                        true -> xa_gcd_fwd_exit(Xs, I, Gen, Kill, Evs, St);
                        false -> Tl = al_at(St, 7),
                        Jt = al_at(St, 10),
                        Tids = case ((not (Tl =:= nil orelse Tl =:= [])) andalso
                            al_pairp(al_at(St, 8)) andalso
                            maps:is_key(Tl, Jt) andalso
                            al_truthy(xa_gcd_jt_match_p(al_at(St, 8), Ins))) of
                            true -> xa_gcd_table_ids(maps:get(Tl, Jt, nil), al_at(St, 0), nil);
                            false -> all
                        end,
                        xa_gcd_fwd(
                            al_cdr(Xs),
                            al_wrap((I + 1)),
                            0,
                            0,
                            al_cons(al_vec([5, Tids, I]), xa_gcd_flush(Gen, Kill, Evs)),
                            St
                        )
                    end
                end;
                AlCase_5 when AlCase_5 =:= 9; AlCase_5 =:= 59 -> case al_truthy(al_at(St, 4)) of
                    true -> bail;
                    false -> case ((Op =:= 59) andalso (al_car(al_cdr(Ins)) =:= 5)) of
                        true -> bail;
                        false -> Sp = case ((Op =:= 9) andalso maps:is_key(al_car(al_cdr(Ins)), al_at(St, 3))) of
                            true -> 2;
                            false -> 1
                        end,
                        xa_gcd_fwd(
                            al_cdr(Xs),
                            al_wrap((I + 1)),
                            0,
                            0,
                            al_cons(al_vec([
                                6,
                                I,
                                al_at(St, 6),
                                Sp,
                                case al_null(al_at(St, 5)) of
                                    true -> I;
                                    false -> al_at(St, 11)
                                end
                            ]), xa_gcd_flush(Gen, Kill, Evs)),
                            case al_null(al_at(St, 5)) of
                                true -> St;
                                false -> al_put(al_put(St, 5, nil), 6, 0)
                            end
                        )
                    end
                end;
                21 -> case al_truthy(al_at(St, 4)) of
                    true -> xa_gcd_fwd_exit(Xs, I, Gen, Kill, Evs, St);
                    false -> bail
                end;
                AlCase_6 when AlCase_6 =:= 46; AlCase_6 =:= 47; AlCase_6 =:= 48; AlCase_6 =:= 49 -> case al_truthy(al_at(St, 4)) of
                    true -> bail;
                    false -> xa_gcd_fwd_exit(Xs, I, Gen, Kill, Evs, St)
                end;
                1 -> case ((al_car(al_cdr(Ins)) =:= 4) andalso (al_car(al_cdr(al_cdr(Ins))) =:= 5)) of
                    true -> case (al_truthy(al_at(St, 4)) orelse (not al_null(al_at(St, 5)))) of
                        true -> bail;
                        false ->
                            xa_gcd_fwd(
                                al_cdr(Xs),
                                al_wrap((I + 1)),
                                0,
                                0,
                                al_cons(al_vec([4]), xa_gcd_flush(Gen, Kill, Evs)),
                                al_put(St, 4, true)
                            )
                    end;
                    false -> case ((al_car(al_cdr(Ins)) =:= 5) orelse
                        (al_car(al_cdr(al_cdr(Ins))) =:= 5) orelse
                        (not al_null(al_at(St, 5)))) of
                        true -> xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St);
                        false -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St)
                    end
                end;
                19 -> case (al_car(al_cdr(Ins)) =:= 5) of
                    true ->
                        case al_truthy(al_at(St, 4)) of
                            true -> xa_gcd_fwd(al_cdr(Xs), al_wrap((I + 1)), Gen, Kill, Evs, St);
                            false -> bail
                        end;
                    false -> xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St)
                end;
                _ -> xa_gcd_fwd_gen(Xs, I, Gen, Kill, Evs, St)
            end
    end.

%% Live-in of label id t while walking backward: this pass's value when the label was already visited and is
%% near (CUR lists the visited labels k, k+1, ... in order), else -1 - (the previous pass's value), flagging staleness.
xa_gcd_lv(T1, K, Cur, Old) ->
    D = al_wrap((T1 - K)),
    case ((D >= 0) andalso (D < 48)) of
        true -> al_nth(D, Cur);
        false -> al_wrap((-1 - al_at(Old, T1)))
    end.

%% Union of the live-ins of a list of label ids as (mask . stale-p).
xa_gcd_lv_union(Ts, K, Cur, Old, Acc, Stale) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> al_cons(Acc, Stale);
        false ->
            V = xa_gcd_lv(al_car(Ts), K, Cur, Old),
            case (V < 0) of
                true -> xa_gcd_lv_union(al_cdr(Ts), K, Cur, Old, (Acc bor al_wrap((-1 - V))), true);
                false -> xa_gcd_lv_union(al_cdr(Ts), K, Cur, Old, (Acc bor V), Stale)
            end
    end.

%% List of label ids 0..n-1.
xa_gcd_iota(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_gcd_iota(al_wrap((N - 1)), al_cons(al_wrap((N - 1)), Acc))
    end.

%% Backward state vector: 0 old (previous pass values), 1 handler ids, 2 n labels, 3 changed-p, 4 stale-p.
%% One backward liveness pass over the reversed events. LIVE is the GC slot set live at the current point, K the id
%% of the nearest following label (its block region), CUR this pass's label values. Records every GC safepoint as
%% (vec idx live-after region ins) in program order, INS the index its count store goes before. Returns (vec cur entry-live records changed-p stale-p).
xa_gcd_bwd(Evs, Live, K, Cur, Recs, Bs) ->
    case (Evs =:= nil orelse Evs =:= []) of
        true -> al_vec([Cur, Live, Recs, al_at(Bs, 3), al_at(Bs, 4)]);
        false ->
            E = al_car(Evs),
            Tag = al_at(E, 0),
            case Tag of
                0 -> xa_gcd_bwd(al_cdr(Evs), (al_at(E, 1) bor (Live band (al_at(E, 2) bxor -1))), K, Cur, Recs, Bs);
                1 -> Id = al_at(E, 1),
                xa_gcd_bwd(
                    al_cdr(Evs),
                    Live,
                    Id,
                    al_cons(Live, Cur),
                    Recs,
                    case (al_truthy(al_at(Bs, 3)) orelse (Live =:= al_at(al_at(Bs, 0), Id))) of
                        true -> Bs;
                        false -> al_put(Bs, 3, true)
                    end
                );
                AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 3 -> V = xa_gcd_lv(al_at(E, 1), K, Cur, al_at(Bs, 0)),
                xa_gcd_bwd(
                    al_cdr(Evs),
                    (case (Tag =:= 2) of
                        true -> Live;
                        false -> 0
                    end bor case (V < 0) of
                        true -> al_wrap((-1 - V));
                        false -> V
                    end),
                    K,
                    Cur,
                    Recs,
                    case ((V < 0) andalso (not al_truthy(al_at(Bs, 4)))) of
                        true -> al_put(Bs, 4, true);
                        false -> Bs
                    end
                );
                4 -> xa_gcd_bwd(al_cdr(Evs), 0, K, Cur, Recs, Bs);
                5 -> U = xa_gcd_lv_union(
                    case (al_at(E, 1) =:= all) of
                        true -> xa_gcd_iota(al_at(Bs, 2), nil);
                        false -> al_at(E, 1)
                    end,
                    K,
                    Cur,
                    al_at(Bs, 0),
                    0,
                    nil
                ),
                xa_gcd_bwd(
                    al_cdr(Evs),
                    al_car(U),
                    K,
                    Cur,
                    Recs,
                    case (al_truthy(al_cdr(U)) andalso (not al_truthy(al_at(Bs, 4)))) of
                        true -> al_put(Bs, 4, true);
                        false -> Bs
                    end
                );
                6 -> Hu = case al_null(al_at(Bs, 1)) of
                    true -> [0];
                    false -> xa_gcd_lv_union(al_at(Bs, 1), K, Cur, al_at(Bs, 0), 0, nil)
                end,
                La = ((Live bor al_at(E, 2)) bor al_car(Hu)),
                Bs1 = case (al_truthy(al_cdr(Hu)) andalso (not al_truthy(al_at(Bs, 4)))) of
                    true -> al_put(Bs, 4, true);
                    false -> Bs
                end,
                xa_gcd_bwd(
                    al_cdr(Evs),
                    La,
                    K,
                    Cur,
                    case (al_at(E, 3) =:= 1) of
                        true -> al_cons(al_vec([al_at(E, 1), La, K, al_at(E, 4)]), Recs);
                        false -> Recs
                    end,
                    Bs1
                );
                7 -> Hu_1 = xa_gcd_lv_union(al_at(Bs, 1), K, Cur, al_at(Bs, 0), 0, nil),
                La_1 = (case (al_at(E, 2) =:= 0) of
    true -> Live;
    false -> 0
end bor al_car(Hu_1)),
                Bs1_1 = case (al_truthy(al_cdr(Hu_1)) andalso (not al_truthy(al_at(Bs, 4)))) of
                    true -> al_put(Bs, 4, true);
                    false -> Bs
                end,
                xa_gcd_bwd(
                    al_cdr(Evs),
                    La_1,
                    K,
                    Cur,
                    al_cons(al_vec([al_at(E, 1), La_1, K, al_at(E, 1)]), Recs),
                    Bs1_1
                );
                _ -> xa_gcd_bwd(al_cdr(Evs), Live, K, Cur, Recs, Bs)
            end
    end.

%% Iterate backward passes to a fixed point; returns (entry-live . records) or nil after 40 passes.
xa_gcd_solve(Evs, Nl, Hids, Old, N) ->
    case (N > 40) of
        true -> nil;
        false ->
            R = xa_gcd_bwd(Evs, 0, Nl, nil, nil, al_vec([Old, Hids, Nl, nil, nil])),
            case (al_truthy(al_at(R, 3)) andalso al_truthy(al_at(R, 4))) of
                true -> xa_gcd_solve(Evs, Nl, Hids, al_apply(vec, al_at(R, 0)), al_wrap((N + 1)));
                false -> al_cons(al_at(R, 1), al_at(R, 2))
            end
    end.

%% List of k zeros.
xa_gcd_zeros(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_gcd_zeros(al_wrap((K - 1)), al_cons(0, Acc))
    end.

%% Decide the count stores over the GC safepoint records in program order. BASE here is the count floor F: the
%% count in [rbp-8] never drops below it and slots below it stay valid (filled by the prologue, always scanned). The
%% count known to be in [rbp-8] is F at every block region start (label) and the stored need after each store; a
%% safepoint whose live slots reach past it stores its need (F or one past its highest live slot) after nil-filling
%% every dead slot between F and the need. Returns the plan ((idx fills count) ...) in ascending instruction order.
xa_gcd_decide(Recs, L, Rg, Base, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Rc = al_car(Recs),
            L1 = case (al_at(Rc, 2) =:= Rg) of
                true -> L;
                false -> Base
            end,
            Le = al_at(Rc, 1),
            H = xa_gcd_hibit(Le, 0),
            Nd = case (H > Base) of
                true -> H;
                false -> Base
            end,
            case (L1 >= Nd) of
                true -> xa_gcd_decide(al_cdr(Recs), L1, al_at(Rc, 2), Base, Acc);
                false ->
                    xa_gcd_decide(
                        al_cdr(Recs),
                        Nd,
                        al_at(Rc, 2),
                        Base,
                        al_cons([al_at(Rc, 3), (xa_gcd_lowmask(Nd) band ((Le bor xa_gcd_lowmask(Base)) bxor -1)), Nd], Acc)
                    )
            end
    end.

%% Prepend nil stores for every slot in mask m (slot i lives at [rbp-16-8i]) onto a reversed accumulator.
xa_gcd_emit_fills(M, I, Acc) ->
    case (M =:= 0) of
        true -> Acc;
        false -> case ((M band 1) =:= 1) of
            true -> xa_gcd_emit_fills(
                (M bsr 1),
                al_wrap((I + 1)),
                al_cons([142, 5, al_wrap((-16 - al_wrap((8 * I)))), 7], Acc)
            );
            false -> xa_gcd_emit_fills((M bsr 1), al_wrap((I + 1)), Acc)
        end
    end.

%% Instruction indices of the labels, in id order (label events arrive in reverse program order, highest id first).
xa_gcd_label_pos(Evs, Acc) ->
    case (Evs =:= nil orelse Evs =:= []) of
        true -> Acc;
        false -> case (al_at(al_car(Evs), 0) =:= 1) of
            true -> xa_gcd_label_pos(al_cdr(Evs), al_cons(al_at(al_car(Evs), 2), Acc));
            false -> xa_gcd_label_pos(al_cdr(Evs), Acc)
        end
    end.

%% Smallest index among label ids TS whose position is at or before instruction i, or -1.
xa_gcd_min_back(Ts, Pos, I, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> Acc;
        false ->
            Q = al_at(Pos, al_car(Ts)),
            xa_gcd_min_back(
                al_cdr(Ts),
                Pos,
                I,
                case ((Q =< I) andalso ((Acc < 0) orelse (Q < Acc))) of
                    true -> Q;
                    false -> Acc
                end
            )
    end.

%% Back-edge intervals (start . end) of the event CFG: a local jump, jump-table jump (any label for 'all) or, with
%% landing pads HIDS, a safepoint that may reach a label at or before it closes a possible cycle [start, end].
xa_gcd_back_edges(Evs, Pos, Hids, All, Acc) ->
    case (Evs =:= nil orelse Evs =:= []) of
        true -> Acc;
        false ->
            E = al_car(Evs),
            Tag = al_at(E, 0),
            B = case Tag of
                AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 3 -> case (al_at(Pos, al_at(E, 1)) =< al_at(E, 2)) of
                    true -> al_at(Pos, al_at(E, 1));
                    false -> -1
                end;
                5 -> xa_gcd_min_back(
                    case (al_at(E, 1) =:= all) of
                        true -> All;
                        false -> al_at(E, 1)
                    end,
                    Pos,
                    al_at(E, 2),
                    -1
                );
                AlCase_2 when AlCase_2 =:= 6; AlCase_2 =:= 7 -> case (Hids =:= nil orelse Hids =:= []) of
                    true -> -1;
                    false -> xa_gcd_min_back(Hids, Pos, al_at(E, 1), -1)
                end;
                _ -> -1
            end,
            xa_gcd_back_edges(
                al_cdr(Evs),
                Pos,
                Hids,
                All,
                case (B < 0) of
                    true -> Acc;
                    false ->
                        al_cons(al_cons(B, case (Tag >= 6) of
                    true -> al_at(E, 1);
                    false -> al_at(E, 2)
                end), Acc)
                end
            )
    end.

%% True when position q starts a back-edge interval closed from hot code (before COLD): a loop head label. Jumps
%% from the out-of-line slow paths back into the body are returns from rare paths, not loops.
xa_gcd_loop_head_p(Q, Ivs, Cold) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Ivs)) =:= Q) andalso (al_cdr(al_car(Ivs)) < Cold)) of
            true -> true;
            false -> xa_gcd_loop_head_p(Q, al_cdr(Ivs), Cold)
        end
    end.

%% Largest count needed by a hot GC safepoint record (before instruction COLD) in a loop head's block region (the
%% label opening its region is a back-edge target, so it runs on every iteration that passes the head), at least M.
%% Those needs become the count floor set once by the prologue instead of count stores repeated per iteration;
%% safepoints elsewhere in a loop (one arm of a dispatch, slow paths) keep count stores on their own paths.
xa_gcd_loop_floor(Recs, Cold, Ivs, Pos, M) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> M;
        false ->
            Rc = al_car(Recs),
            H = xa_gcd_hibit(al_at(Rc, 1), 0),
            K = al_at(Rc, 2),
            xa_gcd_loop_floor(
                al_cdr(Recs),
                Cold,
                Ivs,
                Pos,
                case ((H > M) andalso
                    (al_at(Rc, 0) < Cold) andalso
                    (K > 0) andalso
                    al_truthy(xa_gcd_loop_head_p(al_at(Pos, al_wrap((K - 1))), Ivs, Cold))) of
                    true -> H;
                    false -> M
                end
            )
    end.

%% True when some GC safepoint record needs more than M slots.
xa_gcd_needs_above_p(Recs, M) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> nil;
        false -> case (xa_gcd_hibit(al_at(al_car(Recs), 1), 0) > M) of
            true -> true;
            false -> xa_gcd_needs_above_p(al_cdr(Recs), M)
        end
    end.

%% Push the instruction chunks onto the reversed accumulator ACC (the caller's code buffer), each planned
%% safepoint preceded by its nil fills and its count store.
xa_gcd_rewrite(Xs, Chunks, I, Plan, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> case (Chunks =:= nil orelse Chunks =:= []) of
            true -> Acc;
            false -> xa_gcd_rewrite(al_car(Chunks), al_cdr(Chunks), I, Plan, Acc)
        end;
        false -> case (Plan =:= nil orelse Plan =:= []) of
            true -> xa_gcd_rewrite(nil, Chunks, I, Plan, xa_rev_prepend(Xs, Acc));
            false -> case (I =:= al_car(al_car(Plan))) of
                true -> P = al_car(Plan),
                xa_gcd_rewrite(
                    al_cdr(Xs),
                    Chunks,
                    al_wrap((I + 1)),
                    al_cdr(Plan),
                    [al_car(Xs) | al_cons([142, 5, -8, al_nth(2, P)], xa_gcd_emit_fills(al_nth(1, P), 0, Acc))]
                );
                false -> xa_gcd_rewrite(al_cdr(Xs), Chunks, al_wrap((I + 1)), Plan, al_cons(al_car(Xs), Acc))
            end
        end
    end.

%% Entry point. CHUNKS: a counted function's instructions after its prologue, as a list of forward instruction lists
%% (numeric opcodes; anything else makes the pass decline); NS: its GC slot count (slot i at [rbp-16-8i]); BASE:
%% slots 0..BASE-1 the prologue always fills (saved callee roots); DNEW/DOLD: the module data accumulator after and
%% before the function was compiled (its jump tables are the data entries in between, read only when it has an
%% indirect jump); NOGC: call targets that can neither collect nor unwind (map label -> t, nil = none); COLD: index of the first
%% instruction of the out-of-line cold code (slow paths), or a huge number. Returns (initmask plan count) for
%% xa-gcd-rewrite, or nil when the pass does not apply (keep the full nil-filling prologue). COUNT, the count the
%% prologue pushes, is the floor F: the largest need of the hot-code safepoints that may repeat inside a loop (BASE
%% when none). INITMASK = every non-base slot below F plus the slots read before written; PLAN = the count stores
%% raising the count above F where needed. nil when F = NS (that is the full prologue). In a function that
%% materializes the address of one of its own labels (a catch landing pad), every call and external jump may also
%% enter every such label.
xa_gcd_run(Chunks, Ns, Base, Dnew, Dold, Nogc, Cold) ->
    case ((Ns =< Base) orelse (Ns > 50) orelse (Chunks =:= nil orelse Chunks =:= [])) of
        true -> nil;
        false ->
            Lp = xa_gcd_label_ids(al_car(Chunks), al_cdr(Chunks), 0, #{}, nil, nil),
            Ids = al_car(Lp),
            Hids = xa_gcd_local_ids(al_nth(1, Lp), Ids, nil),
            Jt = case al_truthy(al_nth(2, Lp)) of
                true -> xa_gcd_jtables(xa_gcd_new_data(Dnew, Dold, nil), nil, #{});
                false -> #{}
            end,
            St0 = al_vec([
                Ids,
                (not (Hids =:= nil orelse Hids =:= [])),
                Ns,
                case (Nogc =:= nil orelse Nogc =:= []) of
                    true -> #{};
                    false -> Nogc
                end,
                nil,
                nil,
                0,
                nil,
                nil,
                al_cdr(Chunks),
                Jt,
                0
            ]),
            Fw = xa_gcd_fwd(al_car(Chunks), 0, 0, 0, nil, St0),
            case ((Fw =:= bail) orelse (not (al_nth(3, Lp) =:= al_len(Ids)))) of
                true -> nil;
                false ->
                    Nl = al_len(Ids),
                    Sol = xa_gcd_solve(al_car(Fw), Nl, Hids, al_apply(vec, xa_gcd_zeros(Nl, nil)), 0),
                    Fl = case (Sol =:= nil orelse Sol =:= []) of
                        true -> Ns;
                        false -> case (not al_truthy(xa_gcd_needs_above_p(al_cdr(Sol), Base))) of
                            true -> Base;
                            false -> Pos = al_apply(vec, xa_gcd_label_pos(al_car(Fw), nil)),
                            xa_gcd_loop_floor(
                                al_cdr(Sol),
                                Cold,
                                xa_gcd_back_edges(al_car(Fw), Pos, Hids, xa_gcd_iota(Nl, nil), nil),
                                Pos,
                                Base
                            )
                        end
                    end,
                    case (Fl >= Ns) of
                        true -> nil;
                        false ->
                            [
                                ((xa_gcd_lowmask(Fl) bor al_car(Sol)) band (xa_gcd_lowmask(Base) bxor -1)),
                                xa_gcd_decide(al_cdr(Sol), Fl, -1, Fl, nil),
                                Fl
                            ]
                    end
            end
    end.

%% Format a [base +/- disp] memory operand in Intel-syntax GAS assembly.
% -spec xa_gas_mem(integer(), integer()) -> string().
xa_gas_mem(Base, Disp) ->
    Bn = xa_reg_name(Base),
    case (Disp =:= 0) of
        true -> xa_cat3("[", Bn, "]");
        false -> case (Disp > 0) of
            true -> xa_cat5("[", Bn, " + ", al_str(Disp), "]");
            false -> Negd = (0 - Disp),
            xa_cat5("[", Bn, " - ", al_str(Negd), "]")
        end
    end.

%% Format a scaled SIB [base + idx*scale +/- disp] memory operand in Intel-syntax GAS assembly.
% -spec xa_gas_idxmem_disp(integer(), integer(), integer(), integer()) -> string().
xa_gas_idxmem_disp(Base, Idx, Scale, Disp) ->
    Bn = xa_reg_name(Base),
    Iname = xa_reg_name(Idx),
    Idxpart = case (Scale =:= 1) of
        true -> Iname;
        false -> (Iname ++ ("*" ++ al_str(Scale)))
    end,
    Dpart = case (Disp =:= 0) of
        true -> "";
        false -> case (Disp > 0) of
            true -> (" + " ++ al_str(Disp));
            false -> (" - " ++ al_str((0 - Disp)))
        end
    end,
    ("[" ++ (Bn ++ (" + " ++ (Idxpart ++ (Dpart ++ "]"))))).

%% Format a raw string's bytes as a comma-separated decimal list for GAS .byte directives.
% -spec xa_gas_bytes_loop(string(), integer(), integer(), xa_ir_str_list()) -> string().
xa_gas_bytes_loop(S, Idx, Lim, Acc) ->
    case (Idx >= Lim) of
        true -> xa_join_rev(Acc);
        false ->
            Cc = al_at(S, Idx),
            Piece = al_str(Cc),
            case (Acc =:= nil orelse Acc =:= []) of
                true -> xa_gas_bytes_loop(S, al_wrap((Idx + 1)), Lim, [Piece]);
                false -> xa_gas_bytes_loop(S, al_wrap((Idx + 1)), Lim, [Piece | al_cons(", ", Acc)])
            end
    end.

%% Map numeric ALU/shift/compare IR opcodes to their GAS Intel mnemonic strings.
% -spec xa_gas_alu_op(integer()) -> string().
xa_gas_alu_op(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 23; AlCase_1 =:= 11 -> "add";
        AlCase_2 when AlCase_2 =:= 24; AlCase_2 =:= 12 -> "sub";
        AlCase_3 when AlCase_3 =:= 26; AlCase_3 =:= 31 -> "and";
        AlCase_4 when AlCase_4 =:= 25; AlCase_4 =:= 32 -> "or";
        AlCase_5 when AlCase_5 =:= 27; AlCase_5 =:= 33 -> "xor";
        29 -> "adc";
        30 -> "sbb";
        AlCase_6 when AlCase_6 =:= 22; AlCase_6 =:= 10 -> "cmp";
        AlCase_7 when AlCase_7 =:= 28; AlCase_7 =:= 13 -> "test";
        34 -> "shl";
        35 -> "shr";
        36 -> "sar";
        _ -> "imul"
    end.

%% Render a raw byte string as a GAS .byte directive line (or empty string if length 0).
% -spec xa_gas_ascii(string()) -> string().
xa_gas_ascii(S) ->
    case (al_len(S) =:= 0) of
        true -> "";
        false ->
            Body = xa_gas_bytes_loop(S, 0, al_len(S), nil),
            xa_cat3("  .byte ", Body, "\n")
    end.

%% Format a label ID as a GAS symbol name, prefixing numeric local labels with '.L'.
xa_gas_lbl(Lbl) ->
    case is_number(Lbl) of
        true -> (".L" ++ al_str(Lbl));
        false -> Lbl
    end.

%% Render one normalized x86-64 IR instruction as an Intel-syntax GAS assembly line.
xa_gas_inst(Ins) ->
    Op = al_car(Ins),
    case Op of
        0 -> (xa_gas_lbl(al_nth(1, Ins)) ++ ":\n");
        1 -> xa_cat5("  mov ", xa_reg_name(al_nth(1, Ins)), ", ", xa_reg_name(al_nth(2, Ins)), "\n");
        2 -> xa_gas_rm("  mov ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        3 -> xa_gas_mr("  mov qword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_reg_name(al_nth(3, Ins)));
        4 -> xa_cat5("  mov ", xa_reg_name(al_nth(1, Ins)), ", ", al_str(al_nth(2, Ins)), "\n");
        AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6 -> xa_cat5("  j", al_nth(1, Ins), " ", xa_gas_lbl(al_nth(2, Ins)), "\n");
        AlCase_2 when AlCase_2 =:= 7; AlCase_2 =:= 8 -> xa_cat3("  jmp ", xa_gas_lbl(al_nth(1, Ins)), "\n");
        9 -> xa_cat3("  call ", xa_gas_lbl(al_nth(1, Ins)), "\n");
        AlCase_3 when AlCase_3 =:= 10; AlCase_3 =:= 11; AlCase_3 =:= 12; AlCase_3 =:= 13; AlCase_3 =:= 31; AlCase_3 =:= 32; AlCase_3 =:= 33; AlCase_3 =:= 34; AlCase_3 =:= 35; AlCase_3 =:= 36 -> xa_gas_alu_line(("  " ++ xa_gas_alu_op(Op)), xa_reg_name(al_nth(1, Ins)), al_str(al_nth(2, Ins)));
        14 -> xa_gas_learm(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        15 -> xa_cat5("  lea ", xa_reg_name(al_nth(1, Ins)), ", [rip + ", xa_gas_lbl(al_nth(2, Ins)), "]\n");
        16 -> xa_cat5(
            "  mov ",
            xa_reg_name(al_nth(1, Ins)),
            ", qword ptr [rip + ",
            xa_gas_lbl(al_nth(2, Ins)),
            "]\n"
        );
        17 -> xa_cat5(
            "  mov qword ptr [rip + ",
            xa_gas_lbl(al_nth(1, Ins)),
            "], ",
            xa_reg_name(al_nth(2, Ins)),
            "\n"
        );
        18 -> xa_cat3("  push ", xa_reg_name(al_nth(1, Ins)), "\n");
        19 -> xa_cat3("  pop ", xa_reg_name(al_nth(1, Ins)), "\n");
        20 -> xa_cat3("  push ", al_str(al_nth(1, Ins)), "\n");
        21 -> "  ret\n";
        38 -> xa_gas_movzxrm(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        39 -> xa_gas_mr("  mov byte ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_reg8_name(al_nth(3, Ins)));
        40 -> xa_gas_rx_disp(
            "  movzx ",
            xa_reg_name(al_nth(1, Ins)),
            ", byte ptr ",
            al_nth(2, Ins),
            al_nth(3, Ins),
            1,
            xa_idx_disp(Ins)
        );
        41 -> xa_gas_xr_disp(
            "  mov byte ptr ",
            al_nth(1, Ins),
            al_nth(2, Ins),
            1,
            xa_idx_disp(Ins),
            xa_reg8_name(al_nth(3, Ins))
        );
        42 -> xa_gas_rx_disp(
            "  mov ",
            xa_reg32_name(al_nth(1, Ins)),
            ", dword ptr ",
            al_nth(2, Ins),
            al_nth(3, Ins),
            4,
            xa_idx_disp(Ins)
        );
        43 -> xa_gas_xr_disp(
            "  mov dword ptr ",
            al_nth(1, Ins),
            al_nth(2, Ins),
            4,
            xa_idx_disp(Ins),
            xa_reg32_name(al_nth(3, Ins))
        );
        44 -> xa_gas_rx_disp(
            "  mov ",
            xa_reg_name(al_nth(1, Ins)),
            ", qword ptr ",
            al_nth(2, Ins),
            al_nth(3, Ins),
            8,
            xa_idx_disp(Ins)
        );
        45 -> xa_gas_xr_disp(
            "  mov qword ptr ",
            al_nth(1, Ins),
            al_nth(2, Ins),
            8,
            xa_idx_disp(Ins),
            xa_reg_name(al_nth(3, Ins))
        );
        46 -> xa_cat3("  .quad ", al_str(al_nth(1, Ins)), "\n");
        47 -> xa_cat3("  .quad ", xa_gas_lbl(al_nth(1, Ins)), "\n");
        48 -> xa_gas_ascii(al_nth(1, Ins));
        49 -> xa_cat3("  .zero ", al_str(al_nth(1, Ins)), "\n");
        50 -> "  .p2align 3\n";
        51 -> "  .p2align 4\n";
        52 -> "  cqo\n";
        53 -> "  syscall\n";
        54 -> "  rep movsb\n";
        55 -> "  rep movsq\n";
        56 -> xa_cat5("  mov ", xa_reg32_name(al_nth(1, Ins)), ", ", xa_reg32_name(al_nth(2, Ins)), "\n");
        135 -> xa_cat5(
            "  mov ",
            xa_reg32_name(al_nth(1, Ins)),
            ", dword ptr ",
            xa_gas_mem(al_nth(2, Ins), al_nth(3, Ins)),
            "\n"
        );
        136 -> xa_cat5(
            "  mov dword ptr ",
            xa_gas_mem(al_nth(1, Ins), al_nth(2, Ins)),
            ", ",
            xa_reg32_name(al_nth(3, Ins)),
            "\n"
        );
        137 -> xa_cat5("  ror ", xa_reg32_name(al_nth(1, Ins)), ", ", al_str(al_nth(2, Ins)), "\n");
        138 -> xa_cat3("  bswap ", xa_reg32_name(al_nth(1, Ins)), "\n");
        57 -> xa_cat3("  shl ", xa_reg_name(al_nth(1, Ins)), ", cl\n");
        58 -> xa_cat3("  shr ", xa_reg_name(al_nth(1, Ins)), ", cl\n");
        59 -> xa_cat3("  call ", xa_reg_name(al_nth(1, Ins)), "\n");
        60 -> xa_cat3("  jmp ", xa_reg_name(al_nth(1, Ins)), "\n");
        61 -> xa_cat3("  neg ", xa_reg_name(al_nth(1, Ins)), "\n");
        62 -> xa_cat3("  not ", xa_reg_name(al_nth(1, Ins)), "\n");
        63 -> xa_cat3("  mul ", xa_reg_name(al_nth(1, Ins)), "\n");
        64 -> xa_cat3("  imul ", xa_reg_name(al_nth(1, Ins)), "\n");
        65 -> xa_cat3("  div ", xa_reg_name(al_nth(1, Ins)), "\n");
        66 -> xa_cat3("  idiv ", xa_reg_name(al_nth(1, Ins)), "\n");
        67 -> xa_cat3("  sar ", xa_reg_name(al_nth(1, Ins)), ", cl\n");
        68 -> "  rdtsc\n";
        69 -> xa_cat5("  popcnt ", xa_reg_name(al_nth(1, Ins)), ", ", xa_reg_name(al_nth(2, Ins)), "\n");
        70 -> xa_cat5("  mov ", xa_reg_name(al_nth(1, Ins)), ", qword ptr gs:[", al_str(al_nth(2, Ins)), "]\n");
        71 -> xa_cat5("  mov qword ptr gs:[", al_str(al_nth(1, Ins)), "], ", xa_reg_name(al_nth(2, Ins)), "\n");
        72 -> xa_gas_mr("  lock xadd qword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_reg_name(al_nth(3, Ins)));
        73 -> xa_gas_mr("  lock xchg qword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_reg_name(al_nth(3, Ins)));
        74 -> xa_gas_mr("  lock cmpxchg qword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_reg_name(al_nth(3, Ins)));
        75 -> "  pause\n";
        76 -> xa_cat5(
            "  cmov",
            al_nth(1, Ins),
            " ",
            xa_reg_name(al_nth(2, Ins)),
            xa_cat3(", ", xa_reg_name(al_nth(3, Ins)), "\n")
        );
        77 -> xa_cat5(
            "  imul ",
            xa_reg_name(al_nth(1, Ins)),
            ", ",
            xa_reg_name(al_nth(2, Ins)),
            xa_cat3(", ", al_str(al_nth(3, Ins)), "\n")
        );
        78 -> xa_cat5("  bsf ", xa_reg_name(al_nth(1, Ins)), ", ", xa_reg_name(al_nth(2, Ins)), "\n");
        139 -> xa_cat5("  bsr ", xa_reg_name(al_nth(1, Ins)), ", ", xa_reg_name(al_nth(2, Ins)), "\n");
        79 -> xa_cat5("  movq ", xa_xmm_name(al_nth(1, Ins)), ", ", xa_reg_name(al_nth(2, Ins)), "\n");
        80 -> xa_cat5("  movq ", xa_reg_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        81 -> xa_gas_movdquxm(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        82 -> xa_gas_xx("  pcmpeqb ", al_nth(1, Ins), al_nth(2, Ins));
        83 -> xa_gas_xx("  por ", al_nth(1, Ins), al_nth(2, Ins));
        84 -> xa_cat5("  pmovmskb ", xa_reg32_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        85 -> xa_gas_xx("  punpcklqdq ", al_nth(1, Ins), al_nth(2, Ins));
        86 -> xa_gas_xx("  addsd ", al_nth(1, Ins), al_nth(2, Ins));
        87 -> xa_gas_xx("  subsd ", al_nth(1, Ins), al_nth(2, Ins));
        88 -> xa_gas_xx("  mulsd ", al_nth(1, Ins), al_nth(2, Ins));
        89 -> xa_gas_xx("  divsd ", al_nth(1, Ins), al_nth(2, Ins));
        90 -> xa_gas_xx("  sqrtsd ", al_nth(1, Ins), al_nth(2, Ins));
        91 -> xa_gas_xx("  ucomisd ", al_nth(1, Ins), al_nth(2, Ins));
        92 -> xa_cat5("  cvtsi2sd ", xa_xmm_name(al_nth(1, Ins)), ", ", xa_reg_name(al_nth(2, Ins)), "\n");
        93 -> xa_cat5("  cvttsd2si ", xa_reg_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        94 -> xa_gas_xx("  movsd ", al_nth(1, Ins), al_nth(2, Ins));
        95 -> xa_gas_movsdxm(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        96 -> xa_gas_mr("  movsd qword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_xmm_name(al_nth(3, Ins)));
        97 -> xa_gas_xm("  movupd ", "xmmword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        98 -> xa_gas_mr("  movupd xmmword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_xmm_name(al_nth(3, Ins)));
        99 -> xa_gas_xx("  addpd ", al_nth(1, Ins), al_nth(2, Ins));
        100 -> xa_gas_xx("  mulpd ", al_nth(1, Ins), al_nth(2, Ins));
        101 -> xa_gas_xx("  unpcklpd ", al_nth(1, Ins), al_nth(2, Ins));
        102 -> xa_gas_xx("  unpckhpd ", al_nth(1, Ins), al_nth(2, Ins));
        103 -> "  cpuid\n";
        104 -> "  xgetbv\n";
        105 -> "  vzeroupper\n";
        106 -> xa_gas_ym("  vmovupd ", "ymmword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        107 -> xa_gas_mr("  vmovupd ymmword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_ymm_name(al_nth(3, Ins)));
        108 -> xa_gas_yyy("  vaddpd ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        109 -> xa_gas_yyy("  vmulpd ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        110 -> xa_gas_yyy("  vfmadd231pd ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        111 -> xa_gas_ym("  vbroadcastsd ", "qword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        112 -> xa_cat5(
            "  vextractf128 ",
            xa_xmm_name(al_nth(1, Ins)),
            ", ",
            xa_ymm_name(al_nth(2, Ins)),
            xa_cat3(", ", al_str(al_nth(3, Ins)), "\n")
        );
        113 -> xa_gas_yyy("  vpxor ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        114 -> xa_gas_xm("  movss ", "dword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        115 -> xa_gas_mr("  movss dword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_xmm_name(al_nth(3, Ins)));
        116 -> xa_gas_xx("  cvtss2sd ", al_nth(1, Ins), al_nth(2, Ins));
        117 -> xa_gas_xx("  cvtsd2ss ", al_nth(1, Ins), al_nth(2, Ins));
        118 -> xa_gas_xx("  addss ", al_nth(1, Ins), al_nth(2, Ins));
        119 -> xa_gas_xx("  mulss ", al_nth(1, Ins), al_nth(2, Ins));
        120 -> xa_gas_rx_disp(
            "  movsxd ",
            xa_reg_name(al_nth(1, Ins)),
            ", dword ptr ",
            al_nth(2, Ins),
            al_nth(3, Ins),
            4,
            xa_idx_disp(Ins)
        );
        121 -> xa_gas_ym("  vmovups ", "ymmword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        134 -> xa_gas_ym("  vcvtps2pd ", "xmmword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        122 -> xa_gas_mr("  vmovups ymmword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_ymm_name(al_nth(3, Ins)));
        123 -> xa_gas_yyy("  vaddps ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        124 -> xa_gas_yyy("  vmulps ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        125 -> xa_gas_yyy("  vfmadd231ps ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        126 -> xa_gas_ym("  vbroadcastss ", "dword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        127 -> xa_gas_ym("  vmovdqu ", "ymmword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        128 -> xa_gas_mr("  vmovdqu ymmword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_ymm_name(al_nth(3, Ins)));
        129 -> xa_gas_yyy("  vpaddd ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        130 -> xa_gas_yyy("  vpmulld ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        131 -> xa_gas_yyy("  vpcmpeqb ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        132 -> xa_cat5("  vpmovmskb ", xa_reg32_name(al_nth(1, Ins)), ", ", xa_ymm_name(al_nth(2, Ins)), "\n");
        133 -> xa_cat5("  vpbroadcastb ", xa_ymm_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        140 -> xa_cat5("  set", al_nth(1, Ins), " ", xa_reg8_name(al_nth(2, Ins)), "\n");
        141 -> xa_cat5("  movzx ", xa_reg32_name(al_nth(1, Ins)), ", ", xa_reg8_name(al_nth(1, Ins)), "\n");
        142 -> xa_gas_mr("  mov qword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_str(al_nth(3, Ins)));
        143 -> xa_cat5(
            "  movsx ",
            xa_reg_name(al_nth(1, Ins)),
            ", word ptr ",
            xa_gas_mem(al_nth(2, Ins), al_nth(3, Ins)),
            "\n"
        );
        144 -> xa_gas_mr("  mov word ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_reg16_name(al_nth(3, Ins)));
        145 -> xa_gas_movsx_rr(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        148 -> xa_cat5(
            "  lea ",
            xa_reg_name(al_nth(1, Ins)),
            ", ",
            xa_gas_idxmem_disp(
                al_nth(2, Ins),
                al_nth(3, Ins),
                al_wrap((1 bsl (al_nth(4, Ins) band 63))),
                al_nth(5, Ins)
            ),
            "\n"
        );
        150 -> xa_cat5("  mov qword ptr gs:[", al_str(al_nth(1, Ins)), "], ", al_str(al_nth(2, Ins)), "\n");
        151 -> xa_gas_mr("  movdqu xmmword ptr ", al_nth(1, Ins), al_nth(2, Ins), xa_xmm_name(al_nth(3, Ins)));
        152 -> xa_gas_xx("  movdqa ", al_nth(1, Ins), al_nth(2, Ins));
        153 -> xa_gas_xx("  punpckhqdq ", al_nth(1, Ins), al_nth(2, Ins));
        154 -> xa_gas_xx("  paddd ", al_nth(1, Ins), al_nth(2, Ins));
        179 -> xa_gas_xx("  paddb ", al_nth(1, Ins), al_nth(2, Ins));
        155 -> xa_cat5(
            "  pshufd ",
            xa_xmm_name(al_nth(1, Ins)),
            ", ",
            xa_xmm_name(al_nth(2, Ins)),
            xa_cat3(", ", al_str(al_nth(3, Ins)), "\n")
        );
        156 -> xa_gas_xx("  pshufb ", al_nth(1, Ins), al_nth(2, Ins));
        157 -> xa_cat5(
            "  palignr ",
            xa_xmm_name(al_nth(1, Ins)),
            ", ",
            xa_xmm_name(al_nth(2, Ins)),
            xa_cat3(", ", al_str(al_nth(3, Ins)), "\n")
        );
        158 -> xa_cat5(
            "  sha256rnds2 ",
            xa_xmm_name(al_nth(1, Ins)),
            ", ",
            xa_xmm_name(al_nth(2, Ins)),
            ", xmm0\n"
        );
        159 -> xa_gas_xx("  sha256msg1 ", al_nth(1, Ins), al_nth(2, Ins));
        160 -> xa_gas_xx("  sha256msg2 ", al_nth(1, Ins), al_nth(2, Ins));
        161 -> xa_gas_xxx("  vfmadd231sd ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        162 -> xa_gas_xxx("  vfmadd231ss ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        163 -> xa_cat5("  xor ", xa_reg32_name(al_nth(1, Ins)), ", ", xa_reg32_name(al_nth(2, Ins)), "\n");
        164 -> xa_cat5("  vmovapd ", xa_ymm_name(al_nth(1, Ins)), ", ", xa_ymm_name(al_nth(2, Ins)), "\n");
        165 -> xa_cat5("  vbroadcastsd ", xa_ymm_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        166 -> xa_cat5("  vbroadcastss ", xa_ymm_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        167 -> xa_cat5("  vcvtps2pd ", xa_ymm_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        168 -> xa_gas_xx("  pxor ", al_nth(1, Ins), al_nth(2, Ins));
        169 -> xa_gas_xx("  addps ", al_nth(1, Ins), al_nth(2, Ins));
        170 -> xa_gas_xx("  mulps ", al_nth(1, Ins), al_nth(2, Ins));
        171 -> xa_gas_ym("  vpmovsxdq ", "xmmword ptr ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        172 -> xa_gas_yyy("  vpaddq ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        173 -> xa_cat5("  vpmovsxdq ", xa_ymm_name(al_nth(1, Ins)), ", ", xa_xmm_name(al_nth(2, Ins)), "\n");
        174 -> xa_gas_yyy("  vpor ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        175 -> xa_gas_yyy("  vfmadd213pd ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        176 -> xa_gas_yyy("  vfmadd213ps ", al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins));
        177 -> xa_cat3("  rdgsbase ", xa_reg_name(al_nth(1, Ins)), "\n");
        178 -> xa_cat3("  wrgsbase ", xa_reg_name(al_nth(1, Ins)), "\n");
        _ -> xa_gas_alu_line(
            ("  " ++ xa_gas_alu_op(Op)),
            xa_reg_name(al_nth(1, Ins)),
            xa_reg_name(al_nth(2, Ins))
        )
    end.

%% Render a register-to-register sign-extension (8/16/32 -> 64) in Intel-syntax GAS.
xa_gas_movsx_rr(Wty, Rd, Rs) ->
    Dn = xa_reg_name(Rd),
    case Wty of
        32 -> xa_cat5("  movsxd ", Dn, ", ", xa_reg32_name(Rs), "\n");
        16 -> xa_cat5("  movsx ", Dn, ", ", xa_reg16_name(Rs), "\n");
        _ -> xa_cat5("  movsx ", Dn, ", ", xa_reg8_name(Rs), "\n")
    end.

%% Render a 64-bit memory-to-register load instruction line in Intel-syntax GAS.
xa_gas_rm(Pfx, Dst, Base, Disp) ->
    M = xa_gas_mem(Base, Disp),
    xa_cat5(Pfx, xa_reg_name(Dst), ", qword ptr ", M, "\n").

%% Render a base+disp lea instruction line in Intel-syntax GAS.
xa_gas_learm(Dst, Base, Disp) ->
    M = xa_gas_mem(Base, Disp),
    xa_cat5("  lea ", xa_reg_name(Dst), ", ", M, "\n").

%% Render a register/immediate-to-memory store instruction line in Intel-syntax GAS.
xa_gas_mr(Pfx, Base, Disp, Rname) ->
    M = xa_gas_mem(Base, Disp),
    xa_cat5(Pfx, M, ", ", Rname, "\n").

%% Render an indexed SIB memory-to-register load with optional displacement in GAS.
xa_gas_rx_disp(Pfx, Rname, Mid, Base, Idx, Sc, Disp) ->
    M = xa_gas_idxmem_disp(Base, Idx, Sc, Disp),
    xa_cat5(Pfx, Rname, Mid, M, "\n").

%% Render an indexed SIB register-to-memory store with optional displacement in GAS.
xa_gas_xr_disp(Pfx, Base, Idx, Sc, Disp, Rname) ->
    M = xa_gas_idxmem_disp(Base, Idx, Sc, Disp),
    xa_cat5(Pfx, M, ", ", Rname, "\n").

%% Render a zero-extending byte memory load (movzx r64, byte ptr [base+disp]) in GAS.
xa_gas_movzxrm(Dst, Base, Disp) ->
    M = xa_gas_mem(Base, Disp),
    xa_cat5("  movzx ", xa_reg_name(Dst), ", byte ptr ", M, "\n").

%% Render an XMM memory-load instruction line with explicit pointer width in GAS.
xa_gas_xm(Pfx, Ptr, Xmm, Base, Disp) ->
    M = xa_gas_mem(Base, Disp),
    xa_cat5(Pfx, xa_xmm_name(Xmm), (", " ++ Ptr), M, "\n").

%% Render an unaligned 128-bit movdqu XMM load in Intel-syntax GAS.
xa_gas_movdquxm(Xmm, Base, Disp) ->
    xa_gas_xm("  movdqu ", "xmmword ptr ", Xmm, Base, Disp).

%% Render a scalar 64-bit movsd XMM load in Intel-syntax GAS.
xa_gas_movsdxm(Xmm, Base, Disp) ->
    xa_gas_xm("  movsd ", "qword ptr ", Xmm, Base, Disp).

%% Render a two-operand XMM-to-XMM SSE instruction line in Intel-syntax GAS.
xa_gas_xx(Pfx, Xdst, Xsrc) ->
    xa_cat5(Pfx, xa_xmm_name(Xdst), ", ", xa_xmm_name(Xsrc), "\n").

%% Render a YMM memory-load/broadcast AVX instruction line in Intel-syntax GAS.
xa_gas_ym(Pfx, Ptr, Ymm, Base, Disp) ->
    M = xa_gas_mem(Base, Disp),
    xa_cat5(Pfx, xa_ymm_name(Ymm), (", " ++ Ptr), M, "\n").

%% Render a three-operand YMM AVX/AVX2/FMA instruction line in Intel-syntax GAS.
xa_gas_yyy(Pfx, Ydst, Ysrc1, Ysrc2) ->
    xa_cat5(Pfx, xa_ymm_name(Ydst), ", ", xa_ymm_name(Ysrc1), xa_cat3(", ", xa_ymm_name(Ysrc2), "\n")).

%% Render a scalar three-operand VEX instruction with XMM operands in Intel syntax.
xa_gas_xxx(Pfx, Dst, Src1, Src2) ->
    xa_cat5(Pfx, xa_xmm_name(Dst), ", ", xa_xmm_name(Src1), xa_cat3(", ", xa_xmm_name(Src2), "\n")).

%% Format a generic two-operand Intel-syntax GAS ALU instruction line.
% -spec xa_gas_alu_line(string(), string(), string()) -> string().
xa_gas_alu_line(Pfx, Lhs, Rhs) ->
    Head = (Pfx ++ " "),
    Tail = (", " ++ Rhs),
    xa_cat4(Head, Lhs, Tail, "\n").

%% Tail-recursively render an entire normalized IR list into Intel-syntax GAS text.
% -spec xa_emit_gas_loop(list(), xa_ir_str_list()) -> string().
xa_emit_gas_loop(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> xa_join_rev(Acc);
        false -> xa_emit_gas_loop(al_cdr(Insts), al_cons(xa_gas_inst(al_car(Insts)), Acc))
    end.

%% Emit a complete Linux x86-64 .s assembly file (.text, .data, .bss) for optional GAS cross-checks.
% -spec xa_emit_gas(list(), list(), integer()) -> string().
xa_emit_gas(Codeinsts, Datainsts, Bsssize) ->
    Hdr = ".intel_syntax noprefix\n.text\n.global _start\n",
    Ctxt = xa_emit_gas_loop(xa_norm_insts(Codeinsts), nil),
    Dhdr = "\n.data\n.p2align 3\n",
    Dtxt = xa_emit_gas_loop(xa_norm_insts(Datainsts), nil),
    Btxt = xa_cat3("\n.bss\n.p2align 3\nxa_bss_base:\n  .zero ", al_str(Bsssize), "\n"),
    xa_cat5(Hdr, Ctxt, Dhdr, Dtxt, Btxt).

%% Compute the encoded byte length of ModR/M + optional SIB (rsp/r12) + disp0/8/32 tail.
% -spec xa_mem_tail_len(integer(), integer()) -> integer().
xa_mem_tail_len(Base, Disp) ->
    Bl = (Base band 7),
    Sib = case (Bl =:= 4) of
        true -> 1;
        false -> 0
    end,
    case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
        true -> al_wrap((1 + Sib));
        false -> case ((Disp >= -128) andalso (Disp =< 127)) of
            true -> al_wrap((2 + Sib));
            false -> al_wrap((5 + Sib))
        end
    end.

%% Extract the optional 5th-element displacement from an indexed SIB IR instruction (default 0).
% -spec xa_idx_disp(list()) -> integer().
xa_idx_disp(Ins) ->
    T4 = al_cdr(al_cdr(al_cdr(al_cdr(Ins)))),
    case (is_list(T4) andalso T4 =/= []) of
        true -> al_car(T4);
        false -> 0
    end.

%% Compute ModR/M + SIB + disp0/8/32 tail length for indexed SIB instructions (handling rbp/r13 disp0).
% -spec xa_idx_disp_tail_len(integer(), integer()) -> integer().
xa_idx_disp_tail_len(Base, Disp) ->
    Bl = (Base band 7),
    case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
        true -> 2;
        false -> case ((Disp >= -128) andalso (Disp =< 127)) of
            true -> 3;
            false -> 6
        end
    end.

%% Compute bytes (0..7) needed to align an offset or vaddr up to an 8-byte boundary.
% -spec xa_align8_pad(integer()) -> integer().
xa_align8_pad(N) ->
    (al_wrap((0 - N)) band 7).

%% Compute bytes (0..15) needed to align an offset or vaddr up to a 16-byte boundary.
% -spec xa_align16_pad(integer()) -> integer().
xa_align16_pad(N) ->
    (al_wrap((0 - N)) band 15).

%% Return exact encoded x86-64 machine-code byte length of any IR instruction (must match xa-enc-inst-raw).
xa_inst_size(Ins, Pos) ->
    case al_car(Ins) of
        0 -> 0;
        AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 14 -> al_wrap((2 + xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins))));
        AlCase_2 when AlCase_2 =:= 3; AlCase_2 =:= 39 -> al_wrap((2 + xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins))));
        135 -> al_wrap((case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
    true -> 2;
    false -> 1
end + xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins))));
        136 -> al_wrap((case ((al_nth(3, Ins) >= 8) orelse (al_nth(1, Ins) >= 8)) of
    true -> 2;
    false -> 1
end + xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins))));
        137 -> case (al_nth(1, Ins) >= 8) of
            true -> 4;
            false -> 3
        end;
        138 -> case (al_nth(1, Ins) >= 8) of
            true -> 3;
            false -> 2
        end;
        4 -> xa_movri_size(al_nth(1, Ins), al_nth(2, Ins));
        5 -> 6;
        AlCase_3 when AlCase_3 =:= 6; AlCase_3 =:= 8; AlCase_3 =:= 52; AlCase_3 =:= 53; AlCase_3 =:= 54; AlCase_3 =:= 68; AlCase_3 =:= 75 -> 2;
        AlCase_4 when AlCase_4 =:= 7; AlCase_4 =:= 9; AlCase_4 =:= 69; AlCase_4 =:= 79; AlCase_4 =:= 80; AlCase_4 =:= 92; AlCase_4 =:= 93 -> 5;
        AlCase_5 when AlCase_5 =:= 10; AlCase_5 =:= 11; AlCase_5 =:= 12; AlCase_5 =:= 31; AlCase_5 =:= 32; AlCase_5 =:= 33 -> xa_aluri_size(al_nth(2, Ins));
        13 -> xa_testri_size(al_nth(1, Ins), al_nth(2, Ins));
        AlCase_6 when AlCase_6 =:= 15; AlCase_6 =:= 16; AlCase_6 =:= 17 -> 7;
        AlCase_7 when AlCase_7 =:= 18; AlCase_7 =:= 19 -> al_wrap((1 + xa_reg_hi(al_nth(1, Ins))));
        20 -> xa_pushi_size(al_nth(1, Ins));
        21 -> 1;
        AlCase_8 when AlCase_8 =:= 34; AlCase_8 =:= 35; AlCase_8 =:= 36; AlCase_8 =:= 37; AlCase_8 =:= 76; AlCase_8 =:= 78; AlCase_8 =:= 139 -> 4;
        38 -> al_wrap((3 + xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins))));
        40 -> al_wrap((3 + xa_idx_disp_tail_len(al_nth(2, Ins), xa_idx_disp(Ins))));
        AlCase_9 when AlCase_9 =:= 41; AlCase_9 =:= 43; AlCase_9 =:= 45 -> al_wrap((2 + xa_idx_disp_tail_len(al_nth(1, Ins), xa_idx_disp(Ins))));
        AlCase_10 when AlCase_10 =:= 42; AlCase_10 =:= 44 -> al_wrap((2 + xa_idx_disp_tail_len(al_nth(2, Ins), xa_idx_disp(Ins))));
        AlCase_11 when AlCase_11 =:= 46; AlCase_11 =:= 47 -> 8;
        48 -> al_len(al_nth(1, Ins));
        49 -> al_nth(1, Ins);
        50 -> xa_align8_pad(Pos);
        51 -> xa_align16_pad(Pos);
        AlCase_12 when AlCase_12 =:= 59; AlCase_12 =:= 60 -> al_wrap((2 + xa_reg_hi(al_nth(1, Ins))));
        AlCase_13 when AlCase_13 =:= 70; AlCase_13 =:= 71 -> 9;
        AlCase_14 when AlCase_14 =:= 72; AlCase_14 =:= 74 -> al_wrap((4 + xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins))));
        73 -> al_wrap((3 + xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins))));
        77 -> xa_aluri_size(al_nth(3, Ins));
        81 -> Tl = xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins)),
        case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> al_wrap((4 + Tl));
            false -> al_wrap((3 + Tl))
        end;
        AlCase_15 when AlCase_15 =:= 82; AlCase_15 =:= 83; AlCase_15 =:= 85; AlCase_15 =:= 86; AlCase_15 =:= 87; AlCase_15 =:= 88; AlCase_15 =:= 89; AlCase_15 =:= 90; AlCase_15 =:= 91; AlCase_15 =:= 94; AlCase_15 =:= 99; AlCase_15 =:= 100; AlCase_15 =:= 101; AlCase_15 =:= 102; AlCase_15 =:= 116; AlCase_15 =:= 117; AlCase_15 =:= 118; AlCase_15 =:= 119 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 5;
            false -> 4
        end;
        84 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 5;
            false -> 4
        end;
        AlCase_16 when AlCase_16 =:= 95; AlCase_16 =:= 97; AlCase_16 =:= 114 -> Tl_1 = xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins)),
        case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> al_wrap((4 + Tl_1));
            false -> al_wrap((3 + Tl_1))
        end;
        AlCase_17 when AlCase_17 =:= 96; AlCase_17 =:= 98; AlCase_17 =:= 115 -> Tl_2 = xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins)),
        case ((al_nth(1, Ins) >= 8) orelse (al_nth(3, Ins) >= 8)) of
            true -> al_wrap((4 + Tl_2));
            false -> al_wrap((3 + Tl_2))
        end;
        103 -> 2;
        AlCase_18 when AlCase_18 =:= 104; AlCase_18 =:= 105 -> 3;
        AlCase_19 when AlCase_19 =:= 106; AlCase_19 =:= 111; AlCase_19 =:= 121; AlCase_19 =:= 126; AlCase_19 =:= 127; AlCase_19 =:= 134 -> al_wrap((4 + xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins))));
        AlCase_20 when AlCase_20 =:= 107; AlCase_20 =:= 122; AlCase_20 =:= 128 -> al_wrap((4 + xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins))));
        AlCase_21 when AlCase_21 =:= 108; AlCase_21 =:= 109; AlCase_21 =:= 110; AlCase_21 =:= 113; AlCase_21 =:= 123; AlCase_21 =:= 124; AlCase_21 =:= 125; AlCase_21 =:= 129; AlCase_21 =:= 130; AlCase_21 =:= 131; AlCase_21 =:= 132; AlCase_21 =:= 133; AlCase_21 =:= 161; AlCase_21 =:= 162 -> 5;
        112 -> 6;
        120 -> al_wrap((2 + xa_idx_disp_tail_len(al_nth(2, Ins), xa_idx_disp(Ins))));
        140 -> case (al_nth(2, Ins) >= 4) of
            true -> 4;
            false -> 3
        end;
        141 -> case (al_nth(1, Ins) >= 4) of
            true -> 4;
            false -> 3
        end;
        142 -> al_wrap((6 + xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins))));
        143 -> al_wrap((3 + xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins))));
        144 -> al_wrap((case ((al_nth(1, Ins) >= 8) orelse (al_nth(3, Ins) >= 8)) of
    true -> 3;
    false -> 2
end + xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins))));
        145 -> case (al_nth(1, Ins) =:= 32) of
            true -> 3;
            false -> 4
        end;
        148 -> al_wrap((2 + xa_idx_disp_tail_len(al_nth(2, Ins), al_nth(5, Ins))));
        150 -> 13;
        151 -> Tl_3 = xa_mem_tail_len(al_nth(1, Ins), al_nth(2, Ins)),
        case ((al_nth(1, Ins) >= 8) orelse (al_nth(3, Ins) >= 8)) of
            true -> al_wrap((4 + Tl_3));
            false -> al_wrap((3 + Tl_3))
        end;
        AlCase_22 when AlCase_22 =:= 152; AlCase_22 =:= 153; AlCase_22 =:= 154; AlCase_22 =:= 158; AlCase_22 =:= 159; AlCase_22 =:= 160; AlCase_22 =:= 179 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 5;
            false -> 4
        end;
        AlCase_23 when AlCase_23 =:= 164; AlCase_23 =:= 165; AlCase_23 =:= 166; AlCase_23 =:= 167; AlCase_23 =:= 172; AlCase_23 =:= 173; AlCase_23 =:= 174; AlCase_23 =:= 175; AlCase_23 =:= 176; AlCase_23 =:= 177; AlCase_23 =:= 178 -> 5;
        168 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 5;
            false -> 4
        end;
        AlCase_24 when AlCase_24 =:= 169; AlCase_24 =:= 170 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 4;
            false -> 3
        end;
        171 -> al_wrap((4 + xa_mem_tail_len(al_nth(2, Ins), al_nth(3, Ins))));
        AlCase_25 when AlCase_25 =:= 155; AlCase_25 =:= 156 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 6;
            false -> 5
        end;
        157 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 7;
            false -> 6
        end;
        163 -> case ((al_nth(1, Ins) >= 8) orelse (al_nth(2, Ins) >= 8)) of
            true -> 3;
            false -> 2
        end;
        _ -> 3
    end.

%% Return encoded byte size of push imm (2 bytes for i8, 5 bytes for i32).
xa_pushi_size(Imm) ->
    case al_truthy(xa_i8_fits(Imm)) of
        true -> 2;
        false -> 5
    end.

%% Return exact byte size of mov-ri: 5/6 (u32 zero-ext), 7 (sign-ext i32), or 10 (full movabs i64).
xa_movri_size(Dst, Imm) ->
    case al_truthy(xa_u32_fits(Imm)) of
        true -> al_wrap((5 + xa_reg_hi(Dst)));
        false -> case al_truthy(xa_i32_fits(Imm)) of
            true -> 7;
            false -> 10
        end
    end.

%% Return exact byte size of test-ri: compact 8-bit test for 0..127, else 7-byte REX.W test imm32.
xa_testri_size(Dst, Imm) ->
    case ((Imm >= 0) andalso (Imm =< 127)) of
        true -> xa_testri8_size(Dst);
        false -> 7
    end.

%% Return exact byte size of compact 8-bit test r8, imm8 (2 for al, 3 for cl/dl/bl, 4 with REX).
xa_testri8_size(Dst) ->
    case (Dst =:= 0) of
        true -> 2;
        false -> case (Dst =< 3) of
            true -> 3;
            false -> 4
        end
    end.

%% Return exact byte size of REX.W ALU r64, imm (4 bytes for sign-extended i8, else 7 for i32).
xa_aluri_size(Imm) ->
    case al_truthy(xa_i8_fits(Imm)) of
        true -> 4;
        false -> 7
    end.

%% Map register-register ALU/compare/test IR opcodes to their primary x86-64 opcode byte.
xa_alu_rr_opcode(Op) ->
    case Op of
        23 -> 1;
        25 -> 9;
        29 -> 17;
        30 -> 25;
        26 -> 33;
        24 -> 41;
        27 -> 49;
        22 -> 57;
        28 -> 133;
        _ -> 137
    end.

%% Map register-immediate ALU IR opcodes to their ModR/M /reg opcode extension (0..7).
xa_alu_ri_ext(Op) ->
    case Op of
        11 -> 0;
        32 -> 1;
        31 -> 4;
        12 -> 5;
        33 -> 6;
        _ -> 7
    end.

%% Map unary/wide-mul/div IR opcodes (61..66) to their 0xF7 ModR/M /reg extension (2..7).
xa_unary_ext(Op) ->
    case Op of
        62 -> 2;
        61 -> 3;
        63 -> 4;
        64 -> 5;
        65 -> 6;
        _ -> 7
    end.

%% Map shift IR opcodes (shl/shr/sar) to their 0xC1/0xD3 ModR/M /reg extension (4/5/7).
xa_shift_ext(Op) ->
    case Op of
        34 -> 4;
        35 -> 5;
        _ -> 7
    end.

%% Linearly looks up a key in a small `(key . val)` alist (returning `nil` if absent) so small functions avoid hash-map allocation.
xa_alist_get_val(K, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            E = al_car(Xs),
            case (al_car(E) =:= K) of
                true -> al_cdr(E);
                false -> xa_alist_get_val(K, al_cdr(Xs))
            end
    end.

%% Looks up a label in a polymorphic table (`nil`, small alist, or hash map), returning its bound value or `nil`.
xa_lbl_get_val(Lbl, Tbl) ->
    case (Tbl =:= nil orelse Tbl =:= []) of
        true -> nil;
        false -> case (is_list(Tbl) andalso Tbl =/= []) of
            true -> xa_alist_get_val(Lbl, Tbl);
            false -> maps:get(Lbl, Tbl, nil)
        end
    end.

%% Resolve a label's virtual address from the symbol table or abort on an undefined label.
xa_lookup_label(Lbl, Tbl) ->
    Dst = xa_lbl_get_val(Lbl, Tbl),
    case (Dst =:= nil orelse Dst =:= []) of
        true -> error(("Unknown x86 label: " ++ xa_gas_lbl(Lbl)));
        false -> Dst
    end.

%% Represent cnt zero-padding bytes compactly as a negative integer run-length chunk.
xa_push_zeros_raw(Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> Acc;
        false -> al_cons(al_wrap((0 - Cnt)), Acc)
    end.

%% Push a non-empty raw byte string directly onto the packed machine-code chunk list.
xa_push_ascii_raw(S, Acc) ->
    case (al_len(S) =:= 0) of
        true -> Acc;
        false -> al_cons(S, Acc)
    end.

%% Pack a REX.W register-register encoding directly, without dispatching each REX and ModR/M field separately.
% -spec xa_enc_rr_word(integer(), integer(), integer()) -> integer().
xa_enc_rr_word(Opc, Dst, Src) ->
    (216172782126366792 bor (case (Src >= 8) of
    true -> 4;
    false -> 0
end bor (case (Dst >= 8) of
    true -> 1;
    false -> 0
end bor (al_wrap((Opc bsl 8)) bor (al_wrap(((Src band 7) bsl 19)) bor al_wrap(((Dst band 7) bsl 16))))))).

%% Encode 64-bit register-to-register mov (REX.W 0x89 ModRM) into a packed 3-byte chunk.
xa_enc_movrr_raw(Dst, Src, Acc) ->
    al_cons(xa_enc_rr_word(137, Dst, Src), Acc).

%% Direct x86-64/SSE/AVX2/SHA-NI binary encoder emitting packed byte chunks.
xa_enc_inst_raw(Ins, Vaddr, Lbls, Acc) ->
    Op = al_car(Ins),
    case Op of
        0 -> Acc;
        1 -> xa_enc_movrr_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        2 -> xa_enc_memop_raw(1, 139, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        135 -> xa_enc_memop32_raw(139, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        136 -> xa_enc_memop32_raw(137, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        137 -> xa_enc_ror32_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        138 -> xa_enc_bswap32_raw(al_nth(1, Ins), Acc);
        3 -> xa_enc_memop_raw(1, 137, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        4 -> xa_enc_movri_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        5 -> xa_enc_jcc_raw(al_nth(1, Ins), al_nth(2, Ins), Vaddr, Lbls, Acc);
        6 -> xa_enc_jccs_raw(al_nth(1, Ins), al_nth(2, Ins), Vaddr, Lbls, Acc);
        7 -> xa_enc_rel5_raw(233, al_nth(1, Ins), Vaddr, Lbls, Acc);
        8 -> xa_enc_jmps_raw_to(al_nth(1, Ins), Vaddr, Lbls, Acc);
        9 -> xa_enc_rel5_raw(232, al_nth(1, Ins), Vaddr, Lbls, Acc);
        AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33 -> xa_enc_aluri_raw(Op, al_nth(1, Ins), al_nth(2, Ins), Acc);
        13 -> xa_enc_testri_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        14 -> xa_enc_memop_raw(1, 141, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        15 -> xa_enc_ripop_raw(141, al_nth(1, Ins), al_nth(2, Ins), Vaddr, Lbls, Acc);
        16 -> xa_enc_ripop_raw(139, al_nth(1, Ins), al_nth(2, Ins), Vaddr, Lbls, Acc);
        17 -> xa_enc_ripop_raw(137, al_nth(2, Ins), al_nth(1, Ins), Vaddr, Lbls, Acc);
        18 -> xa_enc_pushpop_raw(80, al_nth(1, Ins), Acc);
        19 -> xa_enc_pushpop_raw(88, al_nth(1, Ins), Acc);
        20 -> xa_enc_pushi_raw(al_nth(1, Ins), Acc);
        21 -> al_cons(xa_pk1(195), Acc);
        AlCase_2 when AlCase_2 =:= 22; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 28; AlCase_2 =:= 29; AlCase_2 =:= 30 -> xa_enc_alurr_raw(Ins, Op, Acc);
        AlCase_3 when AlCase_3 =:= 34; AlCase_3 =:= 35; AlCase_3 =:= 36 -> xa_enc_shiftr_raw(Op, al_nth(1, Ins), al_nth(2, Ins), Acc);
        37 -> xa_enc_imulrr_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        38 -> xa_enc_movzx_mem_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        39 -> xa_enc_memop_raw(0, 136, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        40 -> xa_enc_movzx_idx_disp_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), xa_idx_disp(Ins), Acc);
        41 -> xa_enc_idxop_disp_raw(
            0,
            136,
            al_nth(3, Ins),
            al_nth(1, Ins),
            al_nth(2, Ins),
            0,
            xa_idx_disp(Ins),
            Acc
        );
        42 -> xa_enc_idxop_disp_raw(
            0,
            139,
            al_nth(1, Ins),
            al_nth(2, Ins),
            al_nth(3, Ins),
            2,
            xa_idx_disp(Ins),
            Acc
        );
        43 -> xa_enc_idxop_disp_raw(
            0,
            137,
            al_nth(3, Ins),
            al_nth(1, Ins),
            al_nth(2, Ins),
            2,
            xa_idx_disp(Ins),
            Acc
        );
        44 -> xa_enc_idxop_disp_raw(
            1,
            139,
            al_nth(1, Ins),
            al_nth(2, Ins),
            al_nth(3, Ins),
            3,
            xa_idx_disp(Ins),
            Acc
        );
        45 -> xa_enc_idxop_disp_raw(
            1,
            137,
            al_nth(3, Ins),
            al_nth(1, Ins),
            al_nth(2, Ins),
            3,
            xa_idx_disp(Ins),
            Acc
        );
        46 -> xa_push_u64_raw(al_nth(1, Ins), Acc);
        47 -> xa_push_u64_raw(xa_lookup_label(al_nth(1, Ins), Lbls), Acc);
        48 -> xa_push_ascii_raw(al_nth(1, Ins), Acc);
        49 -> xa_push_zeros_raw(al_nth(1, Ins), Acc);
        50 -> xa_push_zeros_raw(xa_align8_pad(Vaddr), Acc);
        51 -> xa_push_nops_raw(xa_align16_pad(Vaddr), Acc);
        52 -> al_cons(xa_pk2(72, 153), Acc);
        53 -> al_cons(xa_pk2(15, 5), Acc);
        54 -> al_cons(xa_pk2(243, 164), Acc);
        55 -> al_cons(xa_pk3(243, 72, 165), Acc);
        56 -> xa_enc_movrr32_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        57 -> xa_enc_shiftcl_raw(4, al_nth(1, Ins), Acc);
        58 -> xa_enc_shiftcl_raw(5, al_nth(1, Ins), Acc);
        59 -> xa_enc_regff_raw(2, al_nth(1, Ins), Acc);
        60 -> xa_enc_regff_raw(4, al_nth(1, Ins), Acc);
        67 -> xa_enc_shiftcl_raw(7, al_nth(1, Ins), Acc);
        68 -> al_cons(xa_pk2(15, 49), Acc);
        69 -> xa_enc_popcnt_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        70 -> xa_enc_gsop_raw(139, al_nth(1, Ins), al_nth(2, Ins), Acc);
        71 -> xa_enc_gsop_raw(137, al_nth(2, Ins), al_nth(1, Ins), Acc);
        72 -> xa_enc_lock0f_raw(193, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        73 -> xa_enc_lockxchg_raw(al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        74 -> xa_enc_lock0f_raw(177, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        75 -> al_cons(xa_pk2(243, 144), Acc);
        76 -> xa_enc_cmovcc_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        77 -> xa_enc_imulrri_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        78 -> xa_enc_bsf_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        139 -> xa_enc_bsr_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        79 -> xa_enc_pfx_rexw_xr_raw(102, 110, al_nth(1, Ins), al_nth(2, Ins), Acc);
        80 -> xa_enc_pfx_rexw_xr_raw(102, 126, al_nth(2, Ins), al_nth(1, Ins), Acc);
        81 -> xa_enc_movdquxm_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        82 -> xa_enc_xx_raw(102, 116, al_nth(1, Ins), al_nth(2, Ins), Acc);
        83 -> xa_enc_xx_raw(102, 235, al_nth(1, Ins), al_nth(2, Ins), Acc);
        84 -> xa_enc_pmovmskb_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        85 -> xa_enc_xx_raw(102, 108, al_nth(1, Ins), al_nth(2, Ins), Acc);
        86 -> xa_enc_xx_raw(242, 88, al_nth(1, Ins), al_nth(2, Ins), Acc);
        87 -> xa_enc_xx_raw(242, 92, al_nth(1, Ins), al_nth(2, Ins), Acc);
        88 -> xa_enc_xx_raw(242, 89, al_nth(1, Ins), al_nth(2, Ins), Acc);
        89 -> xa_enc_xx_raw(242, 94, al_nth(1, Ins), al_nth(2, Ins), Acc);
        90 -> xa_enc_xx_raw(242, 81, al_nth(1, Ins), al_nth(2, Ins), Acc);
        91 -> xa_enc_xx_raw(102, 46, al_nth(1, Ins), al_nth(2, Ins), Acc);
        92 -> xa_enc_pfx_rexw_xr_raw(242, 42, al_nth(1, Ins), al_nth(2, Ins), Acc);
        93 -> xa_enc_cvttsd2si_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        94 -> xa_enc_xx_raw(242, 16, al_nth(1, Ins), al_nth(2, Ins), Acc);
        95 -> xa_enc_pfx_xmem_raw(242, 16, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        96 -> xa_enc_pfx_xmem_raw(242, 17, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        97 -> xa_enc_pfx_xmem_raw(102, 16, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        98 -> xa_enc_pfx_xmem_raw(102, 17, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        99 -> xa_enc_xx_raw(102, 88, al_nth(1, Ins), al_nth(2, Ins), Acc);
        100 -> xa_enc_xx_raw(102, 89, al_nth(1, Ins), al_nth(2, Ins), Acc);
        101 -> xa_enc_xx_raw(102, 20, al_nth(1, Ins), al_nth(2, Ins), Acc);
        102 -> xa_enc_xx_raw(102, 21, al_nth(1, Ins), al_nth(2, Ins), Acc);
        103 -> al_cons(xa_pk2(15, 162), Acc);
        104 -> al_cons(xa_pk3(15, 1, 208), Acc);
        105 -> al_cons(xa_pk3(197, 248, 119), Acc);
        106 -> xa_enc_vex_ymem_raw(1, 16, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        107 -> xa_enc_vex_ymem_raw(1, 17, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        108 -> xa_enc_vex_yyy_raw(1, 0, 88, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        109 -> xa_enc_vex_yyy_raw(1, 0, 89, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        110 -> xa_enc_vex_yyy_raw(2, 1, 184, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        111 -> xa_enc_vex_ymem_raw(2, 25, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        112 -> xa_enc_vextractf128_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        113 -> xa_enc_vex_yyy_raw(1, 0, 239, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        114 -> xa_enc_pfx_xmem_raw(243, 16, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        115 -> xa_enc_pfx_xmem_raw(243, 17, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        116 -> xa_enc_xx_raw(243, 90, al_nth(1, Ins), al_nth(2, Ins), Acc);
        117 -> xa_enc_xx_raw(242, 90, al_nth(1, Ins), al_nth(2, Ins), Acc);
        118 -> xa_enc_xx_raw(243, 88, al_nth(1, Ins), al_nth(2, Ins), Acc);
        119 -> xa_enc_xx_raw(243, 89, al_nth(1, Ins), al_nth(2, Ins), Acc);
        120 -> xa_enc_idxop_disp_raw(
            1,
            99,
            al_nth(1, Ins),
            al_nth(2, Ins),
            al_nth(3, Ins),
            2,
            xa_idx_disp(Ins),
            Acc
        );
        121 -> xa_enc_vex_ymem_pp_raw(1, 0, 16, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        134 -> xa_enc_vex_ymem_pp_raw(1, 0, 90, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        122 -> xa_enc_vex_ymem_pp_raw(1, 0, 17, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        123 -> xa_enc_vex_yyy_pp_raw(1, 0, 0, 88, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        124 -> xa_enc_vex_yyy_pp_raw(1, 0, 0, 89, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        125 -> xa_enc_vex_yyy_pp_raw(2, 1, 0, 184, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        126 -> xa_enc_vex_ymem_pp_raw(2, 1, 24, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        127 -> xa_enc_vex_ymem_pp_raw(1, 2, 111, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        128 -> xa_enc_vex_ymem_pp_raw(1, 2, 127, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        129 -> xa_enc_vex_yyy_pp_raw(1, 1, 0, 254, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        130 -> xa_enc_vex_yyy_pp_raw(2, 1, 0, 64, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        131 -> xa_enc_vex_yyy_pp_raw(1, 1, 0, 116, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        132 -> xa_enc_vex_yy_pp_raw(1, 1, 215, al_nth(1, Ins), al_nth(2, Ins), Acc);
        133 -> xa_enc_vex_yy_pp_raw(2, 1, 120, al_nth(1, Ins), al_nth(2, Ins), Acc);
        140 -> xa_enc_setcc_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        141 -> xa_enc_movzx_rb_raw(al_nth(1, Ins), Acc);
        142 -> xa_enc_mov_mi64_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        143 -> xa_enc_movsx_rm16_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        144 -> xa_enc_mov_mr16_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        145 -> xa_enc_movsx_rr_raw(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        148 -> xa_enc_idxop_disp_raw(
            1,
            141,
            al_nth(1, Ins),
            al_nth(2, Ins),
            al_nth(3, Ins),
            al_nth(4, Ins),
            al_nth(5, Ins),
            Acc
        );
        150 -> xa_enc_mov_gsi64_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        151 -> xa_enc_pfx_xmem_raw(243, 127, al_nth(3, Ins), al_nth(1, Ins), al_nth(2, Ins), Acc);
        152 -> xa_enc_xx_raw(102, 111, al_nth(1, Ins), al_nth(2, Ins), Acc);
        153 -> xa_enc_xx_raw(102, 109, al_nth(1, Ins), al_nth(2, Ins), Acc);
        154 -> xa_enc_xx_raw(102, 254, al_nth(1, Ins), al_nth(2, Ins), Acc);
        179 -> xa_enc_xx_raw(102, 252, al_nth(1, Ins), al_nth(2, Ins), Acc);
        155 -> xa_enc_xxi_raw(102, 112, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        156 -> xa_enc_pfx_0f38_xx_raw(102, 0, al_nth(1, Ins), al_nth(2, Ins), Acc);
        157 -> xa_enc_pfx_0f3a_xxi_raw(102, 15, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        158 -> xa_enc_0f38_xx_raw(203, al_nth(1, Ins), al_nth(2, Ins), Acc);
        159 -> xa_enc_0f38_xx_raw(204, al_nth(1, Ins), al_nth(2, Ins), Acc);
        160 -> xa_enc_0f38_xx_raw(205, al_nth(1, Ins), al_nth(2, Ins), Acc);
        161 -> xa_enc_vex_rrr_pp_raw(2, 1, 1, 0, 185, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        162 -> xa_enc_vex_rrr_pp_raw(2, 1, 0, 0, 185, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        163 -> xa_enc_xorrr32_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
        164 -> xa_enc_vex_yy_pp_raw(1, 1, 40, al_nth(1, Ins), al_nth(2, Ins), Acc);
        165 -> xa_enc_vex_yy_pp_raw(2, 1, 25, al_nth(1, Ins), al_nth(2, Ins), Acc);
        166 -> xa_enc_vex_yy_pp_raw(2, 1, 24, al_nth(1, Ins), al_nth(2, Ins), Acc);
        167 -> xa_enc_vex_yy_pp_raw(1, 0, 90, al_nth(1, Ins), al_nth(2, Ins), Acc);
        168 -> xa_enc_xx_raw(102, 239, al_nth(1, Ins), al_nth(2, Ins), Acc);
        169 -> xa_enc_0f_xx_raw(88, al_nth(1, Ins), al_nth(2, Ins), Acc);
        170 -> xa_enc_0f_xx_raw(89, al_nth(1, Ins), al_nth(2, Ins), Acc);
        171 -> xa_enc_vex_ymem_pp_raw(2, 1, 37, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        172 -> xa_enc_vex_yyy_pp_raw(1, 1, 0, 212, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        173 -> xa_enc_vex_yy_pp_raw(2, 1, 37, al_nth(1, Ins), al_nth(2, Ins), Acc);
        174 -> xa_enc_vex_yyy_pp_raw(1, 1, 0, 235, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        175 -> xa_enc_vex_yyy_raw(2, 1, 168, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        176 -> xa_enc_vex_yyy_pp_raw(2, 1, 0, 168, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Acc);
        177 -> xa_enc_gsbase_raw(1, al_nth(1, Ins), Acc);
        178 -> xa_enc_gsbase_raw(3, al_nth(1, Ins), Acc);
        _ -> xa_enc_unary_raw(Op, al_nth(1, Ins), Acc)
    end.

%% Encode rdgsbase (ext=1: F3 REX.W 0F AE /1) or wrgsbase (ext=3: F3 REX.W 0F AE /3) for 64-bit GPR r.
xa_enc_gsbase_raw(Ext, R, Acc) ->
    al_cons(xa_pk5(243, xa_rex_b(xa_reg_hi(R)), 15, 174, xa_modrm(3, Ext, xa_reg_lo(R))), Acc).

%% Encode a 2-byte short unconditional jump (0xEB rel8), failing closed if target exceeds i8.
xa_enc_jmps_raw_to(Lbl, Vaddr, Lbls, Acc) ->
    Dst = xa_lookup_label(Lbl, Lbls),
    Nxt = al_wrap((Vaddr + 2)),
    Rel = al_wrap((Dst - Nxt)),
    case al_null(xa_i8_fits(Rel)) of
        true -> error(("Short jmp out of range: " ++ xa_gas_lbl(Lbl)));
        false -> al_cons(xa_pk2(235, Rel), Acc)
    end.

%% Encode a 2-byte short conditional jump (0x70+cc rel8), failing closed if target exceeds i8.
xa_enc_jccs_raw(Cc, Lbl, Vaddr, Lbls, Acc) ->
    Ccnum = xa_cc_code(Cc),
    Dst = xa_lookup_label(Lbl, Lbls),
    Nxt = al_wrap((Vaddr + 2)),
    Rel = al_wrap((Dst - Nxt)),
    case al_null(xa_i8_fits(Rel)) of
        true -> error(("Short jcc out of range: " ++ xa_gas_lbl(Lbl)));
        false ->
            Opc = al_wrap((112 + Ccnum)),
            al_cons(xa_pk2(Opc, Rel), Acc)
    end.

%% Encodes a 5-byte PC-relative `jmp`/`call` (`opc` + checked `rel32` from `vaddr+5`) using a pre-resolved target address.
xa_enc_rel5_dst(Opc, Lbl, Dst, Vaddr, Acc) ->
    Nxt = al_wrap((Vaddr + 5)),
    Rel = xa_chk_i32_lbl(al_wrap((Dst - Nxt)), Lbl),
    al_cons((360287970189639680 bor (Opc bor al_wrap(((Rel band 4294967295) bsl 8)))), Acc).

%% Encode a 5-byte rel32 direct jmp (0xE9) or call (0xE8) relative to the next instruction vaddr.
xa_enc_rel5_raw(Opc, Lbl, Vaddr, Lbls, Acc) ->
    xa_enc_rel5_dst(Opc, Lbl, xa_lookup_label(Lbl, Lbls), Vaddr, Acc).

%% Encodes a 6-byte near `jcc` (`0F 80+cc` + checked `rel32` from `vaddr+6`) using a pre-resolved target address.
xa_enc_jcc_dst(Cc, Lbl, Dst, Vaddr, Acc) ->
    Ccnum = xa_cc_code(Cc),
    Nxt = al_wrap((Vaddr + 6)),
    Rel = xa_chk_i32_lbl(al_wrap((Dst - Nxt)), Lbl),
    al_cons((432345564227567631 bor (al_wrap((al_wrap((128 + Ccnum)) bsl 8)) bor al_wrap(((Rel band 4294967295) bsl 16)))), Acc).

%% Encode a 6-byte near conditional jump (0x0F 0x80+cc rel32) relative to the next instruction vaddr.
xa_enc_jcc_raw(Cc, Lbl, Vaddr, Lbls, Acc) ->
    xa_enc_jcc_dst(Cc, Lbl, xa_lookup_label(Lbl, Lbls), Vaddr, Acc).

%% Encode a 32-bit zero-extending mov r32, r32 (REX 0x89 ModRM).
xa_enc_movrr32_raw(Dst, Src, Acc) ->
    Rex = xa_rex(0, xa_reg_hi(Src), 0, xa_reg_hi(Dst)),
    Mrm = xa_modrm(3, xa_reg_lo(Src), xa_reg_lo(Dst)),
    al_cons(xa_pk3(Rex, 137, Mrm), Acc).

%% Emit a 32-bit XOR with only the REX bits needed to address extended registers.
xa_enc_xorrr32_raw(Dst, Src, Acc) ->
    R = xa_reg_hi(Src),
    B = xa_reg_hi(Dst),
    Mrm = xa_modrm(3, xa_reg_lo(Src), xa_reg_lo(Dst)),
    case ((R bor B) =:= 0) of
        true -> al_cons(xa_pk2(49, Mrm), Acc);
        false -> al_cons(xa_pk3(xa_rex(0, R, 0, B), 49, Mrm), Acc)
    end.

%% Assert that a register number lies in 0..15 before emitting REX/ModRM bits.
xa_chk_reg16(R, What) ->
    case ((R >= 0) andalso (R =< 15)) of
        true -> R;
        false -> error((What ++ ": register out of range 0..15: " ++ al_str(R)))
    end.

%% 32-bit forms: the REX prefix (0x40|R<<2|B) is emitted only when an extension bit is needed
%% Encode 32-bit immediate rotate-right (optional REX.B 0xC1 /1 imm8) with range checks.
xa_enc_ror32_raw(Dst, Cnt, Acc) ->
    D = xa_chk_reg16(Dst, "ror-ri32"),
    Mrm = xa_modrm(3, 1, xa_reg_lo(D)),
    C = xa_chk_shift(Cnt),
    case (xa_reg_hi(D) =:= 1) of
        true -> al_cons(xa_pk4(65, 193, Mrm, C), Acc);
        false -> al_cons(xa_pk3(193, Mrm, C), Acc)
    end.

%% Encode 32-bit byte-swap (optional REX.B 0x0F 0xC8+rd) for big-endian/hash conversions.
xa_enc_bswap32_raw(Dst, Acc) ->
    D = xa_chk_reg16(Dst, "bswap32"),
    case (xa_reg_hi(D) =:= 1) of
        true -> al_cons(xa_pk3(65, 15, al_wrap((200 + xa_reg_lo(D)))), Acc);
        false -> al_cons(xa_pk2(15, al_wrap((200 + xa_reg_lo(D)))), Acc)
    end.

%% mov r32,[m] (opc 139) / mov [m],r32 (opc 137): REX only for r8-r15
xa_enc_memop32_raw(Opc, R, Base, Disp, Acc) ->
    Rr = xa_chk_reg16(R, "mov r32,[m]"),
    Bb = xa_chk_reg16(Base, "mov r32,[m]"),
    case ((xa_reg_hi(Rr) =:= 0) andalso (xa_reg_hi(Bb) =:= 0)) of
        true -> xa_enc_memop32_nr(Opc, Rr, Bb, Disp, Acc);
        false -> xa_enc_memop_raw(0, Opc, Rr, Bb, Disp, Acc)
    end.

%% Encode 32-bit memory load/store without a REX prefix when both registers are in rax..rdi.
xa_enc_memop32_nr(Opc, R, Base, Disp, Acc) ->
    Rl = xa_reg_lo(R),
    Bl = xa_reg_lo(Base),
    Hassib = (Bl =:= 4),
    case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
        true -> case al_truthy(Hassib) of
            true -> al_cons(xa_pk3(Opc, xa_modrm(0, Rl, Bl), 36), Acc);
            false -> al_cons(xa_pk2(Opc, xa_modrm(0, Rl, Bl)), Acc)
        end;
        false -> case al_truthy(xa_i8_fits(Disp)) of
            true -> case al_truthy(Hassib) of
                true -> al_cons(xa_pk4(Opc, xa_modrm(1, Rl, Bl), 36, Disp), Acc);
                false -> al_cons(xa_pk3(Opc, xa_modrm(1, Rl, Bl), Disp), Acc)
            end;
            false -> D32 = xa_chk_i32(Disp, "mem32"),
            case al_truthy(Hassib) of
                true -> [xa_pk1_u32(36, D32) | al_cons(xa_pk2(Opc, xa_modrm(2, Rl, Bl)), Acc)];
                false -> al_cons(xa_pk2_u32(Opc, xa_modrm(2, Rl, Bl), D32), Acc)
            end
        end
    end.

%% Validate that a 32-bit rotate immediate lies in 0..31 before encoding.
xa_chk_shift(N) ->
    case ((N >= 0) andalso (N =< 31)) of
        true -> N;
        false -> error(("ror-ri32: rotate count out of range 0..31: " ++ al_str(N)))
    end.

%% Encode 64-bit variable shift by cl (REX.W 0xD3 /ext).
xa_enc_shiftcl_raw(Ext, Dst, Acc) ->
    Rex = xa_rex(1, 0, 0, xa_reg_hi(Dst)),
    Mrm = xa_modrm(3, Ext, xa_reg_lo(Dst)),
    al_cons(xa_pk3(Rex, 211, Mrm), Acc).

%% Encode 64-bit push (0x50+rd) or pop (0x58+rd), prepending REX.B (0x41) for r8..r15.
xa_enc_pushpop_raw(Baseop, R, Acc) ->
    Opb = al_wrap((Baseop + xa_reg_lo(R))),
    case (xa_reg_hi(R) =:= 1) of
        true -> al_cons(xa_pk2(65, Opb), Acc);
        false -> al_cons(xa_pk1(Opb), Acc)
    end.

%% Encode push immediate using 2-byte sign-extended 0x6A for i8 or 5-byte 0x68 for i32.
xa_enc_pushi_raw(Imm, Acc) ->
    case al_truthy(xa_i8_fits(Imm)) of
        true -> al_cons(xa_pk2(106, Imm), Acc);
        false -> al_cons(xa_pk1_u32(104, xa_chk_i32(Imm, "push-i")), Acc)
    end.

%% Encode indirect register call (0xFF /2) or jmp (0xFF /4) with optional REX.B for r8..r15.
xa_enc_regff_raw(Ext, R, Acc) ->
    Mrm = xa_modrm(3, Ext, xa_reg_lo(R)),
    case (xa_reg_hi(R) =:= 1) of
        true -> al_cons(xa_pk3(65, 255, Mrm), Acc);
        false -> al_cons(xa_pk2(255, Mrm), Acc)
    end.

%% Encode 64-bit conditional move (REX.W 0x0F 0x40+cc ModRM).
xa_enc_cmovcc_raw(Cc, Dst, Src, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Dst), 0, xa_reg_hi(Src)),
    Opc2 = (64 + xa_cc_code(Cc)),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src)),
    al_cons(xa_pk4(Rex, 15, Opc2, Mrm), Acc).

%% Encode 3-operand 64-bit imul r64, r64, imm using 0x6B (i8) or 0x69 (i32).
xa_enc_imulrri_raw(Dst, Src, Imm, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Dst), 0, xa_reg_hi(Src)),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src)),
    case al_truthy(xa_i8_fits(Imm)) of
        true -> al_cons(xa_pk4(Rex, 107, Mrm, Imm), Acc);
        false -> al_cons(xa_pk3_u32(Rex, 105, Mrm, xa_chk_i32(Imm, "imul-rri")), Acc)
    end.

%% Encode 64-bit bit-scan-forward (REX.W 0x0F 0xBC ModRM) for trailing-zero counts.
xa_enc_bsf_raw(Dst, Src, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Dst), 0, xa_reg_hi(Src)),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src)),
    al_cons(xa_pk4(Rex, 15, 188, Mrm), Acc).

%% Encode 64-bit bit-scan-reverse (REX.W 0x0F 0xBD ModRM) for highest-set-bit/CLZ.
xa_enc_bsr_raw(Dst, Src, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Dst), 0, xa_reg_hi(Src)),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src)),
    al_cons(xa_pk4(Rex, 15, 189, Mrm), Acc).

%% Encode prefixed REX.W 0x0F XMM/GPR transfer or conversion ops (movq, cvtsi2sd).
xa_enc_pfx_rexw_xr_raw(Pfx, Opc2, Xmm, Gpr, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Xmm), 0, xa_reg_hi(Gpr)),
    Mrm = xa_modrm(3, xa_reg_lo(Xmm), xa_reg_lo(Gpr)),
    al_cons(xa_pk5(Pfx, Rex, 15, Opc2, Mrm), Acc).

%% Encode prefixed 0x0F XMM memory load/store (movsd/movss/movupd/movdqu) with optional REX.
xa_enc_pfx_xmem_raw(Pfx, Opc2, Xmm, Base, Disp, Acc) ->
    X = xa_chk_reg16(Xmm, "pfx-xmem"),
    B = xa_chk_reg16(Base, "pfx-xmem"),
    Xhi = xa_reg_hi(X),
    Bhi = xa_reg_hi(B),
    Xlo = xa_reg_lo(X),
    Blo = xa_reg_lo(B),
    A1 = case ((Xhi == 1) orelse (Bhi == 1)) of
        true -> al_cons(xa_pk4(Pfx, xa_rex(0, Xhi, 0, Bhi), 15, Opc2), Acc);
        false -> al_cons(xa_pk3(Pfx, 15, Opc2), Acc)
    end,
    xa_enc_mem_tail_raw(Xlo, Blo, Disp, A1).

%% Encode unaligned 128-bit XMM load (0xF3 [REX] 0x0F 0x6F [base+disp]).
xa_enc_movdquxm_raw(Xmm, Base, Disp, Acc) ->
    xa_enc_pfx_xmem_raw(243, 111, Xmm, Base, Disp, Acc).

%% Encode prefixed 0x0F XMM-to-XMM SSE2 ops (arithmetic, compare, unpack, move) with optional REX.
xa_enc_xx_raw(Pfx, Opc2, Xdst, Xsrc, Acc) ->
    D = xa_chk_reg16(Xdst, "xx"),
    S = xa_chk_reg16(Xsrc, "xx"),
    Dhi = xa_reg_hi(D),
    Shi = xa_reg_hi(S),
    Mrm = xa_modrm(3, xa_reg_lo(D), xa_reg_lo(S)),
    case ((Dhi == 1) orelse (Shi == 1)) of
        true -> al_cons(xa_pk5(Pfx, xa_rex(0, Dhi, 0, Shi), 15, Opc2, Mrm), Acc);
        false -> al_cons(xa_pk4(Pfx, 15, Opc2, Mrm), Acc)
    end.

%% Validate an unsigned 8-bit immediate (0..255) for SSE/SSSE3 immediate instructions.
xa_chk_u8(N, What) ->
    case (is_number(N) andalso (N >= 0) andalso (N =< 255)) of
        true -> N;
        false -> error(("Invalid u8 immediate in " ++ What ++ ": " ++ al_str(N)))
    end.

%% Encode prefixed 0x0F XMM-to-XMM immediate ops (e.g. pshufd: 0x66 [REX] 0x0F opc2 ModRM imm8).
xa_enc_xxi_raw(Pfx, Opc2, Xdst, Xsrc, Imm8, Acc) ->
    D = xa_chk_reg16(Xdst, "xxi"),
    S = xa_chk_reg16(Xsrc, "xxi"),
    Ib = xa_chk_u8(Imm8, "xxi"),
    Dhi = xa_reg_hi(D),
    Shi = xa_reg_hi(S),
    Mrm = xa_modrm(3, xa_reg_lo(D), xa_reg_lo(S)),
    case ((Dhi == 1) orelse (Shi == 1)) of
        true -> al_cons(xa_pk6(Pfx, xa_rex(0, Dhi, 0, Shi), 15, Opc2, Mrm, Ib), Acc);
        false -> al_cons(xa_pk5(Pfx, 15, Opc2, Mrm, Ib), Acc)
    end.

%% Encode prefixed 3-byte 0x0F 0x38 XMM-to-XMM ops (e.g. pshufb: 0x66 [REX] 0x0F 0x38 opc3 ModRM).
xa_enc_pfx_0f38_xx_raw(Pfx, Opc3, Xdst, Xsrc, Acc) ->
    D = xa_chk_reg16(Xdst, "pfx-0f38"),
    S = xa_chk_reg16(Xsrc, "pfx-0f38"),
    Dhi = xa_reg_hi(D),
    Shi = xa_reg_hi(S),
    Mrm = xa_modrm(3, xa_reg_lo(D), xa_reg_lo(S)),
    case ((Dhi == 1) orelse (Shi == 1)) of
        true -> al_cons(xa_pk6(Pfx, xa_rex(0, Dhi, 0, Shi), 15, 56, Opc3, Mrm), Acc);
        false -> al_cons(xa_pk5(Pfx, 15, 56, Opc3, Mrm), Acc)
    end.

%% Encode prefixed 3-byte 0x0F 0x3A XMM-to-XMM immediate ops (e.g. palignr: 0x66 [REX] 0x0F 0x3A opc3 ModRM imm8).
xa_enc_pfx_0f3a_xxi_raw(Pfx, Opc3, Xdst, Xsrc, Imm8, Acc) ->
    D = xa_chk_reg16(Xdst, "pfx-0f3a"),
    S = xa_chk_reg16(Xsrc, "pfx-0f3a"),
    Ib = xa_chk_u8(Imm8, "pfx-0f3a"),
    Dhi = xa_reg_hi(D),
    Shi = xa_reg_hi(S),
    Mrm = xa_modrm(3, xa_reg_lo(D), xa_reg_lo(S)),
    case ((Dhi == 1) orelse (Shi == 1)) of
        true -> [xa_pk1(Ib) | al_cons(xa_pk6(Pfx, xa_rex(0, Dhi, 0, Shi), 15, 58, Opc3, Mrm), Acc)];
        false -> al_cons(xa_pk6(Pfx, 15, 58, Opc3, Mrm, Ib), Acc)
    end.

%% Encode unprefixed 3-byte 0x0F 0x38 XMM-to-XMM SHA-NI ops ([REX] 0x0F 0x38 opc3 ModRM: sha256rnds2/msg1/msg2).
xa_enc_0f38_xx_raw(Opc3, Xdst, Xsrc, Acc) ->
    D = xa_chk_reg16(Xdst, "0f38-xx"),
    S = xa_chk_reg16(Xsrc, "0f38-xx"),
    Dhi = xa_reg_hi(D),
    Shi = xa_reg_hi(S),
    Mrm = xa_modrm(3, xa_reg_lo(D), xa_reg_lo(S)),
    case ((Dhi == 1) orelse (Shi == 1)) of
        true -> al_cons(xa_pk5(xa_rex(0, Dhi, 0, Shi), 15, 56, Opc3, Mrm), Acc);
        false -> al_cons(xa_pk4(15, 56, Opc3, Mrm), Acc)
    end.

%% Encode unprefixed 2-byte 0x0F XMM-to-XMM packed-single SSE ops ([REX] 0x0F opc2 ModRM: addps/mulps).
xa_enc_0f_xx_raw(Opc2, Xdst, Xsrc, Acc) ->
    D = xa_chk_reg16(Xdst, "0f-xx"),
    S = xa_chk_reg16(Xsrc, "0f-xx"),
    Dhi = xa_reg_hi(D),
    Shi = xa_reg_hi(S),
    Mrm = xa_modrm(3, xa_reg_lo(D), xa_reg_lo(S)),
    case ((Dhi == 1) orelse (Shi == 1)) of
        true -> al_cons(xa_pk4(xa_rex(0, Dhi, 0, Shi), 15, Opc2, Mrm), Acc);
        false -> al_cons(xa_pk3(15, Opc2, Mrm), Acc)
    end.

%% Encode SSE2 pmovmskb r32, xmm (0x66 [REX] 0x0F 0xD7) extracting 16 byte sign bits.
xa_enc_pmovmskb_raw(Gpr, Xsrc, Acc) ->
    Ghi = xa_reg_hi(Gpr),
    Xhi = xa_reg_hi(Xsrc),
    Mrm = xa_modrm(3, xa_reg_lo(Gpr), xa_reg_lo(Xsrc)),
    case ((Ghi == 1) orelse (Xhi == 1)) of
        true -> al_cons(xa_pk5(102, xa_rex(0, Ghi, 0, Xhi), 15, 215, Mrm), Acc);
        false -> al_cons(xa_pk4(102, 15, 215, Mrm), Acc)
    end.

%% Encode truncating f64-to-i64 conversion (0xF2 REX.W 0x0F 0x2C ModRM).
xa_enc_cvttsd2si_raw(Gpr, Xmm, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Gpr), 0, xa_reg_hi(Xmm)),
    Mrm = xa_modrm(3, xa_reg_lo(Gpr), xa_reg_lo(Xmm)),
    al_cons(xa_pk5(242, Rex, 15, 44, Mrm), Acc).

%% Compose 3-byte VEX byte 1 (~R<<7 | ~X=1<<6 | ~B<<5 | mmmmm) with no SIB index extension.
xa_vex_b1(R, B, M5) ->
    ((al_wrap((al_wrap((1 - R)) bsl 7)) bor 64) bor (al_wrap((al_wrap((1 - B)) bsl 5)) bor M5)).

%% Compose 3-byte VEX byte 2 (W<<7 | ~vvvv<<3 | L<<2 | pp) for AVX/AVX2/FMA.
xa_vex_b2_pp(W, Vreg, L, Pp) ->
    (al_wrap((W bsl 7)) bor (al_wrap((al_wrap((15 - (Vreg band 15))) bsl 3)) bor (al_wrap((L bsl 2)) bor Pp))).

%% Compose 3-byte VEX byte 2 with fixed pp=0x66 (1) for double-precision AVX/FMA ops.
xa_vex_b2(W, Vreg) ->
    xa_vex_b2_pp(W, Vreg, 1, 1).

%% Encode a 3-operand VEX register instruction with the selected vector length.
xa_enc_vex_rrr_pp_raw(M5, Pp, W, L, Opc, Dst, Src1, Src2, Acc) ->
    B1 = xa_vex_b1(xa_reg_hi(Dst), xa_reg_hi(Src2), M5),
    B2 = xa_vex_b2_pp(W, Src1, L, Pp),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src2)),
    al_cons(xa_pk5(196, B1, B2, Opc, Mrm), Acc).

%% Encode a 3-operand 256-bit VEX register-register instruction (0xC4 b1 b2 opc ModRM).
xa_enc_vex_yyy_pp_raw(M5, Pp, W, Opc, Ydst, Ysrc1, Ysrc2, Acc) ->
    xa_enc_vex_rrr_pp_raw(M5, Pp, W, 1, Opc, Ydst, Ysrc1, Ysrc2, Acc).

%% Encode a 3-operand 256-bit VEX instruction with mandatory 0x66 prefix (pp=1).
xa_enc_vex_yyy_raw(M5, W, Opc, Ydst, Ysrc1, Ysrc2, Acc) ->
    xa_enc_vex_yyy_pp_raw(M5, 1, W, Opc, Ydst, Ysrc1, Ysrc2, Acc).

%% Encode a 256-bit VEX YMM memory load/store/broadcast with base+disp tail.
xa_enc_vex_ymem_pp_raw(M5, Pp, Opc, Yreg, Base, Disp, Acc) ->
    B1 = xa_vex_b1(xa_reg_hi(Yreg), xa_reg_hi(Base), M5),
    B2 = xa_vex_b2_pp(0, 0, 1, Pp),
    A1 = al_cons(xa_pk4(196, B1, B2, Opc), Acc),
    xa_enc_mem_tail_raw(xa_reg_lo(Yreg), xa_reg_lo(Base), Disp, A1).

%% Encode a 256-bit VEX YMM memory op with mandatory 0x66 prefix (pp=1).
xa_enc_vex_ymem_raw(M5, Opc, Yreg, Base, Disp, Acc) ->
    xa_enc_vex_ymem_pp_raw(M5, 1, Opc, Yreg, Base, Disp, Acc).

%% Encode a 2-operand 256-bit VEX register-register op (vpmovmskb, vpbroadcastb) with vvvv=0.
xa_enc_vex_yy_pp_raw(M5, Pp, Opc, Dst, Src, Acc) ->
    B1 = xa_vex_b1(xa_reg_hi(Dst), xa_reg_hi(Src), M5),
    B2 = xa_vex_b2_pp(0, 0, 1, Pp),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src)),
    al_cons(xa_pk5(196, B1, B2, Opc, Mrm), Acc).

%% Encode AVX vextractf128 xmm, ymm, imm8 (3-byte VEX map 0F3A, opcode 0x19).
xa_enc_vextractf128_raw(Xdst, Ysrc, Imm8, Acc) ->
    B1 = xa_vex_b1(xa_reg_hi(Ysrc), xa_reg_hi(Xdst), 3),
    B2 = xa_vex_b2(0, 0),
    Mrm = xa_modrm(3, xa_reg_lo(Ysrc), xa_reg_lo(Xdst)),
    al_cons(xa_pk6(196, B1, B2, 25, Mrm, (Imm8 band 255)), Acc).

%% Encode a register-register ALU/compare/test operation using its opcode and the shared REX.W register fields.
xa_enc_alurr_raw(Ins, Op, Acc) ->
    Operands = al_cdr(Ins),
    al_cons(xa_enc_rr_word(xa_alu_rr_opcode(Op), al_car(Operands), al_car(al_cdr(Operands))), Acc).

%% Encodes a 7-byte REX.W RIP-relative instruction (`lea`/`mov` from `vaddr+7`) using a pre-resolved target address.
xa_enc_ripop_dst(Opc, R, Lbl, Dst, Vaddr, Acc) ->
    Rex = xa_rex_w1(xa_reg_hi(R), 0),
    Mrm = xa_modrm(0, xa_reg_lo(R), 5),
    Nxt = al_wrap((Vaddr + 7)),
    Rel = xa_chk_i32_lbl(al_wrap((Dst - Nxt)), Lbl),
    al_cons((504403158265495552 bor (Rex bor (al_wrap((Opc bsl 8)) bor (al_wrap((Mrm bsl 16)) bor al_wrap(((Rel band 4294967295) bsl 24)))))), Acc).

%% Encode a 7-byte RIP-relative 64-bit lea/load/store (REX.W opc ModRM(0,r,5) rel32).
xa_enc_ripop_raw(Opc, R, Lbl, Vaddr, Lbls, Acc) ->
    xa_enc_ripop_dst(Opc, R, Lbl, xa_lookup_label(Lbl, Lbls), Vaddr, Acc).

%% Encode 64-bit immediate load using shortest form: 32-bit zero-ext, sign-ext i32, or 10-byte movabs.
xa_enc_movri_raw(Dst, Imm, Acc) ->
    Hi = xa_reg_hi(Dst),
    Dlo = xa_reg_lo(Dst),
    case al_truthy(xa_u32_fits(Imm)) of
        true -> xa_enc_movri_u32(Hi, Dlo, Imm, Acc);
        false ->
            Rex = xa_rex(1, 0, 0, Hi),
            case al_truthy(xa_i32_fits(Imm)) of
                true -> al_cons(xa_pk3_u32(Rex, 199, xa_modrm(3, 0, Dlo), Imm), Acc);
                false ->
                    Opb = (184 + Dlo),
                    A1 = al_cons(xa_pk2(Rex, Opb), Acc),
                    xa_push_u64_raw(Imm, A1)
            end
    end.

%% Encode 5/6-byte mov r32, imm32 which implicitly zero-extends to the full 64-bit GPR.
xa_enc_movri_u32(Hi, Dlo, Imm, Acc) ->
    Opb = (184 + Dlo),
    case (Hi =:= 1) of
        true -> al_cons(xa_pk2_u32(65, Opb, Imm), Acc);
        false -> al_cons(xa_pk1_u32(Opb, Imm), Acc)
    end.

%% Encode base+disp memory load/store/lea with REX and automatic rsp/r12 SIB and rbp/r13 disp8 handling.
xa_enc_memop_raw(W, Opc, R, Base, Disp, Acc) ->
    Rex = xa_rex(W, xa_reg_hi(R), 0, xa_reg_hi(Base)),
    Rl = xa_reg_lo(R),
    Bl = xa_reg_lo(Base),
    Hassib = (Bl =:= 4),
    case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
        true -> xa_enc_mem0_raw(Rex, Opc, xa_modrm(0, Rl, Bl), Hassib, Acc);
        false -> case al_truthy(xa_i8_fits(Disp)) of
            true -> xa_enc_mem8_raw(Rex, Opc, xa_modrm(1, Rl, Bl), Hassib, Disp, Acc);
            false -> xa_enc_mem32_raw(Rex, Opc, xa_modrm(2, Rl, Bl), Hassib, Disp, Acc)
        end
    end.

%% Emit mod=00 memory encoding bytes with optional 0x24 SIB byte when base is rsp/r12.
xa_enc_mem0_raw(Rex, Opc, Mrm, Hassib, Acc) ->
    case al_truthy(Hassib) of
        true -> al_cons(xa_pk4(Rex, Opc, Mrm, 36), Acc);
        false -> al_cons(xa_pk3(Rex, Opc, Mrm), Acc)
    end.

%% Emit mod=01 disp8 memory encoding bytes with optional 0x24 SIB byte.
xa_enc_mem8_raw(Rex, Opc, Mrm, Hassib, Disp, Acc) ->
    case al_truthy(Hassib) of
        true -> al_cons(xa_pk5(Rex, Opc, Mrm, 36, Disp), Acc);
        false -> al_cons(xa_pk4(Rex, Opc, Mrm, Disp), Acc)
    end.

%% Emit mod=10 disp32 memory encoding bytes with optional 0x24 SIB byte.
xa_enc_mem32_raw(Rex, Opc, Mrm, Hassib, Disp, Acc) ->
    D32 = xa_chk_i32(Disp, "mem32"),
    case al_truthy(Hassib) of
        true -> [xa_pk1_u32(36, D32) | al_cons(xa_pk3(Rex, Opc, Mrm), Acc)];
        false -> al_cons(xa_pk3_u32(Rex, Opc, Mrm, D32), Acc)
    end.

%% Encode 64-bit population count (0xF3 REX.W 0x0F 0xB8 ModRM).
xa_enc_popcnt_raw(Dst, Src, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Dst), 0, xa_reg_hi(Src)),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src)),
    al_cons(xa_pk5(243, Rex, 15, 184, Mrm), Acc).

%% Encode 9-byte GS-segment TLS load/store (0x65 REX.W opc ModRM(0,r,4) SIB(0x25) disp32).
xa_enc_gsop_raw(Opc, R, Off, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(R), 0, 0),
    Mrm = xa_modrm(0, xa_reg_lo(R), 4),
    A1 = al_cons(xa_pk5(101, Rex, Opc, Mrm, 37), Acc),
    al_cons(xa_pk_u32(xa_chk_i32(Off, "gs-offset")), A1).

%% Emit mod=00 ModRM(+SIB) tail bytes after a multi-byte prefix/opcode.
xa_enc_mem_tail0_raw(Rl, Bl, Hassib, Acc) ->
    Mrm = xa_modrm(0, Rl, Bl),
    case al_truthy(Hassib) of
        true -> al_cons(xa_pk2(Mrm, 36), Acc);
        false -> al_cons(xa_pk1(Mrm), Acc)
    end.

%% Emit mod=01 ModRM(+SIB)+disp8 tail bytes after a multi-byte prefix/opcode.
xa_enc_mem_tail8_raw(Rl, Bl, Hassib, Disp, Acc) ->
    Mrm = xa_modrm(1, Rl, Bl),
    case al_truthy(Hassib) of
        true -> al_cons(xa_pk3(Mrm, 36, Disp), Acc);
        false -> al_cons(xa_pk2(Mrm, Disp), Acc)
    end.

%% Emit mod=10 ModRM(+SIB)+disp32 tail bytes after a multi-byte prefix/opcode.
xa_enc_mem_tail32_raw(Rl, Bl, Hassib, Disp, Acc) ->
    D32 = xa_chk_i32(Disp, "mem-tail32"),
    Mrm = xa_modrm(2, Rl, Bl),
    case al_truthy(Hassib) of
        true -> al_cons(xa_pk2_u32(Mrm, 36, D32), Acc);
        false -> al_cons(xa_pk1_u32(Mrm, D32), Acc)
    end.

%% Emit ModRM + optional rsp/r12 SIB + disp0/8/32 tail for SSE, VEX, LOCK, and 16-bit memory ops.
xa_enc_mem_tail_raw(Rl, Bl, Disp, Acc) ->
    Hassib = (Bl =:= 4),
    case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
        true -> xa_enc_mem_tail0_raw(Rl, Bl, Hassib, Acc);
        false -> case al_truthy(xa_i8_fits(Disp)) of
            true -> xa_enc_mem_tail8_raw(Rl, Bl, Hassib, Disp, Acc);
            false -> xa_enc_mem_tail32_raw(Rl, Bl, Hassib, Disp, Acc)
        end
    end.

%% Encode 64-bit LOCK 0x0F atomic memory ops (lock xadd 0xC1, lock cmpxchg 0xB1).
xa_enc_lock0f_raw(Opc2, R, Base, Disp, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(R), 0, xa_reg_hi(Base)),
    Rl = xa_reg_lo(R),
    Bl = xa_reg_lo(Base),
    A1 = al_cons(xa_pk4(240, Rex, 15, Opc2), Acc),
    xa_enc_mem_tail_raw(Rl, Bl, Disp, A1).

%% Encode 64-bit LOCK XCHG [base+disp], r64 (0xF0 REX.W 0x87 + memory tail).
xa_enc_lockxchg_raw(R, Base, Disp, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(R), 0, xa_reg_hi(Base)),
    Rl = xa_reg_lo(R),
    Bl = xa_reg_lo(Base),
    A1 = al_cons(xa_pk3(240, Rex, 135), Acc),
    xa_enc_mem_tail_raw(Rl, Bl, Disp, A1).

%% Encode 64-bit zero-extending byte memory load (REX.W 0x0F 0xB6 [base+disp]).
xa_enc_movzx_mem_raw(R, Base, Disp, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(R), 0, xa_reg_hi(Base)),
    Rl = xa_reg_lo(R),
    Bl = xa_reg_lo(Base),
    Hassib = (Bl =:= 4),
    case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
        true -> xa_enc_mz0_raw(Rex, xa_modrm(0, Rl, Bl), Hassib, Acc);
        false -> case al_truthy(xa_i8_fits(Disp)) of
            true -> xa_enc_mz8_raw(Rex, xa_modrm(1, Rl, Bl), Hassib, Disp, Acc);
            false -> xa_enc_mz32_raw(Rex, xa_modrm(2, Rl, Bl), Hassib, Disp, Acc)
        end
    end.

%% Emit mod=00 encoding for movzx r64, byte ptr [base] with optional rsp/r12 SIB.
xa_enc_mz0_raw(Rex, Mrm, Hassib, Acc) ->
    case al_truthy(Hassib) of
        true -> al_cons(xa_pk5(Rex, 15, 182, Mrm, 36), Acc);
        false -> al_cons(xa_pk4(Rex, 15, 182, Mrm), Acc)
    end.

%% Emit mod=01 disp8 encoding for movzx r64, byte ptr [base+disp8] with optional SIB.
xa_enc_mz8_raw(Rex, Mrm, Hassib, Disp, Acc) ->
    case al_truthy(Hassib) of
        true -> [xa_pk3(Mrm, 36, Disp) | al_cons(xa_pk3(Rex, 15, 182), Acc)];
        false -> al_cons(xa_pk5(Rex, 15, 182, Mrm, Disp), Acc)
    end.

%% Emit mod=10 disp32 encoding for movzx r64, byte ptr [base+disp32] with optional SIB.
xa_enc_mz32_raw(Rex, Mrm, Hassib, Disp, Acc) ->
    D32 = xa_chk_i32(Disp, "mz32"),
    A1 = al_cons(xa_pk3(Rex, 15, 182), Acc),
    case al_truthy(Hassib) of
        true -> al_cons(xa_pk2_u32(Mrm, 36, D32), A1);
        false -> al_cons(xa_pk1_u32(Mrm, D32), A1)
    end.

%% Encode indexed byte load movzx r64, byte ptr [base + idx + disp], rejecting rsp as SIB index.
xa_enc_movzx_idx_disp_raw(R, Base, Idx, Disp, Acc) ->
    case (Idx =:= 4) of
        true -> error("x86-64 SIB index cannot be rsp (reg 4)");
        false ->
            Rex = xa_rex(1, xa_reg_hi(R), xa_reg_hi(Idx), xa_reg_hi(Base)),
            Rl = xa_reg_lo(R),
            Bl = xa_reg_lo(Base),
            Il = xa_reg_lo(Idx),
            Sib = ((Il * 8) + Bl),
            case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
                true -> al_cons(xa_pk5(Rex, 15, 182, xa_modrm(0, Rl, 4), Sib), Acc);
                false -> case al_truthy(xa_i8_fits(Disp)) of
                    true -> [xa_pk3(xa_modrm(1, Rl, 4), Sib, Disp) | al_cons(xa_pk3(Rex, 15, 182), Acc)];
                    false -> D32 = xa_chk_i32(Disp, "mz-idx32"),
                    [xa_pk_u32(D32) | al_cons(xa_pk5(Rex, 15, 182, xa_modrm(2, Rl, 4), Sib), Acc)]
                end
            end
    end.

%% Encode scaled SIB indexed load/store/lea [base + idx*(1<<sc) + disp], validating index != rsp and scale 0..3.
xa_enc_idxop_disp_raw(W, Opc, R, Base, Idx, Sc, Disp, Acc) ->
    case (Idx =:= 4) of
        true -> error("x86-64 SIB index cannot be rsp (reg 4)");
        false ->
            _Sc = case ((Sc >= 0) andalso (Sc =< 3)) of
                true -> Sc;
                false -> error(("Invalid SIB scale log2: " ++ al_str(Sc)))
            end,
            Rex = xa_rex(W, xa_reg_hi(R), xa_reg_hi(Idx), xa_reg_hi(Base)),
            Rl = xa_reg_lo(R),
            Bl = xa_reg_lo(Base),
            Il = xa_reg_lo(Idx),
            Sib = (((_Sc * 64) + (Il * 8)) + Bl),
            case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
                true -> al_cons(xa_pk4(Rex, Opc, xa_modrm(0, Rl, 4), Sib), Acc);
                false -> case al_truthy(xa_i8_fits(Disp)) of
                    true -> al_cons(xa_pk5(Rex, Opc, xa_modrm(1, Rl, 4), Sib, Disp), Acc);
                    false -> D32 = xa_chk_i32(Disp, "idxop-disp32"),
                    [xa_pk_u32(D32) | al_cons(xa_pk4(Rex, Opc, xa_modrm(2, Rl, 4), Sib), Acc)]
                end
            end
    end.

%% Encode byte conditional set (0x0F 0x90+cc r8), inserting REX=0x40 for spl/bpl/sil/dil and 0x41 for r8b..r15b.
xa_enc_setcc_raw(Cc, Dst, Acc) ->
    D = xa_chk_reg16(Dst, "setcc"),
    Opc2 = al_wrap((144 + xa_cc_code(Cc))),
    Mrm = xa_modrm(3, 0, xa_reg_lo(D)),
    case (D =< 3) of
        true -> al_cons(xa_pk3(15, Opc2, Mrm), Acc);
        false -> case (D =< 7) of
            true -> al_cons(xa_pk4(64, 15, Opc2, Mrm), Acc);
            false -> al_cons(xa_pk4(65, 15, Opc2, Mrm), Acc)
        end
    end.

%% Encode in-place byte-to-64-bit zero-extension movzx r32, r8 with proper REX for regs 4..15.
xa_enc_movzx_rb_raw(Dst, Acc) ->
    D = xa_chk_reg16(Dst, "movzx-rb"),
    Dl = xa_reg_lo(D),
    Mrm = xa_modrm(3, Dl, Dl),
    case (D =< 3) of
        true -> al_cons(xa_pk3(15, 182, Mrm), Acc);
        false -> case (D =< 7) of
            true -> al_cons(xa_pk4(64, 15, 182, Mrm), Acc);
            false -> al_cons(xa_pk4(69, 15, 182, Mrm), Acc)
        end
    end.

%% Encode sign-extended 32-bit immediate store to 64-bit memory (REX.W 0xC7 /0 [base+disp], imm32).
xa_enc_mov_mi64_raw(Base, Disp, Imm, Acc) ->
    B = xa_chk_reg16(Base, "mov-mi64"),
    I32 = xa_chk_i32(Imm, "mov-mi64"),
    Rex = xa_rex(1, 0, 0, xa_reg_hi(B)),
    _Th1 = Acc,
    _Th2 = al_cons(xa_pk2(Rex, 199), _Th1),
    _Th3 = xa_enc_mem_tail_raw(0, xa_reg_lo(B), Disp, _Th2),
    al_cons(xa_pk_u32(I32), _Th3).

%% Encode sign-extending 16-bit memory load (REX.W 0x0F 0xBF [base+disp]).
xa_enc_movsx_rm16_raw(Rd, Base, Disp, Acc) ->
    R = xa_chk_reg16(Rd, "movsx-rm16"),
    B = xa_chk_reg16(Base, "movsx-rm16"),
    Rex = xa_rex(1, xa_reg_hi(R), 0, xa_reg_hi(B)),
    A1 = al_cons(xa_pk3(Rex, 15, 191), Acc),
    xa_enc_mem_tail_raw(xa_reg_lo(R), xa_reg_lo(B), Disp, A1).

%% Encode 16-bit register store to memory (0x66 [REX] 0x89 [base+disp], r16).
xa_enc_mov_mr16_raw(Base, Disp, Rs, Acc) ->
    B = xa_chk_reg16(Base, "mov-mr16"),
    R = xa_chk_reg16(Rs, "mov-mr16"),
    Rhi = xa_reg_hi(R),
    Bhi = xa_reg_hi(B),
    A1 = case ((Rhi =:= 1) orelse (Bhi =:= 1)) of
        true -> al_cons(xa_pk3(102, xa_rex(0, Rhi, 0, Bhi), 137), Acc);
        false -> al_cons(xa_pk2(102, 137), Acc)
    end,
    xa_enc_mem_tail_raw(xa_reg_lo(R), xa_reg_lo(B), Disp, A1).

%% Encode 8/16/32-to-64-bit sign-extending register move (0x0F 0xBE / 0x0F 0xBF / 0x63).
xa_enc_movsx_rr_raw(Wty, Rd, Rs, Acc) ->
    R = xa_chk_reg16(Rd, "movsx-rr"),
    S = xa_chk_reg16(Rs, "movsx-rr"),
    Rex = xa_rex(1, xa_reg_hi(R), 0, xa_reg_hi(S)),
    Mrm = xa_modrm(3, xa_reg_lo(R), xa_reg_lo(S)),
    case Wty of
        32 -> al_cons(xa_pk3(Rex, 99, Mrm), Acc);
        16 -> al_cons(xa_pk4(Rex, 15, 191, Mrm), Acc);
        8 -> al_cons(xa_pk4(Rex, 15, 190, Mrm), Acc);
        _ -> error(("movsx-rr: invalid width: " ++ al_str(Wty)))
    end.

%% Encode 13-byte GS-segment 64-bit immediate store (0x65 0x48 0xC7 0x04 0x25 off32 imm32).
xa_enc_mov_gsi64_raw(Off, Imm, Acc) ->
    O32 = xa_chk_i32(Off, "mov-gsi64-off"),
    I32 = xa_chk_i32(Imm, "mov-gsi64-imm"),
    _Th1 = Acc,
    _Th2 = al_cons(xa_pk5(101, 72, 199, 4, 37), _Th1),
    _Th3 = al_cons(xa_pk_u32(O32), _Th2),
    al_cons(xa_pk_u32(I32), _Th3).

%% Encode 2-operand 64-bit signed multiply (REX.W 0x0F 0xAF ModRM).
xa_enc_imulrr_raw(Dst, Src, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(Dst), 0, xa_reg_hi(Src)),
    Mrm = xa_modrm(3, xa_reg_lo(Dst), xa_reg_lo(Src)),
    al_cons(xa_pk4(Rex, 15, 175, Mrm), Acc).

%% Encode 64-bit immediate shift (REX.W 0xC1 /ext imm8).
xa_enc_shiftr_raw(Op, Dst, Cnt, Acc) ->
    Rex = xa_rex(1, 0, 0, xa_reg_hi(Dst)),
    Mrm = xa_modrm(3, xa_shift_ext(Op), xa_reg_lo(Dst)),
    al_cons(xa_pk4(Rex, 193, Mrm, Cnt), Acc).

%% Encode 64-bit 0xF7 unary/wide-mul/div ops (not, neg, mul, imul, div, idiv).
xa_enc_unary_raw(Op, Dst, Acc) ->
    Rex = xa_rex(1, 0, 0, xa_reg_hi(Dst)),
    Mrm = xa_modrm(3, xa_unary_ext(Op), xa_reg_lo(Dst)),
    al_cons(xa_pk3(Rex, 247, Mrm), Acc).

%% Encode test r64, imm using compact 8-bit test for 0..127 or REX.W 0xF7 /0 imm32 otherwise.
xa_enc_testri_raw(Dst, Imm, Acc) ->
    case ((Imm >= 0) andalso (Imm =< 127)) of
        true -> xa_enc_testri8_raw(Dst, Imm, Acc);
        false ->
            Rex = xa_rex(1, 0, 0, xa_reg_hi(Dst)),
            Mrm = xa_modrm(3, 0, xa_reg_lo(Dst)),
            al_cons(xa_pk3_u32(Rex, 247, Mrm, xa_chk_i32(Imm, "test-ri")), Acc)
    end.

%% Encode compact 8-bit test r8, imm8 (0xA8 for al, 0xF6 /0 with REX for spl..r15b).
xa_enc_testri8_raw(Dst, Imm, Acc) ->
    case (Dst =:= 0) of
        true -> al_cons(xa_pk2(168, Imm), Acc);
        false -> case (Dst =< 3) of
            true -> al_cons(xa_pk3(246, xa_modrm(3, 0, Dst), Imm), Acc);
            false -> case (Dst =< 7) of
                true -> al_cons(xa_pk4(64, 246, xa_modrm(3, 0, Dst), Imm), Acc);
                false -> al_cons(xa_pk4(65, 246, xa_modrm(3, 0, xa_reg_lo(Dst)), Imm), Acc)
            end
        end
    end.

%% Encode 64-bit ALU/cmp r64, imm using 0x83 (sign-extended i8) or 0x81 (i32).
xa_enc_aluri_raw(Op, Dst, Imm, Acc) ->
    Rex = xa_rex(1, 0, 0, xa_reg_hi(Dst)),
    Mrm = xa_modrm(3, xa_alu_ri_ext(Op), xa_reg_lo(Dst)),
    case al_truthy(xa_i8_fits(Imm)) of
        true -> al_cons(xa_pk4(Rex, 131, Mrm, Imm), Acc);
        false -> al_cons(xa_pk3_u32(Rex, 129, Mrm, xa_chk_i32(Imm, "alu-ri")), Acc)
    end.

%% Assembler pass 1: walk numeric IR computing exact section size and recording label addresses.
%% Return nil on a symbolic opcode so callers with mixed input can normalize and retry.
xa_pass1_loop(Insts, Pos, Vbase, Tbl) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> al_cons(Pos, Tbl);
        false ->
            Ins = al_car(Insts),
            Rest = al_cdr(Insts),
            Op = al_car(Ins),
            case Op of
                0 -> xa_pass1_loop(Rest, Pos, Vbase, xa_lbl_put(al_car(al_cdr(Ins)), al_wrap((Vbase + Pos)), Tbl));
                AlCase_1 when AlCase_1 =:= 46; AlCase_1 =:= 47 -> xa_pass1_loop(Rest, al_wrap((Pos + 8)), Vbase, Tbl);
                48 -> xa_pass1_loop(Rest, al_wrap((Pos + al_len(al_car(al_cdr(Ins))))), Vbase, Tbl);
                49 -> xa_pass1_loop(Rest, al_wrap((Pos + al_car(al_cdr(Ins)))), Vbase, Tbl);
                50 -> xa_pass1_loop(Rest, al_wrap((Pos + xa_align8_pad(Pos))), Vbase, Tbl);
                _ -> case is_number(Op) of
                    true -> xa_pass1_loop(Rest, al_wrap((Pos + xa_inst_size(Ins, Pos))), Vbase, Tbl);
                    false -> nil
                end
            end
    end.

%% Fuse the all-numeric check into sizing when emitting data. A mixed stream retries from the original
%% position and label table, returning `(numeric-insts size . labels)` for pass 2.
% local
xa_pass1_data(Insts, Pos, Vbase, Tbl) ->
    P1 = xa_pass1_loop(Insts, Pos, Vbase, Tbl),
    case (P1 =:= nil orelse P1 =:= []) of
        true ->
            Norm = xa_norm_insts_loop(Insts, nil),
            al_cons(Norm, xa_pass1_loop(Norm, Pos, Vbase, Tbl));
        false -> al_cons(Insts, P1)
    end.

%% Use one chunk for common data words. The generic encoder handles arbitrary-precision integers.
xa_push_data_u64_raw(N, Acc) ->
    case (N =:= 0) of
        true -> al_cons(-8, Acc);
        false -> case ((N >= -1152921504606846976) andalso (N =< 1152921504606846975)) of
            true -> al_cons(bytes_u64(N), Acc);
            false -> xa_push_u64_raw(N, Acc)
        end
    end.

%% Assembler pass 2: encode IR at its resolved vaddr, using one byte chunk per data word.
xa_pass2_raw_loop(Insts, Pos, Vbase, Lbls, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Rest = al_cdr(Insts),
            Op = al_car(Ins),
            case Op of
                0 -> xa_pass2_raw_loop(Rest, Pos, Vbase, Lbls, Acc);
                46 -> xa_pass2_raw_loop(
                    Rest,
                    al_wrap((Pos + 8)),
                    Vbase,
                    Lbls,
                    xa_push_data_u64_raw(al_car(al_cdr(Ins)), Acc)
                );
                47 -> xa_pass2_raw_loop(
                    Rest,
                    al_wrap((Pos + 8)),
                    Vbase,
                    Lbls,
                    xa_push_data_u64_raw(xa_lookup_label(al_car(al_cdr(Ins)), Lbls), Acc)
                );
                48 -> S = al_car(al_cdr(Ins)),
                N = al_len(S),
                xa_pass2_raw_loop(
                    Rest,
                    al_wrap((Pos + N)),
                    Vbase,
                    Lbls,
                    case (N =:= 0) of
                        true -> Acc;
                        false -> al_cons(S, Acc)
                    end
                );
                49 -> N_1 = al_car(al_cdr(Ins)),
                xa_pass2_raw_loop(Rest, al_wrap((Pos + N_1)), Vbase, Lbls, xa_push_zeros_raw(N_1, Acc));
                50 -> Pad = xa_align8_pad(Pos),
                xa_pass2_raw_loop(
                    Rest,
                    al_wrap((Pos + Pad)),
                    Vbase,
                    Lbls,
                    xa_push_zeros_raw(xa_align8_pad(al_wrap((Vbase + Pos))), Acc)
                );
                _ -> Sz = xa_inst_size(Ins, Pos),
                Va = al_wrap((Vbase + Pos)),
                Nacc = xa_enc_inst_raw(Ins, Va, Lbls, Acc),
                xa_pass2_raw_loop(Rest, al_wrap((Pos + Sz)), Vbase, Lbls, Nacc)
            end
    end.

%% Round a byte offset up to the next 4096-byte Linux ELF page boundary.
xa_page_align(N) ->
    Rem = al_mod(N, 4096),
    case (Rem =:= 0) of
        true -> N;
        false ->
            Diff = (4096 - Rem),
            (N + Diff)
    end.

%% Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64) declaring `phnum` PHDRs at offset 64.
xa_push_elf_ehdr_phnum_raw(Entry, Phnum, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(xa_pk4(127, 69, 76, 70), _Th1),
    _Th3 = al_cons(xa_pk4(2, 1, 1, 0), _Th2),
    _Th4 = al_cons(-8, _Th3),
    _Th5 = al_cons(xa_pk4(2, 0, 62, 0), _Th4),
    _Th6 = al_cons(xa_pk4(1, 0, 0, 0), _Th5),
    _Th7 = xa_push_u64_raw(Entry, _Th6),
    _Th8 = xa_push_u64_raw(64, _Th7),
    _Th9 = al_cons(-12, _Th8),
    _Th10 = al_cons(xa_pk4(64, 0, 56, 0), _Th9),
    _Th11 = al_cons(xa_pk_u32(Phnum), _Th10),
    al_cons(-4, _Th11).

%% Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64, 2 PHDRs).
xa_push_elf_ehdr_raw(Entry, Acc) ->
    xa_push_elf_ehdr_phnum_raw(Entry, 2, Acc).

%% First code byte offset of a 3-PHDR AIR ELF image: 64-byte header + 3 x 56-byte PHDRs + the 40-byte JIT note.
xa_elf_air_jit_code_off() ->
    272.

%% Emit the PT_NOTE PHDR (file offset 232, inside the first PT_LOAD) followed by the 40-byte `ALIEN_AIR_1` note
%% (type 0x41495201) whose NUL-terminated 15-char `desc` (`M4B_X64_JIT_V01`, `A64_AIR_JIT_V01`) tags JIT-capable
%% AIR compiler binaries; it must be the last PHDR so the note bytes land at 232..272.
xa_push_air_jit_note_raw(Vbase, Desc, Acc) ->
    case (not (is_list(Desc) andalso (al_len(Desc) =:= 15))) of
        true -> error("AIR JIT ELF note descriptor must be a 15-byte string");
        false ->
            Nva = (Vbase + 232),
            _Th1 = Acc,
            _Th2 = al_cons(xa_pk_u32(4), _Th1),
            _Th3 = al_cons(xa_pk_u32(4), _Th2),
            _Th4 = xa_push_u64_raw(232, _Th3),
            _Th5 = xa_push_u64_raw(Nva, _Th4),
            _Th6 = xa_push_u64_raw(Nva, _Th5),
            _Th7 = xa_push_u64_raw(40, _Th6),
            _Th8 = xa_push_u64_raw(40, _Th7),
            _Th9 = xa_push_u64_raw(4, _Th8),
            _Th10 = al_cons(xa_pk_u32(12), _Th9),
            _Th11 = al_cons(xa_pk_u32(16), _Th10),
            _Th12 = al_cons(xa_pk_u32(1095324161), _Th11),
            _Th13 = al_cons(("ALIEN_" ++ "AIR_1"), _Th12),
            _Th14 = al_cons(-1, _Th13),
            _Th15 = al_cons(Desc, _Th14),
            al_cons(-1, _Th15)
    end.

%% Emit one 56-byte PT_LOAD ELF64 program header with 4096-byte page alignment.
xa_push_elf_phdr_raw(Flags, Off, Vaddr, Filesz, Memsz, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons(xa_pk_u32(1), _Th1),
    _Th3 = al_cons(xa_pk_u32(Flags), _Th2),
    _Th4 = xa_push_u64_raw(Off, _Th3),
    _Th5 = xa_push_u64_raw(Vaddr, _Th4),
    _Th6 = xa_push_u64_raw(Vaddr, _Th5),
    _Th7 = xa_push_u64_raw(Filesz, _Th6),
    _Th8 = xa_push_u64_raw(Memsz, _Th7),
    xa_push_u64_raw(4096, _Th8).

%% Return the non-negative magnitude of an integer for branch-relaxation distance bounds.
xa_abs_val(N) ->
    case (N < 0) of
        true -> (0 - N);
        false -> N
    end.

%% Pre-relaxation pass recording each label's initial vaddr and cumulative alignment-directive count.
xa_pass1_align_loop(Insts, Pos, Vbase, Acnt, Tbl) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> al_cons(Pos, Tbl);
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true ->
                    xa_pass1_align_loop(
                        al_cdr(Insts),
                        Pos,
                        Vbase,
                        Acnt,
                        xa_lbl_put(al_nth(1, Ins), al_cons(al_wrap((Vbase + Pos)), Acnt), Tbl)
                    );
                false ->
                    Sz = xa_inst_size(Ins, Pos),
                    case ((Op =:= 51) orelse (Op =:= 50)) of
                        true -> xa_pass1_align_loop(al_cdr(Insts), al_wrap((Pos + Sz)), Vbase, al_wrap((Acnt + 1)), Tbl);
                        false -> xa_pass1_align_loop(al_cdr(Insts), al_wrap((Pos + Sz)), Vbase, Acnt, Tbl)
                    end
            end
    end.

%% Conservatively prove a branch fits in rel8 even if intervening align directives add up to 15 bytes each.
xa_can_short_br_p(Lbl, Va, Acnt, Tbl) ->
    Info = xa_sb_get_val(Lbl, Tbl),
    case (Info =:= nil orelse Info =:= []) of
        true -> nil;
        false ->
            Dstva = al_car(Info),
            Dstac = al_cdr(Info),
            Delta = al_wrap((al_wrap((Dstva - Va)) - 2)),
            Dist = xa_abs_val(Delta),
            Ddelta = al_wrap((Dstac - Acnt)),
            Dac = xa_abs_val(Ddelta),
            Pad = al_wrap((Dac * 15)),
            (al_wrap((Dist + Pad)) =< 120)
    end.

%% Single-pass branch relaxation: shrink qualifying jmp/jcc to 2-byte short forms while recording final label vaddrs.
xa_relax_pass1_loop(Insts, Oldp, Newp, Vbase, Acnt, Tbla, Tbl1, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Newp, Tbl1, lists:reverse(Acc)];
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> xa_relax_pass1_loop(
                    al_cdr(Insts),
                    Oldp,
                    Newp,
                    Vbase,
                    Acnt,
                    Tbla,
                    xa_lbl_put(al_nth(1, Ins), al_wrap((Vbase + Newp)), Tbl1),
                    al_cons(Ins, Acc)
                );
                false -> case (Op =:= 51) of
                    true -> xa_relax_p1_align16(Ins, al_cdr(Insts), Oldp, Newp, Vbase, Acnt, Tbla, Tbl1, Acc);
                    false -> case (Op =:= 50) of
                        true -> xa_relax_p1_align8(Ins, al_cdr(Insts), Oldp, Newp, Vbase, Acnt, Tbla, Tbl1, Acc);
                        false -> Va = al_wrap((Vbase + Oldp)),
                        case ((Op =:= 5) andalso al_truthy(xa_can_short_br_p(al_nth(2, Ins), Va, Acnt, Tbla))) of
                            true -> xa_relax_pass1_loop(
                                al_cdr(Insts),
                                al_wrap((Oldp + 6)),
                                al_wrap((Newp + 2)),
                                Vbase,
                                Acnt,
                                Tbla,
                                Tbl1,
                                al_cons([6, al_nth(1, Ins), al_nth(2, Ins)], Acc)
                            );
                            false -> case ((Op =:= 7) andalso al_truthy(xa_can_short_br_p(al_nth(1, Ins), Va, Acnt, Tbla))) of
                                true -> xa_relax_pass1_loop(
                                    al_cdr(Insts),
                                    al_wrap((Oldp + 5)),
                                    al_wrap((Newp + 2)),
                                    Vbase,
                                    Acnt,
                                    Tbla,
                                    Tbl1,
                                    al_cons([8, al_nth(1, Ins)], Acc)
                                );
                                false -> Sz = xa_inst_size(Ins, Oldp),
                                xa_relax_pass1_loop(
                                    al_cdr(Insts),
                                    al_wrap((Oldp + Sz)),
                                    al_wrap((Newp + Sz)),
                                    Vbase,
                                    Acnt,
                                    Tbla,
                                    Tbl1,
                                    al_cons(Ins, Acc)
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Track old vs relaxed 16-byte alignment padding deltas during branch relaxation.
xa_relax_p1_align16(Ins, Rem, Oldp, Newp, Vbase, Acnt, Tbla, Tbl1, Acc) ->
    Osz = xa_align16_pad(Oldp),
    Nsz = xa_align16_pad(Newp),
    xa_relax_pass1_loop(
        Rem,
        al_wrap((Oldp + Osz)),
        al_wrap((Newp + Nsz)),
        Vbase,
        al_wrap((Acnt + 1)),
        Tbla,
        Tbl1,
        al_cons(Ins, Acc)
    ).

%% Track old vs relaxed 8-byte alignment padding deltas during branch relaxation.
xa_relax_p1_align8(Ins, Rem, Oldp, Newp, Vbase, Acnt, Tbla, Tbl1, Acc) ->
    Osz = xa_align8_pad(Oldp),
    Nsz = xa_align8_pad(Newp),
    xa_relax_pass1_loop(
        Rem,
        al_wrap((Oldp + Osz)),
        al_wrap((Newp + Nsz)),
        Vbase,
        al_wrap((Acnt + 1)),
        Tbla,
        Tbl1,
        al_cons(Ins, Acc)
    ).

%% Normalize, pre-measure, and relax a code IR chunk into final size, label table, and shrunk IR.
xa_relax_code_chunk(Insts, Startpos, Vbase, Seedtbl) ->
    Ninsts = xa_norm_insts(Insts),
    P1a = xa_pass1_align_loop(Ninsts, Startpos, Vbase, 0, nil),
    xa_relax_pass1_loop(Ninsts, Startpos, Startpos, Vbase, 0, al_cdr(P1a), Seedtbl, nil).

%% Assemble code/data/bss into a 2-segment (RX text + RW data/bss) static ELF64 image at vbase 0x400000.
xa_emit_elf_core(Codeinsts, Datainsts, Bsssize) ->
    Vbase = 4194304,
    Codeoff = 176,
    Rel = xa_relax_code_chunk(Codeinsts, Codeoff, Vbase, nil),
    Codeend = al_car(Rel),
    Tbl1 = al_nth(1, Rel),
    Rcode = al_nth(2, Rel),
    Dnorm = xa_norm_insts(Datainsts),
    Dataoff = xa_page_align(Codeend),
    Datavaddr = (Vbase + Dataoff),
    P1d = xa_pass1_loop(Dnorm, 0, Datavaddr, Tbl1),
    Datasz = al_car(P1d),
    Tbl2 = al_cdr(P1d),
    Bsspad = xa_align8_pad(Datasz),
    Bssvaddr = ((Datavaddr + Datasz) + Bsspad),
    Tbl3 = xa_lbl_put("xa_bss_base", Bssvaddr, Tbl2),
    Entry = xa_lookup_label("_start", Tbl3),
    Dmemsz = ((Datasz + Bsspad) + Bsssize),
    R0 = xa_push_elf_ehdr_raw(Entry, nil),
    R1 = xa_push_elf_phdr_raw(5, 0, Vbase, Codeend, Codeend, R0),
    R2 = xa_push_elf_phdr_raw(6, Dataoff, Datavaddr, Datasz, Dmemsz, R1),
    R3 = xa_pass2_raw_loop(Rcode, Codeoff, Vbase, Tbl3, R2),
    Padlen = (Dataoff - Codeend),
    R4 = xa_push_zeros_raw(Padlen, R3),
    R5 = xa_pass2_raw_loop(Dnorm, 0, Datavaddr, Tbl3, R4),
    Chunks = lists:reverse(R5),
    Totbytes = (Dataoff + Datasz),
    Codesz = (Codeend - Codeoff),
    [Chunks, Totbytes, Codesz, Datasz, Tbl3].

%% Assemble code/data/bss into (totbytes . packed-chunks) ready for direct binary ELF output.
xa_emit_elf_packed(Codeinsts, Datainsts, Bsssize) ->
    Core = xa_emit_elf_core(Codeinsts, Datainsts, Bsssize),
    al_cons(al_nth(1, Core), al_car(Core)).

%% Initialize a streaming incremental assembler state (current-pos global-label-map reverse-chunk-acc).
xa_stream_new(Startpos, Seedtbl) ->
    [Startpos, Seedtbl, nil].

%% Emit a rel32 jmp/call opcode byte plus an unresolved (label . next-vaddr) patch placeholder.
xa_stream_push_rel5(Opc, Lbl, Vaddr, Acc) ->
    Pfx = xa_pk1(Opc),
    A1 = al_cons(Pfx, Acc),
    Nxt = al_wrap((Vaddr + 5)),
    Ref = al_cons(Lbl, Nxt),
    al_cons(Ref, A1).

%% Emit a resolved rel32 jmp/call immediately if target is known, else emit a streaming patch ref.
xa_stream_enc_rel5(Opc, Lbl, Vaddr, Lbls, Acc) ->
    Dst = xa_lbl_get_val(Lbl, Lbls),
    case (Dst =:= nil orelse Dst =:= []) of
        true -> xa_stream_push_rel5(Opc, Lbl, Vaddr, Acc);
        false -> xa_enc_rel5_dst(Opc, Lbl, Dst, Vaddr, Acc)
    end.

%% Emit a near jcc 2-byte opcode plus an unresolved (label . next-vaddr) patch placeholder.
xa_stream_push_jcc(Cc, Lbl, Vaddr, Acc) ->
    Ccnum = xa_cc_code(Cc),
    Opc2 = al_wrap((128 + Ccnum)),
    Pfx = xa_pk2(15, Opc2),
    A1 = al_cons(Pfx, Acc),
    Nxt = al_wrap((Vaddr + 6)),
    Ref = al_cons(Lbl, Nxt),
    al_cons(Ref, A1).

%% Emit a resolved near jcc immediately if target is known, else emit a streaming patch ref.
xa_stream_enc_jcc(Cc, Lbl, Vaddr, Lbls, Acc) ->
    Dst = xa_lbl_get_val(Lbl, Lbls),
    case (Dst =:= nil orelse Dst =:= []) of
        true -> xa_stream_push_jcc(Cc, Lbl, Vaddr, Acc);
        false -> xa_enc_jcc_dst(Cc, Lbl, Dst, Vaddr, Acc)
    end.

%% Emit a RIP-relative op's REX+opcode+ModRM prefix plus an unresolved (label . next-vaddr) placeholder.
xa_stream_push_ripop(Opc, R, Lbl, Vaddr, Acc) ->
    Rex = xa_rex_w1(xa_reg_hi(R), 0),
    Mrm = xa_modrm(0, xa_reg_lo(R), 5),
    Pfx = (216172782113783808 bor (Rex bor (al_wrap((Opc bsl 8)) bor al_wrap((Mrm bsl 16))))),
    A1 = al_cons(Pfx, Acc),
    Nxt = al_wrap((Vaddr + 7)),
    Ref = al_cons(Lbl, Nxt),
    al_cons(Ref, A1).

%% Emit a resolved RIP-relative op immediately if target is known, else emit a streaming patch ref.
xa_stream_enc_ripop(Opc, R, Lbl, Vaddr, Lbls, Acc) ->
    Dst = xa_lbl_get_val(Lbl, Lbls),
    case (Dst =:= nil orelse Dst =:= []) of
        true -> xa_stream_push_ripop(Opc, R, Lbl, Vaddr, Acc);
        false -> xa_enc_ripop_dst(Opc, R, Lbl, Dst, Vaddr, Acc)
    end.

%% Packs a pass-1 byte offset and alignment count into one fixnum `(pos << 20) | acnt` (falling back to a
%% cons pair) for allocation-free short-branch checks.
xa_pack_pos_acnt(Pos, Acnt) ->
    case ((Pos >= 0) andalso (Pos < 1099511627776) andalso (Acnt >= 0) andalso (Acnt < 1048576)) of
        true -> (al_wrap((Pos bsl 20)) bor Acnt);
        false -> al_cons(Pos, Acnt)
    end.

%% Conservatively tests whether a branch can relax to a 2-byte `rel8` encoding, adding 15 bytes per
%% intervening align directive and requiring total distance <= 120.
xa_can_short_br_pos_p(Lbl, Pos, Acnt, Tbl) ->
    Info = xa_lbl_get_val(Lbl, Tbl),
    case (Info =:= nil orelse Info =:= []) of
        true -> nil;
        false ->
            Dstp = case (is_list(Info) andalso Info =/= []) of
                true -> al_car(Info);
                false -> (Info bsr 20)
            end,
            Dstac = case (is_list(Info) andalso Info =/= []) of
                true -> al_cdr(Info);
                false -> (Info band 1048575)
            end,
            Delta = al_wrap((al_wrap((Dstp - Pos)) - 2)),
            Dist = case (Delta < 0) of
                true -> al_wrap((0 - Delta));
                false -> Delta
            end,
            Ddelta = al_wrap((Dstac - Acnt)),
            Dac = case (Ddelta < 0) of
                true -> al_wrap((0 - Ddelta));
                false -> Ddelta
            end,
            Pad = al_wrap((Dac * 15)),
            (al_wrap((Dist + Pad)) =< 120)
    end.

%% Fused pass-1 scan over one function's numeric IR. The public cursor is a byte run since the last event;
%% the inner loop keeps the run's origin fixed and only computes its length when it records an event.
xa_stream_pass1_align_fn(Insts, Pos, Run, Evts, Meta) ->
    xa_stream_pass1_align_cursor(Insts, Pos, al_wrap((Pos - Run)), Evts, Meta).

%% Sizes instructions and records compact label, branch and alignment events. `meta` packs
%% hasbr|acnt<<1|nlbls<<21. Returns nil if symbolic opcodes require normalization.
% local
xa_stream_pass1_align_cursor(Insts, Pos, Origin, Evts, Meta) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Pos, al_wrap((Pos - Origin)), Evts, (Meta bsr 21), (not ((Meta band 1) =:= 0))];
        false ->
            Ins = al_car(Insts),
            Rest = al_cdr(Insts),
            Op = al_car(Ins),
            case Op of
                0 -> Lbl = al_car(al_cdr(Ins)),
                Pa = xa_pack_pos_acnt(Pos, ((Meta bsr 1) band 1048575)),
                xa_stream_pass1_align_cursor(
                    Rest,
                    Pos,
                    Pos,
                    al_cons([al_wrap((al_wrap((Pos - Origin)) bsl 6)) | al_cons(Pa, Lbl)], Evts),
                    al_wrap((Meta + 2097152))
                );
                AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 29; AlCase_1 =:= 30 -> xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + 3)), Origin, Evts, Meta);
                AlCase_2 when AlCase_2 =:= 2; AlCase_2 =:= 14 -> T1 = al_cdr(Ins),
                T2 = al_cdr(T1),
                Bl = (al_car(T2) band 7),
                Disp = al_car(al_cdr(T2)),
                Sib = case (Bl =:= 4) of
                    true -> 1;
                    false -> 0
                end,
                Sz = case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
                    true -> al_wrap((3 + Sib));
                    false -> case ((Disp >= -128) andalso (Disp =< 127)) of
                        true -> al_wrap((4 + Sib));
                        false -> al_wrap((7 + Sib))
                    end
                end,
                xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + Sz)), Origin, Evts, Meta);
                AlCase_3 when AlCase_3 =:= 3; AlCase_3 =:= 39 -> T1_1 = al_cdr(Ins),
                Bl_1 = (al_car(T1_1) band 7),
                Disp_1 = al_car(al_cdr(T1_1)),
                Sib_1 = case (Bl_1 =:= 4) of
                    true -> 1;
                    false -> 0
                end,
                Sz_1 = case ((Disp_1 =:= 0) andalso (not (Bl_1 =:= 5))) of
                    true -> al_wrap((3 + Sib_1));
                    false -> case ((Disp_1 >= -128) andalso (Disp_1 =< 127)) of
                        true -> al_wrap((4 + Sib_1));
                        false -> al_wrap((7 + Sib_1))
                    end
                end,
                xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + Sz_1)), Origin, Evts, Meta);
                4 -> T1_2 = al_cdr(Ins),
                Sz_2 = xa_movri_size(al_car(T1_2), al_car(al_cdr(T1_2))),
                xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + Sz_2)), Origin, Evts, Meta);
                5 -> Lbl_1 = al_car(al_cdr(al_cdr(Ins))),
                Pa_1 = xa_pack_pos_acnt(Pos, ((Meta bsr 1) band 1048575)),
                Next = al_wrap((Pos + 6)),
                xa_stream_pass1_align_cursor(
                    Rest,
                    Next,
                    Next,
                    al_cons([(al_wrap((al_wrap((Pos - Origin)) bsl 6)) bor 5) | al_cons(Pa_1, Lbl_1)], Evts),
                    (Meta bor 1)
                );
                AlCase_4 when AlCase_4 =:= 6; AlCase_4 =:= 8 -> xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + 2)), Origin, Evts, Meta);
                7 -> Lbl_2 = al_car(al_cdr(Ins)),
                Pa_2 = xa_pack_pos_acnt(Pos, ((Meta bsr 1) band 1048575)),
                Next_1 = al_wrap((Pos + 5)),
                xa_stream_pass1_align_cursor(
                    Rest,
                    Next_1,
                    Next_1,
                    al_cons([(al_wrap((al_wrap((Pos - Origin)) bsl 6)) bor 7) | al_cons(Pa_2, Lbl_2)], Evts),
                    (Meta bor 1)
                );
                9 -> xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + 5)), Origin, Evts, Meta);
                AlCase_5 when AlCase_5 =:= 10; AlCase_5 =:= 11; AlCase_5 =:= 12; AlCase_5 =:= 31; AlCase_5 =:= 32; AlCase_5 =:= 33 -> Imm = al_car(al_cdr(al_cdr(Ins))),
                Sz_3 = case ((Imm >= -128) andalso (Imm =< 127)) of
                    true -> 4;
                    false -> 7
                end,
                xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + Sz_3)), Origin, Evts, Meta);
                13 -> T1_3 = al_cdr(Ins),
                Sz_4 = xa_testri_size(al_car(T1_3), al_car(al_cdr(T1_3))),
                xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + Sz_4)), Origin, Evts, Meta);
                AlCase_6 when AlCase_6 =:= 15; AlCase_6 =:= 16; AlCase_6 =:= 17 -> xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + 7)), Origin, Evts, Meta);
                AlCase_7 when AlCase_7 =:= 18; AlCase_7 =:= 19 -> Sz_5 = case (al_car(al_cdr(Ins)) >= 8) of
                    true -> 2;
                    false -> 1
                end,
                xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + Sz_5)), Origin, Evts, Meta);
                21 -> xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + 1)), Origin, Evts, Meta);
                AlCase_8 when AlCase_8 =:= 34; AlCase_8 =:= 35; AlCase_8 =:= 36; AlCase_8 =:= 37 -> xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + 4)), Origin, Evts, Meta);
                AlCase_9 when AlCase_9 =:= 50; AlCase_9 =:= 51 -> Next_2 = al_wrap((Pos + case (Op =:= 51) of
    true -> xa_align16_pad(Pos);
    false -> xa_align8_pad(Pos)
end)),
                xa_stream_pass1_align_cursor(
                    Rest,
                    Next_2,
                    Next_2,
                    al_cons((al_wrap((al_wrap((Pos - Origin)) bsl 6)) bor Op), Evts),
                    al_wrap((Meta + 2))
                );
                _ -> case is_number(Op) of
                    true -> xa_stream_pass1_align_cursor(Rest, al_wrap((Pos + xa_inst_size(Ins, Pos))), Origin, Evts, Meta);
                    false -> nil
                end
            end
    end.

%% Populates a hash map of label -> packed `(pos, acnt)` from compact pass-1 events for branch-relaxation lookup (>8 labels).
xa_build_tbla_map(Fevts, Tbl) ->
    case (Fevts =:= nil orelse Fevts =:= []) of
        true -> Tbl;
        false ->
            Ev = al_car(Fevts),
            case ((is_list(Ev) andalso Ev =/= []) andalso ((al_car(Ev) band 63) =:= 0)) of
                true ->
                    Pl = al_cdr(Ev),
                    xa_build_tbla_map(al_cdr(Fevts), al_put(Tbl, al_cdr(Pl), al_car(Pl)));
                false -> xa_build_tbla_map(al_cdr(Fevts), Tbl)
            end
    end.

%% Builds an alist of `(lbl . packed (pos, acnt))` from compact pass-1 events for branch relaxation (<=8 labels).
xa_build_tbla_alist(Fevts, Tbl) ->
    case (Fevts =:= nil orelse Fevts =:= []) of
        true -> Tbl;
        false ->
            Ev = al_car(Fevts),
            case ((is_list(Ev) andalso Ev =/= []) andalso ((al_car(Ev) band 63) =:= 0)) of
                true ->
                    Pl = al_cdr(Ev),
                    xa_build_tbla_alist(al_cdr(Fevts), al_cons(al_cons(al_cdr(Pl), al_car(Pl)), Tbl));
                false -> xa_build_tbla_alist(al_cdr(Fevts), Tbl)
            end
    end.

%% Commits final global and local label virtual addresses directly from compact pass-1 events when a function has no relaxable branches.
xa_apply_evts_nobr(Fevts, Vbase, Usemap, Gtbl, Ltbl) ->
    case (Fevts =:= nil orelse Fevts =:= []) of
        true -> al_cons(Gtbl, Ltbl);
        false ->
            Ev = al_car(Fevts),
            case ((is_list(Ev) andalso Ev =/= []) andalso ((al_car(Ev) band 63) =:= 0)) of
                true ->
                    Pl = al_cdr(Ev),
                    Pa = al_car(Pl),
                    Lbl = al_cdr(Pl),
                    Pos = case (is_list(Pa) andalso Pa =/= []) of
                        true -> al_car(Pa);
                        false -> (Pa bsr 20)
                    end,
                    Addr = al_wrap((Vbase + Pos)),
                    case is_number(Lbl) of
                        true ->
                            xa_apply_evts_nobr(
                                al_cdr(Fevts),
                                Vbase,
                                Usemap,
                                Gtbl,
                                case al_truthy(Usemap) of
                                    true -> al_put(Ltbl, Lbl, Addr);
                                    false -> al_cons(al_cons(Lbl, Addr), Ltbl)
                                end
                            );
                        false ->
                            xa_apply_evts_nobr(
                                al_cdr(Fevts),
                                Vbase,
                                Usemap,
                                al_put(case (Gtbl =:= nil orelse Gtbl =:= []) of
                                    true -> #{};
                                    false -> Gtbl
                                end, Lbl, Addr),
                                Ltbl
                            )
                    end;
                false -> xa_apply_evts_nobr(al_cdr(Fevts), Vbase, Usemap, Gtbl, Ltbl)
            end
    end.

%% Relax and stream-encode a top-level IR chunk, updating position, global labels, and chunk accumulator.
xa_stream_add_ir(Insts, Vbase, Sst) ->
    xa_stream_add_fn_ir(Insts, Vbase, Sst).

%% Walks compact pass-1 events in one pass to relax eligible `jcc`/`jmp` branches to 2-byte `rel8` form, recompute
%% align padding and label addresses, and record per-branch short flags.
xa_relax_fn_events(Evts, Newp, Vbase, Tbla, Usemap, Gtbl, Ltbl, Brflags) ->
    case (Evts =:= nil orelse Evts =:= []) of
        true -> [Newp, Gtbl, Ltbl, lists:reverse(Brflags)];
        false ->
            Ev = al_car(Evts),
            Rest = al_cdr(Evts),
            case (is_list(Ev) andalso Ev =/= []) of
                true ->
                    Hdr = al_car(Ev),
                    Op = (Hdr band 63),
                    P0 = al_wrap((Newp + (Hdr bsr 6))),
                    Pl = al_cdr(Ev),
                    Pa = al_car(Pl),
                    Lbl = al_cdr(Pl),
                    case Op of
                        0 -> Addr = al_wrap((Vbase + P0)),
                        case is_number(Lbl) of
                            true ->
                                xa_relax_fn_events(
                                    Rest,
                                    P0,
                                    Vbase,
                                    Tbla,
                                    Usemap,
                                    Gtbl,
                                    case al_truthy(Usemap) of
                                        true -> al_put(Ltbl, Lbl, Addr);
                                        false -> al_cons(al_cons(Lbl, Addr), Ltbl)
                                    end,
                                    Brflags
                                );
                            false ->
                                xa_relax_fn_events(
                                    Rest,
                                    P0,
                                    Vbase,
                                    Tbla,
                                    Usemap,
                                    al_put(case (Gtbl =:= nil orelse Gtbl =:= []) of
                                        true -> #{};
                                        false -> Gtbl
                                    end, Lbl, Addr),
                                    Ltbl,
                                    Brflags
                                )
                        end;
                        5 -> Oldp = case (is_list(Pa) andalso Pa =/= []) of
                            true -> al_car(Pa);
                            false -> (Pa bsr 20)
                        end,
                        Acnt = case (is_list(Pa) andalso Pa =/= []) of
                            true -> al_cdr(Pa);
                            false -> (Pa band 1048575)
                        end,
                        case al_truthy(xa_can_short_br_pos_p(Lbl, Oldp, Acnt, Tbla)) of
                            true -> xa_relax_fn_events(Rest, al_wrap((P0 + 2)), Vbase, Tbla, Usemap, Gtbl, Ltbl, al_cons(true, Brflags));
                            false -> xa_relax_fn_events(Rest, al_wrap((P0 + 6)), Vbase, Tbla, Usemap, Gtbl, Ltbl, al_cons(nil, Brflags))
                        end;
                        _ -> Oldp_1 = case (is_list(Pa) andalso Pa =/= []) of
                            true -> al_car(Pa);
                            false -> (Pa bsr 20)
                        end,
                        Acnt_1 = case (is_list(Pa) andalso Pa =/= []) of
                            true -> al_cdr(Pa);
                            false -> (Pa band 1048575)
                        end,
                        case al_truthy(xa_can_short_br_pos_p(Lbl, Oldp_1, Acnt_1, Tbla)) of
                            true -> xa_relax_fn_events(Rest, al_wrap((P0 + 2)), Vbase, Tbla, Usemap, Gtbl, Ltbl, al_cons(true, Brflags));
                            false -> xa_relax_fn_events(Rest, al_wrap((P0 + 5)), Vbase, Tbla, Usemap, Gtbl, Ltbl, al_cons(nil, Brflags))
                        end
                    end;
                false ->
                    Op_1 = (Ev band 63),
                    P0_1 = al_wrap((Newp + (Ev bsr 6))),
                    case (Op_1 =:= 51) of
                        true ->
                            xa_relax_fn_events(
                                Rest,
                                al_wrap((P0_1 + xa_align16_pad(P0_1))),
                                Vbase,
                                Tbla,
                                Usemap,
                                Gtbl,
                                Ltbl,
                                Brflags
                            );
                        false ->
                            xa_relax_fn_events(
                                Rest,
                                al_wrap((P0_1 + xa_align8_pad(P0_1))),
                                Vbase,
                                Tbla,
                                Usemap,
                                Gtbl,
                                Ltbl,
                                Brflags
                            )
                    end
            end
    end.

%% Per-function streaming encoder routing numeric local labels to ltbl and named labels to gtbl.
xa_stream_fn_enc_inst(Ins, Vaddr, Gtbl, Ltbl, Acc) ->
    Op = al_car(Ins),
    case Op of
        7 -> Lbl = al_nth(1, Ins),
        xa_stream_enc_rel5(
            233,
            Lbl,
            Vaddr,
            case is_number(Lbl) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        9 -> Lbl_1 = al_nth(1, Ins),
        xa_stream_enc_rel5(
            232,
            Lbl_1,
            Vaddr,
            case is_number(Lbl_1) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        5 -> Lbl_2 = al_nth(2, Ins),
        xa_stream_enc_jcc(
            al_nth(1, Ins),
            Lbl_2,
            Vaddr,
            case is_number(Lbl_2) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        15 -> Lbl_3 = al_nth(2, Ins),
        xa_stream_enc_ripop(
            141,
            al_nth(1, Ins),
            Lbl_3,
            Vaddr,
            case is_number(Lbl_3) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        16 -> Lbl_4 = al_nth(2, Ins),
        xa_stream_enc_ripop(
            139,
            al_nth(1, Ins),
            Lbl_4,
            Vaddr,
            case is_number(Lbl_4) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        17 -> Lbl_5 = al_nth(1, Ins),
        xa_stream_enc_ripop(
            137,
            al_nth(2, Ins),
            Lbl_5,
            Vaddr,
            case is_number(Lbl_5) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        6 -> Lbl_6 = al_nth(2, Ins),
        xa_enc_jccs_raw(
            al_nth(1, Ins),
            Lbl_6,
            Vaddr,
            case is_number(Lbl_6) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        8 -> Lbl_7 = al_nth(1, Ins),
        xa_enc_jmps_raw_to(
            Lbl_7,
            Vaddr,
            case is_number(Lbl_7) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        47 -> Lbl_8 = al_nth(1, Ins),
        xa_enc_inst_raw(
            Ins,
            Vaddr,
            case is_number(Lbl_8) of
                true -> Ltbl;
                false -> Gtbl
            end,
            Acc
        );
        _ -> xa_enc_inst_raw(Ins, Vaddr, Gtbl, Acc)
    end.

%% 6-register direct self-TCO pass-2 encoder for one function's relaxed IR (valid whenever `vbase` is 16-byte aligned).
%% Inlines the hot `memop`/`movri`/`aluri`/`testri` encoders to eliminate mutual tail-call frame churn.
xa_stream_fn_pass2_loop(Insts, Va, Gtbl, Ltbl, Brflags, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Rest = al_cdr(Insts),
            Op = al_car(Ins),
            case Op of
                0 -> xa_stream_fn_pass2_loop(Rest, Va, Gtbl, Ltbl, Brflags, Acc);
                1 -> Fields = al_cdr(Ins),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 3)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    al_cons(xa_enc_rr_word(137, al_car(Fields), al_car(al_cdr(Fields))), Acc)
                );
                AlCase_1 when AlCase_1 =:= 2; AlCase_1 =:= 14 -> T1 = al_cdr(Ins),
                T2 = al_cdr(T1),
                R = al_car(T1),
                Base = al_car(T2),
                Disp = al_car(al_cdr(T2)),
                Opc8 = case (Op =:= 2) of
                    true -> 35584;
                    false -> 36096
                end,
                Bl = (Base band 7),
                Hassib = (Bl =:= 4),
                Rex = (case (R >= 8) of
    true -> 76;
    false -> 72
end bor case (Base >= 8) of
    true -> 1;
    false -> 0
end),
                Hdr = ((Rex bor Opc8) bor al_wrap(((al_wrap(((R band 7) bsl 3)) bor Bl) bsl 16))),
                case ((Disp =:= 0) andalso (not (Bl =:= 5))) of
                    true -> case al_truthy(Hassib) of
                        true ->
                            xa_stream_fn_pass2_loop(
                                Rest,
                                al_wrap((Va + 4)),
                                Gtbl,
                                Ltbl,
                                Brflags,
                                al_cons((288230376755691520 bor Hdr), Acc)
                            );
                        false ->
                            xa_stream_fn_pass2_loop(
                                Rest,
                                al_wrap((Va + 3)),
                                Gtbl,
                                Ltbl,
                                Brflags,
                                al_cons((216172782113783808 bor Hdr), Acc)
                            )
                    end;
                    false -> case ((Disp >= -128) andalso (Disp =< 127)) of
                        true -> H3 = (Hdr bor 4194304),
                        case al_truthy(Hassib) of
                            true ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 5)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((360287970793619456 bor (H3 bor al_wrap(((Disp band 255) bsl 32)))), Acc)
                                );
                            false ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 4)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((288230376151711744 bor (H3 bor al_wrap(((Disp band 255) bsl 24)))), Acc)
                                )
                        end;
                        false -> D32 = (xa_chk_i32(Disp, "mem32") band 4294967295),
                        H3_1 = (Hdr bor 8388608),
                        case al_truthy(Hassib) of
                            true ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 8)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    [(360287970189639716 bor al_wrap((D32 bsl 8))) | al_cons((216172782113783808 bor H3_1), Acc)]
                                );
                            false ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 7)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((504403158265495552 bor (H3_1 bor al_wrap((D32 bsl 24)))), Acc)
                                )
                        end
                    end
                end;
                AlCase_2 when AlCase_2 =:= 3; AlCase_2 =:= 39 -> T1_1 = al_cdr(Ins),
                T2_1 = al_cdr(T1_1),
                Base_1 = al_car(T1_1),
                Disp_1 = al_car(T2_1),
                R_1 = al_car(al_cdr(T2_1)),
                Is3 = (Op =:= 3),
                Opc8_1 = case al_truthy(Is3) of
                    true -> 35072;
                    false -> 34816
                end,
                Bl_1 = (Base_1 band 7),
                Hassib_1 = (Bl_1 =:= 4),
                Rex_1 = (case al_truthy(Is3) of
    true -> 72;
    false -> 64
end bor (case (R_1 >= 8) of
    true -> 4;
    false -> 0
end bor case (Base_1 >= 8) of
    true -> 1;
    false -> 0
end)),
                Hdr_1 = ((Rex_1 bor Opc8_1) bor al_wrap(((al_wrap(((R_1 band 7) bsl 3)) bor Bl_1) bsl 16))),
                case ((Disp_1 =:= 0) andalso (not (Bl_1 =:= 5))) of
                    true -> case al_truthy(Hassib_1) of
                        true ->
                            xa_stream_fn_pass2_loop(
                                Rest,
                                al_wrap((Va + 4)),
                                Gtbl,
                                Ltbl,
                                Brflags,
                                al_cons((288230376755691520 bor Hdr_1), Acc)
                            );
                        false ->
                            xa_stream_fn_pass2_loop(
                                Rest,
                                al_wrap((Va + 3)),
                                Gtbl,
                                Ltbl,
                                Brflags,
                                al_cons((216172782113783808 bor Hdr_1), Acc)
                            )
                    end;
                    false -> case ((Disp_1 >= -128) andalso (Disp_1 =< 127)) of
                        true -> H3_2 = (Hdr_1 bor 4194304),
                        case al_truthy(Hassib_1) of
                            true ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 5)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((360287970793619456 bor (H3_2 bor al_wrap(((Disp_1 band 255) bsl 32)))), Acc)
                                );
                            false ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 4)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((288230376151711744 bor (H3_2 bor al_wrap(((Disp_1 band 255) bsl 24)))), Acc)
                                )
                        end;
                        false -> D32_1 = (xa_chk_i32(Disp_1, "mem32") band 4294967295),
                        H3_3 = (Hdr_1 bor 8388608),
                        case al_truthy(Hassib_1) of
                            true ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 8)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    [(360287970189639716 bor al_wrap((D32_1 bsl 8))) | al_cons((216172782113783808 bor H3_3), Acc)]
                                );
                            false ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 7)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((504403158265495552 bor (H3_3 bor al_wrap((D32_1 bsl 24)))), Acc)
                                )
                        end
                    end
                end;
                4 -> T1_2 = al_cdr(Ins),
                Dst = al_car(T1_2),
                Imm = al_car(al_cdr(T1_2)),
                Hi = xa_reg_hi(Dst),
                Dlo = xa_reg_lo(Dst),
                case al_truthy(xa_u32_fits(Imm)) of
                    true ->
                        Opb = al_wrap((184 + Dlo)),
                        case (Hi =:= 1) of
                            true ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 6)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((432345564227567681 bor (al_wrap((Opb bsl 8)) bor al_wrap((Imm bsl 16)))), Acc)
                                );
                            false ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 5)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((360287970189639680 bor (Opb bor al_wrap((Imm bsl 8)))), Acc)
                                )
                        end;
                    false ->
                        Rex_2 = xa_rex_b(Hi),
                        case al_truthy(xa_i32_fits(Imm)) of
                            true ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 7)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((504403158265546496 bor (Rex_2 bor (al_wrap((xa_modrm(3, 0, Dlo) bsl 16)) bor al_wrap(((Imm band 4294967295) bsl 24))))), Acc)
                                );
                            false ->
                                xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 10)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    xa_push_u64_raw(Imm, al_cons(xa_pk2(Rex_2, al_wrap((184 + Dlo))), Acc))
                                )
                        end
                end;
                5 -> T1_3 = al_cdr(Ins),
                Cc = al_car(T1_3),
                Lbl = al_car(al_cdr(T1_3)),
                Issh = case (is_list(Brflags) andalso Brflags =/= []) of true -> al_car(Brflags); false -> nil end,
                Nbr = case (is_list(Brflags) andalso Brflags =/= []) of
                    true -> al_cdr(Brflags);
                    false -> nil
                end,
                case al_truthy(Issh) of
                    true ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 2)),
                            Gtbl,
                            Ltbl,
                            Nbr,
                            xa_enc_jccs_raw(
                                Cc,
                                Lbl,
                                Va,
                                case is_number(Lbl) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        );
                    false ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 6)),
                            Gtbl,
                            Ltbl,
                            Nbr,
                            xa_stream_enc_jcc(
                                Cc,
                                Lbl,
                                Va,
                                case is_number(Lbl) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        )
                end;
                6 -> T1_4 = al_cdr(Ins),
                Cc_1 = al_car(T1_4),
                Lbl_1 = al_car(al_cdr(T1_4)),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 2)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    xa_enc_jccs_raw(
                        Cc_1,
                        Lbl_1,
                        Va,
                        case is_number(Lbl_1) of
                            true -> Ltbl;
                            false -> Gtbl
                        end,
                        Acc
                    )
                );
                7 -> Lbl_2 = al_car(al_cdr(Ins)),
                Issh_1 = case (is_list(Brflags) andalso Brflags =/= []) of true -> al_car(Brflags); false -> nil end,
                Nbr_1 = case (is_list(Brflags) andalso Brflags =/= []) of
                    true -> al_cdr(Brflags);
                    false -> nil
                end,
                case al_truthy(Issh_1) of
                    true ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 2)),
                            Gtbl,
                            Ltbl,
                            Nbr_1,
                            xa_enc_jmps_raw_to(
                                Lbl_2,
                                Va,
                                case is_number(Lbl_2) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        );
                    false ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 5)),
                            Gtbl,
                            Ltbl,
                            Nbr_1,
                            xa_stream_enc_rel5(
                                233,
                                Lbl_2,
                                Va,
                                case is_number(Lbl_2) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        )
                end;
                8 -> Lbl_3 = al_car(al_cdr(Ins)),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 2)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    xa_enc_jmps_raw_to(
                        Lbl_3,
                        Va,
                        case is_number(Lbl_3) of
                            true -> Ltbl;
                            false -> Gtbl
                        end,
                        Acc
                    )
                );
                9 -> Lbl_4 = al_car(al_cdr(Ins)),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 5)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    xa_stream_enc_rel5(
                        232,
                        Lbl_4,
                        Va,
                        case is_number(Lbl_4) of
                            true -> Ltbl;
                            false -> Gtbl
                        end,
                        Acc
                    )
                );
                AlCase_3 when AlCase_3 =:= 10; AlCase_3 =:= 11; AlCase_3 =:= 12; AlCase_3 =:= 31; AlCase_3 =:= 32; AlCase_3 =:= 33 -> T1_5 = al_cdr(Ins),
                Dst_1 = al_car(T1_5),
                Imm_1 = al_car(al_cdr(T1_5)),
                Rex_3 = xa_rex_b(xa_reg_hi(Dst_1)),
                Mrm = xa_modrm(3, xa_alu_ri_ext(Op), xa_reg_lo(Dst_1)),
                case ((Imm_1 >= -128) andalso (Imm_1 =< 127)) of
                    true ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 4)),
                            Gtbl,
                            Ltbl,
                            Brflags,
                            al_cons((288230376151745280 bor (Rex_3 bor (al_wrap((Mrm bsl 16)) bor al_wrap(((Imm_1 band 255) bsl 24))))), Acc)
                        );
                    false ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 7)),
                            Gtbl,
                            Ltbl,
                            Brflags,
                            al_cons((504403158265528576 bor (Rex_3 bor (al_wrap((Mrm bsl 16)) bor al_wrap(((xa_chk_i32(Imm_1, "alu-ri") band 4294967295) bsl 24))))), Acc)
                        )
                end;
                13 -> T1_6 = al_cdr(Ins),
                Dst_2 = al_car(T1_6),
                Imm_2 = al_car(al_cdr(T1_6)),
                case ((Imm_2 >= 0) andalso (Imm_2 =< 127)) of
                    true ->
                        case (Dst_2 =:= 0) of
                            true -> xa_stream_fn_pass2_loop(
                                Rest,
                                al_wrap((Va + 2)),
                                Gtbl,
                                Ltbl,
                                Brflags,
                                al_cons(xa_pk2(168, Imm_2), Acc)
                            );
                            false -> case (Dst_2 =< 3) of
                                true -> xa_stream_fn_pass2_loop(
                                    Rest,
                                    al_wrap((Va + 3)),
                                    Gtbl,
                                    Ltbl,
                                    Brflags,
                                    al_cons((216172782113784054 bor (al_wrap((xa_modrm(3, 0, Dst_2) bsl 8)) bor al_wrap((Imm_2 bsl 16)))), Acc)
                                );
                                false -> case (Dst_2 =< 7) of
                                    true -> xa_stream_fn_pass2_loop(
                                        Rest,
                                        al_wrap((Va + 4)),
                                        Gtbl,
                                        Ltbl,
                                        Brflags,
                                        al_cons((288230376151774784 bor (al_wrap((xa_modrm(3, 0, Dst_2) bsl 16)) bor al_wrap((Imm_2 bsl 24)))), Acc)
                                    );
                                    false -> xa_stream_fn_pass2_loop(
                                        Rest,
                                        al_wrap((Va + 4)),
                                        Gtbl,
                                        Ltbl,
                                        Brflags,
                                        al_cons((288230376151774785 bor (al_wrap((xa_modrm(3, 0, xa_reg_lo(Dst_2)) bsl 16)) bor al_wrap((Imm_2 bsl 24)))), Acc)
                                    )
                                end
                            end
                        end;
                    false ->
                        Rex_4 = xa_rex_b(xa_reg_hi(Dst_2)),
                        Mrm_1 = xa_modrm(3, 0, xa_reg_lo(Dst_2)),
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 7)),
                            Gtbl,
                            Ltbl,
                            Brflags,
                            al_cons((504403158265558784 bor (Rex_4 bor (al_wrap((Mrm_1 bsl 16)) bor al_wrap(((xa_chk_i32(Imm_2, "test-ri") band 4294967295) bsl 24))))), Acc)
                        )
                end;
                15 -> T1_7 = al_cdr(Ins),
                R_2 = al_car(T1_7),
                Lbl_5 = al_car(al_cdr(T1_7)),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 7)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    xa_stream_enc_ripop(
                        141,
                        R_2,
                        Lbl_5,
                        Va,
                        case is_number(Lbl_5) of
                            true -> Ltbl;
                            false -> Gtbl
                        end,
                        Acc
                    )
                );
                16 -> T1_8 = al_cdr(Ins),
                R_3 = al_car(T1_8),
                Lbl_6 = al_car(al_cdr(T1_8)),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 7)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    xa_stream_enc_ripop(
                        139,
                        R_3,
                        Lbl_6,
                        Va,
                        case is_number(Lbl_6) of
                            true -> Ltbl;
                            false -> Gtbl
                        end,
                        Acc
                    )
                );
                17 -> T1_9 = al_cdr(Ins),
                Lbl_7 = al_car(T1_9),
                R_4 = al_car(al_cdr(T1_9)),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 7)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    xa_stream_enc_ripop(
                        137,
                        R_4,
                        Lbl_7,
                        Va,
                        case is_number(Lbl_7) of
                            true -> Ltbl;
                            false -> Gtbl
                        end,
                        Acc
                    )
                );
                18 -> R_5 = al_car(al_cdr(Ins)),
                Hi_1 = xa_reg_hi(R_5),
                Opb_1 = al_wrap((80 + xa_reg_lo(R_5))),
                case (Hi_1 =:= 1) of
                    true ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 2)),
                            Gtbl,
                            Ltbl,
                            Brflags,
                            al_cons((144115188075855937 bor al_wrap((Opb_1 bsl 8))), Acc)
                        );
                    false ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 1)),
                            Gtbl,
                            Ltbl,
                            Brflags,
                            al_cons((72057594037927936 bor Opb_1), Acc)
                        )
                end;
                19 -> R_6 = al_car(al_cdr(Ins)),
                Hi_2 = xa_reg_hi(R_6),
                Opb_2 = al_wrap((88 + xa_reg_lo(R_6))),
                case (Hi_2 =:= 1) of
                    true ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 2)),
                            Gtbl,
                            Ltbl,
                            Brflags,
                            al_cons((144115188075855937 bor al_wrap((Opb_2 bsl 8))), Acc)
                        );
                    false ->
                        xa_stream_fn_pass2_loop(
                            Rest,
                            al_wrap((Va + 1)),
                            Gtbl,
                            Ltbl,
                            Brflags,
                            al_cons((72057594037927936 bor Opb_2), Acc)
                        )
                end;
                21 -> xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 1)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    al_cons(72057594037928131, Acc)
                );
                AlCase_4 when AlCase_4 =:= 22; AlCase_4 =:= 23; AlCase_4 =:= 24; AlCase_4 =:= 25; AlCase_4 =:= 26; AlCase_4 =:= 27; AlCase_4 =:= 28; AlCase_4 =:= 29; AlCase_4 =:= 30 -> Fields_1 = al_cdr(Ins),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 3)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    al_cons(xa_enc_rr_word(xa_alu_rr_opcode(Op), al_car(Fields_1), al_car(al_cdr(Fields_1))), Acc)
                );
                AlCase_5 when AlCase_5 =:= 34; AlCase_5 =:= 35; AlCase_5 =:= 36 -> T1_10 = al_cdr(Ins),
                Dst_3 = al_car(T1_10),
                Cnt = al_car(al_cdr(T1_10)),
                Ext = case Op of
                    34 -> 4;
                    35 -> 5;
                    _ -> 7
                end,
                Rex_5 = xa_rex_b(xa_reg_hi(Dst_3)),
                Mrm_2 = xa_modrm(3, Ext, xa_reg_lo(Dst_3)),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 4)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    al_cons((288230376151761152 bor (Rex_5 bor (al_wrap((Mrm_2 bsl 16)) bor al_wrap(((Cnt band 255) bsl 24))))), Acc)
                );
                37 -> T1_11 = al_cdr(Ins),
                xa_stream_fn_pass2_loop(
                    Rest,
                    al_wrap((Va + 4)),
                    Gtbl,
                    Ltbl,
                    Brflags,
                    xa_enc_imulrr_raw(al_car(T1_11), al_car(al_cdr(T1_11)), Acc)
                );
                _ -> Sz = xa_inst_size(Ins, Va),
                Nacc = xa_stream_fn_enc_inst(Ins, Va, Gtbl, Ltbl, Acc),
                xa_stream_fn_pass2_loop(Rest, al_wrap((Va + Sz)), Gtbl, Ltbl, Brflags, Nacc)
            end
    end.

%% Fallback pass-2 loop for rare unaligned `vbase` values where `align8`/`align16` padding depends on `pos` rather than `vbase + pos`.
xa_stream_fn_pass2_unaligned(Insts, Pos, Vbase, Gtbl, Ltbl, Brflags, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Rest = al_cdr(Insts),
            Op = al_car(Ins),
            Va = al_wrap((Vbase + Pos)),
            case Op of
                5 -> T1 = al_cdr(Ins),
                Cc = al_car(T1),
                Lbl = al_car(al_cdr(T1)),
                Issh = case (is_list(Brflags) andalso Brflags =/= []) of true -> al_car(Brflags); false -> nil end,
                Nbr = case (is_list(Brflags) andalso Brflags =/= []) of
                    true -> al_cdr(Brflags);
                    false -> nil
                end,
                case al_truthy(Issh) of
                    true ->
                        xa_stream_fn_pass2_unaligned(
                            Rest,
                            al_wrap((Pos + 2)),
                            Vbase,
                            Gtbl,
                            Ltbl,
                            Nbr,
                            xa_enc_jccs_raw(
                                Cc,
                                Lbl,
                                Va,
                                case is_number(Lbl) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        );
                    false ->
                        xa_stream_fn_pass2_unaligned(
                            Rest,
                            al_wrap((Pos + 6)),
                            Vbase,
                            Gtbl,
                            Ltbl,
                            Nbr,
                            xa_stream_enc_jcc(
                                Cc,
                                Lbl,
                                Va,
                                case is_number(Lbl) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        )
                end;
                7 -> Lbl_1 = al_car(al_cdr(Ins)),
                Issh_1 = case (is_list(Brflags) andalso Brflags =/= []) of true -> al_car(Brflags); false -> nil end,
                Nbr_1 = case (is_list(Brflags) andalso Brflags =/= []) of
                    true -> al_cdr(Brflags);
                    false -> nil
                end,
                case al_truthy(Issh_1) of
                    true ->
                        xa_stream_fn_pass2_unaligned(
                            Rest,
                            al_wrap((Pos + 2)),
                            Vbase,
                            Gtbl,
                            Ltbl,
                            Nbr_1,
                            xa_enc_jmps_raw_to(
                                Lbl_1,
                                Va,
                                case is_number(Lbl_1) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        );
                    false ->
                        xa_stream_fn_pass2_unaligned(
                            Rest,
                            al_wrap((Pos + 5)),
                            Vbase,
                            Gtbl,
                            Ltbl,
                            Nbr_1,
                            xa_stream_enc_rel5(
                                233,
                                Lbl_1,
                                Va,
                                case is_number(Lbl_1) of
                                    true -> Ltbl;
                                    false -> Gtbl
                                end,
                                Acc
                            )
                        )
                end;
                _ -> Sz = xa_inst_size(Ins, Pos),
                Nacc = xa_stream_fn_enc_inst(Ins, Va, Gtbl, Ltbl, Acc),
                xa_stream_fn_pass2_unaligned(Rest, al_wrap((Pos + Sz)), Vbase, Gtbl, Ltbl, Brflags, Nacc)
            end
    end.

%% Dispatch pass-2 encoding for one function to the 6-register aligned fast path or the unaligned fallback.
xa_stream_fn_pass2(Insts, Pos, Vbase, Gtbl, Ltbl, Brflags, Acc) ->
    case ((Vbase band 15) =:= 0) of
        true -> xa_stream_fn_pass2_loop(Insts, al_wrap((Vbase + Pos)), Gtbl, Ltbl, Brflags, Acc);
        false -> xa_stream_fn_pass2_unaligned(Insts, Pos, Vbase, Gtbl, Ltbl, Brflags, Acc)
    end.

%% Per-function streaming assembler: runs pass-1 sizing (normalizing symbolic IR on demand), applies fast-path
%% or relaxed label layout, and encodes pass-2 bytes.
xa_stream_add_fn_ir_norm(Ninsts, Pos, Vbase, Gtbl, Acc) ->
    P1 = xa_stream_pass1_align_fn(Ninsts, Pos, 0, nil, 0),
    case (P1 =:= nil orelse P1 =:= []) of
        true -> xa_stream_add_fn_ir_norm(xa_norm_insts_loop(Ninsts, nil), Pos, Vbase, Gtbl, Acc);
        false ->
            Endpos = al_nth(0, P1),
            Tailrun = al_nth(1, P1),
            Evts = al_nth(2, P1),
            Nlbls = al_nth(3, P1),
            Hasbr = al_nth(4, P1),
            case (Nlbls =:= 0) of
                true -> [Endpos, Gtbl, xa_stream_fn_pass2(Ninsts, Pos, Vbase, Gtbl, nil, nil, Acc)];
                false -> case (Hasbr =:= nil orelse Hasbr =:= []) of
                    true -> Fevts = lists:reverse(Evts),
                    Usemap = (Nlbls > 8),
                    Tp = xa_apply_evts_nobr(
                        Fevts,
                        Vbase,
                        Usemap,
                        Gtbl,
                        case al_truthy(Usemap) of
                            true -> #{};
                            false -> nil
                        end
                    ),
                    Gtbl1 = al_car(Tp),
                    Ltbl1 = al_cdr(Tp),
                    Nacc = xa_stream_fn_pass2(Ninsts, Pos, Vbase, Gtbl1, Ltbl1, nil, Acc),
                    [Endpos, Gtbl1, Nacc];
                    false -> Fevts_1 = lists:reverse(Evts),
                    Usemap_1 = (Nlbls > 8),
                    Tbla = case al_truthy(Usemap_1) of
                        true -> xa_build_tbla_map(Fevts_1, #{});
                        false -> xa_build_tbla_alist(Fevts_1, nil)
                    end,
                    Rel = xa_relax_fn_events(
                        Fevts_1,
                        Pos,
                        Vbase,
                        Tbla,
                        Usemap_1,
                        Gtbl,
                        case al_truthy(Usemap_1) of
                            true -> #{};
                            false -> nil
                        end,
                        nil
                    ),
                    Newpos = al_wrap((al_car(Rel) + Tailrun)),
                    Gtbl1_1 = al_nth(1, Rel),
                    Ltbl1_1 = al_nth(2, Rel),
                    Brflags = al_nth(3, Rel),
                    Nacc_1 = xa_stream_fn_pass2(Ninsts, Pos, Vbase, Gtbl1_1, Ltbl1_1, Brflags, Acc),
                    [Newpos, Gtbl1_1, Nacc_1]
                end
            end
    end.

%% Relax and stream-encode one function's IR without polluting the global label table with numeric local labels.
xa_stream_add_fn_ir(Insts, Vbase, Sst) ->
    xa_stream_add_fn_ir_norm(Insts, al_car(Sst), Vbase, al_nth(1, Sst), al_nth(2, Sst)).

%% Resolves reversed XAO chunk relocations against the final label table into an `i64-vec` of
%% `(fwd-idx, packed-rel32)` patches, failing on unknown labels or `i32` overflow.
xa_stream_resolve_rels_rev(Rrels, Last, Cvbase, Tbl, Acc) ->
    case (Rrels =:= nil orelse Rrels =:= []) of
        true -> al_vec(Acc);
        false ->
            Rent = al_car(Rrels),
            FwdIdx = al_wrap((Last - al_car(Rent))),
            El = al_cdr(Rent),
            Lbl = al_car(El),
            Dst = maps:get(Lbl, Tbl, nil),
            case (Dst =:= nil orelse Dst =:= []) of
                true -> error(("Unknown x86 label: " ++ xa_gas_lbl(Lbl)));
                false ->
                    Nxt = al_wrap((Cvbase + al_cdr(El))),
                    Rel = al_wrap((Dst - Nxt)),
                    case ((Rel >= -2147483648) andalso (Rel =< 2147483647)) of
                        true ->
                            Pk = (288230376151711744 bor (Rel band 4294967295)),
                            xa_stream_resolve_rels_rev(al_cdr(Rrels), Last, Cvbase, Tbl, [FwdIdx | al_cons(Pk, Acc)]);
                        false -> error(("32-bit immediate/disp/rel out of range: " ++ xa_gas_lbl(Lbl)))
                    end
            end
    end.

%% Resolve deferred relocations for a pre-assembled XAO cache chunk into an i64-vec of (idx, packed-rel32) patches.
xa_stream_resolve_rels(Rels, Last, Cvbase, Tbl, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> al_vec(nil);
        false -> case (Tbl =:= nil orelse Tbl =:= []) of
            true -> error(("Unknown x86 label: " ++ xa_gas_lbl(al_car(al_cdr(al_car(Rels))))));
            false -> xa_stream_resolve_rels_rev(lists:reverse(Rels), Last, Cvbase, Tbl, nil)
        end
    end.

%% Produce a patched (pvec rvec) pair for an XAO cached code chunk against the final global label map.
xa_stream_resolve_chunk(El, Tbl) ->
    Pvec = al_at(El, 0),
    Plen = al_at(El, 1),
    Rels = al_at(El, 2),
    Cvbase = al_at(El, 3),
    Rvec = xa_stream_resolve_rels(Rels, al_wrap((Plen - 1)), Cvbase, Tbl, nil),
    al_vec([Pvec, Rvec]).

%% Resolve one deferred streaming (label . next-vaddr) pair into a packed 4-byte rel32 chunk.
xa_stream_resolve_ref(El, Rem, Tbl, Out) ->
    Lbl = al_car(El),
    Dst = xa_lookup_label(Lbl, Tbl),
    Nxt = al_cdr(El),
    Rel = xa_chk_i32_lbl(al_wrap((Dst - Nxt)), Lbl),
    Pk = xa_pk_u32(Rel),
    xa_stream_resolve_loop(Rem, Tbl, al_cons(Pk, Out)).

%% Worker resolving one `(el . tbl)` chunk-relocation task in parallel. It returns only the patch `i64-vec`: the code
%% `pvec` stays in the parent heap (the parent pairs them), so the worker result transfer never copies chunk code.
xa_stream_resolve_chunk_task(Task) ->
    El = al_car(Task),
    xa_stream_resolve_rels(al_at(El, 2), al_wrap((al_at(El, 1) - 1)), al_at(El, 3), al_cdr(Task), nil).

%% Collect all deferred XAO/parallel chunk vectors from `revacc` into a reverse task list for parallel resolution.
xa_stream_collect_vec_tasks(Revacc, Tbl, Cnt, Acc) ->
    case (Revacc =:= nil orelse Revacc =:= []) of
        true -> al_cons(Cnt, Acc);
        false ->
            El = al_car(Revacc),
            case (is_tuple(El) andalso element(1, El) =:= al_vec) of
                true -> xa_stream_collect_vec_tasks(al_cdr(Revacc), Tbl, al_wrap((Cnt + 1)), al_cons(al_cons(El, Tbl), Acc));
                false -> xa_stream_collect_vec_tasks(al_cdr(Revacc), Tbl, Cnt, Acc)
            end
    end.

%% Convert a list of tasks into a vector for `pmap-vec`.
xa_stream_tasks_to_vec(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_vec([]);
        false -> al_apply(vec, Xs)
    end.

%% Reverse the streaming chunk accumulator while pairing each chunk's code with its pre-resolved patch vector and
%% patching scalar rel32 refs.
xa_stream_resolve_par_loop(Revacc, Tbl, ResVec, Vidx, Out) ->
    case (Revacc =:= nil orelse Revacc =:= []) of
        true -> Out;
        false ->
            El = al_car(Revacc),
            case (is_list(El) andalso El =/= []) of
                true -> Lbl = al_car(El),
                Dst = xa_lookup_label(Lbl, Tbl),
                Nxt = al_cdr(El),
                Rel = xa_chk_i32_lbl(al_wrap((Dst - Nxt)), Lbl),
                Pk = xa_pk_u32(Rel),
                xa_stream_resolve_par_loop(al_cdr(Revacc), Tbl, ResVec, Vidx, al_cons(Pk, Out));
                false -> case (is_tuple(El) andalso element(1, El) =:= al_vec) of
                    true -> xa_stream_resolve_par_loop(
                        al_cdr(Revacc),
                        Tbl,
                        ResVec,
                        al_wrap((Vidx + 1)),
                        al_cons(al_vec([al_at(El, 0), al_at(ResVec, Vidx)]), Out)
                    );
                    false -> xa_stream_resolve_par_loop(al_cdr(Revacc), Tbl, ResVec, Vidx, al_cons(El, Out))
                end
            end
    end.

%% Resolve code chunks into the existing forward data tail, parallelizing when at least four vectors exist.
xa_stream_resolve_all(Revacc, Tbl, Out) ->
    Vc = xa_stream_collect_vec_tasks(Revacc, Tbl, 0, nil),
    Cnt = al_car(Vc),
    case (Cnt >= 4) of
        true ->
            Tasks = xa_stream_tasks_to_vec(lists:reverse(al_cdr(Vc))),
            ResVec = pmap_vec(fun xa_stream_resolve_chunk_task/1, Tasks),
            xa_stream_resolve_par_loop(Revacc, Tbl, ResVec, 0, Out);
        false -> xa_stream_resolve_loop(Revacc, Tbl, Out)
    end.

%% Reverse the streaming chunk accumulator while patching every deferred relocation and XAO chunk vector.
xa_stream_resolve_loop(Revacc, Tbl, Out) ->
    case (Revacc =:= nil orelse Revacc =:= []) of
        true -> Out;
        false ->
            El = al_car(Revacc),
            case (is_list(El) andalso El =/= []) of
                true -> xa_stream_resolve_ref(El, al_cdr(Revacc), Tbl, Out);
                false -> case (is_tuple(El) andalso element(1, El) =:= al_vec) of
                    true -> xa_stream_resolve_loop(al_cdr(Revacc), Tbl, al_cons(xa_stream_resolve_chunk(El, Tbl), Out));
                    false -> xa_stream_resolve_loop(al_cdr(Revacc), Tbl, al_cons(El, Out))
                end
            end
    end.

%% Only standalone runtime buffers may move. Other zero runs can be string padding, parts of
%% initialized records, or members of a range traversed through start/end labels.
% local
xa_rt_bss_buffer_p(Lbl) ->
    ((Lbl =:= "rt_actor_buckets") orelse
        (Lbl =:= "rt_pool_l0_inline_job") orelse
        (Lbl =:= "rt_pool_l1_inline_job") orelse
        (Lbl =:= "rt_peer_buckets") orelse
        (Lbl =:= "rt_conn_pend") orelse
        (Lbl =:= "rt_hs_slots") orelse
        (Lbl =:= "rt_unix_fd_tab") orelse
        (Lbl =:= "rt_shm_tab") orelse
        (Lbl =:= "rt_proc_tab") orelse
        (Lbl =:= "rt_pal_futex_table") orelse
        (Lbl =:= "rt_lib_init_errbuf")).

%% Recognize an optional alignment before the next object in either target's data IR.
% local
xa_rt_bss_next_label_p(Forms, LabelOp) ->
    Op = caar(Forms),
    ((Forms =:= nil orelse Forms =:= []) orelse
        (Op =:= LabelOp) orelse
        (((Op =:= 50) orelse (Op =:= 51) orelse (Op =:= align8) orelse (Op =:= align16)) andalso
            (al_car(al_car(al_cdr(Forms))) =:= LabelOp))).

%% Collect NOBITS offsets without encoding zero bytes. Only remove whole aligned-size runs,
%% so every remaining directive sees the same offset modulo the strongest data alignment (16).
% local
xa_rt_bss_split_loop(Forms, LabelOp, ZeroOp, Acc, Size, Labels) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [lists:reverse(Acc) | al_cons(Size, lists:reverse(Labels))];
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            Z = al_car(Rem),
            N = case ((al_car(F) =:= LabelOp) andalso (al_car(Z) =:= ZeroOp)) of
                true -> al_nth(1, Z);
                false -> 0
            end,
            case ((N > 0) andalso
                ((N band 15) =:= 0) andalso
                al_truthy(xa_rt_bss_buffer_p(al_nth(1, F))) andalso
                (not (caar(Acc) =:= LabelOp)) andalso
                al_truthy(xa_rt_bss_next_label_p(al_cdr(Rem), LabelOp))) of
                true ->
                    xa_rt_bss_split_loop(
                        al_cdr(Rem),
                        LabelOp,
                        ZeroOp,
                        Acc,
                        al_wrap((Size + N)),
                        al_cons(al_cons(al_nth(1, F), Size), Labels)
                    );
                false -> xa_rt_bss_split_loop(Rem, LabelOp, ZeroOp, al_cons(F, Acc), Size, Labels)
            end
    end.

%% Partition the runtime data IR before layout, returning (file-forms bss-size . bss-label-offsets).
xa_rt_bss_split(Forms, LabelOp, ZeroOp) ->
    xa_rt_bss_split_loop(Forms, LabelOp, ZeroOp, nil, 0, nil).

%% Bind the relocated zero-buffer labels in a static address table or an object offset map.
xa_rt_bss_bind_labels(Labels, Base, Tbl) ->
    case (Labels =:= nil orelse Labels =:= []) of
        true -> Tbl;
        false ->
            LblOff = al_car(Labels),
            xa_rt_bss_bind_labels(
                al_cdr(Labels),
                Base,
                xa_lbl_put(al_car(LblOff), al_wrap((Base + al_cdr(LblOff))), Tbl)
            )
    end.

%% Finalize a streaming assembler session with .data/.bss layout, ELF64 headers, and relocation patching; a non-nil
%% `note-desc` adds the AIR JIT capability PT_NOTE (the stream must then start at `xa-elf-air-jit-code-off`).
xa_stream_finish_elf_opts(Sst, Rtdata, Udata, Bsssize, NoteDesc) ->
    Vbase = 4194304,
    Codeend = al_car(Sst),
    Tbl1 = al_nth(1, Sst),
    Codeacc = al_nth(2, Sst),
    Dataoff = xa_page_align(Codeend),
    Datavaddr = (Vbase + Dataoff),
    RtSplit = xa_rt_bss_split(Rtdata, 0, 49),
    Prd = xa_pass1_data(al_car(RtSplit), 0, Datavaddr, Tbl1),
    Rtnorm = al_car(Prd),
    Rtdsz = al_car(al_cdr(Prd)),
    Pud = xa_pass1_data(Udata, Rtdsz, Datavaddr, al_cdr(al_cdr(Prd))),
    Unorm = al_car(Pud),
    Datasz = al_car(al_cdr(Pud)),
    Tbl2 = al_cdr(al_cdr(Pud)),
    Bssbase = al_wrap((Datasz + xa_align8_pad(Datasz))),
    Bssend = al_wrap((Bssbase + Bsssize)),
    RtBssSize = al_car(al_cdr(RtSplit)),
    RtBssBase = case (RtBssSize =:= 0) of
        true -> Bssend;
        false -> al_wrap((Bssend + xa_align16_pad(Bssend)))
    end,
    Tbl3 = xa_rt_bss_bind_labels(
        al_cdr(al_cdr(RtSplit)),
        al_wrap((Datavaddr + RtBssBase)),
        xa_lbl_put("xa_bss_base", al_wrap((Datavaddr + Bssbase)), Tbl2)
    ),
    Entry = xa_lookup_label("_start", Tbl3),
    Dmemsz = al_wrap((RtBssBase + RtBssSize)),
    Padlen = (Dataoff - Codeend),
    R5a = xa_pass2_raw_loop(Rtnorm, 0, Datavaddr, Tbl3, nil),
    R5 = xa_pass2_raw_loop(Unorm, Rtdsz, Datavaddr, Tbl3, R5a),
    Datachunks = lists:reverse(R5),
    Bodychunks = xa_stream_resolve_all(Codeacc, Tbl3, xa_push_zeros_raw(Padlen, Datachunks)),
    NoteP = (not (NoteDesc =:= nil orelse NoteDesc =:= [])),
    H0 = xa_push_elf_ehdr_phnum_raw(
        Entry,
        case al_truthy(NoteP) of
            true -> 3;
            false -> 2
        end,
        nil
    ),
    H1 = xa_push_elf_phdr_raw(5, 0, Vbase, Codeend, Codeend, H0),
    H2 = xa_push_elf_phdr_raw(6, Dataoff, Datavaddr, Datasz, Dmemsz, H1),
    H3 = case al_truthy(NoteP) of
        true -> xa_push_air_jit_note_raw(Vbase, NoteDesc, H2);
        false -> H2
    end,
    Chunks = xa_rev_prepend(H3, Bodychunks),
    Totbytes = (Dataoff + Datasz),
    al_cons(Totbytes, Chunks).

%% Finalize a streaming W^X JIT session with page-aligned user data, relocation patching, and export addresses.
xa_stream_finish_jit(Sst, Udata, Jitvbase) ->
    Codeend = al_car(Sst),
    Tbl1 = al_nth(1, Sst),
    Codeacc = al_nth(2, Sst),
    Dnorm = xa_norm_insts(Udata),
    Dataoff = xa_page_align(Codeend),
    Datavaddr = (Jitvbase + Dataoff),
    P1d = xa_pass1_loop(Dnorm, 0, Datavaddr, Tbl1),
    Datasz = al_car(P1d),
    Tbl2 = al_cdr(P1d),
    Initaddr = xa_lookup_label("xa_init_program", Tbl2),
    Expaddr = xa_lookup_label("xa_exports_table", Tbl2),
    Gsaddr = xa_lookup_label("xa_user_globals_start", Tbl2),
    Geaddr = xa_lookup_label("xa_user_globals_end", Tbl2),
    Padlen = (Dataoff - Codeend),
    R2 = xa_push_zeros_raw(Padlen, Codeacc),
    R3 = xa_pass2_raw_loop(Dnorm, 0, Datavaddr, Tbl2, R2),
    Chunks = xa_stream_resolve_loop(R3, Tbl2, nil),
    Totbytes = (Dataoff + Datasz),
    [Totbytes, Dataoff, Initaddr, Expaddr, Gsaddr, Geaddr, Chunks].

%% Decode cnt packed little-endian bytes from a fixnum chunk into lowercase hex text.
% -spec xa_pk_hex_loop(integer(), integer(), xa_ir_str_list()) -> string().
xa_pk_hex_loop(Val, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> xa_join_rev(Acc);
        false ->
            B = (Val band 255),
            Nxt = (Val bsr 8),
            xa_pk_hex_loop(Nxt, al_wrap((Cnt - 1)), al_cons(xa_hex_byte(B), Acc))
    end.

%% Hex-render an XAO i64-vec chunk while splicing patched relocation words from rvec in index order.
% -spec xa_pvec_chunk_hex_loop(list(integer()), integer(), list(integer()), integer(), integer(), integer(), xa_ir_str_list()) -> string().
xa_pvec_chunk_hex_loop(Pvec, Plen, Rvec, Rlen, Pi, Ri, Acc) ->
    case (Pi >= Plen) of
        true -> xa_join_rev(Acc);
        false ->
            HasRel = ((Ri < Rlen) andalso (Pi =:= al_at(Rvec, Ri))),
            V = case al_truthy(HasRel) of
                true -> al_at(Rvec, al_wrap((Ri + 1)));
                false -> al_at(Pvec, Pi)
            end,
            Nri = case al_truthy(HasRel) of
                true -> al_wrap((Ri + 2));
                false -> Ri
            end,
            H = case (V < 0) of
                true -> xa_hex_zeros_loop((0 - V), nil);
                false -> xa_pk_hex_loop(V, (V bsr 56), nil)
            end,
            xa_pvec_chunk_hex_loop(Pvec, Plen, Rvec, Rlen, al_wrap((Pi + 1)), Nri, al_cons(H, Acc))
    end.

%% Convert any emitted chunk form (string, XAO patch vector, negative zero-run, or packed fixnum) to hex.
% -spec xa_chunk_to_hex(any()) -> string().
xa_chunk_to_hex(Ch) ->
    case is_list(Ch) of
        true -> xa_hex_ascii(Ch);
        false -> case (is_tuple(Ch) andalso element(1, Ch) =:= al_vec) of
            true -> Pvec = al_at(Ch, 0),
            Rvec = al_at(Ch, 1),
            xa_pvec_chunk_hex_loop(Pvec, al_len(Pvec), Rvec, al_len(Rvec), 0, 0, nil);
            false -> case (Ch < 0) of
                true -> xa_hex_zeros_loop((0 - Ch), nil);
                false -> Cnt = (Ch bsr 56),
                xa_pk_hex_loop(Ch, Cnt, nil)
            end
        end
    end.

%% Tail-recursively convert an entire packed ELF chunk list into one hex string.
% -spec xa_chunks_to_hex_loop(list(), xa_ir_str_list()) -> string().
xa_chunks_to_hex_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_join_rev(Acc);
        false -> xa_chunks_to_hex_loop(al_cdr(Xs), al_cons(xa_chunk_to_hex(al_car(Xs)), Acc))
    end.

%% Unpack cnt little-endian bytes from a packed fixnum chunk onto reversed byte list acc.
xa_obj_unpack_pk(Val, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> Acc;
        false -> xa_obj_unpack_pk((Val bsr 8), al_wrap((Cnt - 1)), al_cons((Val band 255), Acc))
    end.

%% Push n zero bytes onto reversed byte list acc.
xa_obj_unpack_zeros(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_obj_unpack_zeros(al_wrap((N - 1)), al_cons(0, Acc))
    end.

%% Push raw bytes of string s[i..lim) onto reversed byte list acc.
xa_obj_unpack_str(S, I, Lim, Acc) ->
    case (I >= Lim) of
        true -> Acc;
        false -> xa_obj_unpack_str(S, al_wrap((I + 1)), Lim, al_cons(al_at(S, I), Acc))
    end.

%% Convert a forward-ordered list of packed IR byte chunks into a forward byte list (0..255).
xa_obj_unpack_chunks_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ch = al_car(Xs),
            xa_obj_unpack_chunks_loop(
                al_cdr(Xs),
                case is_list(Ch) of
                    true -> xa_obj_unpack_str(Ch, 0, al_len(Ch), Acc);
                    false -> case (Ch < 0) of
                        true -> xa_obj_unpack_zeros((0 - Ch), Acc);
                        false -> xa_obj_unpack_pk(Ch, (Ch bsr 56), Acc)
                    end
                end
            )
    end.

%% Grow zero padding geometrically so a large .zero form never allocates one cell per byte.
% local
xa_obj_zero_str_loop(N, Zeros) ->
    Sz = al_len(Zeros),
    Left = al_wrap((N - Sz)),
    case (Left =:= 0) of
        true -> Zeros;
        false -> case (Left < 0) of
            true -> al_sub(Zeros, 0, N);
            false -> case (Left < Sz) of
                true -> (Zeros ++ al_sub(Zeros, 0, Left));
                false -> xa_obj_zero_str_loop(N, (Zeros ++ Zeros))
            end
        end
    end.

%% Decode one raw-encoder chunk without exploding its packed bytes into individual cells.
% local
xa_obj_chunk_str(Ch) ->
    case is_list(Ch) of
        true -> Ch;
        false -> case (Ch < 0) of
            true -> xa_obj_zero_str_loop(al_wrap((0 - Ch)), bytes_u64(0));
            false -> N = (Ch bsr 56),
            case N of
                1 -> bytes_byte((Ch band 255));
                4 -> bytes_u32((Ch band 4294967295));
                _ -> al_sub(bytes_u64(Ch), 0, N)
            end
        end
    end.

%% Read newest chunks first: prepending reverses each block and orders the finished blocks without another list copy.
% local
xa_obj_chunks_str_loop(Xs, Blk, Nblk, Done) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(
            case (Blk =:= nil orelse Blk =:= []) of
                true -> Done;
                false -> al_cons(bytes_concat(Blk), Done)
            end
        );
        false -> case (Nblk >= 1024) of
            true -> xa_obj_chunks_str_loop(Xs, nil, 0, al_cons(bytes_concat(Blk), Done));
            false -> xa_obj_chunks_str_loop(
                al_cdr(Xs),
                al_cons(xa_obj_chunk_str(al_car(Xs)), Blk),
                al_wrap((Nblk + 1)),
                Done
            )
        end
    end.

%% Make a flat binary section from the encoders' reversed packed chunks using Stage-0 byte primitives.
xa_obj_chunks_str(Xs) ->
    xa_obj_chunks_str_loop(Xs, nil, 0, nil).

%% Return true when label string starts with '.' (compiler-internal basic-block label).
xa_obj_dot_lbl_p(S) ->
    (is_list(S) andalso (al_len(S) > 0) andalso (al_at(S, 0) =:= 46)).

%% Pass 1 for relocatable .text/.data: compute section size, label map (name -> off), and ordered (name . off) list;
%% a label defined twice is a hard error (it would silently alias two symbols, e.g. an export and a trampoline).
xa_obj_x64_pass1(Insts, Pos, Lmap, RevOrd) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Pos, Lmap, lists:reverse(RevOrd)];
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true ->
                    Lbl = al_nth(1, Ins),
                    case maps:is_key(Lbl, Lmap) of
                        true -> error(("xa-emit-x64-obj-bundle: duplicate label definition: " ++ al_str(Lbl)));
                        false -> xa_obj_x64_pass1(al_cdr(Insts), Pos, al_put(Lmap, Lbl, Pos), al_cons(al_cons(Lbl, Pos), RevOrd))
                    end;
                false -> xa_obj_x64_pass1(al_cdr(Insts), al_wrap((Pos + xa_inst_size(Ins, Pos))), Lmap, RevOrd)
            end
    end.

%% Find the next non-dot label offset in ordered (name . off) pairs, or sec-end if none.
xa_obj_x64_next_nondot_off(Ord, SecEnd) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> SecEnd;
        false -> case ((not is_list(al_car(al_car(Ord)))) orelse al_truthy(xa_obj_dot_lbl_p(al_car(al_car(Ord))))) of
            true -> xa_obj_x64_next_nondot_off(al_cdr(Ord), SecEnd);
            false -> al_cdr(al_car(Ord))
        end
    end.

%% Convert ordered (name . off) pairs into local symbol definitions with accurate function/object st_size.
xa_obj_x64_mk_sec_syms(Ord, Sec, SecEnd, Kind, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cur = al_car(Ord),
            Nm = al_car(Cur),
            Off = al_cdr(Cur),
            case (not is_list(Nm)) of
                true -> xa_obj_x64_mk_sec_syms(al_cdr(Ord), Sec, SecEnd, Kind, Acc);
                false ->
                    Sz = case al_truthy(xa_obj_dot_lbl_p(Nm)) of
                        true -> 0;
                        false -> case (Kind =:= func) of
                            true -> al_wrap((xa_obj_x64_next_nondot_off(al_cdr(Ord), SecEnd) - Off));
                            false -> case al_pairp(al_cdr(Ord)) of
                                true -> al_wrap((al_cdr(al_car(al_cdr(Ord))) - Off));
                                false -> al_wrap((SecEnd - Off))
                            end
                        end
                    end,
                    xa_obj_x64_mk_sec_syms(
                        al_cdr(Ord),
                        Sec,
                        SecEnd,
                        Kind,
                        al_cons([
                            Nm,
                            Sec,
                            Off,
                            case (Sz < 0) of
                                true -> 0;
                                false -> Sz
                            end,
                            Kind
                        ], Acc)
                    )
            end
    end.

%% Look up which section symbol (text, data, bss, or ext) owns lbl, failing closed if undefined.
xa_obj_x64_classify_lbl(Lbl, TextM, DataM, BssM, ExtM) ->
    case maps:is_key(Lbl, TextM) of
        true -> text;
        false -> case maps:is_key(Lbl, DataM) of
            true -> data;
            false -> case maps:is_key(Lbl, BssM) of
                true -> bss;
                false -> case maps:is_key(Lbl, ExtM) of
                    true -> ext;
                    false -> error(("xa-emit-x64-obj-bundle: undefined symbol reference: " ++ Lbl))
                end
            end
        end
    end.

%% Pass 2 for relocatable .text: resolve intra-.text branches and RIP refs to gensym labels directly, record cross-section
%% RIP and external PLT32 relocs.
xa_obj_x64_pass2_code(Insts, Pos, TextM, DataM, BssM, ExtM, BytesAcc, RelsAcc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> al_cons(BytesAcc, lists:reverse(RelsAcc));
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            Sz = xa_inst_size(Ins, Pos),
            case Op of
                0 -> xa_obj_x64_pass2_code(al_cdr(Insts), Pos, TextM, DataM, BssM, ExtM, BytesAcc, RelsAcc);
                AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 9 -> Lbl = al_nth(1, Ins),
                case maps:is_key(Lbl, TextM) of
                    true -> xa_obj_x64_pass2_code(
                        al_cdr(Insts),
                        al_wrap((Pos + Sz)),
                        TextM,
                        DataM,
                        BssM,
                        ExtM,
                        xa_enc_rel5_dst(
                            case (Op =:= 9) of
                                true -> 232;
                                false -> 233
                            end,
                            Lbl,
                            maps:get(Lbl, TextM, nil),
                            Pos,
                            BytesAcc
                        ),
                        RelsAcc
                    );
                    false -> case maps:is_key(Lbl, ExtM) of
                        true -> xa_obj_x64_pass2_code(
                            al_cdr(Insts),
                            al_wrap((Pos + Sz)),
                            TextM,
                            DataM,
                            BssM,
                            ExtM,
                            al_cons(xa_pk1_u32(
                                case (Op =:= 9) of
                                    true -> 232;
                                    false -> 233
                                end,
                                0
                            ), BytesAcc),
                            al_cons([al_wrap((Pos + 1)), 'x64-plt32', ext, Lbl, 0, al_wrap((Pos + 5))], RelsAcc)
                        );
                        false -> error(("xa-emit-x64-obj-bundle: undefined call/jmp target: " ++ Lbl))
                    end
                end;
                AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6; AlCase_2 =:= 8 -> Lbl_1 = case (Op =:= 8) of
                    true -> al_nth(1, Ins);
                    false -> al_nth(2, Ins)
                end,
                Dst = maps:get(Lbl_1, TextM, nil),
                case (Dst =:= nil orelse Dst =:= []) of
                    true -> error(("xa-emit-x64-obj-bundle: undefined intra-text branch target: " ++ Lbl_1));
                    false ->
                        Nb = case Op of
                            5 -> xa_enc_jcc_dst(al_nth(1, Ins), Lbl_1, Dst, Pos, BytesAcc);
                            6 -> xa_enc_jccs_raw(al_nth(1, Ins), Lbl_1, Pos, TextM, BytesAcc);
                            _ -> xa_enc_jmps_raw_to(Lbl_1, Pos, TextM, BytesAcc)
                        end,
                        xa_obj_x64_pass2_code(al_cdr(Insts), al_wrap((Pos + Sz)), TextM, DataM, BssM, ExtM, Nb, RelsAcc)
                end;
                AlCase_3 when AlCase_3 =:= 15; AlCase_3 =:= 16; AlCase_3 =:= 17 -> Lbl_2 = case (Op =:= 17) of
                    true -> al_nth(1, Ins);
                    false -> al_nth(2, Ins)
                end,
                R = case (Op =:= 17) of
                    true -> al_nth(2, Ins);
                    false -> al_nth(1, Ins)
                end,
                Opc = case Op of
                    15 -> 141;
                    16 -> 139;
                    _ -> 137
                end,
                Skind = xa_obj_x64_classify_lbl(Lbl_2, TextM, DataM, BssM, ExtM),
                LocalP = ((Skind =:= text) andalso (not is_list(Lbl_2))),
                Disp = case al_truthy(LocalP) of
                    true -> al_wrap((maps:get(Lbl_2, TextM, nil) - al_wrap((Pos + 7))));
                    false -> 0
                end,
                Nb_1 = al_cons(xa_pk3_u32(xa_rex_w1(xa_reg_hi(R), 0), Opc, xa_modrm(0, xa_reg_lo(R), 5), Disp), BytesAcc),
                Nr = case al_truthy(LocalP) of
                    true -> RelsAcc;
                    false -> al_cons([al_wrap((Pos + 3)), 'x64-pc32', Skind, Lbl_2, 0, al_wrap((Pos + 7))], RelsAcc)
                end,
                xa_obj_x64_pass2_code(al_cdr(Insts), al_wrap((Pos + Sz)), TextM, DataM, BssM, ExtM, Nb_1, Nr);
                47 -> error(("xa-emit-x64-obj-bundle: quad-label (op 47) is not permitted in .text: " ++ al_str(al_nth(1, Ins))));
                _ -> xa_obj_x64_pass2_code(
                    al_cdr(Insts),
                    al_wrap((Pos + Sz)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_enc_inst_raw(Ins, Pos, TextM, BytesAcc),
                    RelsAcc
                )
            end
    end.

%% Pass 2 for relocatable .data: emit raw data bytes and record 64-bit relocations for quad-label entries.
xa_obj_x64_pass2_data(Insts, Pos, TextM, DataM, BssM, ExtM, BytesAcc, RelsAcc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> al_cons(BytesAcc, lists:reverse(RelsAcc));
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            Sz = xa_inst_size(Ins, Pos),
            case Op of
                0 -> xa_obj_x64_pass2_data(al_cdr(Insts), Pos, TextM, DataM, BssM, ExtM, BytesAcc, RelsAcc);
                46 -> xa_obj_x64_pass2_data(
                    al_cdr(Insts),
                    al_wrap((Pos + 8)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_push_data_u64_raw(al_nth(1, Ins), BytesAcc),
                    RelsAcc
                );
                47 -> Lbl = al_nth(1, Ins),
                Skind = xa_obj_x64_classify_lbl(Lbl, TextM, DataM, BssM, ExtM),
                xa_obj_x64_pass2_data(
                    al_cdr(Insts),
                    al_wrap((Pos + 8)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_push_zeros_raw(8, BytesAcc),
                    al_cons([Pos, Skind, Lbl, 0], RelsAcc)
                );
                48 -> S = al_nth(1, Ins),
                xa_obj_x64_pass2_data(
                    al_cdr(Insts),
                    al_wrap((Pos + al_len(S))),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_push_ascii_raw(S, BytesAcc),
                    RelsAcc
                );
                49 -> N = al_nth(1, Ins),
                xa_obj_x64_pass2_data(
                    al_cdr(Insts),
                    al_wrap((Pos + N)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_push_zeros_raw(N, BytesAcc),
                    RelsAcc
                );
                50 -> Pad = xa_align8_pad(Pos),
                xa_obj_x64_pass2_data(
                    al_cdr(Insts),
                    al_wrap((Pos + Pad)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_push_zeros_raw(Pad, BytesAcc),
                    RelsAcc
                );
                51 -> Pad_1 = xa_align16_pad(Pos),
                xa_obj_x64_pass2_data(
                    al_cdr(Insts),
                    al_wrap((Pos + Pad_1)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_push_zeros_raw(Pad_1, BytesAcc),
                    RelsAcc
                );
                _ -> error(("xa-emit-x64-obj-bundle: unsupported .data opcode: " ++ al_str(Op)))
            end
    end.

%% Build a lookup map from a list of string keys to t.
xa_obj_x64_str_set(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_obj_x64_str_set(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Build a lookup map from an alist of (name . off) pairs and produce corresponding .bss local symbol records.
xa_obj_x64_index_bss(Pairs, M, Syms) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> al_cons(M, lists:reverse(Syms));
        false ->
            P = al_car(Pairs),
            Nm = al_car(P),
            Off = al_cdr(P),
            xa_obj_x64_index_bss(al_cdr(Pairs), al_put(M, Nm, Off), al_cons([Nm, bss, Off, 0, obj], Syms))
    end.

%% Build a name -> sym-record lookup map from local symbol definitions.
xa_obj_x64_sym_map(Syms, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false -> xa_obj_x64_sym_map(al_cdr(Syms), al_put(M, al_nth(0, al_car(Syms)), al_car(Syms)))
    end.

%% Resolve global-defs entries (either symbol name strings or prebuilt 5-tuple records) against local-defs.
xa_obj_x64_resolve_globals(Gdefs, SymM, Acc) ->
    case (Gdefs =:= nil orelse Gdefs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            G = al_car(Gdefs),
            case (is_list(G) andalso G =/= []) of
                true -> xa_obj_x64_resolve_globals(al_cdr(Gdefs), SymM, al_cons(G, Acc));
                false ->
                    Hit = maps:get(G, SymM, nil),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> error(("xa-emit-x64-obj-bundle: exported global symbol not defined: " ++ al_str(G)));
                        false -> xa_obj_x64_resolve_globals(al_cdr(Gdefs), SymM, al_cons(Hit, Acc))
                    end
            end
    end.

%% Look up an optional key in opts alist, returning default when absent.
xa_obj_x64_opt_get(Opts, Key, Defval) ->
    case (Opts =:= nil orelse Opts =:= []) of
        true -> Defval;
        false -> case (al_pairp(al_car(Opts)) andalso (al_car(al_car(Opts)) =:= Key)) of
            true -> al_cdr(al_car(Opts));
            false -> xa_obj_x64_opt_get(al_cdr(Opts), Key, Defval)
        end
    end.

%% Attach optional human-readable display names (6th tuple element) to local symbol definitions for .symtab profiling.
xa_obj_x64_apply_sym_names(Syms, NameM, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Syms),
            Hit = case (NameM =:= nil orelse NameM =:= []) of
                true -> nil;
                false -> maps:get(al_nth(0, S), NameM, nil)
            end,
            xa_obj_x64_apply_sym_names(
                al_cdr(Syms),
                NameM,
                al_cons(case is_list(Hit) of
                    true -> [al_nth(0, S), al_nth(1, S), al_nth(2, S), al_nth(3, S), al_nth(4, S), Hit];
                    false -> S
                end, Acc)
            )
    end.

%% Keep raw list output for direct assembler callers without a target request; the CLI uses flat payloads.
% local
xa_obj_x64_section_payload(Chunks, FlatP) ->
    case al_truthy(FlatP) of
        true -> xa_obj_chunks_str(Chunks);
        false -> xa_obj_unpack_chunks_loop(lists:reverse(Chunks), nil)
    end.

%% Assemble x86-64 code/data IR, selecting the payload representation after encoding the packed chunks.
% local
xa_emit_x64_obj_bundle_format(CodeInsts, DataInsts, BssSize, GlobalDefs, ExtSyms, Opts, FlatP) ->
    Ncode = xa_norm_insts(CodeInsts),
    Ndata = xa_norm_insts(DataInsts),
    Cp1 = xa_obj_x64_pass1(Ncode, 0, #{}, nil),
    TextSz = al_nth(0, Cp1),
    TextM = al_nth(1, Cp1),
    TextOrd = al_nth(2, Cp1),
    Dp1 = xa_obj_x64_pass1(Ndata, 0, #{}, nil),
    DataSz = al_nth(0, Dp1),
    DataM = al_nth(1, Dp1),
    DataOrd = al_nth(2, Dp1),
    BssPairs0 = xa_obj_x64_opt_get(Opts, 'bss-labels', nil),
    BssPairs = case al_null(assoc("xa_bss_base", BssPairs0)) of
        true -> al_cons(al_cons("xa_bss_base", 0), BssPairs0);
        false -> BssPairs0
    end,
    BssR = xa_obj_x64_index_bss(BssPairs, #{}, nil),
    RtBssLabels = xa_obj_x64_opt_get(Opts, 'rt-bss-labels', nil),
    BssM = xa_rt_bss_bind_labels(RtBssLabels, 0, al_car(BssR)),
    BssSyms = xa_append_fast(al_cdr(BssR), xa_obj_x64_mk_sec_syms(RtBssLabels, bss, BssSize, obj, nil)),
    ExtM = xa_obj_x64_str_set(ExtSyms, #{}),
    SymNames = xa_obj_x64_opt_get(Opts, 'sym-names', nil),
    TextSyms0 = xa_obj_x64_mk_sec_syms(TextOrd, text, TextSz, func, nil),
    TextSyms = case (SymNames =:= nil orelse SymNames =:= []) of
        true -> TextSyms0;
        false -> xa_obj_x64_apply_sym_names(TextSyms0, SymNames, nil)
    end,
    DataSyms = xa_obj_x64_mk_sec_syms(DataOrd, data, DataSz, obj, nil),
    LocalDefs = (TextSyms ++ (DataSyms ++ BssSyms)),
    SymM = xa_obj_x64_sym_map(LocalDefs, #{}),
    GdefsResolved = xa_obj_x64_resolve_globals(GlobalDefs, SymM, nil),
    Cp2 = xa_obj_x64_pass2_code(Ncode, 0, TextM, DataM, BssM, ExtM, nil, nil),
    TextBytes = xa_obj_x64_section_payload(al_car(Cp2), FlatP),
    Dp2 = xa_obj_x64_pass2_data(Ndata, 0, TextM, DataM, BssM, ExtM, nil, nil),
    DataBytes = xa_obj_x64_section_payload(al_car(Dp2), FlatP),
    Tmap = xa_obj_map_num_trelocs(al_cdr(Cp2), TextM, DataM, #{}, nil, nil),
    Dmap = xa_obj_map_num_drelocs(al_cdr(Dp2), TextM, DataM, al_nth(2, Tmap), al_nth(1, Tmap), nil),
    Trelocs = al_nth(0, Tmap),
    Drelocs = al_nth(0, Dmap),
    LocalDefsAll = xa_append_fast(LocalDefs, lists:reverse(al_nth(1, Dmap))),
    LibP = xa_obj_x64_opt_get(Opts, 'lib-p', nil),
    LibPfx = xa_obj_x64_opt_get(Opts, 'lib-pfx', ""),
    [
        "x86-64",
        "linux",
        "elf64",
        LibP,
        LibPfx,
        0,
        0,
        TextBytes,
        DataBytes,
        BssSize,
        Trelocs,
        Drelocs,
        LocalDefsAll,
        GdefsResolved,
        ExtSyms
    ].

%% Preserve the byte-list bundle interface for direct, unoptioned assembler callers.
xa_emit_x64_obj_bundle(CodeInsts, DataInsts, BssSize, GlobalDefs, ExtSyms, Opts) ->
    xa_emit_x64_obj_bundle_format(CodeInsts, DataInsts, BssSize, GlobalDefs, ExtSyms, Opts, nil).

%% Encode 7-byte r15-pinned TC load/store (REX.W|B opc ModRM(10,r,7) disp32).
xa_enc_r15op_raw(Opc, R, Off, Acc) ->
    Rex = xa_rex(1, xa_reg_hi(R), 0, 1),
    Mrm = xa_modrm(2, xa_reg_lo(R), 7),
    D32 = xa_chk_i32(Off, "tc-r15-offset"),
    al_cons(xa_pk3_u32(Rex, Opc, Mrm, D32), Acc).

%% Encode 11-byte r15-pinned TC 64-bit immediate store (0x49 0xC7 0x87 off32 imm32).
xa_enc_mov_r15i64_raw(Off, Imm, Acc) ->
    O32 = xa_chk_i32(Off, "tc-r15-imm-off"),
    I32 = xa_chk_i32(Imm, "tc-r15-imm-val"),
    _Th1 = Acc,
    _Th2 = al_cons(xa_pk3_u32(73, 199, 135, O32), _Th1),
    al_cons(xa_pk_u32(I32), _Th2).

%% Return exact encoded byte length of an IR instruction, honoring tc-r15 sizing for ops 70/71/150 and Win64 probe op 180.
xa_inst_size_opts(Ins, Pos, TcR15P) ->
    case al_truthy(TcR15P) of
        true ->
            Op = al_car(Ins),
            case ((Op =:= 70) orelse (Op =:= 71)) of
                true -> 7;
                false -> case (Op =:= 150) of
                    true -> 11;
                    false -> case (Op =:= 180) of
                        true -> 8;
                        false -> xa_inst_size(Ins, Pos)
                    end
                end
            end;
        false -> xa_inst_size(Ins, Pos)
    end.

%% Encode one x86-64 IR instruction honoring tc-r15 TC lowering and fail-closed target checks.
xa_enc_inst_raw_opts(Ins, Vaddr, Lbls, Acc, TcR15P, Win64P) ->
    Op = al_car(Ins),
    case (al_truthy(Win64P) andalso (Op =:= 53)) of
        true -> error("xa-enc-inst-raw-opts: raw syscall instruction (op 53) is forbidden on Windows x64");
        false -> case (al_truthy(TcR15P) andalso ((Op =:= 177) orelse (Op =:= 178))) of
            true -> error("xa-enc-inst-raw-opts: rdgsbase/wrgsbase (ops 177/178) are forbidden in tc-r15 mode");
            false -> case (al_truthy(TcR15P) andalso (Op =:= 70)) of
                true -> xa_enc_r15op_raw(139, al_nth(1, Ins), al_nth(2, Ins), Acc);
                false -> case (al_truthy(TcR15P) andalso (Op =:= 71)) of
                    true -> xa_enc_r15op_raw(137, al_nth(2, Ins), al_nth(1, Ins), Acc);
                    false -> case (al_truthy(TcR15P) andalso (Op =:= 150)) of
                        true -> xa_enc_mov_r15i64_raw(al_nth(1, Ins), al_nth(2, Ins), Acc);
                        false -> case (al_truthy(Win64P) andalso (Op =:= 180)) of
                            true -> [xa_pk_u32(xa_chk_i32(al_nth(1, Ins), "win64-probe")) | al_cons(xa_pk4(72, 133, 164, 36), Acc)];
                            false -> xa_enc_inst_raw(Ins, Vaddr, Lbls, Acc)
                        end
                    end
                end
            end
        end
    end.

%% Pass 1 for relocatable .text/.data with optional tc-r15 instruction sizing (duplicate labels are a hard error).
xa_obj_x64_pass1_opts(Insts, Pos, Lmap, RevOrd, TcR15P) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Pos, Lmap, lists:reverse(RevOrd)];
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true ->
                    Lbl = al_nth(1, Ins),
                    case maps:is_key(Lbl, Lmap) of
                        true -> error(("xa-emit-x64-obj-bundle-opts: duplicate label definition: " ++ al_str(Lbl)));
                        false ->
                            xa_obj_x64_pass1_opts(
                                al_cdr(Insts),
                                Pos,
                                al_put(Lmap, Lbl, Pos),
                                al_cons(al_cons(Lbl, Pos), RevOrd),
                                TcR15P
                            )
                    end;
                false ->
                    xa_obj_x64_pass1_opts(
                        al_cdr(Insts),
                        al_wrap((Pos + xa_inst_size_opts(Ins, Pos, TcR15P))),
                        Lmap,
                        RevOrd,
                        TcR15P
                    )
            end
    end.

%% Pass 2 for relocatable .text honoring tc-r15 encoding, Win64 page probes and fail-closed checks (RIP refs to gensym labels
%% are resolved in place).
xa_obj_x64_pass2_code_opts(Insts, Pos, TextM, DataM, BssM, ExtM, BytesAcc, RelsAcc, TcR15P, Win64P) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> al_cons(BytesAcc, lists:reverse(RelsAcc));
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            Sz = xa_inst_size_opts(Ins, Pos, TcR15P),
            case Op of
                0 -> xa_obj_x64_pass2_code_opts(
                    al_cdr(Insts),
                    Pos,
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    BytesAcc,
                    RelsAcc,
                    TcR15P,
                    Win64P
                );
                AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 9 -> Lbl = al_nth(1, Ins),
                case maps:is_key(Lbl, TextM) of
                    true -> xa_obj_x64_pass2_code_opts(
                        al_cdr(Insts),
                        al_wrap((Pos + Sz)),
                        TextM,
                        DataM,
                        BssM,
                        ExtM,
                        xa_enc_rel5_dst(
                            case (Op =:= 9) of
                                true -> 232;
                                false -> 233
                            end,
                            Lbl,
                            maps:get(Lbl, TextM, nil),
                            Pos,
                            BytesAcc
                        ),
                        RelsAcc,
                        TcR15P,
                        Win64P
                    );
                    false -> case maps:is_key(Lbl, ExtM) of
                        true -> xa_obj_x64_pass2_code_opts(
                            al_cdr(Insts),
                            al_wrap((Pos + Sz)),
                            TextM,
                            DataM,
                            BssM,
                            ExtM,
                            al_cons(xa_pk1_u32(
                                case (Op =:= 9) of
                                    true -> 232;
                                    false -> 233
                                end,
                                0
                            ), BytesAcc),
                            al_cons([al_wrap((Pos + 1)), 'x64-plt32', ext, Lbl, 0, al_wrap((Pos + 5))], RelsAcc),
                            TcR15P,
                            Win64P
                        );
                        false -> error(("xa-emit-x64-obj-bundle-opts: undefined call/jmp target: " ++ Lbl))
                    end
                end;
                AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6; AlCase_2 =:= 8 -> Lbl_1 = case (Op =:= 8) of
                    true -> al_nth(1, Ins);
                    false -> al_nth(2, Ins)
                end,
                Dst = maps:get(Lbl_1, TextM, nil),
                case (Dst =:= nil orelse Dst =:= []) of
                    true -> error(("xa-emit-x64-obj-bundle-opts: undefined intra-text branch target: " ++ Lbl_1));
                    false ->
                        Nb = case Op of
                            5 -> xa_enc_jcc_dst(al_nth(1, Ins), Lbl_1, Dst, Pos, BytesAcc);
                            6 -> xa_enc_jccs_raw(al_nth(1, Ins), Lbl_1, Pos, TextM, BytesAcc);
                            _ -> xa_enc_jmps_raw_to(Lbl_1, Pos, TextM, BytesAcc)
                        end,
                        xa_obj_x64_pass2_code_opts(
                            al_cdr(Insts),
                            al_wrap((Pos + Sz)),
                            TextM,
                            DataM,
                            BssM,
                            ExtM,
                            Nb,
                            RelsAcc,
                            TcR15P,
                            Win64P
                        )
                end;
                AlCase_3 when AlCase_3 =:= 15; AlCase_3 =:= 16; AlCase_3 =:= 17 -> Lbl_2 = case (Op =:= 17) of
                    true -> al_nth(1, Ins);
                    false -> al_nth(2, Ins)
                end,
                R = case (Op =:= 17) of
                    true -> al_nth(2, Ins);
                    false -> al_nth(1, Ins)
                end,
                Opc = case Op of
                    15 -> 141;
                    16 -> 139;
                    _ -> 137
                end,
                Skind = xa_obj_x64_classify_lbl(Lbl_2, TextM, DataM, BssM, ExtM),
                LocalP = ((Skind =:= text) andalso (not is_list(Lbl_2))),
                Disp = case al_truthy(LocalP) of
                    true -> al_wrap((maps:get(Lbl_2, TextM, nil) - al_wrap((Pos + 7))));
                    false -> 0
                end,
                Nb_1 = al_cons(xa_pk3_u32(xa_rex_w1(xa_reg_hi(R), 0), Opc, xa_modrm(0, xa_reg_lo(R), 5), Disp), BytesAcc),
                Nr = case al_truthy(LocalP) of
                    true -> RelsAcc;
                    false -> al_cons([al_wrap((Pos + 3)), 'x64-pc32', Skind, Lbl_2, 0, al_wrap((Pos + 7))], RelsAcc)
                end,
                xa_obj_x64_pass2_code_opts(
                    al_cdr(Insts),
                    al_wrap((Pos + Sz)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    Nb_1,
                    Nr,
                    TcR15P,
                    Win64P
                );
                47 -> error(("xa-emit-x64-obj-bundle-opts: quad-label (op 47) is not permitted in .text: " ++ al_str(al_nth(1, Ins))));
                _ -> xa_obj_x64_pass2_code_opts(
                    al_cdr(Insts),
                    al_wrap((Pos + Sz)),
                    TextM,
                    DataM,
                    BssM,
                    ExtM,
                    xa_enc_inst_raw_opts(Ins, Pos, TextM, BytesAcc, TcR15P, Win64P),
                    RelsAcc,
                    TcR15P,
                    Win64P
                )
            end
    end.

%% Return true when x86-64 GPR number r is nonvolatile under the Windows x64 ABI (rbx,rbp,rsi,rdi,r12..r15).
xa_obj_x64_win64_nonvol_p(R) ->
    ((R =:= 3) orelse
        (R =:= 5) orelse
        (R =:= 6) orelse
        (R =:= 7) orelse
        (R =:= 12) orelse
        (R =:= 13) orelse
        (R =:= 14) orelse
        (R =:= 15)).

%% Return true when an IR instruction outside a frame (before the prologue) leaves rsp and rbp untouched: GPR-destination
%% ops must not target rsp/rbp, pop is rejected; stores, compares, branches, calls and SSE ops never write them.
xa_obj_x64_unw_pre_ok_p(Ins) ->
    Op = al_car(Ins),
    case Op of
        19 -> nil;
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 4; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 14; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 29; AlCase_1 =:= 30; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36; AlCase_1 =:= 37; AlCase_1 =:= 38; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 44; AlCase_1 =:= 52; AlCase_1 =:= 56; AlCase_1 =:= 57; AlCase_1 =:= 58; AlCase_1 =:= 61; AlCase_1 =:= 62; AlCase_1 =:= 63; AlCase_1 =:= 64; AlCase_1 =:= 65; AlCase_1 =:= 66; AlCase_1 =:= 67; AlCase_1 =:= 69; AlCase_1 =:= 70; AlCase_1 =:= 77; AlCase_1 =:= 78; AlCase_1 =:= 80; AlCase_1 =:= 84; AlCase_1 =:= 93; AlCase_1 =:= 120; AlCase_1 =:= 132; AlCase_1 =:= 135; AlCase_1 =:= 138; AlCase_1 =:= 139; AlCase_1 =:= 141; AlCase_1 =:= 143; AlCase_1 =:= 145; AlCase_1 =:= 148; AlCase_1 =:= 163 -> D = al_nth(1, Ins),
        (not ((D =:= 4) orelse (D =:= 5)));
        76 -> D_1 = al_nth(2, Ins),
        (not ((D_1 =:= 4) orelse (D_1 =:= 5)));
        _ -> true
    end.

%% Close a push-rbp / mov-rbp-rsp prologue followed by nk pushes: pad with a virtual 8-byte alloc when nk is odd so
%% rbp == described rsp + 16*F, then append SET_FPREG(rbp, F) so later rsp moves in the body never affect unwinding.
%% With more than 30 pushes F would overflow the 4-bit FrameOffset (240 bytes), so SET_FPREG(rbp, 15) goes right after
%% the 30th push and the later pushes (8-byte allocations such as counted-frame nil slots) are left undescribed: the
%% unwinder resets rsp from rbp before undoing the first 30, and the prolog then ends at that SET_FPREG. Returns the
%% reversed op list; a nonvolatile register pushed past the 30th push cannot be described and fails compilation.
xa_obj_x64_unw_fp_close(Fn, Ops, Pro, Nk) ->
    case (Nk =< 30) of
        true ->
            Pad = case ((Nk band 1) =:= 1) of
                true -> 8;
                false -> 0
            end,
            F = (al_wrap((al_wrap((Nk * 8)) + Pad)) bsr 4),
            Ops1 = case (Pad =:= 8) of
                true -> al_cons([alloc, Pro, 8], Ops);
                false -> Ops
            end,
            al_cons(['set-fpreg', Pro, 5, F], Ops1);
        false ->
            Kept = xa_obj_x64_unw_drop_allocs(Fn, Ops, al_wrap((Nk - 30))),
            al_cons(['set-fpreg', al_nth(1, al_car(Kept)), 5, 15], Kept)
    end.

%% Drop the k newest ops of a reversed rbp-frame push list for xa-obj-x64-unw-fp-close; each must be an 8-byte alloc
%% (an immediate or volatile register push), since a nonvolatile push there would never be restored by the unwinder.
xa_obj_x64_unw_drop_allocs(Fn, Ops, K) ->
    case (K =< 0) of
        true -> Ops;
        false -> case (al_car(al_car(Ops)) =:= alloc) of
            true -> xa_obj_x64_unw_drop_allocs(Fn, al_cdr(Ops), al_wrap((K - 1)));
            false -> error(("xa-emit-x64-obj-bundle-opts: Win64 unwind: nonvolatile push past the 30-push SET_FPREG window in " ++ al_str(Fn)))
        end
    end.

%% Fail closed when the 255-byte PrologSize limit cuts a prologue short: in an rbp frame the remaining run of pushes is
%% left to the frame register like the pushes past the 30th, so it must hold no nonvolatile register; in an rsp-only
%% prologue a push, stack allocation, xmm save or frame-register set past the limit could never be described.
xa_obj_x64_unw_chk_cutoff(Fn, Mode, Insts) ->
    case (Mode =:= fppush) of
        true -> xa_obj_x64_unw_chk_tail_pushes(Fn, Insts);
        false -> case ((Mode =:= nofp) andalso
            (is_list(Insts) andalso Insts =/= []) andalso
            al_truthy(xa_obj_x64_unw_prolog_op_p(al_car(Insts)))) of
            true -> error(("xa-emit-x64-obj-bundle-opts: Win64 unwind: prologue longer than 255 bytes in " ++ al_str(Fn)));
            false -> true
        end
    end.

%% Walk the run of pushes (op 18 register, op 20 immediate) at the head of insts, rejecting any nonvolatile register.
xa_obj_x64_unw_chk_tail_pushes(Fn, Insts) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> true;
        false -> case (al_car(al_car(Insts)) =:= 20) of
            true -> xa_obj_x64_unw_chk_tail_pushes(Fn, al_cdr(Insts));
            false -> case ((al_car(al_car(Insts)) =:= 18) andalso
                (not al_truthy(xa_obj_x64_win64_nonvol_p(al_nth(1, al_car(Insts)))))) of
                true -> xa_obj_x64_unw_chk_tail_pushes(Fn, al_cdr(Insts));
                false -> case (al_car(al_car(Insts)) =:= 18) of
                    true -> error(("xa-emit-x64-obj-bundle-opts: Win64 unwind: nonvolatile push past the 30-push SET_FPREG window in " ++ al_str(Fn)));
                    false -> true
                end
            end
        end
    end.

%% True for an instruction the rsp-only (nofp) prologue collector would describe: a push, sub rsp by a multiple of 8,
%% mov rbp, rsp, lea rbp, [rsp+d] or an aligned xmm save to [rsp+d].
xa_obj_x64_unw_prolog_op_p(Ins) ->
    Op = al_car(Ins),
    ((Op =:= 18) orelse
        (Op =:= 20) orelse
        ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) orelse
        ((Op =:= 12) andalso
            (al_nth(1, Ins) =:= 4) andalso
            (al_nth(2, Ins) > 0) andalso
            ((al_nth(2, Ins) band 7) =:= 0)) orelse
        ((Op =:= 14) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) orelse
        (((Op =:= 151) orelse (Op =:= 98)) andalso (al_nth(1, Ins) =:= 4) andalso (al_nth(3, Ins) >= 6))).

%% Finish the reversed op list of the current collection mode (only an open rbp frame needs closing).
xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk) ->
    case (Mode =:= fppush) of
        true -> xa_obj_x64_unw_fp_close(Fn, Ops, Pro, Nk);
        false -> Ops
    end.

%% Append a finished unwind entry (fn-name start end prolog-size ops-asc) when the function described any op. The
%% prolog ends at the newest described op, which is pro except for a SET_FPREG capped by xa-obj-x64-unw-fp-close.
xa_obj_x64_unw_emit(Fn, Start, Pos, Pro, Ops, Acc) ->
    case ((not (Fn =:= nil orelse Fn =:= [])) andalso (is_list(Ops) andalso Ops =/= [])) of
        true ->
            al_cons([
    Fn,
    Start,
    Pos,
    case (al_nth(1, al_car(Ops)) < Pro) of
        true -> al_nth(1, al_car(Ops));
        false -> Pro
    end,
    lists:reverse(Ops)
], Acc);
        false -> Acc
    end.

%% Rewrite a reversed op list so every op applies from offset 0 (a continuation label entered with the frame of the
%% preceding function already established, e.g. rt_try_catch inside rt_b_xa_try's frame after rt_sb_longjmp).
xa_obj_x64_unw_zero_offs(Ops, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            O = al_car(Ops),
            xa_obj_x64_unw_zero_offs(al_cdr(Ops), al_cons([al_car(O) | al_cons(0, al_cdr(al_cdr(O)))], Acc))
    end.

%% Return the unwind op for a push of GPR r (PUSH_NONVOL for Win64 nonvolatile registers, else an 8-byte alloc).
xa_obj_x64_unw_push_op(R, Rel) ->
    case al_truthy(xa_obj_x64_win64_nonvol_p(R)) of
        true -> ['push-nonvol', Rel, R];
        false -> [alloc, Rel, 8]
    end.

%% Collect per-function Win64 SEH unwind records from normalized .text IR (design 5.3).
%% Modes: pre (stack check / tests before the frame), fpwait (after push rbp), fppush (rbp frame established; pushes
%% follow), nofp (rsp-only prologue: pushes, sub rsp, xmm saves, optional SET_FPREG last), done.
%% rbp frames are described with SET_FPREG so body pushes and call.ext areas stay unwindable; the continuation labels
%% rt_tail_guard_ret and rt_try_catch run inside an already established rbp frame and get offset-0 records.
%% Each record is (fn-name start-off end-off prolog-size ops-asc) in ascending function order.
xa_obj_x64_collect_unwind(Insts, Pos, TcR15P, Fn, Start, Mode, Pro, Ops, Nk, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> lists:reverse(xa_obj_x64_unw_emit(Fn, Start, Pos, Pro, xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk), Acc));
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true ->
                    Lbl = al_nth(1, Ins),
                    case (Lbl =:= "rt_tail_guard_ret") of
                        true -> xa_obj_x64_collect_unwind(
                            al_cdr(Insts),
                            Pos,
                            TcR15P,
                            Lbl,
                            Pos,
                            done,
                            0,
                            [['set-fpreg', 0, 5, 1], [alloc, 0, 16], ['push-nonvol', 0, 5]],
                            0,
                            xa_obj_x64_unw_emit(Fn, Start, Pos, Pro, xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk), Acc)
                        );
                        false -> case (Lbl =:= "rt_try_catch") of
                            true -> xa_obj_x64_collect_unwind(
                                al_cdr(Insts),
                                Pos,
                                TcR15P,
                                Lbl,
                                Pos,
                                done,
                                0,
                                xa_obj_x64_unw_zero_offs(xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk), nil),
                                0,
                                xa_obj_x64_unw_emit(Fn, Start, Pos, Pro, xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk), Acc)
                            );
                            false -> case (is_list(Lbl) andalso (not al_truthy(xa_obj_dot_lbl_p(Lbl)))) of
                                true -> xa_obj_x64_collect_unwind(
                                    al_cdr(Insts),
                                    Pos,
                                    TcR15P,
                                    Lbl,
                                    Pos,
                                    pre,
                                    0,
                                    nil,
                                    0,
                                    xa_obj_x64_unw_emit(Fn, Start, Pos, Pro, xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk), Acc)
                                );
                                false -> case (Mode =:= pre) of
                                    true -> xa_obj_x64_collect_unwind(al_cdr(Insts), Pos, TcR15P, Fn, Start, Mode, Pro, Ops, Nk, Acc);
                                    false -> xa_obj_x64_collect_unwind(
                                        al_cdr(Insts),
                                        Pos,
                                        TcR15P,
                                        Fn,
                                        Start,
                                        done,
                                        Pro,
                                        xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk),
                                        0,
                                        Acc
                                    )
                                end
                            end
                        end
                    end;
                false ->
                    Npos = al_wrap((Pos + xa_inst_size_opts(Ins, Pos, TcR15P))),
                    Rel = al_wrap((Npos - Start)),
                    case ((Mode =:= done) orelse ((not (Mode =:= pre)) andalso (Rel > 255))) of
                        true -> _Cut = xa_obj_x64_unw_chk_cutoff(Fn, Mode, Insts),
                        xa_obj_x64_collect_unwind(
                            al_cdr(Insts),
                            Npos,
                            TcR15P,
                            Fn,
                            Start,
                            done,
                            Pro,
                            xa_obj_x64_unw_final(Fn, Mode, Ops, Pro, Nk),
                            0,
                            Acc
                        );
                        false -> case (Mode =:= pre) of
                            true -> case ((Op =:= 18) andalso (al_nth(1, Ins) =:= 5)) of
                                true -> xa_obj_x64_collect_unwind(
                                    al_cdr(Insts),
                                    Npos,
                                    TcR15P,
                                    Fn,
                                    Pos,
                                    fpwait,
                                    al_wrap((Npos - Pos)),
                                    [['push-nonvol', al_wrap((Npos - Pos)), 5]],
                                    0,
                                    Acc
                                );
                                false -> case ((Op =:= 18) orelse (Op =:= 20) orelse ((Op =:= 12) andalso (al_nth(1, Ins) =:= 4))) of
                                    true -> xa_obj_x64_collect_unwind(Insts, Pos, TcR15P, Fn, Pos, nofp, 0, Ops, Nk, Acc);
                                    false -> case al_truthy(xa_obj_x64_unw_pre_ok_p(Ins)) of
                                        true -> xa_obj_x64_collect_unwind(al_cdr(Insts), Npos, TcR15P, Fn, Start, pre, Pro, Ops, Nk, Acc);
                                        false -> xa_obj_x64_collect_unwind(al_cdr(Insts), Npos, TcR15P, Fn, Start, done, Pro, Ops, 0, Acc)
                                    end
                                end
                            end;
                            false -> case (Mode =:= fpwait) of
                                true -> case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) of
                                    true -> xa_obj_x64_collect_unwind(al_cdr(Insts), Npos, TcR15P, Fn, Start, fppush, Rel, Ops, 0, Acc);
                                    false -> xa_obj_x64_collect_unwind(Insts, Pos, TcR15P, Fn, Start, nofp, Pro, Ops, Nk, Acc)
                                end;
                                false -> case (Mode =:= fppush) of
                                    true -> case (Op =:= 18) of
                                        true -> xa_obj_x64_collect_unwind(
                                            al_cdr(Insts),
                                            Npos,
                                            TcR15P,
                                            Fn,
                                            Start,
                                            fppush,
                                            Rel,
                                            al_cons(xa_obj_x64_unw_push_op(al_nth(1, Ins), Rel), Ops),
                                            al_wrap((Nk + 1)),
                                            Acc
                                        );
                                        false -> case (Op =:= 20) of
                                            true -> xa_obj_x64_collect_unwind(
                                                al_cdr(Insts),
                                                Npos,
                                                TcR15P,
                                                Fn,
                                                Start,
                                                fppush,
                                                Rel,
                                                al_cons([alloc, Rel, 8], Ops),
                                                al_wrap((Nk + 1)),
                                                Acc
                                            );
                                            false -> xa_obj_x64_collect_unwind(
                                                al_cdr(Insts),
                                                Npos,
                                                TcR15P,
                                                Fn,
                                                Start,
                                                done,
                                                Pro,
                                                xa_obj_x64_unw_fp_close(Fn, Ops, Pro, Nk),
                                                0,
                                                Acc
                                            )
                                        end
                                    end;
                                    false -> case (Op =:= 18) of
                                        true -> xa_obj_x64_collect_unwind(
                                            al_cdr(Insts),
                                            Npos,
                                            TcR15P,
                                            Fn,
                                            Start,
                                            nofp,
                                            Rel,
                                            al_cons(xa_obj_x64_unw_push_op(al_nth(1, Ins), Rel), Ops),
                                            Nk,
                                            Acc
                                        );
                                        false -> case (Op =:= 20) of
                                            true -> xa_obj_x64_collect_unwind(
                                                al_cdr(Insts),
                                                Npos,
                                                TcR15P,
                                                Fn,
                                                Start,
                                                nofp,
                                                Rel,
                                                al_cons([alloc, Rel, 8], Ops),
                                                Nk,
                                                Acc
                                            );
                                            false -> case (Op =:= 180) of
                                                true -> xa_obj_x64_collect_unwind(al_cdr(Insts), Npos, TcR15P, Fn, Start, nofp, Pro, Ops, Nk, Acc);
                                                false -> case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) of
                                                    true -> xa_obj_x64_collect_unwind(
                                                        al_cdr(Insts),
                                                        Npos,
                                                        TcR15P,
                                                        Fn,
                                                        Start,
                                                        done,
                                                        Rel,
                                                        al_cons(['set-fpreg', Rel, 5, 0], Ops),
                                                        0,
                                                        Acc
                                                    );
                                                    false -> case ((Op =:= 12) andalso
                                                        (al_nth(1, Ins) =:= 4) andalso
                                                        (al_nth(2, Ins) > 0) andalso
                                                        ((al_nth(2, Ins) band 7) =:= 0)) of
                                                        true -> xa_obj_x64_collect_unwind(
                                                            al_cdr(Insts),
                                                            Npos,
                                                            TcR15P,
                                                            Fn,
                                                            Start,
                                                            nofp,
                                                            Rel,
                                                            al_cons([alloc, Rel, al_nth(2, Ins)], Ops),
                                                            Nk,
                                                            Acc
                                                        );
                                                        false -> case ((Op =:= 14) andalso
                                                            (al_nth(1, Ins) =:= 5) andalso
                                                            (al_nth(2, Ins) =:= 4) andalso
                                                            (al_nth(3, Ins) >= 0) andalso
                                                            (al_nth(3, Ins) =< 240) andalso
                                                            ((al_nth(3, Ins) band 15) =:= 0)) of
                                                            true -> xa_obj_x64_collect_unwind(
                                                                al_cdr(Insts),
                                                                Npos,
                                                                TcR15P,
                                                                Fn,
                                                                Start,
                                                                done,
                                                                Rel,
                                                                al_cons(['set-fpreg', Rel, 5, (al_nth(3, Ins) bsr 4)], Ops),
                                                                0,
                                                                Acc
                                                            );
                                                            false -> case (((Op =:= 151) orelse (Op =:= 98)) andalso
                                                                (al_nth(1, Ins) =:= 4) andalso
                                                                (al_nth(3, Ins) >= 6) andalso
                                                                (al_nth(2, Ins) >= 0) andalso
                                                                ((al_nth(2, Ins) band 15) =:= 0)) of
                                                                true -> xa_obj_x64_collect_unwind(
                                                                    al_cdr(Insts),
                                                                    Npos,
                                                                    TcR15P,
                                                                    Fn,
                                                                    Start,
                                                                    nofp,
                                                                    Rel,
                                                                    al_cons(['save-xmm128', Rel, al_nth(3, Ins), al_nth(2, Ins)], Ops),
                                                                    Nk,
                                                                    Acc
                                                                );
                                                                false -> xa_obj_x64_collect_unwind(al_cdr(Insts), Npos, TcR15P, Fn, Start, done, Pro, Ops, 0, Acc)
                                                            end
                                                        end
                                                    end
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

%% Emit Win64 page probes (op 180 = test [rsp+d], rsp) for every 4 KiB page from rsp-4096 down to rsp-n.
xa_obj_x64_win64_probes(K, N, Acc) ->
    case (K > N) of
        true ->
            case ((N band 4095) =:= 0) of
                true -> Acc;
                false -> al_cons([180, al_wrap((0 - N))], Acc)
            end;
        false -> xa_obj_x64_win64_probes(al_wrap((K + 4096)), N, al_cons([180, al_wrap((0 - K))], Acc))
    end.

%% Precede each Win64 `sub rsp, N` with N >= 4096 by page probes (the __chkstk rule) so a large frame can never
%% skip the thread's guard page on a partially committed stack.
xa_obj_x64_win64_probe_expand(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Insts),
            case ((al_car(Ins) =:= 12) andalso (al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) >= 4096)) of
                true ->
                    xa_obj_x64_win64_probe_expand(
                        al_cdr(Insts),
                        al_cons(Ins, xa_obj_x64_win64_probes(4096, al_nth(2, Ins), Acc))
                    );
                false -> xa_obj_x64_win64_probe_expand(al_cdr(Insts), al_cons(Ins, Acc))
            end
    end.

%% Assemble x86-64 code/data IR honoring tc-r15 and Win64 unwind options; target-aware callers get flat sections.
xa_emit_x64_obj_bundle_opts(CodeInsts, DataInsts, BssSize, GlobalDefs, ExtSyms, Opts) ->
    TcR15P = (not al_null(xa_obj_x64_opt_get(Opts, 'tc-r15', nil))),
    Win64P = (not al_null(xa_obj_x64_opt_get(Opts, win64, nil))),
    FlatP = (not al_null(assoc(target, Opts))),
    case ((not al_truthy(TcR15P)) andalso (not al_truthy(Win64P))) of
        true -> xa_emit_x64_obj_bundle_format(CodeInsts, DataInsts, BssSize, GlobalDefs, ExtSyms, Opts, FlatP);
        false ->
            Ncode0 = xa_norm_insts(CodeInsts),
            Ncode = case al_truthy(Win64P) of
                true -> xa_obj_x64_win64_probe_expand(Ncode0, nil);
                false -> Ncode0
            end,
            Ndata = xa_norm_insts(DataInsts),
            Cp1 = xa_obj_x64_pass1_opts(Ncode, 0, #{}, nil, TcR15P),
            TextSz = al_nth(0, Cp1),
            TextM = al_nth(1, Cp1),
            TextOrd = al_nth(2, Cp1),
            Dp1 = xa_obj_x64_pass1_opts(Ndata, 0, #{}, nil, nil),
            DataSz = al_nth(0, Dp1),
            DataM = al_nth(1, Dp1),
            DataOrd = al_nth(2, Dp1),
            BssPairs0 = xa_obj_x64_opt_get(Opts, 'bss-labels', nil),
            BssPairs = case al_null(assoc("xa_bss_base", BssPairs0)) of
                true -> al_cons(al_cons("xa_bss_base", 0), BssPairs0);
                false -> BssPairs0
            end,
            BssR = xa_obj_x64_index_bss(BssPairs, #{}, nil),
            RtBssLabels = xa_obj_x64_opt_get(Opts, 'rt-bss-labels', nil),
            BssM = xa_rt_bss_bind_labels(RtBssLabels, 0, al_car(BssR)),
            BssSyms = xa_append_fast(al_cdr(BssR), xa_obj_x64_mk_sec_syms(RtBssLabels, bss, BssSize, obj, nil)),
            ExtM = xa_obj_x64_str_set(ExtSyms, #{}),
            TextSyms = xa_obj_x64_mk_sec_syms(TextOrd, text, TextSz, func, nil),
            DataSyms = xa_obj_x64_mk_sec_syms(DataOrd, data, DataSz, obj, nil),
            LocalDefs = (TextSyms ++ (DataSyms ++ BssSyms)),
            SymM = xa_obj_x64_sym_map(LocalDefs, #{}),
            GdefsResolved = xa_obj_x64_resolve_globals(GlobalDefs, SymM, nil),
            Cp2 = xa_obj_x64_pass2_code_opts(Ncode, 0, TextM, DataM, BssM, ExtM, nil, nil, TcR15P, Win64P),
            TextBytes = xa_obj_x64_section_payload(al_car(Cp2), FlatP),
            Trelocs = al_cdr(Cp2),
            Dp2 = xa_obj_x64_pass2_data(Ndata, 0, TextM, DataM, BssM, ExtM, nil, nil),
            DataBytes = xa_obj_x64_section_payload(al_car(Dp2), FlatP),
            Drelocs = al_cdr(Dp2),
            LibP = xa_obj_x64_opt_get(Opts, 'lib-p', nil),
            LibPfx = xa_obj_x64_opt_get(Opts, 'lib-pfx', ""),
            OsName = case al_truthy(Win64P) of
                true -> "windows";
                false -> "android"
            end,
            ObjFmt = case al_truthy(Win64P) of
                true -> "coff64";
                false -> "elf64"
            end,
            case al_truthy(Win64P) of
                true ->
                    Unw = xa_obj_x64_collect_unwind(Ncode, 0, TcR15P, nil, 0, pre, 0, nil, 0, nil),
                    [
                        "x86-64",
                        OsName,
                        ObjFmt,
                        LibP,
                        LibPfx,
                        0,
                        0,
                        TextBytes,
                        DataBytes,
                        BssSize,
                        Trelocs,
                        Drelocs,
                        LocalDefs,
                        GdefsResolved,
                        ExtSyms,
                        Unw
                    ];
                false ->
                    [
                        "x86-64",
                        OsName,
                        ObjFmt,
                        LibP,
                        LibPfx,
                        0,
                        0,
                        TextBytes,
                        DataBytes,
                        BssSize,
                        Trelocs,
                        Drelocs,
                        LocalDefs,
                        GdefsResolved,
                        ExtSyms
                    ]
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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

